"""Whole-program build of JAZZ.EXE from src/ alone, compared with the oracle (never edits src/).

    python tools/build_full.py [--out DIR] [--files DIR] [--json FILE] [--ledger] [--strict]

1. Assemble src/MASIASM.ASM (TASM /ml /m under DOSBox-X with the clock of tools/prove_masiasm.py; the object
   carries the assembly date) and src/BACKGRND.ASM (TASM /ml /m), then compile src/JAZZ.PAS with every src unit
   and both objects: BPC -CP -GD (tools/bpc.py, pinned toolchain). OUT (default build/full) is emptied first,
   so no stale executable is ever read. --files DIR reads src/ from DIR instead (a mirror of a delivery).
2. Compare the built file with the oracle:
   - MZ stub (file bytes before the NE header) - reported separately: the shipped JAZZ.EXE names its DPMI
     loader files rtm.000/dpmi.000 where BPC writes rtm.exe/dpmi16bi.ovl (a packaging step, not compiler
     output; docs/COMPILER.md). Nothing is patched here.
   - NE header and tables (header fields, resident/non-resident names, entries, segment table).
   - Every segment's bytes: the differing ranges (SEG:OFF-OFF), first ones listed.
   - Every unit's CODE module (MAP) at its oracle segment:offset and length (research/data/unitmap.csv).
   - --ledger: every config/ledger/*.json range with tools/compare.py at its built address (the unit module's
     built start + oracle offset in the unit; System by its MAP module; DS ranges at the same offset). Peers are
     all other ledger ranges, which compare.py accepts only while they are themselves identical in this build.
     Prints the class of each range and the count per (ledger class -> full-build class).
Writes OUT/report.json (or --json FILE), a summary on stderr, and the built EXE path last on stdout
(tools/verify.py --full reads it). Exit status: 0 = built (1 = compile/assembly failure); with --strict also 1
when anything except the MZ stub differs.
"""
from __future__ import annotations

import argparse
import csv
import glob
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
import oracle as orc  # noqa: E402
from compare import Binding, compare  # noqa: E402
from harness import mapfile  # noqa: E402
from ne import NE  # noqa: E402

CLOCK_DATE, CLOCK_TIME, STAMP = '07/13/1994', '19:16:02', b'07/13/94 19:16:02'   # tools/prove_masiasm.py


def log(*a):
    print(*a, file=sys.stderr)


def h(x):
    return int(x, 16)


def assemble(src: Path, out: Path) -> list[Path]:
    """MASIASM.OBJ under DOSBox-X with the fixed clock (retried until the stamp is right), BACKGRND.OBJ."""
    rel = 'TASM/TASM.EXE'
    tasm = bpc.BP / rel
    bpc._check(tasm, bpc.CONFIG['bp70']['files'][rel])
    objs = []
    for _ in range(3):
        work = bpc.scratch_dir(out / 'tasm_masi')
        shutil.copy2(tasm, work / 'TASM.EXE')
        shutil.copy2(src / 'MASIASM.ASM', work / 'MASIASM.ASM')
        bpc.run_dosbox(work, [f'DATE {CLOCK_DATE}', f'TIME {CLOCK_TIME}', 'TASM /ml /m MASIASM.ASM > TASM.LOG'])
        obj = work / 'MASIASM.OBJ'
        if obj.is_file() and STAMP in obj.read_bytes():
            objs.append(obj)
            break
    else:
        raise SystemExit('MASIASM.ASM: assembly with the fixed clock failed')
    r = bpc.tasm(src / 'BACKGRND.ASM', options=('/ml', '/m'), out=out / 'tasm_u6')
    if not r.ok:
        raise SystemExit('BACKGRND.ASM: ' + r.log)
    objs.append(r.exe)
    return objs


def runs(diffs, gap=16):
    """Differing offsets -> [(first, last)] merging runs closer than `gap`."""
    out = []
    for i in diffs:
        if out and i - out[-1][1] <= gap:
            out[-1][1] = i
        else:
            out.append([i, i])
    return [tuple(x) for x in out]


