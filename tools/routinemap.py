#!/usr/bin/env python3
"""routinemap.py - routine discovery and cross-binary routine correspondence.

Works on code from
  * NE executables (Jazz): one code segment, fixups from the NE relocation table;
  * real-mode MZ executables (Turbo Pascal 7 real mode, e.g. EPICTEST PLAY2/CONVERT):
    segments are derived from the paragraph values written by MZ relocations.

Routine entries are evidence-based: far-call/far-pointer targets (relocations),
near CALL targets found by recursive descent, segment starts, and (for NE) the
targets of relocations from every segment. A routine extends to the next entry.

Matching classes (Jazz routine A vs witness routine B, see classify()):
  EXACT      raw bytes identical, fixup fields included
  RELOC      identical except inside relocation (fixup) fields
  OPERAND    identical instruction sequence after zeroing displacements,
             16-bit immediates and branch targets (data layout / constants differ)
  NEAR       same routine with a few instruction-level differences (ratio >= 0.85);
             the differing instruction runs are listed for manual classification
             (compiler/memory-model vs implementation)
  PARTIAL    0.5 <= ratio < 0.85
  NONE       no counterpart (ratio < 0.5)

Usage:
  python tools/routinemap.py list  NE:path:seg[:lo:hi] | MZ:path[:para]
  python tools/routinemap.py match NE:path:seg:lo:hi  MZ:path[:para] [MZ:path ...] [--csv OUT] [--diff]
"""
import argparse
import collections
import csv
import difflib
import os
import struct
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse as ne_parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

MD = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
MD.detail = True


class Blob:
    """A code segment: bytes, fixup mask, entry set, label."""

    def __init__(self, label, data, mask, entries, base=0):
        self.label, self.data, self.mask, self.base = label, data, mask, base
        self.entries = set(entries)

    def name(self, off):
        return f"{self.label}:{off:04x}"


def insn(d, o):
    return next(MD.disasm(d[o:o + 16], o, 1), None)


def descend(blob, start, seen):
    """Recursive descent inside one blob; returns near-call targets."""
    d = blob.data
    calls, work = set(), [start]
    while work:
        o = work.pop()
        while 0 <= o < len(d) and o not in seen:
            i = insn(d, o)
            if i is None:
                break
            seen.add(o)
            b0 = i.bytes[0]
            nxt = o + i.size
            if b0 == 0xE8:
                t = (nxt + struct.unpack_from('<h', i.bytes, 1)[0]) & 0xFFFF
                if 0 <= t < len(d):
                    calls.add(t)
                    work.append(t)
            elif b0 in (0xC3, 0xCB, 0xC2, 0xCA, 0xCF):
                break
            elif b0 == 0xE9 or b0 == 0xEB:
                t = i.operands[0].imm if i.operands else None
                if t is not None:
                    work.append(t & 0xFFFF)
                break
            elif 0x70 <= b0 <= 0x7F or b0 in (0xE0, 0xE1, 0xE2, 0xE3) or (
                    b0 == 0x0F and 0x80 <= i.bytes[1] <= 0x8F):
                t = i.operands[0].imm if i.operands else None
                if t is not None:
                    work.append(t & 0xFFFF)
            elif b0 == 0xFF and i.mnemonic.startswith(('jmp', 'ljmp')):
                break
            elif b0 == 0xEA:
                break
            o = nxt
    return calls


def load_ne(path, seg):
    b, r = ne_parse(path)
    d, m = seg_bytes_and_mask(b, r, seg)
    ent = set()
    for sg in r['segments']:
        for x in sg['relocs']:
            if x['tgt'] == 'INTERNALREF' and x['a'] == seg and x['b'] < len(d):
                ent.add(x['b'])
    if r['ne'].get('cs_ip', (None,))[0] == seg:
        ent.add(r['ne']['cs_ip'][1])
    blob = Blob(f"J{seg}", d, m, ent)
    finish(blob)
    return blob


