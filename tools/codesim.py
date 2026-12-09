#!/usr/bin/env python3
"""codesim.py - instruction-shape similarity between NE code segments.

Usage:
    python tools/codesim.py A.EXE SEG_A B.EXE SEG_B [--show N] [--min 6]
    (SEG 0 = whole load module of a real-mode MZ executable)

Linear-sweeps both segments with capstone (16-bit), normalises every
instruction by zeroing immediate/displacement bytes and NE fixup bytes, then
uses difflib to find common instruction runs. This tolerates differing data
offsets, segment numbers and call targets but not different instruction
selection, so identical library routines compiled into different programs
line up while different compilers/RTL versions do not.

Prints coverage of A's instructions found in B and the longest matched blocks.
Also usable as a library: normalized(path, seg) -> [(offset, token)].
"""
import argparse
import difflib
import os
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

_md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
_md.detail = True


def normalize(data, mask):
    out = []
    i = 0
    while i < len(data):
        insn = next(_md.disasm(data[i:i + 16], i, 1), None)
        if insn is None:
            out.append((i, b"?" + data[i:i + 1]))
            i += 1
            continue
        raw = bytearray(insn.bytes)
        enc = insn.imm_offset, insn.imm_size, insn.disp_offset, insn.disp_size
        if enc[1]:
            raw[enc[0]:enc[0] + enc[1]] = b"\0" * enc[1]
        if enc[3]:
            raw[enc[2]:enc[2] + enc[3]] = b"\0" * enc[3]
        # relative branches: zero the target
        if insn.group(capstone.CS_GRP_JUMP) or insn.group(capstone.CS_GRP_CALL):
            for k in range(1, len(raw)):
                if insn.bytes[0] in (0xE8, 0xE9, 0xEB) or 0x70 <= insn.bytes[0] <= 0x7F or insn.bytes[0] == 0x0F:
                    raw[k] = 0 if k >= (2 if insn.bytes[0] == 0x0F else 1) else raw[k]
        for k in range(len(raw)):
            if mask[i + k] if i + k < len(mask) else 0:
                raw[k] = 0
        out.append((i, bytes(raw)))
        i += insn.size
    return out


def mz_image(path):
    """Load module of a real-mode MZ file and a mask of its relocated words."""
    import struct
    b = open(path, "rb").read()
    cblp, cp, crlc, hdr = struct.unpack_from("<4H", b, 2)
    end = (cp - 1) * 512 + (cblp or 512)
    data = b[hdr * 16:end]
    mask = bytearray(len(data))
    lfarlc = struct.unpack_from("<H", b, 0x18)[0]
    for k in range(crlc):
        off, sg = struct.unpack_from("<HH", b, lfarlc + 4 * k)
        lin = sg * 16 + off
        if lin + 1 < len(mask):
            mask[lin] = mask[lin + 1] = 1
    return data, bytes(mask)


def normalized(path, seg):
    """seg 0 = whole real-mode MZ load module, otherwise NE segment number."""
    if seg == 0:
        return normalize(*mz_image(path))
    b, r = parse(path)
    data, mask = seg_bytes_and_mask(b, r, seg)
    return normalize(data, mask)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("a")
    ap.add_argument("sa", type=int)
    ap.add_argument("b")
    ap.add_argument("sb", type=int)
    ap.add_argument("--show", type=int, default=15)
    ap.add_argument("--min", type=int, default=6, help="minimum block size in instructions")
    x = ap.parse_args()
    A = normalized(x.a, x.sa)
    B = normalized(x.b, x.sb)
    sm = difflib.SequenceMatcher(None, [t for _, t in A], [t for _, t in B], autojunk=False)
    blocks = [m for m in sm.get_matching_blocks() if m.size >= x.min]
    cov = sum(m.size for m in blocks)
    print(f"A seg{x.sa}: {len(A)} insns, B seg{x.sb}: {len(B)} insns; A insns in ordered common runs(>={x.min}): "
          f"{cov} ({100*cov/max(len(A),1):.1f}%)")
    for m in sorted(blocks, key=lambda m: -m.size)[:x.show]:
        print(f"  A+{A[m.a][0]:04x}  B+{B[m.b][0]:04x}  {m.size} insns")


if __name__ == "__main__":
    main()
