"""NE (New Executable) parser for the Jazz Jackrabbit HH94 oracle (Borland Pascal 7 DPMI16 target).

    python tools/ne.py [EXE] [--json OUT]      # print header/segment/import/entry summary

Library use: `NE.load(path)` gives header fields, segments (with raw data and relocation
records), module/import names and entry points.  Read-only; never writes to its input.
"""
from __future__ import annotations

import argparse
import json
import struct
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_EXE = ROOT / "assets" / "dos_v1.3_hh94" / "JAZZ.EXE"

RELOC_ADDR = {0: "LOBYTE", 2: "SEL16", 3: "PTR32", 5: "OFF16", 11: "PTR48", 13: "OFF32"}
RELOC_TGT = {0: "INTERNALREF", 1: "IMPORTORD", 2: "IMPORTNAME", 3: "OSFIXUP"}


@dataclass
class Reloc:
    addr_type: int
    target_type: int
    additive: bool
    offset: int          # first site in the segment
    sites: list[int]     # all sites (chain followed unless additive)
    a: int               # segment number / module index / os fixup type
    b: int               # offset / ordinal / name offset

    def describe(self, ne: "NE") -> str:
        t = self.target_type
        if t == 0:
            if self.a == 0xFF:
                return f"movable entry #{self.b}"
            return f"seg{self.a}:{self.b:04X}"
        if t == 1:
            return f"{ne.modules[self.a - 1]}.@{self.b}"
        if t == 2:
            return f"{ne.modules[self.a - 1]}.{ne.imp_name(self.b)}"
        return f"osfixup {self.a}"


@dataclass
class Segment:
    num: int
    file_off: int
    file_len: int
    flags: int
    min_alloc: int
    data: bytes
    relocs: list[Reloc] = field(default_factory=list)
    reloc_off: int = 0
    reloc_len: int = 0

    @property
    def is_data(self) -> bool:
        return bool(self.flags & 1)

    def flag_str(self) -> str:
        f = self.flags
        parts = ["DATA" if f & 1 else "CODE"]
        if f & 0x10: parts.append("MOVABLE")
        if f & 0x20: parts.append("SHARED")
        if f & 0x40: parts.append("PRELOAD")
        if f & 0x80: parts.append("RO/EO")
        if f & 0x100: parts.append("RELOCS")
        if f & 0x1000: parts.append("DISCARD")
        parts.append(f"DPL{(f >> 10) & 3}")
        return "|".join(parts)


class NE:
    def __init__(self, raw: bytes):
        self.raw = raw
        if raw[:2] != b"MZ":
            raise ValueError("not MZ")
        self.ne_off = struct.unpack_from("<I", raw, 0x3C)[0]
        o = self.ne_off
        if raw[o:o + 2] != b"NE":
            raise ValueError("no NE header")
        h = struct.unpack_from("<2sBB HH I " + "H" * 16 + " I HHH BB HHHH", raw, o)
        (self.magic, self.linker_ver, self.linker_rev, self.entry_off, self.entry_len,
         self.crc, self.flags, self.auto_ds, self.heap, self.stack, self.ip, self.cs, self.sp,
         self.ss, self.nseg, self.nmod, self.nonres_len, self.seg_off, self.res_off,
         self.resname_off, self.modref_off, self.imp_off, self.nonres_off, self.nmovable,
         self.align_shift, self.nres, self.target_os, self.flags2, self.gang_off,
         self.gang_len, self.min_swap, self.expected_win) = h
        self.header = raw[o:o + 0x40]
        self.segments: list[Segment] = []
        unit = 1 << (self.align_shift or 9)
        for i in range(self.nseg):
            so, sl, fl, ma = struct.unpack_from("<HHHH", raw, o + self.seg_off + 8 * i)
            foff = so * unit
            flen = sl or (0x10000 if so else 0)
            data = raw[foff:foff + flen] if so else b""
            seg = Segment(i + 1, foff, flen if so else 0, fl, ma or 0x10000, data)
            if fl & 0x100 and so:
                ro = foff + flen
                n = struct.unpack_from("<H", raw, ro)[0]
                seg.reloc_off, seg.reloc_len = ro, 2 + 8 * n
                for k in range(n):
                    at, rt, off, a, b = struct.unpack_from("<BBHHH", raw, ro + 2 + 8 * k)
                    tgt, add = rt & 3, bool(rt & 4)
                    if tgt == 0:
                        a &= 0xFF  # segment number byte, then a reserved byte
                    sites = [off]
                    if not add:
                        cur, seen = off, {off}
                        while True:
                            if cur + 2 > len(data):
                                break
                            nxt = struct.unpack_from("<H", data, cur)[0]
                            if nxt == 0xFFFF or nxt in seen:
                                break
                            seen.add(nxt)
                            sites.append(nxt)
                            cur = nxt
                    seg.relocs.append(Reloc(at, tgt, add, off, sites, a, b))
            self.segments.append(seg)
        # module references
        self.modules = []
        for i in range(self.nmod):
            p = struct.unpack_from("<H", raw, o + self.modref_off + 2 * i)[0]
            self.modules.append(self.imp_name(p))
        self.resident_names = self._names(o + self.resname_off)
        self.nonresident_names = self._names(self.nonres_off) if self.nonres_len else []
        self.entries = self._entries(o + self.entry_off, self.entry_len)
        self.end_of_ne = max([s.file_off + s.file_len + s.reloc_len for s in self.segments if s.file_len] + [0])

    def imp_name(self, p: int) -> str:
        q = self.ne_off + self.imp_off + p
        n = self.raw[q]
        return self.raw[q + 1:q + 1 + n].decode("latin-1")

    def _names(self, q: int):
        out = []
        while True:
            n = self.raw[q]
            if not n:
                break
            name = self.raw[q + 1:q + 1 + n].decode("latin-1")
            ordv = struct.unpack_from("<H", self.raw, q + 1 + n)[0]
            out.append((name, ordv))
            q += 3 + n
        return out

    def _entries(self, q: int, length: int):
        out, ordinal, end = [], 1, q + length
        while q < end:
            cnt, ind = self.raw[q], self.raw[q + 1]
            q += 2
            if cnt == 0:
                break
            for _ in range(cnt):
                if ind == 0:
                    pass
                elif ind == 0xFF:
                    fl, _int3f, seg, off = struct.unpack_from("<BHBH", self.raw, q)
                    out.append((ordinal, seg, off, fl, "movable"))
                    q += 6
                else:
                    fl, off = struct.unpack_from("<BH", self.raw, q)
                    out.append((ordinal, ind, off, fl, "fixed"))
                    q += 3
                ordinal += 1
        return out

    @classmethod
    def load(cls, path=DEFAULT_EXE) -> "NE":
        return cls(Path(path).read_bytes())


