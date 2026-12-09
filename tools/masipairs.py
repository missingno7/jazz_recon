#!/usr/bin/env python3
"""masipairs.py - curated MASI routine correspondence Jazz HH94 seg 9 <-> EPICTEST PLAY2,
with an instruction-level difference breakdown per pair.

Pairing evidence (column `via`):
  shape   - instruction-shape match (routinemap/masimap)
  call    - aligned call sites in already-paired callers
  sig     - same parameter-byte count (RET n) and role
  fn      - assembly stub calling the same MASI driver function number (MOV BX,n; CALL FAR [drv])
  order   - same position in the object's routine order

Every aligned instruction pair is put in one difference class:
  same      raw bytes identical
  reloc     differ only inside relocation/fixup fields (incl. far-call targets)
  dsaddr    absolute DS-relative address differs (link-time data layout; no fixup in BP)
  csaddr    absolute CS-relative address differs (position of code variables inside the object)
  branch    near branch/call displacement differs (code layout)
  field     base+displacement operand differs (record field / stack frame offset)
  const     immediate differs
Unaligned instruction runs are classified by pattern:
  callform  real-mode `push cs; call near` for an intra-segment far call (canonicalised away)
  csalias   Jazz `mov ax,cs:[alias]` vs PLAY2 `mov ax,cs` (protected-mode code alias)
  dpmi      Jazz side calls KERNEL (GlobalDosAlloc/Free, AllocSelector, ...), WinAPI
            GlobalAllocPtr/GlobalFreePtr, or uses System.SelectorInc
  realmode  PLAY2 side uses INT 21h memory services or real-mode pointer normalisation
  impl      anything else (genuinely different code)

Usage: python tools/masipairs.py [--md OUT.md] [--csv OUT.csv]
"""
import argparse
import collections
import csv
import difflib
import os
import re
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
import routinemap as rm  # noqa: E402
import masimap as mm  # noqa: E402

MD = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
MD.detail = True

# (jazz, play2, via, role) ; None = no counterpart
PASCAL = [
    (0x21DB, 0x0000, 'call+sig', 'conventional-memory alloc (Size: Longint): Pointer'),
    (0x2208, 0x0032, 'call+sig', 'free (var P: Pointer)'),
    (0x2235, 0x004F, 'call+sig', 'pointer + longint offset'),
    (None, 0x00DF, '', 'alloc wrapper (8 param bytes), real-mode build only'),
    (0x225B, 0x00FD, 'shape', ''),
    (0x22A1, 0x0143, 'shape', ''),
    (0x22B2, 0x0154, 'shape', ''),
    (0x22D0, 0x0172, 'shape', ''),
    (0x22E7, 0x0189, 'shape', ''),
    (0x2304, 0x01A6, 'shape', ''),
    (0x23AC, 0x024C, 'shape', 'uses DOS memory (GlobalDosAlloc in Jazz)'),
    (0x248F, 0x0306, 'call', 'driver load/initialise (calls stub f0)'),
    (0x2625, 0x0400, 'call+sig', 'driver unload/free'),
    (0x2686, 0x0436, 'sig', 'free DOS block (P: Pointer)'),
    (0x2696, 0x0446, 'shape', 'sample/upload path'),
    (0x2787, 0x055A, 'shape', ''),
    (0x279E, 0x0571, 'shape', ''),
    (0x27B2, 0x0585, 'shape', ''),
    (0x280E, 0x05DF, 'shape', 'PSM loader'),
    (0x2FF1, 0x0DAB, 'shape', 'PSM unload'),
    (0x3171, 0x0F1E, 'shape', ''),
    (0x31D7, 0x0FAD, 'shape+init', 'unit initialisation (called from program startup)'),
    (0x31E9, None, 'object', 'OBJECT DATA: banner "Generic MASI Interface Routines v1.14a ..." (Jazz only)'),
    (0x3255, 0x0FBF, 'object', 'OBJECT DATA: code-segment variables (Jazz +1 word: 3273 code alias)'),
]


