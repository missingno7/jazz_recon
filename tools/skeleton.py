"""Per-unit SKELETON harness: matched routines from src/, size-exact harness-only stubs for the rest.

    python tools/skeleton.py probes/skeleton/u2.json [--src src/MENUS.PAS] [--out build/skel/u2] [--info]
    python tools/skeleton.py merge probes/skeleton/u2.json src/MENUS.PAS --delta D.json.. --slice S/MENUS.PAS.. [--write]

Every routine of the unit (research/data/routines.csv: start, entry, end) keeps its oracle offset:
  * a routine whose block is in the unit source (top-level `procedure|function NAME` at column 0 after
    `implementation`, nested routines indented inside it) is compiled from that text;
  * every other routine becomes a generated stub with the same name and declaration (spec `decl`, else
    `procedure P<seg>_<entry>(A1..An: Word)` from the oracle `ret n`, minus the static link of a nested
    routine), whose BASM body `call`s the routine's oracle near callees (smart-link retention mirrors the
    oracle call graph) and is padded with `db 90h` so that the next routine starts at its oracle offset.
    Stub sizes (measured, docs: REPORT.md): parameterless non-nested `assembler` = body + ret (min 1);
    `assembler` with parameters or static link = 55 89 E5 + body + C9 C2 nn nn (7); a parent of nested
    stubs is Pascal `begin asm .. end end` (5 without parameters, 7 with); the init block 5.
  * a literal pool before a stub's entry is absorbed by the previous stub, or (previous routine is
    matched source) emitted as a parameterless filler procedure HPool_<entry> called by the stub.
  * unit data owned by the unit (spec `data`) is declared in the generated interface at the oracle offsets
    (gaps as Byte / array of Byte, alignment-safe under $A+) and anchored by the harness.
After the build every stub is verified byte for byte at its oracle entry (frame, callee displacements,
filler), which also proves each callee's entry offset; matched routines are proven by the proof script.
Nothing generated goes to src/: stubs exist only in the generated copy under build/.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
if str(ROOT / 'tools') not in sys.path:
    sys.path.append(str(ROOT / 'tools'))
import oracle as orc  # noqa: E402

FILL = 0x90
HDR = re.compile(r'^(procedure|function)\s+([A-Za-z_]\w*)', re.I)


@dataclass
class R:
    start: int
    entry: int
    end: int            # inclusive
    far: bool
    retn: int = 0
    nested: bool = False
    parent: 'R | None' = None
    children: list = field(default_factory=list)
    callees: list = field(default_factory=list)   # oracle near-call targets (entries), first-use order
    name: str = ''
    decl: str = ''
    kind: str = 'proc'  # proc | func | init
    result: int = 0     # function result size (1: Boolean/Byte/Char, 2: Word/Integer)
    src: bool = False


def number(x):
    return int(x, 0) if isinstance(x, str) else int(x)


def analyse(spec, o=None):
    """Routines of the unit with ret n, near callees and nesting, from routines.csv + oracle bytes."""
    import capstone
    o = o or orc.load()
    seg, unit = number(spec['seg']), spec['unit_id']
    rows = [r for r in csv.DictReader(open(ROOT / 'research/data/routines.csv', encoding='utf-8'))
            if int(r['seg']) == seg and r['unit_id'] == unit]
    data = bytes(o.segments[seg - 1].data)
    rs = [R(int(r['start'], 16), int(r['entry'], 16), int(r['end'], 16), r['near_far'] == 'far') for r in rows]
    rs.sort(key=lambda r: r.start)
    by_entry = {r.entry: r for r in rs}
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    sites = {}   # callee entry -> [(caller, push-prefix kind)]
    for r in rs:
        e = r.end
        if data[e] in (0xC3, 0xCB):
            r.retn = 0
        elif data[e - 2] in (0xC2, 0xCA):
            r.retn = int.from_bytes(data[e - 1:e + 1], 'little')
        else:
            raise ValueError(f'{seg}:{r.entry:04X}: extent does not end with ret')
        for ins in md.disasm(data[r.entry:e + 1], r.entry):
            if ins.bytes[0] == 0xE8 and ins.size == 3:
                t = (ins.address + 3 + int.from_bytes(ins.bytes[1:], 'little')) & 0xFFFF
                if t not in by_entry:
                    raise ValueError(f'near call {seg}:{ins.address:04X} -> {t:04X} is not a routine entry')
                if t not in r.callees:
                    r.callees.append(t)
                a = ins.address
                kind = ('bp' if data[a - 1] == 0x55 else
                        'link' if data[a - 3:a] == b'\xff\x76\x04' else 'other')
                sites.setdefault(t, []).append((r, kind))
    # nesting: a call site pushing BP right before the call passes the static link (Pascal never pushes BP
    # as a value), so the caller is the parent. `push [bp+4]` alone is ambiguous (a Word parameter passed
    # on), so other nested routines are found structurally: nested routines precede their parent
    # contiguously, so every routine between a parent's first child and the parent is nested in it.
    for t, ss in sites.items():
        par = next((c for c, k in ss if k == 'bp'), None)
        if par is not None:
            by_entry[t].nested, by_entry[t].parent = True, par
    changed = True
    while changed:
        changed = False
        for p in rs:
            kids = [r for r in rs if r.parent is p]
            if not kids:
                continue
            lo = min(k.start for k in kids)
            for r in rs:
                if lo <= r.start < p.start and r.parent is None:
                    r.nested, r.parent, changed = True, p, True
                elif lo <= r.start < p.start and r.parent is not p:
                    # nested deeper: its parent must itself lie in p's span
                    q = r.parent
                    if not (lo <= q.start < p.start or q is p):
                        raise ValueError(f'{r.entry:04X}: nesting conflict ({q.entry:04X} vs {p.entry:04X})')
    for r in rs:
        if r.parent:
            r.parent.children.append(r)
    for r in rs:     # nested routine precedes its parent (BP-ORDER)
        if r.parent and not r.start < r.parent.entry:
            raise ValueError(f'nested {r.entry:04X} after its parent {r.parent.entry:04X}')
    return rs, by_entry, data


def default_decl(r, seg):
    n = r.retn - (2 if r.nested else 0)
    head = 'function' if r.kind == 'func' else 'procedure'
    args = ', '.join(f'A{i + 1}' for i in range(n // 2))
    return f"{head} {r.name}" + (f"({args}: Word)" if args else '') + (': Word' if r.kind == 'func' else '')


def split_source(text):
    """Unit text -> (interface part, implementation head, [(name, block)], tail). Top-level routine
    blocks start at column 0 after `implementation`; `forward;` declarations stay in the head."""
    lines = text.splitlines()
    impl = next(i for i, x in enumerate(lines) if re.match(r'^implementation\b', x, re.I))
    iface, rest = lines[:impl + 1], lines[impl + 1:]
    head, blocks = [], []
    cur = None
    # the init block: the last column-0 `begin` with no column-0 `end;` between it and the final `end.`
    stop = max(i for i, x in enumerate(rest) if re.match(r'^end\.', x, re.I))
    for j in range(stop - 1, -1, -1):
        if re.match(r'^end\s*;', rest[j], re.I) or HDR.match(rest[j]):
            break
        if re.match(r'^begin\b', rest[j], re.I):
            stop = j
            break
    tail = rest[stop:]
    for i, x in enumerate(rest[:stop]):
        m = HDR.match(x)
        if cur is None and not blocks and (not m or re.search(r'\bforward\s*;', x, re.I)):
            head.append(x)
            continue
        if m and not re.search(r'\bforward\s*;', x, re.I):
            cur = [m.group(2), [x]]
            blocks.append(cur)
            continue
        cur[1].append(x)
    return iface, head, [(n, '\n'.join(b)) for n, b in blocks], tail


def dbs(n):
    out = []
    while n > 0:
        k = min(n, 24)
        out.append('  db ' + ','.join(['90h'] * k))
        n -= k
    return out


def generate(spec, src_text, o=None):
    seg = number(spec['seg'])
    rs, by_entry, data = analyse(spec, o)
    over = spec.get('routines', {})
    unit_end = number(spec['end'])          # inclusive end of the unit's code
    for r in rs:
        ov = over.get(f'{seg}:{r.entry:04X}', {})
        r.kind = ov.get('kind', 'proc')
        r.result = int(ov.get('result', 0))
        if r.kind == 'func' and r.result not in (1, 2):
            raise ValueError(f'{seg}:{r.entry:04X}: function stubs need result size 1 or 2')
        r.name = ov.get('name') or f'P{seg}_{r.entry:04X}'
        r.decl = ov.get('decl') or default_decl(r, seg)
    init = by_entry[number(spec['init'])]
    init.kind = 'init'
    iface, head, blocks, tail = split_source(src_text)
    srcnames = {n.upper(): b for n, b in blocks}
    def top(r):
        return top(r.parent) if r.parent else r
    for r in rs:
        r.src = r.name.upper() in srcnames or (r is init and bool(tail) and tail[0].lower().startswith('begin'))
        if r.parent and not r.src:      # nested: declared inside its top-level ancestor's source block
            b = srcnames.get(top(r).name.upper())
            r.src = bool(b and re.search(rf'^\s+(procedure|function)\s+{r.name}\b', b, re.I | re.M))
    for r in rs:     # a matched routine carries its nested routines in its own text
        if r.parent and r.src != r.parent.src:
            raise ValueError(f'{r.name}: nested routines are matched together with their parent {r.parent.name}')
    order = [r for r in rs]          # code order (all levels)
    idx = {id(r): i for i, r in enumerate(order)}
    # byte budget of each stub
    size, hpool = {}, {}
    for i, r in enumerate(order):
        if r.src:
            continue
        nxt = order[i + 1] if i + 1 < len(order) else None
        stop = unit_end + 1 if nxt is None else (nxt.entry if not nxt.src else nxt.start)
        size[id(r)] = stop - r.entry
        prev = order[i - 1] if i else None
        if r.start < r.entry and (prev is None or prev.src):
            hpool[id(r)] = r.entry - r.start
    expect = {}   # entry -> expected bytes of the stub
    stubs = []

    def visible(caller, callee):
        if callee.parent is None:
            return True
        return callee.parent is caller or callee.parent is caller.parent

    def stub_text(r, ind):
        name = r.name
        calls = [by_entry[t] for t in r.callees if visible(r, by_entry[t])]
        if id(r) in hpool:
            calls = [None] + calls
        pascal = bool(r.children) or r.kind == 'init'
        res = r.result if (pascal and r.kind == 'func') else 0   # Pascal function: enter 2,0 + result load
        if res:
            over_ = 4 + 3 + 1 + (1 if r.retn == 0 else 3)
        elif pascal:
            over_ = 5 if (r.retn == 0) else 7
        else:
            over_ = 1 if (r.retn == 0 and not r.nested) else 7
        budget = size[id(r)] - over_
        keep = []
        for c in calls:
            if budget - 3 * (len(keep) + 1) >= 0:
                keep.append(c)
        fill = budget - 3 * len(keep)
        if fill < 0:
            raise ValueError(f'{name}: {size[id(r)]} bytes cannot hold a stub')
        body = [f'  call {("HPool_%04X" % r.entry) if c is None else c.name}' for c in keep] + dbs(fill)
        # expected bytes
        b = bytearray()
        framed = pascal or over_ == 7
        if res:
            b += b'\xc8\x02\x00\x00'
        elif framed:
            b += b'\x55\x89\xe5'
        pos = r.entry + len(b)
        for c in keep:
            tgt = (r.entry - hpool[id(r)]) if c is None else c.entry
            b += b'\xe8' + ((tgt - (pos + 3)) & 0xFFFF).to_bytes(2, 'little')
            pos += 3
        b += bytes([FILL]) * fill
        if res:
            b += b'\x8a\x46\xff' if res == 1 else b'\x8b\x46\xfe'
        if framed:
            b += b'\xc9'
        far = r.far
        if r.retn:
            b += (b'\xca' if far else b'\xc2') + r.retn.to_bytes(2, 'little')
        else:
            b += b'\xcb' if far else b'\xc3'
        assert len(b) == size[id(r)], (name, len(b), size[id(r)])
        expect[r.entry] = bytes(b)
        stubs.append(r)
        out = []
        if id(r) in hpool:
            n = hpool[id(r)]
            out += [f'{ind}procedure HPool_{r.entry:04X}; assembler;', f'{ind}asm', *[ind + x for x in dbs(n - 1)], f'{ind}end;']
            expect[r.entry - n] = bytes([FILL]) * (n - 1) + b'\xc3'
        if r.kind == 'init':
            return out + ['begin', '  asm', *body, '  end', 'end.']
        decl = r.decl.rstrip(';') + ';'
        if pascal:
            out += [ind + decl]
            later = [s for i, s in enumerate(r.children)        # called by an earlier sibling: forward
                     if any(s.entry in c.callees for c in r.children[:i])]
            for s in later:
                out.append(ind + '  ' + s.decl.rstrip(';') + '; forward;')
            for c in r.children:
                out += scope_text(c, ind + '  ')
            out += [f'{ind}begin', f'{ind}  asm', *[ind + x for x in body], f'{ind}  end', f'{ind}end;']
        else:
            out += [ind + decl + ' assembler;', f'{ind}asm', *[ind + x for x in body], f'{ind}end;']
        return out

    def scope_text(r, ind):
        if r.src:
            return [srcnames[r.name.upper()]]
        return stub_text(r, ind)

    # forward declarations: top-level routines called from code placed before them
    fwd = []
    srchead = '\n'.join(head).upper()
    for r in order:
        if r.parent or r.kind == 'init' or r.far:
            continue
        callers = [c for c in order if r.entry in c.callees]
        if any(idx[id(c)] < idx[id(r)] for c in callers) and not re.search(
                rf'\b{r.name.upper()}\b[^;]*;[^;]*\bFORWARD\b', srchead):
            if r.src:
                raise ValueError(f'{r.name} is called before its body: declare it forward in the source')
            fwd.append(r.decl.rstrip(';') + '; forward;')
    body = []
    for r in order:
        if r.parent is None and r.kind != 'init':
            body += scope_text(r, '')
    # interface: spec types and unit data, before the first interface routine
    ins = next((i for i, x in enumerate(iface) if HDR.match(x) or re.match(r'^implementation\b', x, re.I)))
    iface = iface[:ins] + spec.get('types', []) + data_decls(spec.get('data', [])) + iface[ins:]
    if init.src:
        tail_text = tail
    else:
        tail_text = stub_text(init, '')
    text = '\n'.join(iface + head + fwd + body + tail_text) + '\n'
    report = dict(routines=len(rs), stubs=len(stubs), source=[r.name for r in rs if r.src and r is not init],
                  init_source=init.src,
                  hpool={f'{seg}:{r.entry:04X}': hpool[id(r)] for r in rs if id(r) in hpool},
                  nested={r.name: r.parent.name for r in rs if r.parent})
    return text, expect, rs, report


def data_decls(items):
    """Unit data at oracle offsets; gaps alignment-safe under $A+ (odd gap: Byte, even: array of Byte)."""
    out = []
    for storage in ('const', 'var'):
        xs = sorted((x for x in items if x['storage'] == storage), key=lambda x: number(x['offset']))
        if not xs:
            continue
        out.append(storage)
        pos = number(xs[0]['offset'])
        for x in xs:
            off = number(x['offset'])
            gap = off - pos
            if gap < 0:
                raise ValueError('overlapping unit data')
            parts = []
            if gap and pos % 2:
                parts.append(1); gap -= 1
            if gap >= 2:
                parts.append(gap - gap % 2); gap %= 2
            if gap:
                parts.append(1)
            p = pos
            for n in parts:
                t = 'Byte' if n == 1 else f'array[1..{n}] of Byte'
                out.append(f'  HG_{p:04X}: {t}' + (' = ' + ('0' if n == 1 else '(' + ','.join(['0'] * n) + ')') if storage == 'const' else '') + ';')
                p += n
            init = f" = {x.get('value', '0')}" if storage == 'const' else ''
            out.append(f"  {x['name']}: {x['type']}{init};")
            pos = off + number(x['size'])
    return out


def build(spec, src_text, out, extra=(), harness_mod=None):
    """Generate the unit, build it with tools/harness.py at its oracle placement, verify every stub.
    `extra`: more source/object paths (e.g. an assembled {$L} object). Returns (Harness, report)."""
    if harness_mod is None:
        import harness as harness_mod
    seg = number(spec['seg'])
    text, expect, rs, rep = generate(spec, src_text)
    out = Path(out).resolve()
    (out / 'unit').mkdir(parents=True, exist_ok=True)
    gen = out / 'unit' / (spec['unit'].upper() + '.PAS')
    gen.write_text(text, encoding='latin-1')
    h = dict(spec['harness'])
    h['unit'] = spec['unit']
    h['sources'] = [str(gen)] + [str(ROOT / x) for x in h.get('sources', [])] + [str(x) for x in extra]
    first = min(r.start for r in rs)
    h['placement'] = dict(seg=seg, start=hex(first), attributes=spec.get('attributes', 'discardable'))
    h['data'] = [dict(x, unit=spec['unit']) for x in spec.get('data', [])] + list(h.get('data', []))
    far = [r for r in rs if r.far and r.kind != 'init']
    h['retain'] = list(h.get('retain', [])) + [f"{spec['unit']}.{r.name}" for r in far]
    res = harness_mod.build_harness(h, out=out / 'harness')
    bad = []
    built = bytes(res.exe.segments[res.seg - 1].data)
    for e, b in sorted(expect.items()):
        if built[e:e + len(b)] != b:
            bad.append(f'{seg}:{e:04X}')
    mods, _ = harness_mod.mapfile(res.map)
    m = next(m for m in mods if m['name'].upper() == spec['unit'].upper() and m['kind'] == 'CODE')
    rep['module'] = dict(seg=m['seg'], start=f"{m['start']:04X}", length=m['length'],
                         oracle_length=number(spec['end']) + 1 - first)
    rep['stubs_verified'] = len(expect) - len(bad)
    rep['stubs_failed'] = bad
    rep['exe'] = str(res.path)
    rep['ok'] = not bad and m['length'] == rep['module']['oracle_length']
    (out / 'skeleton.json').write_text(json.dumps(rep, indent=1))
    return res, rep


def merge_main(argv):
    """python tools/skeleton.py merge SPEC SRC --delta D.json... --slice S/MENUS.PAS... [--write]
    Integrator step: merge slice deltas into SPEC and slice sources into SRC (both rewritten with --write)."""
    ap = argparse.ArgumentParser(prog='skeleton.py merge')
    ap.add_argument('spec')
    ap.add_argument('src')
    ap.add_argument('--delta', nargs='*', default=[])
    ap.add_argument('--slice', nargs='*', default=[])
    ap.add_argument('--write', action='store_true')
    a = ap.parse_args(argv)
    texts = [Path(a.src).read_text(encoding='latin-1')] + [Path(s).read_text(encoding='latin-1') for s in a.slice]
    deltas = [json.loads(Path(d).read_text(encoding='utf-8')) for d in a.delta]
    # the routines each slice defines (delta i belongs to slice i when both lists are given in the same order)
    owned = [{n.upper() for n, _ in split_source(t)[2]} for t in texts[1:]] if len(a.slice) == len(a.delta) else None
    if owned:
        for d, own in zip(deltas, owned):
            d['_owned'] = own
    spec = merge_spec(json.loads(Path(a.spec).read_text(encoding='utf-8')), *deltas)
    text = merge_sources(spec, texts)
    generate(spec, text)          # every block must map to a routine and nesting must be consistent
    if a.write:
        Path(a.spec).write_text(json.dumps(spec, indent=1) + '\n', encoding='utf-8')
        Path(a.src).write_text(text, encoding='latin-1')
    print(json.dumps(dict(routines=sorted(spec.get('routines', {})), source_bytes=len(text)), indent=1))


def main():
    if len(sys.argv) > 1 and sys.argv[1] == 'merge':
        return merge_main(sys.argv[2:])
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('spec')
    ap.add_argument('--src')
    ap.add_argument('--info', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args()
    spec = json.loads(Path(a.spec).read_text(encoding='utf-8'))
    src = Path(a.src or ROOT / spec['source']).read_text(encoding='latin-1')
    text, expect, rs, rep = generate(spec, src)
    if a.info:
        for r in rs:
            print(f"{r.start:04X} {r.entry:04X} {r.end:04X} ret{r.retn:<3} {'far' if r.far else 'near'} "
                  f"{'nested<' + r.parent.name if r.parent else '':16} {'SRC' if r.src else 'stub'} {r.decl}")
    if a.out:
        _, rep = build(spec, src, ROOT / a.out)
        rep = {k: v for k, v in rep.items() if k not in ('nested',)}
    print(json.dumps(rep, indent=1))


def merge_spec(base, *deltas):
    """Integrator merge of slice deltas into the unit's skeleton spec: `routines` by address (a conflicting
    override is an error), lists of rows (data, harness data/stubs/bind/statements) by identity, without
    duplicates. Order of `ds_order` and `sources` stays the base's (the base lists every owner unit)."""
    out = json.loads(json.dumps(base))

    def key(x):
        if isinstance(x, dict) and 'routines' in x:          # a harness stub unit: one per owner
            return (x['unit'], 'stub')
        if isinstance(x, dict):
            return (x.get('unit'), x.get('name') or x.get('public') or json.dumps(x, sort_keys=True))
        return x

    def merge_list(dst, src_, where):
        have = {key(x): x for x in dst}
        for x in src_:
            k = key(x)
            if k in have:
                if have[k] != x:
                    if k[1:] == ('stub',):
                        merge_list(have[k].setdefault('routines', []), x['routines'], where + '/' + x['unit'])
                        for f in ('uses', 'types'):
                            merge_list(have[k].setdefault(f, []), x.get(f, []), where + '/' + f)
                        continue
                    if (where in ('data', 'bind') or where.startswith('harness.')) and where != 'harness.stubs':
                        # slices briefed at different times describe the same foreign row differently: the
                        # base (merged earlier) wins; the proof run after the merge checks it
                        print(f'skeleton merge: KEEP {where} row {k} (slice: {json.dumps(x)[:120]})', file=sys.stderr)
                        continue
                    raise ValueError(f'conflicting {where} row {k}')
                continue
            dst.append(x)
            have[k] = x

    owner = {}                                  # address -> the override from the slice that defines the routine
    for d in deltas:
        for addr, ov in d.get('routines', {}).items():
            if (ov.get('name') or '').upper() in d.get('_owned', ()):
                owner[addr] = ov
    for d in deltas:
        for addr, ov in d.get('routines', {}).items():
            if addr in owner:
                out.setdefault('routines', {})[addr] = owner[addr]
                continue
            cur = out.setdefault('routines', {}).get(addr)
            if cur is not None and cur != ov:
                # a stub declaration made by another slice yields to the owning slice's named routine
                if 'name' in cur and 'name' not in ov:
                    continue
                if not ('name' in ov and 'name' not in cur):
                    raise ValueError(f'conflicting routine override {addr}: {cur} vs {ov}')
            out['routines'][addr] = ov
        merge_list(out.setdefault('data', []), d.get('data', []), 'data')
        merge_list(out.setdefault('bind', []), d.get('bind', []), 'bind')
        merge_list(out.setdefault('objects', []), d.get('objects', []), 'objects')
        merge_types(out, d.get('types') or [])
        for k, v in d.get('harness', {}).items():
            if k in ('ds_order', 'sources') and isinstance(v, list):
                merge_ordered(out['harness'].setdefault(k, []), v)
            else:
                merge_list(out['harness'].setdefault(k, []), v, 'harness.' + k)
    # a unit built from its real source (a later slice switched it over) is no longer stubbed
    real = {Path(x).stem.upper() for x in out['harness'].get('sources', [])}
    out['harness']['stubs'] = [x for x in out['harness'].get('stubs', []) if x['unit'].upper() not in real]
    return out