def mz_segments(path):
    b = open(path, 'rb').read()
    last, pages, nrel, hdrp = struct.unpack_from('<HHHH', b, 2)
    ip, cs = struct.unpack_from('<HH', b, 0x14)
    relo = struct.unpack_from('<H', b, 0x18)[0]
    size = pages * 512 - ((512 - last) if last else 0)
    img = b[hdrp * 16:size]
    rel = [struct.unpack_from('<HH', b, relo + 4 * i) for i in range(nrel)]
    mask = bytearray(len(img))
    fix = {}
    for o, s in rel:
        a = s * 16 + o
        mask[a] = mask[a + 1] = 1
        fix[a] = struct.unpack_from('<H', img, a)[0]
    paras = sorted(set(fix.values()) | {cs, 0})
    return img, mask, fix, paras, (cs, ip)


def load_mz(path, para=None):
    img, mask, fix, paras, (cs, ip) = mz_segments(path)
    out = []
    bounds = [p for p in paras if p * 16 < len(img)] + [len(img) // 16 + 1]
    for k, p in enumerate(bounds[:-1]):
        if para is not None and p != para:
            continue
        lo, hi = p * 16, min(bounds[k + 1] * 16, len(img))
        data, m = img[lo:hi], mask[lo:hi]
        ent = {0}
        if p == cs:
            ent.add(ip)
        # far call targets anywhere in the image that point into this segment
        for a, val in fix.items():
            if val == p and a >= 3 and img[a - 3] == 0x9A:
                t = struct.unpack_from('<H', img, a - 2)[0]
                if t < len(data):
                    ent.add(t)
            elif val == p and a >= 2:
                t = struct.unpack_from('<H', img, a - 2)[0]   # far pointer (dd) in code/data
                if t < len(data) and not (a >= 3 and img[a - 3] == 0x9A):
                    ent.add(t)
        blob = Blob(f"{os.path.basename(path).split('.')[0]}@{p:04x}", data, bytes(m), ent, base=lo)
        finish(blob)
        out.append(blob)
    return out


def finish(blob):
    seen = set()
    for e in sorted(blob.entries):
        blob.entries |= descend(blob, e, seen)
    # trailing zero padding is not a routine
    blob.entries = {e for e in blob.entries if e < len(blob.data)}


def routines(blob, lo=0, hi=None):
    hi = len(blob.data) if hi is None else hi
    es = sorted(e for e in blob.entries if lo <= e < hi)
    out = []
    for k, e in enumerate(es):
        end = es[k + 1] if k + 1 < len(es) else hi
        out.append((e, end))
    return out


def tokens(blob, lo, hi):
    d, m = blob.data, blob.mask
    hi = min(hi, len(d))
    out, o = [], lo
    while o < hi:
        i = insn(d, o)
        if i is None or o + i.size > hi:
            out.append((o, d[o:o + 1], d[o:o + 1], d[o:o + 1], f"db {d[o]:02x}"))
            o += 1
            continue
        raw = bytes(i.bytes)
        rn = bytearray(raw)
        for k in range(len(rn)):
            if m[o + k]:
                rn[k] = 0
        if rn[0] == 0x9A:            # far call: target is a fixup in NE, fixup+offset in MZ
            rn[1:5] = b'\0' * 4
        on = bytearray(rn)
        if i.disp_size:
            on[i.disp_offset:i.disp_offset + i.disp_size] = b'\0' * i.disp_size
        if i.imm_size >= 2:
            on[i.imm_offset:i.imm_offset + i.imm_size] = b'\0' * i.imm_size
        if on[0] in (0xE8, 0xE9):
            on[1:3] = b'\0\0'
        if on[0] == 0xEB or 0x70 <= on[0] <= 0x7F:
            on[1] = 0
        out.append((o, raw, bytes(rn), bytes(on), f"{i.mnemonic} {i.op_str}".strip()))
        o += i.size
    return out


def classify(A, B):
    if [t[1] for t in A] == [t[1] for t in B]:
        return 'EXACT', 1.0, []
    if [t[2] for t in A] == [t[2] for t in B]:
        return 'RELOC', 1.0, []
    if [t[3] for t in A] == [t[3] for t in B]:
        return 'OPERAND', 1.0, []
    sm = difflib.SequenceMatcher(None, [t[3] for t in A], [t[3] for t in B], autojunk=False)
    r = sm.ratio()
    diffs = [(tag, A[i1:i2], B[j1:j2]) for tag, i1, i2, j1, j2 in sm.get_opcodes() if tag != 'equal']
    if r >= 0.85:
        return 'NEAR', r, diffs
    if r >= 0.5:
        return 'PARTIAL', r, diffs
    return 'NONE', r, diffs


def spec_load(spec):
    kind, rest = spec.split(':', 1)
    if kind == 'NE':
        parts = rest.rsplit(':', 3) if rest.count(':') >= 3 else rest.rsplit(':', 1)
        path, seg = parts[0], int(parts[1])
        lo = int(parts[2], 16) if len(parts) > 2 else 0
        hi = int(parts[3], 16) if len(parts) > 3 else None
        return [load_ne(path, seg)], lo, hi
    if ':' in rest and not rest[1:3] == ':\\' and rest.rsplit(':', 1)[1].isalnum() and len(rest.rsplit(':', 1)[1]) <= 4:
        path, para = rest.rsplit(':', 1)
        return load_mz(path, int(para, 16)), 0, None
    return load_mz(rest), 0, None


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=['list', 'match'])
    ap.add_argument('a')
    ap.add_argument('b', nargs='*')
    ap.add_argument('--csv')
    ap.add_argument('--diff', action='store_true')
    x = ap.parse_args()
    blobs, lo, hi = spec_load(x.a)
    if x.cmd == 'list':
        for bl in blobs:
            for s, e in routines(bl, lo, hi):
                i = insn(bl.data, s)
                print(f"{bl.name(s)}  len={e - s:5d}  {i.mnemonic + ' ' + i.op_str if i else '?'}")
        return
    A = blobs[0]
    W = []
    for spec in x.b:
        W += spec_load(spec)[0]
    wr = [(bl, s, e, tokens(bl, s, e)) for bl in W for s, e in routines(bl)]
    used = collections.Counter()
    rows = []
    for s, e in routines(A, lo, hi):
        ta = tokens(A, s, e)
        best = None
        for bl, ws, we, tb in wr:
            if abs(len(tb) - len(ta)) > max(len(ta), len(tb)) * 0.6 + 3:
                continue
            c, r, d = classify(ta, tb)
            key = (['EXACT', 'RELOC', 'OPERAND', 'NEAR', 'PARTIAL', 'NONE'].index(c), -r)
            if best is None or key < best[0]:
                best = (key, c, r, d, bl, ws, we)
        if best is None:
            rows.append(dict(jazz=A.name(s), jlen=e - s, insns=len(ta), cls='NONE', ratio=0, witness='', wlen=0))
            continue
        _, c, r, d, bl, ws, we = best
        if c == 'NONE':
            rows.append(dict(jazz=A.name(s), jlen=e - s, insns=len(ta), cls='NONE', ratio=round(r, 3), witness='', wlen=0))
            continue
        used[(bl.label, ws)] += 1
        rows.append(dict(jazz=A.name(s), jlen=e - s, insns=len(ta), cls=c, ratio=round(r, 3), witness=bl.name(ws), wlen=we - ws))
        if x.diff and d:
            rows[-1]['diffs'] = d
    for rw in rows:
        print(f"{rw['jazz']}  {rw['jlen']:5d}B {rw['insns']:4d}i  {rw['cls']:8s} {rw['ratio']:.3f}  {rw['witness']} {rw['wlen'] or ''}")
        for tag, a, b in rw.get('diffs', [])[:12]:
            print(f"      {tag:7s} J: " + "; ".join(f"{t[0]:04x} {t[4]}" for t in a[:6]) +
                  "  |  W: " + "; ".join(f"{t[0]:04x} {t[4]}" for t in b[:6]))
    unmatched = [(bl, ws, we) for bl, ws, we, _ in wr if not used[(bl.label, ws)]]
    print(f"\nwitness routines without a Jazz counterpart in range: {len(unmatched)}")
    for bl, ws, we in unmatched:
        i = insn(bl.data, ws)
        print(f"  {bl.name(ws)} len={we - ws} {i.mnemonic + ' ' + i.op_str if i else '?'}")
    if x.csv:
        with open(x.csv, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=['jazz', 'jlen', 'insns', 'cls', 'ratio', 'witness', 'wlen'])
            w.writeheader()
            for rw in rows:
                w.writerow({k: rw[k] for k in w.fieldnames})
    cnt = collections.Counter(r['cls'] for r in rows)
    print('summary:', dict(cnt))


if __name__ == '__main__':
    main()
