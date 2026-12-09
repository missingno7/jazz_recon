#!/usr/bin/env python3
"""verdiff.py - structural comparison of two Jazz (BP7 -CP NE) builds.

Usage:
    python tools/verdiff.py A.EXE B.EXE [--min 8]

Prints: header/segment-table differences, imports, the stub, data segment
sizes, then an A-segment x B-segment matrix of ordered instruction-shape
coverage (see codesim.py) and, for every A code segment, the best B match.
Also reports how many A far-call targets (procedure entries proven by
relocations) fall inside matched instruction runs, as a rough
"unchanged procedures" measure. Read-only.
"""
import argparse
import difflib
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from codesim import normalized  # noqa: E402
from neinfo import parse  # noqa: E402


def far_targets(r):
    t = {}
    for s in r["segments"]:
        for x in s["relocs"]:
            if x["tgt"] == "INTERNALREF" and x["src"] == "FAR_ADDR" and x["a"] != 0xFF:
                t.setdefault(x["a"], set()).add(x["b"])
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("a")
    ap.add_argument("b")
    ap.add_argument("--min", type=int, default=8)
    x = ap.parse_args()
    ab, ar = parse(x.a)
    bb, br = parse(x.b)
    print(f"A {ar['file']} {ar['size']} {ar['sha256'][:16]}   B {br['file']} {br['size']} {br['sha256'][:16]}")
    print(f"stub identical: {ab[:ar['ne_offset']] == bb[:br['ne_offset']]}")
    for k in ("linker_ver", "linker_rev", "flags", "nsegs", "cs_ip", "ss_sp", "autodata_seg", "exp_winver"):
        if ar["ne"][k] != br["ne"][k]:
            print(f"  NE {k}: {ar['ne'][k]} -> {br['ne'][k]}")
    print(f"modules A {ar['modules']} B {br['modules']}; descr A {ar['nonresident_names']} B {br['nonresident_names']}")
    ia = {(i['module'], i['name']) for i in ar['imports']}
    ib = {(i['module'], i['name']) for i in br['imports']}
    if ia != ib:
        print(f"  imports only A: {sorted(ia - ib)}  only B: {sorted(ib - ia)}")
    print("seg  A(type,len,flags)          B(type,len,flags)")
    for i in range(max(len(ar['segments']), len(br['segments']))):
        sa = ar['segments'][i] if i < len(ar['segments']) else None
        sb = br['segments'][i] if i < len(br['segments']) else None
        fa = f"{sa['type']} {sa['file_len']:6d}/{sa['mem']:6d} {sa['flags']}" if sa else "-"
        fb = f"{sb['type']} {sb['file_len']:6d}/{sb['mem']:6d} {sb['flags']}" if sb else "-"
        print(f"{i+1:3d}  {fa:26s} {fb}")
    ca = [s['n'] for s in ar['segments'] if s['type'] == 'CODE']
    cb = [s['n'] for s in br['segments'] if s['type'] == 'CODE']
    A = {n: normalized(x.a, n) for n in ca}
    B = {n: normalized(x.b, n) for n in cb}
    fa = far_targets(ar)
    print("\ncoverage of A segment (rows) by B segment (cols), % of A instructions in ordered runs")
    print("     " + "".join(f"{n:6d}" for n in cb))
    for na in ca:
        row = []
        best = (0, None, None)
        for nb in cb:
            sm = difflib.SequenceMatcher(None, [t for _, t in A[na]], [t for _, t in B[nb]], autojunk=False)
            blocks = [m for m in sm.get_matching_blocks() if m.size >= x.min]
            cov = sum(m.size for m in blocks)
            pct = 100 * cov / max(len(A[na]), 1)
            row.append(pct)
            if pct > best[0]:
                best = (pct, nb, blocks)
        print(f"{na:4d} " + "".join(f"{p:6.1f}" for p in row))
        pct, nb, blocks = best
        if nb is not None:
            covered = set()
            for m in blocks:
                for k in range(m.a, m.a + m.size):
                    covered.add(A[na][k][0])
            ents = fa.get(na, set())
            inside = sum(1 for e in ents if e in covered)
            print(f"      best: A{na} -> B{nb} {pct:.1f}%; A far entries starting inside matched runs: {inside}/{len(ents)}")


if __name__ == "__main__":
    main()
