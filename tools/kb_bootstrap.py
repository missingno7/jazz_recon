#!/usr/bin/env python3
"""kb_bootstrap.py - one-time seeding of kb/*.csv from primary evidence already in the repo.

Writes kb/symbols.csv, kb/terms.csv, kb/types.csv, kb/xref.csv. Refuses to overwrite
existing files unless --force (the KB is curated by hand after seeding).

Inputs: JAZZ.EXE HH94 (imports, strings), Borland RTL sources (import names),
LBM.EXE TDInfo, research/data/masi_correspondence.csv, research/data/uge_event_enums.txt,
research/data/level_names.csv (tools/levelnames.py), EPICTEST PLAY2.EXE.
"""
import argparse
import collections
import csv
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kb  # noqa: E402

KB = kb.ROOT


def w(name, rows):
    p = os.path.join(KB, name + '.csv')
    with open(p, 'w', newline='', encoding='utf-8') as f:
        d = csv.DictWriter(f, fieldnames=kb.HEADERS[name])
        d.writeheader()
        for r in rows:
            d.writerow({k: r.get(k, '') for k in kb.HEADERS[name]})
    print(f'{p}: {len(rows)} rows')


def sym(loc, kind, name, tier, ev, unit='', sig='', alt='', note=''):
    return dict(loc=loc, kind=kind, name=name, unit=unit, signature=sig, tier=tier, evidence=ev, alt=alt, note=note)


def imports():
    rows = []
    sysn = {}
    for line in open('C:/tools/bp701/RTL/SYSTEM.PAS', encoding='latin-1'):
        m = re.match(r"procedure (\w+); far;\s*external '(\w+)' index \$([0-9A-F]+);", line.strip())
        if m:
            sysn[(m.group(2), int(m.group(3), 16))] = m.group(1)
    w_ = open('C:/tools/bp701/RTL/WINAPI.PAS', encoding='latin-1').read()
    win = {}
    for f, n in re.findall(r"^(?:function|procedure)\s+(\w+);\s*external\s+'KERNEL'\s+index\s+(\d+);", w_, re.M):
        win.setdefault(int(n), f)
    used = [('KERNEL', n) for n in (15, 17, 18, 19, 21, 91, 114, 132, 171, 174, 175, 176, 177, 181, 182, 184, 185, 193)] + \
           [('RTM', n) for n in (5, 6, 21)]
    for mod, n in used:
        if (mod, n) in sysn:
            rows.append(sym(f'{mod}.{n}', 'import', sysn[(mod, n)], 'ORIG', 'S09:RTL/SYSTEM.PAS', unit='System',
                            note='declared in System (BP 7.01 RTL)'))
        else:
            rows.append(sym(f'{mod}.{n}', 'import', win[n], 'ORIG', 'S09:RTL/WINAPI.PAS', unit='WinAPI',
                            note='WinAPI/WinProcs declaration; the NE records only the ordinal, so the declaring unit is not proven'))
    return rows


def lbm():
    import tdinfo
    r = tdinfo.parse('assets/universal game editor/LBM.EXE')
    segmod = {0x0000: 'ReadLBMTest', 0x0087: 'VGA29', 0x00A4: 'Crt', 0x0106: 'System'}
    rows, types = [], []
    for s in r['symbols']:
        n, cls = s['name'], s['cls']
        if cls == 'TYPEDEF':
            types.append(dict(type=f'LBM.{n}', member='', offset='', size='', ptype='unknown', name=n, tier='ORIG',
                              evidence='S05:TDInfo TYPEDEF', note='type name from LBM.EXE debug symbols; layout not decoded yet'))
            continue
        if not kb.IDENT_RE.match(n):
            continue
        if cls == 'STATIC':
            kind = 'proc' if s['type_id'] == 35 else 'var'
            loc = f"LBM:{s['seg']:04X}:{s['off']:04X}"
            unit = segmod.get(s['seg'], '')
        else:
            kind = 'const' if cls == 'CONSTANT' else 'var'
            loc, unit = '-', ''
        note = {'AUTO': 'local variable', 'CONSTANT': 'constant'}.get(cls, '')
        rows.append(sym(loc, kind, n, 'ORIG', 'S05:TDInfo ' + cls, unit=unit, note=note))
    # drop exact duplicate located entries
    seen, out = set(), []
    for x in rows:
        k = (x['loc'], x['kind'], x['name'])
        if k not in seen:
            seen.add(k)
            out.append(x)
    return out, types


