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
| assembler forms not PROVEN | ~70 | 68 of 188 (0 of 189 after wave 11) |

"Before" figures were counted ad hoc; compare trends, not single units.

### Done (wave 11)
Subsystem reviews of every unit; docs/engine/ (7 pages); assembly origin audit (all 189 forms PROVEN); 134 renames.
Findings are in the sources, docs/engine/ and docs/DEBT.md.

### Running (wave 12, base a6487ba; `w11_kb` from wave 11 still runs)
| Worker | Scope | Model |
|---|---|---|
| `w12_core` | U6_3CD7 shared declarations; fillers and placeholders; unit name proposals | Opus |
| `w12_u5` | U5 U4C: drawing routines, main loop sections, locals | Sonnet |
| `w12_ui` | U2 U4 U4B U7A U7_3530 U7_38A2: locals, typed file records, sections | Sonnet |
| `w12_mid` | U9 U8 U1A U1B U3 U6_2CB1 MASI: shared constants, locals, asm operands | Sonnet |
| `w12_review` | independent reader: correctness of comments, names, engine pages; open questions | Opus |
| `w11_kb` | kb/*.csv against the source; structural checker | Sonnet |

### Next
1. Land `w11_kb` (rebase on the current KB), then wave 12 (three-way merge on a6487ba; rename lists last); act on the
   findings of `w12_review`.
2. Install the KB checker in tools/ and the gate if it is quick and has no false positives.
3. Apply the unit names (marked as ours) once no source-editing worker is running.
4. Runtime experiments the workers propose, when they settle a specific question.
5. Readability review by a reader who has not worked on the project: can each subsystem be followed from `src/`?
6. Retire matching-phase scaffolding that the full build makes redundant (per-unit harness stubs, skeletons).
