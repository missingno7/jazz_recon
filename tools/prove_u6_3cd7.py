"""Proof for the Jazz unit Globals (JAZZ.EXE 6:39F0-3D2E: sine helpers, Fatal, checked file helpers, init).

Builds probes/harness/u6_3cd7.json (src/GLOBALS.PAS at 6:39F0 in a {$C MOVEABLE PRELOAD PERMANENT} segment, its
typed constants anchored at DS:0AF0-14CB and its variables at DS:78D4-E44B; the landed unit src/VMODE.PAS supplies
SetTextMode) and compares every routine strictly (tools/compare.py), each with its literal pool. System is bound
as a whole, VMode.SetTextMode by an explicit binding verified in the same build (proven STRICT EXACT by
tools/prove_u7b.py), sibling routines as peers. It also compares the unit's initialised typed-constant image
DS:0AF0-161D with the oracle's seg 11 (category data; the far pointer SinPtr at DS:12F0 carries a DS relocation
to DS:0AF0, a self reference of that range).

    python tools/prove_u6_3cd7.py [--work DIR] [--files DIR]   (--files: read src/, probes/ and, if present, tools/harness.py from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
_args = sys.argv
if '--files' in _args and (Path(_args[_args.index('--files') + 1]) / 'tools' / 'harness.py').is_file():
    sys.path.insert(0, str(Path(_args[_args.index('--files') + 1]).resolve() / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u6_3cd7.json'
ROUTINES = [  # name, oracle offset in seg 6 (literal pool included), length
    ('SinMul', 0x39F0, 0x20), ('CosMul', 0x3A10, 0x24), ('Fatal', 0x3A34, 0x106),
    ('WriteBlock', 0x3B3A, 0x3D), ('ReadBlock', 0x3B77, 0x5C), ('SeekPos', 0x3BD3, 0x4D),
    ('OpenFile', 0x3C20, 0x64), ('FileExist', 0x3C84, 0x53), ('UnitInit', 0x3CD7, 0x58),
]
CONST_START, CONST_END = 0x0AF0, 0x161E   # Globals's typed constants (VMode's start at 161E)


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6_3cd7'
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
    u7b = next(m for m in mods if m['name'].upper() == 'VMODE' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    # System is the stock BP 7.01 unit, proven identical to oracle 10:0002 (tools/prove_library.py): bind it as a
    # whole. VMode is smart-linked down to SetTextMode (83 bytes, oracle 7:38C6); compare.py accepts the binding only
    # if the built range is byte- and relocation-shape-identical to the oracle range in this build.
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2),
            Binding(u7b['seg'], u7b['start'], 83, 7, 0x38C6)]
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Globals.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    # the typed-constant image: initialised bytes and the DS relocation of SinPtr (DS:12F0 -> DS:0AF0)
    results.append(check(h.exe, f'{h.exe.auto_ds}:{CONST_START:04X}', f'11:{CONST_START:04X}',
                         CONST_END - CONST_START, name='Globals typed constants'))
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
