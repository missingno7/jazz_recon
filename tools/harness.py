"""Generate and measure a BP7 per-unit matching harness (never edits src/).

    python tools/harness.py probes/harness/t6base.json --out build/workers/A_linker/t6base
    from harness import build_harness
    h = build_harness(spec_or_json_path, out=...)

Placement is verified from BPC's MAP, not inferred from padding sizes. Generated
Pascal and calibration builds remain under out/. No executable is patched.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re

import bpc
from ne import NE

ROOT = Path(__file__).resolve().parents[1]
# stock units -> oracle segment(s) holding their code (doc 14)
STOCK = dict(System=[10], Crt=[9])
ATTRS = {'fixed': 'FIXED PRELOAD PERMANENT',
         'discardable': 'MOVEABLE DEMANDLOAD DISCARDABLE',
         'preload': 'MOVEABLE PRELOAD DISCARDABLE',
         'permanent': 'MOVEABLE PRELOAD PERMANENT'}  # Game, U6_* units (oracle seg 5/6 flags 0x0D50)
FLAGS = {'fixed': 0x0C40, 'discardable': 0x1C10, 'preload': 0x1C50, 'permanent': 0x0C50}


def number(value):
    return int(value, 0) if isinstance(value, str) else int(value)


def mapfile(path):
    modules, publics = [], {}
    for line in Path(path).read_text('latin-1').splitlines():
        m = re.match(r'\s+([\dA-F]{4}):([\dA-F]{4})\s+([\dA-F]+)H\s+(\w+)\s+(CODE|DATA|STACK)\s*$', line, re.I)
        if m:
            seg, start, length, name, kind = m.groups()
            modules.append(dict(seg=int(seg,16), start=int(start,16), length=int(length,16), name=name, kind=kind))
        m = re.match(r'\s+([\dA-F]{4}):([\dA-F]{4})\s+(\S+)\s*$', line, re.I)
        if m:
            seg, off, name = m.groups()
            publics.setdefault(name.upper(), []).append((int(seg,16),int(off,16)))
    return modules, publics


def typed_padding(name, size):
    """Ordinary zero-initialized Pascal data, in compact <=256-byte elements."""
    if size < 0:
        raise ValueError('Negative initialized padding')
    lines=[]
    blocks, tail = divmod(size,256)
    if blocks:
        values=["''" for _ in range(blocks)]
        lines += [f'{name}A: array[1..{blocks}] of string[255] = (\n' +
                  ',\n'.join(','.join(values[i:i+16]) for i in range(0,blocks,16))+');']
    if tail:
        lines += [f"{name}B: string[{tail-1}] = '';"]
    return lines


def declarations(data):
    """Place fields inside a generated app stub/program, relative to its first field."""
    result=[]
    for storage in ('const','var'):
        fields=sorted((x for x in data if x['storage']==storage),key=lambda x:number(x['offset']))
        if not fields:
            continue
        result.append(storage)
        pos=number(fields[0]['offset'])
        for i,x in enumerate(fields):
            gap=number(x['offset'])-pos
            if gap < 0:
                raise ValueError('Overlapping stub data declarations')
            if gap:
                result += (typed_padding(f'HGap{i}',gap) if storage=='const' else [f'HGap{i}:array[1..{gap}] of byte;'])
            zero={'boolean':'False','pointer':'nil','char':'#0'}.get(x['type'].lower(),'0')
            result.append(f'{x["name"]}: {x["type"]}' + (' = '+str(x.get('value',zero)) if storage=='const' else '')+';')
            pos=number(x['offset'])+number(x['size'])
    return result


def filler(size):
    """Return ordinary Pascal procedures/calls totalling size code bytes.

    Measured BP7 G+/S- lengths: empty public procedure 5, one unused word argument
    7, and Inc(argument) adds 3. Final module length is independently checked.
    """
    defs, calls = [], []
    index=0
    while size >= 64:
        count=min(512,(size-31)//3)
        length=7+3*count
        defs.append(f'procedure HFill{index}(X:word); begin\n'+'Inc(X);\n'*count+'end;')
        calls.append(f'HCPAD.HFill{index}(0);')
        index+=1
        size-=length
    solution=next(((a,b) for b in range(size//7+1) for a in range(size//5+1) if 5*a+7*b==size),None)
    if solution is None:
        raise ValueError(f'Code prefix remainder {size} cannot be made from the measured Pascal procedures (5/7 bytes)')
    for count, args in zip(solution, ('','(X:word)')):
        for _ in range(count):
            defs.append(f'procedure HFill{index}{args}; begin end;')
            calls.append(f'HCPAD.HFill{index}'+('(0)' if args else '')+';')
            index+=1
    return defs,calls


def routine(r):
    return r['declaration'].rstrip(';')+';\nbegin\n'+r.get('body','')+'\nend;'


@dataclass
class Harness:
    exe: NE
    path: Path
    map: Path
    seg: int
    start: int
    lib: dict
    report: dict


def build_harness(spec, out=None, max_passes=8):
    if isinstance(spec,(str,Path)):
        spec=json.loads(Path(spec).read_text(encoding='utf-8'))
    spec=dict(spec)
    unit=spec['unit']
    place=spec['placement']
    oracle_seg=number(place['seg'])
    # A unit from oracle segment 1 can be isolated in segment 2: the harness
    # program necessarily occupies segment 1. Its code offset remains exact.
    seg=number(place.get('built_seg',max(2,oracle_seg)))
    start=number(place['start'])
    attrs=place.get('attributes','discardable')
    if attrs not in ATTRS or not 2<=start<65536 or not 2<=seg<=36 or not 1<=oracle_seg<=36:
        raise ValueError('Invalid unit placement/attribute class')
    out=Path(out or ROOT/'build/workers/A_linker/harness'/unit).resolve()
    allowed=(ROOT/'build').resolve()
    if not out.is_relative_to(allowed):
        raise ValueError('Build output must stay under build/')
    gen=out/'generated'
    gen.mkdir(parents=True,exist_ok=True)
    files=[(ROOT/Path(x)).resolve() for x in spec['sources']]
    stock={}
    for x in spec.get('stock',[]):
        name=x if isinstance(x,str) else x['unit']
        stock[name]=STOCK.get(name,[]) if isinstance(x,str) else x.get('oracle_segments',STOCK.get(name,[]))
    stock.setdefault('System',STOCK['System'])
    stubs=spec.get('stubs',[])
    if any(s['unit'].upper() in {k.upper() for k in {*STOCK,*stock,'WinDos','WinAPI'}} for s in stubs):
        raise ValueError('Stock units must use their real compiled units, not stubs')
    order=list(spec['ds_order'])
    for name in [unit,*order,*(s['unit'] for s in stubs),*stock]:
        if not re.fullmatch(r'[A-Za-z_]\w*',name,re.ASCII) or name.upper() in ('HHMAIN','HCPAD') or re.fullmatch(r'H[PZ]\d{3}',name.upper()):
            raise ValueError('Invalid or reserved harness unit name: '+name)
    if len(set(x.upper() for x in order))!=len(order) or order[-1].upper()!='SYSTEM' or unit not in order:
        raise ValueError('ds_order must contain unique unit names and end with System')
    data=spec.get('data',[])
    for x in data:
        if x['unit'] not in order and x['unit']!='program':
            raise ValueError('Data owner missing from ds_order: '+x['unit'])
        if x['storage'] not in ('const','var'):
            raise ValueError('Data storage must be const or var')
    pads={u:{'const':0,'var':0} for u in order}
    padnames={u:f'HP{i:03}' for i,u in enumerate(order)}
    fdefs,fcalls=filler(start-2)
    guards=[f'HZ{i:03}' for i in range(2,seg)]

    def write(name, text):
        p=gen/(name.upper()+'.PAS')
        p.write_text(text,encoding='ascii')
        return p

    for s in stubs:
        text=[f'unit {s["unit"]}; {{$G+,S-,A-}}','interface']
        if s.get('uses'):
            text+=['uses '+','.join(s['uses'])+';']
        text+=s.get('types',[])
        text+=declarations([x for x in data if x['unit']==s['unit']])
        text += [r['declaration'].rstrip(';')+';' for r in s.get('routines',[])]
        text += ['implementation']+[routine(r) for r in s.get('routines',[])]+['end.']
        files.append(write(s['unit'],'\n'.join(text)))
    for name in guards:
        files.append(write(name,f'unit {name}; {{$G+,S-}} interface procedure Keep; implementation procedure Keep; begin end; end.'))
    if fdefs:
        interface=[d.split(';',1)[0]+';' for d in fdefs]
        files.append(write('HCPAD',f'unit HCPAD; {{$G+,S-}} {{$C {ATTRS[attrs]}}}\ninterface\n'+'\n'.join(interface)+'\nimplementation\n'+'\n'.join(fdefs)+'\nend.'))

    # Inserting a no-data code unit/guard does not change either DS allocation pass.
    visit=[]
    for u in order:
        if u==unit and fdefs:
            visit.append('HCPAD')
        visit += [padnames[u],u]
    visit=guards+visit
    uses=[u for u in reversed(visit) if u!='System']
    groups=['{$G '+name+'}' for name in guards]
    groups+=['{$G '+','.join((['HCPAD'] if fdefs else [])+[unit])+'}']
    groups+=['{$G '+s['unit']+'}' for s in stubs if s['unit']!=unit]
    # Real reconstructed dependencies also remain outside stock-library segments.
    for source in files:
        m=re.search(rb'^\s*unit\s+(\w+)\s*;',source.read_bytes(),re.M|re.I)
        if m:
            name=m.group(1).decode('ascii')
            if name.upper() not in {unit.upper(),*(s['unit'].upper() for s in stubs),*(x.upper() for x in stock)} and name in order:
                groups+=['{$G '+name+'}']
    # Jazz: seg 1 (program) is discardable; a FIXED program would share its segment with FIXED System
    main=['program HHMAIN; {$G+,S-,A-} {$C '+ATTRS[spec.get('main_attributes','discardable')]+'} {$S 65535}',
          'uses '+',\n'.join(','.join(uses[i:i+8]) for i in range(0,len(uses),8))+';',*groups]
    main+=declarations([x for x in data if x['unit']=='program'])
    aliases=[]
    for i,x in enumerate(data):
        symbol=x['name'] if x['unit']=='program' else x['unit']+'.'+x['name']
        aliases.append((f'HA{i:03}',x))
        main += [f'var HA{i:03}: {x["type"]} absolute {symbol};',
                 f'const HS{i:03}=1 div Ord(SizeOf({symbol})={number(x["size"])});']
    main+=['begin']+[f'{g}.Keep;' for g in guards]+fcalls+[f'{padnames[u]}.Touch;' for u in order]
    # Address-taking retains routines without requiring executable test arguments or DS data.
    for keep in spec.get('retain',[]):
        main += [f'if Ofs({keep})=0 then Halt(255);']
    main+=spec.get('statements',[])+['end.']
    mainfile=write('HHMAIN','\n'.join(main))
    fixedfiles=[mainfile,*files]
    history=[]
    for attempt in range(max_passes):
        padfiles=[]
        for u in order:
            p=pads[u]
            text=[f'unit {padnames[u]}; {{$A-,G+,S-}} {{$C {ATTRS[spec.get("pad_attributes","fixed")]}}}','interface']
            if p['const']:
                text+=['const',*typed_padding('HConst',p['const'])]
            if p['var']:
                text+=['var',f'HVar:array[1..{p["var"]}]of byte;']
            touch=[]
            if p['const']:
                touch.append("HConstA[1][0]:=#0;" if p['const']>=256 else "HConstB[0]:=#0;")
            if p['var']:
                touch.append('HVar[1]:=0;')
            text+=['procedure Touch;','implementation','procedure Touch; begin',*touch,'end;','end.']
            padfiles.append(write(padnames[u],'\n'.join(text)))
        passdir=(out/f'pass{attempt}').resolve()
        if not passdir.is_relative_to(allowed):
            raise ValueError('Scratch path escapes build/')
        staged=[*fixedfiles,*padfiles]
        if len({p.name.upper() for p in staged})!=len(staged):
            raise ValueError('Source filename collision in flat BPC staging')
        r=bpc.compile_pas(staged,main='HHMAIN.PAS',
                          options=['-B','-GD',*spec.get('options',[])],out=out/f'pass{attempt}')
        # A host can exit successfully with only RTM's loader banner. The shared
        # wrapper cannot recognise that as a nonzero host error; preserve its log
        # and use its documented DOSBox fallback without retrying Pascal errors.
        host_log=None
        if not r.ok and 'Borland Pascal' not in r.log and 'Error' not in r.log:
            host_log=r.log
            r=bpc.compile_pas([*fixedfiles,*padfiles],main='HHMAIN.PAS',
                              options=['-B','-GD',*spec.get('options',[])],
                              out=out/f'pass{attempt}',backend='dosbox')
        if host_log is not None:
            (r.dir/'host_fallback.log').write_text(host_log,encoding='latin-1')
        (r.dir/'compiler.log').write_text(r.log,encoding='latin-1')
        if not r.ok:
            raise RuntimeError(f'Harness compilation failed in {r.dir}:\n{r.log}')
        modules,publics=mapfile(r.map)
        built=NE.load(r.exe)
        target=next((m for m in modules if m['name'].upper()==unit.upper() and m['kind']=='CODE'),None)
        if not target or (target['seg'],target['start'])!=(seg,start):
            raise ValueError(f'Code placement failed: requested {seg}:{start:04X}, got {target}; inspect {r.map}')
        if built.segments[seg-1].flags & ~0x100 != FLAGS[attrs]:
            raise ValueError('Target source code attributes disagree with spec')
        if fdefs:
            m=next(m for m in modules if m['name'].upper()=='HCPAD')
            if (m['seg'],m['start'],m['length'])!=(seg,2,start-2):
                raise ValueError('Compiled Pascal code prefix length differs from measured template')
        observations=[]
        for alias,x in aliases:
            hits=set(publics.get(alias,[]))
            if len(hits)!=1:
                raise ValueError(f'Cannot measure {x["unit"]}.{x["name"]}: {hits}')
            ds,off=hits.pop()
            if ds!=built.auto_ds:
                raise ValueError('Expected a DS-resident data symbol')
            observations.append(dict(unit=x['unit'],name=x['name'],storage=x['storage'],
                                     actual=off,expected=number(x['offset']),size=number(x['size'])))
        history.append(dict(attempt=attempt,pads=json.loads(json.dumps(pads)),symbols=observations))
        if all(x['actual']==x['expected'] for x in observations):
            lib={}
            for m in modules:
                for name,osegs in stock.items():
                    if m['name'].upper()==name.upper() and m['kind']=='CODE':
                        lib[m['seg']]=sorted(set(lib.get(m['seg'],[])+list(osegs)))
            report=dict(unit=unit,placement=target,oracle=dict(seg=oracle_seg,start=start),attributes=attrs,ds=built.auto_ds,
                        symbols=observations,pads=pads,passes=history,lib=lib,
                        executable=str(r.exe),map=str(r.map),generated=str(gen))
            (out/'harness.json').write_text(json.dumps(report,indent=2)+'\n')
            return Harness(built,r.exe,r.map,seg,start,lib,report)
        # Initialized data moves the base of every variable. Solve that pass first
        # to avoid temporarily allocating the same missing prefix twice.
        phases=('const',) if any(x['storage']=='const' and x['actual']!=x['expected'] for x in observations) else ('var',)
        for storage in phases:
            shift=0
            for u in order:
                anchors=[x for x in observations if x['unit']==u and x['storage']==storage]
                if not anchors:
                    continue
                deltas={x['expected']-x['actual']-shift for x in anchors}
                if len(deltas)!=1:
                    raise ValueError(f'Inconsistent {storage} offsets within {u}: {anchors}')
                delta=deltas.pop()
                pads[u][storage]+=delta
                if pads[u][storage]<0:
                    raise ValueError(f'Cannot move {u} {storage} backward by padding; check ds_order, source sizes, initialized-data end. {anchors}')
                shift+=delta
        if any(x['unit']=='program' and x['actual']!=x['expected'] for x in observations):
            raise ValueError('Program data offsets must be expressed by its declarations')
    raise ValueError(f'DS padding did not converge in {max_passes} passes: {history[-1]}')


def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('spec')
    ap.add_argument('--out')
    args=ap.parse_args()
    h=build_harness(args.spec,args.out)
    print(json.dumps(dict(exe=str(h.path),map=str(h.map),seg=h.seg,start=h.start,lib=h.lib),indent=2))


if __name__=='__main__':
    main()
