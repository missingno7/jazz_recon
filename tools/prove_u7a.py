"""Proof for the Jazz unit Scenes (JAZZ.EXE 7:0002-324F: text/page renderer, RLE picture decoders, sprite blits, fonts,
.0SC scene player).

Builds probes/harness/u7a.json (src/SCENES.PAS at 7:0002, typed consts at DS:0702-0767, variables at DS:36B2-3B85;
owners not yet landed are harness-only stubs) and compares every routine strictly (tools/compare.py). System is
bound as a whole.

    python tools/prove_u7a.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u7a.json'
ROUTINES = [  # name, oracle offset in seg 7 (literal pool included), length
    ('UnpackDeltaAbove', 0x0002, 124), ('UnpackDelta', 0x007E, 100), ('UnpackRle', 0x00E2, 53), ('UnpackRleAbove', 0x0117, 134),
    ('StartSceneSong', 0x019D, 69), ('StopSceneSong', 0x01E2, 32), ('LoadPage', 0x0202, 899), ('PlaySlot', 0x0585, 871), ('ScanSlots', 0x08EC, 196),
    ('BlitImage', 0x09B0, 170), ('DrawGlyphColor', 0x0A5A, 74), ('DrawGlyphKey', 0x0AA4, 71), ('DrawGlyphAdd', 0x0AEB, 76),
    ('DecodeMacros', 0x0B37, 1362), ('EncodeText', 0x1089, 850), ('TextWidth', 0x13DB, 184), ('ExpandText', 0x1493, 454),
    ('DrawText', 0x1659, 570), ('DrawTextKey', 0x1893, 217), ('DrawTextAligned', 0x196C, 933), ('NextTextLine', 0x1D11, 73),
    ('ClearFont', 0x1D5A, 51), ('ShiftFont', 0x1D8D, 273),
    ('LoadFont', 0x1E9E, 596), ('LeavePage', 0x20F2, 45), ('RevealPage', 0x211F, 285), ('RunPage', 0x223C, 3547),
    ('PlayScene', 0x3017, 569),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u7a'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    only = args[args.index('--only') + 1].split(',') if '--only' in args else None
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / 'src/MASIASM.ASM' if (base / 'src/MASIASM.ASM').is_file() else ROOT / 'src/MASIASM.ASM'
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:' + a.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # landed owners (each proven by its own ledger area), bound per routine / as a whole
    masi = next(m for m in mods if m['name'].upper() == 'MASI' and m['kind'] == 'CODE')
    bind.append(Binding(masi['seg'], pubs['GETDRIVERMODE'][0][1] - (0x3380 - 0x31E9), 1398, 9, 0x31E9))
    for pub, oseg, ooff, n in (('DONEDRIVER', 9, 0x2625, 97), ('LOADSAMPLE', 9, 0x2696, 241), ('LOADPSM', 9, 0x280E, 2019),
                               ('FREEPSM', 9, 0x2FF1, 384), ('FREESAMPLE', 9, 0x3171, 102), ('FREESOUNDIMAGES', 4, 0x3F63, 31),
                               ('OPENFILE', 6, 0x3C20, 100)):
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            bind.append(Binding(bseg, boff, n, oseg, ooff))
    for pub, oseg, ooff, n in (('READBLOCK', 6, 0x3B77, 92), ('SEEKPOS', 6, 0x3BD3, 77), ('FATAL', 6, 0x3A7C, 190),
                               ('LOADSONG', 6, 0x3562, 308), ('STARTSONG', 6, 0x376B, 162), ('STOPSOUND', 6, 0x380D, 107),
                               ('FREESONG', 6, 0x352F, 39), ('FREESFX', 6, 0x3490, 159), ('PLAYSFX', 6, 0x3364, 107),
                               ('LOADSFXFILE', 6, 0x2F30, 662), ('READRLECHUNK', 6, 0x225B, 89),
                               ('DISSOLVE', 6, 0x240D, 78), ('CIRCLEWIPE', 6, 0x25A0, 86), ('SCROLLCLEAR', 6, 0x25F6, 117),
                               ('PALETTE', 6, 0x2766, 46), ('FADEOUT', 6, 0x27EF, 180), ('FADEIN', 6, 0x28A3, 207),
                               ('MAPPALETTE', 6, 0x2BD7, 149), ('REMAPRECT', 6, 0x2C6C, 69),
                               ('POLLJOYSTICK', 7, 0x3702, 153), ('BUTTONSCHANGED', 7, 0x37B6, 185),
                               ('SETTEXTMODE', 7, 0x38C6, 83), ('SETMODE13', 7, 0x3919, 58),
                               ('NOSOUND', 9, 0x3A7C, 7)):
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            bind.append(Binding(bseg, boff, n, oseg, ooff))
    ranges = [(f'7:{off:04X}', f'7:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Scenes.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)
               if only is None or name in only]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
