"""Atoms = code ranges that must belong to one unit (near-call blocks merged with backward far calls).
Prints per atom its exclusive DS references (consts < 1678, vars >= 1678) as ranges."""
import sys, os
sys.path.insert(0, '.')
from analyze import build
ATOMS = """
1:0002-0052 MAIN
1:0053-3BED A1a
1:3BEE-3DF6 A1b
1:3DF7-3F01 A1c
1:3F02-3F2F A1d
1:3F30-3F65 WINAPI
2:0002-7ABA U2
3:0002-550B U3
4:0002-00A8 A4a
4:00A9-0283 A4b
4:0284-03CF A4c
4:03D0-0512 A4d
4:0513-12D5 U4
4:12D6-2BFE A4e
4:2BFF-3755 A4f
4:3756-38A2 A4g
4:38A3-3A00 A4h
4:3A01-3B58 A4i
4:3B59-3BEA A4j
4:3BEB-3D30 A4k
4:3D31-3F11 A4l
4:3F12-3F62 A4m
4:3F63-3F81 A4n
5:0002-8FDE U5
6:0002-2221 U6_0994
6:2222-23DA A6a
6:23DB-2CDC U6_2CB1
6:2CDD-38AB A6b
6:38AC-3906 A6c
6:3907-3970 A6d
6:3971-39EF A6e
6:39F0-3A0F A6f
6:3A10-3A7B A6g
6:3A7C-3CD6 A6h
6:3CD7-3D2E U6_3CD7
7:0002-324F A7a
7:3250-329D A7b
7:329E-3545 U7_3530
7:3546-363C A7c
7:363D-3701 A7d
7:3702-38C5 U7_38A2
7:38C6-3A77 X7
7:3A78-3CBA DOS
8:0002-6CCB U8
9:0002-21DA U9
9:21DB-375E MASI
9:375F-3D99 CRT
"""
def atoms():
    out = []
    for line in ATOMS.strip().splitlines():
        rng, name = line.split()
        seg, r = rng.split(':'); a, b = r.split('-')
        out.append((int(seg), int(a, 16), int(b, 16), name))
    return out
A = atoms()
def atom_of(seg, off):
    for s, a, b, n in A:
        if s == seg and a <= off <= b: return n
    return None
if __name__ == '__main__':
    ne, segs, sitemap, far_in, sel_in, R = build()
    IDX = os.environ.get('IDX') == '1'
    refs = {}
    for (s, e), r in R.items():
        n = atom_of(s, e)
        xs = set(r['ds_rd']) | set(r['ds_wr'])
        if IDX: xs |= set(r['ds_idx']) | set(r['ds_addr'])
        for x in xs:
            refs.setdefault(x, set()).add(n)
    def rngs(l):
        l = sorted(l); out = []
        for x in l:
            if out and x - out[-1][1] <= 2: out[-1][1] = x
            else: out.append([x, x])
        return ' '.join(f'{a:04X}' if a == b else f'{a:04X}-{b:04X}' for a, b in out)
    for s, a, b, n in A:
        own = [x for x, ns in refs.items() if ns == {n}]
        sh = [x for x, ns in refs.items() if n in ns and len(ns) > 1]
        c = [x for x in own if x < 0x1678]; v = [x for x in own if x >= 0x1678]
        print(f"{n:9s} {s}:{a:04X}-{b:04X} ownC[{rngs(c)}] ownV[{rngs(v)}]  shared[{rngs(sh)[:150]}]")
