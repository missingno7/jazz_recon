#!/usr/bin/env python3
"""procscan.py - preliminary procedure-entry inventory for an NE executable.

Usage:
    python tools/procscan.py EXE [--csv OUT.csv]

Entry candidates are collected from evidence only:
  * far targets of INTERNALREF FAR_ADDR relocations (far calls / far pointers),
  * near CALL (E8) targets found by recursive descent from those entries,
  * the NE entry point.
For each candidate the prologue style is classified:
  ENTER   - BP7 {$G+} frame (C8 nn nn 00)
  BP      - 55 89 E5 (BP7 compiler encoding of push bp / mov bp,sp)
  TASM    - 55 8B EC (assembler encoding)
  noframe - anything else (parameterless Pascal procedures, asm, interrupt code)
Prints per-segment totals. Recursive descent stops at RET/JMP and does not
attempt to resolve indirect jumps, so counts are lower bounds.
"""
import argparse
import collections
import os
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)


def classify(d, o):
    if d[o:o + 1] == b"\xc8" and d[o + 3:o + 4] == b"\x00":
        return "ENTER"
    if d[o:o + 3] == b"\x55\x89\xe5":
        return "BP"
    if d[o:o + 3] == b"\x55\x8b\xec":
        return "TASM"
    return "noframe"


def descend(d, start, seen_code):
    """Return near-call targets reachable from start within the segment."""
    targets, work = set(), [start]
    while work:
        pc = work.pop()
        while 0 <= pc < len(d) and pc not in seen_code:
            insn = next(md.disasm(d[pc:pc + 16], pc, 1), None)
            if insn is None:
                break
            seen_code.add(pc)
            op = insn.bytes[0]
            if op == 0xE8:
                t = (pc + insn.size + int.from_bytes(insn.bytes[1:3], "little", signed=True)) & 0xFFFF
                targets.add(t)
                work.append(t)
            elif op in (0xE9, 0xEB):
                disp = int.from_bytes(insn.bytes[1:], "little", signed=True)
                work.append((pc + insn.size + disp) & 0xFFFF)
                break
            elif 0x70 <= op <= 0x7F or op in (0xE0, 0xE1, 0xE2, 0xE3):
                work.append((pc + insn.size + int.from_bytes(insn.bytes[1:2], "little", signed=True)) & 0xFFFF)
            elif op == 0x0F and len(insn.bytes) >= 4 and 0x80 <= insn.bytes[1] <= 0x8F:
                work.append((pc + insn.size + int.from_bytes(insn.bytes[2:4], "little", signed=True)) & 0xFFFF)
            elif op in (0xC3, 0xCB, 0xC2, 0xCA, 0xCF):
                break
            elif op == 0xFF and insn.mnemonic in ("jmp", "ljmp"):
                break
            pc += insn.size
    return targets


def scan(path):
    b, r = parse(path)
    far = collections.defaultdict(set)
    for s in r["segments"]:
        for x in s["relocs"]:
            if x["tgt"] == "INTERNALREF" and x["src"] == "FAR_ADDR" and x["a"] != 0xFF:
                far[x["a"]].add(x["b"])
    ent_seg, ent_off = r["ne"]["cs_ip"].split(":")
    far[int(ent_seg)].add(int(ent_off, 16))
    result = {}
    for s in r["segments"]:
        if s["type"] != "CODE":
            continue
        d, _ = seg_bytes_and_mask(b, r, s["n"])
        seen = set()
        near = set()
        for e in sorted(far[s["n"]]):
            near |= descend(d, e, seen)
        procs = {}
        for e in far[s["n"]]:
            procs[e] = ("far", classify(d, e))
        for e in near:
            if e not in procs and e < len(d):
                procs[e] = ("near", classify(d, e))
        result[s["n"]] = (len(d), len(seen), procs)
    return result


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("exe")
    ap.add_argument("--csv")
    a = ap.parse_args()
    res = scan(a.exe)
    print("seg  size   reached%  far  near  ENTER  BP  TASM  noframe")
    rows = []
    tot = collections.Counter()
    for n, (size, reached, procs) in res.items():
        c = collections.Counter(k for _, k in procs.values())
        kinds = collections.Counter(k for k, _ in procs.values())
        tot.update(c)
        tot.update({"far": kinds["far"], "near": kinds["near"]})
        print(f"{n:3d} {size:6d}  {100*reached/size:6.1f}%  {kinds['far']:4d} {kinds['near']:5d} {c['ENTER']:6d} {c['BP']:3d} "
              f"{c['TASM']:5d} {c['noframe']:8d}")
        for off, (kind, cls) in sorted(procs.items()):
            rows.append((n, off, kind, cls))
    print(f"total: far={tot['far']} near={tot['near']} ENTER={tot['ENTER']} BP={tot['BP']} TASM={tot['TASM']} "
          f"noframe={tot['noframe']}")
    if a.csv:
        with open(a.csv, "w") as f:
            f.write("seg,offset,kind,prologue\n")
            for n, off, kind, cls in rows:
                f.write(f"{n},{off:#06x},{kind},{cls}\n")


if __name__ == "__main__":
    main()
