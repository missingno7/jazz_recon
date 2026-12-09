# Unit-map evidence scripts (from worker `unitmap`, 2026-12-09)

Reproduce the unit map from the oracle and the pinned toolchain alone (run from the project root):

| Command | Result |
|---|---|
| `python research/unitmap/make_outputs.py` | regenerates `research/data/unitmap.csv`, `routines.csv`, KB unit rows into `build/unitmap_out/` (byte-identical to the tracked CSVs, checked 2026-12-09) |
| `python research/unitmap/units.py [--calls]` | first-fit packing in link order: every unit at its oracle segment and offset, all 9 segment ends exact; lists backward inter-unit references (U5 -> U4B, 5) |
| `python research/unitmap/dsblocks.py` | DS const/var block split per unit, checked against link order |
| `python research/unitmap/xmatch.py` | cross-version routine correspondence (v0.9/v1.0/HH94) used for boundary cuts |
| `python research/unitmap/asm_dos.py` | assembles the stock Dos objects (TASM 3.2) into `build/unitmap_rtl` for the exact Dos hits (tools/rtlobj.py) |
| `probe/a..e/*.PAS` | BPC probes for unit visitation order (interface vs implementation uses, uses cycle); build with tools/bpc.py |

Helpers: analyze.py (routine discovery, call graph), atoms/autoatoms/blocks/gaps/backcalls/dsmap/listing.py.