MASI_NAMES = {   # Jazz loc: (name, tier, signature, note)
    '21DB': ('AllocMem', 'IMPL', '(Size: Longint): Pointer; far', 'DPMI: WinAPI.GlobalAllocPtr(2, Size); real mode: INT 21h AH=48h'),
    '2208': ('DisposeMem', 'IMPL', '(var P: Pointer); far', 'frees if not nil; DPMI: GlobalFreePtr; real mode: INT 21h AH=49h'),
    '2235': ('AddPtr', 'IMPL', '(P: Pointer; Ofs: Longint): Pointer; far', 'DPMI: selector arithmetic with SelectorInc; real mode: linear normalisation'),
    '2686': ('FreeDosMem', 'IMPL', '(P: Pointer); far', 'DPMI: GlobalDosFree(Seg(P^))'),
    '248F': ('InitDriver', 'PROV', 'far; 12 param bytes', 'driver load/initialise: DOS memory, selectors, code alias, calls stub fn 0'),
    '2625': ('DoneDriver', 'PROV', 'far; no params', 'frees DOS blocks and selectors, calls stub fn 1'),
    '280E': ('LoadPsm', 'IMPL', 'far; 12 param bytes', 'PSM loader: compares the chunk IDs in DS:0AB8 (PSM FILE, SONG, DSAM, ...)'),
    '2FF1': ('FreePsm', 'PROV', 'far; 4 param bytes', 'pairs with LoadPsm (frees what it allocated)'),
    '31D7': ('MasiUnitInit', 'IMPL', 'unit initialization part', 'clears DS:78C2..78C7; called from program startup 1:0016'),
}


def masi():
    rows, xref = [], []
    rows.append(sym('9:21DB-31E8', 'unit', 'MASI', 'PROV', 'S01:banner "Generic MASI Interface Routines v1.14a" ; S20:doc 12',
                    note='file/unit name unknown; MASI = Jensen\'s library name (ORIG term), unit identifier provisional'))
    rows.append(sym('9:31E9-375E', 'data', 'MasiObj', 'PROV', 'S20:doc 12', unit='MASI', note='{$L} TASM object: banner, code variables, 39 routines'))
    rows.append(sym('9:31E9', 'data', 'MasiBanner', 'PROV', 'S01', unit='MASI',
                    note="text 'Generic MASI Interface Routines v1.14a' 'Copyright 1992,93,94 Joshua C. Jensen' 'Compiled on: 07/13/94 19:16:02'"))
    rows.append(sym('9:3255', 'data', 'MasiCodeVars', 'PROV', 'S20:doc 12', unit='MASI', note='code-segment variables; 3273 = code alias selector (Jazz only)'))
    for r in csv.DictReader(open('research/data/masi_correspondence.csv', encoding='utf-8')):
        j, p = r['jazz'], r['play2']
        if j.startswith('9:') and j[2:] not in ('31E9', '3255'):
            off = j[2:]
            if off in MASI_NAMES:
                n, t, sig, note = MASI_NAMES[off]
            else:
                fn = None
                n, t, sig, note = f'P9_{off}', 'PROV', '', r['role'] or ''
            if r['via'] == 'order+fn' and off not in MASI_NAMES:
                tk = [x for x in re.findall(r'f(\d+)', r['role'] or '')]
            kind = 'proc'
            rows.append(sym(j, kind, n, t, 'S20:doc 12' + (' ; S10' if p != '-' else ''), unit='MASI', sig=sig, note=note))
        if j != '-' and p != '-':
            rel = 'same-code' if r['grade'] in ('EXACT', 'RELOC', 'LAYOUT', 'MODEL', 'FIELD/CONST') else 'same-role'
            xref.append(dict(a=j, b=f'PLAY2:0126:{p}', relation=rel, evidence='S20:research/data/masi_correspondence.csv ; S10',
                             note=f"grade {r['grade']} ratio {r['ratio']} via {r['via']}"))
    # driver-function stubs: name by function number
    import masipairs as mp  # noqa: E402
    import routinemap as rm  # noqa: E402
    import masimap as mm  # noqa: E402
    J = rm.load_ne(mm.JAZZ, 9)
    mp.refine(J, 0x3275, 0x375F)
    for s, e in rm.routines(J, 0x3275, 0x375F):
        txt = [t[4] for t in rm.tokens(J, s, e)]
        fns = [int(m.group(1), 0) for x in txt for m in [re.match(r'mov bx, (0x[0-9a-f]+|\d+)$', x)] if m]
        if fns and any(x.startswith('lcall [') for x in txt) and e - s <= 40:
            for x in rows:
                if x['loc'] == f'9:{s:04X}' and x['tier'] == 'PROV' and x['name'].startswith('P9_'):
                    x['name'], x['tier'] = f'DrvFn{fns[0]:02d}', 'IMPL'
                    x['note'] = f'stub: MOV BX,{fns[0]}; CALL FAR [driver entry]'
    rows += [
        sym('DS:78C2', 'var', 'V78C2', 'PROV', 'S20:doc 12', unit='MASI', note='word; cleared by init; compared with 0/2 (driver state?)'),
        sym('DS:78C4', 'var', 'V78C4', 'PROV', 'S20:doc 12', unit='MASI', note='pointer; DOS block freed in DoneDriver'),
        sym('DS:0AAE', 'tconst', 'C0AAE', 'PROV', 'S20:doc 12', unit='MASI', note='array[0..8] of Boolean (all True); identical in PLAY2'),
        sym('DS:0AB8', 'tconst', 'PsmChunkIds', 'IMPL', 'S01 ; S10 ; S20:doc 12', unit='MASI',
            note='13 x array[1..4] of Char after the 8-char signature: PSM FILE CMNT DSMP PBOD SDFT SONG TITL DATE DSAM OPLH NCHN PATT TITL'),
        sym('1:3F30', 'func', 'GlobalAllocPtr', 'ORIG', 'S09:RTL/WINAPI.PAS:269', unit='WinAPI', sig='(Flags: Word; Bytes: Longint): Pointer; far'),
        sym('1:3F4B', 'func', 'GlobalFreePtr', 'ORIG', 'S09:RTL/WINAPI.PAS', unit='WinAPI', sig='(P: Pointer): THandle; far'),
    ]
    return rows, xref


