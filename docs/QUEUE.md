# Queue (integrator-maintained; top = next)

State 2026-12-09 (night): every code byte of segments 1-10 is covered by a ledger proof (docs/STATUS.md):
application 43.6 KB STRICT EXACT, 68.8 KB RELOCATION EQUIVALENT, 77.2 KB PARTIAL; MASI and stock RTL complete.
All 22 Pascal units compile against src/ (srccheck); U5 is assembled from skeleton slices (probes/skeleton/u5.json).
Earlier waves (1-8) and their findings: docs/COMPILER.md, docs/LEDGER.md, git history.

## Running (wave 9)
| Worker | Scope | Model |
|---|---|---|
| `w8_full` | whole-program build prototype (all units, oracle order; report + fixes) | Opus |
| `w9_pal` | U6_2CB1 palette block 427C-577B as natural declarations; users without aliases | Sonnet |
| `w9_nmg1`, `w9_nmg2` | names for the U6_3CD7 globals below / from DS:E200 (renames.csv) | Sonnet |
| `w9_nmr5`, `w9_nmr2` | names for U5 routines/data; U2, U6_0994, U1A, U3, U6B, MASI routines/data | Sonnet |

Naming deliveries are `renames.csv` files applied with `python tools/rename.py FILE --write` (one at a time,
then `python tools/verify.py`); collisions between workers are settled at landing.

## Full build (w8_full, landing in preparation)
The whole program built byte-identical to JAZZ.EXE (all 12 NE segments, header, tables, length 239872) from HEAD
b2b8a18 plus fixes (uses clauses, `{$C}` on U6_2CB1, DS fixes, `{$D}` in JAZZ.PAS). Only difference: the MZ stub
names rtm.exe/dpmi16bi.ovl where the oracle has rtm.000/dpmi.000 (11 bytes; HYPOTHESIS: a post-link step, decision
pending). Landing: src/ self-contained (U2/U5 declarations out of the skeleton specs), tools/build_full.py, then
verify.py --full classifies every ledger range from the full build (expected: all 446 ranges STRICT EXACT).

## Next
1. **PARTIAL -> RELOCATION EQUIVALENT (77 KB, 82 entries).** Every PARTIAL has identical bytes; the gap is far
   calls bound to harness stubs or rejected binds (top targets: DrawText 7:1659 65 sites, Fatal 6:3A7C 50,
   MASI DrvFn04/26/27/28/15/06 ~80, TextWidth, PlayScene, PlaySfx). Route: the whole-program build (w8_full) binds
   every call at its real target; otherwise per-harness rebinding with real units (u1a harness: real U7A/U4).
   Tally script: build/merge/reasons.py (run once; no need to repeat per landing).
2. **DGROUP initialised data (seg 11, 2,890 B unproven)**: typed constants are proven per unit; the remaining
   image bytes come with the full build (`verify.py --full`).
3. **Shared layout debt** (docs/DEBT.md): TMenu tail fields; DrawList 256 vs DrawQueue 128; uses order (MASI before
   U6_3CD7); unit-private `absolute` aliases; spare locals kept for frame size.
4. **Locals and parameters**: placeholder locals (U1, U2, Spare...) inside routines; a later naming pass per unit.
5. **Event-record semantics from data** (doc 13 §13.6 item 2) and G_MAIN/G_EDIT -> Jazz naming (item 5).
