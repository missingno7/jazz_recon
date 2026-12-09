#!/usr/bin/env python3
"""varmerge.py - merge the DS var block of a shared globals unit from several edited copies (integrator tool).

    python tools/varmerge.py CURRENT.PAS COPY.PAS [COPY.PAS ...] --out MERGED.PAS

Workers split opaque filler arrays (`U_XXXX: array[$A..$B] of Byte`) of src/GLOBALS.PAS into typed variables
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

SIZES = {'byte': 1, 'shortint': 1, 'char': 1, 'boolean': 1, 'word': 2, 'integer': 2, 'pointer': 4, 'longint': 4}


def size_of(t: str) -> int:
    t = t.strip()
    if t.startswith('^') or re.match(r'(procedure|function)\b', t, re.I):
        return 4                                    # pointers and procedure variables (far)
    m = re.match(r'array\[([^\]]+)\] of (.+)$', t, re.I)
    if m:
        n = 1
        for dim in m.group(1).split(','):
            lo, hi = (int(x.strip()[1:], 16) if x.strip().startswith('$') else int(x) for x in dim.split('..'))
            n *= hi - lo + 1
        return n * size_of(m.group(2))
    m = re.fullmatch(r'string(?:\[(\d+)\])?', t, re.I)
    if m:
        return int(m.group(1) or 255) + 1
    if t.lower() in SIZES:
        return SIZES[t.lower()]
    raise SystemExit(f'varmerge: unknown size of type {t!r}; add it to SIZES')


def learn_types(text: str):
    """Sizes of the unit's own record and array types (BP packs record fields; $A affects only variables)."""
    for m in re.finditer(r'(?ims)^\s*(\w+)\s*=\s*record(.*?)\bend;', text):
        n = 0
        for f in re.finditer(r'([\w\s,]+):\s*([^;]+);', m.group(2)):
            n += len(f.group(1).split(',')) * size_of(f.group(2))
        SIZES[m.group(1).lower()] = n
    for m in re.finditer(r'(?im)^\s*(\w+)\s*=\s*((?:array\[|string)[^;]*);', text):
        SIZES[m.group(1).lower()] = size_of(m.group(2))


VAR = re.compile(r'^  (\w+(?:,\s*\w+)*): (.+);\s*$')
OFFNAME = re.compile(r'^[A-Za-z]+_([0-9A-F]{4})$')


def block(text: str):
    """The first var block: consecutive one-name declarations. Offsets are computed by walking sizes under $A+
    (a variable larger than one byte starts at an even offset) from the first declaration, whose name must carry
    its offset; every other offset-named declaration is checked against the walk."""
    lines = text.split('\n')
    start = next(i for i, l in enumerate(lines) if l.strip() == 'var')
    first = start + 1
    last = first
    while last + 1 < len(lines) and VAR.match(lines[last + 1]):
        last += 1
    m0 = OFFNAME.match(VAR.match(lines[first]).group(1).split(',')[0])
    if not m0:
        raise SystemExit('varmerge: the first variable of the block must be named after its DS offset')
    pos, decls = int(m0.group(1), 16), {}
    for i in range(first, last + 1):
        names, t = VAR.match(lines[i]).groups()
        for name in [x.strip() for x in names.split(',')]:
            n = size_of(t)
            if n > 1 and pos % 2:
                pos += 1
            m = OFFNAME.match(name)
            if m and int(m.group(1), 16) != pos and not name.startswith('U_'):
                raise SystemExit(f'varmerge: {name} sits at {pos:04X} by the size walk (line {i + 1})')
            decls[pos] = (name, t)
            pos += n
    return lines, first, last, decls, pos


def launch_base(current, copy):
    """CURRENT as committed when the worker owning COPY was briefed (last commit before its PROMPT.md)."""
    import subprocess
    brief = next((q / 'PROMPT.md' for q in Path(copy).resolve().parents if (q / 'PROMPT.md').is_file()), None)
    if brief is None:
        return None
    rel = Path(current).resolve().relative_to(Path(__file__).resolve().parent.parent).as_posix()
    rev = subprocess.run(['git', 'rev-list', '-1', f'--before={int(brief.stat().st_mtime)}', 'HEAD'],
                         capture_output=True, text=True).stdout.strip()
    if not rev:
        return None
    t = subprocess.run(['git', 'show', f'{rev}:{rel}'], capture_output=True).stdout.decode('latin-1')
    t = t.replace(chr(13) + chr(10), chr(10))
    learn_types(t)
    print(f'base {rev[:8]} (last commit before {brief.parent.name} was briefed)', file=sys.stderr)
    return block(t)[3]


