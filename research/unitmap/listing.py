import sys, json
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
segsel = [int(x) for x in sys.argv[1:]] or range(1, 10)
for seg in segsel:
    es = sorted(e for (s, e) in R if s == seg)
    for k, e in enumerate(es):
        r = R[(seg, e)]
        end = es[k+1] if k+1 < len(es) else len(segs[seg].data)
        fc = {}
        for s, site in r['far_callers']:
            fc[s] = fc.get(s, 0) + 1
        fcs = ' '.join(f"{s}x{n}" for s, n in sorted(fc.items()))
        ds = sorted(set(r['ds_rd']) | set(r['ds_wr']))
        c = [x for x in ds if x < 0x1678]
        v = [x for x in ds if x >= 0x1678]
        def fmt(l):
            if not l: return '-'
            if len(l) <= 6: return ','.join(f'{x:04X}' for x in l)
            return f"{l[0]:04X}..{l[-1]:04X}({len(l)}) " + ','.join(f'{x:04X}' for x in l[:3]) + '..' + ','.join(f'{x:04X}' for x in l[-3:])
        print(f"{seg}:{e:04X}-{end-1:04X} {end-e:5d} {r['frame']:7s} {'/'.join(r['rets']) or '?':5s} far[{fcs}] near{len(r['near_callers'])} C:{fmt(c)} V:{fmt(v)}")
