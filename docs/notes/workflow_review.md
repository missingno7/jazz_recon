# Workflow efficiency review (2026-12-09)

Question: which handoff and trial-loop ideas from other recon projects (ke4, t602, m602, rayman, jng, pop2,
pre2, hercules, kegg, blupi, lameduke, icytower) and external decomp work pay off for jazz. Tokens are the
cost; wall time is cheap here (BPC compile 0.23 s, harness proof 0.76 s, full gate 2.0 s incl. DOSBox-X).

## Wave 1 measurements (Claude subagents)
| Worker | Tokens | Tool calls | Time | Result | Where tokens went |
|---|---|---|---|---|---|
| vga_names | 180k | 49 | 7.2 min | 2 XBIN, 2 PROV | own full dumps of seg6/seg7 ranges (32 KB of text) |
| masi_obj | 170k | 48 | 8.9 min | 1,398 B STRICT EXACT | 90 KB of oracle dumps; ~18 of ~30 TASM runs were version/switch trials whose result is now a COMPILER.md row |
| masi_unit | 246k | 44 | 14.2 min | 4,110 B: 12 STRICT + 9 RELOC | ~18 BPC passes; got rdiff/journal mid-run: 3 journaled trials, 0 repeats, all 3 contrasts became COMPILER.md rows |

## Adopted (with the reason it applies here)
| Idea (source) | Jazz form | Evidence it helps |
|---|---|---|
| Shared compiler-facts file with rule IDs and "do not try" (rayman COMPILER.md, ke4 addendum, pop2 codegen-rules) | docs/COMPILER.md | masi_obj spent ~18 assemblies settling TASM version, `/m`, ??date; masi_unit links the same object and would repeat them. Rayman: one fact re-derived 8x before distillation. |
| Triage order: neighbour/layout, binding, declaration, then body (rayman W-LAYOUT/W-BIND, ke4) | COMPILER.md header, COMMON.md loop | Same mechanism here: near calls inside a segment, DS anchors; our own harness had 3 layout causes (H-ATTR/H-ORDER/H-DGROUP) that looked like code differences. |
| Context packet per routine (pop2/kegg context.py, pre2 graph.py) | tools/capsule.py | 6:2766 capsule 1.0 KB vs worker dumps 10-69 KB; callers/callees/DS refs otherwise need several tool calls each. Checked against proven MASIASM PROC extents (3275/3288/33C8 exact). |
| Diff-only trial feedback (N64 agent write-up, blupi residues) | tools/rdiff.py | One summary line + hunks instead of two full disassemblies. |
| Repeat-output detection, per-worker trial journal (jng: 57% of compiles repeated; pop2 --trial) | `rdiff.py --log --change` | Cheap (hash of the normalised range). Benefit for BP7 unmeasured: Pascal has fewer no-op spellings than C, so expect less than jng's 57%. |
| Effort bounds: min 15 hypotheses (ke4), max ~8 per family without new evidence (jng) | COMMON.md | Both failure modes seen elsewhere; numbers unmeasured here. |
| Fixed handoff packet line (ai_decomp agents.md, hercules) | COMMON.md final answer | masi_obj's free-form answer was 12 items; the packet keeps the next worker from re-reading. |
| No idle slots, one unit per worker (ke4 LESSONS, jng funcmerge pain) | AGENTS.md | Disjoint ownership already; avoids merge tooling. |

## Rejected or deferred (and why)
| Idea | Decision |
|---|---|
| decomp-permuter / permutation grids | Not applicable (no Pascal mutator); grids measured ~1 win per thousands of compiles elsewhere. Banned in COMPILER.md. |
| Compile caching / dedup per verify run (hercules) | Full gate is 2.0 s. Revisit only if it passes ~60 s. |
| Census/triage tool (rayman census.py) | Deferred (QUEUE 8): needs many non-matching routines; build on rdiff when several units are in flight. |
| Blocker ledger ranking (pop2, hercules) | Deferred: 2 workers running; QUEUE.md is enough. |
| Disk pruning gates (rayman, lameduke) | 200 MB budget per worker, few workers; not needed yet. |
| Model-tier rule (ke4 pilot) | Written as PROVISIONAL; a 3-unit pilot on Jazz units decides (QUEUE 5). |
| Fast host vs canonical host (lameduke) | Already have it: MS-DOS Player 0.08-0.23 s; DOSBox-X only where the clock/locale matters (TA-DATE). |
| Mandatory REPORT.md | Made optional: the final answer is the report the integrator reads; a file duplicated it. |
| Generated briefs (ke4 brief.py) | Deferred: TEMPLATE.md + capsule `--out` covers it until units are briefed in batches. |
| Cards/epochs/lease DBs/readiness gates (ai_decomp "do not build") | Not built. |

## Capsule defects found while checking it (fixed)
- Extent from "first ret" cut routines with early returns (9:33C8); extent from "next KB proc" overran by KB
  sparseness (6:2794 → 5,360 B). Now: next entry evidence (relocation target, near-call target, ENTER/`55 89 E5`
  prologue, KB proc); both figures printed.
- DS refs in MASI asm are code variables (DS switched by the caller); output states the DGROUP assumption.

## Integrator defects found while landing masi_unit (fixed)
- `kb_merge.py` joined `alt` with a space and repeated names already present → kb check rejected the landing.
  Now `;`-joined and deduplicated.
- The gate only failed on claims better than the proof; masi_unit's deliver.json carried stale draft classes
  (7 entries understated, e.g. LoadPsm RECONSTRUCTED while the proof says RELOCATION EQUIVALENT). `verify.py`
  now fails with `STALE` when a ledger understates its proof, so ledger and proof agree exactly.

## Open measurement
Repeat detection showed 0 repeats in its first 3 trials; keep it (cost ~0) but judge it after a full unit wave.

## Model choice evidence (2026-12-09)
| Model | API $/MTok in/out | Retrobench v0.4.15 (N64 MIPS/IDO byte-match %) | ke4 pilot (Watcom/BCC C, neighbouring ranges) |
|---|---|---|---|
| Fable 5.2 | 8 / 40 | 99.9 | - |
| Opus 5.5 | 4 / 20 | 98.4 | reserved for Sonnet's DIFF residue |
| Sonnet 5.5 | 2 / 10 | 84.2 | medium effort: 25/27 STRICT, ~204k tokens, ~45 compiles, 11 min |
| Haiku 5.5 | 0.10 / 0.50 (prompt <=100K; 0.50 / 2.50 beyond) | 56.9 | high effort: 7/19 STRICT (isolated only), ~330k tokens, ~150 compiles |
Retrobench gives no cost, token or effort data and covers only IDO/MIPS; BP7 is a non-optimising compiler, so the
gap between tiers may be smaller here (HYPOTHESIS, the pilot measures it). Wave 1 workers ran without a model
override (session model) and used 170k-306k tokens each.
