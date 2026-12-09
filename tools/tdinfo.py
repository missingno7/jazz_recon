#!/usr/bin/env python3
"""tdinfo.py - dump a Turbo Debugger (TDInfo, magic 0x52FB) symbol table
appended to a real-mode MZ executable.

Usage:
    python tools/tdinfo.py FILE.EXE [--procs] [--csv OUT.csv]

Layout follows the tdinfo-parser project's construct definitions
(header, symbols, modules, source files, line numbers, scopes, segments,
correlations, types, members, then the name pool at end of file).
--procs lists only global/local symbols whose type is FUNCTION, with
segment:offset, and the length of their scope when known.
"""
import argparse
import csv
import struct
import sys

SYMCLASS = ['STATIC', 'ABSOLUTE', 'AUTO', 'PASCAL_VAR', 'REGISTER', 'CONSTANT', 'TYPEDEF', 'STRUCT']
TYPE_FUNCTION = 35


def parse(path):
    b = open(path, 'rb').read()
    last, pages = struct.unpack_from('<HH', b, 2)
    off = pages * 512 - ((512 - last) if last else 0)
    if struct.unpack_from('<H', b, off)[0] != 0x52FB:
        raise SystemExit('no TDInfo header at 0x%x' % off)
    h = struct.unpack_from('<HBBIHHHHHHHHHHHH', b, off)
    (_, minor, major, pool, nnames, ntypes, nmembers, nsyms, nglobals, nmods,
     nlocals, nscopes, nlines, nsrc, nsegs, ncorr) = h
    ext = struct.unpack_from('<H', b, off + 0x2E)[0]
    p = off + 0x30 + ext
    syms = []
    for i in range(nsyms):
        idx, typ, o, seg, bits = struct.unpack_from('<HHHHB', b, p)
        syms.append(dict(name_idx=idx, type=typ, off=o, seg=seg, cls=SYMCLASS[bits & 7]))
        p += 9
    mods = []
    for i in range(nmods):
        mods.append(struct.unpack_from('<H', b, p)[0]); p += 16
    p += nsrc * 6 + nlines * 4
    scopes = []
    for i in range(nscopes):
        scopes.append(dict(zip(('sym_idx', 'sym_cnt', 'parent', 'func', 'off', 'len'),
                               struct.unpack_from('<6H', b, p)))); p += 12
    segs = []
    for i in range(nsegs):
        segs.append(dict(zip(('module', 'seg', 'off', 'len', 'scope_idx', 'scope_cnt'),
                             struct.unpack_from('<6H', b, p)))); p += 16
    p += ncorr * 8
    types = []
    for i in range(ntypes):
        tid, name, size, ct, mt = struct.unpack_from('<BHHBH', b, p)
        types.append(dict(id=tid, name=name, size=size)); p += 8
    pool_bytes = b[len(b) - pool:]
    names = pool_bytes.split(b'\0')[:nnames]
    name = lambda i: names[i - 1].decode('ascii', 'replace') if 0 < i <= len(names) else ''
    for s in syms:
        s['name'] = name(s['name_idx'])
        t = types[s['type'] - 1] if 0 < s['type'] <= len(types) else None
        s['type_id'] = t['id'] if t else None
    funclen = {}
    for sc in scopes:
        if sc['func']:
            funclen[sc['func']] = sc['len']
    for i, s in enumerate(syms, 1):
        s['len'] = funclen.get(i)
    return dict(version=f'{major}.{minor}', header_off=off, symbols=syms, modules=[name(m) for m in mods],
                segments=segs, nglobals=nglobals)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('exe')
    ap.add_argument('--procs', action='store_true')
    ap.add_argument('--csv')
    a = ap.parse_args()
    t = parse(a.exe)
    rows = [s for s in t['symbols'] if not a.procs or s['type_id'] == TYPE_FUNCTION]
    print(f"TDInfo {t['version']} at 0x{t['header_off']:x}; modules {t['modules']}; "
          f"{len(t['symbols'])} symbols ({t['nglobals']} global)", file=sys.stderr)
    for s in rows:
        ln = '' if s['len'] is None else f" len={s['len']}"
        print(f"{s['seg']:04x}:{s['off']:04x} {s['cls']:10s} type={s['type_id']} {s['name']}{ln}")
    if a.csv:
        with open(a.csv, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=['name', 'seg', 'off', 'cls', 'type_id', 'len'])
            w.writeheader()
            for s in rows:
                w.writerow({k: s[k] for k in w.fieldnames})


if __name__ == '__main__':
    main()
