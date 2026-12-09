"""Automatic atoms for any Jazz build: near-call blocks merged by backward far calls (same segment) and by the
rule 'unit init is the last Pascal routine' (not applied: init only marked). Prints atoms with size, init mark,
far callers by segment, direct DS var range. JAZZ_EXE selects the build."""
import sys, os, capstone
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
inits = []
for i in md.disasm(segs[1].data[2:0x80], 2):
    if i.mnemonic == 'lcall':
        r = sitemap.get((1, i.address + 1))
        if r and r[1]: inits.append((r[1], r[2]))
    if i.mnemonic in ('push', 'leave'): break
initset = {x: k for k, x in enumerate(inits)}
def atoms(seg):
    es = sorted(e for (s, e) in R if s == seg)
    n = len(es); idx = {e: k for k, e in enumerate(es)}
    def owner(a):
        best = 0
        for k, e in enumerate(es):
            if e <= a: best = k
        return best
    span = list(range(n))
    def link(a, b):
        lo, hi = min(a, b), max(a, b)
        for k in range(lo, hi + 1): span[k] = max(span[k], hi)
    for k, e in enumerate(es):
        for t in R[(seg, e)]['near_calls']: link(k, idx.get(t, owner(t)))
    for (ts, to), callers in far_in.items():
        if ts != seg or to not in idx: continue
        for cs, site in callers:
            if cs == seg:
                src = owner(site)
                if idx[to] < src: link(idx[to], src)
    out = []; k = 0
    while k < n:
        hi = span[k]; j = k
        while j <= hi: hi = max(hi, span[j]); j += 1
        out.append((es[k], es[hi + 1] if hi + 1 < n else len(segs[seg].data), list(range(k, hi + 1))))
        k = hi + 1
    return es, out
for seg in [int(x) for x in sys.argv[1:]] or range(1, 10):
    es, out = atoms(seg)
    for a, b, ks in out:
        v = set(); fs = {}
        ini = [f"#{initset[(seg, es[k])]}" for k in ks if (seg, es[k]) in initset]
        for k in ks:
            r = R[(seg, es[k])]
            v |= {x for x in r['ds_rd'] + r['ds_wr'] if 0x1000 <= x < 0x7900 and x not in range(0x1600, 0x1700)}
            for s2, _ in r['far_callers']: fs[s2] = fs.get(s2, 0) + 1
        vv = sorted(v)
        vr = f"{vv[0]:04X}-{vv[-1]:04X}({len(vv)})" if vv else '-'
        print(f"{seg}:{a:04X}-{b-1:04X} size={b-a:5d} n={len(ks):3d} init{ini} far{dict(sorted(fs.items()))} V<7900:{vr}")
