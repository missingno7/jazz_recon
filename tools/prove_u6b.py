"""Proof for the Jazz unit U6B (JAZZ.EXE 6:2CDD-39EF: sound and music, PC speaker effects, SOUNDS.00x archive, PSM songs).

Builds probes/harness/u6b.json (src/U6B.PAS at 6:2CDD, typed consts DS:092C-0A5B, variables 6912-78A7) with the real
units MASI (+ object), U4E, U6_3CD7 and U7B as dependencies and compares every routine strictly (tools/compare.py).
System is bound as a whole; Crt and the other calls are bound by content.

    python tools/prove_u6b.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = 'probes/harness/u6b.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 6 (literal pool included), length
    ('UnloadDriver', 0x2CDD, 32), ('SetVoicesGame', 0x2CFD, 49), ('SetVoicesMenu', 0x2D2E, 49),
    ('LoadSfxFile.FindEntry', 0x2D5F, 435), ('LoadSfxFile', 0x2F12, 692),
    ('SameSample', 0x31C6, 209), ('SpeakerSfx', 0x3297, 131), ('StepSpeakerSfx', 0x331A, 74),
    ('PlaySfx', 0x3364, 107), ('PlaySfxPan', 0x33CF, 193), ('FreeSfx', 0x3490, 159), ('FreeSong', 0x352F, 39),
    ('LoadSong', 0x3556, 320), ('LoadSfx', 0x3696, 192), ('StartSong', 0x3756, 183), ('StopSound', 0x380D, 107),
    ('ShutdownSound', 0x3878, 37), ('LoadVoices', 0x389D, 106), ('FreeVoices', 0x3907, 106), ('PlayVoice', 0x3971, 127),
]
ONLY = None


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6b'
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
    # real dependencies placed elsewhere in the harness: bind each routine (or the MASI object) to its oracle range
    # (each is proven by its own ledger area: masi, masiasm, u4e, u6_3cd7)
    masi = next(m for m in mods if m['name'].upper() == 'MASI' and m['kind'] == 'CODE')
    bind.append(Binding(masi['seg'], pubs['P9_3380'][0][1] - (0x3380 - 0x31E9), 1398, 9, 0x31E9))
    for pub, ooff, n in (('DONEDRIVER', 0x2625, 97), ('LOADSAMPLE', 0x2696, 241), ('LOADPSM', 0x280E, 2019),
                         ('FREEPSM', 0x2FF1, 384), ('FREESAMPLE', 0x3171, 102)):
        bseg, boff = pubs[pub][0]
        bind.append(Binding(bseg, boff, n, 9, ooff))
    bseg, boff = pubs['FREESOUNDIMAGES'][0]
    bind.append(Binding(bseg, boff, 31, 4, 0x3F63))
    bseg, boff = pubs['OPENFILE'][0]
    bind.append(Binding(bseg, boff, 100, 6, 0x3C20))
    bseg, boff = pubs['FATAL'][0]
    bind.append(Binding(bseg, boff - 0x48, 262, 6, 0x3A34))
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U6B.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
