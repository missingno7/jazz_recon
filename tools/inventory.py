#!/usr/bin/env python3
"""inventory.py - hash and classify every file under one or more directories.

Usage:
    python tools/inventory.py DIR [DIR...] [--csv OUT.csv] [--exe-only]

For each file: relative path, size, mtime (local, as stored by the
filesystem), SHA-256 and a format tag. Executables are classified as
  MZ        plain real-mode DOS executable (load-module size, trailing bytes)
  MZ+NE     16-bit New Executable (e.g. Borland Pascal 7 DPMI / RTM)
  MZ+?      MZ with some other extended header
plus a compiler/runtime hint from well-known runtime strings. Identical
files are grouped by hash at the end. Read-only.
"""
import argparse
import collections
import datetime
import hashlib
import os
import struct

HINTS = [
    (b"Portions Copyright (c) 1983,92 Borland", "TP/BP 7.0x System"),
    (b"Portions Copyright (c) 1983,90 Borland", "TP 6.0 System"),
    (b"RTM loader version", "Borland RTM"),
    (b"DPMI (286) version", "Borland/Ergo DPMI16 host"),
    (b"16STUB", "BP7 DPMI stub"),
    (b"Turbo C", "Turbo C runtime"),
    (b"Borland C++", "Borland C++ runtime"),
    (b"MS Run-Time Library", "Microsoft C runtime"),
    (b"WATCOM", "Watcom runtime"),
    (b"PKLITE", "PKLITE packed"),
    (b"LZ91", "LZEXE 0.91 packed"),
    (b"LZ09", "LZEXE 0.90 packed"),
    (b"diet", "DIET"),
    (b"MASI", "MASI sound library"),
]


def classify(b):
    if len(b) < 0x1c or b[:2] not in (b"MZ", b"ZM"):
        return "", ""
    cblp, cp, crlc, hdr = struct.unpack_from("<4H", b, 2)
    img = (cp - 1) * 512 + (cblp or 512) if cp else 0
    fmt = "MZ"
    lfarlc = struct.unpack_from("<H", b, 0x18)[0]
    if lfarlc >= 0x40 and len(b) > 0x40:
        ne = struct.unpack_from("<I", b, 0x3c)[0]
        if ne + 2 <= len(b) and b[ne:ne + 2] in (b"NE", b"LE", b"LX", b"PE"):
            fmt = "MZ+" + b[ne:ne + 2].decode()
    extra = f"mzimage={img} relocs={crlc} hdrparas={hdr} trailing={len(b) - img}"
    hints = sorted({h for s, h in HINTS if s in b})
    return fmt, extra + (" | " + ", ".join(hints) if hints else "")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("dirs", nargs="+")
    ap.add_argument("--csv")
    ap.add_argument("--exe-only", action="store_true")
    a = ap.parse_args()
    rows = []
    for d in a.dirs:
        for root, _, files in os.walk(d):
            for fn in sorted(files):
                p = os.path.join(root, fn)
                b = open(p, "rb").read()
                fmt, extra = classify(b)
                if a.exe_only and not fmt:
                    continue
                mt = datetime.datetime.fromtimestamp(os.path.getmtime(p)).strftime("%Y-%m-%d %H:%M:%S")
                rows.append((os.path.relpath(p).replace("\\", "/"), len(b), mt,
                             hashlib.sha256(b).hexdigest(), fmt, extra))
    for r in rows:
        print(f"{r[0]:60s} {r[1]:9d} {r[2]} {r[3][:16]} {r[4]:6s} {r[5]}")
    groups = collections.defaultdict(list)
    for r in rows:
        groups[r[3]].append(r[0])
    dups = {h: v for h, v in groups.items() if len(v) > 1}
    if dups:
        print("\nidentical content:")
        for h, v in dups.items():
            print(f"  {h[:16]}: {', '.join(v)}")
    if a.csv:
        with open(a.csv, "w", newline="") as f:
            f.write("path,size,mtime,sha256,format,notes\n")
            for r in rows:
                f.write(",".join([r[0], str(r[1]), r[2], r[3], r[4], '"' + r[5].replace('"', "'") + '"']) + "\n")


if __name__ == "__main__":
    main()
