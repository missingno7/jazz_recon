# Phase 2 worker rules (semantic reconstruction; binary matching is complete)

Read AGENTS.md, docs/workers/COMMON.md, docs/13_semantic_recovery.md, docs/COMPILER.md and docs/DEBT.md first.
The owner's goal: a competent developer who has never seen the project understands how the original game works
from `src/` alone, plus short documents for the genuinely difficult parts. Prefer real understanding to cosmetic
change. Never invent certainty; when evidence does not decide, keep the neutral form and record the alternatives.

## Identity (never weakened)
- Work in a full mirror of the tree: copy `src/` (and changed specs) to `build/workers/NAME/mirror/`, record the
  base commit (`git rev-parse --short HEAD`) in your report. After each step:
  `python tools/build_full.py --files build/workers/NAME/mirror --out build/workers/NAME/full --strict`
  must exit 0. Never write to the shared `build/full` or `build/proof` directories; per-unit proofs (only if you
  change a harness spec) take `--work build/workers/NAME/proof`.
- Byte equality proves the bytes, not the names, types or meaning. Say how you know a meaning.

## Evidence for semantics (strongest first)
Complete data flow in src/ (every reader, writer, caller, initialiser) · game data files in assets/ (levels, sprites,
macros, saves, sounds) · historical editor and tools (docs/03, G_EDIT/Universal Game Editor, LBM TDInfo symbols,
MASI PLAY2) · other Jazz versions · community documentation (OpenJazz notes as hypothesis only). Label each
non-obvious claim PROVEN / STRONG / HYPOTHESIS / NEGATIVE in your report and KB rows; tiers ORIG / XBIN / IMPL /
COMM / PROV as docs/13. Existing descriptive names may be wrong: check them too, and say so when they are.

## Source edits
- Your scope lists the units you own; edit their whole text freely: locals, parameters, unit-level data, comments,
  labels, constants, enumerations, sub-ranges, typed records instead of raw byte indexing. Other units: only the
  call-site lines a change of yours forces.
- Shared declarations live in `src/U6_3CD7.PAS`: change types there when your evidence supports it (the integrator
  merges three-way). Renames of anything used outside your own units go into `renames.csv` (format:
  tools/rename.py), not into the sources.
- Keep genuine historical oddities (unused locals, odd constants, redundant statements); do not fix game bugs.
- Comments: concise and neutral, English. A header comment on each non-trivial routine says what it does, its inputs,
  units and side effects; inside, comment only the non-obvious (fixed-point formats, flag bits, kind codes, timing,
  hardware behaviour, historical quirks). No provenance or worker comments. Lines <= 126 characters (BP limit 127).
- Named constants for meaningful literals where this keeps the bytes (docs/13 section 13.4).

## Documentation
Subsystem workers write one page `build/workers/NAME/engine_<topic>.md` (the integrator places it in
docs/engine/): 1-3 screens, only what the source does not make obvious - algorithms, coordinate systems and units,
formulas, state machines as tables, update order, invariants, quirks, and open uncertainties that would matter to
a faithful reimplementation. No prose copy of the code.

## Experiments
BPC probe compiles are fine. Do not run the game; if a question needs a runtime experiment, describe it precisely
(question, setup, what to watch) in your report and the integrator runs it.

## Delivery
`build/workers/NAME/`: whole-file copies of changed src/specs, `deliver.json` (files, kb rows, debt, debt_resolved;
no ledger), `renames.csv` when needed, `engine_*.md`, and notes. `python tools/integrate.py build/workers/NAME
--dry-run` must pass. Write only under your directory; no commits; leave no msdos.exe/DOSBox-X running; never wait
for input. Final answer: first line `STATUS: done | partial | blocked | failed`, then at most 20 lines: what is now
understood, what changed, evidence labels, what stays uncertain and why, experiments proposed.

## Practical notes (from wave 11)
- KB evidence cells: parts separated by ` ; `, each starting with an `S##:` source code; no other semicolons.
- `renames.csv`: give `loc` for every row; leave out names you already applied in your own unit text except as KB rows.
- docs/engine/*.md are part of the project now: read the pages of your subsystem first, and correct them (deliver the
  whole page as `docs/engine/<page>.md` in `files`) instead of writing new ones.
- Never deliver a file you did not mean to change.