def closest_base(current, decls):
    """The committed version of CURRENT whose var block differs least from the copy's (the copy's starting point)."""
    import subprocess
    rel = Path(current).resolve().relative_to(Path(__file__).resolve().parent.parent).as_posix()
    revs = subprocess.run(['git', 'log', '--format=%H', '--', rel], capture_output=True, text=True).stdout.split()
    best = None
    for r in revs[:60]:
        t = subprocess.run(['git', 'show', f'{r}:{rel}'], capture_output=True).stdout.decode('latin-1')
        try:
            learn_types(t.replace(chr(13) + chr(10), chr(10)))
            dd = block(t.replace(chr(13) + chr(10), chr(10)))[3]
        except (SystemExit, StopIteration, AttributeError):
            continue
        score = (len(set(dd.items()) - set(decls.items())), len(set(decls.items()) - set(dd.items())))
        if best is None or score < best[0]:
            best = (score, r, dd)
    if best:
        print(f'base {best[1][:8]} ({best[0][0]} base declarations not in the copy, {best[0][1]} new)', file=sys.stderr)
    return best[2] if best else None


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('current')
    ap.add_argument('copies', nargs='+')
    ap.add_argument('--out', required=True)
    ap.add_argument('--no-base', action='store_true',
                    help='two-way merge; default: three-way against the git version of CURRENT closest to each copy')
    ap.add_argument('--prefer-current', action='store_true',
                    help='when CURRENT and a copy both changed a declaration differently, keep CURRENT (listed as KEEP)')
    ap.add_argument('--override', action='store_true',
                    help='a copy may rename/retype a variable at the same offset with the same size; renames are listed')
    a = ap.parse_args(argv)
    norm = lambda p: Path(p).read_text('latin-1').replace('\r\n', '\n')
    cur = norm(a.current)
    learn_types(cur)
    lines, first, last, d0, end = block(cur)
    typed = {o: v for o, v in d0.items() if not v[0].startswith('U_')}
    for c in a.copies:
        text = norm(c)
        learn_types(text)
        l2, f2, la2, d, end2 = block(text)
        if end2 != end:
            raise SystemExit(f'varmerge: {c}: var block ends at {end2:04X}, CURRENT at {end:04X}')
        if l2[:f2] != lines[:first]:
            print(f'varmerge: {c}: text before the var block differs from CURRENT; merge that by hand', file=sys.stderr)
        if l2[la2 + 1:] != lines[last + 1:]:
            print(f'varmerge: {c}: text after the var block differs from CURRENT; merge that by hand', file=sys.stderr)
        base = None if a.no_base else (launch_base(a.current, c) or closest_base(a.current, d))
        if base is not None:
            # three-way: only what the copy changed against its base counts; an unchanged stale declaration
            # never overrides a newer landed one, and a declaration the copy dropped is dropped if still as based
            bt = {o: v for o, v in base.items() if not v[0].startswith('U_')}
            for o in [o for o in bt if o not in d or d[o][0].startswith('U_')]:
                if typed.get(o) == bt[o]:
                    del typed[o]
            d = {o: v for o, v in d.items() if bt.get(o) != v}
        for o, v in d.items():
            if v[0].startswith('U_'):
                continue
            if o in typed and typed[o] != v:
                if a.prefer_current and base is not None and typed[o] != base.get(o):
                    print(f'KEEP {typed[o][0]}: {typed[o][1]} (copy: {v[0]}: {v[1]})')
                    continue
                if not (a.override and size_of(typed[o][1]) == size_of(v[1])):
                    raise SystemExit(f'varmerge: {o:04X} declared {typed[o]} in one copy and {v} in {c}')
                if typed[o][0] != v[0]:
                    print(f'RENAME {typed[o][0]} {v[0]}')
                else:
                    print(f'RETYPE {v[0]}: {typed[o][1]} -> {v[1]}')
            typed[o] = v
    out, pos = [], min(d0)
    for o in sorted(typed):
        name, t = typed[o]
        n = size_of(t)
        if o < pos:
            raise SystemExit(f'varmerge: {name} at {o:04X} overlaps the previous variable (ends {pos:04X})')
        if n > 1 and o % 2:
            raise SystemExit(f'varmerge: {name} ({t}) at an odd offset {o:04X}: $A+ would align it')
        out += filler(pos, o)
        out.append(f'  {name}: {t};')
        pos = o + n
    out += filler(pos, end)
    new = lines[:first] + out + lines[last + 1:]
    eol = '\r\n' if b'\r\n' in Path(a.current).read_bytes() else '\n'   # keep CURRENT's line endings
    Path(a.out).write_bytes(eol.join(new).encode('latin-1'))
    _, _, _, chk, end3 = block('\n'.join(new))  # re-walk the result: every offset-named var must sit at its offset
    assert end3 == end and {o: v for o, v in chk.items() if not v[0].startswith('U_')} == typed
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
