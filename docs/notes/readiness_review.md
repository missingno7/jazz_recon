# Readiness review (2026-12-09): model pilot, proof mechanisms, skeleton, declarations, accounting

Answers to an external static review, item by item. Each item: classification (MUST-NOW / CONCURRENT / DEFER /
NOT-AN-ISSUE), what was investigated, evidence, verdict, what changed, what stays uncertain.

## 1. Model pilot (unit U7_38A2, 7:353F-38C5, 903 B, 7 routines)

Same brief (build/workers/pilot_*/PROMPT.md), same capsules (build/pilot_common/), separate directories, model and
effort set explicitly at launch. Tokens are the harness totals (no input/output/cache split is exposed for
subagents). Classes are re-proved by the integrator with the comparator as of commit be7d13c.

| Worker | Model / effort (as launched) | Tokens | Wall | Builds (self-reported) | Journal trials / repeats | Re-proved result |
|---|---|---:|---:|---|---|---|
| pilot_sonnet | Sonnet 5.5 / medium | 126,712 | 4m54s | ~17 BPC passes | 2 / 0 | 6 STRICT (699 B) + SaveMacro PARTIAL |
| pilot_opus | Opus 5.5 / low | 107,333 | 3m01s | ~10 BPC passes | 2 / 0 | claimed 6 STRICT; re-proved 3 STRICT (216 B) + 4 PARTIAL |
| pilot_haiku | Haiku 5.5 / high | 264,091 | 12m38s | ~11 builds (25-30 passes) | 8 / 2 | 6 STRICT (699 B) + SaveMacro PARTIAL |
| pilot_luna | GPT-6 Luna / high (Codex, cx) | - | stopped at ~7 min | - | - | INVALID: read the landed Sonnet solution (see below) |

- The Luna run is void: the integrator landed Sonnet's delivery while the pilot ran, and Luna read the landed
  probes/harness/u7_38a2.json and stub and adopted Sonnet's names. Lesson: nothing from a pilot unit lands until
  every pilot worker has finished. Luna is re-piloted against Sonnet 5.5 medium on U4E (4:3D24-3F81, 606 B),
  isolated, with capsule regeneration forbidden (a fresh capsule would show the other worker's trials).
- SaveMacro is PARTIAL for every worker for an external reason: its five far calls go to 6:3B3B in the
  unreconstructed unit U6_3CD7 (a harness stub). Bytes are identical. No model can do better before U6_3CD7.
- Opus's source is as good as the others; its *proof* overstated: its harness did not anchor System's DS data, so
  the System it bound differed from the oracle in 36 bytes, and sibling calls had no established identity. The
  comparator in use when it ran accepted numerically equal targets; the hardened one (item 2.3) does not. Fixing
  it is two spec/script edits, i.e. integrator effort, not model capability.
- **Cost is the primary metric, not tokens** (models differ ~40x in price per token). Billed usage from each
  worker's own transcript (`python tools/costs.py claude|codex ...`; the harness token totals above are not billed
  usage: Sonnet's run re-sent 2.56M cached tokens), list prices: Sonnet 27 requests, 2.56M cache reads, 125k cache
  writes, 30k output = **$1.13** (**$1.65 per proven KiB**); Opus 19 req, 1.53M / 106k / 19k = **$1.51** ($7.18 per
  KiB as delivered, $2.22 had its harness been right); Haiku 55 req, 9.16M / 259k / 147k = **$0.88** ($1.28 per KiB,
  long-prompt tier applied). The void Luna run cost $0.04 for 7 minutes (2.13M cached, 19k output at
  $0.10/$0.50/$0.01 per M, aggregator prices). Luna's per-token price is ~20x below Sonnet's, so it wins on price
  per match unless it proves far less; the U4E re-pilot measures exactly that.
- Quality: all three readable, same structure, correct frames/asm forms. Names: Sonnet neutral, Opus semantic guesses
  for foreign words (GameMode/Level/..., unproven), Haiku the best typing (`JoyBtn: array[0..3] of Boolean`).
  Haiku and Opus named the stub after the owner unit (U6_3CD7); Sonnet used an ad-hoc unit (fixed on landing).
- Landed: Sonnet's (sound proof, lowest integrator effort). Integrator changes: unit-init KB name, owner-unit stub.
- Escalation test: not applicable on this unit - nothing was left DIFF; the only residue is an external blocker.
  Needs a harder unit (QUEUE).
- Confounds (do not over-generalise): n = 1 easy unit (most routines matched on the first build); the comparator was
  hardened during the run (Sonnet and Haiku saw it, Opus did not); Haiku saw KB rows of the landed delivery
  (it reports it did not adopt them); token totals only.
- Policy conclusion: provisional policy stands - Sonnet 5.5 medium for unit matching, Opus 5.5 for DIFF residue,
  large routines, linker/proof review (not at effort low for proofs), Fable 5.2 only after a recorded Opus attempt.
  Haiku would be the cheapest per proven byte on easy units but is slow and repeats trials; per the user's choice the
  cheap tier is GPT-6 Luna at effort high or xhigh (never lower) via Codex `cx` (Haiku dropped); GPT-6.1/6.2 Sol to be
  evaluated later.

## 2. Proof mechanisms

### 2.1 Regression protection - MUST-NOW, CONFIRMED, FIXED (commit e61ba6d)
integrate.py ran only the delivered area's proof plus `--fast`; a change to a shared file (src/, probes/) could
break another area unnoticed. Now: the full gate runs before landing (red gate refuses) and after copying, inside
the rollback boundary. Demonstrated: a one-constant change to src/MASI.PAS was rolled back ("REGRESSION
masi:MASI.LoadSample ... ledger STRICT EXACT, proof RECONSTRUCTED"). verify.py also fails on STALE (proof better than
ledger) so ledgers cannot silently understate.

### 2.2 Whole-executable verification - CONCURRENT (mode exists), build DEFER
Three levels, documented in tools/verify.py: incremental (each ledger range re-proved), `--fast`, and `--full`
(runs tools/build_full.py, compares the whole file by SHA-256, fails on any difference; today it reports that no
full build exists). The MZ stub difference (11 bytes: `rtm.exe`->`rtm.000`, `dpmi16bi.ovl`->`dpmi.000`) is a
historical post-link packaging step (fresh BPC output carries the stock names; t602 confirms a fresh BPC stub is
byte-identical to stock), to be reproduced by an explicit tools/package.py, never by patching inside the build.
Reference projects (survey of the actual code): sam_recon and cervii_recon reached a full build only after every
routine matched; t602_recon has none yet. Uncertain: none for the mechanism; the build itself is future work.

### 2.3 Relocation equivalence and binding - MUST-NOW, CONFIRMED (partly), FIXED (commit be7d13c)
Findings, each verified on code:
- A relocation target numerically equal to the oracle's counted as STRICT without any identity check (a stub at
  the oracle address would pass) - CONFIRMED; it also let the Opus pilot's unanchored System through.
