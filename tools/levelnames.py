#!/usr/bin/env python3
"""levelnames.py - extract the designer-written name blocks embedded in JJ1 level files.

Level files carry name tables written by the original level editor: event names,
animation names, level-block names, sound-sample names, music file, bullet
("attack") names. These are primary (ORIG-tier) vocabulary for the knowledge base.

Block walk (from the OpenJazz loader, S15; verified here by the RLE size prefixes):
  @39: 8 RLE blocks [grid, transparency, masks, paths, event set, EVENT NAMES,
       anim set, ANIM NAMES]; then 16 x string[8] LEVEL-BLOCK NAMES + 9 bytes;
       32 x u16 sample rates + 32 x string[8] SOUND NAMES; string[12] MUSIC;
       remaining raw bytes up to 598 after the anim-name block; RLE player anims;
       4 bytes misc anims; RLE bullet set; RLE BULLET NAMES (32 x string[20]).
RLE: u16 block size, then codes: 1xxxxxxx repeat next byte n times; 0xxxxxxx (n>0)
copy n bytes; 00 = one literal byte and end.

Usage: python tools/levelnames.py FILE... [--csv OUT]
"""
import argparse
import csv
import glob
import os
import struct


def rle_block(b, o):
    size = struct.unpack_from('<H', b, o)[0]
    p, end, out = o + 2, o + 2 + size, bytearray()
    while p < end:
        c = b[p]
        p += 1
        n = c & 0x7F
        if c & 0x80:
            out += bytes([b[p]]) * n
            p += 1
        elif n:
            out += b[p:p + n]
            p += n
        else:
            out.append(b[p])
            break
    return bytes(out), end


def pstrings(buf, rec):
    out = []
    for i in range(len(buf) // rec):
        r = buf[i * rec:(i + 1) * rec]
        n = r[0]
        s = r[1:1 + n].decode('cp437', 'replace').rstrip('\0')
        out.append(s)
    return out


def walk(path):
    b = open(path, 'rb').read()
    o = 39
    blocks = []
    for _ in range(8):
        data, o = rle_block(b, o)
        blocks.append(data)
    res = {}
    res['event'] = pstrings(blocks[5], 16)
    ev = blocks[4]
    res['_event_rec'] = [ev[i * 32:(i + 1) * 32] for i in range(len(ev) // 32)]
    res['anim'] = pstrings(blocks[7], 16)
    after_anim_names = o
    res['levelblock'] = pstrings(b[o:o + 16 * 9], 9)
    o += 16 * 9 + 9
    o += 32 * 2
    res['sound'] = pstrings(b[o:o + 32 * 9], 9)
    o += 32 * 9
    res['music'] = pstrings(b[o:o + 13], 13)
    o = after_anim_names + 598
    _, o = rle_block(b, o)          # player anims
    o += 4                          # misc anims
    _, o = rle_block(b, o)          # bullet set
    data, o = rle_block(b, o)       # bullet names
    res['bullet'] = pstrings(data, 21)
    return res


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('files', nargs='+')
    ap.add_argument('--csv')
    a = ap.parse_args()
    rows = []
    files = []
    for f in a.files:
        files += glob.glob(f) or [f]
    for f in files:
        try:
            r = walk(f)
        except Exception as e:  # noqa: BLE001
            print(f'{f}: not parsed ({e.__class__.__name__}: {e})')
            continue
        n = 0
        recs = r.pop('_event_rec')
        for kind, names in r.items():
            for i, s in enumerate(names):
                if s.strip():
                    row = dict(file=f.replace(os.sep, '/'), table=kind, index=i, name=s, movement='', modifier='')
                    if kind == 'event' and i < len(recs) and len(recs[i]) == 32:
                        row['movement'], row['modifier'] = recs[i][4], recs[i][10]
                    rows.append(row)
                    n += 1
        print(f'{f}: {n} names')
    if a.csv:
        with open(a.csv, 'w', newline='', encoding='utf-8') as fh:
            w = csv.DictWriter(fh, fieldnames=['file', 'table', 'index', 'name', 'movement', 'modifier'])
            w.writeheader()
            w.writerows(rows)


if __name__ == '__main__':
    main()
