"""Compare a range of a freshly built NE executable with the Jazz HH94 oracle.

    python tools/compare.py BUILT.EXE BSEG:BOFF ORACLESEG:OFF LENGTH [--bind MAP.json]

Rules (docs/LEDGER.md):
  * raw bytes must be identical over the whole range (relocated sites hold the linker's placeholder
    bytes, e.g. FFFF:0000 for far pointers, and are compared raw as well);
  * the relocation sites in the range must have identical offsets, address types and target kinds;
  * imported targets must be identical (module name + ordinal);
  * internal targets: identical seg:off  -> STRICT EXACT;
                      identical after mapping through an explicit binding (built unit placement ->
                      oracle unit placement, see `Binding`) -> RELOCATION EQUIVALENT;
                      otherwise -> PARTIAL (bytes equal, relocation targets unproven) or mismatch.
Nothing is masked: any byte difference fails the range.
"""
from __future__ import annotations

import argparse
import json
import sys
from dataclasses import dataclass
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ne import NE, RELOC_ADDR  # noqa: E402
import oracle as orc  # noqa: E402

CLASSES = ["STRICT EXACT", "RELOCATION EQUIVALENT", "PARTIAL", "RECONSTRUCTED", "UNKNOWN"]


@dataclass
class Binding:
    """Placement of one built module range relative to the oracle: built (seg, start, len) -> oracle (seg, start)."""
    bseg: int
    bstart: int
    length: int
    oseg: int
    ostart: int

    def map(self, seg: int, off: int):
        if seg == self.bseg and self.bstart <= off < self.bstart + self.length:
            return self.oseg, self.ostart + (off - self.bstart)
        return None


def load_bindings(path) -> list[Binding]:
    if not path:
        return []
    return [Binding(**b) for b in json.loads(Path(path).read_text())]


def routine_extent(ne: NE, seg: int, off: int, limit: int = 0x400, fallback: int = 32) -> int:
    """Length from `off` through the first ret/retf (linear sweep); `fallback` bytes when there is none
    (e.g. System.Halt runs into the exit chain).  Used only to delimit a candidate binding target."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    data = ne.segments[seg - 1].data
    for ins in md.disasm(data[off:off + limit], off):
        if ins.mnemonic in ("ret", "retf", "iret"):
            return ins.address + ins.size - off
    return min(fallback, len(data) - off)


def _near_calls(ne: NE, seg: int, off: int, n: int) -> dict[int, int]:
    """relative position of each E8 rel16 displacement in [off, off+n) -> absolute call target."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    out = {}
    for ins in md.disasm(ne.segments[seg - 1].data[off:off + n], off):
        if ins.bytes[0] == 0xE8 and ins.size == 3:
            out[ins.address + 1 - off] = (ins.address + 3 + int.from_bytes(ins.bytes[1:3], "little")) & 0xFFFF
    return out


def same_routine(built: NE, bseg: int, boff: int, o: NE, oseg: int, ooff: int, depth: int = 4, _memo=None) -> int:
    """Identity test for binding purposes (never used to classify the claimed range itself).
    The routine at built bseg:boff (entry through first return) equals oracle oseg:ooff byte for byte, with
    identical relocation kinds, except fields explained by layout alone (see `_diffs_explained`).
    Returns the routine length or 0."""
    memo = {} if _memo is None else _memo
    key = (bseg, boff, ooff)
    if key in memo:
        return memo[key]
    memo[key] = 1  # cycle: assume identical while the outer comparison decides
    n = routine_extent(built, bseg, boff)
    bd = built.segments[bseg - 1].data[boff:boff + n]
    od = o.segments[oseg - 1].data[ooff:ooff + n]
    ok = n > 0 and len(od) == n
    if ok:
        r = compare(built, bseg, boff, oseg, ooff, n, oracle=o, _shape_only=True, _allow_diff=True)
        ok = r["cls"] != "MISMATCH"
    if ok:
        ok = _diffs_explained(built, bseg, boff, bd, o, oseg, ooff, od, depth, memo)
    memo[key] = n if ok else 0
    return memo[key]