def asm_pairs(J, P):
    """Pair assembly routines by order and driver function number."""
    js = [s for s, _ in rm.routines(J, 0x3275, 0x375F)]
    ps = [s for s, _ in rm.routines(P, 0x0FDD, len(P.data))]
    # Jazz-only items established by the function-number listing
    jonly = {0x3275: 'Jazz only: set code-alias selector (called from driver load)',
             0x339D: 'Jazz only: extra getter (cs:[3259])'}
    out, k = [], 0
    for s in js:
        if s in jonly:
            out.append((s, None, 'order+fn', jonly[s]))
            continue
        out.append((s, ps[k], 'order+fn', ''))
        k += 1
    return out


def refine(bl, lo, hi):
    for t in rm.tokens(bl, lo, hi):
        if t[1][:1] in (b'\xc3', b'\xcb', b'\xc2', b'\xca') and t[0] + len(t[1]) < hi \
                and bl.data[t[0] + len(t[1])] != 0:
            bl.entries.add(t[0] + len(t[1]))


def dis(raw):
    return next(MD.disasm(raw, 0, 1), None)


def operand_kind(a, b):
    """Kind of difference between two instructions with equal normalised form."""
    if a[1] == b[1]:
        return 'same'
    if a[2] == b[2]:
        return 'reloc'
    ia, ib = dis(a[1]), dis(b[1])
    if ia is None or ib is None or a[2] == b'CALLF':
        return 'reloc'
    if ia.bytes[0] in (0xE8, 0xE9, 0xEB) or 0x70 <= ia.bytes[0] <= 0x7F:
        return 'branch'
    kinds = set()
    if ia.disp_size and ia.bytes[ia.disp_offset:ia.disp_offset + ia.disp_size] != \
            ib.bytes[ib.disp_offset:ib.disp_offset + ib.disp_size]:
        absolute = all(op.type != capstone.x86.X86_OP_MEM or
                       (op.mem.base == 0 and op.mem.index == 0) for op in ia.operands)
        if absolute:
            kinds.add('csaddr' if 'cs:' in ia.op_str else 'dsaddr')
        else:
            kinds.add('field')
    if ia.imm_size and ia.bytes[ia.imm_offset:ia.imm_offset + ia.imm_size] != \
            ib.bytes[ib.imm_offset:ib.imm_offset + ib.imm_size]:
        kinds.add('const')
    if not kinds:
        kinds.add('const')
    return '+'.join(sorted(kinds))


def run_kind(A, B):
    ta = ' ; '.join(x[4] + (' ' + str(x[5]) if x[5] else '') for x in A)
    tb = ' ; '.join(x[4] for x in B)
    if re.search(r"IMPORTORDINAL|\(1, 1617[6-9]\)|\(1, 1620[0-9]\)|\[0x1646\]", ta):
        return 'dpmi'
    if 'int 0x21' in tb or re.search(r'and (ax|dx), 0xfff0|lcall 0x2cc', tb):
        return 'realmode'
    if len(A) == 1 and len(B) == 1 and A[0][4].startswith('jmp') and B[0][4].startswith('jmp'):
        return 'branch'
    if A and B and all('cs:[0x3273]' in x[4] for x in A) and all(x[4] == 'mov ax, cs' for x in B):
        return 'csalias'
    return 'impl'


def compare(A, B):
    sm = difflib.SequenceMatcher(None, [x[3] for x in A], [x[3] for x in B], autojunk=False)
    cnt = collections.Counter()
    runs = []
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == 'equal':
            for k in range(i2 - i1):
                cnt[operand_kind(A[i1 + k], B[j1 + k])] += 1
        else:
            kind = run_kind(A[i1:i2], B[j1:j2])
            cnt[kind] += max(i2 - i1, j2 - j1)
            runs.append((kind, A[i1:i2], B[j1:j2]))
    cnt['callform'] = sum(1 for x in B if x[4].startswith('call far(cs)'))
    return sm.ratio(), cnt, runs