def units():
    # HH94 program startup 1:0002.. (init order)
    order = [('10:0007', 'System', 'ORIG', 'S09'), ('9:376C', 'Crt', 'ORIG', 'S09 ; S20:doc 07 (stock Crt)'),
             ('6:3CD7', None, None, None), ('9:31D7', 'MASI', None, None), ('6:2CB1', None, None, None),
             ('7:38A2', None, None, None), ('7:3530', None, None, None), ('6:0994', None, None, None),
             ('5:8F79', None, None, None), ('4:129C', None, None, None), ('2:7AB3', None, None, None)]
    rows = []
    for i, (loc, name, tier, ev) in enumerate(order):
        if name in ('MASI', 'System', 'Crt'):
            continue        # MASI: MASI_NAMES; System/Crt: tools/kb_import/gen_rtl.py (InitTurbo, CrtUnitInit)
        if name:
            rows.append(sym(loc, 'label', f'{name}Init', tier, ev, unit=name, note=f'unit initialisation #{i} in program startup 1:0002'))
        else:
            seg, off = loc.split(':')
            rows.append(sym(loc, 'label', f'Init{seg}_{off}', 'PROV', 'S20:doc 07', note=f'unit initialisation #{i} in program startup; unit name unknown'))
    rows.append(sym('1:003E', 'label', 'MainBody', 'IMPL', 'S20:doc 07', note='program begin..end: calls 1:2500 and 2:76C4'))
    return rows


