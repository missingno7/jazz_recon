"""Proof for the Jazz unit Keyboard (JAZZ.EXE 7:3250-353E: keyboard INT 9 handlers, key tables, volume keys).

Builds probes/harness/u7_3530.json (src/KEYBOARD.PAS at 7:3250, DS:0796-0798, vars 3DD4-3E41; real units Clock, MacroJoy,
Globals; Audio and MASI are harness stubs) and compares every routine strictly. System bound as a whole.

    python tools/prove_u7_3530.py [--work DIR] [--files DIR]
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

SPEC = 'probes/harness/u7_3530.json'
OSEG = 7
ROUTINES = [  # name, oracle offset in seg 7, length
    ('WaitKey', 0x3250, 78), ('KeyInt', 0x329E, 87), ('MacroKeyInt', 0x32F5, 57), ('HookMacroKey', 0x332E, 20),
    ('HookKeys', 0x3342, 34), ('InstallKeys', 0x3364, 58), ('RemoveKeys', 0x339E, 32), ('VolumeKeys', 0x33BE, 325),
    ('SetDefaultKeys', 0x3503, 45), ('UnitInit', 0x3530, 15),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u7_3530'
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
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Keyboard.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