- Explicit bindings were trusted, never verified - CONFIRMED (prove_masi bound a System that differed in 36 bytes).
- Content binding relabelled differing immediates/displacements under a bijection - CONFIRMED (a changed constant
  could still bind).
- `routine_extent` stops at the first RET - CONFIRMED for content binding (code after an early return unchecked);
  undecodable bytes after a disassembly stop escaped the difference check - found during the fix.
- Cycle assumption in `same_routine` (memo set to True while recursing) - NOT-AN-ISSUE: every other byte must still
  match, so a cycle only assumes the routine under test, standard co-induction.
Changes: identity required (self range, DGROUP, or a binding verified byte- and relocation-shape-identical in the
same build); explicit bindings verified; contradictory bindings fail; content binding strict, extended to the next
entry evidence, every differing byte explained; proofs pass sibling/object ranges as `peers` (identity only while
the peer itself matches). Fixtures: tools/selftest_compare.py (9 cases: wrong target, stub at the oracle address,
unverified binding, conflicting bindings, numbers only, changed constant, code after the first RET, two positives),
run by every default verify. Re-proved: System, Crt, MASI (22), MASIASM - all classes unchanged once prove_masi's
harness anchors System/Crt data (it did not before; the old proof was right by luck of the comparator, now by
evidence). LEDGER.md states the rule and its assumption (DS operand offsets are raw bytes, equal because the harness
anchors data; final placement is a whole-build claim).

## 3. Skeleton-link readiness

