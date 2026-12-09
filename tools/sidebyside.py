#!/usr/bin/env python3
"""sidebyside.py - print two routines (Jazz NE seg / MZ segment) aligned by difflib.

Usage: python tools/sidebyside.py 9:2235 PLAY2@0126:004f [--jazz PATH]
Witness spec: PLAY2@para:off or CONVERT@para:off (EPICTEST programs).
Relocated far calls are annotated with their targets.
"""
import argparse
import difflib
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import routinemap as rm  # noqa: E402
import masimap as mm  # noqa: E402
import kb  # noqa: E402

KBD = kb.load()
MODS = {1: 'KERNEL', 2: 'KERNEL', 3: 'RTM'}   # HH94 module table order (neinfo 'modules')


def kbname(tgt):
    if not isinstance(tgt, tuple):
        return ''
    if tgt[0] == 'IMPORTORDINAL':
        loc = f"{MODS.get(tgt[1], '?')}.{tgt[2]}"
    elif isinstance(tgt[0], int):
        loc = f"{tgt[0]}:{tgt[1]:04X}"
    else:
        return ''
    n = kb.name_at(KBD, loc)
    return f"  <{n[0]} {n[1]}>" if n else ''

FILES = {'PLAY2': mm.PLAY2, 'CONVERT': mm.CONVERT}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('j')
    ap.add_argument('w')
    ap.add_argument('--jazz', default=mm.JAZZ)
    a = ap.parse_args()
    seg, off = a.j.split(':')
    seg, off = int(seg), int(off, 16)
    J = rm.load_ne(a.jazz, seg)
    J.fixups = mm.ne_fixups(a.jazz, seg)
    jr = dict(rm.routines(J))
    prog, rest = a.w.split('@')
    para, woff = rest.split(':')
    W = rm.load_mz(FILES[prog], int(para, 16))[0]
    wr = dict(rm.routines(W))
    A = mm.ctoks(J, off, jr[off])
    B = mm.ctoks(W, int(woff, 16), wr[int(woff, 16)])
    sm = difflib.SequenceMatcher(None, [x[3] for x in A], [x[3] for x in B], autojunk=False)
    def fmt(x):
        t = x[4]
        if x[5] and isinstance(x[5], tuple) and x[5][0] != 'near' and x[5][0] != 'mz':
            t += f"   ->{x[5]}" + kbname(x[5])
        return f"{x[0]:04x} {t}"
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        n = max(i2 - i1, j2 - j1)
        for k in range(n):
            l = fmt(A[i1 + k]) if i1 + k < i2 else ''
            r = fmt(B[j1 + k]) if j1 + k < j2 else ''
            mark = ' ' if tag == 'equal' else {'replace': '~', 'delete': '<', 'insert': '>'}[tag]
            print(f"{mark} {l:78.78s} | {r}")
    print(f"ratio {sm.ratio():.3f}")


if __name__ == '__main__':
    main()
