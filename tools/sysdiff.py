#!/usr/bin/env python3
"""sysdiff.py - list instruction-level differences between two NE code segments.

Usage:
    python tools/sysdiff.py A.EXE SEG_A B.EXE SEG_B [--max-insert 40]

Like codesim.py but prints the non-matching instruction runs (fixups,
displacements, 16-bit immediates and near-branch targets normalised).
Long one-sided runs (whole routines present only in one file because of
smart linking) are summarised. Used to compare library segments (System)
between Jazz builds and BPC probes.
"""
import argparse
import difflib
import os
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
md.detail = True


def toks(path, n):
    b, r = parse(path)
    d, m = seg_bytes_and_mask(b, r, n)
    out, i = [], 0
    while i < len(d):
        ins = next(md.disasm(d[i:i + 16], i, 1), None)
        if not ins:
            out.append((i, d[i:i + 1], f"db {d[i]:02x}"))
            i += 1
            continue
        raw = bytearray(ins.bytes)
        for k in range(len(raw)):
            if m[i + k]:
                raw[k] = 0
        if ins.disp_size:
            raw[ins.disp_offset:ins.disp_offset + ins.disp_size] = b"\0" * ins.disp_size
        if ins.imm_size >= 2:
            raw[ins.imm_offset:ins.imm_offset + ins.imm_size] = b"\0" * ins.imm_size
        if raw[0] in (0xE8, 0xE9):
            raw[1:3] = b"\0\0"
        if raw[0] == 0xEB or 0x70 <= raw[0] <= 0x7F:
            raw[1] = 0
        out.append((i, bytes(raw), f"{ins.mnemonic} {ins.op_str}"))
        i += ins.size
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("a")
    ap.add_argument("sa", type=int)
    ap.add_argument("b")
    ap.add_argument("sb", type=int)
    ap.add_argument("--max-insert", type=int, default=40)
    x = ap.parse_args()
    A, B = toks(x.a, x.sa), toks(x.b, x.sb)
    sm = difflib.SequenceMatcher(None, [t for _, t, _ in A], [t for _, t, _ in B], autojunk=False)
    same = 0
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            same += i2 - i1
            continue
        if tag in ("insert", "delete") and max(i2 - i1, j2 - j1) > x.max_insert:
            side = f"B+{B[j1][0]:04x}" if tag == "insert" else f"A+{A[i1][0]:04x}"
            print(f"  {tag} {max(i2 - i1, j2 - j1)} insns at {side} (routine present in one side only)")
            continue
        print(f"  {tag}: A " + "; ".join(f"{o:04x} {s}" for o, _, s in A[i1:i2][:8]) +
              "  |  B " + "; ".join(f"{o:04x} {s}" for o, _, s in B[j1:j2][:8]))
    print(f"equal instructions: {same} of A {len(A)}, B {len(B)}")


if __name__ == "__main__":
    main()
