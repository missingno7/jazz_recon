"""Proof for the Jazz unit MacroJoy (JAZZ.EXE 7:353F-38C5: macro load/save, joystick polling, init).

Builds probes/harness/u7_38a2.json (src/MACROJOY.PAS at 7:353F, unit variables at DS:3E5C-4279; the real unit
src/GLOBALS.PAS owns DS:E1D4/E1D6/E41C/E44A and the far routine WriteBlock, oracle 6:3B3B) and compares every
routine strictly (tools/compare.py). System is bound as a whole; Crt and the stock calls are bound by content.
SaveMacro's calls to WriteBlock stay unbound: in this harness Globals sits at another offset and WriteBlock's
`mov di, offset ''` literal address differs, so its range cannot be bound (it is proven at 6:3B3A by
tools/prove_u6_3cd7.py).

    python tools/prove_u7_38a2.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = 'probes/harness/u7_38a2.json'
ROUTINES = [  # name, oracle offset in seg 7 (literal pool included), length
    ('LoadMacro', 0x353F, 0xF7), ('SaveMacro', 0x3636, 0xCC), ('PollJoystick', 0x3702, 0x99),
    ('ButtonDown', 0x379B, 0x1B), ('ButtonsChanged', 0x37B6, 0xB9), ('InitJoystick', 0x386F, 0x33),
    ('UnitInit', 0x38A2, 0x24),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u7_38a2'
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
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'MacroJoy.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
