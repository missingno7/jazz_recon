"""Proof for the Jazz unit U6_0994 (JAZZ.EXE 6:0002-2221: palette animation, scroll helpers, sprite-strip object).

Assembles src/U6_0994.ASM with the pinned TASM 3.2 (`/ml /m`), builds probes/harness/u6_0994.json (src/U6_0994.PAS at
6:0002 followed by the object, variables anchored at DS:369C-39CB) and compares every routine strictly
(tools/compare.py). System is bound as a whole, sibling routines are peers.

    python tools/prove_u6_0994.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = sys.argv[sys.argv.index('--spec') + 1] if '--spec' in sys.argv else 'probes/harness/u6_0994.json'
ROUTINES = [  # name, oracle offset in seg 6 (literal pool included), length
    ('P6_0002', 0x0002, 1499), ('P6_05DD', 0x05DD, 471), ('P6_07B4', 0x07B4, 448), ('P6_0974', 0x0974, 32),
    ('UnitInit', 0x0994, 32),
]
OBJ_ROUTINES = [
    ('P6_09B4', 0x09B4, 677), ('P6_0C59', 0x0C59, 72), ('P6_0CA1', 0x0CA1, 56),
    ('P6_0CD9', 0x0CD9, 655), ('P6_0F68', 0x0F68, 56), ('P6_0FA0', 0x0FA0, 73),
    ('P6_0FE9', 0x0FE9, 383), ('P6_1168', 0x1168, 72), ('P6_11B0', 0x11B0, 56),
    ('P6_11E8', 0x11E8, 373), ('P6_135D', 0x135D, 56), ('P6_1395', 0x1395, 73),
    ('P6_13DE', 0x13DE, 827), ('P6_1719', 0x1719, 72), ('P6_1761', 0x1761, 56),
    ('P6_1799', 0x1799, 696), ('P6_1A51', 0x1A51, 64), ('P6_1A91', 0x1A91, 85),
    ('P6_1AE6', 0x1AE6, 842), ('P6_1E30', 0x1E30, 82), ('P6_1E82', 0x1E82, 66),
    ('P6_1EC4', 0x1EC4, 704), ('P6_2184', 0x2184, 69), ('P6_21C9', 0x21C9, 89),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6_0994'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / 'src' / 'U6_0994.ASM'
    t = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'tasm')
    if not t.ok:
        raise SystemExit('TASM failed:\n' + t.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(t.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    # U6_2CB1 is the landed unit (tools/prove_u6_2cb1.py proves MoveBytes and SetStartAddrSync STRICT EXACT); the
    # smart-linked routines are bound by explicit bindings, verified byte- and relocation-identical in this build.
    def public(name):
        (seg, off), = pubs[name.upper()]
        return seg, off
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2),
            Binding(*public('MoveBytes'), 28, 6, 0x2683),
            Binding(*public('SetStartAddrSync'), 39, 6, 0x27C8)]
    allr = [(n, o, l) for n, o, l in ROUTINES + OBJ_ROUTINES]
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in allr]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U6_0994.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(allr, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
