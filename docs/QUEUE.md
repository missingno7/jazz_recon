# Queue (integrator-maintained; top = next)

State 2026-12-09 (late): see docs/STATUS.md (generated). Stock RTL proven except WinAPI (54 B); MASI fully
proven; first Jazz unit U7_38A2 landed (6 STRICT, SaveMacro PARTIAL on the U6_3CD7 stub). Comparator hardened
(identity rule, tools/selftest_compare.py). Readiness review: docs/notes/readiness_review.md.

## Wave 1 (running) — Claude subagents, briefs in build/workers/NAME/PROMPT.md
| Worker | Scope | Kind | Depends |
|---|---|---|---|
| `masi_obj` (**landed**) | MASI TASM object 9:31E9-375E (banner, code vars, 39 routines): assembler version/switches, clock for banner, harness placement | matching | — |
| `masi_unit` (**landed**) | MASI Pascal unit 9:21DB-31E8 (11 far interface routines, near helpers, init 31D7) with DS anchors; stub object in probes until masi_obj lands | matching | stub object |
| `unitmap` (**landed**: 28 units, research/data/unitmap.csv, routines.csv 492 routines) | unit boundaries for segs 1-9: routines → units, segment packing and `{$C}` attributes, DS ownership; research/data/unitmap.csv + docs/notes/unitmap.md | evidence | — |
| `vga_names` (**landed**: Palette 6:2766, SetPage 6:2794 XBIN; docs/notes/vga_names.md) | LBM.EXE (VGA29, TDInfo) ↔ Jazz seg 7 code correspondence → XBIN names | naming | — |

## Next
Leafness (far calls into unreconstructed Jazz units, research/unitmap): U7B, U4E, U4D none; U1C, U6_2CB1 only
MASI (need item 1); U6_3CD7 only U7B (unblocks SaveMacro, U1B, U4A).
1. **Wave 2 (Sonnet 5.5 medium)**: U7B 7:38C6-3A77 (434 B), U4E 4:3D24-3F81 (606 B), U4D 4:3756-3D23 (1,486 B),
   MASI interface completion (26 object publics declared, signatures from `retf n` and Jazz call sites).
2. Then U6_3CD7 6:39F0-3D2E (after U7B; settles its 39F0/3A33 cut), U1C, U6_2CB1 (after MASI interface).
3. **Escalation test** (pilot left none): the first routine a Sonnet worker leaves DIFF goes to Opus 5.5 with source,
   trials.jsonl and the handoff packet; record tokens and outcome in readiness_review.md.
4. **Harness-only skeleton** (`probes/skeleton`) once ~5 units in different segments have landed: whole link with
   size-exact harness placeholders for the rest, to check DS placement, unit/init order and header fields early.
   Full build (tools/build_full.py + tools/package.py for the MZ stub names) stays deferred.
5. **Crt.NoSound content binding**: too short for `content_bindings` (min_len 8); a uniqueness-checked shorter
   extent or a verified whole-Crt binding at 9:375F. Matters only once SaveMacro's stub is gone.
6. **Event-record semantics from data** (doc 13 §13.6 item 2) and **G_MAIN/G_EDIT → Jazz** naming (item 5).
7. **VGA29-style Palette/SetPage compile** (vga_names follow-up) against 6:2766/6:2794. Small, Sonnet.
8. **Clock-controlled TASM in bpc.py** (`tasm_dosbox(src, date, time)`) from tools/prove_masiasm.py.
9. **Census/triage tool** on top of rdiff once several units are in flight.
