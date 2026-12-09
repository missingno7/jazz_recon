#!/usr/bin/env python3
"""gen_rtl.py - put the exactly placed BP 7.01 RTL labels (System seg 10, Crt seg 9) into kb/symbols.csv.

Inputs: research/data/rtl_system_labels.csv, rtl_crt_labels.csv (tools/rtlobj.py), the TASM listings
in ASMDIR, the RTL sources (comments, PUBLIC lists).  Replaces every existing symbol row located in
segment 10 or in Crt's range of segment 9; other rows are kept.  Same-location labels collapse into
one row (first label chosen, others in alt).

  python -P tools/kb_import/gen_rtl.py ASMDIR
"""
import collections
import csv
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import kb  # noqa: E402

RTL = 'C:/tools/bp701/RTL'
CRT_LO, CRT_HI = 0x375F, 0x3D99


def calls():
    """far references from code outside the RTL: loc -> count"""
    from neinfo import parse
    b, r = parse(os.path.join(ROOT, 'assets/dos_v1.3_hh94/JAZZ.EXE'))
    c = collections.Counter()
    for sn, s in enumerate(r['segments'], 1):
        if s['type'] != 'CODE' or sn == 10:
            continue
        for x in s['relocs']:
            if x['tgt'] != 'INTERNALREF':
                continue
            if sn == 9 and x['off'] >= CRT_LO:
                continue
            ts, to = x['a'], x['b']
            if ts == 10 or (ts == 9 and CRT_LO <= to <= CRT_HI):
                c[f'{ts}:{to:04X}'] += 1
    return c


def src_info(mod):
    """(publics, {label: comment}, {label: 'data'|'code'}) from the .ASM source"""
    L = open(os.path.join(RTL, mod + '.ASM'), encoding='latin-1').read().split('\n')
    pub, com, kind = set(), {}, {}
    for i, s in enumerate(L):
        t = s.split(';', 1)[0].strip()
        m = re.match(r'^PUBLIC\s+(.*)$', t, re.I)
        if m:
            pub.update(x.strip() for x in m.group(1).split(',') if x.strip())
            continue
        m = re.match(r'^([A-Za-z_?$][\w?$@]*)\s*(:|\s+PROC\b|\s+LABEL\b|\s+D[BWDQT]\b)', t, re.I)
        if not m:
            continue
        name = m.group(1)
        kind[name] = 'data' if re.match(r'\s+D[BWDQT]', m.group(2), re.I) else 'code'
        j, cs = i - 1, []
        while j >= 0 and (not L[j].strip() or L[j].strip().startswith(';')):
            if L[j].strip().startswith(';'):
                cs.insert(0, L[j].strip(' ;\t\r'))
            elif cs:
                break
            j -= 1
        if cs:
            com[name] = ' '.join(' '.join(cs).split())
    return pub, com, kind


def main():
    c = calls()
    rows = []
    for f, unit in (('research/data/rtl_system_labels.csv', 'System'), ('research/data/rtl_crt_labels.csv', 'Crt')):
        for x in csv.DictReader(open(os.path.join(ROOT, f), encoding='utf-8')):
            rows.append(dict(x, unit=unit))
    info = {}
    bylocKind = collections.OrderedDict()
    for x in rows:
        mod = x['module']
        if mod not in info:
            info[mod] = src_info(mod)
        pub, com, kind = info[mod]
        k = 'data' if kind.get(x['label']) == 'data' else ('proc' if x['label'] in pub else 'label')
        bylocKind.setdefault((x['loc'], k), []).append(x)
    out = []
    for (loc, k), xs in bylocKind.items():
        mod = xs[0]['module']
        pub, com, _ = info[mod]
        first = next((x for x in xs if x['label'] in pub), xs[0])
        alt = ' '.join(f"{x['label']}(ORIG S09)" for x in xs if x is not first)
        n = c.get(loc, 0)
        note = f"{mod}.ASM +{first['objoff']}"
        if com.get(first['label']):
            note += '; ' + com[first['label']].replace('\t', ' ')
        if n:
            note += f'; {n} far refs from game code'
        out.append(dict(loc=loc, kind=k, name=first['label'], unit=xs[0]['unit'], signature='', tier='ORIG',
                        evidence=f"S09:RTL/{mod}.ASM ; S20:tools/rtlobj.py exact object placement", alt=alt, note=note))
    # Crt Pascal part (CRT.PAS), verified by disassembly
    out.append(dict(loc='9:375F', kind='proc', name='Break', unit='Crt', signature='procedure Break;', tier='ORIG',
                    evidence='S09:RTL/CRT.PAS ; S20:disassembly (calls HaltTurbo with 255)', alt='',
                    note='CRT.PAS implementation: Halt(255); installed as Ctrl-Break handler by the object code'))
    out.append(dict(loc='9:376C', kind='label', name='CrtUnitInit', unit='Crt', signature='', tier='IMPL',
                    evidence='S09:RTL/CRT.PAS ; S20:disassembly', alt='',
                    note='initialization section of unit Crt (unnamed in source): Initialize; AssignCrt(Input); Reset(Input); '
                         'AssignCrt(Output); Rewrite(Output); unit init #1 in program startup 1:0002'))
    out.append(dict(loc='9:375F-3D99', kind='unit', name='Crt', unit='', signature='', tier='ORIG',
                    evidence='S09:RTL/CRT.PAS ; S20:tools/rtlobj.py', alt='',
                    note='stock BP 7.01 Crt: Pascal part 375F-379B, CRT.OBP 379C-3D99 (byte-exact except fixups)'))
    out.append(dict(loc='10:0000-1C18', kind='unit', name='System', unit='', signature='', tier='ORIG',
                    evidence='S09:RTL/SYSTEM.PAS ; S20:tools/rtlobj.py', alt='',
                    note='stock BP 7.01 System (DPMI): 24 objects in {$L} order fill the segment from 0002; no Pascal code linked'))
    out.append(dict(loc='DS:F484', kind='var', name='Input', unit='System', signature='Input: Text', tier='ORIG',
                    evidence='S09:RTL/SYSTEM.PAS ; S20:Crt init 9:3772', alt='', note='256-byte TextRec'))
    out.append(dict(loc='DS:F584', kind='var', name='Output', unit='System', signature='Output: Text', tier='ORIG',
                    evidence='S09:RTL/SYSTEM.PAS ; S20:Crt init 9:3786', alt='', note='256-byte TextRec'))
    newlocs = {(r['loc'], r['kind']) for r in out}

    def is_rtl(r):
        loc = r['loc']
        if (loc, r['kind']) in newlocs:
            return True
        m = re.match(r'^(\d+):([0-9A-F]{4})', loc)
        if not m:
            return False
        s, o = int(m.group(1)), int(m.group(2), 16)
        return s == 10 or (s == 9 and CRT_LO <= o <= CRT_HI)
    p = os.path.join(ROOT, 'kb', 'symbols.csv')
    old = list(csv.DictReader(open(p, encoding='utf-8')))
    kept = [r for r in old if not is_rtl(r)]
    with open(p, 'w', newline='', encoding='utf-8') as fh:
        w = csv.DictWriter(fh, fieldnames=kb.HEADERS['symbols'])
        w.writeheader()
        w.writerows(kept + out)
    print(f'symbols: removed {len(old) - len(kept)}, added {len(out)}, total {len(kept) + len(out)}')


if __name__ == '__main__':
    main()