def grade(cnt):
    k = {x for x, n in cnt.items() if n and x not in ('same', 'callform')}
    if not k:
        return 'EXACT' if not cnt['callform'] else 'CALLFORM'
    if k <= {'reloc'}:
        return 'RELOC'
    if k <= {'reloc', 'dsaddr', 'csaddr', 'branch'}:
        return 'LAYOUT'
    if k <= {'reloc', 'dsaddr', 'csaddr', 'branch', 'csalias', 'dpmi', 'realmode'}:
        return 'MODEL'
    if 'impl' in k:
        return 'IMPL'
    return 'FIELD/CONST'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--md')
    ap.add_argument('--csv')
    a = ap.parse_args()
    J = rm.load_ne(mm.JAZZ, 9)
    J.fixups = mm.ne_fixups(mm.JAZZ, 9)
    P = rm.load_mz(mm.PLAY2, 0x126)[0]
    refine(J, 0x3275, 0x375F)
    refine(P, 0x0FDD, len(P.data))
    J.entries |= {0x31E9, 0x3255}          # object start: banner text, then code-segment variables
    P.entries |= {0x0FBF}                  # object start: code-segment variables (no banner)
    jr = dict(rm.routines(J, 0x21DB, 0x375F))
    pr = dict(rm.routines(P))
    last = max(pr)
    while pr[last] > last and P.data[pr[last] - 1] == 0:   # trailing segment padding
        pr[last] -= 1

    pairs = PASCAL + asm_pairs(J, P)
    rows = []
    for js, ps, via, role in pairs:
        A = mm.ctoks(J, js, jr[js]) if js is not None else []
        B = mm.ctoks(P, ps, pr[ps]) if ps is not None else []
        if js is None or ps is None:
            rows.append(dict(jazz=f'9:{js:04X}' if js is not None else '-', jb=(jr[js] - js) if js is not None else '',
                             play2=f'{ps:04X}' if ps is not None else '-', pb=(pr[ps] - ps) if ps is not None else '',
                             grade='ONLY-' + ('JAZZ' if ps is None else 'PLAY2'), ratio='', via=via, role=role,
                             detail='', runs=[]))
            continue
        r, cnt, runs = compare(A, B)
        det = ' '.join(f'{k}:{n}' for k, n in sorted(cnt.items()) if n and k != 'same')
        rows.append(dict(jazz=f'9:{js:04X}', jb=jr[js] - js, play2=f'{ps:04X}', pb=pr[ps] - ps,
                         grade=grade(cnt), ratio=f'{r:.3f}', via=via, role=role, detail=det, runs=runs))
    L = ['| Jazz | B | PLAY2 0126: | B | grade | ratio | via | differences (instr. counts) | role |',
         '|---|---:|---|---:|---|---:|---|---|---|']
    for x in rows:
        L.append(f"| {x['jazz']} | {x['jb']} | {x['play2']} | {x['pb']} | {x['grade']} | {x['ratio']} | "
                 f"{x['via']} | {x['detail']} | {x['role']} |")
    L.append('')
    g = collections.Counter(x['grade'] for x in rows)
    L.append('Grades: ' + ', '.join(f'{k} {v}' for k, v in sorted(g.items())))
    L.append('')
    L.append('Unaligned runs classified `impl` (genuine differences), first 3 per routine:')
    for x in rows:
        imp = [rn for rn in x['runs'] if rn[0] == 'impl']
        if imp:
            L.append(f"- {x['jazz']} / {x['play2']}:")
            for _, A, B in imp[:3]:
                L.append('    - J: `' + '; '.join(y[4] for y in A[:5]) + '`  W: `' + '; '.join(y[4] for y in B[:5]) + '`')
    text = '\n'.join(L)
    print(text)
    if a.md:
        open(a.md, 'w', encoding='utf-8').write(text + '\n')
    if a.csv:
        with open(a.csv, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=['jazz', 'jb', 'play2', 'pb', 'grade', 'ratio', 'via', 'detail', 'role'])
            w.writeheader()
            for x in rows:
                w.writerow({k: x[k] for k in w.fieldnames})


if __name__ == '__main__':
    main()
