"""Compare a range of a freshly built NE executable with the Jazz HH94 oracle.

    python tools/compare.py BUILT.EXE BSEG:BOFF ORACLESEG:OFF LENGTH [--bind MAP.json]

Rules (docs/LEDGER.md):
  * raw bytes must be identical over the whole range (relocated sites hold the linker's placeholder
    bytes, e.g. FFFF:0000 for far pointers, and are compared raw as well);
  * the relocation sites in the range must have identical offsets, address types and target kinds;
  * imported targets must be identical (module name + ordinal);
  * internal targets need an *established identity*, never mere numeric equality:
      - inside the claimed range itself at the same relative position (self reference);
      - the auto data segment (DGROUP) at the same offset (identity by NE header definition);
      - inside a *verified* binding: an explicit `Binding` whose built range is byte-identical to its oracle
        range with identical relocation sites and kinds in this same build (checked here, not trusted), or a
        content binding produced by `content_bindings` (whole-routine identity, see `same_routine`);
    then numerically identical seg:off -> STRICT EXACT, identical after mapping -> RELOCATION EQUIVALENT;
    a target with no established identity -> PARTIAL ("identity unproven"), even when the numbers agree
    (e.g. a harness stub placed at the oracle address). Movable-entry targets (seg 0xFF) are never resolved.
  * conflicting bindings (one built address mapped to two oracle addresses) fail the comparison.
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
    verified: str = ""      # "" = explicit, checked by compare(); "content" = made by content_bindings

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


import weakref
_ENTRY_CACHE = weakref.WeakKeyDictionary()   # NE -> {seg: sorted entry offsets}


def entry_extent(ne: NE, seg: int, off: int, limit: int = 0x2000) -> int:
    """Length from `off` to the next entry evidence in the segment (relocation target from any segment,
    E8 near-call target, or ENTER/`55 89 E5`/`55 8B EC` prologue), else through the first return.
    Covers early returns and shared tails that `routine_extent` would cut off."""
    per = _ENTRY_CACHE.setdefault(ne, {})
    if seg not in per:
        import capstone
        md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
        d = bytes(ne.segments[seg - 1].data)
        ents = set()
        for sg in ne.segments:
            for r in sg.relocs:
                if r.target_type == 0 and r.a == seg:
                    ents.add(r.b)
        pos = 0
        while pos < len(d):
            ins = next(md.disasm(d[pos:pos + 16], pos, 1), None)
            if ins is None:
                pos += 1
                continue
            if ins.bytes[0] == 0xE8 and ins.size == 3:
                ents.add((pos + 3 + int.from_bytes(ins.bytes[1:3], "little")) & 0xFFFF)
            pos += ins.size
        for i in range(len(d) - 3):
            if (d[i] == 0xC8 and d[i + 3] == 0) or d[i:i + 3] in (b"\x55\x89\xe5", b"\x55\x8b\xec"):
                ents.add(i)
        per[seg] = sorted(ents)
    nxt = [e for e in per[seg] if off < e <= off + limit]
    first_ret = routine_extent(ne, seg, off)
    return max(first_ret, min(nxt) - off) if nxt else first_ret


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
    n = entry_extent(built, bseg, boff)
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
    """Every differing byte must be the displacement of an E8 near call whose two targets are themselves
    identical routines (recursive `same_routine`). Immediates and memory displacements must be identical:
    a differing constant or DS address is a different routine for binding purposes (the harness anchors
    DS data at the oracle offsets, so stock library code needs no relabelling)."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    diffs = {i for i in range(len(bd)) if bd[i] != od[i]}
    explained = set()
    for ins in md.disasm(bd, 0):          # stops at undecodable bytes: their differences stay unexplained
        a, z = ins.address, ins.address + ins.size
        d = {i for i in range(a, z) if i in diffs}
        if not d:
            continue
        if ins.bytes[0] == 0xE8 and ins.size == 3 and d <= {a + 1, a + 2} and depth > 0:
            bt = (boff + z + int.from_bytes(bd[a + 1:z], "little")) & 0xFFFF
            ot = (ooff + z + int.from_bytes(od[a + 1:z], "little")) & 0xFFFF
            if same_routine(built, bseg, bt, o, oseg, ot, depth - 1, memo):
                explained |= d
                continue
        return False
    return diffs <= explained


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
        n = entry_extent(built, bseg, boff)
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
            out.append(Binding(bseg, boff, n, oseg, hits[0], verified="content"))
    return out


_VERIFIED = weakref.WeakKeyDictionary()   # built NE -> {binding key: bool}