def _diffs_explained(built, bseg, boff, bd, o, oseg, ooff, od, depth, memo) -> bool:
    """Instruction-level check that every differing byte lies in a field explained by layout only:
    - E8 near call whose two targets are identical routines (recursive `same_routine`);
    - a 16-bit immediate pointing into the routine itself at the same relative place;
    - a memory displacement or 16-bit immediate (DS address) under one consistent relabelling of DS addresses
      (each built value maps to exactly one oracle value and vice versa, order preserved)."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    md.detail = True
    n = len(bd)
    fwd: dict[int, int] = {}
    for ins in md.disasm(bd, 0):
        a, z = ins.address, ins.address + ins.size
        if bd[a:z] == od[a:z]:
            continue
        diff = {i for i in range(a, z) if bd[i] != od[i]}
        if ins.bytes[0] == 0xE8 and ins.size == 3 and diff <= {a + 1, a + 2}:
            if depth <= 0:
                return False
            bt = (boff + z + int.from_bytes(bd[a + 1:z], "little")) & 0xFFFF
            ot = (ooff + z + int.from_bytes(od[a + 1:z], "little")) & 0xFFFF
            if not same_routine(built, bseg, bt, o, oseg, ot, depth - 1, memo):
                return False
            continue
        fields = []
        if ins.disp_size == 2:
            fields.append((a + ins.disp_offset, "disp"))
        if ins.imm_size == 2:
            fields.append((a + ins.imm_offset, "imm"))
        covered = set()
        for p, kind in fields:
            if not diff & {p, p + 1}:
                continue
            bv, ov = int.from_bytes(bd[p:p + 2], "little"), int.from_bytes(od[p:p + 2], "little")
            if kind == "imm" and bv - boff == ov - ooff and 0 <= bv - boff < n:
                covered |= {p, p + 1}
                continue
            if fwd.get(bv, ov) != ov or any(v == ov and k != bv for k, v in fwd.items()):
                return False
            fwd[bv] = ov
            covered |= {p, p + 1}
        if not diff <= covered:
            return False
    keys = sorted(fwd)
    return all(fwd[x] < fwd[y] for x, y in zip(keys, keys[1:]))


def _layout_fields(code: bytes) -> set[int]:
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    md.detail = True
    out = set()
    for ins in md.disasm(code, 0):
        if ins.bytes[0] == 0xE8 and ins.size == 3:
            out |= {ins.address + 1, ins.address + 2}
        if ins.disp_size == 2:
            out |= {ins.address + ins.disp_offset, ins.address + ins.disp_offset + 1}
        if ins.imm_size == 2:
            out |= {ins.address + ins.imm_offset, ins.address + ins.imm_offset + 1}
    return out


def content_bindings(built: NE, targets, oseg: int, oracle: NE | None = None, min_len: int = 8) -> list[Binding]:
    """Bind built call targets to oracle routines *by content* (see `same_routine`); a target is bound only
    when exactly one oracle offset in segment `oseg` qualifies.  Ambiguous or missing matches stay unbound."""
    import re
    o = oracle or orc.load()
    odata = o.segments[oseg - 1].data
    out = []
    for bseg, boff in sorted(set(targets)):
        n = routine_extent(built, bseg, boff)
        if n < min_len:
            continue
        bd = built.segments[bseg - 1].data[boff:boff + n]
        # candidate search on a 24-byte prefix with every layout-dependent field (E8 displacement,
        # 16-bit memory displacement / immediate) wildcarded; `same_routine` then verifies the whole routine
        wild = _layout_fields(bd)
        pattern = b"".join(b"." if i in wild else re.escape(bd[i:i + 1]) for i in range(min(n, 24)))
        cands = [m.start() for m in re.finditer(b"(?=" + pattern + b")", odata, re.S)]
        hits = [c for c in cands if same_routine(built, bseg, boff, o, oseg, c)]
        if len(hits) == 1:
            out.append(Binding(bseg, boff, n, oseg, hits[0]))
    return out


def _sites(ne: NE, seg: int, off: int, length: int):
    out = {}
    for r in ne.segments[seg - 1].relocs:
        for s in r.sites:
            if off <= s < off + length:
                if r.target_type == 0:
                    tgt = ("int", r.a, r.b)
                elif r.target_type in (1, 2):
                    tgt = ("imp", ne.modules[r.a - 1].upper(), r.b if r.target_type == 1 else ne.imp_name(r.b))
                else:
                    tgt = ("os", r.a, r.b)
                out[s - off] = (r.addr_type, r.additive, tgt)
    return out


def compare(built: NE, bseg: int, boff: int, oseg: int, ooff: int, length: int,
            bindings: list[Binding] = (), oracle: NE | None = None, _shape_only: bool = False, _allow_diff: bool = False) -> dict:
    o = oracle or orc.load()
    bd = built.segments[bseg - 1].data[boff:boff + length]
    od = o.segments[oseg - 1].data[ooff:ooff + length]
    res = {"oracle": f"{oseg}:{ooff:04X}", "built": f"{bseg}:{boff:04X}", "length": length}
    if len(bd) != length or len(od) != length:
        res.update(cls="UNKNOWN", reason="range outside segment")
        return res
    diffs = [i for i in range(length) if bd[i] != od[i]]
    bs, os_ = _sites(built, bseg, boff, length), _sites(o, oseg, ooff, length)
    res["byte_diffs"] = len(diffs)
    if diffs and not _allow_diff:
        res.update(cls="MISMATCH", first_diff=f"+{diffs[0]:04X}")
        return res
    if set(bs) != set(os_):
        res.update(cls="MISMATCH", reason="relocation sites differ",
                   only_built=[f"+{x:04X}" for x in sorted(set(bs) - set(os_))],
                   only_oracle=[f"+{x:04X}" for x in sorted(set(os_) - set(bs))])
        return res
    if _shape_only:
        # content binding: same bytes and same relocation kinds; targets are checked by the caller's chain
        same = all(bs[k][0] == os_[k][0] and bs[k][2][0] == os_[k][2][0] for k in bs)
        res["cls"] = "PARTIAL" if same else "MISMATCH"
        return res
    cls, unbound = "STRICT EXACT", []
    for rel in sorted(bs):
        (bt, ba, btg), (ot, oa, otg) = bs[rel], os_[rel]
        if bt != ot or ba != oa or btg[0] != otg[0]:
            res.update(cls="MISMATCH", reason=f"relocation kind differs at +{rel:04X}")
            return res
        if btg == otg:
            continue
        if btg[0] == "int":
            mapped = next((m for m in (b.map(btg[1], btg[2]) for b in bindings) if m), None)
            if mapped == (otg[1], otg[2]):
                cls = "RELOCATION EQUIVALENT"
                continue
            unbound.append(f"+{rel:04X} {RELOC_ADDR[bt]} built {btg[1]}:{btg[2]:04X} oracle {otg[1]}:{otg[2]:04X}")
        else:
            res.update(cls="MISMATCH", reason=f"import target differs at +{rel:04X}: {btg} vs {otg}")
            return res
    if unbound:
        cls = "PARTIAL"
        res["unbound"] = unbound
    res["cls"] = cls
    res["reloc_sites"] = len(bs)
    return res


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("built")
    ap.add_argument("baddr")
    ap.add_argument("oaddr")
    ap.add_argument("length", type=lambda x: int(x, 0))
    ap.add_argument("--bind")
    a = ap.parse_args(argv)
    b = NE.load(a.built)
    bs, bo = orc.parse_addr(a.baddr)
    os_, oo = orc.parse_addr(a.oaddr)
    r = compare(b, bs, bo, os_, oo, a.length, load_bindings(a.bind))
    print(json.dumps(r, indent=1))
    return 0 if r["cls"] in CLASSES[:3] else 1


if __name__ == "__main__":
    sys.exit(main())
