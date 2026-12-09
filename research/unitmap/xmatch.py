"""Match routines of a range in build B to routines of build A (HH94) by normalised mnemonic sequence.
usage: xmatch.py B_EXE SEG:LO-HI [A_SEGS]"""
import sys, os, difflib, capstone, importlib
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
def routines(exe):
    os.environ['JAZZ_EXE'] = exe
    import analyze; importlib.reload(analyze)
    ne, segs, sitemap, far_in, sel_in, R = analyze.build()
    out = {}
    for seg in range(1, 10):
        es = sorted(e for (s, e) in R if s == seg)
        d = segs[seg].data
        for k, e in enumerate(es):
            end = es[k+1] if k+1 < len(es) else len(d)
            toks = [i.mnemonic + ' ' + ''.join(c for c in i.op_str if not c.isdigit() and c not in 'abcdefx') for i in md.disasm(d[e:end], e)]
            out[(seg, e)] = (end, toks)
    return out
B = routines(sys.argv[1])
A = routines(os.path.join(HERE, '..', '..', 'assets', 'dos_v1.3_hh94', 'JAZZ.EXE'))
seg, rng = sys.argv[2].split(':'); lo, hi = [int(x, 16) for x in rng.split('-')]
segs = [int(x) for x in sys.argv[3].split(',')] if len(sys.argv) > 3 else range(1, 10)
for (s, e), (end, toks) in sorted(B.items()):
    if s != int(seg) or not (lo <= e <= hi): continue
    best = (0, None)
    for (s2, e2), (end2, t2) in A.items():
        if s2 not in segs: continue
        if not (0.5 < (len(t2) + 1) / (len(toks) + 1) < 2): continue
        r = difflib.SequenceMatcher(None, toks, t2, autojunk=False).ratio()
        if r > best[0]: best = (r, (s2, e2, end2))
    b = best[1]
    print(f"B {s}:{e:04X}-{end-1:04X} ({end-e}) -> A {b[0]}:{b[1]:04X}-{b[2]-1:04X} ({b[2]-b[1]}) r={best[0]:.2f}" if b else f"B {s}:{e:04X} none")
