"""Proof for the stock BP 7.01 library code: System (oracle seg 10) and Crt (9:375F-3D99).

Rebuilds probes/harness/library.json (LibUse links the same System objects as Jazz; DS anchors put
Crt's and System's data at the oracle offsets) and compares both ranges strictly (tools/compare.py).
Internal relocation targets inside the library segments are bound segment-to-segment (the harness
cannot give System the oracle's segment number 10), which yields RELOCATION EQUIVALENT at best.
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from compare import Binding  # noqa: E402
from harness import build_harness, mapfile  # noqa: E402
from proofkit import check, emit  # noqa: E402

h = build_harness('probes/harness/library.json', out='build/proof/library')
mods, _ = mapfile(h.map)
sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
crt = next(m for m in mods if m['name'].upper() == 'CRT' and m['kind'] == 'CODE')
bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2),
        Binding(crt['seg'], crt['start'], crt['length'], 9, 0x375F),
        Binding(h.exe.auto_ds, 0, 0x10000, 11, 0)]   # DGROUP selector: built auto-DS -> oracle seg 11
emit([
    check(h.exe, f"{sysm['seg']}:{sysm['start']:04X}", '10:0002', sysm['length'], bind=bind,
          name='System (BP 7.01 RTL, 24 objects)'),
    check(h.exe, f"{crt['seg']}:{crt['start']:04X}", '9:375F', crt['length'], bind=bind,
          name='Crt (BP 7.01 RTL: CRT.PAS + CRT.OBP)'),
])
