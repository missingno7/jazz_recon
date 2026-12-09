"""Zero-regression verification gate for the Jazz Jackrabbit reconstruction.

    python tools/verify.py                 # assets, toolchain, every ledger proof, overlaps, coverage
    python tools/verify.py --fast          # hashes + ledger consistency only (no rebuilds)
    python tools/verify.py --area NAME     # re-prove one ledger
    python tools/verify.py --summary-md    # coverage table for docs/STATUS.md
    python tools/verify.py --full          # with --area/--fast: also run the whole-program build

Levels, never mixed: (1) every ledger proof re-run (per-unit harnesses); (2) the whole-program build
(tools/build_full.py, part of the default run): src/ alone builds JAZZ.EXE into a fresh build/full and every
byte outside the MZ stub must equal the oracle; each ledger range counts at the better of its unit proof and
the full build; (3) packaging: tools/package.py applies the original distribution's post-link rename of the DPMI loader
files (rtm.exe/dpmi16bi.ovl -> rtm.000/dpmi.000, 11 bytes in the MZ stub) to a separate copy; the raw build
must differ from the oracle in exactly those bytes, and the packaged file must equal the oracle byte for byte
(SHA-256). Raw output (build/full/bpc) and packaged file (build/full/package) are kept apart.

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
    try:
        data = json.loads(p.stdout.decode("utf-8"))
    except ValueError:
        raise RuntimeError(f"{led['area']}: proof printed no JSON (exit {p.returncode}): "
                           f"{(p.stdout + p.stderr).decode('latin-1')[-800:]}") from None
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


def verify_full() -> tuple[list[str], dict]:
    """Fresh whole-program build from src/ (tools/build_full.py --ledger --strict into build/full).

    Fails on any difference outside the MZ stub. The stub (DPMI loader names rtm.exe/dpmi16bi.ovl where the shipped
    file has rtm.000/dpmi.000) is reported apart: it is a packaging step, not compiler output. Returns the failures
    and the full-build class of every ledger range, keyed like the ledger entries."""
    script = ROOT / "tools" / "build_full.py"
    if not script.is_file():
        return ["FULL: no full build yet (tools/build_full.py missing)"], {}
    out = ROOT / "build" / "full"
    p = subprocess.run([sys.executable, str(script), "--ledger", "--strict", "--out", str(out)], cwd=ROOT,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, timeout=3600)
    err = p.stderr.decode("latin-1")
    if p.returncode:
        return [f"FULL: build_full.py exit {p.returncode}: {err[-1500:]}"], {}
    rep = json.loads((out / "report.json").read_text(encoding="utf-8"))
    classes = {(r["oracle"].upper(), r["length"]): r["full"] for r in rep.get("ranges", [])}
    raw_path = Path(p.stdout.decode().strip().splitlines()[-1])           # raw compiler output, kept as is
    return package_checks(raw_path), classes


def package_checks(raw_path: Path) -> list[str]:
    """The documented post-link step (tools/package.py) on the raw build: the raw build may differ from the
    oracle only in the loader-name bytes, the original and shipped values must be exactly as documented, the
    step may change nothing else, and the packaged file must equal the oracle (bytes and SHA-256)."""
    import package as pkg
    raw, orig = raw_path.read_bytes(), orc.ORACLE.read_bytes()
    fails = []
    allowed = {off + i for off, old, new in pkg.FIELDS for i in range(len(old)) if old[i] != new[i]}
    diff = {i for i in range(min(len(raw), len(orig))) if raw[i] != orig[i]}
    if len(raw) != len(orig) or diff != allowed:
        extra = sorted(diff - allowed)
        fails.append(f"FULL: raw build differs from the oracle outside the {len(allowed)} loader-name bytes "
                     f"({len(extra)} B, first {extra[0]:04X})" if extra else
                     f"FULL: raw build length {len(raw)} vs {len(orig)} or loader bytes not all different")
    for off, old, new in pkg.FIELDS:
        if raw[off:off + len(old)] != old:
            fails.append(f"FULL: raw loader field at {off:04X} is {raw[off:off + len(old)]!r}, expected {old!r}")
        if orig[off:off + len(new)] != new:
            fails.append(f"FULL: oracle loader field at {off:04X} is {orig[off:off + len(new)]!r}, expected {new!r}")
    out = ROOT / "build" / "full" / "package" / "JAZZ.EXE"
    try:
        packed = pkg.package(raw)
    except ValueError as exc:
        return fails + [f"FULL: packaging refused: {exc}"]
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_bytes(packed)
    if packed != orig or hashlib.sha256(packed).hexdigest() != orc.ORACLE_SHA:
        fails.append("FULL: packaged executable is not identical to the oracle")
    if not fails:
        print(f"[verify] FULL BUILD: raw compiler output {raw_path.relative_to(ROOT)} equals the oracle except the "
              f"{len(allowed)} documented loader-name bytes; packaged {out.relative_to(ROOT)} (tools/package.py) "
              f"is IDENTICAL to the oracle, SHA-256 {orc.ORACLE_SHA[:12]}...", file=sys.stderr)
    return fails


def upgrade(area, key, cls):
    """Record a proof class better than the ledger's (e.g. a skeleton stub callee has been matched since)."""
    p = ROOT / "config" / "ledger" / f"{area}.json"
    d = json.loads(p.read_text(encoding="utf-8"))
    for e in d["entries"]:
        if (e["oracle"].upper(), e["length"]) == key:
            e["class"] = cls
    p.write_text(json.dumps(d, indent=2) + "\n", encoding="utf-8")


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("--fast", action="store_true")
    ap.add_argument("--area")
    ap.add_argument("--record-upgrades", action="store_true",
                    help="write a better proven class into the ledger (a callee matched since; integrate.py uses it)")
    ap.add_argument("--summary-md", action="store_true")
    ap.add_argument("--full", action="store_true", help="fresh whole-program build must equal the oracle file")
    a = ap.parse_args(argv)
    failures = []
    failures += orc.verify_assets()
    failures += verify_toolchain()
    ledgers = load_ledgers(a.area)
    failures += check_overlaps(load_ledgers())
    full = {}
    if a.full or not a.fast:                       # ledger classes may come from the full build
        f, full = verify_full()
        failures += f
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
                if key in full and RANK.get(full[key], 99) < RANK.get(cls, 99):
                    cls = full[key]          # the whole-program build proves this range at a better class
                if RANK.get(cls, 99) > RANK[e["class"]]:
                    failures.append(f"REGRESSION {led['area']}:{e['name']} {e['oracle']}+{e['length']}: "
                                    f"ledger {e['class']}, proof {cls}")
                elif RANK.get(cls, 99) < RANK[e["class"]] and a.record_upgrades:
                    print(f"[verify] UPGRADE {led['area']}:{e['name']} {e['oracle']}: {e['class']} -> {cls}",
                          file=sys.stderr)
                    upgrade(led["area"], key, cls)
                elif RANK.get(cls, 99) < RANK[e["class"]]:
                    failures.append(f"STALE {led['area']}:{e['name']} {e['oracle']}+{e['length']}: "
                                    f"ledger {e['class']} understates proof {cls}; record the proven class")
            print(f"[verify] {led['area']}: {len(led['entries'])} entries re-proved", file=sys.stderr)
    if not a.fast and not a.area:
        st = subprocess.run([sys.executable, "tools/selftest_compare.py"], cwd=ROOT, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)
        if st.returncode:
            failures.append("comparator self-test failed: " + st.stdout.decode("latin-1")[-1500:])
        else:
            print("[verify] comparator self-test OK", file=sys.stderr)
        if not a.area:  # src/ as a whole must compile: every landed unit against the real landed owners
            st = subprocess.run([sys.executable, "tools/srccheck.py"], cwd=ROOT, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT)
            out = st.stdout.decode("latin-1").strip()
            if st.returncode:
                failures.append("source tree: " + out[-1500:])
            else:
                print("[verify] " + out.splitlines()[-1], file=sys.stderr)
    st = subprocess.run([sys.executable, "-P", "tools/kb.py", "check"], cwd=ROOT, stdout=subprocess.PIPE,
                        stderr=subprocess.STDOUT)
    if st.returncode:
        failures.append("kb check: " + "\n".join(l for l in st.stdout.decode("utf-8", "replace").splitlines()
                                                  if l.startswith("ERROR"))[:1500])
    if a.full or not a.fast:  # structural facts in kb/*.csv against src/ and the map of the build just made
        st = subprocess.run([sys.executable, "tools/kbcheck_src.py", "--map", "build/full/bpc/JAZZ.MAP", "--level", "ERR"],
                            cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if st.returncode:
            failures.append("kb against src: " + st.stdout.decode("utf-8", "replace")[:1500])
        st = subprocess.run([sys.executable, "tools/symmap.py", "--check"], cwd=ROOT, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT)  # original address of every symbol, regenerated after src changes
        if st.returncode:
            failures.append("symbol map: " + st.stdout.decode("utf-8", "replace").strip()[-800:])
    st = subprocess.run([sys.executable, "tools/status.py", "--check"], cwd=ROOT, stdout=subprocess.PIPE,
                        stderr=subprocess.STDOUT)
    if st.returncode:
        failures.append(st.stdout.decode("latin-1").strip())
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
