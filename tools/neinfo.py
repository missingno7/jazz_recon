#!/usr/bin/env python3
"""neinfo.py - inspect a 16-bit NE (Borland Pascal 7 / RTM) executable.

Usage:
    python tools/neinfo.py EXE [--json OUT.json] [--relocs] [--dump-segs DIR]

Prints the MZ stub summary, the NE header, segment table, module references,
imported names, resident/non-resident names, the entry table, per-segment
relocation summaries and any data outside the declared file layout
(overlay / trailing / padding). Read-only; never modifies the input.
"""
import argparse
import hashlib
import json
import os
import struct
import sys
from collections import Counter

RELOC_SRC = {0: "LOBYTE", 2: "SEGMENT", 3: "FAR_ADDR", 5: "OFFSET", 11: "PTR48", 13: "OFFSET32"}
RELOC_TGT = {0: "INTERNALREF", 1: "IMPORTORDINAL", 2: "IMPORTNAME", 3: "OSFIXUP"}


def u16(b, o):
    return struct.unpack_from("<H", b, o)[0]


def u32(b, o):
    return struct.unpack_from("<I", b, o)[0]


def pstr(b, o):
    n = b[o]
    return b[o + 1:o + 1 + n].decode("latin-1"), o + 1 + n


def parse_names(b, o, end=None):
    out = []
    while True:
        if end is not None and o >= end:
            break
        n = b[o]
        if n == 0:
            break
        s = b[o + 1:o + 1 + n].decode("latin-1")
        ordv = u16(b, o + 1 + n)
        out.append((s, ordv))
        o += 3 + n
    return out


