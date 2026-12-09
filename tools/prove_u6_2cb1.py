"""Proof for the Jazz unit U6_2CB1 (JAZZ.EXE 6:2222-2CDC).

Builds probes/harness/u6_2cb1.json (src/U6_2CB1.PAS at 7:38C6, typed consts at DS:161E-1625) and compares every routine
strictly (tools/compare.py). System is bound as a whole; Crt is bound by content. The unit calls no foreign Jazz code.

    python tools/prove_u6_2cb1.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = "probes/harness/u6_2cb1.json"
ROUTINES = [  # name, oracle offset in seg 6, length
    ('SkipRleChunk', 0x2222, 57),
    ('ReadRleChunk', 0x225B, 89),
    ('BlitToPlanes.Step', 0x22B4, 206),
    ('BlitToPlanes', 0x2382, 89),
    ('WaitRetrace', 0x23DB, 14),
    ('RetraceBlip', 0x23E9, 36),
    ('Dissolve', 0x240D, 78),
    ('Circle.Plot', 0x245B, 63),
    ('Circle', 0x249A, 262),
    ('CircleWipe', 0x25A0, 86),
    ('ScrollClear', 0x25F6, 117),
    ('SelectAllPlanes', 0x266B, 8),
    ('SetWriteMode0', 0x2673, 8),
    ('SetWriteMode1', 0x267B, 8),
    ('MoveBytes', 0x2683, 28),
    ('FillBytes', 0x269F, 26),
    ('SetBorderColor', 0x26B9, 21),
    ('SetGcRotate', 0x26CE, 16),
    ('SelectPlane', 0x26DE, 22),
    ('CopyPlanes', 0x26F4, 114),
    ('Palette', 0x2766, 46),
    ('SetPage', 0x2794, 29),
    ('SetStartAddr', 0x27B1, 23),
    ('SetStartAddrSync', 0x27C8, 39),
    ('FadeOut', 0x27EF, 180),
    ('FadeIn', 0x28A3, 207),
    ('FadeToPalette', 0x2972, 118),
    ('StartFade', 0x29E8, 75),
    ('StepFadeSync', 0x2A33, 222),
    ('StepFade', 0x2B11, 162),
    ('SetPaletteBios', 0x2BB3, 36),
    ('MapPalette', 0x2BD7, 149),
    ('RemapRect', 0x2C6C, 69),
    ('Init', 0x2CB1, 44)
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6_2cb1'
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
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U6_2CB1.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
