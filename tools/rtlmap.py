#!/usr/bin/env python3
"""rtlmap.py - name linked Borland RTL code by matching assembler sources against a binary.

SUPERSEDED for System/Crt by rtlasm.py + rtlobj.py (exact placement of assembled objects, doc 14).
Kept as a fallback for libraries whose objects cannot be rebuilt.

For every RTL .ASM file the source is reduced to a mnemonic sequence (conditionals evaluated
for the DPMI build: DPMIVersion/_DPMI_ true, WindowsVersion/_Windows_ false), with its code
labels at their instruction positions. The target code (an NE segment, optionally a range)
is disassembled linearly into normalised mnemonics. Every label is anchored by the K
mnemonics that follow it; each source file votes for one offset (binary index - source index),
because an object file is linked as one contiguous block. Labels are placed with that offset
and checked: placed / shifted (found nearby) / ambiguous / missing.

No tool is executed; nothing is assembled.

Usage:
  python -P tools/rtlmap.py SEG [--lo HEX --hi HEX] [--files A.ASM,B.ASM] [--k 8] [--csv OUT]
  e.g. python -P tools/rtlmap.py 10 --csv research/data/rtl_seg10.csv
       python -P tools/rtlmap.py 9 --lo 375f --files CRT.ASM --csv research/data/rtl_crt.csv
"""
import argparse
import collections
import csv
import difflib
import glob
import os
import re
import sys

import capstone

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse as ne_parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

RTL = 'C:/tools/bp701/RTL'
JAZZ = 'assets/dos_v1.3_hh94/JAZZ.EXE'
DEFS = {'DPMIVERSION': True, 'WINDOWSVERSION': False, '_DPMI_': True, '_WINDOWS_': False, 'FALSE': False, 'TRUE': True}
ALIAS = {'jz': 'je', 'jnz': 'jne', 'jc': 'jb', 'jnae': 'jb', 'jnb': 'jae', 'jnc': 'jae', 'jna': 'jbe', 'jnbe': 'ja',
         'jnge': 'jl', 'jnl': 'jge', 'jng': 'jle', 'jnle': 'jg', 'jpe': 'jp', 'jpo': 'jnp', 'sal': 'shl',
         'retf': 'ret', 'retn': 'ret', 'lcall': 'call', 'ljmp': 'jmp', 'xlatb': 'xlat', 'xlat': 'xlat',
         'pushaw': 'pusha', 'popaw': 'popa', 'pushfw': 'pushf', 'popfw': 'popf', 'fwait': 'wait',
         'repz': 'repe', 'repnz': 'repne', 'cwde': 'cwde', 'iretw': 'iret', 'enterw': 'enter', 'leavew': 'leave',
         'loopz': 'loope', 'loopnz': 'loopne', 'shl': 'shl'}
DATA = {'db', 'dw', 'dd', 'dq', 'dt', 'df'}
SKIP = {'public', 'extrn', 'assume', 'title', 'include', 'segment', 'ends', 'end', 'locals', 'proc', 'endp', 'even',
        'align', 'org', 'label', 'equ', '=', 'group', 'name', 'page', 'subttl', '.386', '.8086', '.286', '.287', '.387',
        '.8087', '.model', 'nolocals', 'comment', 'model', 'p386', 'p286', 'p8086', 'radix', 'global'}
MACROS = {'entry', 'exit', 'arg', 'loc', 'var'}
FPU = re.compile(r'^f[a-z0-9]+$')


def norm(m):
    m = m.lower()
    parts = m.split()
    if len(parts) == 2 and parts[0] in ('rep', 'repe', 'repne', 'repz', 'repnz', 'lock'):
        return ALIAS.get(parts[0], parts[0]) + ' ' + ALIAS.get(parts[1], parts[1])
    m = ALIAS.get(m, m)
    if FPU.match(m) and m not in ('fwait',):
        return 'fpu'
    return m


def cond(expr):
    e = expr.strip().upper()
    neg = e.startswith('NOT ')
    e = e[4:].strip() if neg else e
    if e in DEFS:
        v = DEFS[e]
        return (not v) if neg else v
    return None   # unknown: keep both branches


