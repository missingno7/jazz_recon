"""Oracle access for Jazz Jackrabbit HH94 v1.3 JAZZ.EXE (NE segments), and asset hash verification.

    python tools/oracle.py --verify                 # all asset hashes (config/assets.sha256)
    python tools/oracle.py 12:0040 --length 64      # hex + disassembly of seg 12, offset 0x40
    python tools/oracle.py 12:0040 --length 64 --relocs

Addresses are `SEG:OFF` in hex with NE segment numbers (1-based, as in the NE segment table and
BP7 MAP files).  Relocated sites are shown as `[R:target]` in the disassembly listing.
"""
from __future__ import annotations

import argparse
import hashlib
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ne import NE, RELOC_ADDR  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
ASSETS = ROOT / "assets"
ORACLE = ASSETS / "dos_v1.3_hh94" / "JAZZ.EXE"
ORACLE_SHA = "928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078"
_cache: dict[str, NE] = {}


def verify_assets() -> list[str]:
    errors = []
    for line in (ROOT / "config" / "assets.sha256").read_text().splitlines():
        if not line.strip():
            continue
        digest, rel = line.split(None, 1)
        p = ASSETS / rel.strip()
        if not p.is_file():
            errors.append(f"missing {rel}")
        elif hashlib.sha256(p.read_bytes()).hexdigest() != digest:
            errors.append(f"hash mismatch {rel}")
    return errors


def load(path=ORACLE) -> NE:
    key = str(path)
    if key not in _cache:
        raw = Path(path).read_bytes()
        if Path(path) == ORACLE and hashlib.sha256(raw).hexdigest() != ORACLE_SHA:
            raise SystemExit("oracle hash mismatch")
        _cache[key] = NE(raw)
    return _cache[key]


def parse_addr(text: str) -> tuple[int, int]:
    seg, off = text.split(":")
    return int(seg, 16) if seg.lower().startswith("0x") else int(seg), int(off, 16)


def reloc_map(ne: NE, seg: int) -> dict[int, tuple[int, str]]:
    """site offset -> (size in bytes, description) for one segment."""
    out = {}
    for r in ne.segments[seg - 1].relocs:
        size = {0: 1, 2: 2, 3: 4, 5: 2, 11: 6, 13: 4}[r.addr_type]
        for s in r.sites:
            out[s] = (size, f"{RELOC_ADDR[r.addr_type]}:{r.describe(ne)}")
    return out


def listing(ne: NE, seg: int, off: int, length: int) -> str:
    import capstone
    data = ne.segments[seg - 1].data
    rm = reloc_map(ne, seg)
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    lines = []
    for ins in md.disasm(data[off:off + length], off):
        notes = [rm[s][1] for s in range(ins.address, ins.address + ins.size) if s in rm]
        tail = f"   [R:{', '.join(notes)}]" if notes else ""
        lines.append(f"{seg}:{ins.address:04X}  {ins.bytes.hex():<16} {ins.mnemonic} {ins.op_str}{tail}")
    return "\n".join(lines)


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument("addr", nargs="?")
    ap.add_argument("--length", type=lambda x: int(x, 0), default=64)
    ap.add_argument("--exe", default=str(ORACLE))
    ap.add_argument("--verify", action="store_true")
    ap.add_argument("--relocs", action="store_true")
    a = ap.parse_args(argv)
    if a.verify:
        errs = verify_assets()
        print("\n".join(errs) if errs else "assets OK")
        return 1 if errs else 0
    ne = load(a.exe)
    seg, off = parse_addr(a.addr)
    print(listing(ne, seg, off, a.length))
    if a.relocs:
        for s, (size, d) in sorted(reloc_map(ne, seg).items()):
            if off <= s < off + a.length:
                print(f"  site {s:04X} {d}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
