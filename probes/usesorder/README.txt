Uses-edge vs link/DS order (w8_u7u1). P uses UL; UL uses UA, UB (as U1A uses U7A, U6_0994).
f1: no edge between UA and UB          -> MAP: UB code/data before UA (VB 0062, VA 0064) = oracle order U6_0994 < U7A
f2: UA's implementation uses UB        -> UA before UB (VA 0062, VB 0064)
f3: f2 plus UB's implementation uses UA -> UA before UB (cycle entered at UA)
Build: python tools/bpc.py probes/usesorder/fN/P.PAS probes/usesorder/fN/UL.PAS probes/usesorder/fN/UA.PAS
       probes/usesorder/fN/UB.PAS --main P.PAS --opt=-GD --out build/usesorder/fN   (read P.MAP)
