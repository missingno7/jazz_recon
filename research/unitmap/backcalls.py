"""Within each packed segment: far calls (and @Proc references) from a routine to an earlier routine of the same
segment (backward), and to a later one (forward). Backward references must stay inside one unit unless uses are circular."""
import sys
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
def owner(seg, addr):
    es = sorted(e for (s, e) in R if s == seg)
    best = None
    for e in es:
        if e <= addr: best = e
    return best
for seg in [int(x) for x in sys.argv[1:]] or range(1, 10):
    es = sorted(e for (s, e) in R if s == seg)
    for (tseg, toff), callers in sorted(far_in.items()):
        if tseg != seg: continue
        for cs, site in callers:
            if cs != seg: continue
            src = owner(seg, site)
            kind = 'BACK' if toff < src else 'fwd '
            if toff == src: kind = 'self'
            print(f"{kind} {seg}:{src:04X} (site {site:04X}) -> {seg}:{toff:04X}")
