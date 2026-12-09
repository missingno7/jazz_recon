#!/usr/bin/env python3
"""analyze.py - routine table and per-routine evidence for segs 1-9 of the HH94 oracle.

    python research/unitmap/analyze.py [--json OUT] [--csv OUT]

Entries: INTERNALREF PTR32 targets (far calls / far pointers, any segment incl. DS),
the program entry, and near CALL targets found by recursive descent. Each routine is
disassembled by recursive descent from its entry (calls do not end the walk), and
collects: return kind (retf/ret/iret), DS displacements read/written (absolute
[disp16] operands with DS default segment), immediate operands that look like DS
offsets after `push ds`, far callers (sites by segment) and near callers.
"""
import argparse
import csv
import json
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import capstone  # noqa: E402
from capstone import x86  # noqa: E402
from ne import NE  # noqa: E402

MD = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
MD.detail = True
import os
EXE = Path(os.environ["JAZZ_EXE"]) if os.environ.get("JAZZ_EXE") else ROOT / "assets" / "dos_v1.3_hh94" / "JAZZ.EXE"
CODESEGS = range(1, 10)


def load():
    ne = NE.load(EXE)
    segs = {s.num: s for s in ne.segments}
    # reloc maps
    sitemap = {}   # (seg, site) -> (addr_type, target string, tseg, toff)
    far_in = {}    # (tseg, toff) -> list of (seg, site, kind)
    sel_in = {}
    for s in ne.segments:
        for r in s.relocs:
            for site in r.sites:
                if r.target_type == 0 and r.a != 0xFF:
                    sitemap[(s.num, site)] = (r.addr_type, r.a, r.b)
                    if r.addr_type == 3:
                        far_in.setdefault((r.a, r.b), []).append((s.num, site))
                    elif r.addr_type == 2:
                        sel_in.setdefault(r.a, []).append((s.num, site))
                        if 1 <= r.a <= 10:   # mov ax,offset; mov dx,seg  (@Proc / procedure variable)
                            far_in.setdefault((r.a, r.b), []).append((s.num, site))
                else:
                    sitemap[(s.num, site)] = (r.addr_type, None, r.describe(ne))
    return ne, segs, sitemap, far_in, sel_in


def insn_at(d, o):
    return next(MD.disasm(d[o:o + 16], o, 1), None)


def jump_table(d, t0, start):
    """Words of a code-segment jump table: read until the position reaches the lowest target."""
    out = []
    p = t0
    lo = len(d)
    while p + 2 <= len(d) and p < lo:
        w = struct.unpack_from("<H", d, p)[0]
        if not (start <= w < len(d)):
            break
        out.append(w)
        lo = min(lo, w)
        p += 2
    return out


def walk(seg, d, start, sitemap):
    """Recursive descent from start; returns dict with facts."""
    seen = set()
    work = [start]
    facts = {"near_calls": set(), "far_calls": [], "rets": set(), "ds_rd": set(), "ds_wr": set(),
             "imm": set(), "bytes": set(), "insns": 0, "jtargets": set(), "indirect_jmp": False,
             "cs_refs": set(), "seg_override": set(), "frame": None, "jtables": [], "ds_idx": set(), "ds_addr": set()}
    while work:
        o = work.pop()
        while 0 <= o < len(d) and o not in seen:
            i = insn_at(d, o)
            if i is None:
                break
            seen.add(o)
            facts["insns"] += 1
            for k in range(i.size):
                facts["bytes"].add(o + k)
            b = i.bytes
            nxt = o + i.size
            # far call reloc
            if b[0] == 0x9A:
                rel = sitemap.get((seg, o + 1))
                facts["far_calls"].append(rel)
            # memory operands
            pref_seg = None
            for op in i.operands:
                if op.type == x86.X86_OP_MEM and op.mem.base == 0 and op.mem.index == 0:
                    sreg = op.mem.segment
                    disp = op.mem.disp & 0xFFFF
                    if sreg in (0, x86.X86_REG_DS):
                        if i.mnemonic.startswith(("mov", "add", "sub", "inc", "dec", "and", "or", "xor",
                                                  "not", "neg", "shl", "shr", "sar", "rol", "ror", "adc",
                                                  "sbb", "pop", "les", "lds", "cmp", "test", "push",
                                                  "mul", "imul", "div", "idiv", "lea", "xchg", "fld",
                                                  "fst", "call", "jmp", "lcall", "ljmp", "movzx", "movsx",
                                                  "set", "bt", "lgs", "lfs", "shld", "shrd", "rcl", "rcr")) or True:
                            if op.access & capstone.CS_AC_WRITE:
                                facts["ds_wr"].add(disp)
                            else:
                                facts["ds_rd"].add(disp)
                    elif sreg == x86.X86_REG_CS:
                        facts["cs_refs"].add(disp)
                    else:
                        facts["seg_override"].add((i.reg_name(sreg), disp))
                elif op.type == x86.X86_OP_MEM and op.mem.base in (x86.X86_REG_BX, x86.X86_REG_SI, x86.X86_REG_DI)                         and op.mem.segment in (0, x86.X86_REG_DS) and (op.mem.disp & 0xFFFF) >= 0x100:
                    facts["ds_idx"].add(op.mem.disp & 0xFFFF)
                elif op.type == x86.X86_OP_IMM and op.size == 2:
                    facts["imm"].add(op.imm & 0xFFFF)
            # address of a global passed by reference: mov di/si/ax,imm16 ; push ds   (or push ds ; mov di,imm)
            if b[0] in (0xBF, 0xBE, 0xB8) and len(b) == 3:
                if o + 3 < len(d) and d[o + 3] == 0x1E or (o > 0 and d[o - 1] == 0x1E and o + 3 < len(d) and d[o + 3] in (0x57, 0x56, 0x50)):
                    facts["ds_addr"].add(struct.unpack_from("<H", bytes(b), 1)[0])
            if b[0] == 0xE8:
                t = (nxt + struct.unpack_from('<h', bytes(b), 1)[0]) & 0xFFFF
                facts["near_calls"].add(t)
            elif b[0] in (0xC3, 0xC2):
                facts["rets"].add("ret")
                break
            elif b[0] in (0xCB, 0xCA):
                facts["rets"].add("retf")
                break
            elif b[0] == 0xCF:
                facts["rets"].add("iret")
                break
            elif b[0] in (0xE9, 0xEB):
                t = i.operands[0].imm & 0xFFFF
                facts["jtargets"].add(t)
                work.append(t)
                break
            elif 0x70 <= b[0] <= 0x7F or b[0] in (0xE0, 0xE1, 0xE2, 0xE3) or (b[0] == 0x0F and 0x80 <= b[1] <= 0x8F):
                t = i.operands[0].imm & 0xFFFF
                facts["jtargets"].add(t)
                work.append(t)
            elif i.mnemonic in ("jmp", "ljmp") and i.operands and i.operands[0].type == x86.X86_OP_MEM:
                facts["indirect_jmp"] = True
                op = i.operands[0]
                if op.mem.segment == x86.X86_REG_CS and op.mem.base and not op.mem.index:
                    t0 = op.mem.disp & 0xFFFF
                    tg = jump_table(d, t0, start)
                    facts["jtables"].append((o, t0, len(tg)))
                    for k in range(2 * len(tg)):
                        facts["bytes"].add(t0 + k)
                    for t in tg:
                        facts["jtargets"].add(t)
                        work.append(t)
                break
            elif b[0] == 0xEA:
                break
            o = nxt
    return facts