def merge_types(out, lines):
    """Union of `types` line lists by type name (a block starts at `Name =`; a leading `type` line is kept once)."""
    if not lines:
        return
    cur = out.setdefault('types', [])
    names = set(re.findall(r'(?m)^\s*(\w+)\s*=', '\n'.join(cur)))
    blocks, blk = [], None
    for l in lines:
        m = re.match(r'\s*(\w+)\s*=', l)
        if m:
            blk = [m.group(1), [l]]
            blocks.append(blk)
        elif l.strip().lower() == 'type':
            blk = None
        elif blk is not None:
            blk[1].append(l)
    new = [x for name, ls in blocks if name not in names for x in ls]
    if new:
        if not any(x.strip().lower() == 'type' for x in cur):
            cur.insert(0, 'type')
        cur += new


def merge_ordered(dst, src_):
    """Union of two orders (ds_order, sources): a new item goes right after its nearest predecessor in the slice's
    list that the base already has (System must stay last in ds_order)."""
    for i, x in enumerate(src_):
        if x in dst:
            continue
        prev = next((src_[j] for j in range(i - 1, -1, -1) if src_[j] in dst), None)
        dst.insert(dst.index(prev) + 1 if prev is not None else 0, x)


def switches(text):
    """Single-letter compiler switches of the first `{$A+,B-,...}` directive in TEXT."""
    m = re.search(r'\{\$((?:[A-Z][+-],?)+)\}', text)
    return dict(re.findall(r'([A-Z])([+-])', m.group(1))) if m else {}


