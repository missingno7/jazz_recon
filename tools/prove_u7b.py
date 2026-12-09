"""Proof for the Jazz unit VMode (JAZZ.EXE 7:38C6-3A77: video mode switching).

Builds probes/harness/u7b.json (src/VMODE.PAS at 7:38C6, typed consts at DS:161E-1625) and compares every routine
strictly (tools/compare.py). System is bound as a whole; Crt is bound by content. The unit calls no foreign Jazz code.

    python tools/prove_u7b.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = "probes/harness/u7b.json"
ROUTINES = [  # name, oracle offset in seg 7 (literal pool included), length
    ('SetTextMode', 0x38C6, 83), ('SetMode13', 0x3919, 58), ('ProgramModeXAlt', 0x3953, 37),
    ('SetModeX', 0x3978, 95), ('UnchainMode13', 0x39D7, 84), ('SetUpVideoMode', 0x3A2B, 77),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u7b'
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
    ranges = [(f'7:{off:04X}', f'7:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'VMode.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
