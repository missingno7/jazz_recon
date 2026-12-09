"""Proof for the Jazz unit Backgrnd (JAZZ.EXE 6:0002-2221: palette animation, scroll helpers, sprite-strip object).

Assembles src/BACKGRND.ASM with the pinned TASM 3.2 (`/ml /m`), builds probes/harness/u6_0994.json (src/BACKGRND.PAS at
6:0002 followed by the object, variables anchored at DS:369C-36B1) and compares every routine strictly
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
    ('AnimateLevelPalette', 0x0002, 1499), ('DrawBackgroundWater', 0x05DD, 471), ('DrawBackgroundGradient', 0x07B4, 448), ('RedrawBackground', 0x0974, 32),
    ('UnitInit', 0x0994, 32),
]
OBJ_ROUTINES = [
    ('ColumnCoreDark', 0x09B4, 677), ('RightStripDark', 0x0C59, 72), ('LeftStripDark', 0x0CA1, 56),
    ('RowCoreDark', 0x0CD9, 655), ('TopStripDark', 0x0F68, 56), ('BottomStripDark', 0x0FA0, 73),
    ('ColumnCorePlain', 0x0FE9, 383), ('RightStripPlain', 0x1168, 72), ('LeftStripPlain', 0x11B0, 56),
    ('RowCorePlain', 0x11E8, 373), ('TopStripPlain', 0x135D, 56), ('BottomStripPlain', 0x1395, 73),
    ('ColumnCoreGradient', 0x13DE, 827), ('RightStripGradient', 0x1719, 72), ('LeftStripGradient', 0x1761, 56),
    ('RowCoreGradient', 0x1799, 696), ('TopStripGradient', 0x1A51, 64), ('BottomStripGradient', 0x1A91, 85),
    ('ColumnCoreWater', 0x1AE6, 842), ('RightStripWater', 0x1E30, 82), ('LeftStripWater', 0x1E82, 66),
    ('RowCoreWater', 0x1EC4, 704), ('TopStripWater', 0x2184, 69), ('BottomStripWater', 0x21C9, 89),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6_0994'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / 'src' / 'BACKGRND.ASM'
    t = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'tasm')
    if not t.ok:
        raise SystemExit('TASM failed:\n' + t.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(t.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    # Vga is the landed unit (tools/prove_u6_2cb1.py proves MoveBytes and SetStartAddrSync STRICT EXACT); the
    # smart-linked routines are bound by explicit bindings, verified byte- and relocation-identical in this build.
    def public(name):
        (seg, off), = pubs[name.upper()]
        return seg, off
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2),
            Binding(*public('MoveBytes'), 28, 6, 0x2683),
            Binding(*public('SetStartAddrSync'), 39, 6, 0x27C8)]
    allr = [(n, o, l) for n, o, l in ROUTINES + OBJ_ROUTINES]
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in allr]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Backgrnd.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(allr, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
