"""Proof for the Jazz unit InGame (JAZZ.EXE 4:12CE-2BFE: in-game menu, save/load, greetings).

Builds probes/harness/u4b.json (src/INGAME.PAS at 4:12CE, typed const DS:02B4, unit variables at DS:3000-3005; real
units Vga, Globals, MacroJoy, DrvLoad (+MASI), stubs for Audio, Keyboard, Clock) and compares every routine strictly (tools/compare.py). System is bound as a whole.

    python tools/prove_u4b.py [--work DIR] [--files DIR]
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

SPEC = 'probes/harness/u4b.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 4 (literal pool included), length
    ('WriteSaveFile', 0x12CE, 889), ('ReadSaveFile', 0x1647, 982), ('RestoreStrip', 0x1A1D, 139),
    ('DrawText', 0x1AA8, 358), ('FillRect', 0x1C0E, 78), ('Bevel', 0x1C5C, 261), ('OpenBox', 0x1D61, 247),
    ('MenuInput', 0x1E58, 312), ('VolumeBar', 0x1F90, 145), ('ShowGreetings', 0x2021, 287),
    ('GameMenu', 0x2140, 1345), ('SlotMenu.Blink', 0x2681, 181), ('SlotMenu', 0x2736, 1225),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u4b'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / ASM if (base / ASM).is_file() else ROOT / ASM
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('assembly failed:' + a.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    # System is the stock BP 7.01 unit, proven identical to oracle 10:0002 (tools/prove_library.py): bind it as a
    # whole. Crt sits elsewhere than at 9:375F in this build, so its calls bind by content only (NoSound is too short).
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # landed callees (each proven in its own ledger area) and stock Crt/Dos routines, bound range by range
    for pub, oseg, ooff, n in (
            ('SELECTALLPLANES', 6, 0x266B, 8), ('SETLATCHCOPYMODE', 6, 0x2673, 8), ('SETCPUWRITEMODE', 6, 0x267B, 8),
            ('WAITRETRACE', 6, 0x23DB, 14), ('FILLBYTES', 6, 0x269F, 26), ('FILEEXIST', 6, 0x3C84, 83),
            ('POLLJOYSTICK', 7, 0x3702, 153), ('WAITKEY', 7, 0x3250, 78), ('VOLUMEKEYS', 7, 0x33BE, 325), ('BUTTONSCHANGED', 7, 0x37B6, 185),
            ('NOSOUND', 9, 0x3A7C, 7), ('KEYPRESSED', 9, 0x3A83, 18), ('READKEY', 9, 0x3A95, 34)):
        bseg, boff = pubs[pub][0]
        bind.append(Binding(bseg, boff, n, oseg, ooff))
    dos = next(m for m in mods if m['name'].upper() == 'DOS' and m['kind'] == 'CODE')
    bind.append(Binding(dos['seg'], dos['start'], dos['length'], 7, 0x3AEA))
    ranges = [(f'4:{off:04X}', f'4:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'InGame.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