def parse(path):
    b = open(path, "rb").read()
    r = {"file": os.path.basename(path), "size": len(b), "sha256": hashlib.sha256(b).hexdigest()}
    if b[:2] != b"MZ":
        raise SystemExit("not an MZ file")
    cblp, cp, crlc, cparhdr = struct.unpack_from("<4H", b, 2)
    mz_img = (cp - 1) * 512 + (cblp or 512)
    ip, cs = u16(b, 0x14), u16(b, 0x16)
    r["mz"] = {"image_size": mz_img, "header_paras": cparhdr, "relocs": crlc,
               "cs_ip": f"{cs:04x}:{ip:04x}", "ss_sp": f"{u16(b,0x0e):04x}:{u16(b,0x10):04x}",
               "minalloc": u16(b, 0x0a), "maxalloc": u16(b, 0x0c), "lfarlc": u16(b, 0x18)}
    ne = u32(b, 0x3c)
    r["ne_offset"] = ne
    if b[ne:ne + 2] != b"NE":
        raise SystemExit("no NE header")
    h = {}
    (h["linker_ver"], h["linker_rev"], et_off, et_len, h["crc"], flags, autodata, heap, stack,
     ipv, csv, spv, ssv, nseg, nmod, nrn_len, st_off, rt_off, rn_off, mr_off, in_off, nrn_off,
     nmov, align, nres, h["exetype"], h["flags2"], h["gangload_off"], h["gangload_len"],
     h["min_swap"], h["exp_winver"]) = struct.unpack_from("<BBHHIHHHHHHHHHHHHHHHHIHHHBBHHHH", b, ne + 2)
    h.update(dict(entry_table_off=et_off, entry_table_len=et_len, flags=f"{flags:#06x}",
                  autodata_seg=autodata, heap=heap, stack=stack, cs_ip=f"{csv}:{ipv:04x}",
                  ss_sp=f"{ssv}:{spv:04x}", nsegs=nseg, nmodrefs=nmod, nonres_len=nrn_len,
                  seg_table=st_off, res_table=rt_off, resname_table=rn_off, modref_table=mr_off,
                  impname_table=in_off, nonres_table_abs=nrn_off, movable_entries=nmov,
                  align_shift=align, resource_segs=nres))
    r["ne"] = h
    sh = 1 << align
    segs = []
    for i in range(nseg):
        o = ne + st_off + 8 * i
        sec, ln, fl, mn = struct.unpack_from("<4H", b, o)
        foff = sec * sh
        size = ln or (0x10000 if sec else 0)
        mem = mn or 0x10000
        seg = {"n": i + 1, "file_off": foff, "file_len": size if sec else 0, "mem": mem,
               "flags": f"{fl:#06x}", "type": "DATA" if fl & 1 else "CODE",
               "has_relocs": bool(fl & 0x100), "relocs": []}
        if fl & 0x100 and sec:
            ro = foff + size
            cnt = u16(b, ro)
            seg["reloc_off"] = ro
            for k in range(cnt):
                src, flg, off, a, c = struct.unpack_from("<BBHHH", b, ro + 2 + 8 * k)
                seg["relocs"].append({"src": RELOC_SRC.get(src, src), "tgt": RELOC_TGT.get(flg & 3, flg),
                                      "additive": bool(flg & 4), "off": off, "a": a, "b": c})
            seg["reloc_end"] = ro + 2 + 8 * cnt
        segs.append(seg)
    r["segments"] = segs
    mods = []
    for i in range(nmod):
        mo = u16(b, ne + mr_off + 2 * i)
        mods.append(pstr(b, ne + in_off + mo)[0])
    r["modules"] = mods
    r["resident_names"] = parse_names(b, ne + rn_off)
    r["nonresident_names"] = parse_names(b, nrn_off, nrn_off + nrn_len) if nrn_len else []
    # entry table
    entries, o, ordv = [], ne + et_off, 1
    end = o + et_len
    while o < end:
        cnt, ind = b[o], b[o + 1]
        o += 2
        if cnt == 0:
            break
        for _ in range(cnt):
            if ind == 0:
                pass
            elif ind == 0xFF:
                f, _int3f, sg, off = struct.unpack_from("<BHBH", b, o)
                entries.append({"ord": ordv, "seg": sg, "off": off, "flags": f, "movable": True})
                o += 6
            else:
                f, off = struct.unpack_from("<BH", b, o)
                entries.append({"ord": ordv, "seg": ind, "off": off, "flags": f, "movable": False})
                o += 3
            ordv += 1
    r["entries"] = entries
    # imported names referenced by relocations
    imps = Counter()
    for s in segs:
        for rl in s["relocs"]:
            if rl["tgt"] == "IMPORTORDINAL":
                imps[(mods[rl["a"] - 1], f"@{rl['b']}")] += 1
            elif rl["tgt"] == "IMPORTNAME":
                imps[(mods[rl["a"] - 1], pstr(b, ne + in_off + rl["b"])[0])] += 1
    r["imports"] = [{"module": m, "name": n, "fixups": c} for (m, n), c in sorted(imps.items())]
    # layout coverage
    spans = [(0, ne + max(et_off + et_len, nmod and in_off or 0, rn_off), "mz+ne-headers")]
    for s in segs:
        if s["file_len"]:
            spans.append((s["file_off"], s["file_off"] + s["file_len"], f"seg{s['n']}"))
            if s["has_relocs"]:
                spans.append((s["reloc_off"], s["reloc_end"], f"seg{s['n']}-relocs"))
    if nrn_len:
        spans.append((nrn_off, nrn_off + nrn_len, "nonres-names"))
    spans.sort()
    gaps, pos = [], 0
    for a, z, name in spans:
        if a > pos:
            gaps.append({"start": pos, "end": a, "len": a - pos,
                         "nonzero": sum(1 for x in b[pos:a] if x)})
        pos = max(pos, z)
    if pos < len(b):
        gaps.append({"start": pos, "end": len(b), "len": len(b) - pos,
                     "nonzero": sum(1 for x in b[pos:] if x), "trailing": True})
    r["layout_end"] = pos
    r["gaps"] = gaps
    return b, r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("exe")
    ap.add_argument("--json")
    ap.add_argument("--relocs", action="store_true", help="list every relocation")
    ap.add_argument("--dump-segs", help="write raw segment bytes to DIR/segNN.bin")
    a = ap.parse_args()
    b, r = parse(a.exe)
    h = r["ne"]
    print(f"{r['file']}  size={r['size']}  sha256={r['sha256']}")
    print(f"MZ stub: image={r['mz']['image_size']} hdr_paras={r['mz']['header_paras']} relocs={r['mz']['relocs']} "
          f"cs:ip={r['mz']['cs_ip']}  NE@{r['ne_offset']:#x}")
    print(f"NE: linker {h['linker_ver']}.{h['linker_rev']} flags={h['flags']} exetype={h['exetype']} flags2={h['flags2']:#x} "
          f"autodata={h['autodata_seg']} heap={h['heap']:#x} stack={h['stack']:#x} cs:ip={h['cs_ip']} ss:sp={h['ss_sp']} "
          f"segs={h['nsegs']} modrefs={h['nmodrefs']} align={h['align_shift']} winver={h['exp_winver']:#x} crc={h['crc']:#x}")
    print(f"modules: {r['modules']}")
    print(f"resident names: {r['resident_names']}")
    print(f"nonresident names: {r['nonresident_names']}")
    print(f"entries: {len(r['entries'])} {r['entries'][:8]}{' ...' if len(r['entries'])>8 else ''}")
    print("seg  type  fileoff   filelen  memsize  flags   relocs  (by kind)")
    for s in r["segments"]:
        kinds = Counter(f"{x['src']}/{x['tgt']}" for x in s["relocs"])
        print(f"{s['n']:3d}  {s['type']}  {s['file_off']:#08x}  {s['file_len']:6d}  {s['mem']:6d}  {s['flags']}  "
              f"{len(s['relocs']):5d}  {dict(kinds)}")
    tot = sum(len(s["relocs"]) for s in r["segments"])
    print(f"total relocations: {tot}; code bytes: {sum(s['file_len'] for s in r['segments'] if s['type']=='CODE')}; "
          f"data bytes(file): {sum(s['file_len'] for s in r['segments'] if s['type']=='DATA')}")
    print("imports:")
    for i in r["imports"]:
        print(f"   {i['module']}.{i['name']}  x{i['fixups']}")
    print(f"layout end: {r['layout_end']} of {r['size']}")
    for g in r["gaps"]:
        print(f"   gap {g['start']:#x}-{g['end']:#x} len={g['len']} nonzero={g['nonzero']}{' TRAILING' if g.get('trailing') else ''}")
    if a.relocs:
        for s in r["segments"]:
            for x in s["relocs"]:
                print(f"seg{s['n']}+{x['off']:04x} {x['src']} {x['tgt']}{'+' if x['additive'] else ''} {x['a']}:{x['b']:04x}")
    if a.dump_segs:
        os.makedirs(a.dump_segs, exist_ok=True)
        for s in r["segments"]:
            open(os.path.join(a.dump_segs, f"seg{s['n']:02d}.bin"), "wb").write(
                b[s["file_off"]:s["file_off"] + s["file_len"]])
    if a.json:
        with open(a.json, "w") as f:
            json.dump(r, f, indent=1)


if __name__ == "__main__":
    main()
