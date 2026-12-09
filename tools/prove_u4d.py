"""Proof for the Jazz unit U4D (JAZZ.EXE 4:3756-3D23: animation chain queueing and hit tests).

Builds probes/harness/u4d.json (src/U4D.PAS at 4:3756, unit variables at DS:3DCC-3DD3; the stub unit
probes/stub/u4d/U6_3CD7.PAS stands for the unreconstructed unit U6_3CD7 owning the animation table, sprite size tables
and draw list) and compares every routine strictly (tools/compare.py). System is bound as a whole.

    python tools/prove_u4d.py [--work DIR] [--files DIR]
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u4d.json'
ROUTINES = [  # name, oracle offset in seg 4, length
    ('QueueAnim.Step', 0x3756, 316), ('QueueAnim', 0x3892, 17),
    ('AnimHitsRectA.Step', 0x38A3, 290), ('AnimHitsRectA', 0x39C5, 60),
    ('AnimHitsRectB.Step', 0x3A01, 284), ('AnimHitsRectB', 0x3B1D, 60),
    ('SetAnimBox', 0x3B59, 146),
    ('AnimHitsBox.Step', 0x3BEB, 265), ('AnimHitsBox', 0x3CF4, 48),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4d'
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
    # System is the stock BP 7.01 unit, proven identical to oracle 10:0002 (tools/prove_library.py): bind it as a
    # whole. Crt sits elsewhere than at 9:375F in this build, so its calls bind by content only (NoSound is too short).
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U4D.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
