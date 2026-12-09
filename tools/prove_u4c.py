"""Proof for the Jazz unit Panel (JAZZ.EXE 4:3756-3D23: animation chain queueing and hit tests).

Builds probes/harness/u4c.json (src/PANEL.PAS at 4:3756, unit variables at DS:3DCC-3DD3; the real unit
src/GLOBALS.PAS owns the animation table, sprite size tables and draw list) and compares every routine strictly (tools/compare.py). System is bound as a whole.

    python tools/prove_u4c.py [--work DIR] [--files DIR]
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

SPEC = 'probes/harness/u4c.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 4, length
    ('DrawGlyph', 0x2BFF, 66), ('DrawWord', 0x2C41, 106), ('DrawLong', 0x2CAB, 105), ('BlankDigit', 0x2D14, 60),
    ('BarEasy', 0x2D50, 283), ('BarNormal', 0x2E6B, 270), ('BarHard', 0x2F79, 257), ('SparkleFill', 0x307A, 185),
    ('LoadWeaponIcon', 0x3133, 156), ('LoadWeaponIconRows', 0x31CF, 206), ('UpdateStatus', 0x329D, 861),
    ('InitStatus', 0x35FA, 348),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4c'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / ASM if (base / ASM).is_file() else ROOT / ASM
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed: ' + a.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    # System is the stock BP 7.01 unit, proven identical to oracle 10:0002 (tools/prove_library.py): bind it as a
    # whole. Crt sits elsewhere than at 9:375F in this build, so its calls bind by content only (NoSound is too short).
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # Vga routines called by Panel: bind each to its oracle range (proven in tools/prove_u6_2cb1.py)
    for pub, ooff in (('SETLATCHCOPYMODE', 0x2673), ('SELECTALLPLANES', 0x266B), ('SETCPUWRITEMODE', 0x267B)):
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            bind.append(Binding(bseg, boff, 8, 6, ooff))
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Panel.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
