# Queue (integrator-maintained; top = next)

State 2026-12-09: ledger = System (10:0002, 7,191 B) and Crt (9:375F, 1,595 B) RELOCATION EQUIVALENT (stock
library, `python tools/prove_library.py`); MASI object 9:31E9-375E (1,398 B) STRICT EXACT (`tools/prove_masiasm.py`,
DOSBox-X clock 07/13/1994 19:16:02); MASI Pascal unit 9:21DB-31E8 (4,110 B) 12 STRICT EXACT + 9 RELOCATION
EQUIVALENT (`tools/prove_masi.py`). All MASI in seg 9 is proven. No Jazz-own code matched yet. Matching stack ported from t602_recon
(docs/LEDGER.md); worker protocol docs/workers/.

## Wave 1 (running) — Claude subagents, briefs in build/workers/NAME/PROMPT.md
| Worker | Scope | Kind | Depends |
|---|---|---|---|
| `masi_obj` (**landed**) | MASI TASM object 9:31E9-375E (banner, code vars, 39 routines): assembler version/switches, clock for banner, harness placement | matching | — |
| `masi_unit` (**landed**) | MASI Pascal unit 9:21DB-31E8 (11 far interface routines, near helpers, init 31D7) with DS anchors; stub object in probes until masi_obj lands | matching | stub object |
| `unitmap` (**landed**: 28 units, research/data/unitmap.csv, routines.csv 492 routines) | unit boundaries for segs 1-9: routines → units, segment packing and `{$C}` attributes, DS ownership; research/data/unitmap.csv + docs/notes/unitmap.md | evidence | — |
| `vga_names` (**landed**: Palette 6:2766, SetPage 6:2794 XBIN; docs/notes/vga_names.md) | LBM.EXE (VGA29, TDInfo) ↔ Jazz seg 7 code correspondence → XBIN names | naming | — |

## Next
0. **Stock Dos unit 7:3A78-3CBA** into the library ledger (unitmap found it by exact rtlobj hits): extend
   tools/prove_library.py with Dos; integrator task, cheap.
1. **Skeleton link** (doc 10 step 3): unblocked by `unitmap` (28 units, link order, `$C` classes, DS blocks). Program + empty units reproducing NE header, segment
   count/flags/sizes, DS size, stack, `$D` string, stub; then fill units one by one. Open cuts to settle with it:
   U6A vs head of U6_2CB1, U6B/U6_3CD7 at 39F0 or 3A33 (DS const 12F0 harness test), U4B/U5 uses cycle.
2. **MASI interface completion**: MASI.PAS declares only the 11 object routines the unit itself calls; the other
   26 object publics need interface declarations (signatures from their `retf n` and Jazz call sites, capsule
   callers) before Jazz callers in segs 1-8 can be built. Small, Sonnet.
3. **Second pilot**: a small Jazz-own leaf unit picked from `unitmap` (helpers in seg 3 or 8); include a `Real`
   arithmetic probe for seg 2 (doc 14 §14.4: not yet covered by the codegen probe).
4. **Event-record semantics from data** (doc 13 §13.6 item 2) and **G_MAIN/G_EDIT → Jazz** naming (item 5).
5. Scale out unit by unit (leaf units first), one worker per unit; start with a 3-unit model pilot (Sonnet vs
   Haiku on neighbouring units, count tokens/trials/class) before fixing the tier rule in AGENTS.md.
6. **VGA29-style Palette/SetPage compile** (vga_names follow-up): BP7 `assembler`/inline forms with literal 3DAh
   against 6:2766/6:2794; would upgrade XBIN to proven correspondence. Small, Sonnet.
7. **Clock-controlled TASM in bpc.py** (`tasm_dosbox(src, date, time)`) from tools/prove_masiasm.py, so
   masi_unit and later objects share it (integrator task).
8. **Census/triage tool** on top of rdiff once several units are in flight (rayman `census.py` idea): classify each
   non-matching routine as layout/binding/declaration/body from its diff and print the COMPILER.md rows to try.
