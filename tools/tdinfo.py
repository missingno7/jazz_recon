#!/usr/bin/env python3
"""tdinfo.py - dump a Turbo Debugger (TDInfo, magic 0x52FB) symbol table
appended to a real-mode MZ executable.

Usage:
    python tools/tdinfo.py FILE.EXE [--procs] [--csv OUT.csv] [--lines]

Layout follows the tdinfo-parser project's construct definitions
(header, symbols, modules, source files, line numbers, scopes, segments,
correlations, types, members, then the name pool at end of file).
--procs lists only global/local symbols whose type is FUNCTION, with
segment:offset, and the length of their scope when known.
--lines prints the line-number table per source file and code segment with the instructions each source line
produced: one instruction per line = BASM (`assembler` procedure), several = Pascal; a whole `asm` statement on
one line shows as several instructions on one line (docs/notes/source_forms.md).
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
    srcs = [struct.unpack_from('<HI', b, p + 6 * i) for i in range(nsrc)]
    p += nsrc * 6
    lines = [struct.unpack_from('<HH', b, p + 4 * i) for i in range(nlines)]
    p += nlines * 4
    scopes = []
    for i in range(nscopes):
        scopes.append(dict(zip(('sym_idx', 'sym_cnt', 'parent', 'func', 'off', 'len'),
                               struct.unpack_from('<6H', b, p)))); p += 12
    segs = []
    for i in range(nsegs):
        segs.append(dict(zip(('module', 'seg', 'off', 'len', 'scope_idx', 'scope_cnt', 'corr_idx', 'corr_cnt'),
                             struct.unpack_from('<8H', b, p)))); p += 16
    corr = [dict(zip(('seg_idx', 'file_idx', 'line_idx', 'line_cnt'), struct.unpack_from('<4H', b, p + 8 * i)))
            for i in range(ncorr)]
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
    files = [name(f[0]) for f in srcs]
    linetab = []
    for c in corr:
        sg = segs[c['seg_idx'] - 1]
        for ln, o in lines[c['line_idx'] - 1:c['line_idx'] - 1 + c['line_cnt']]:
            linetab.append(dict(file=files[c['file_idx'] - 1], seg=sg['seg'], off=o, line=ln))
    return dict(version=f'{major}.{minor}', header_off=off, symbols=syms, modules=[name(m) for m in mods],
                segments=segs, nglobals=nglobals, files=files, lines=linetab, image=b)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('exe')
    ap.add_argument('--procs', action='store_true')
    ap.add_argument('--csv')
    ap.add_argument('--lines', action='store_true')
    a = ap.parse_args()
    t = parse(a.exe)
    if a.lines:
        import capstone
        md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
        b = t['image']
        img = b[struct.unpack_from('<H', b, 8)[0] * 16:]
        L = sorted(t['lines'], key=lambda x: (x['seg'], x['off']))
        for i, x in enumerate(L):
            nxt = L[i + 1] if i + 1 < len(L) and L[i + 1]['seg'] == x['seg'] else None
            seglen = next((s['len'] for s in t['segments'] if s['seg'] == x['seg']), 0)
            end = nxt['off'] if nxt else seglen
            base = x['seg'] * 16
            ins = list(md.disasm(img[base + x['off']:base + end], x['off']))
            print(f"{x['file']}:{x['line']:<5} {x['seg']:04x}:{x['off']:04x} {len(ins):2} | "
                  + '; '.join(f'{j.mnemonic} {j.op_str}'.strip() for j in ins)[:120])
        return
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
