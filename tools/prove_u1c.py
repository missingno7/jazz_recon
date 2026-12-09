"""Proof for the Jazz unit Clock (JAZZ.EXE 1:3DF7-3F2F: timer, INT 8 handler and its install/remove).

Builds probes/harness/u1c.json (src/CLOCK.PAS built in segment 2 at offset 3DF7 = oracle 1:3DF7, unit variables at
DS:3E42-3E5B, typed const DS:079A; Audio, Globals and MASI are harness stubs: their code is not reconstructed or
their data not yet split) and compares every routine strictly (tools/compare.py). System is bound as a whole;
Dos (SetIntVec/GetIntVec) is bound by content.

    python tools/prove_u1c.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = 'probes/harness/u1c.json'
OSEG = 1
ROUTINES = [  # name, oracle offset in seg 1, length
    ('TimerInt', 0x3DF7, 139), ('StartTimer', 0x3E82, 128), ('StopTimer', 0x3F02, 46),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u1c'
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
    ranges = [(f'{h.seg}:{off:04X}', f'{OSEG}:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Clock.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
