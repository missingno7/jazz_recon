"""Proof for the Jazz unit Bonus (JAZZ.EXE 3:0002-550B: bonus level), the whole unit.

Builds probes/harness/u3.json (src/BONUS.PAS at 3:0002, unit variables at DS:2850-2F67; the real units
src/GLOBALS.PAS, src/VGA.PAS, src/AUDIO.PAS, src/CLOCK.PAS, src/SPRCOMP.PAS, src/KEYBOARD.PAS, src/MACROJOY.PAS,
src/VMODE.PAS and src/MASI.PAS own the foreign data and far routines) and compares every routine strictly
(tools/compare.py). System is bound as a whole; far callees in landed units are bound to their oracle ranges
(each proven by its own proof) when byte-identical in this build.

    python tools/prove_u3.py [--work DIR] [--files DIR]   (--files: read sources from DIR first, for trials)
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

SPEC = 'probes/harness/u3.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 3 (literal pool included), length
    ('InitTables', 0x0002, 0x64), ('LoadBonusMap', 0x0066, 0x338), ('PlaneMasks', 0x039E, 5), ('LoadSprites', 0x03A3, 0x81D),
    ('DrawFrame', 0x0BC0, 0x69), ('DrawText', 0x0C29, 0x14A), ('QueueDraw', 0x0D73, 0x42), ('DrawShadow', 0x0DB5, 0x1D7),
    ('ProjectSprite', 0x0F8C, 0x1AA), ('DrawSprites', 0x1136, 0x26E),
    ('UpdateBonus', 0x13A4, 0x669), ('DrawFloor', 0x1A0D, 0x43A), ('DrawFloorFast', 0x1E47, 0x8A5),
    ('DrawFloorFull', 0x26EC, 0x1081), ('SkyRows', 0x376D, 0x1A9), ('DrawSky', 0x3916, 0x115),
    ('UpdateFloorTexture', 0x3A2B, 0x321), ('ResetFloorTexture', 0x3D4C, 0x4E), ('Rotate', 0x3D9A, 0x39), ('CyclePalette', 0x3DD3, 0x7F),
    ('SetSplitLine', 0x3E52, 0x40), ('SetBonusMode', 0x3E92, 0x3D), ('WarpRows', 0x3ECF, 0x74),
    ('MovePlayer', 0x3F43, 0x586), ('BonusLevel', 0x44C9, 0x1043),
]
# far callees in landed units: public name, oracle range (seg, start, length), entry offset inside the range
CALLEES = [('READBLOCK', 6, 0x3B77, 92, 0), ('OPENFILE', 6, 0x3C20, 100, 0), ('SEEKPOS', 6, 0x3BD3, 77, 0),
           ('FILEEXIST', 6, 0x3C84, 83, 0), ('FATAL', 6, 0x3A34, 262, 0x48),
           ('FILLBYTES', 6, 0x269F, 26, 0), ('READRLECHUNK', 6, 0x225B, 89, 0), ('COPYPLANES', 6, 0x26F4, 114, 0),
           ('SELECTALLPLANES', 6, 0x266B, 8, 0), ('MOVEBYTES', 6, 0x2683, 28, 0), ('SELECTPLANE', 6, 0x26DE, 22, 0),
           ('STARTFADE', 6, 0x29E8, 75, 0), ('PLAYSFX', 6, 0x3364, 107, 0), ('SETBORDERCOLOR', 6, 0x26B9, 21, 0),
           ('PROGRAMMODEXALT', 7, 0x3953, 37, 0), ('SETMODEX', 7, 0x3978, 95, 0),
           ('SCALEBITMAP', 4, 0x0002, 167, 0), ('COMPILELATCHSPRITE', 4, 0x00A9, 474, 0),
           ('COMPILESTORESPRITE', 4, 0x0283, 333, 1), ('COMPILEBITMAP', 4, 0x03D0, 323, 0),
           ('FREESFX', 6, 0x3490, 159, 0), ('FREESONG', 6, 0x352F, 39, 0), ('LOADSONG', 6, 0x3556, 320, 12),
           ('LOADSFX', 6, 0x3696, 192, 0), ('STARTSONG', 6, 0x3756, 183, 21), ('STOPSOUND', 6, 0x380D, 107, 0),
           ('STEPSPEAKERSFX', 6, 0x331A, 74, 0), ('WAITRETRACE', 6, 0x23DB, 14, 0), ('STEPFADE', 6, 0x2B11, 162, 0),
           ('STEPFADESYNC', 6, 0x2A33, 222, 0), ('POLLJOYSTICK', 7, 0x3702, 153, 0), ('BUTTONDOWN', 7, 0x379B, 27, 0),
           ('SAVEMACRO', 7, 0x3636, 204, 7), ('WAITKEY', 7, 0x3250, 78, 0), ('VOLUMEKEYS', 7, 0x33BE, 325, 0),
           ('UNCHAINMODE13', 7, 0x39D7, 84, 0), ('NOSOUND', 9, 0x3A7C, 7, 0)]


def pick(base, rel):
    for p in (base / rel, base / Path(rel).name, ROOT / rel):
        if p.is_file():
            return p
    raise SystemExit('missing source ' + rel)


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u3'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    a = bpc.tasm(pick(base, ASM), options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:\n' + a.log)
    spec = json.loads(pick(base, SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str(pick(base, x)) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    for pub, oseg, ooff, n, entry in CALLEES:
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            bind.append(Binding(bseg, boff - entry, n, oseg, ooff))
    ranges = [(f'3:{off:04X}', f'3:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Bonus.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