| Question | Status | Evidence / plan | Class |
|---|---|---|---|
| Unit boundaries, link order, segment packing | PROVEN for all 28 units, 9 segment ends | research/unitmap/units.py reproduces first-fit packing in link order | NOT-AN-ISSUE |
| Open cuts: U6A vs U6_2CB1 head; U6B/U6_3CD7 at 39F0 or 3A33 | open | affect only workers on those units; resolve when scheduled (t602: some cuts are provably unrecoverable - byte-identical alternatives) | CONCURRENT |
| U4B/U5 cycle (5 backward refs) | implementation-uses cycle, consistent with BP visitation | probe/e in research/unitmap | CONCURRENT |
| $C classes | read from NE flags (segs 5/6 0x0D50, others 0x1D10) | harness placement attributes | NOT-AN-ISSUE |
| DS layout | per-unit const/var blocks known (dsblocks.py); harness anchors at oracle offsets | final placement is only provable by a whole link | CONCURRENT |
| Init order, $M, $D description, MZ stub/packaging, NE header fields | known from startup code (doc 07) and header; not yet built | needed only for the full build | DEFER |
| Asm objects (MASI object, U6_0994 386 object) | MASI done; U6_0994 to do | normal unit work | CONCURRENT |

Recommendation: no skeleton now. A progressively populated canonical skeleton would need size-exact placeholders for
unreconstructed units; those are harness constructs (allowed only in probes/, counted as nothing), and the per-unit
harness already places each unit at its oracle address with exact DS anchors. The marginal value of a skeleton is
verifying layout-level claims (DS placement, unit order, init order, header) earlier - worth building as a
harness-only `probes/skeleton` once ~5 units in different segments have landed (QUEUE), not before. The full build
proper stays DEFER (as in sam/cervii).

## 4. Shared declarations - CONFIRMED risk (seen in the pilot), FIXED by a rule
The pilot showed it: two workers declared the same four U6_3CD7 words under different names in different units
(an ad-hoc `U7Ext` vs a stub `U6_3CD7`). Rule added to docs/workers/COMMON.md: the owner (unit map) declares; before
it is reconstructed a harness-only stub named after the owner stands in; names/types/signatures come from kb/
(neutral PROV address names when behaviour is unproven; first landed wins; renames integrator-only across src/ and
probes/); no invented shared types unit (a types-only unit is byte-neutral but historically unfounded); file-format
records apart from runtime records; near/far and parameter sizes recorded from call-site bytes. Not over-engineered:
no generator or schema beyond kb/.

## 5. Reproducible evidence - CONFIRMED, FIXED (commit c77a9d0)
Unit-map scripts and probe sources moved from ignored build/workers/unitmap to research/unitmap/ (make_outputs.py
regenerates research/data/unitmap.csv and routines.csv byte-identically; units.py reproduces packing; xmatch.py the
cross-version correspondence), LBM pairing to research/lbm_pairs/ (reproduces the vga_names ratios). Docs no longer
cite ignored paths for evidence. Not committed: binaries, toolchains, dumps, failed experiments.

## 6. Progress accounting - CONFIRMED, FIXED (commit 3c6171f)
docs/STATUS.md is generated by tools/status.py from the ledgers and the unit map, separated into Jazz application /
third-party (MASI) / stock RTL / linker words, per class, with every ledger range cross-checked against the
inventory's owner, and literal-pool bytes counted apart from instructions. The gate fails when it is stale; landing
regenerates it. Stock Dos unit (7:3A78-3CBA, 579 B) proven STRICT EXACT (commit 78ff16a). Progress figures in docs
01-12 are marked historical in the docs index.

## 7. Worker efficiency rules
- 15-hypothesis minimum: wasteful only for external blockers - REVISED: a body mismatch still needs 15 logged
  hypotheses before `blocked`; a demonstrable blocker outside the body (stub/unreconstructed callee, layout cut, DS
  placement, toolchain limit) is reported at once. Pilot evidence: every worker finished early; the only residue
  was such an external blocker.
- Kept (evidence in docs/notes/workflow_review.md and the pilot): capsules (all workers started from them), rdiff
  journal with REPEAT detection (Haiku: 2 repeats flagged), COMPILER.md facts, handoff packet line, integrator-only
  shared writes (the pilot's naming conflict is exactly what they prevent), explicit model selection.
- Gap seen: workers ran some builds outside rdiff (journal shows 2-8 of ~10-30 builds). Accepted: proof-script
  runs are builds too; the journal is for hypothesis trials.

## 8. Summary of classification
MUST-NOW, done: 2.1, 2.3, 4 (rule), 5, 6, 7. CONCURRENT: open unit cuts, DS placement, asm object U6_0994, a
harness-only skeleton after ~5 units. DEFER: full build, packaging step. NOT-AN-ISSUE: packing/order/$C, the
same_routine cycle assumption. Gate after all changes: `python tools/verify.py` OK.
