"""Write a skeleton SLICE worker brief (big units, tools/skeleton.py) and the capsules of the slice's routines.

    python tools/mkslice.py NAME UNIT RANGE [RANGE ...] [--extra TEXT] [--setup]

RANGE is START-END in hex (oracle offsets inside the unit's segment, inclusive); every routine of
research/data/routines.csv whose start lies in a range belongs to the slice. --setup: the unit has no
probes/skeleton spec yet; the worker creates it (from probes/skeleton/u2.json as the pattern) before matching.
Writes build/workers/NAME/PROMPT.md and build/workers/NAME/caps/cap_SEG_START.txt.
"""
from __future__ import annotations

import argparse
import csv
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("name")
    ap.add_argument("unit")
    ap.add_argument("ranges", nargs="+")
    ap.add_argument("--extra", default="")
    ap.add_argument("--setup", action="store_true")
    a = ap.parse_args()
    rngs = [tuple(int(x, 16) for x in r.split("-")) for r in a.ranges]
    rt = [r for r in csv.DictReader(open(ROOT / "research/data/routines.csv", encoding="utf-8"))
          if r["unit_id"] == a.unit and any(lo <= int(r["start"], 16) <= hi for lo, hi in rngs)]
    if not rt:
        raise SystemExit("mkslice: no routines in the given ranges")
    wd = ROOT / "build" / "workers" / a.name
    (wd / "caps").mkdir(parents=True, exist_ok=True)
    for r in rt:
        subprocess.run([sys.executable, str(ROOT / "tools/capsule.py"), f"{r['seg']}:{r['entry']}", "--end",
                        f"{int(r['end'], 16) + 1:X}", "--out", str(wd / "caps" / f"cap_{r['seg']}_{r['start']}.txt")],
                       check=True, stdout=subprocess.DEVNULL, cwd=ROOT)
    seg = rt[0]["seg"]
    u = a.unit.lower()
    total = sum(int(r["len"]) for r in rt)
    tab = ["| start | entry | end | bytes | frame | far refs from | near callers |", "|---|---|---|---|---|---|---|"]
    tab += [f"| {r['seg']}:{r['start']} | {r['entry']} | {r['end']} | {r['len']} | {r['frame']} | "
            f"{r['far_ref_segs'] or '-'} | {r['near_callers']} |" for r in rt]
    landed = " ".join(sorted(f"src/{p.name}" for p in (ROOT / "src").glob("*.PAS")))
    setup = (f"\n**Setup first (you are the only {a.unit} setup worker):** there is no `probes/skeleton/{u}.json` yet. "
             f"Create it in your directory from `probes/skeleton/u2.json` as the pattern (unit geometry, data rows, "
             f"harness section with landed units as real sources), plus `tools/prove_{u}.py` from tools/prove_u2.py, "
             f"and an all-stub build: `python tools/skeleton.py build/workers/{a.name}/probes/skeleton/{u}.json --src "
             f"build/workers/{a.name}/src/{a.unit}.PAS --info` must list every routine and the stub build must verify "
             f"every stub at its oracle entry with module length = oracle unit length. Then match your slice.\n"
             if a.setup else "")
    text = f"""You are worker **{a.name}** of jazz_recon (D:/Prog/jazz_recon). Read AGENTS.md, docs/workers/COMMON.md and
docs/LEDGER.md first; they are your contract. Your directory: `build/workers/{a.name}/`.

## Scope: one SLICE of the big unit {a.unit} (skeleton harness)
Reconstruct, as readable correctly typed Pascal, the {len(rt)} routines below ({total} B) of unit {a.unit}
(segment {seg}, ranges {', '.join(a.ranges)}). Other workers match other slices of the same unit in parallel;
the integrator merges slices with `tools/skeleton.py merge`. Every routine outside your slice stays a
generated stub at its oracle offset; never edit, reorder or resize anything outside your slice.
{setup}
{chr(10).join(tab)}

## Skeleton workflow (tools/skeleton.py docstring; docs/LEDGER.md near-transfer rule)
1. Copy `src/{a.unit}.PAS` and `probes/skeleton/{u}.json` (if they exist) into `build/workers/{a.name}/src/` and
   `build/workers/{a.name}/probes/skeleton/`. Add your slice's routine blocks to the source (top-level routines at
   column 0 after `implementation`, nested routines inside their parent; a nested routine is matched only with
   its parent). Add to the spec only rows: name/declaration overrides for your routines and the stub callees you
   need, unit data rows, harness data/stub/bind rows.
2. Iterate: `python tools/prove_{u}.py --files build/workers/{a.name} --work build/workers/{a.name}/proof`, then
   `tools/rdiff.py` on the built EXE for diffs. The skeleton refuses to prove if any stub moved: a slice of the
   wrong total size fails at once naming the first displaced stub.
3. A stub callee's declaration is a hypothesis: record it as a `routines` override. A call into a stub leaves
   the caller PARTIAL ("identity unproven") until that callee is matched - expected, no trials owed.

## Already known
Landed units (real sources, never stub them): {landed} (stock Crt/Dos/System from the toolchain).
Foreign symbols: owner from research/data/unitmap.csv, names and types from kb/ (`kb.py loc`). Source form
(COMMON.md 'Source form', COMPILER.md BP-FORM, BP-HANDASM): match compiled code in Pascal; asm needs hard evidence
(capsule 'source form' line: frameless, Pascal-never instruction, 66h/67h prefix) or a failed Pascal trial;
deliver.json 'forms' rows for every routine holding asm. Shared globals (src/GLOBALS.PAS etc.): edit a copy in
your directory; name new variables after their DS offset (B_E1FE) or give a real name to an existing offset-named
one; the integrator merges copies with tools/varmerge.py, so never move or resize other declarations. KB rows: a
nested routine's name is its plain identifier with "nested in Parent (static link)" in the signature.
Capsules (start here; prior trials included): `build/workers/{a.name}/caps/cap_*.txt`.
Relevant docs/COMPILER.md rows: triage order, all BP-* rows, H-SYSANCHOR, H-PEERS, H-RETAIN.{chr(10) + a.extra if a.extra else ''}

## Goal and budget
Maximise independently proven, readable, correctly typed Pascal in your slice; stop at a clean routine boundary
when the budget runs out and deliver what is proven. Every hypothesis trial goes through
`tools/rdiff.py ... --log build/workers/{a.name}/trials.jsonl --change "..."`. Write only under
build/workers/{a.name}/ (tool outputs under build/ are fine); no commits; leave no msdos.exe/DOSBox-X running;
never wait for input. Deliver per docs/workers/COMMON.md: deliver.json with files (your `src/{a.unit}.PAS` and
`probes/skeleton/{u}.json` copies{', tools/prove_' + u + '.py' if a.setup else ''}), ledger entries (area `{u}`,
only your slice's routines), kb rows, forms and debt rows; run `integrate.py --dry-run`. Final answer per
COMMON.md (first line STATUS: ...) plus the number of BPC builds and the routines not done.
"""
    (wd / "PROMPT.md").write_text(text, encoding="utf-8")
    print(f"{wd / 'PROMPT.md'} {len(rt)} routines {total} B")


if __name__ == "__main__":
    main()