def compare_file(b: NE, o: NE) -> dict:
    braw, oraw = b.raw, o.raw
    ne_off = int.from_bytes(oraw[0x3C:0x3E], 'little')
    rep = {}
    stub = [i for i in range(min(ne_off, len(braw))) if braw[i] != oraw[i]]
    rep['mz_stub'] = dict(differing_bytes=len(stub), ranges=[f'{a:04X}-{z:04X}' for a, z in runs(stub)],
                          built=braw[stub[0]:stub[-1] + 1].decode('latin-1') if stub else None,
                          oracle=oraw[stub[0]:stub[-1] + 1].decode('latin-1') if stub else None)
    hdr = {}
    for k in ('nseg', 'auto_ds', 'heap', 'stack', 'flags', 'cs', 'ip', 'ss', 'sp', 'align_shift',
              'nonresident_names', 'resident_names', 'entries', 'modules'):
        bv, ov = getattr(b, k), getattr(o, k)
        if bv != ov:
            hdr[k] = dict(built=bv, oracle=ov)
    if len(braw) != len(oraw):
        hdr['file_len'] = dict(built=len(braw), oracle=len(oraw))
    rep['header'] = hdr
    segs = []
    for i in range(max(b.nseg, o.nseg)):
        bs = b.segments[i] if i < b.nseg else None
        os_ = o.segments[i] if i < o.nseg else None
        row = dict(seg=i + 1)
        if bs is None or os_ is None:
            row['missing'] = 'built' if bs is None else 'oracle'
            segs.append(row)
            continue
        attrs = dict(len=(bs.file_len, os_.file_len), min=(bs.min_alloc, os_.min_alloc), flags=(bs.flags, os_.flags))
        row['attr_diffs'] = {k: v for k, v in attrs.items() if v[0] != v[1]}
        bd, od = bytes(bs.data), bytes(os_.data)
        d = [j for j in range(min(len(bd), len(od))) if bd[j] != od[j]]
        row['differing_bytes'] = len(d) + abs(len(bd) - len(od))
        row['ranges'] = [f'{i + 1}:{a:04X}-{z:04X}' for a, z in runs(d)]
        segs.append(row)
    rep['segments'] = segs
    # everything outside the stub and the segment images (NE tables, relocations): plain byte count
    rep['file_differing_bytes'] = sum(1 for i in range(min(len(braw), len(oraw))) if braw[i] != oraw[i])
    return rep


def unit_rows():
    """unit id -> dict(seg, start, end) over research/data/unitmap.csv code rows (MAIN = the program)."""
    out = {}
    for r in csv.DictReader(open(ROOT / 'research/data/unitmap.csv', encoding='utf-8')):
        if r['kind'] not in ('app', 'masi', 'asm-object', 'rtl', 'winapi') or r['unit_id'] in ('-',):
            continue
        u = 'JAZZ' if r['unit_id'] == 'MAIN' else r['unit_id']
        s, a, z = int(r['seg']), h(r['start']), h(r['end'])
        if u in out:
            out[u]['start'], out[u]['end'] = min(out[u]['start'], a), max(out[u]['end'], z)
        else:
            out[u] = dict(seg=s, start=a, end=z)
    return out


def compare_units(mods, cus):
    code = {}
    for m in mods:
        if m['kind'] == 'CODE':
            code.setdefault(m['name'].upper(), []).append(m)
    rows, where = [], {}
    for u, cu in sorted(cus.items(), key=lambda kv: (kv[1]['seg'], kv[1]['start'])):
        ms = code.get(u.upper(), [])
        row = dict(unit=u, oracle=f"{cu['seg']}:{cu['start']:04X}", oracle_len=cu['end'] + 1 - cu['start'])
        if ms:
            row['built'] = f"{ms[0]['seg']}:{ms[0]['start']:04X}"
            row['built_len'] = sum(x['length'] for x in ms)
            row['ok'] = (ms[0]['seg'], ms[0]['start'], row['built_len']) == (cu['seg'], cu['start'], row['oracle_len'])
            where[u.upper()] = (ms[0]['seg'], ms[0]['start'] - cu['start'])
        else:
            row['built'], row['ok'] = None, False
        rows.append(row)
    return rows, where, code


