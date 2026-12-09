"""Proof for the Jazz unit SprComp (JAZZ.EXE 4:0002-0512: bitmap scaling and sprite-to-code compilers).

Builds probes/harness/u4a.json (src/SPRCOMP.PAS at 4:0002; the real unit src/GLOBALS.PAS owns the DS tables read by the
compilers and Fatal; CompileStoreSprite's two Fatal calls stay unbound: Fatal sits at another CS offset in the harness) and compares every routine strictly (tools/compare.py). System is bound as a whole.

    python tools/prove_u4a.py [--work DIR] [--files DIR]
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u4a.json'
ROUTINES = [  # name, oracle offset in seg 4, length
    ('ScaleBitmap', 0x0002, 167),
    ('CompileLatchSprite', 0x00A9, 474),
    ('CompileStoreSprite', 0x0283, 333),
    ('CompileBitmap', 0x03D0, 323),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4a'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']]
    h = build_harness(spec, out=work / 'harness')
    mods, _ = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'SprComp.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