def frame_kind(d, o):
    if d[o:o + 1] == b"\xc8":
        return "ENTER"
    if d[o:o + 3] == b"\x55\x89\xe5":
        return "BP"
    if d[o:o + 3] == b"\x55\x8b\xec":
        return "TASM"
    if d[o:o + 5] == b"\x50\x53\x51\x52\x56":
        return "INTR"
    return "noframe"


def build():
    ne, segs, sitemap, far_in, sel_in = load()
    routines = {}
    for seg in CODESEGS:
        d = segs[seg].data
        ent = {t for (s, t) in far_in if s == seg and t < len(d)}
        if seg == ne.cs:
            ent.add(ne.ip)
        ent.add(2)
        done = set()
        work = sorted(ent)
        near_in = {}
        facts = {}
        while work:
            e = work.pop()
            if e in done:
                continue
            done.add(e)
            f = walk(seg, d, e, sitemap)
            facts[e] = f
            for t in f["near_calls"]:
                near_in.setdefault(t, set()).add(e)
                if t not in done:
                    work.append(t)
        for e, f in facts.items():
            routines[(seg, e)] = {
                "seg": seg, "start": e, "frame": frame_kind(d, e),
                "rets": sorted(f["rets"]), "far_callers": far_in.get((seg, e), []),
                "near_callers": sorted(near_in.get(e, [])), "near_calls": sorted(f["near_calls"]),
                "far_calls": [x for x in f["far_calls"] if x], "ds_rd": sorted(f["ds_rd"]),
                "ds_wr": sorted(f["ds_wr"]), "ds_idx": sorted(f["ds_idx"]), "ds_addr": sorted(f["ds_addr"]), "imm": sorted(f["imm"]), "bytes": f["bytes"],
                "indirect_jmp": f["indirect_jmp"], "jtables": f["jtables"], "cs_refs": sorted(f["cs_refs"]),
                "seg_override": sorted(f["seg_override"]),
            }
    return ne, segs, sitemap, far_in, sel_in, routines


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json")
    args = ap.parse_args()
    ne, segs, sitemap, far_in, sel_in, routines = build()
    for seg in CODESEGS:
        d = segs[seg].data
        es = sorted(e for (s, e) in routines if s == seg)
        cov = set()
        for e in es:
            cov |= routines[(seg, e)]["bytes"]
        print(f"seg {seg}: len {len(d):04X} routines {len(es)} covered {len(cov)} ({100*len(cov)/len(d):.1f}%)")
    if args.json:
        out = []
        for k in sorted(routines):
            r = dict(routines[k])
            r["bytes"] = [min(r["bytes"]), max(r["bytes"])] if r["bytes"] else []
            r["far_callers"] = [f"{a}:{b:04X}" for a, b in r["far_callers"]]
            r["far_calls"] = [list(x) if isinstance(x, tuple) else x for x in r["far_calls"]]
            out.append(r)
        Path(args.json).write_text(json.dumps(out, indent=0))


if __name__ == "__main__":
    main()
