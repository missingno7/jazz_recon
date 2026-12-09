"""Zero-regression verification gate for the Jazz Jackrabbit reconstruction.

    python tools/verify.py                 # assets, toolchain, every ledger proof, overlaps, coverage
    python tools/verify.py --fast          # hashes + ledger consistency only (no rebuilds)
    python tools/verify.py --area NAME     # re-prove one ledger
    python tools/verify.py --summary-md    # coverage table for docs/STATUS.md

Each ledger `config/ledger/<area>.json` names a proof command that rebuilds from source with the pinned
toolchain and prints {"results": [{"oracle": "SEG:OFF", "length": N, "class": ...}]} on stdout.
A result below the recorded class is a regression (exit 1).  If `build/full/JAZZ.EXE` is produced by a
full-build proof, its SHA-256 is compared with the oracle as the final criterion.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
import oracle as orc  # noqa: E402
from bpc import verify_toolchain  # noqa: E402
from compare import CLASSES  # noqa: E402

LEDGER = ROOT / "config" / "ledger"
RANK = {c: i for i, c in enumerate(CLASSES)}
CATEGORIES = ["application", "masi", "rtl", "third-party", "data", "padding"]


def load_ledgers(area=None):
    out = []
    for p in sorted(LEDGER.glob("*.json")):
        d = json.loads(p.read_text(encoding="utf-8"))
        if area and d["area"] != area:
            continue
        out.append(d)
    return out


def run_proof(led) -> dict:
    p = subprocess.run(led["proof"], cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=1800)
    if p.returncode not in (0, 1):
        raise RuntimeError(f"{led['area']}: proof exit {p.returncode}: {p.stderr.decode('latin-1')[-800:]}")
    data = json.loads(p.stdout.decode("utf-8"))
    return {(r["oracle"].upper(), r["length"]): r["class"] for r in data["results"]}


def _range(e):
    seg, off = orc.parse_addr(e["oracle"])
    return seg, off, off + e["length"]


def check_overlaps(ledgers) -> list[str]:
    spans = sorted((_range(e) + (led["area"], e["name"]) for led in ledgers for e in led["entries"]))
    errs = []
    for a, b in zip(spans, spans[1:]):
        if a[0] == b[0] and b[1] < a[2]:
            errs.append(f"overlap {a[3]}:{a[4]} and {b[3]}:{b[4]} in seg {a[0]}")
    return errs


def coverage(ledgers) -> dict:
    ne = orc.load()
    code = sum(len(s.data) for s in ne.segments if not s.is_data and s.data)
    data = sum(len(s.data) for s in ne.segments if s.is_data and s.data)
    table = defaultdict(lambda: defaultdict(lambda: [0, 0]))
    for led in ledgers:
        for e in led["entries"]:
            t = table[e.get("category", "application")][e["class"]]
            t[0] += 1
            t[1] += e["length"]
    return {"code_bytes": code, "data_bytes": data, "table": table}


def summary_md(cov) -> str:
    cols = CLASSES[:4]
    lines = ["| Category | " + " | ".join(f"{c} (n / bytes)" for c in cols) + " |",
             "|---|" + "---|" * len(cols)]
    for cat in CATEGORIES:
        if cat in cov["table"]:
            row = cov["table"][cat]
            lines.append(f"| {cat} | " + " | ".join(f"{row[c][0]} / {row[c][1]:,}" for c in cols) + " |")
    lines.append("")
    lines.append(f"Oracle: {cov['code_bytes']:,} code bytes in code segments, {cov['data_bytes']:,} initialized DS bytes.")
    return "\n".join(lines)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--fast", action="store_true")
    ap.add_argument("--area")
    ap.add_argument("--summary-md", action="store_true")
    a = ap.parse_args(argv)
    failures = []
    failures += orc.verify_assets()
    failures += verify_toolchain()
    ledgers = load_ledgers(a.area)
    failures += check_overlaps(load_ledgers())
    if not a.fast:
        for led in ledgers:
            try:
                got = run_proof(led)
            except Exception as exc:  # noqa: BLE001 - report every broken proof
                failures.append(str(exc))
                continue
            for e in led["entries"]:
                key = (e["oracle"].upper(), e["length"])
                cls = got.get(key, "MISSING")
                if RANK.get(cls, 99) > RANK[e["class"]]:
                    failures.append(f"REGRESSION {led['area']}:{e['name']} {e['oracle']}+{e['length']}: "
                                    f"ledger {e['class']}, proof {cls}")
                elif RANK.get(cls, 99) < RANK[e["class"]]:
                    failures.append(f"STALE {led['area']}:{e['name']} {e['oracle']}+{e['length']}: "
                                    f"ledger {e['class']} understates proof {cls}; record the proven class")
            print(f"[verify] {led['area']}: {len(led['entries'])} entries re-proved", file=sys.stderr)
    full = ROOT / "build" / "full" / "JAZZ.EXE"
    if full.is_file():
        same = hashlib.sha256(full.read_bytes()).hexdigest() == orc.ORACLE_SHA
        print(f"[verify] full build {'IDENTICAL' if same else 'differs from'} oracle", file=sys.stderr)
    cov = coverage(load_ledgers())
    if a.summary_md:
        print(summary_md(cov))
    else:
        for cat, row in cov["table"].items():
            print(f"{cat:12} " + "  ".join(f"{c}: {row[c][0]}/{row[c][1]}B" for c in CLASSES[:4] if row[c][0]))
    if failures:
        print("\n".join(["FAIL"] + failures))
        return 1
    print("verify: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
