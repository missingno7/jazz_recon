"""Proof for the Jazz unit U3 (JAZZ.EXE 3:0002-550B: bonus level), link-order prefix.

Builds probes/harness/u3.json (src/U3.PAS at 3:0002, unit variables at DS:2850-2F67; the real units
src/U6_3CD7.PAS, src/U6_2CB1.PAS, src/U6B.PAS, src/U1C.PAS, src/U4A.PAS own the foreign data and far routines)
and compares every reconstructed routine strictly (tools/compare.py). System is bound as a whole; far callees in
landed units are bound to their oracle ranges (each proven by its own proof) when byte-identical in this build.

src/U3.PAS holds a link-order prefix of the unit: its routines are near and private, called only by the unit's
far entry 3:44F7 that is not reconstructed yet. So that smart linking keeps them, this script compiles a copy of
the unit with one harness-only public procedure appended after the prefix (spec key "keeper"); it lies behind
every claimed range and changes none of their bytes. Remove the keeper once the unit's own entry exists.

    python tools/prove_u3.py [--work DIR] [--files DIR]   (--files: read sources from DIR first, for trials)
"""
import json
import re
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
UNIT = 'src/U3.PAS'
ROUTINES = [  # name, oracle offset in seg 3 (literal pool included), length
    ('InitTables', 0x0002, 0x64), ('LoadBonusMap', 0x0066, 0x338), ('PlaneMasks', 0x039E, 5), ('LoadSprites', 0x03A3, 0x81D),
    ('DrawFrame', 0x0BC0, 0x69), ('DrawText', 0x0C29, 0x14A), ('QueueDraw', 0x0D73, 0x42), ('P3_0DB5', 0x0DB5, 0x1D7),
    ('ProjectSprite', 0x0F8C, 0x1AA), ('DrawSprites', 0x1136, 0x26E),
    ('UpdateBonus', 0x13A4, 0x669), ('DrawFloor', 0x1A0D, 0x43A), ('DrawFloorFast', 0x1E47, 0x8A5),
    ('DrawFloorFull', 0x26EC, 0x1081), ('SkyRows', 0x376D, 0x1A9), ('DrawSky', 0x3916, 0x115),
    ('UpdateFloorTexture', 0x3A2B, 0x321), ('ResetFloorTexture', 0x3D4C, 0x4E), ('Rotate', 0x3D9A, 0x39), ('CyclePalette', 0x3DD3, 0x7F),
    ('SetSplitLine', 0x3E52, 0x40), ('SetBonusMode', 0x3E92, 0x3D), ('WarpRows', 0x3ECF, 0x74),
    ('MovePlayer', 0x3F43, 0x586),
]
# far callees in landed units: public name, oracle range (seg, start, length), entry offset inside the range
CALLEES = [('READBLOCK', 6, 0x3B77, 92, 0), ('OPENFILE', 6, 0x3C20, 100, 0), ('SEEKPOS', 6, 0x3BD3, 77, 0),
           ('FILEEXIST', 6, 0x3C84, 83, 0), ('FATAL', 6, 0x3A34, 262, 0x48),
           ('FILLBYTES', 6, 0x269F, 26, 0), ('READRLECHUNK', 6, 0x225B, 89, 0), ('COPYPLANES', 6, 0x26F4, 114, 0),
           ('SELECTALLPLANES', 6, 0x266B, 8, 0), ('MOVEBYTES', 6, 0x2683, 28, 0), ('SELECTPLANE', 6, 0x26DE, 22, 0),
           ('STARTFADE', 6, 0x29E8, 75, 0), ('PLAYSFX', 6, 0x3364, 107, 0), ('SETBORDERCOLOR', 6, 0x26B9, 21, 0),
           ('PROGRAMMODEXALT', 7, 0x3953, 37, 0), ('SETMODEX', 7, 0x3978, 95, 0),
           ('SCALEBITMAP', 4, 0x0002, 167, 0), ('COMPILESPRITEA', 4, 0x00A9, 474, 0),
           ('COMPILESPRITEB', 4, 0x0283, 333, 1), ('COMPILEBITMAP', 4, 0x03D0, 323, 0)]


def pick(base, rel):
    for p in (base / rel, base / Path(rel).name, ROOT / rel):
        if p.is_file():
            return p
    raise SystemExit('missing source ' + rel)


def with_keeper(src, keeper, dest):
    """Copy of the unit with the harness-only keeper procedure declared in the interface and defined last."""
    text = src.read_text(encoding='latin-1')
    decl = keeper['declaration'].rstrip(';') + ';'
    text, n = re.subn(r'^implementation\b', decl + '\n\nimplementation', text, count=1, flags=re.M | re.I)
    head, sep, _ = text.rpartition('end.')
    if n != 1 or not sep:
        raise SystemExit('cannot place the keeper in ' + str(src))
    text = head + decl + '\nbegin\n' + keeper['body'] + '\nend;\n\nend.\n'
    dest.write_text(text, encoding='latin-1')
    return dest


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u3'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    (work / 'keep').mkdir(parents=True)
    a = bpc.tasm(pick(base, ASM), options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:\n' + a.log)
    spec = json.loads(pick(base, SPEC).read_text(encoding='utf-8'))
    unit = with_keeper(pick(base, UNIT), spec['keeper'], work / 'keep' / 'U3.PAS')
    spec['sources'] = [str(unit if x == UNIT else pick(base, x)) for x in spec['sources']] + [str(a.exe)]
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
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U3.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
