"""Monotone DS partition: assign every directly referenced DS address to a unit so that unit blocks follow link
order (BP-DS), maximising the number of references a unit makes to its own block. Separate passes for typed
constants (0010-1625) and variables (1678-F46F). Prints each unit's block [first..last assigned address]."""
import sys
sys.path.insert(0, '.')
from units import UNITS, unit_of
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
n = len(UNITS)
refs = {}
for (s, e), r in R.items():
    u = unit_of(s, e)
    for x in set(r['ds_rd']) | set(r['ds_wr']) | set(r['ds_addr']):
        refs.setdefault(x, {}).setdefault(u, 0)
        refs[x][u] += 1
# MASI's object uses DS=code alias: drop its non-DS refs (32xx/33xx are CS data)
def partition(lo, hi):
    xs = sorted(x for x in refs if lo <= x < hi)
    NEG = -10**9
    best = [[NEG] * n for _ in xs]; back = [[0] * n for _ in xs]
    for j, x in enumerate(xs):
        for u in range(n):
            gain = refs[x].get(u, 0)
            if j == 0: best[j][u] = gain; continue
            # previous assignment <= u
            pm, pa = NEG, 0
            for v in range(u + 1):
                if best[j-1][v] > pm: pm, pa = best[j-1][v], v
            best[j][u] = pm + gain; back[j][u] = pa
    u = max(range(n), key=lambda k: best[-1][k])
    assign = {}
    for j in range(len(xs) - 1, -1, -1):
        assign[xs[j]] = u; u = back[j][u]
    blocks = {}
    for x, u in assign.items():
        blocks.setdefault(u, []).append(x)
    tot = sum(sum(v.values()) for x, v in refs.items() if lo <= x < hi)
    own = sum(refs[x].get(assign[x], 0) for x in assign)
    return blocks, own, tot
if __name__ == '__main__':
    for name, lo, hi in (("CONST", 0x10, 0x1626), ("VAR", 0x1678, 0x78C2)):
        blocks, own, tot = partition(lo, hi)
        print(f"{name}: {own}/{tot} references fall into the referencing unit's own block")
        for u in range(n):
            if u in blocks:
                b = blocks[u]; myrefs = sum(refs[x].get(u, 0) for x in b)
                print(f"  {UNITS[u][0]:9s} {min(b):04X}-{max(b):04X}  addrs={len(b):4d} ownrefs={myrefs}")
