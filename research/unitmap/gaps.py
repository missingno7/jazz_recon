import sys
sys.path.insert(0, '.')
from analyze import build
ne, segs, sitemap, far_in, sel_in, R = build()
for seg in range(1, 10):
    d = segs[seg].data
    cov = bytearray(len(d))
    for (s, e), r in R.items():
        if s == seg:
            for b in r['bytes']: cov[b] = 1
    cov[0] = cov[1] = 1
    i = 0
    while i < len(d):
        if not cov[i]:
            j = i
            while j < len(d) and not cov[j]: j += 1
            if j - i >= 1:
                print(f"{seg}:{i:04X}-{j-1:04X} len {j-i:5d}  {d[i:i+12].hex()}")
            i = j
        else:
            i += 1
