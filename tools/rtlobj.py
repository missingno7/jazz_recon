#!/usr/bin/env python3
"""rtlobj.py - place Borland RTL objects in a linked NE segment exactly, and name every label.

Input: a directory of TASM outputs (X.OBJ + X.LST) assembled from the BP 7.01 RTL sources with the
makefile's options (tasm -t -w- -z -e, plus -d_DPMI_ for the .OBP objects).  For each object the CODE
segment image is read from the OMF LEDATA records and every fixup location is masked; the image is
then searched in the target segment.  A hit with all unmasked bytes equal is an exact placement, so
every label of the listing (public or local, code or data in CODE) gets its exact address.

Usage:
  python -P tools/rtlobj.py ASMDIR SEG [--objs A,B,...] [--csv OUT]
"""
import argparse
import csv
import os
import re
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
from neinfo import parse as ne_parse  # noqa: E402
from segmatch import seg_bytes_and_mask  # noqa: E402

JAZZ = 'assets/dos_v1.3_hh94/JAZZ.EXE'
LOCSIZE = {0: 1, 1: 2, 2: 2, 3: 4, 4: 1, 5: 2, 9: 2, 11: 6, 13: 4}


def idx(d, p):
    if d[p] & 0x80:
        return ((d[p] & 0x7F) << 8) | d[p + 1], p + 2
    return d[p], p + 1


def omf_code(path, segname='CODE'):
    """(image bytearray, mask bytearray) of the named segment of an OMF object."""
    b = open(path, 'rb').read()
    p, lnames, segs = 0, [None], [None]
    img, mask = bytearray(), bytearray()
    last = None          # (segindex, offset) of the preceding LEDATA
    while p < len(b):
        t, n = b[p], struct.unpack_from('<H', b, p + 1)[0]
        d = b[p + 3:p + 3 + n - 1]
        p += 3 + n
        if t == 0x96:
            q = 0
            while q < len(d):
                ln = d[q]
                lnames.append(d[q + 1:q + 1 + ln].decode('latin-1'))
                q += 1 + ln
        elif t in (0x98, 0x99):
            attr = d[0]
            q = 1 + (3 if (attr >> 5) == 0 else 0)
            q += 2 if t == 0x98 else 4
            ni, q = idx(d, q)
            segs.append(lnames[ni])
        elif t in (0xA0, 0xA1):
            si, q = idx(d, 0)
            off = struct.unpack_from('<H' if t == 0xA0 else '<I', d, q)[0]
            q += 2 if t == 0xA0 else 4
            data = d[q:]
            last = (si, off)
            if segs[si] == segname:
                end = off + len(data)
                if len(img) < end:
                    img.extend(b'\0' * (end - len(img)))
                    mask.extend(b'\0' * (end - len(mask)))
                img[off:end] = data
                for i in range(off, end):
                    mask[i] = 1
        elif t == 0xA2:
            raise SystemExit(f'{path}: LIDATA not supported')
        elif t in (0x9C, 0x9D):
            q = 0
            while q < len(d):
                h = d[q]
                if not h & 0x80:           # THREAD subrecord
                    method = (h >> 2) & 7
                    q += 1
                    if not (h & 0x40 and method >= 4):
                        _, q = idx(d, q) if method < 3 else (0, q + 2) if method == 3 else (0, q)
                    continue
                loc = (h >> 2) & 0x0F
                off = ((h & 3) << 8) | d[q + 1]
                fd = d[q + 2]
                q += 3
                fthread, fmeth = fd & 0x80, (fd >> 4) & 7
                tthread, pbit, tmeth = fd & 0x08, fd & 0x04, fd & 3
                if not fthread and fmeth < 4:
                    if fmeth == 3:
                        q += 2
                    else:
                        _, q = idx(d, q)
                if not tthread:
                    if tmeth == 3:
                        q += 2
                    else:
                        _, q = idx(d, q)
                if not pbit:
                    q += 2
                if last and segs[last[0]] == segname:
                    a = last[1] + off
                    for i in range(a, a + LOCSIZE.get(loc, 2)):
                        if i < len(mask):
                            mask[i] = 0
    return img, mask


