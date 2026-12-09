"""Billed-token usage and list-price cost of a worker run, from its own transcript.

    python tools/costs.py claude TRANSCRIPT.jsonl MODEL     # Claude subagent transcript (per-request `usage`)
    python tools/costs.py codex  ROLLOUT.jsonl              # Codex session rollout (cumulative token_count)

Prices are list prices in USD per million tokens (PRICES below; update when they change). Claude cache reads are
0.1x and 5-minute cache writes 1.25x the input price. Haiku 5.5 and long-prompt tiers are applied per request.
Used for docs/notes/readiness_review.md (price per proven byte, not tokens per byte).
"""
from __future__ import annotations

import json
import sys

# model: (input, output, cached input, long-prompt threshold, long-prompt multiplier for input/output)
PRICES = {
    "fable":  (8.00, 40.00, 0.80, None, 1),
    "opus":   (4.00, 20.00, 0.40, None, 1),
    "sonnet": (2.00, 10.00, 0.20, None, 1),
    "haiku":  (0.10, 0.50, 0.01, 100_000, 5),
    "luna":   (0.10, 0.50, 0.01, None, 1),   # third-party aggregators, 2026-12-09; OpenAI page not verified
}


def claude(path: str, model: str) -> dict:
    pin, pout, pcache, thr, mul = PRICES[model]
    seen, t = set(), dict(input=0, cache_read=0, cache_write=0, output=0, requests=0, usd=0.0)
    for line in open(path, encoding="utf-8"):
        try:
            e = json.loads(line)
        except json.JSONDecodeError:
            continue
        m = e.get("message") or {}
        u = m.get("usage")
        if not u or m.get("role") != "assistant":
            continue
        mid = m.get("id") or e.get("uuid")
        if mid in seen:          # one API response may be split over several transcript lines
            continue
        seen.add(mid)
        i, cr = u.get("input_tokens", 0), u.get("cache_read_input_tokens", 0)
        cw, o = u.get("cache_creation_input_tokens", 0), u.get("output_tokens", 0)
        k = mul if thr and i + cr + cw > thr else 1
        t["usd"] += (i * pin * k + cr * pcache * k + cw * pin * 1.25 * k + o * pout * k) / 1e6
        t.update(input=t["input"] + i, cache_read=t["cache_read"] + cr, cache_write=t["cache_write"] + cw,
                 output=t["output"] + o, requests=t["requests"] + 1)
    return t


def codex(path: str) -> dict:
    last = None
    for line in open(path, encoding="utf-8"):
        p = json.loads(line).get("payload", {})
        if p.get("type") == "token_count" and p.get("info"):
            last = p["info"]["total_token_usage"]
    pin, pout, pcache, _, _ = PRICES["luna"]
    i, c, o = last["input_tokens"], last["cached_input_tokens"], last["output_tokens"]
    return dict(input=i - c, cache_read=c, output=o, reasoning=last.get("reasoning_output_tokens", 0),
                usd=((i - c) * pin + c * pcache + o * pout) / 1e6)


if __name__ == "__main__":
    kind = sys.argv[1]
    r = claude(sys.argv[2], sys.argv[3]) if kind == "claude" else codex(sys.argv[2])
    print(json.dumps({k: (round(v, 4) if isinstance(v, float) else v) for k, v in r.items()}))
