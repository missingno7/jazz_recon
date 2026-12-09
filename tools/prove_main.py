"""Proof for the main program block of JAZZ.EXE (oracle 1:0002-0052, 81 bytes; src/JAZZ.PAS) and for the stock
WinAPI routines GlobalAllocPtr/GlobalFreePtr (oracle 1:3F30-3F65, BP 7.01 WINAPI.PAS).

WinAPI: probes/harness/winapi.json (WinUse calls both routines; the stock WinAPI unit is compiled from the pinned
BP 7.01 units); the built code is compared strictly against the oracle.  It holds KERNEL imports only: STRICT EXACT.

Program block:
The program block is the chain of unit initialisation calls (System, then the units in uses order) followed by
the program body.  It is compiled with harness-only stub units (probes/main/*.PAS: one initialised variable per
unit that has an init block in the oracle, InitJazz and MainMenuLoop as empty procedures); the stubs are not source.
The raw bytes and relocation shapes equal the oracle; every call target lives in another oracle segment and has
no established identity here, so the best class is PARTIAL (docs/LEDGER.md).

    python tools/prove_main.py [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from ne import NE  # noqa: E402
from proofkit import check, emit  # noqa: E402

base = Path(sys.argv[sys.argv.index('--files') + 1]).resolve() if '--files' in sys.argv else ROOT
src = base / 'src' / 'JAZZ.PAS'
stubs = sorted((base / 'probes' / 'main').glob('*.PAS')) if (base / 'probes' / 'main').is_dir() \
    else sorted((ROOT / 'probes' / 'main').glob('*.PAS'))
out = ROOT / 'build' / 'proof' / 'main'
if out.exists():
    shutil.rmtree(out)
r = bpc.compile_pas([str(src if src.is_file() else ROOT / 'src' / 'JAZZ.PAS'), *map(str, stubs)],
                    main='JAZZ.PAS', out=out)
if not r.ok:
    raise SystemExit('compile failed:\n' + r.log)
spec = json.loads((base / 'probes/harness/winapi.json').read_text(encoding='utf-8'))     if (base / 'probes/harness/winapi.json').is_file() else json.loads((ROOT / 'probes/harness/winapi.json').read_text(encoding='utf-8'))
spec['sources'] = [str(base / x if (base / x).is_file() else ROOT / x) for x in spec['sources']]
h = build_harness(spec, out=ROOT / 'build/proof/winapi')
mods, pubs = mapfile(h.map)
w = next(m for m in mods if m['name'].upper() == 'WINAPI' and m['kind'] == 'CODE')
alloc = pubs['GLOBALALLOCPTR'][0][1]
free = pubs['GLOBALFREEPTR'][0][1]
if alloc != w['start'] or free != alloc + 0x1B or w['length'] != 0x36:
    raise SystemExit('unexpected WinAPI layout')
emit([check(h.exe, f"{w['seg']}:{alloc:04X}", '1:3F30', 0x1B, name='WinAPI.GlobalAllocPtr'),
      check(h.exe, f"{w['seg']}:{free:04X}", '1:3F4B', 0x1B, name='WinAPI.GlobalFreePtr'),
      check(NE(Path(r.exe).read_bytes()), '1:0002', '1:0002', 0x51, name='Jazz program block')])
