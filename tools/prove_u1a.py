"""Proof for the Jazz unit Loader (JAZZ.EXE 1:0053-3BED: startup, loaders, exit/heap-error handlers, level start).

Builds probes/harness/u1a.json (src/LOADER.PAS at oracle 1:0053, built in segment 2 at the same offset; MASI with its
{$L} object, the landed units it uses as real callees, harness-only stubs for unreconstructed owners) and compares
every routine strictly (tools/compare.py). System is bound as a whole; routines of landed units that Loader calls are
bound to their oracle ranges (proven by those units' own proofs) when byte- and relocation-shape-identical here.

    python tools/prove_u1a.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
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

SPEC = 'probes/harness/u1a.json'
ASM = 'src/MASIASM.ASM'
ASM2 = 'src/BACKGRND.ASM'
ROUTINES = [  # name, oracle offset in seg 1 (literal pool included), length
    ('SaveSpriteVideo', 0x0053, 0x66), ('RestoreSpriteVideo', 0x00B9, 0x66), ('SetSplitScreen', 0x011F, 0x6D),
    ('LoadSprites', 0x018C, 0x11CD), ('LoadLevel', 0x1359, 0x5F2), ('LoadPanel', 0x194B, 0x65),
    ('LoadBlocks', 0x19B0, 0x278), ('IsVGA', 0x1C28, 0x3C), ('JazzExit', 0x1C64, 0xFA), ('HeapFunc', 0x1D5E, 0x1E),
    ('LoadWorld', 0x1D7C, 0x22B), ('ResetPlayer', 0x1FA7, 0x5F), ('InitJazz', 0x2006, 0xECD),
    ('StartLevel', 0x2ED3, 0xD1B),
]
FOREIGN = [  # map public, oracle range start, oracle entry, length (ranges proven by their owners' proofs)
    ('FILLBYTES', '6:269F', 0x269F, 0x1A), ('MOVEBYTES', '6:2683', 0x2683, 0x1C),
    ('SELECTPLANE', '6:26DE', 0x26DE, 0x16), ('READRLECHUNK', '6:225B', 0x225B, 0x59),
    ('SKIPRLECHUNK', '6:2222', 0x2222, 0x39), ('SETTEXTMODE', '7:38C6', 0x38C6, 0x53),
    ('NOSOUND', '9:3A7C', 0x3A7C, 0x7), ('READKEY', '9:3A95', 0x3A95, 0x22), ('INTR', '7:3C4B', 0x3C4B, 0x70),
    ('ENVCOUNT', '7:3BF5', 0x3BF5, 0x9), ('ENVSTR', '7:3BFE', 0x3BFE, 0x24), ('GETDATE', '7:3A78', 0x3A78, 0x22),
    ('GLOBALALLOCPTR', '1:3F30', 0x3F30, 0x1B), ('GLOBALFREEPTR', '1:3F4B', 0x3F4B, 0x1B),
    ('STOPTIMER', '1:3F02', 0x3F02, 0x2E), ('FILEEXIST', '6:3C84', 0x3C84, 0x53), ('STARTTIMER', '1:3E82', 0x3E82, 0x80), ('SHUTDOWNSOUND', '6:3878', 0x3878, 0x25),
    ('FATAL', '6:3A34', 0x3A7C, 0x106), ('READBLOCK', '6:3B77', 0x3B77, 0x5C), ('SEEKPOS', '6:3BD3', 0x3BD3, 0x4D),
    ('OPENFILE', '6:3C20', 0x3C20, 0x64),
    ('COMPILELATCHSPRITE', '4:00A9', 0x00A9, 0x1DA), ('COMPILESTORESPRITE', '4:0283', 0x0284, 0x14D),
    ('COMPILEBITMAP', '4:03D0', 0x03D0, 0x143),
    ('STOPSOUND', '6:380D', 0x380D, 0x6B), ('FREESFX', '6:3490', 0x3490, 0x9F), ('FREESONG', '6:352F', 0x352F, 0x27),
    ('LOADSONG', '6:3556', 0x3562, 0x140), ('LOADSFX', '6:3696', 0x3696, 0xC0), ('GetDriverMode', '9:31E9', 0x3380, 0x576),
    ('SETMODEX', '7:3978', 0x3978, 0x5F),
    ('WAITRETRACE', '6:23DB', 0x23DB, 0xE), ('PALETTE', '6:2766', 0x2766, 0x2E), ('STARTFADE', '6:29E8', 0x29E8, 0x4B),
    ('SETPAGE', '6:2794', 0x2794, 0x1D), ('SELECTALLPLANES', '6:266B', 0x266B, 0x8),
    ('BLITTOPLANES', '6:2382', 0x2382, 0x59), ('RedrawBackground', '6:0974', 0x0974, 0x20), ('AnimateLevelPalette', '6:0002', 0x0002, 0x5DB),
]


def build(base, work):
    asm = base / ASM if (base / ASM).is_file() else ROOT / ASM
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:\n' + a.log)
    asm2 = base / ASM2 if (base / ASM2).is_file() else ROOT / ASM2
    a2 = bpc.tasm(asm2, options=('/ml', '/m'), out=work / 'obj2')
    if not a2.ok:
        raise SystemExit('assembly failed:\n' + a2.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe), str(a2.exe)]
    return build_harness(spec, out=work / 'harness')


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u1a'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    h = build(base, work)
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    for pub, oaddr, entry, n in FOREIGN:
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            oseg, ooff = oaddr.split(':')
            bind.append(Binding(bseg, boff - (entry - int(ooff, 16)), n, int(oseg), int(ooff, 16)))
    ranges = [(f'{h.seg}:{off:04X}', f'1:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'Loader.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
