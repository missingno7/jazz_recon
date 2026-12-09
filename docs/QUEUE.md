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

Likely later use (owner, 2026-12-09; out of scope here): a native, accuracy-focused OpenJazz fork, perhaps tested against the
running DOS game through our symbol addresses and MACRO.n replays. It sets priorities: what would stop a faithful
independent implementation comes first (timing, arithmetic, randomness, collision, actor lifecycle, animation-driven gameplay,
load-time transformations, replay); VGA, DPMI and compiled-sprite mechanics matter only for their effect.

### Metrics
| | Before wave 10 | After wave 10 |
|---|---|---|
| placeholder data names | 165 | 64 |
| placeholder routine names | 7 | 1 |
| U_/HG_/Gap fillers | 83 | 47 |
| `absolute` | 6 | 5 (all Bonus) |
| DEBT.md rows | 149 | 62 (triaged: open or genuine) |
| assembler forms not PROVEN | ~70 | 68 of 188 (0 of 189 after wave 11) |

"Before" figures were counted ad hoc; compare trends, not single units.

### Done (wave 11)
Subsystem reviews of every unit; docs/engine/ (7 pages); assembly origin audit (all 189 forms PROVEN); 134 renames.
Findings are in the sources, docs/engine/ and docs/DEBT.md.

### Done (waves 12-14)
Independent review and corrections; KB and symbol-map checkers in the gate; runtime observation (tools/observe.py); exactness and
visual pages; comprehension test (a model of the hero against 23 000 recorded passes); unit names.

### Running (wave 15: cold readers, base = the commit of this text)
| Worker | Scope | Model |
|---|---|---|
| `w15_play` | read gameplay units as a newcomer: water, wind, airboard, platforms, warps, bosses, level end; local names, comments | Sonnet |
| `w15_rest` | the same for Bonus, Menus, Scenes, Loader, Approach, InGame, Panel | Sonnet |

### Next
1. Land wave 15, then the final account.
2. Optional, owner's choice: retire matching-phase scaffolding that the full build makes redundant (per-unit harness stubs, skeletons).