def parse_asm(path):
    toks = []
    stack = []          # each: [active_now, value_known, value]

    def active():
        return all(s[0] for s in stack)
    for raw in open(path, encoding='latin-1'):
        line = raw.split(';', 1)[0].rstrip()
        if not line.strip():
            continue
        s = line.strip()
        w = s.split(None, 1)
        kw = w[0].upper()
        if kw in ('IF', 'IFE'):
            v = cond(w[1] if len(w) > 1 else '')
            if v is not None and kw == 'IFE':
                v = not v
            stack.append([True if v is None else v, v is not None, v])
            continue
        if kw in ('IFDEF', 'IFNDEF'):
            name = (w[1] if len(w) > 1 else '').strip().upper()
            v = DEFS.get(name, False) if name in DEFS else None
            if v is not None and kw == 'IFNDEF':
                v = not v
            stack.append([True if v is None else v, v is not None, v])
            continue
        if kw.startswith('IF') and kw in ('IFB', 'IFNB', 'IFIDNI', 'IFDIF', 'IFIDN', 'IFDIFI'):
            stack.append([True, False, None])
            continue
        if kw == 'ELSE':
            if stack:
                top = stack[-1]
                top[0] = (not top[2]) if top[1] else True
            continue
        if kw == 'ENDIF':
            if stack:
                stack.pop()
            continue
        if not active():
            continue
        # macro definitions: skip their bodies
        if len(w) > 1 and w[1].split()[0].upper() == 'MACRO':
            stack.append([False, True, False])  # closed by ENDM below
            continue
        if kw == 'ENDM':
            if stack:
                stack.pop()
            continue
        # labels
        m = re.match(r'^([A-Za-z_@$?][\w@$?]*)\s*:(.*)$', s)
        if m and not s.upper().startswith(('ASSUME',)):
            name, rest = m.group(1), m.group(2).strip()
            if not name.startswith('@@'):
                toks.append(('L', name))
            if not rest:
                continue
            s = rest
            w = s.split(None, 1)
            kw = w[0].upper()
        m = re.match(r'^([A-Za-z_@$?][\w@$?]*)\s+(PROC|LABEL)\b', s, re.I)
        if m:
            toks.append(('L', m.group(1)))
            continue
        low = kw.lower()
        if len(w) > 1 and w[1].split()[0].lower() in ('db', 'dw', 'dd', 'equ', '=', 'segment', 'ends', 'endp', 'group'):
            if w[1].split()[0].lower() in DATA:
                toks.append(('D', w[0]))
                if not w[0].startswith('@@'):
                    toks.append(('L', w[0]))
            continue
        if low in DATA:
            toks.append(('D', ''))
            continue
        if low in SKIP or low.startswith('.'):
            continue
        if low in MACROS:
            toks.append(('M', low))
            continue
        if low in ('rep', 'repe', 'repne', 'repz', 'repnz', 'lock') and len(w) > 1:
            toks.append(('I', norm(low + ' ' + w[1].split()[0])))
            continue
        if low in ('es:', 'cs:', 'ss:', 'ds:', 'seges', 'segcs', 'segss', 'segds'):
            if len(w) > 1:
                toks.append(('I', norm(w[1].split()[0])))
            continue
        toks.append(('I', norm(low)))
    return toks


def bin_tokens(data, lo, hi):
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    out, o = [], lo
    while o < hi:
        i = next(md.disasm(data[o:o + 16], o, 1), None)
        if i is None:
            out.append((o, 'db'))
            o += 1
            continue
        m = i.mnemonic
        if m.startswith(('rep ', 'repe ', 'repne ')):
            m = ' '.join(m.split()[:2])
        out.append((o, norm(m)))
        o += i.size
    return out


