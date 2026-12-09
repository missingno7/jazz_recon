"""DS address -> referencing routines; print runs of addresses grouped by referencing code regions."""
import sys
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
import os
IDX = os.environ.get('IDX') == '1'
refs = {}
for (s, e), r in R.items():
    for x in set(r['ds_rd']) | set(r['ds_wr']) | (set(r['ds_idx']) if IDX else set()) | (set(r['ds_addr']) if IDX else set()):
        refs.setdefault(x, set()).add((s, e))
# also seg 10 (System) refs? skip
lo = int(sys.argv[1], 16) if len(sys.argv) > 1 else 0
hi = int(sys.argv[2], 16) if len(sys.argv) > 2 else 0x10000
def region(s, e):
    return f"{s}:{e:04X}"
prev = None
for x in sorted(refs):
    if not (lo <= x < hi): continue
    rs = sorted(refs[x])
    segset = sorted({s for s, e in rs})
    desc = ' '.join(region(*t) for t in rs[:6]) + (f' +{len(rs)-6}' if len(rs) > 6 else '')
    print(f"{x:04X} n={len(rs):3d} segs={segset} {desc}")
