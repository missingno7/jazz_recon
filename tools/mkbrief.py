"""Write a worker brief (docs/workers/TEMPLATE.md filled from the unit map) and its routine capsules.

    python tools/mkbrief.py NAME UNIT [UNIT ...] [--extra TEXT] [--isolate] [--rules TEXT]

Writes build/workers/NAME/PROMPT.md and build/workers/NAME/caps/cap_SEG_START.txt (tools/capsule.py per routine of
research/data/routines.csv). --isolate: measured comparison; forbids reading other workers' directories and
regenerating capsules (a fresh capsule shows other workers' trials).
"""
from __future__ import annotations

import argparse
import csv
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

RULES = ("triage order, all BP-* rows, H-SYSANCHOR, H-PEERS, H-RETAIN; docs/workers/COMMON.md 'Declarations' for "
         "any symbol another unit owns")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("name")
    ap.add_argument("units", nargs="+")
    ap.add_argument("--extra", default="")
    ap.add_argument("--rules", default=RULES)
    ap.add_argument("--isolate", action="store_true")
    a = ap.parse_args()
    um = [r for r in csv.DictReader(open(ROOT / "research/data/unitmap.csv", encoding="utf-8"))
          if r["unit_id"] in a.units and r["kind"] in ("app", "asm-object")]
    rt = [r for r in csv.DictReader(open(ROOT / "research/data/routines.csv", encoding="utf-8"))
          if r["unit_id"] in a.units]
    wd = ROOT / "build" / "workers" / a.name
    (wd / "caps").mkdir(parents=True, exist_ok=True)
    for r in rt:
        out = wd / "caps" / f"cap_{r['seg']}_{r['start']}.txt"
        subprocess.run([sys.executable, str(ROOT / "tools/capsule.py"), f"{r['seg']}:{r['entry']}", "--end",
                        f"{int(r['end'], 16) + 1:X}", "--out", str(out)], check=True, stdout=subprocess.DEVNULL,
                       cwd=ROOT)
    parts = []
    for m in um:
        area = m["unit_id"].lower()
        parts.append(f"- **{m['unit_id']}** {m['seg']}:{m['start']}-{m['end']} ({m['len']} B, {m['kind']}, link order "
                     f"{m['link_order']}, {m['c_class']}): `src/{m['unit_id']}.PAS`, proof `tools/prove_{area}.py`, "
                     f"ledger area `{area}`, category `application`, one entry per routine (start..end incl. literal "
                     f"pool). DS typed consts {m['ds_const'] or '-'}, vars {m['ds_var'] or '-'}. Unit map role: "
                     f"{m['role']}. Boundary evidence: {m['evidence']}")
    tab = ["| unit | start | entry | end | bytes | frame | far refs from | near callers |", "|---|---|---|---|---|---|---|---|"]
    tab += [f"| {r['unit_id']} | {r['seg']}:{r['start']} | {r['entry']} | {r['end']} | {r['len']} | {r['frame']} | "
            f"{r['far_ref_segs'] or '-'} | {r['near_callers']} |" for r in rt]
    scope = "Reconstruct, as readable correctly typed Pascal (unit name = the id, PROV):\n" + "\n".join(parts) + \
        "\n\nRoutines (research/data/routines.csv):\n\n" + "\n".join(tab)
    known = ("Reference proofs: tools/prove_u4d.py (peers, harness stub of the owner unit), tools/prove_u7b.py "
             "(typed consts), tools/prove_u7_38a2.py. Landed units are in src/; foreign symbols: owner from "
             "research/data/unitmap.csv, names from kb/. A call into an unreconstructed unit goes to a harness-only "
             "stub and caps that routine at PARTIAL; report it at once, no trials owed.")
    if a.extra:
        known += "\n" + a.extra
    caps = f"`build/workers/{a.name}/caps/cap_*.txt`"
    if a.isolate:
        known += ("\nThis is a measured model comparison: other workers do the same task independently. Do not read any "
                  "other `build/workers/*` directory.")
        capline = caps + " - do not regenerate them (a fresh capsule would include the other workers' trials); " \
                         "for more context use tools/oracle.py."
    else:
        capline = caps + " - regenerate with `python tools/capsule.py SEG:OFF --out ...`."
    t = (ROOT / "docs/workers/TEMPLATE.md").read_text(encoding="utf-8")
    t = t[t.index("You are worker"):]
    goal = ("Maximise independently proven, readable, correctly typed Pascal. Every hypothesis trial goes through "
            f"`tools/rdiff.py ... --log build/workers/{a.name}/trials.jsonl --change \"...\"`. Write only under "
            f"build/workers/{a.name}/ (tool outputs under build/ are fine); no commits; leave no msdos.exe/DOSBox-X "
            "running; never wait for input. Final answer per COMMON.md plus the number of BPC builds.")
    capstr = "@CAPSULES@ — regenerate with `python tools/capsule.py SEG:OFF --out ...`."
    t = t.replace(capstr, capline) if capstr in t else t.replace("@CAPSULES@", capline)
    t = (t.replace("@NAME@", a.name).replace("@SCOPE@", scope).replace("@KNOWN@", known)
         .replace("@RULES@", a.rules).replace("@GOAL@", goal))
    (wd / "PROMPT.md").write_text(t, encoding="utf-8")
    print(wd / "PROMPT.md", len(rt), "routines")


if __name__ == "__main__":
    main()
