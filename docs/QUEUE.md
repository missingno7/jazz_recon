# Queue (integrator-maintained; top = next)

State 2026-12-09: binary matching is complete (every ledger range STRICT EXACT). `src/` alone builds JAZZ.EXE
(`tools/build_full.py`); the documented post-link step `tools/package.py` makes it byte-identical to the shipped
file (docs/06 "Distribution packaging"). `tools/verify.py` enforces both. Every change below must keep this.
Matching-phase findings: docs/COMPILER.md, docs/LEDGER.md, git history.

## Phase 2: semantic reconstruction (owner brief 2026-12-09)
Goal: a competent developer who has never seen the project understands the original game from `src/`, plus short
documents for the difficult parts. Workstreams: (1) Pascal vs genuine assembly, (2) reconstruction debt,
(3) data structures, (4) symbols, (5) knowledge base, (6) engine understanding, (7) readability. No invented
certainty; no bug fixes, modernisation or OpenJazz work. Worker rules: docs/workers/PHASE2.md.

### Metrics
| | Before wave 10 | After wave 10 |
|---|---|---|
| placeholder data names | 165 | 64 |
| placeholder routine names | 7 | 1 |
| U_/HG_/Gap fillers | 83 | 47 |
| `absolute` | 6 | 5 (all U3) |
| DEBT.md rows | 149 | 62 (triaged: open or genuine) |
| assembler forms not PROVEN | ~70 | 68 of 188 |

"Before" figures were counted ad hoc; compare trends, not single units.

### Running (wave 11, base 3a20c62)
Each subsystem worker owns whole units (text, locals, types, comments) and writes `engine_<topic>.md`.
| Worker | Scope | Model |
|---|---|---|
| `w11_player` | U5 U1C U1B U4C: loop order, timing, player physics, camera | Sonnet |
| `w11_actors` | U8: EventRec/ActRec fields, kind dispatch, lifecycle, bosses | Opus |
| `w11_shots` | U9 U4D U4A U6A: shots, effects, sprite tables and drawing | Sonnet |
| `w11_world` | U1A U6_0994 U6_2CB1: level files, tiles, masks, palettes, rendering | Opus |
| `w11_bonus` | U3: bonus level, projection, memory overlays | Sonnet |
| `w11_ui` | U2 U4 U4B U7A U7_3530 U7_38A2 JAZZ: menus, saves, macros, scenes, input | Sonnet |
| `w11_sound` | MASI MASIASM U6B U7B U4E: music, effects, file helpers | Sonnet |
| `w11_asm` | assembly origin audit: the 68 forms below PROVEN, MASI.PutLong | Opus |
| `w11_kb` | kb/*.csv against the source; structural checker | Sonnet |

### Next
1. Land wave 11 (source-editing deliveries first, three-way merge on 3a20c62; rename lists after them).
2. Install the KB checker in tools/ and the gate if it is quick and has no false positives.
3. Second pass: U6_3CD7 (shared declarations) as one coherent unit - grouping, types, comments; unit names by
   responsibility (marked as ours).
4. Runtime experiments the workers propose, when they settle a specific question.
5. Readability review by a reader who has not worked on the project: can each subsystem be followed from `src/`?
6. Retire matching-phase scaffolding that the full build makes redundant (per-unit harness stubs, skeletons).
