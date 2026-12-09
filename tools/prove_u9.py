"""Proof for the Jazz unit ShotFx (JAZZ.EXE 9:0002-21DA: actor/sprite helpers).

Builds probes/harness/u9.json (src/SHOTFX.PAS at 9:0002; the real units src/ANIMS.PAS, src/GLOBALS.PAS and src/VMODE.PAS own the
foreign symbols) and compares every routine strictly (tools/compare.py). System is bound as a whole.

    python tools/prove_u9.py [--work DIR] [--files DIR]
"""
import json
import shutil
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u9.json'
ROUTINES = [  # name, oracle offset in seg 9, length
    ('CellFree', 0x0002, 84), ('HurtHero', 0x0056, 364), ('SpawnActor', 0x01C2, 226),
    ('SpawnFxRise', 0x02A4, 79), ('SpawnFxSprite', 0x02F3, 88), ('SpawnFxHold', 0x034B, 91), ('SpawnFxOnce', 0x03A6, 91),
    ('SpawnFxLoop', 0x0401, 91), ('UpdateFx', 0x045C, 1063), ('SpawnSpark', 0x0883, 158),
    ('UpdateSparks', 0x0921, 242), ('ShotAim.FindFreeShot', 0x0A13, 53), ('ShotAim', 0x0A48, 757),
    ('FireShot.FindFreeShot', 0x0D3D, 53), ('FireShot', 0x0D72, 1744), ('UpdateShots', 0x1442, 3481),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u9'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # Anims (landed, proven by tools/prove_u4d.py) is bound as a whole when it is identical in this build
    u4d = next(m for m in mods if m['name'].upper() == 'ANIMS' and m['kind'] == 'CODE')
    bind.append(Binding(u4d['seg'], u4d['start'], u4d['length'], 4, 0x3756))
    # Vga.MoveBytes (landed, proven by tools/prove_u6_2cb1.py at 6:2683): bound when identical in this build
    mb = pubs['MOVEBYTES'][0]
    bind.append(Binding(mb[0], mb[1], 28, 6, 0x2683))
    ranges = [(f'9:{off:04X}', f'9:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'ShotFx.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