def verify_bindings(built: NE, o: NE, bindings) -> tuple[list[Binding], list[str]]:
    """Keep content bindings and explicit bindings whose built range is byte- and relocation-shape-identical
    to the oracle range in this build (or the auto-DS whole-segment binding); report the rest as rejected."""
    good, bad = [], []
    for b in bindings:
        if b.verified == "content":
            good.append(b)
            continue
        cache = _VERIFIED.setdefault(built, {})
        key = (b.bseg, b.bstart, b.length, b.oseg, b.ostart)
        if key not in cache:
            if b.bseg == built.auto_ds and b.oseg == o.auto_ds and b.bstart == b.ostart == 0:
                cache[key] = True
            else:
                r = compare(built, b.bseg, b.bstart, b.oseg, b.ostart, b.length, oracle=o, _shape_only=True)
                cache[key] = r["cls"] == "PARTIAL"
        if cache[key]:
            good.append(b)
        else:
            bad.append(f"{b.bseg}:{b.bstart:04X}+{b.length} -> {b.oseg}:{b.ostart:04X} (range differs in this build)")
    return good, bad


def _binding_conflict(bindings) -> str:
    for i, x in enumerate(bindings):
        for y in bindings[i + 1:]:
            if x.bseg == y.bseg and x.bstart < y.bstart + y.length and y.bstart < x.bstart + x.length:
                if (x.oseg, x.ostart - x.bstart) != (y.oseg, y.ostart - y.bstart):
                    return (f"conflicting bindings {x.bseg}:{x.bstart:04X}+{x.length}->{x.oseg}:{x.ostart:04X} and "
                            f"{y.bseg}:{y.bstart:04X}+{y.length}->{y.oseg}:{y.ostart:04X}")
    return ""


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


def _near_exits(ne: NE, seg: int, off: int, n: int, ooff: int):
    """(relative site, built target, oracle target) of every E8/E9 rel16 in [off, off+n) leaving the range."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    out = []
    for ins in md.disasm(bytes(ne.segments[seg - 1].data[off:off + n]), off):
        if ins.bytes[0] in (0xE8, 0xE9) and ins.size == 3:
            t = (ins.address + 3 + int.from_bytes(ins.bytes[1:3], "little")) & 0xFFFF
            # a target beyond the segment end is data decoded as code by the linear sweep, not a transfer
            if not off <= t < off + n and t < len(ne.segments[seg - 1].data):
                out.append((ins.address - off, t, (t - off + ooff) & 0xFFFF))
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
    conflict = _binding_conflict(list(bindings))     # contradictory bindings are a proof-script bug
    vb, rejected = verify_bindings(built, o, bindings)
    if conflict:
        res.update(cls="MISMATCH", reason=conflict)
        return res
    if rejected:
        res["rejected_bindings"] = rejected
    cls, unbound = "STRICT EXACT", []
    for rel in sorted(bs):
        (bt, ba, btg), (ot, oa, otg) = bs[rel], os_[rel]
        if bt != ot or ba != oa or btg[0] != otg[0]:
            res.update(cls="MISMATCH", reason=f"relocation kind differs at +{rel:04X}")
            return res
        if btg[0] != "int":
            if btg == otg:
                continue
            res.update(cls="MISMATCH", reason=f"import target differs at +{rel:04X}: {btg} vs {otg}")
            return res
        (_, tbs, tbo), (_, tos, too) = btg, otg
        ok = False
        if tbs == 0xFF or tos == 0xFF:
            ok = False
        elif tbs == bseg and boff <= tbo < boff + length and tos == oseg and too - ooff == tbo - boff:
            ok = True                                                    # self reference
        elif tbs == built.auto_ds and tos == o.auto_ds and tbo == too:
            ok = True                                                    # DGROUP
        else:
            mapped = next((m for m in (b.map(tbs, tbo) for b in vb) if m), None)
            ok = mapped == (tos, too)
        if ok:
            if btg != otg:
                cls = "RELOCATION EQUIVALENT"
            continue
        why = "identity unproven" if btg == otg else "unbound"
        unbound.append(f"+{rel:04X} {RELOC_ADDR[bt]} built {tbs}:{tbo:04X} oracle {tos}:{too:04X} ({why})")
    # near control transfers leaving the range (E8 call / E9 jmp rel16): raw bytes are equal, so the
    # target sits at the same distance in both; its identity must be established like a relocation
    # target (inside a verified binding / peer that maps it onto the oracle target). A harness stub at the
    # oracle entry is no identity: the caller's bytes depend on the stub's declaration (skeleton rule).
    for rel, bt_, ot_ in _near_exits(built, bseg, boff, length, ooff):
        mapped = next((m for m in (b.map(bseg, bt_) for b in vb) if m), None)
        if mapped == (oseg, ot_):
            if (bseg, bt_) != (oseg, ot_):
                cls = "RELOCATION EQUIVALENT" if cls == "STRICT EXACT" else cls
            continue
        unbound.append(f"+{rel:04X} near built {bseg}:{bt_:04X} oracle {oseg}:{ot_:04X} "
                       f"({'identity unproven' if bt_ - boff == ot_ - ooff else 'unbound'})")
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