def merge_sources(spec, texts):
    """Integrator merge of slice copies of the unit source: interface and implementation head from the first
    text (the implementation `uses` clause becomes the union, first-appearance order), routine blocks from
    every text placed in oracle order (a routine delivered twice must be the same text), init block from the
    text that has one. Returns the merged unit text."""
    seg = number(spec['seg'])
    rs, _, _ = analyse(spec)
    over = spec.get('routines', {})
    order = {}
    for r in rs:
        order[(over.get(f'{seg}:{r.entry:04X}', {}).get('name') or f'P{seg}_{r.entry:04X}').upper()] = r.start
    # a slice names its routines; every text's references to the neutral P<seg>_<entry> names follow
    names = {f'P{seg}_{r.entry:04X}': over.get(f'{seg}:{r.entry:04X}', {}).get('name') for r in rs}
    names = {k: v for k, v in names.items() if v and v != k}
    if names:
        pat = re.compile(r'\b(' + '|'.join(map(re.escape, names)) + r')\b', re.I)
        texts = [pat.sub(lambda m: names[m.group(1).upper()], t) for t in texts]
    parts = [split_source(t) for t in texts]
    iface, head, _, _ = parts[0]
    uses = []
    for _, h, _, _ in parts:
        m = re.search(r'^uses\s+([^;]*);', '\n'.join(h), re.I | re.M)
        for u in (m.group(1).replace('\n', ' ').split(',') if m else []):
            if u.strip() and u.strip().upper() not in (x.upper() for x in uses):
                uses.append(u.strip())
    htext = '\n'.join(head)
    if uses:
        line = 'uses ' + ', '.join(uses) + ';'
        htext = re.sub(r'^uses\s+[^;]*;', line, htext, flags=re.I | re.M) if re.search(r'^uses\b', htext, re.I | re.M) \
            else htext.rstrip('\n') + '\n\n' + line + '\n'
    # other head lines of the slices (forward declarations, consts) join the base head
    have = {l.strip() for l in htext.split('\n')}
    extra = []
    for _, h, _, _ in parts[1:]:
        for l in h:
            t = l.strip()
            if t and t not in have and not re.match(r'(?i)uses\b', t) and not t.startswith('{$') \
                    and not re.match(r'(?i)implementation\b', t):
                extra.append(l)
                have.add(t)
    if extra:
        htext = htext.rstrip('\n') + '\n\n' + '\n'.join(extra) + '\n'
    base_sw = switches('\n'.join(iface))
    base_names = {x.upper() for x, _ in parts[0][2]}
    blocks = {}
    for pi, (ifc, _, bl, _) in enumerate(parts):
        sw = switches('\n'.join(ifc))
        diff = {k: v for k, v in sw.items() if base_sw.get(k) != v}
        for n, b in bl:
            k = n.upper()
            if diff and pi and k not in base_names:
                # the slice was compiled under other unit switches ($I- for unchecked I/O): keep them per routine
                on = '{$' + ','.join(f'{x}{v}' for x, v in sorted(diff.items())) + '}'
                off = '{$' + ','.join(f'{x}{base_sw[x]}' for x in sorted(diff) if x in base_sw) + '}'
                b = on + '\n' + b.rstrip() + ('\n' + off if off != '{$}' else '')
            if k in blocks and blocks[k].rstrip() != b.rstrip():
                if k in base_names and pi:
                    # landed routine: the base text wins over a slice's older copy (the proof shows a needed edit)
                    print(f'skeleton merge: KEEP base text of {n} (a slice holds another copy)', file=sys.stderr)
                    continue
                raise ValueError(f'{n} delivered twice with different text')
            if k not in order:
                raise ValueError(f'{n} is not a routine of the unit (spec name?)')
            blocks[k] = b.rstrip() + '\n'
    tails = [t for _, _, _, t in parts if t and t[0].lower().startswith('begin')]
    if len({'\n'.join(t) for t in tails}) > 1:
        raise ValueError('different init blocks')
    tail = tails[0] if tails else ['end.']
    body = [blocks[k] for k in sorted(blocks, key=order.get)]
    return '\n'.join(iface) + '\n' + htext.rstrip('\n') + '\n\n' + '\n'.join(body) + '\n' + '\n'.join(tail) + '\n'


if __name__ == '__main__':
    main()
