# Brief template (the integrator fills @...@ and launches the worker as a Claude subagent)

You are worker **@NAME@** of jazz_recon (D:/Prog/jazz_recon). Read AGENTS.md, docs/workers/COMMON.md and docs/LEDGER.md first;
they are your contract. Your directory: `build/workers/@NAME@/`.

## Scope
@SCOPE@

## Already known
@KNOWN@
Capsules (start here; prior trials included): @CAPSULES@ — regenerate with `python tools/capsule.py SEG:OFF --out ...`.
Relevant docs/COMPILER.md rows: @RULES@.

## Goal and budget
@GOAL@

Deliver per docs/workers/COMMON.md (deliver.json with files, ledger entries and kb rows; `integrate.py --dry-run`) and end with the STATUS line.
