"""Proof for Jensen's MASI Pascal unit (JAZZ.EXE 9:21DB-31E8, 11 far routines, 9 near helpers, init).

Assembles the unit's {$L} object src/MASIASM.ASM (TASM 3.2 /ml /m; its banner clock is irrelevant here, the
object range 9:31E9-375E is proven by tools/prove_masiasm.py), builds probes/harness/masi.json (src/MASI.PAS at 9:21DB, typed
constants at DS:0AAE, variables at DS:78C2) and compares every routine strictly (tools/compare.py).
Library calls (System seg 10, WinAPI code in Jazz seg 1) are bound by content: RELOCATION EQUIVALENT at best.

    python tools/prove_masi.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness  # noqa: E402
from compare import Binding  # noqa: E402
from harness import mapfile  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/masi.json'
ASM = 'src/MASIASM.ASM'
ROUTINES = [  # name, oracle offset in seg 9, length
    ('AllocMem', 0x21DB, 0x2D), ('DisposeMem', 0x2208, 0x2D), ('AddPtr', 0x2235, 0x26),
    ('OpenFile', 0x225B, 0x46), ('CloseF', 0x22A1, 0x11), ('FSize', 0x22B2, 0x1E),
    ('SeekF', 0x22D0, 0x17), ('ReadF', 0x22E7, 0x1D), ('LoadBlock', 0x2304, 0xA8),
    ('LoadDosFile', 0x23AC, 0xE3), ('InitDriver', 0x248F, 0x196), ('DoneDriver', 0x2625, 0x61),
    ('FreeDosMem', 0x2686, 0x10), ('LoadSample', 0x2696, 0xF1), ('PutLong', 0x2787, 0x17),
    ('GetLong', 0x279E, 0x14), ('ReadChunk', 0x27B2, 0x5C), ('LoadPsm', 0x280E, 0x7E3),
    ('FreePsm', 0x2FF1, 0x180), ('FreeSample', 0x3171, 0x66), ('MasiUnitInit', 0x31D7, 0x12),
]


def main():
    work = Path(sys.argv[sys.argv.index('--work') + 1]) if '--work' in sys.argv else ROOT / 'build/proof/masi'
    work = work.resolve()
    base = Path(sys.argv[sys.argv.index('--files') + 1]).resolve() if '--files' in sys.argv else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    asm = base / ASM if (base / ASM).is_file() else ROOT / ASM
    a = bpc.tasm(asm, options=('/ml', '/m'), out=work / 'obj')
    if not a.ok:
        raise SystemExit('stub assembly failed:\n' + a.log)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str(base / x if (base / x).is_file() else ROOT / x) for x in spec['sources']] + [str(a.exe)]
    h = build_harness(spec, out=work / 'harness')
    # System's code is the stock BP 7.01 RTL, proven identical to oracle 10:0002 (tools/prove_library.py):
    # bind it as a whole, as prove_library does (short entries such as GetIORes are too small to bind by content)
    mods, _ = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # sibling routines and the {$L} object's code (9:3255-375E; its banner 31E9-3254 carries the assembly
    # date, which this MS-DOS Player build does not reproduce - tools/prove_masiasm.py proves it) establish call-target identity only while
    # each is itself byte-identical in this build (compare.verify_bindings)
    peers = [(f'9:{o:04X}', f'9:{o:04X}', k) for _, o, k in ROUTINES] + [('9:3255', '9:3255', 0x375F - 0x3255)]
    results = [check(h.exe, f'9:{off:04X}', f'9:{off:04X}', n, lib=lib, bind=bind, name=f'MASI.{name}',
                     peers=[x for x in peers if x[0] != f'9:{off:04X}'])
               for name, off, n in ROUTINES]
    emit(results)


if __name__ == '__main__':
    main()
