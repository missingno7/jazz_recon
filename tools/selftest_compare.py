"""Positive and negative fixtures for the comparator's identity rules (run by tools/verify.py).

    python tools/selftest_compare.py [HARNESS.EXE]

Uses the MASI proof harness (built by tools/prove_masi.py; rebuilt if missing) and tampers with in-memory
copies of it.  Every negative case must stay below RELOCATION EQUIVALENT; the positive case must reach its
ledger class.  Exit 1 on any failure.
"""
from __future__ import annotations

import copy
import json
import subprocess
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import oracle as orc  # noqa: E402
from compare import Binding, compare, content_bindings, same_routine  # noqa: E402
from ne import NE  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GOOD = ("STRICT EXACT", "RELOCATION EQUIVALENT")
# DoneDriver 9:2625+0x61 calls the object routines 9:3370 and 9:3393 (STRICT EXACT in the ledger)
R_OFF, R_LEN = 0x2625, 0x61
OBJ = ("9:3255", "9:3255", 0x375F - 0x3255)


def harness() -> NE:
    hj = ROOT / "build/proof/masi/harness/harness.json"
    if not hj.is_file():
        subprocess.run([sys.executable, "tools/prove_masi.py"], cwd=ROOT, check=True, stdout=subprocess.DEVNULL)
    return NE.load(json.loads(hj.read_text())["executable"])


def bindings(b: NE):
    sysbind = Binding(11, 2, 7191, 10, 2)
    peer = Binding(9, 0x3255, OBJ[2], 9, 0x3255)
    return [sysbind, peer]


def run(b: NE, o: NE, binds=None, off=R_OFF, n=R_LEN):
    return compare(b, 9, off, 9, off, n, bindings(b) if binds is None else binds, oracle=o)


def tamper_bytes(b: NE, seg: int, off: int, new: bytes) -> NE:
    t = copy.deepcopy(b)
    d = bytearray(t.segments[seg - 1].data)
    d[off:off + len(new)] = new
    t.segments[seg - 1].data = bytes(d)
    return t


def main():
    b = harness()
    o = orc.load()
    fails = []

    def expect(name, r, good):
        ok = (r["cls"] in GOOD) == good
        print(f"{'ok  ' if ok else 'FAIL'} {name}: {r['cls']} {r.get('unbound', '') or r.get('reason', '')}"[:200])
        if not ok:
            fails.append(name)

    # 1. positive: unmodified harness, verified System and object peer bindings
    expect("positive DoneDriver", run(b, o), True)

    # 2. wrong relocation target: redirect one far call of the claimed range to a different object routine
    t = copy.deepcopy(b)
    site = next(r for r in t.segments[8].relocs if r.target_type == 0 and any(R_OFF <= s < R_OFF + R_LEN for s in r.sites))
    site.b = 0x3380 if site.b != 0x3380 else 0x3393
    expect("wrong relocation target", run(t, o), False)

    # 3. numeric coincidence: target address equals the oracle's, but the target routine is not the
    #    oracle's (harness stub) -> the object peer fails verification, identity unproven
    t = tamper_bytes(b, 9, 0x3393, b"\xCB")          # first byte of the called routine becomes RETF
    expect("stub at oracle address (numeric coincidence)", run(t, o), False)

    # 4. explicit binding whose identity was never established (System shifted by 2 bytes)
    # CloseF 9:22A1+0x11 calls System CloseFile; with System bound correctly it is RELOCATION EQUIVALENT
    expect("positive CloseF (System binding verified)", run(b, o, off=0x22A1, n=0x11), True)
    expect("unverified explicit binding", run(b, o, [Binding(11, 2, 7191, 10, 4), bindings(b)[1]],
                                             off=0x22A1, n=0x11), False)

    # 5. conflicting bindings for the same built range
    r = run(b, o, bindings(b) + [Binding(9, 0x3255, 0x100, 9, 0x3265)])
    expect("conflicting bindings", r, False)

    # 6. no bindings at all: numerically identical targets alone prove nothing
    expect("no bindings (numbers only)", run(b, o, []), False)

    # 7. content binding: a differing 16-bit constant is a different routine (no relabelling)
    import capstone
    from compare import entry_extent
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    md.detail = True
    data = b.segments[10].data
    targets = sorted({r.b for sg in b.segments for r in sg.relocs if r.target_type == 0 and r.a == 11})
    found = None
    for sys_off in targets:
        n = entry_extent(b, 11, sys_off)
        imm = next((i for i in md.disasm(data[sys_off:sys_off + n], sys_off) if i.imm_size == 2), None)
        if imm and same_routine(b, 11, sys_off, o, 10, sys_off):
            found = (sys_off, imm.address + imm.imm_offset)
            break
    assert found, "precondition: an identical System routine with a 16-bit constant"
    sys_off, p = found
    t = tamper_bytes(b, 11, p, bytes([data[p] ^ 1]))
    ok = not same_routine(t, 11, sys_off, o, 10, sys_off)
    print(f"{'ok  ' if ok else 'FAIL'} content binding rejects a changed constant at 11:{p:04X}")
    if not ok:
        fails.append("content constant")

    # 8. content binding: identical prefix through the first RET, different code after it
    from compare import routine_extent, entry_extent
    cands = [x for x in range(0x0002, len(data) - 0x40)
             if entry_extent(b, 11, x) > routine_extent(b, 11, x) + 4 and same_routine(b, 11, x, o, 10, x)][:1]
    if cands:
        x = cands[0]
        after = x + routine_extent(b, 11, x) + 1
        t = tamper_bytes(b, 11, after, bytes([data[after] ^ 0x5A]))
        ok = not same_routine(t, 11, x, o, 10, x)
        print(f"{'ok  ' if ok else 'FAIL'} content binding checks code after the first RET (11:{x:04X})")
        if not ok:
            fails.append("after first ret")
    else:
        print("skip early-return case: no System routine with code after its first RET found")

    if fails:
        print("selftest_compare: FAIL", *fails)
        return 1
    print("selftest_compare: OK")
    return 0


if __name__ == "__main__":
    sys.exit(main())
