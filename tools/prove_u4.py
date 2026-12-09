"""Proof for the Jazz unit Approach (JAZZ.EXE 4:0513-12CD: planet approach screen).

    python tools/prove_u4.py [--work DIR] [--files DIR]
"""
import json, shutil, sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u4.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 4, length
    ('ScalePlanet', 0x0513, 201), ('ScaleBanner', 0x05DC, 253), ('InitStar', 0x06D9, 429),
    ('ParkStar', 0x0886, 43), ('PlotStar', 0x08B1, 390), ('UnplotStar', 0x0A37, 390),
    ('UpdateStars', 0x0BBD, 500), ('FixBannerPalette', 0x0DB1, 56), ('ShowApproach', 0x0DE9, 1203),
    ('Init', 0x129C, 50),
]
# far callees outside the unit bound to their oracle ranges (proven by their own proofs)
CALLEES = [('READBLOCK', 6, 0x3B77, 92), ('OPENFILE', 6, 0x3C20, 100), ('FILLBYTES', 6, 0x269F, 26),
           ('SETPALETTEBIOS', 6, 0x2BB3, 36), ('SETSFXVOLUME', 9, 0x3730, 46), ('SETMODE13', 7, 0x3919, 58),
           ('NOSOUND', 9, 0x3A7C, 7)]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / ASM if (base / ASM).is_file() else ROOT / ASM
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:\n' + a.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    for pub, oseg, ooff, n in CALLEES:
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            if n is None:
                n = 0
                print('callee length unknown', pub, file=sys.stderr)
            else:
                bind.append(Binding(bseg, boff, n, oseg, ooff))
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Approach.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
