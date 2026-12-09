"""Helpers for ledger proof scripts (tools/prove_<area>.py).

    from proofkit import build, check, emit
    exe = build(["probes/x/HARNESS.PAS", "src/UNIT.PAS"], out="build/proof/x")
    results = [check(exe, "2:0028", "2:0028", 0x6E, lib={1: 36})]
    emit(results)

`lib` maps a built segment holding stock library code (e.g. the probe's System) to the oracle segment(s)
(int or list) of the same library; far-call targets into it are bound only by content identity (compare.content_bindings).
`bind` adds explicit Binding objects (e.g. a unit placed at a different offset in the probe); compare.py
verifies each one (built range byte- and relocation-shape-identical to the oracle range in this build).
`peers` = [(baddr, oaddr, length), ...]: the other ranges of the same proof (sibling routines, the unit's
{$L} object). Each becomes an identity binding only if it is itself identical in this build, so a call to
a sibling is proven only while that sibling matches; a harness stub never qualifies.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpc  # noqa: E402
import oracle as orc  # noqa: E402
from compare import Binding, compare, content_bindings  # noqa: E402
from ne import NE  # noqa: E402


def build(files, main=None, out=None, options=("-GD",)) -> NE:
    r = bpc.compile_pas(list(files), main=main, options=list(options), out=out)
    if not r.ok:
        print(r.log, file=sys.stderr)
        raise SystemExit(f"build failed in {r.dir}")
    return NE.load(r.exe)


def check(built: NE, baddr: str, oaddr: str, length: int, lib: dict[int, int] | None = None,
          bind: list[Binding] = (), name: str = "", peers=()) -> dict:
    bseg, boff = orc.parse_addr(baddr)
    oseg, ooff = orc.parse_addr(oaddr)
    bindings = list(bind)
    for pb, po, pn in peers:
        (pbs, pbo), (pos_, poo) = orc.parse_addr(pb), orc.parse_addr(po)
        bindings.append(Binding(pbs, pbo, pn, pos_, poo))
    for lseg, olsegs in (lib or {}).items():
        targets = [(r.a, r.b) for r in built.segments[bseg - 1].relocs
                   if r.target_type == 0 and r.a == lseg and any(boff <= s < boff + length for s in r.sites)]
        for olseg in ([olsegs] if isinstance(olsegs, int) else olsegs):
            bindings += content_bindings(built, targets, olseg)
    r = compare(built, bseg, boff, oseg, ooff, length, bindings)
    cls = r["cls"] if r["cls"] != "MISMATCH" else "RECONSTRUCTED"
    out = {"oracle": f"{oseg}:{ooff:04X}", "length": length, "class": cls, "name": name}
    for k in ("unbound", "first_diff", "reason", "rejected_bindings"):
        if k in r:
            out[k] = r[k]
    print(f"[proof] {name or oaddr}: {r['cls']}", file=sys.stderr)
    return out


def emit(results):
    print(json.dumps({"results": results}, indent=1))
