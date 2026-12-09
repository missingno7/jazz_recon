#!/usr/bin/env python3
"""varmerge.py - merge the DS var block of a shared globals unit from several edited copies (integrator tool).

    python tools/varmerge.py CURRENT.PAS COPY.PAS [COPY.PAS ...] --out MERGED.PAS

Workers split opaque filler arrays (`U_XXXX: array[$A..$B] of Byte`) of src/U6_3CD7.PAS into typed variables
named after their DS offset (`W_8E52: Word`, `P_92E8: array[0..293] of Pointer`, `B_E1FE: Byte`). Parallel
deliveries conflict textually though they rarely conflict in fact. This takes the union of the typed variables of
every copy, checks that no two overlap and that copies agree on type, and regenerates the fillers between them:
a filler starting at an odd offset begins with a single `U_XXXX: Byte` (BP-ALIGNLOC: arrays and vars > 1 byte are
word-aligned under $A+), a 1-byte gap is a Byte. Only the first `var` block of the interface is rewritten, from its
first to its last offset-named declaration; everything else must be identical to CURRENT (else it stops).
"""
from __future__ import annotations

import argparse
import re
import sys
from pathlib import Path

DECL = re.compile(r'^  ([A-Z])_([0-9A-F]{4}): (.+);\s*$')
SIZES = {'byte': 1, 'shortint': 1, 'char': 1, 'boolean': 1, 'word': 2, 'integer': 2, 'pointer': 4, 'longint': 4}


def size_of(t: str) -> int:
    t = t.strip()
    if t.startswith('^'):
        return 4
    m = re.match(r'array\[([^\]]+)\] of (.+)$', t, re.I)
    if m:
        n = 1
        for dim in m.group(1).split(','):
            lo, hi = (int(x.strip()[1:], 16) if x.strip().startswith('$') else int(x) for x in dim.split('..'))
            n *= hi - lo + 1
        return n * size_of(m.group(2))
    if t.lower() in SIZES:
        return SIZES[t.lower()]
    raise SystemExit(f'varmerge: unknown size of type {t!r}; add it to SIZES')


def block(text: str):
    lines = text.split('\n')
    start = next(i for i, l in enumerate(lines) if l.strip() == 'var')
    idx = [i for i in range(start + 1, len(lines)) if DECL.match(lines[i])]
    first = idx[0]
    last = first
    for i in idx:
        if i == last or i == last + 1:
            last = i
        else:
            break
    decls = {}
    for i in range(first, last + 1):
        k, off, t = DECL.match(lines[i]).groups()
        decls[int(off, 16)] = (k, t)
    return lines, first, last, decls


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('current')
    ap.add_argument('copies', nargs='+')
    ap.add_argument('--out', required=True)
    a = ap.parse_args(argv)
    norm = lambda p: Path(p).read_text('latin-1').replace('\r\n', '\n')
    cur = norm(a.current)
    lines, first, last, d0 = block(cur)
    # record types of the unit (BP packs record fields; $A affects only variables and typed constants)
    for m in re.finditer(r'(?ims)^\s*(\w+)\s*=\s*record(.*?)\bend;', cur):
        n = 0
        for f in re.finditer(r'([\w\s,]+):\s*([^;]+);', m.group(2)):
            n += len(f.group(1).split(',')) * size_of(f.group(2))
        SIZES[m.group(1).lower()] = n
    for m in re.finditer(r'(?im)^\s*(\w+)\s*=\s*(array\[[^;]+);', cur):
        SIZES[m.group(1).lower()] = size_of(m.group(2))
    # CURRENT is proven (harness anchors): a declaration's size is the distance to the next one; learn named types
    offs = sorted(d0)
    for o, nxt in zip(offs, offs[1:]):
        t = d0[o][1].strip()
        if re.fullmatch(r'\w+', t) and t.lower() not in SIZES:
            SIZES[t.lower()] = nxt - o
    end = max(o + size_of(t) for o, (k, t) in d0.items())
    typed = {o: v for o, v in d0.items() if v[0] != 'U'}
    for c in a.copies:
        l2, f2, la2, d = block(norm(c))
        if l2[:f2] != lines[:first]:
            print(f'varmerge: {c}: text before the var block differs from CURRENT; merge that by hand', file=sys.stderr)
        if l2[la2 + 1:] != lines[last + 1:]:
            print(f'varmerge: {c}: text after the var block differs from CURRENT; merge that by hand', file=sys.stderr)
        for o, v in d.items():
            if v[0] == 'U':
                continue
            if o in typed and typed[o] != v:
                raise SystemExit(f'varmerge: {o:04X} declared {typed[o]} in one copy and {v} in {c}')
            typed[o] = v
    out, pos = [], min(d0)
    for o in sorted(typed):
        k, t = typed[o]
        n = size_of(t)
        if o < pos:
            raise SystemExit(f'varmerge: {k}_{o:04X} overlaps the previous variable (ends {pos:04X})')
        if n > 1 and o % 2:
            raise SystemExit(f'varmerge: {k}_{o:04X} ({t}) at an odd offset: $A+ would align it')
        out += filler(pos, o)
        out.append(f'  {k}_{o:04X}: {t};')
        pos = o + n
    out += filler(pos, end)
    new = lines[:first] + out + lines[last + 1:]
    eol = '\r\n' if b'\r\n' in Path(a.current).read_bytes() else '\n'   # keep CURRENT's line endings
    Path(a.out).write_bytes(eol.join(new).encode('latin-1'))
    print(f'{len(typed)} typed vars, {sum(1 for x in out if x.startswith("  U_"))} fillers, block {min(d0):04X}-{end - 1:04X}')


def filler(a: int, b: int):
    out = []
    if a < b and a % 2:
        out.append(f'  U_{a:04X}: Byte;')
        a += 1
    if b - a == 1:
        out.append(f'  U_{a:04X}: Byte;')
    elif b > a:
        out.append(f'  U_{a:04X}: array[${a:04X}..${b - 1:04X}] of Byte;')
    return out


if __name__ == '__main__':
    main()