def linked_objs(pas='SYSTEM.PAS', defs=('DPMI',)):
    """Object files a unit links for the given conditional defines, in {$L} order."""
    out, stack = [], []
    for line in open(os.path.join(RTL, pas), encoding='latin-1'):
        for m in re.finditer(r'\{\$(IFDEF|IFNDEF|ELSE|ENDIF|L)\s*([^}]*)\}', line, re.I):
            d, arg = m.group(1).upper(), m.group(2).strip()
            if d == 'IFDEF':
                stack.append(arg.upper() in defs)
            elif d == 'IFNDEF':
                stack.append(arg.upper() not in defs)
            elif d == 'ELSE' and stack:
                stack[-1] = not stack[-1]
            elif d == 'ENDIF' and stack:
                stack.pop()
            elif d == 'L' and all(stack):
                out.append(os.path.splitext(arg.upper())[0])
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('seg', type=int)
    ap.add_argument('--lo', default='0')
    ap.add_argument('--hi')
    ap.add_argument('--files')
    ap.add_argument('--k', type=int, default=8)
    ap.add_argument('--csv')
    ap.add_argument('--quiet', action='store_true', help='list only files that were placed')
    a = ap.parse_args()
    b, r = ne_parse(JAZZ)
    data, _ = seg_bytes_and_mask(b, r, a.seg)
    lo = int(a.lo, 16)
    hi = int(a.hi, 16) if a.hi else len(data)
    BT = bin_tokens(data, lo, hi)
    bm = [m for _, m in BT]
    K = a.k
    grams = collections.defaultdict(list)
    for i in range(len(bm) - K):
        grams[tuple(bm[i:i + K])].append(i)
    if a.files:
        files = [os.path.join(RTL, f) for f in a.files.split(',')]
    else:
        order = linked_objs()
        files = [os.path.join(RTL, o + '.ASM') for o in order if os.path.exists(os.path.join(RTL, o + '.ASM'))]
        print('System links (DPMI):', ' '.join(order))
    files = [f for f in files if os.path.basename(f).upper() != 'SE.ASM']
    parsed = {}
    for f in files:
        T = parse_asm(f)
        seq, labels = [], []
        for t in T:
            if t[0] == 'I':
                seq.append(t[1])
            elif t[0] == 'L':
                labels.append((t[1], len(seq)))
            elif t[0] in ('M', 'D'):
                seq.append('?' + t[0])
        parsed[f] = (seq, labels)

    def grams_for(k):
        g = collections.defaultdict(list)
        for i in range(len(bm) - k):
            g[tuple(bm[i:i + k])].append(i)
        return g
    G = {K: grams}
    claimed = []          # (lo_index, hi_index) of placed files

    def free(i):
        return not any(lo_ <= i < hi_ for lo_, hi_ in claimed)

    def attempt(f, k, strict):
        seq, labels = parsed[f]
        if k not in G:
            G[k] = grams_for(k)
        g = G[k]
        cands, votes = {}, collections.Counter()
        for name, si in labels:
            w_ = tuple(seq[si:si + k])
            if len(w_) < k or any(x.startswith('?') for x in w_):
                continue
            hits = [h for h in g.get(w_, []) if strict or free(h)]
            cands[name] = hits
            if 0 < len(hits) <= 3:
                for h in hits:
                    votes[h - si] += 1.0 / len(hits)
        if not votes:
            return None
        delta, v = votes.most_common(1)[0]
        if v < (1.5 if strict else 1.0):
            return None
        return delta, cands

    results = {}
    for passno, (k, strict) in enumerate([(K, True), (6, False), (5, False)]):
        for f in files:
            if f in results:
                continue
            res = attempt(f, k, strict)
            if res:
                seq, labels = parsed[f]
                results[f] = res + (k,)
                d = res[0]
                claimed.append((d, d + len(seq)))
    # gap pass: unplaced files between placed neighbours (link order), short anchors inside the gap
    if not a.files:
        for idx, f in enumerate(files):
            if f in results:
                continue
            prev = [results[x][0] + len(parsed[x][0]) for x in files[:idx] if x in results]
            nxt = [results[x][0] for x in files[idx + 1:] if x in results]
            glo, ghi = (max(prev) if prev else 0), (min(nxt) if nxt else len(bm))
            seq, labels = parsed[f]
            votes, cands = collections.Counter(), {}
            for k in (5, 4):
                for name, si in labels:
                    w_ = tuple(seq[si:si + k])
                    if len(w_) < k or any(x.startswith('?') for x in w_):
                        continue
                    hits = [i for i in range(glo, ghi - k) if tuple(bm[i:i + k]) == w_]
                    if len(hits) == 1:
                        cands.setdefault(name, hits)
                        votes[hits[0] - si] += 1
                if votes:
                    break
            if votes:
                d = votes.most_common(1)[0][0]
                results[f] = (d, cands, 'gap')
    rows, summary = [], []
    for f in files:
        seq, labels = parsed[f]
        if f not in results:
            summary.append((os.path.basename(f), None, 0, len(labels), ''))
            continue
        delta, cands, k = results[f]
        placed = 0
        for name, si in labels:
            hits = cands.get(name)
            bi, status = None, ''
            if hits:
                near = sorted(hits, key=lambda h: abs(h - si - delta))
                if abs(near[0] - si - delta) <= 12:
                    bi, status = near[0], ('placed' if near[0] - si == delta else f'shifted{near[0] - si - delta:+d}')
            if bi is None and 0 <= si + delta < len(BT):
                g3 = tuple(seq[si:si + 3])
                if g3 and tuple(bm[si + delta:si + delta + len(g3)]) == g3 and not any(x.startswith('?') for x in g3):
                    bi, status = si + delta, 'by-offset'
            if bi is None:
                # align the whole file against its region and map the label through matching blocks
                ends = sorted(results[x][0] for x in results if results[x][0] > delta)
                rlo, rhi = max(0, delta - 4), (ends[0] if ends else len(bm))
                sm = difflib.SequenceMatcher(None, seq, bm[rlo:rhi], autojunk=False)
                for blk in sm.get_matching_blocks():
                    if blk.a <= si < blk.a + blk.size or (blk.size >= 3 and 0 < blk.a - si <= 2):
                        bi = rlo + blk.b + (si - blk.a)
                        status = 'aligned' if blk.a <= si else 'aligned~'
                        break
            if bi is not None:
                placed += 1
                rows.append(dict(file=os.path.basename(f), label=name, loc=f'{a.seg}:{BT[bi][0]:04X}', status=status + f'/k{k}'))
            else:
                rows.append(dict(file=os.path.basename(f), label=name, loc='', status='missing'))
        start = BT[max(0, min(len(BT) - 1, delta))][0]
        summary.append((os.path.basename(f), f'{a.seg}:{start:04X}', placed, len(labels), f'k{k}'))
    for fn, loc, p, n, kk in sorted(summary, key=lambda x: (x[1] is None, x[1] or '')):
        if loc or not a.quiet:
            print(f"{fn:12s} {loc or '-':10s} labels placed {p}/{n} {kk}")
    if a.csv:
        with open(a.csv, 'w', newline='', encoding='utf-8') as fh:
            w = csv.DictWriter(fh, fieldnames=['file', 'label', 'loc', 'status'])
            w.writeheader()
            w.writerows(rows)


if __name__ == '__main__':
    main()
