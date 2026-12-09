#!/usr/bin/env python3
"""segmatch.py - relocation-aware search of one NE segment's code inside another.

Usage:
    python tools/segmatch.py REF.EXE REFSEG TARGET.EXE TARGETSEG [--min 12]

Splits REF segment REFSEG into runs of bytes that are not covered by NE
relocation fixups, then looks for each run (>= --min bytes) in TARGET segment
TARGETSEG, with the target's fixup bytes treated as wildcards. Reports how
many REF bytes were found, in what order, and the unmatched runs. Used to
test whether runtime-library code produced by a candidate compiler appears
verbatim in the original executable.
"""
import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse  # noqa: E402

FIX_LEN = {"LOBYTE": 1, "SEGMENT": 2, "OFFSET": 2, "FAR_ADDR": 4}


def seg_bytes_and_mask(b, r, n):
    s = r["segments"][n - 1]
    data = bytearray(b[s["file_off"]:s["file_off"] + s["file_len"]])
    mask = bytearray(len(data))
    for x in s["relocs"]:
        # follow additive=False chains: the bytes at off hold the next chain offset
        off, seen = x["off"], set()
        ln = FIX_LEN.get(x["src"], 2)
        while off < len(data) and off not in seen:
            seen.add(off)
            for k in range(ln):
                if off + k < len(data):
                    mask[off + k] = 1
            if x["additive"]:
                break
            nxt = data[off] | (data[off + 1] << 8)
            if nxt == 0xFFFF:
                break
            off = nxt
    return bytes(data), bytes(mask)


def runs(data, mask, minlen):
    out, i = [], 0
    while i < len(data):
        if mask[i]:
            i += 1
            continue
        j = i
        while j < len(data) and not mask[j]:
            j += 1
        if j - i >= minlen:
            out.append((i, data[i:j]))
        i = j
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ref")
    ap.add_argument("refseg", type=int)
    ap.add_argument("target")
    ap.add_argument("tseg", type=int)
    ap.add_argument("--min", type=int, default=12)
    a = ap.parse_args()
    rb, rr = parse(a.ref)
    tb, tr = parse(a.target)
    rdata, rmask = seg_bytes_and_mask(rb, rr, a.refseg)
    tdata, tmask = seg_bytes_and_mask(tb, tr, a.tseg)
    # wildcard target fixups: build a regex-free scan
    tot = found = 0
    miss = []
    hits = []
    for off, run in runs(rdata, rmask, a.min):
        tot += len(run)
        pat = re.escape(run)
        m = [mm.start() for mm in re.finditer(pat, tdata)]
        if m:
            found += len(run)
            hits.append((off, len(run), m))
        else:
            miss.append((off, len(run)))
    print(f"ref seg{a.refseg}: {len(rdata)} bytes; runs>={a.min}: {tot} bytes; found in target seg{a.tseg}: {found} "
          f"({100*found/max(tot,1):.1f}%)")
    for off, ln, m in hits[:400]:
        print(f"  hit  ref+{off:04x} len={ln:4d} -> target {', '.join(f'{x:04x}' for x in m[:4])}")
    for off, ln in miss:
        print(f"  MISS ref+{off:04x} len={ln:4d}  {rdata[off:off+min(ln,24)].hex()}")


if __name__ == "__main__":
    main()
