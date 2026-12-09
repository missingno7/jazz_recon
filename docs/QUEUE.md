# Queue (integrator-maintained; top = next)

State 2026-12-09 (night): every code byte of segments 1-10 is covered by a ledger proof (docs/STATUS.md):
application 43.6 KB STRICT EXACT, 68.8 KB RELOCATION EQUIVALENT, 77.2 KB PARTIAL; MASI and stock RTL complete.
All 22 Pascal units compile against src/ (srccheck); U5 is assembled from skeleton slices (probes/skeleton/u5.json).
Earlier waves (1-8) and their findings: docs/COMPILER.md, docs/LEDGER.md, git history.

## Phase 2: source quality (owner decision 2026-12-09)
Binary matching is closed; the goal now is a coherent, readable, deeply understood source: DEBT.md, provisional
structures, anonymous variables and fields, uncertain unit boundaries, unexplained constants, matching-specific
constructs. Every change keeps the full build identical (verify.py enforces it). No invented certainty: where the
original structure cannot be recovered uniquely, the alternatives are recorded.

Metrics at the start (2026-12-09): 165 placeholder data names, 7 placeholder routine names, 44 anonymous
record fields in U6_3CD7, 83 U_/HG_/Gap fillers, 6 `absolute`, 48 Spare locals, 258 BASM statements in Pascal
routines (forms: ~120 PROVEN hard, ~70 STRONG after a failed Pascal trial), 149 DEBT rows.

### Running (wave 10)
| Worker | Scope | Model |
|---|---|---|
| `w10_link` | DS:01BC zero block owner/type; the 3 uses edges without reference; U6A/U6_2CB1 cut | Opus |
| `w10_recs` | record types: named, typed fields (ActRec, SpanRec, DrawRec, AnimDef, TMenu, ...) | Sonnet |
| `w10_types` | global variable/constant types (DEBT "type" rows, naming notes) | Sonnet |
| `w10_debt` | DEBT.md triage against the complete tree; work packages (read-only) | Sonnet |
| `w10_nm7`, `w10_nm4` | names for the remaining placeholder data (rename lists, applied after source copies) | Sonnet |

## Binary matching: complete
`src/` alone builds JAZZ.EXE (`tools/build_full.py`); the documented post-link step `tools/package.py` makes it
byte-identical to the shipped file (SHA-256), enforced by `tools/verify.py` on every run (docs/06 "Distribution
packaging"). Every ledger range is STRICT EXACT. From here on every change must keep this.

## Next
1. ~~PARTIAL -> RELOCATION EQUIVALENT~~ done by the full build. Every PARTIAL has identical bytes; the gap is far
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
