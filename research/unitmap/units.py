"""Proposed HH94 unit map (segs 1-9) in link (= visitation) order, with checks:
  1. first-fit packing (limit 0x4000 incl. 2-byte header, per $C class) reproduces every segment exactly;
  2. far calls / @Proc references between units point forward in link order (callee visited first);
  3. per-unit DS refs (direct) vs. the unit's position.
    python research/unitmap/units.py [--calls]"""
import sys
sys.path.insert(0, '.')
# id, ranges (seg, lo, hi inclusive), class, kind
UNITS = [
    ("MAIN",    [(1, 0x0002, 0x0052)], "D", "app"),
    ("U2",      [(2, 0x0002, 0x7ABA)], "D", "app"),
    ("U3",      [(3, 0x0002, 0x550B)], "D", "app"),
    ("U1A",     [(1, 0x0053, 0x3BED)], "D", "app"),
    ("U4A",     [(4, 0x0002, 0x0512)], "D", "app"),
    ("U4",      [(4, 0x0513, 0x12CD)], "D", "app"),
    ("U4B",     [(4, 0x12CE, 0x2BFE)], "D", "app"),
    ("U5",      [(5, 0x0002, 0x8FDE)], "P", "app"),
    ("U6_0994", [(6, 0x0002, 0x2221)], "P", "app"),
    ("U7A",     [(7, 0x0002, 0x324F)], "D", "app"),
    ("U4C",     [(4, 0x2BFF, 0x3755)], "D", "app"),
    ("U8",      [(8, 0x0002, 0x6CCB)], "D", "app"),
    ("U9",      [(9, 0x0002, 0x21DA)], "D", "app"),
    ("U1B",     [(1, 0x3BEE, 0x3DF6)], "D", "app"),
    ("U4D",     [(4, 0x3756, 0x3D23)], "D", "app"),
    ("U7_3530", [(7, 0x3250, 0x353E)], "D", "app"),
    ("U1C",     [(1, 0x3DF7, 0x3F2F)], "D", "app"),
    ("U7_38A2", [(7, 0x353F, 0x38C5)], "D", "app"),
    ("U6A",     [(6, 0x2222, 0x23DA)], "P", "app"),
    ("U6_2CB1", [(6, 0x23DB, 0x2CDC)], "P", "app"),
    ("U6B",     [(6, 0x2CDD, 0x39EF)], "P", "app"),
    ("U4E",     [(4, 0x3D24, 0x3F81)], "D", "app"),
    ("MASI",    [(9, 0x21DB, 0x375E)], "D", "masi"),
    ("U6_3CD7", [(6, 0x39F0, 0x3D2E)], "P", "app"),
    ("U7B",     [(7, 0x38C6, 0x3A77)], "D", "app"),
    ("WinAPI",  [(1, 0x3F30, 0x3F65)], "D", "winapi"),
    ("Dos",     [(7, 0x3A78, 0x3CBA)], "D", "rtl"),
    ("Crt",     [(9, 0x375F, 0x3D99)], "D", "rtl"),
]
SEGCLASS = {1: "D", 2: "D", 3: "D", 4: "D", 5: "P", 6: "P", 7: "D", 8: "D", 9: "D"}
LIMIT = 0x4000

def unit_of(seg, off):
    for k, (n, rs, c, kd) in enumerate(UNITS):
        for s, lo, hi in rs:
            if s == seg and lo <= off <= hi:
                return k
    return None

def firstfit(units=UNITS, limit=LIMIT):
    segs = []   # [class, used]
    place = {}
    for n, rs, c, kd in units:
        size = sum(hi - lo + 1 for s, lo, hi in rs)
        if n == "MAIN":
            segs.append([c, 2 + size]); place[n] = (1, 2); continue
        for i, (sc, used) in enumerate(segs):
            if sc == c and used + size <= limit:
                place[n] = (i + 1, used); segs[i][1] += size; break
        else:
            segs.append([c, 2 + size]); place[n] = (len(segs), 2)
    return place, segs

if __name__ == '__main__':
    place, segs = firstfit()
    ok = True
    for n, rs, c, kd in UNITS:
        s, lo, hi = rs[0]
        got = place[n]
        flag = "" if got == (s, lo) else "  <-- MISMATCH"
        ok &= not flag
        print(f"{n:9s} actual {s}:{lo:04X} model {got[0]}:{got[1]:04X}{flag}")
    print("segment ends (model):", ' '.join(f"{i+1}:{u:04X}" for i, (c, u) in enumerate(segs)))
    print("FIRST-FIT", "OK" if ok else "FAIL")
    # coverage
    from analyze import build
    ne, segsd, sitemap, far_in, sel_in, R = build()
    for seg in range(1, 10):
        L = len(segsd[seg].data)
        cov = sorted((lo, hi) for n, rs, c, kd in UNITS for s, lo, hi in rs if s == seg)
        pos = 2
        for lo, hi in cov:
            if lo != pos: print(f"coverage gap/overlap seg {seg} at {pos:04X} vs {lo:04X}")
            pos = hi + 1
        if pos != L: print(f"seg {seg} ends {pos:04X} != {L:04X}")
    # call direction
    viol = {}
    for (tseg, toff), callers in far_in.items():
        if not 1 <= tseg <= 9: continue
        tu = unit_of(tseg, toff)
        for cs, site in callers:
            if not 1 <= cs <= 9: continue
            cu = unit_of(cs, site)
            if cu is None or tu is None or cu == tu: continue
            if cu > tu:
                viol.setdefault((UNITS[cu][0], UNITS[tu][0]), []).append(f"{cs}:{site:04X}->{tseg}:{toff:04X}")
    print("backward inter-unit references (caller later than callee in link order):")
    for (a, b), l in sorted(viol.items()):
        print(f"  {a} -> {b}: {len(l)} e.g. {l[:3]}")
