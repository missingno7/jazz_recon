"""Proof for the Jazz unit DrvLoad (JAZZ.EXE 4:3D24-3F81: sound driver loader, SOUNDCRD.INF / MDRV000D.MUS).

Builds probes/harness/u4e.json (src/DRVLOAD.PAS at 4:3D24, typed const at DS:0A5C, variables at DS:78A8-78C1) with
MASI (src/MASI.PAS + its {$L} object src/MASIASM.ASM) as a dependency and compares every routine strictly.
System is bound as a whole, Crt and the MASI calls by content / binding.

    python tools/prove_u4e.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u4e.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 4 (literal pool included), length
    ('LoadSoundCard', 0x3D24, 0x1E1), ('LoadDriverImage', 0x3F05, 0x5E), ('FreeSoundImages', 0x3F63, 0x1F),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4e'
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
    # only the MASI routines DrvLoad calls survive smart linking: bind each to its oracle range (proven in prove_masi)
    for pub, ooff, n in (('LOADDOSFILE', 0x23AC, 0xE3), ('FREEDOSMEM', 0x2686, 0x10)):
        bseg, boff = pubs[pub][0]
        bind.append(Binding(bseg, boff, n, 9, ooff))
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'DrvLoad.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