LST_LINE = re.compile(r'^\s*\d+\s+([0-9A-F]{4})\s+(.*)$')


def lst_labels(path, segname='CODE'):
    """[(offset, label)] for labels inside the named segment of a TASM listing."""
    out, cur = [], None
    for raw in open(path, encoding='latin-1'):
        line = raw.rstrip('\n').replace('\x0c', '')
        m = LST_LINE.match(line)
        if not m:
            continue
        off, rest = int(m.group(1), 16), m.group(2)
        src = rest.split('\t')
        text = ' '.join(x for x in src if x).strip()
        sm = re.search(r'\b(\w+)\s+SEGMENT\b', text, re.I)
        if sm:
            cur = sm.group(1).upper()
            continue
        if re.search(r'\bENDS\b', text, re.I) and not re.search(r'\bSTRUC\b', text, re.I):
            cur = None
            continue
        if cur != segname:
            continue
        # strip the generated-code column: hex byte groups such as "80 3E 0000e 02" or "66|"
        body = re.sub(r'^(?:[0-9A-F]{2,8}[a-z]?\|?\s+|\(\s*[0-9A-F]+\)\s+)+', '', text)
        for lm in re.finditer(r'(?:^|\s)([A-Za-z_?$][\w?$@]*)\s*:(?!\w)', body):
            name = lm.group(1)
            if name.upper() in ('CS', 'DS', 'ES', 'SS', 'FS', 'GS'):
                continue
            out.append((off, name))
            break
        else:
            dm = re.match(r'^([A-Za-z_?$][\w?$@]*)\s+(?:LABEL|PROC|DB|DW|DD|DQ|DT)\b', body, re.I)
            if dm:
                out.append((off, dm.group(1)))
    seen, res = set(), []
    for o, n in out:
        if n not in seen:
            seen.add(n)
            res.append((o, n))
    return res


def find(seg, img, mask, start=0):
    hits = []
    n = len(img)
    if n == 0:
        return hits
    first = next((i for i in range(n) if mask[i]), None)
    for s in range(start, len(seg) - n + 1):
        if first is not None and seg[s + first] != img[first]:
            continue
        if all(not mask[i] or seg[s + i] == img[i] for i in range(n)):
            hits.append(s)
    return hits


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('asmdir')
    ap.add_argument('seg', type=int)
    ap.add_argument('--objs', help='comma-separated object basenames in link order')
    ap.add_argument('--csv')
    a = ap.parse_args()
    b, r = ne_parse(JAZZ)
    seg, _ = seg_bytes_and_mask(b, r, a.seg)
    if a.objs:
        objs = a.objs.split(',')
    else:
        objs = [os.path.splitext(x)[0] for x in open(os.path.join(a.asmdir, 'order.txt')).read().split()]
    rows, cursor = [], 0
    seen = set()
    for o in objs:
        if o in seen:
            continue
        seen.add(o)
        objp = os.path.join(a.asmdir, o + '.OBJ')
        if not os.path.exists(objp):
            continue
        img, mask = omf_code(objp)
        if not img:
            continue
        hits = find(seg, img, mask, 0)
        if not hits:
            print(f'{o:6s} {len(img):5d} B  not linked')
            continue
        after = [h for h in hits if h >= cursor]
        s = after[0] if after else hits[0]
        cursor = s + len(img)
        unm = len(img) - sum(mask)
        print(f'{o:6s} {len(img):5d} B  at {a.seg}:{s:04X}-{s + len(img) - 1:04X}  hits={len(hits)} masked={unm}')
        for off, name in lst_labels(os.path.join(a.asmdir, o + '.LST')):
            rows.append(dict(module=o, label=name, loc=f'{a.seg}:{s + off:04X}', objoff=f'{off:04X}',
                             exact='yes' if len(hits) == 1 else f'{len(hits)} hits'))
    if a.csv:
        with open(a.csv, 'w', newline='', encoding='utf-8') as fh:
            w = csv.DictWriter(fh, fieldnames=['module', 'label', 'loc', 'objoff', 'exact'])
            w.writeheader()
            w.writerows(rows)
        print(len(rows), 'labels ->', a.csv)


if __name__ == '__main__':
    main()