def classify_ledger(b, o, cus, where, code):
    ledger = []
    for f in sorted(glob.glob(str(ROOT / 'config/ledger/*.json'))):
        d = json.load(open(f, encoding='utf-8'))
        for e in d['entries']:
            s, off = e['oracle'].split(':')
            ledger.append(dict(e, area=d['area'], seg=int(s), off=h(off)))
    sysm = code.get('SYSTEM', [None])[0]

    def unit_of(seg, off):
        return next((u for u, cu in cus.items() if cu['seg'] == seg and cu['start'] <= off <= cu['end']), None)
    placed = []
    for e in ledger:
        if e['seg'] == o.auto_ds:
            placed.append((e, (b.auto_ds, e['off'])))
            continue
        u = unit_of(e['seg'], e['off'])
        if u is None and sysm and e['seg'] == 10:                 # stock System (oracle 10:0002)
            placed.append((e, (sysm['seg'], e['off'] - 2 + sysm['start'])))
        elif u is not None and u.upper() in where:
            bseg, delta = where[u.upper()]
            placed.append((e, (bseg, e['off'] + delta)))
        else:
            placed.append((e, None))
    peers = [Binding(p[0], p[1], e['length'], e['seg'], e['off']) for e, p in placed if p]
    res = []
    for e, p in placed:
        row = dict(name=e['name'], oracle=e['oracle'], length=e['length'], ledger=e['class'], area=e['area'],
                   category=e.get('category'))
        if not p:
            row['full'] = 'UNPLACED'
        else:
            bnd = [x for x in peers if not (x.oseg == e['seg'] and x.ostart == e['off'])]
            r = compare(b, p[0], p[1], e['seg'], e['off'], e['length'], bnd, oracle=o)
            row['built'] = f'{p[0]}:{p[1]:04X}'
            row['full'] = r['cls'] if r['cls'] != 'MISMATCH' else 'RECONSTRUCTED'
            for k in ('first_diff', 'reason'):
                if k in r:
                    row[k] = r[k]
            if r.get('unbound'):
                row['unbound'] = r['unbound'][:4]
        res.append(row)
    lift = {}
    for r in res:
        k = f"{r['ledger']} -> {r['full']}"
        n = lift.setdefault(k, [0, 0])
        n[0] += 1
        n[1] += r['length']
    return res, lift


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--out', default=str(ROOT / 'build/full'))
    ap.add_argument('--files', help='read src/ from this tree instead of the project (a mirror)')
    ap.add_argument('--json', help='write the report here (default OUT/report.json)')
    ap.add_argument('--ledger', action='store_true', help='classify every ledger range from the full build')
    ap.add_argument('--strict', action='store_true', help='exit 1 when anything except the MZ stub differs')
    a = ap.parse_args(argv)
    out = Path(a.out).resolve()
    if (ROOT / 'build').resolve() not in out.parents:
        raise SystemExit(f'--out must be under build/ (it is emptied first): {out}')
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    src = (Path(a.files).resolve() if a.files else ROOT) / 'src'
    objs = assemble(src, out)
    pas = sorted(str(x) for x in src.glob('*.PAS'))
    r = bpc.compile_pas(pas + [str(x) for x in objs], main='JAZZ.PAS', options=['-GD'], out=out / 'bpc')
    rep = dict(src=str(src), compile_ok=r.ok)
    jpath = Path(a.json) if a.json else out / 'report.json'
    if not r.ok:
        rep['log'] = r.log[-2500:]
        jpath.write_text(json.dumps(rep, indent=1, default=str))
        log(r.log[-1500:])
        return 1
    o, b = orc.load(), NE.load(r.exe)
    rep.update(compare_file(b, o))
    mods, _ = mapfile(r.map)
    cus = unit_rows()
    rep['unit_code'], where, code = compare_units(mods, cus)
    if a.ledger:
        rep['ranges'], rep['lift'] = classify_ledger(b, o, cus, where, code)
    jpath.write_text(json.dumps(rep, indent=1, default=str))
    # summary
    st = rep['mz_stub']
    seg_bad = [s for s in rep['segments'] if s.get('differing_bytes') or s.get('attr_diffs') or s.get('missing')]
    unit_bad = [u['unit'] for u in rep['unit_code'] if not u['ok']]
    log(f"[build_full] {r.exe}")
    log(f"[build_full] NE header/tables: {'identical' if not rep['header'] else ', '.join(rep['header'])}")
    log(f"[build_full] segments: {len(rep['segments']) - len(seg_bad)}/{len(rep['segments'])} identical"
        + ''.join(f"\n    seg {s['seg']}: {s.get('missing') or s.get('attr_diffs') or ''} "
                  f"{s.get('differing_bytes', '')} B in {', '.join(s.get('ranges', [])[:8])}" for s in seg_bad))
    log(f"[build_full] unit code modules at oracle addresses: {len(rep['unit_code']) - len(unit_bad)}/"
        f"{len(rep['unit_code'])}" + (f" (misplaced: {', '.join(unit_bad)})" if unit_bad else ''))
    log(f"[build_full] MZ stub (packaging, reported apart): {st['differing_bytes']} B differ"
        + (f" at {', '.join(st['ranges'])}: built {st['built']!r} / oracle {st['oracle']!r}" if st['ranges'] else ''))
    stub_bytes = st['differing_bytes']
    rest = rep['file_differing_bytes'] - stub_bytes
    log(f"[build_full] file: {rep['file_differing_bytes']} differing bytes, {rest} outside the MZ stub"
        + (f"; lengths {rep['header']['file_len']}" if 'file_len' in rep['header'] else ''))
    if a.ledger:
        for k, (n, nb) in sorted(rep['lift'].items()):
            log(f"[build_full] ledger {k}: {n} ranges, {nb} B")
    print(r.exe)
    return 1 if a.strict and (rest or 'file_len' in rep['header']) else 0


if __name__ == '__main__':
    sys.exit(main())