def summary(ne: NE) -> dict:
    segs = []
    for s in ne.segments:
        kinds: dict[str, int] = {}
        for r in s.relocs:
            k = f"{RELOC_ADDR.get(r.addr_type, r.addr_type)}/{RELOC_TGT[r.target_type]}"
            kinds[k] = kinds.get(k, 0) + len(r.sites)
        segs.append({"seg": s.num, "file_off": s.file_off, "len": s.file_len, "min_alloc": s.min_alloc,
                     "flags": f"{s.flags:04X}", "flag_str": s.flag_str(), "reloc_records": len(s.relocs),
                     "reloc_sites": sum(len(r.sites) for r in s.relocs), "reloc_kinds": kinds})
    imports: dict[str, int] = {}
    for s in ne.segments:
        for r in s.relocs:
            if r.target_type in (1, 2):
                d = r.describe(ne)
                imports[d] = imports.get(d, 0) + len(r.sites)
    return {
        "ne_offset": ne.ne_off, "linker": f"{ne.linker_ver}.{ne.linker_rev}", "flags": f"{ne.flags:04X}",
        "flags2": f"{ne.flags2:02X}", "target_os": ne.target_os, "auto_ds": ne.auto_ds, "heap": ne.heap,
        "stack": ne.stack, "entry_csip": f"{ne.cs}:{ne.ip:04X}", "sssp": f"{ne.ss}:{ne.sp:04X}",
        "align_shift": ne.align_shift, "nseg": ne.nseg, "modules": ne.modules,
        "resident_names": ne.resident_names, "nonresident_names": ne.nonresident_names,
        "entries": ne.entries, "segments": segs, "imports": imports,
        "end_of_ne": ne.end_of_ne, "file_len": len(ne.raw),
        "expected_win": f"{ne.expected_win:04X}", "nres": ne.nres, "res_table": ne.res_off != ne.resname_off,
    }


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("exe", nargs="?", default=str(DEFAULT_EXE))
    ap.add_argument("--json")
    args = ap.parse_args(argv)
    ne = NE.load(args.exe)
    s = summary(ne)
    if args.json:
        Path(args.json).write_text(json.dumps(s, indent=1))
    print(f"NE @ {s['ne_offset']:#x} linker {s['linker']} flags {s['flags']} os {s['target_os']} "
          f"autoDS {s['auto_ds']} heap {s['heap']:#x} stack {s['stack']:#x} CS:IP {s['entry_csip']} SS:SP {s['sssp']}")
    print(f"modules {s['modules']}  resident {s['resident_names']}  nonres {s['nonresident_names']}")
    print(f"entries {len(s['entries'])}: {s['entries'][:10]}")
    print(f"{'seg':>3} {'fileoff':>8} {'len':>6} {'alloc':>6} flags  relocs  kinds")
    for g in s["segments"]:
        print(f"{g['seg']:>3} {g['file_off']:>8X} {g['len']:>6X} {g['min_alloc']:>6X} {g['flag_str']:<34} "
              f"{g['reloc_sites']:>5} {g['reloc_kinds']}")
    print("imports:", s["imports"])
    print(f"end of NE data {s['end_of_ne']:#x}, file {s['file_len']:#x}, tail {s['file_len'] - s['end_of_ne']} bytes")


if __name__ == "__main__":
    sys.exit(main())
