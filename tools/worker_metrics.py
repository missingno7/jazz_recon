"""Per-worker measurements from data that already exists (no telemetry of its own).

    python tools/worker_metrics.py [NAME ...]        # default: every build/workers/* with a PROMPT.md

Per worker: model, billed list-price cost (tools/costs.py), requests, wall time, BPC/rdiff trials and REPEATs
(trials.jsonl), claimed classes and bytes (deliver.json), and USD per claimed STRICT/RELOC KiB. Sources:
Claude subagent transcripts (~/.claude/projects/<project>/<session>/subagents/agent-*.jsonl, found by the brief
path in the first prompt) and Codex rollouts (~/.codex-dashboard/runs/<session>.json names the worker).
Claimed classes are the worker's; the landed/re-proved truth is the ledger (docs/STATUS.md).
"""
from __future__ import annotations

import datetime as dt
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import costs  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
HOME = Path.home()
PROJ = HOME / ".claude" / "projects" / ("D--Prog-" + ROOT.name.replace("_", "-"))


def ts(s):
    return dt.datetime.fromisoformat(s.replace("Z", "+00:00")).timestamp()


def claude_runs():
    """worker name -> list of (transcript path, model)."""
    out = {}
    for p in PROJ.glob("*/subagents/agent-*.jsonl"):
        meta = p.parent / (p.stem + ".meta.json")
        try:
            first = json.loads(p.open(encoding="utf-8").readline())
            text = str((first.get("message") or {}).get("content"))
            model = json.loads(meta.read_text()).get("model", "") if meta.is_file() else ""
        except (json.JSONDecodeError, OSError):
            continue
        i = text.find("build/workers/")
        if i < 0:
            continue
        name = text[i + 14:].split("/")[0]
        out.setdefault(name, []).append((p, model))
    return out


def claude_wall(p):
    t = []
    for line in p.open(encoding="utf-8"):
        try:
            s = json.loads(line).get("timestamp")
        except json.JSONDecodeError:
            continue
        if s:
            t.append(ts(s))
    return (max(t) - min(t)) if t else 0


def codex_runs():
    out = {}
    for r in (HOME / ".codex-dashboard" / "runs").glob("*.json"):
        j = json.loads(r.read_text())
        if Path(j.get("cwd", "")).resolve() != ROOT.resolve():
            continue
        roll = list((HOME / ".codex" / "sessions").glob(f"*/*/*/rollout-*{r.stem}.jsonl"))
        if roll:
            out.setdefault(j["name"], []).append(roll[0])
    return out


def codex_wall(p):
    t = []
    for line in p.open(encoding="utf-8"):
        s = json.loads(line).get("timestamp")
        if s:
            t.append(ts(s))
    return (max(t) - min(t)) if t else 0


def trials(name):
    f = ROOT / "build" / "workers" / name / "trials.jsonl"
    if not f.is_file():
        return 0, 0
    seen, rep, n = set(), 0, 0
    for line in f.open(encoding="utf-8"):
        t = json.loads(line)
        n += 1
        k = (t.get("oracle"), t.get("hash"))
        rep += k in seen
        seen.add(k)
    return n, rep


def claimed(name):
    f = ROOT / "build" / "workers" / name / "deliver.json"
    if not f.is_file():
        return {}
    c = {}
    for e in json.loads(f.read_text(encoding="utf-8")).get("ledger", {}).get("entries", []):
        c[e["class"]] = c.get(e["class"], 0) + e["length"]
    return c


def main():
    names = sys.argv[1:] or sorted(p.parent.name for p in (ROOT / "build/workers").glob("*/PROMPT.md"))
    cr, xr = claude_runs(), codex_runs()
    print("| worker | model | USD | req | wall | trials/rep | claimed | USD per good KiB |")
    print("|---|---|---:|---:|---:|---|---|---:|")
    for n in names:
        usd = req = wall = 0
        models = set()
        for p, m in cr.get(n, []):
            r = costs.claude(str(p), m)
            usd += r["usd"]
            req += r["requests"]
            wall += claude_wall(p)
            models.add(m)
        for p in xr.get(n, []):
            r = costs.codex(str(p))
            usd += r["usd"]
            wall += codex_wall(p)
            models.add("luna")
        tr, rep = trials(n)
        c = claimed(n)
        good = c.get("STRICT EXACT", 0) + c.get("RELOCATION EQUIVALENT", 0)
        cls = ", ".join(f"{k.split()[0]} {v}" for k, v in sorted(c.items())) or "-"
        per = f"{usd / (good / 1024):.2f}" if good else "-"
        print(f"| {n} | {'+'.join(sorted(models)) or '?'} | {usd:.2f} | {req or '-'} | {wall / 60:.1f}m | "
              f"{tr}/{rep} | {cls} | {per} |")


if __name__ == "__main__":
    main()
