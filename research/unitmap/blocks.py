"""Group routines into 'near blocks': maximal runs connected by near calls/jumps between routines.
A unit boundary can only fall between blocks."""
import sys, json
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()

def blocks(seg):
    es = sorted(e for (s, e) in R if s == seg)
    n = len(es)
    idx = {e: k for k, e in enumerate(es)}
    # span[k] = furthest index that must be in the same unit as k
    reach = list(range(n))
    def owner(addr):
        # routine index containing addr
        lo, hi = 0, n - 1
        while lo < hi:
            m = (lo + hi + 1) // 2
            if es[m] <= addr: lo = m
            else: hi = m - 1
        return lo
    links = []
    for k, e in enumerate(es):
        r = R[(seg, e)]
        for t in r['near_calls']:
            links.append((k, idx[t] if t in idx else owner(t)))
    # jump targets outside own routine
    # merge intervals
    span = [k for k in range(n)]
    for a, b in links:
        lo, hi = min(a, b), max(a, b)
        for k in range(lo, hi + 1):
            span[k] = max(span[k], hi)
    out = []
    k = 0
    while k < n:
        hi = span[k]
        j = k
        while j <= hi:
            hi = max(hi, span[j]); j += 1
        out.append((k, hi))
        k = hi + 1
    return es, out

if __name__ == '__main__':
    for seg in [int(x) for x in sys.argv[1:]] or range(1, 10):
        es, bl = blocks(seg)
        L = len(segs[seg].data)
        for a, b in bl:
            s = es[a]; e = es[b+1] if b+1 < len(es) else L
            vars_ = set(); consts = set(); far = 0; fsegs = set()
            for k in range(a, b+1):
                r = R[(seg, es[k])]
                for x in r['ds_rd'] + r['ds_wr']:
                    (consts if x < 0x1678 else vars_).add(x)
                far += len(r['far_callers'])
                fsegs |= {s2 for s2, _ in r['far_callers']}
            v = sorted(vars_); c = sorted(consts)
            vs = ' '.join(f'{x:04X}' for x in v[:12]) + (' ...' if len(v) > 12 else '')
            cs = ' '.join(f'{x:04X}' for x in c[:8])
            print(f"{seg}:{s:04X}-{e-1:04X} n={b-a+1:3d} far={far:3d} from{sorted(fsegs)} C[{cs}] V[{vs}]")