def terms():
    T = []
    # UGE G_EDIT enums
    txt = open('research/data/uge_event_enums.txt', encoding='utf-8').read().splitlines()
    intel = [(int(m.group(1)), m.group(2).strip()) for l in txt for m in [re.match(r'intel\s+(\d+): (.*)', l)] if m]
    lv = list(csv.DictReader(open('research/data/level_names.csv', encoding='utf-8')))
    mv = collections.defaultdict(collections.Counter)
    for r in lv:
        if r['table'] == 'event' and r['movement']:
            mv[int(r['movement'])][r['name'].strip().lower()] += 1
    for k, t in intel:
        T.append(dict(domain='uge-intel', key=k, term=t, tier='ORIG', evidence='S03:G_EDIT.EXE@0xCD39 string[30] table',
                      note='1993 editor; text truncated to 30 chars by the original table'))
    for k in sorted(set(mv) | {k for k, _ in intel}):
        labels = ', '.join(f'{n}({c})' for n, c in mv[k].most_common(5)) if k in mv else ''
        g = dict(intel).get(k)
        if g and g != 'nothing':
            T.append(dict(domain='movement', key=k, term=g, tier='XBIN',
                          evidence='S03:uge-intel ; S08:level event names' if labels else 'S03:uge-intel',
                          note=('designer labels of events with this id: ' + labels) if labels else 'no Jazz level uses it'))
        elif labels:
            T.append(dict(domain='movement', key=k, term=mv[k].most_common(1)[0][0], tier='IMPL', evidence='S08:research/data/level_names.csv',
                          note='term = most frequent designer label; labels: ' + labels))
    items = [l for l in txt if re.match(r'\s+\d+: ', l)]
    blocks, cur = [], []
    for l in txt:
        if l.startswith('# table'):
            cur = []
            blocks.append(cur)
        elif re.match(r'\s+\d+: ', l) and blocks:
            cur.append(l.split(':', 1)[1].strip())
    if blocks:
        for i, t in enumerate(blocks[0][:9]):
            T.append(dict(domain='uge-item', key=i, term=t, tier='ORIG', evidence='S03:G_EDIT.EXE@0xD040 string[20] table'))
        for i, t in enumerate(blocks[1][:4] if len(blocks) > 1 else []):
            T.append(dict(domain='uge-background', key=i, term=t, tier='ORIG', evidence='S03:G_EDIT.EXE@0xD0FD'))
        for i, t in enumerate(blocks[2][:7] if len(blocks) > 2 else []):
            T.append(dict(domain='uge-weapon', key=i, term=t, tier='ORIG', evidence='S03:G_EDIT.EXE@0xD151'))
    # level name tables (designer vocabulary)
    sn = collections.Counter(r['name'].strip() for r in lv if r['table'] == 'sound')
    for n, c in sorted(sn.items()):
        if re.match(r'^[A-Z0-9_]+$', n):
            T.append(dict(domain='sample', key=n, term=n, tier='ORIG', evidence='S08:level sound map', note=f'used by {c} level files'))
    mu = collections.Counter(r['name'].strip().lower() for r in lv if r['table'] == 'music')
    for n, c in sorted(mu.items()):
        if re.match(r'^[a-z0-9_]+\.psm$', n):
            T.append(dict(domain='music-file', key=n, term=n, tier='ORIG', evidence='S08:level music field', note=f'{c} level files'))
    for tbl, desc in (('event', 'event names (string[15], 127 per level)'), ('anim', 'animation names (string[15], 128 per level)'),
                      ('bullet', 'bullet/attack names (string[20], 32 per level)'), ('levelblock', 'level-block names (string[8], 16)')):
        c = collections.Counter(r['name'].strip() for r in lv if r['table'] == tbl)
        T.append(dict(domain='name-table', key=tbl, term=desc, tier='ORIG', evidence='S08:research/data/level_names.csv',
                      note=f'{len(c)} distinct names over all versions; raw table cited, not copied'))
    # PSM
    for i, c in enumerate('PSM FILE,CMNT,DSMP,PBOD,SDFT,SONG,TITL,DATE,DSAM,OPLH,NCHN,PATT,TITL'.split(',')):
        T.append(dict(domain='psm-chunk', key=i, term=c, tier='ORIG', evidence='S01:DS:0AB8 ; S10', link='DS:0AB8'))
    cmds = ['#EOS', 'PlayPatt', 'PlayRang', 'JumpLoop', 'JumpLine', 'ChanFlip', 'Transpos', 'SetSpeed', 'SetBPM', 'SampType',
            'SMapBlok', 'SMapSing', 'SMapTabl', 'ChangPan', 'ChanVol']
    for i, c in enumerate(cmds):
        T.append(dict(domain='psm-command', key=i, term=c, tier='ORIG', evidence='S10:PLAY2 DS:0002 string[8] table (main program)',
                      note='command names of PSM order-list opcodes as Jensen\'s player prints them; Jazz has no such table'))
    for f in ['BONUS.000', 'BONUS.0SC', 'BONUSMAP.0', 'CHEAT.0SC', 'CONFIG.000', 'CONTINUE.0SC', 'DEAD.0SC', 'END.0SC', 'ENDING.000',
              'FONTS.000', 'HELPME.EXE', 'INSTRUCT.0SC', 'MAINCHAR.000', 'MDRV000D.MUS', 'MENU.000', 'MENUSNG.PSM', 'ORDER.0SC',
              'PANEL.000', 'SOUNDCRD.INF', 'SOUNDS.000', 'STARTUP.0SC', 'rtm.000', 'dpmi.000']:
        T.append(dict(domain='file', key=f, term=f, tier='ORIG', evidence='S01:string in JAZZ.EXE'))
    T.append(dict(domain='library', key='MASI', term='Generic MASI Interface Routines v1.14a', tier='ORIG', evidence='S01:9:31E9 banner',
                  link='9:21DB-31E8'))
    T.append(dict(domain='library', key='GameSystem', term='Game System by Digital Dimensions', tier='ORIG', evidence='S01:NE module description ; S04',
                  note="engine name ({$D} directive); G_MAIN also 'gamepackage v 3.00'"))
    return T


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--force', action='store_true')
    a = ap.parse_args()
    for n in ('symbols', 'terms', 'types', 'xref'):
        if os.path.exists(os.path.join(KB, n + '.csv')) and not a.force:
            raise SystemExit(f'kb/{n}.csv exists; use --force to reseed (destroys curation)')
    s_imp = imports()
    s_lbm, t_lbm = lbm()
    s_masi, x_masi = masi()
    w('symbols', units() + s_masi + s_imp + s_lbm)
    w('xref', x_masi)
    w('terms', terms())
    w('types', t_lbm)


if __name__ == '__main__':
    main()
