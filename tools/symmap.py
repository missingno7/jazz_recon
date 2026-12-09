"""symmap.py - symbol map of the reconstruction: meaningful names -> addresses in the ORIGINAL JAZZ.EXE.

    python tools/symmap.py --generate [--map JAZZ.MAP] [--out research/data/symmap.json]
    python tools/symmap.py --check [--map JAZZ.MAP]        exit 1 when the checked-in file is stale against src/
    python tools/symmap.py NAME | SEG:OFF | DS:OFF | 'ActorTab[3].ActX' | Unit.Name [--init]
    python tools/symmap.py --validate [-v]                 cross-checks of the facts against the executable
    python tools/symmap.py --signature                     the DGROUP signature (see docs)

Inputs: src/ (types, variables, routines, constants; tools/kbsrc_pas.py and tools/kbsrc_model.py), the link map of
the full build (build/full/bpc/JAZZ.MAP; the build is identical to the original in every NE segment, so its data and
code publics are the addresses of the original), config/ledger (proven code ranges), kb/symbols.csv (the few
routines the ledger lists twice and code-segment data), src/*.ASM (code-segment data labels) and the original
JAZZ.EXE (routine entry points behind literal pools, frame sizes, relocation targets).  The generated file keeps
the map's publics, so --check needs no map and no build (about one second).

Addresses are SEG:OFF with SEG the NE segment number (1..10 code, 11 = DGROUP, 12 = stack) and OFF the offset inside
the segment (the data segment offset for globals).  Selector values differ in every run (docs/engine/symmap.md).

Frame offsets follow the Borland Pascal 7 convention (verified with --validate): bp+4 (near) / bp+6 (far) is the last
parameter, the first parameter is highest, a nested routine has the static link between them; locals are allocated
downwards in declaration order, every object over one byte word-aligned; the compiler's temporaries (for-loop limits,
with-pointers, string temporaries) lie below the declared locals inside `frame` bytes.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'ne.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import kbsrc_pas as P  # noqa: E402
import kbsrc_model as KM  # noqa: E402
from kbsrc_model import MapInfo, Model  # noqa: E402

DEFAULT_OUT = ROOT / 'research' / 'data' / 'symmap.json'
ORACLE_EXE = ROOT / 'assets' / 'dos_v1.3_hh94' / 'JAZZ.EXE'
ORACLE_SHA = '928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078'
FORMAT = 1


# --------------------------------------------------------------------------- parser extension: routine locals
class _Parser(P.Parser):
    """kbsrc_pas.Parser that also keeps the local variables of every routine (Routine.locals)."""

    def routine(self, nested_in):
        self._stk = getattr(self, '_stk', [])
        self._stk.append(len(self.u.routines))
        try:
            return super().routine(nested_in)
        finally:
            self._stk.pop()

    def local_vars(self):
        r = self.u.routines[self._stk[-1]]
        if not hasattr(r, 'locals'):
            r.locals = []
        while self.cur.kind == 'id' and not self.cur.is_(*P.KEYWORDS) and self.peek().is_(',', ':'):
            names = [self.ident()]
            while self.accept(','):
                names.append(self.ident())
            self.expect(':')
            t = self.type_expr()
            ab = False
            if self.accept('absolute'):
                ab = True
                self.skip_init()
            self.expect(';')
            for n in names:
                r.locals.append((n, t, ab))


def _parse_file(path):
    with open(path, encoding='latin-1') as f:
        return _Parser(f.read(), str(path)).parse()


P.parse_file = _parse_file


# --------------------------------------------------------------------------- raw map section
def read_map(path):
    """MAP -> raw dict: modules (code/data/stack), code publics, data publics (everything the linker lists)."""
    M = MapInfo(path)
    mods = [[m['seg'], m['start'], m['length'], m['name'], m['kind']] for m in M.modules]
    ds = M.data_seg
    code = sorted([s, o, n] for s, o, n in M.publics if s != ds)
    data = sorted([o, n] for s, o, n in M.publics if s == ds)
    return {'modules': mods, 'code_publics': code, 'data_publics': data, 'data_seg': ds, 'data_len': M.data_len}


def fake_map(raw):
    """MapInfo-compatible object rebuilt from the raw section (so --check needs no link map)."""
    M = MapInfo.__new__(MapInfo)
    M.modules = [dict(seg=a, start=b, length=c, name=d, kind=e) for a, b, c, d, e in raw['modules']]
    M.publics = [(s, o, n) for s, o, n in raw['code_publics']] + [(raw['data_seg'], o, n) for o, n in raw['data_publics']]
    M.lines = {}
    M.data_seg = raw['data_seg']
    M.data_len = raw['data_len']
    return M


# --------------------------------------------------------------------------- types
class Desc:
    """Type descriptors (JSON): 'Byte' builtin, 'Unit.Name' named type, or a dict; sizes always explicit."""

    def __init__(self, world):
        self.w = world

    def named(self, name, unit):
        if '.' in name:
            return name
        u, t = self.w.find_type(name, unit)
        if t is not None:
            return f'{u.name}.{t[0]}'
        return name

    def bounds(self, ast, unit):
        try:
            return list(self.w.ord_bounds(ast, unit))
        except P.Unresolved:
            return None

    def describe(self, ast, unit, depth=0):
        k = ast[0]
        w = self.w
        if k == 'ident':
            return self.named(ast[1], unit)
        if k == 'range':
            b = self.bounds(ast, unit)
            return {'range': b if b else w.type_text(ast)}
        if k == 'enum':
            return {'enum': list(ast[1])}
        if k == 'array':
            idx = []
            for ix in ast[1]:
                b = self.bounds(ix, unit)
                idx.append(b if b else [0, 0])
            return {'array': idx, 'of': self.describe(ast[2], unit), 'esize': w.size_of(ast[2], unit)}
        if k == 'openarray':
            return {'openarray': self.describe(ast[1], unit)}
        if k == 'string':
            n = ast[1]
            return {'string': int(w.eval(n, unit)) if isinstance(n, tuple) else n}
        if k == 'set':
            return {'set': self.describe(ast[1], unit)}
        if k == 'ptr':
            return {'ptr': self.describe(ast[1], unit)}
        if k == 'file':
            return {'file': self.describe(ast[1], unit) if ast[1] else None}
        if k == 'proc':
            ps = [[p.name, p.mode, w.type_text(p.type) if p.type else ''] for p in ast[2]]
            d = {'proc': ast[1], 'params': ps}
            if ast[3]:
                d['result'] = w.type_text(ast[3])
            return d
        if k == 'record':
            return self.record(ast, unit)
        return {'other': w.type_text(ast)}

    def record(self, ast, unit):
        """Record -> {'size', 'fields': [[name, off, size, type, arm]], 'variant': {...}}; arm index only for variants."""
        w = self.w
        fields, off = [], 0
        for n, t, _l in ast[1]:
            s = w.size_of(t, unit)
            fields.append([n, off, s, self.describe(t, unit), None])
            off += s or 0
        out = {}
        if ast[2]:
            tag, ttype, arms = ast[2]
            if tag:
                s = w.size_of(ttype, unit)
                fields.append([tag, off, s, self.describe(ttype, unit), None])
                off += s or 0
            best, sizes = 0, []
            for i, (f2, v2) in enumerate(arms):
                sub = self.record(('record', f2, v2), unit)
                for n, o, s, t, a in sub['fields']:
                    fields.append([n, off + o, s, t, i if a is None else [i, a]])
                sizes.append(sub['size'])
                best = max(best, sub['size'])
            out['variant'] = {'tag': tag, 'tag_type': self.describe(ttype, unit), 'at': off, 'arms': sizes}
            off += best
        out['record'] = True
        out['size'] = off
        out['fields'] = fields
        return out


def type_defs(model, desc):
    out = []
    for u in model.units:
        for ln, (n, ast, line, ifc) in sorted(u.types.items(), key=lambda kv: kv[1][2]):
            d = desc.describe(ast, u.name)
            e = {'name': f'{u.name}.{n}', 'size': model.world.size_of(ast, u.name), 'iface': bool(ifc)}
            if isinstance(d, dict) and d.get('record'):
                e['def'] = {'record': d['fields'], **({'variant': d['variant']} if 'variant' in d else {})}
                if e['size'] != d['size']:
                    e['size'] = d['size']          # named variant tag occupies storage; the layout engine omits it
            else:
                e['def'] = d
            out.append(e)
    return out


# --------------------------------------------------------------------------- frames
def param_size(p, unit, w):
    """Bytes a parameter occupies in the pushed argument list (Pascal convention)."""
    if p.type is None:
        return 4                                      # untyped var/const parameter
    if p.mode == 'var':
        return 4
    try:
        r, _ = w.resolve(p.type, unit)
        s = w._size(p.type, unit)
    except P.Unresolved:
        return None
    if r[0] == 'openarray':
        return 6
    if r[0] == 'string' or (r[0] == 'builtin' and r[1] == 'string'):
        return 4                                      # strings go by reference (value strings are copied by the callee)
    if r[0] in ('record', 'array', 'set') and (s > 4 or s == 3):
        return 4
    return s + (s & 1)


def bp_accesses(data, entry, end):
    """[(disp, width, indexed)] of the negative bp-relative operands of the code at entry..end (capstone, 16-bit)."""
    try:
        import capstone
    except ImportError:
        return None
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    md.detail = True
    out = []
    for ins in md.disasm(data[entry:end], entry):
        for op in ins.operands:
            if op.type == capstone.x86.X86_OP_MEM and op.mem.base == capstone.x86.X86_REG_BP                     and op.mem.segment in (0, capstone.x86.X86_REG_SS):
                d = op.mem.disp
                if d > 0x7FFF:
                    d -= 0x10000
                if d < 0:
                    out.append((d, 1 if ins.mnemonic == 'lea' else op.size, op.mem.index != 0))
    return out


def frame_misfit(locs, acc):
    """Accesses that fall in no declared local and not in the temporaries area below the locals."""
    low = max([-(l[2]) for l in locs], default=0)
    bad = 0
    for d, w, ix in acc:
        if any(l[2] <= d < l[2] + l[3] and (ix or d + w <= l[2] + l[3]) for l in locs):
            continue
        if -d > low:
            continue
        bad += 1
    return bad


def result_slot(rf, srctext, parents):
    """True when a nested routine assigns the function result (then the result variable is the first frame local)."""
    if not srctext or (rf.unit, rf.name) not in parents:
        return False
    lines = srctext[rf.r.line - 1:rf.r.body_line - 1]
    return any(re.search(r'\b' + re.escape(rf.name) + r'\s*:=', ln.split('//')[0]) for ln in lines)


def result_hidden(rf, w):
    """Functions returning a string, record or array receive a hidden far pointer as first (highest) argument."""
    if not rf.result:
        return False
    try:
        r, _ = w.resolve(rf.r.result, rf.unit)
    except P.Unresolved:
        return False
    if r[0] in ('string',) or (r[0] == 'builtin' and r[1] == 'string'):
        return True
    return r[0] in ('record', 'array') and w.size_of(rf.r.result, rf.unit) not in (1, 2, 4)


def build_frame(rf, w, far, slot=False):
    """Parameter and local offsets of a Pascal routine (see module docstring)."""
    r = rf.r
    base = 6 if far else 4
    if rf.nested_in:
        base += 2                                     # static link
    sizes = [param_size(p, rf.unit, w) for p in r.params]
    out = {}
    if all(s is not None for s in sizes):
        off, ps = base, []
        for p, s in reversed(list(zip(r.params, sizes))):
            ps.append([p.name, p.mode, w.type_text(p.type) if p.type else '', off, s])
            off += s
        ps.reverse()
        out['params'] = ps
        if result_hidden(rf, w):
            out['result_ptr'] = off
    loc = getattr(r, 'locals', [])
    ls, tot, ok = [], 0, True
    if slot:
        rs = w.size_of(r.result, rf.unit) or 2
        tot = rs + (rs & 1)                          # the function result variable lives in the frame (first local)
        out['result_slot'] = -tot
    for n, t, ab in loc:
        if ab:
            continue
        s = w.size_of(t, rf.unit)
        if s is None:
            ok = False
            break
        tot += s
        if s > 1 and tot & 1:
            tot += 1
        ls.append([n, w.type_text(t), -tot, s])
    out['locals'] = ls
    out['locals_complete'] = ok
    out['locals_size'] = tot if ok else None
    return out


def prologue(data, off):
    """-> (kind, frame_bytes) of the routine entry: enter / push bp ('bp') / none."""
    b = data[off:off + 8]
    if len(b) >= 4 and b[0] == 0xC8:
        return 'enter', b[1] | b[2] << 8
    if b[:3] in (b'\x55\x89\xE5', b'\x55\x8B\xEC'):
        if b[3:5] == b'\x83\xEC':
            return 'bp', b[5]
        if b[3:5] == b'\x81\xEC':
            return 'bp', b[5] | b[6] << 8
        return 'bp', 0
    return '', None


def is_prologue(d, q):
    return d[q] == 0xC8 or d[q:q + 3] in (b'\x55\x89\xE5', b'\x55\x8B\xEC') or d[q:q + 3] == b'\x50\x53\x51'


# --------------------------------------------------------------------------- KB
def load_kb_symbols():
    p = ROOT / 'kb' / 'symbols.csv'
    rows = []
    if p.exists():
        with open(p, encoding='utf-8', newline='') as f:
            rows = list(csv.DictReader(f))
    return rows


def parse_loc(loc):
    m = re.fullmatch(r'(\d+):([0-9A-Fa-f]+)', loc)
    return (int(m.group(1)), int(m.group(2), 16)) if m else None


# --------------------------------------------------------------------------- ASM data labels
def count_items(operands):
    """Bytes of the operand list of one db/dw/dd directive (strings and ??date/??time counted)."""
    n, parts = 0, []
    cur, q = '', None
    for ch in operands:
        if q:
            cur += ch
            if ch == q:
                q = None
        elif ch in '"\'':
            q = ch
            cur += ch
        elif ch == ',':
            parts.append(cur)
            cur = ''
        else:
            cur += ch
    parts.append(cur)
    return [x.strip() for x in parts if x.strip()]


def asm_items(kind, operands):
    size = {'db': 1, 'dw': 2, 'dd': 4}[kind]
    n = 0
    for it in count_items(operands):
        if it[0] in '"\'':
            n += len(it) - 2
        elif it.startswith('??'):
            n += 8
        elif it.lower().startswith('dup') or 'dup' in it.lower():
            n += size                                 # not used in this source
        else:
            n += size
    return n


def asm_data_labels(path):
    """-> [(name, kind, size, comment, followed_by_proc)] data labels (not inside a proc) in source order."""
    out, inproc = [], False
    last = None
    for line in Path(path).read_text('latin-1').splitlines():
        s = line.split(';')[0].rstrip() if ';' in line else line.rstrip()
        cm = line.split(';', 1)[1].strip() if ';' in line else ''
        t = s.strip()
        if re.match(r'(?i)proc\s', t):
            inproc = True
        elif re.match(r'(?i)endp\s', t):
            inproc = False
        if inproc:
            continue
        m = re.match(r'(\w+)\s+(db|dw|dd)\s+(.*)$', t, re.I)
        if m and not t.lower().startswith(('public', 'extrn')):
            last = [m.group(1), m.group(2).lower(), asm_items(m.group(2).lower(), m.group(3)), cm]
            out.append(last)
            continue
        m = re.match(r'(db|dw|dd)\s+(.*)$', t, re.I) if line[:1] in ' \t' else None
        if m and last is not None:
            last[2] += asm_items(m.group(1).lower(), m.group(2))
    return out


# --------------------------------------------------------------------------- generation
def group_of(name):
    m = re.match(r'([a-z]+|[A-Z][a-z]+)(?=[A-Z0-9_])', name)
    return m.group(1) if m else ''


def table_body(rf, text_lines):
    """True when an assembler routine consists only of db/dw/dd lines; returns the byte count (else None)."""
    r = rf.r
    if not r or 'assembler' not in r.directives or r.params or not r.has_body:
        return None
    n = 0
    i = r.body_line                                   # 1-based line of 'asm'
    if not re.match(r'\s*asm\b', text_lines[i - 1]):
        return None
    j = i
    while j < len(text_lines):
        t = text_lines[j].split('{')[0].strip()
        if re.match(r'end\s*;', t):
            break
        m = re.match(r'(db|dw|dd)\s+(.*)$', t, re.I)
        if not m:
            return None
        ops = [x.strip() for x in count_items(m.group(2))]
        size = {'db': 1, 'dw': 2, 'dd': 4}[m.group(1).lower()]
        for o in ops:
            if o and o[0] == "'":
                n += len(o) - 2
            else:
                n += size
        j += 1
    return n or None


def build(srcdir, raw, exe_path=ORACLE_EXE, ledger_dir=None):
    ledger_dir = ledger_dir or str(ROOT / 'config' / 'ledger')
    m = Model(str(srcdir), None, ledger_dir)
    m.map = fake_map(raw)
    m._bind_map()
    w = m.world
    desc = Desc(w)
    kb = load_kb_symbols()
    exe = None
    if Path(exe_path).exists():
        from ne import NE
        exe = NE.load(str(exe_path))
    segdata = {s.num: s.data for s in exe.segments} if exe else {}
    ds = raw['data_seg']
    mods = {mm[3].lower(): mm for mm in raw['modules'] if mm[4] == 'CODE'}

    # ---- units
    units = []
    for u in m.units:
        e = {'name': u.name, 'file': Path(u.path).name, 'program': u.is_program}
        mm = mods.get(u.name.lower())
        if mm:
            e.update(seg=mm[0], start=mm[1], length=mm[2])
        if u.name.lower() in m.inits:
            e['init'] = m.inits[u.name.lower()][1]
        asms = sorted(re.findall(r'\{\$L\s+(\w+)', Path(u.path).read_text('latin-1')))
        if asms:
            e['objects'] = asms
        units.append(e)
    for mm in raw['modules']:
        if mm[4] == 'CODE' and mm[3].lower() not in {u.name.lower() for u in m.units}:
            units.append({'name': mm[3], 'file': None, 'rtl': True, 'seg': mm[0], 'start': mm[1], 'length': mm[2]})
    units.sort(key=lambda e: (e.get('seg', 99), e.get('start', 0), e['name']))

    # ---- segments
    segs = []
    if exe:
        for s in exe.segments:
            e = {'seg': s.num, 'kind': 'data' if s.is_data else 'code', 'file_off': s.file_off, 'file_len': s.file_len,
                 'mem_len': s.min_alloc if s.min_alloc != 0x10000 else 0x10000, 'relocs': len(s.relocs)}
            segs.append(e)
        # stack segment (12) has no file image
    # ---- globals
    gl = []
    for v in sorted(m.vars, key=lambda v: (v.off if v.off is not None else 1 << 20, v.unit, v.line, v.name)):
        e = {'name': v.name, 'unit': v.unit, 'kind': 'const' if v.tc else 'var', 'off': v.off, 'size': v.size,
             'type': v.type_text}
        e['t'] = desc.describe(_vast(m, v), v.unit)
        if v.footprint is not None and v.size is not None and v.footprint != v.size and not v.alias_of:
            e['footprint'] = v.footprint
        if v.private:
            e['private'] = True
        if v.scope:
            e['scope'] = v.scope
        if v.derived:
            e['derived'] = True
        if v.alias_of:
            e['alias_of'] = v.alias_of.name
        gl.append(e)

    # ---- routines
    text_cache = {}
    ledger_by_off = {}
    for nm, lst in m.ledger.items():
        for sg, of, ln in lst:
            ledger_by_off[(sg, of)] = (nm, ln)
    kbproc = {}
    for r in kb:
        if r['kind'] in ('proc', 'func'):
            loc = parse_loc(r['loc'])
            if loc:
                kbproc.setdefault((r['unit'], r['name']), []).append((loc, r))
    asm_by_name = {(rf.unit.lower(), rf.name.lower()): rf for rf in m.routines if rf.kind == 'asm'}
    pas_ext = {}
    for rf in m.routines:
        if rf.kind != 'asm' and rf.r is not None and ('external' in rf.r.directives or not rf.r.has_body) \
                and not rf.nested_in:
            pas_ext.setdefault((rf.unit.lower(), rf.name.lower()), rf)
    routines = []
    pub_by_name = {}
    for s, o, n in raw['code_publics']:
        pub_by_name.setdefault(n.lower(), []).append((s, o))
    for rf in m.routines:
        if rf.kind != 'asm':
            if rf.r is None:
                continue
            if not rf.r.has_body:
                if (rf.unit.lower(), rf.name.lower()) in asm_by_name or 'inline' in rf.r.directives:
                    continue                          # declaration whose body is an assembler object / inline
                if 'external' not in rf.r.directives and 'forward' not in rf.r.directives:
                    continue
                if rf.entry is None:
                    continue
        if rf.kind == 'asm' and rf.entry is None:
            pass
        routines.append(rf)
    # drop the Pascal-side external declaration when the asm fact covers the same name
    seen = {}
    for rf in routines:
        k = (rf.unit, rf.nested_in, rf.name)
        seen.setdefault(k, []).append(rf)
    final = []
    for k, lst in seen.items():
        if len(lst) > 1:
            asm = [x for x in lst if x.kind == 'asm']
            pas = [x for x in lst if x.kind != 'asm']
            if asm and pas:
                a = asm[0]
                p = pas[0]
                if a.entry is None:
                    a.entry, a.how, a.length = p.entry, p.how, p.length
                a.decl = p
                final.append(a)
                continue
            # same-named routines at the same nesting (Menus.FillRect twice, ...): keep all, address from kb
        final.extend(lst)
    routines = final

    # KB / ledger-candidate fallback for routines without address
    for rf in routines:
        if rf.entry is not None:
            continue
        cands = kbproc.get((rf.unit, rf.name), [])
        nested = f'nested in {rf.nested_in}' if rf.nested_in else None
        pick = []
        for loc, r in cands:
            sig = r['signature']
            if nested and nested in sig or (not nested and 'nested in' not in sig):
                pick.append(loc)
        led = m.ledger.get(f'{rf.unit}.{rf.nested_in + "." if rf.nested_in else ""}{rf.name}', [])
        if len(pick) == 1:
            rf.entry = pick[0]
            rf.how = 'kb'
            for sg, of, ln in led:
                if (sg, of) == pick[0]:
                    rf.length = ln
        elif len(led) > 1 and rf.nested_in == '':
            # several equally named routines: order of declaration = order of address
            pass
    # same-named duplicates: assign ledger candidates in source order
    groups = {}
    for rf in routines:
        if rf.how in ('ledger',) or rf.entry is not None:
            continue
    # ---- assemble final routine records
    recs = []
    parents = {(x.unit, x.nested_in) for x in m.routines if x.nested_in}
    _lines = {}

    def srclines(unit):
        if unit not in _lines:
            _lines[unit] = Path(m.byunit[unit.lower()].path).read_text('latin-1').split(chr(10))
        return _lines[unit]
    far_targets = set()
    if exe:
        for s in exe.segments:
            for rl in s.relocs:
                if rl.target_type == 0 and rl.addr_type == 3 and rl.a != 0xFF:
                    far_targets.add((rl.a, rl.b))
    text = {}
    for rf in routines:
        if rf.entry is None:
            continue
        seg, start = rf.entry
        e = {'name': rf.name, 'unit': rf.unit, 'seg': seg, 'start': start}
        if rf.nested_in:
            e['nested_in'] = rf.nested_in
        if rf.kind == 'asm':
            e['kind'] = 'asm'
            dp = getattr(rf, 'decl', None)
        else:
            e['kind'] = rf.kind
            dp = None
        # entry behind literal pool
        entry = start
        d = segdata.get(seg)
        r = rf.r
        pascal_body = (rf.kind != 'asm' and r is not None and r.has_body
                       and not (set(r.directives) - {'far', 'near', 'interrupt'}))
        if pascal_body and d is not None and rf.how in ('ledger', 'kb'):
            q, n = start, 0
            while q < len(d) and not is_prologue(d, q) and n < 2000:
                q += d[q] + 1
                n += 1
            if q < len(d) and is_prologue(d, q):
                entry = q
        elif rf.how == 'public':
            entry = start
        e['entry'] = entry
        if entry != start:
            e['pool'] = entry - start
        e['how'] = rf.how
        e['far'] = bool(rf.far)
        if r is not None and r.directives:
            e['dir'] = [x for x in r.directives if x not in ('far', 'near')]
        if rf.length:
            e['length'] = rf.length
        # frame
        if r is not None and r.has_body and 'interrupt' not in r.directives:
            slot = False
            if r.kind == 'function' and d is not None and 'length' in e:
                acc = bp_accesses(d, entry, start + e['length'])
                prior = result_slot(rf, srclines(rf.unit), parents)
                if acc is not None:
                    f0 = build_frame(rf, w, rf.far, False)
                    f1 = build_frame(rf, w, rf.far, True)
                    b0 = frame_misfit(f0['locals'], acc)
                    b1 = frame_misfit(f1['locals'] + [['result', '', f1['result_slot'], -f1['result_slot']]], acc)
                    slot = b1 < b0 or (b1 == b0 and prior)
                else:
                    slot = prior
            fr = build_frame(rf, w, rf.far, slot)
            if 'params' in fr:
                e['params'] = fr['params']
            if fr.get('result_ptr') is not None:
                e['result_ptr'] = fr['result_ptr']
            if rf.result:
                e['result'] = rf.result
            if 'result_slot' in fr:
                e['result_slot'] = fr['result_slot']
            if fr['locals']:
                e['locals'] = fr['locals']
            if not fr['locals_complete']:
                e['locals_partial'] = True
            if d is not None and 'assembler' not in r.directives:
                pk, fs = prologue(d, entry)
                if pk:
                    e['frame'] = fs
        elif r is not None and ('external' in r.directives or 'inline' in r.directives or not r.has_body):
            fr = build_frame(rf, w, rf.far, slot)
            if 'params' in fr:
                e['params'] = fr['params']
            if rf.result:
                e['result'] = rf.result
        if rf.kind == 'asm':
            args = asm_args(rf, ROOT / 'src')
            if args is not None:
                e['params'] = args
            elif dp is not None and dp.r is not None:
                fr = build_frame(dp, w, rf.far)
                if 'params' in fr:
                    e['params'] = fr['params']
        # code-resident table
        if r is not None:
            ln = text.setdefault(rf.unit, Path(ROOT / 'src' / Path(m.byunit[rf.unit.lower()].path).name).read_text('latin-1').split('\n'))
            tb = table_body(rf, ln)
            if tb:
                e['table'] = tb
        if entry in {x for x in ()}:
            pass
        e['_far_target'] = (seg, entry) in far_targets
        recs.append(e)
    # lengths for routines without a ledger length: up to the next known start in the segment
    starts = {}
    for e in recs:
        starts.setdefault(e['seg'], []).append(e['start'])
    for sgn, lst in starts.items():
        lst.sort()
    cs = cs_data(m, raw, kb, ROOT / 'src')
    for c in cs:
        starts.setdefault(c['seg'], []).append(c['off'])
    for sgn in starts:
        starts[sgn] = sorted(set(starts[sgn]))
    for e in recs:
        if 'length' not in e:
            nxt = [x for x in starts[e['seg']] if x > e['start']]
            lim = None
            mm = [x for x in raw['modules'] if x[0] == e['seg'] and x[4] == 'CODE' and x[1] <= e['start'] < x[1] + x[2]]
            if mm:
                lim = mm[0][1] + mm[0][2]
            end = min(nxt[0] if nxt else lim or 0, lim or 1 << 30)
            if end > e['start']:
                e['length'] = end - e['start']
                e['length_basis'] = 'next-symbol'
    recs.sort(key=lambda e: (e['seg'], e['start'], e.get('nested_in', ''), e['name']))
    for e in recs:
        e.pop('_far_target', None)
    # ---- constants
    consts = []
    for u in m.units:
        names = []
        for n, ast, line in sorted(u.consts.values(), key=lambda c: c[2]) if False else sorted(
                [(c[0], c[1], c[2]) for c in u.consts.values()], key=lambda c: c[2]):
            try:
                val = w.eval(ast, u.name)
            except (P.Unresolved, ZeroDivisionError, KeyError):
                val = None
            text_ = w.type_text(ast)
            names.append((n, val, text_))
        cnt = {}
        for n, val, text_ in names:
            cnt[group_of(n)] = cnt.get(group_of(n), 0) + 1
        for n, val, text_ in names:
            g = group_of(n)
            e = {'name': n, 'unit': u.name, 'value': val}
            if val is None or str(val) != text_:
                e['expr'] = text_
            if g and cnt[g] >= 3:
                e['group'] = g
            consts.append(e)
    enums = []
    for u in m.units:
        for ln, (n, ast, line, ifc) in sorted(u.types.items(), key=lambda kv: kv[1][2]):
            for sub_name, a in _enums_in(n, ast):
                enums.append({'type': f'{u.name}.{sub_name}', 'names': a})
    types = type_defs(m, desc)
    return {
        'units': units, 'segments': segs, 'globals': gl, 'types': types, 'routines': recs,
        'cs_data': cs, 'constants': consts, 'enums': enums, 'signature': signature(m, gl, exe),
        'map': raw,
    }


def _vast(m, v):
    """Type AST of a VarFact (the model keeps only its text): look it up in the parsed unit."""
    u = m.byunit[v.unit.lower()]
    for x in u.vars:
        if x.name == v.name and x.line == v.line and x.typed_const == v.tc and x.scope == v.scope:
            return x.type
    raise KeyError(v.name)


def _enums_in(name, ast):
    out = []
    if ast[0] == 'enum':
        out.append((name, list(ast[1])))
    return out


def asm_args(rf, srcdir):
    """ARG lines of an assembler proc (TASM, large pascal model): [name, '', type, off, size]."""
    f = None
    for fn in Path(srcdir).glob('*.ASM'):
        t = fn.read_text('latin-1')
        if re.search(r'(?im)^\s*proc\s+' + re.escape(rf.name) + r'\b', t):
            f = t
            break
    if f is None:
        return None
    mo = re.search(r'(?im)^\s*proc\s+' + re.escape(rf.name) + r'\b[^\n]*\n(.*?)^\s*endp', f, re.S | re.M)
    if not mo:
        return None
    body = mo.group(1)
    am = re.search(r'(?im)^\s*arg\s+([^\n;]+)', body)
    if not am:
        return []
    items = []
    for part in am.group(1).split(','):
        nm, _, ty = part.strip().partition(':')
        sz = {'dword': 4, 'word': 2, 'byte': 2}.get(ty.strip().lower(), 2)
        items.append((nm.strip(), ty.strip().lower(), sz))
    off = 6 if rf.far else 4
    out = []
    for nm, ty, sz in reversed(items):
        out.append([nm, '', ty, off, sz])
        off += sz
    out.reverse()
    return out


def cs_data(m, raw, kb, srcdir):
    """Data labels inside code segments: assembler objects (db/dw/dd) and Pascal assembler tables."""
    out = []
    kbdata = {}
    for r in kb:
        if r['kind'] in ('data', 'label') and not r['loc'].startswith('DS:') and parse_loc(r['loc']):
            kbdata[(r['unit'], r['name'])] = parse_loc(r['loc'])
    led = m.ledger
    for obj, unit, anchor in (('MASIASM.ASM', 'MASI', None), ('BACKGRND.ASM', 'Backgrnd', None)):
        path = Path(srcdir) / obj
        if not path.exists():
            continue
        labels = asm_data_labels(path)
        # address of the first label: MASIASM starts at its ledger range; others come from the KB
        first = labels[0]
        base = None
        if unit == 'MASI':
            for nm, lst in led.items():
                if nm.startswith('MASI object MASIASM'):
                    base = lst[0][:2]
        pos = None
        for i, (nm, kind, size, cm) in enumerate(labels):
            loc = kbdata.get((unit, nm))
            if loc is None and i == 0 and base:
                loc = base
            if loc is None and pos is not None:
                loc = pos
            if loc is None:
                continue
            pos = (loc[0], loc[1] + size)
            out.append({'name': nm, 'unit': unit, 'seg': loc[0], 'off': loc[1], 'size': size, 'type': kind, 'src': obj})
    # Pascal assembler tables come from routines flagged 'table' (added by the caller)
    return out


def never_written(name, text):
    """Heuristic: the name is not an assignment target, an Inc/Dec/Str/FillChar/Move/Read... argument or an 'absolute' base."""
    n = re.escape(name)
    if re.search(r'\b' + n + r'\b\s*(\[[^\]]*\]\s*)*(\.\w+\s*(\[[^\]]*\]\s*)*)*:=', text):
        return False
    if re.search(r'\b(Inc|Dec|Str|Val|Read|ReadLn|FillChar|Move|BlockRead|BlockWrite|Assign|Randomize)\s*\(\s*[^;]*\b' + n + r'\b',
                 text, re.I):
        return False
    return True


def signature(m, gl, exe):
    """Byte runs of DGROUP that identify it in memory: no relocated word, several typed constants that the source never
    writes (tables, not state flags), unique in the image.  Three non-overlapping windows, to cross-check."""
    if not exe:
        return None
    seg = exe.segments[10]
    d = seg.data
    reloc_sites = set()
    for rl in seg.relocs:
        for s in rl.sites:
            reloc_sites.update((s, s + 1, s + 2, s + 3))
    alltext = chr(10).join(Path(u.path).read_text('latin-1') for u in m.units)
    consts = [g for g in gl if g['kind'] == 'const' and g['off'] is not None and g['size'] and not g.get('scope')
              and not g.get('derived')]
    ro = {g['name'] for g in consts if never_written(g['name'], alltext)}
    L = 32
    cands = []
    for start in range(0, len(d) - L):
        win = d[start:start + L]
        if len(set(win)) < 10 or any((start + i) in reloc_sites for i in range(L)):
            continue
        cov = [g for g in consts if g['off'] < start + L and g['off'] + g['size'] > start]
        if len(cov) < 3 or any(g['name'] not in ro for g in cov):
            continue
        if d.count(win) != 1:
            continue
        cands.append((-len(cov), start, win, [g['name'] for g in cov]))
    cands.sort()
    out = []
    for _, start, win, names in cands:
        if all(abs(start - o['off']) >= 256 for o in out):
            out.append({'off': start, 'hex': win.hex(), 'covers': names[:8], 'covers_total': len(names)})
        if len(out) == 3:
            break
    return {'image_len': len(d), 'windows': sorted(out, key=lambda x: x['off'])}


# --------------------------------------------------------------------------- output
def dump(obj, path):
    hdr = {'format': FORMAT, 'exe': 'JAZZ.EXE', 'exe_sha256': ORACLE_SHA, 'generator': 'tools/symmap.py',
           'addresses': 'SEG:OFF = NE segment number : offset; data segment = 11', 'order': list(obj)}
    lines = ['{', '"header": ' + json.dumps(hdr, separators=(',', ':')) + ',']
    keys = list(obj)
    for i, k in enumerate(keys):
        v = obj[k]
        tail = ',' if i < len(keys) - 1 else ''
        if isinstance(v, list):
            lines.append(f'"{k}": [')
            for j, it in enumerate(v):
                lines.append(json.dumps(it, separators=(',', ':'), ensure_ascii=False) + (',' if j < len(v) - 1 else ''))
            lines.append(']' + tail)
        else:
            lines.append(f'"{k}": ' + json.dumps(v, separators=(',', ':'), ensure_ascii=False) + tail)
    lines.append('}')
    Path(path).write_text('\n'.join(lines) + '\n', encoding='utf-8', newline='\n')


def load(path=DEFAULT_OUT):
    return json.loads(Path(path).read_text(encoding='utf-8'))


def generate(map_path=None, old=None, exe=ORACLE_EXE):
    if map_path:
        raw = read_map(map_path)
    else:
        raw = old['map']
    obj = build(ROOT / 'src', raw, exe)
    return obj


def diff_report(a, b):
    out = []
    for k in b:
        if k == 'header':
            continue
        x, y = a.get(k), b.get(k)
        if x == y:
            continue
        if isinstance(x, list) and isinstance(y, list):
            def key(e):
                return json.dumps(e, sort_keys=True)
            sx, sy = {key(e) for e in x}, {key(e) for e in y}
            gone = [e for e in x if key(e) not in sy]
            new = [e for e in y if key(e) not in sx]
            out.append(f'{k}: {len(gone)} stale entries, {len(new)} new/changed entries')
            for e in gone[:3]:
                out.append('    - ' + _brief(e))
            for e in new[:3]:
                out.append('    + ' + _brief(e))
        else:
            out.append(f'{k}: differs')
    return out


def _brief(e):
    if isinstance(e, dict):
        return ' '.join(f'{k}={e[k]}' for k in ('unit', 'name', 'type', 'seg', 'off', 'start') if k in e)[:150]
    return str(e)[:150]


# --------------------------------------------------------------------------- lookup
class Sym:
    def __init__(self, obj):
        self.o = obj
        self.types = {t['name']: t for t in obj['types']}
        self.globals = obj['globals']
        self.routines = obj['routines']

    # type helpers -------------------------------------------------------
    def resolve(self, t):
        """-> descriptor dict or ('builtin', name); follows named types."""
        seen = 0
        while isinstance(t, str) and seen < 30:
            seen += 1
            if t in self.types:
                t = self.types[t]['def']
            else:
                return ('builtin', t)
        return t

    def tsize(self, t):
        if isinstance(t, str):
            if t in self.types:
                return self.types[t]['size']
            return P.BUILTIN_SIZE.get(t.lower())
        if 'array' in t:
            n = t['esize']
            for lo, hi in t['array']:
                n *= hi - lo + 1
            return n
        if 'string' in t:
            return t['string'] + 1
        if 'range' in t:
            return 1 if isinstance(t['range'], list) and -128 <= t['range'][0] and t['range'][1] <= 255 else 2
        if 'enum' in t:
            return 1
        if 'ptr' in t or 'proc' in t:
            return 4
        return None

    def field_of(self, t, name):
        r = self.resolve(t)
        if isinstance(r, dict) and 'record' in r:
            for f in r['record']:
                if f[0].lower() == name.lower():
                    return f
        return None

    def elem(self, t, idx):
        r = self.resolve(t)
        if isinstance(r, dict) and 'array' in r:
            dims = r['array']
            if len(idx) > len(dims):
                raise ValueError('too many subscripts')
            off, stride = 0, r['esize']
            strides = []
            s = r['esize']
            for lo, hi in reversed(dims):
                strides.append(s)
                s *= hi - lo + 1
            strides.reverse()
            for (lo, hi), i, st in zip(dims, idx, strides):
                if not lo <= i <= hi:
                    raise ValueError(f'index {i} outside {lo}..{hi}')
                off += (i - lo) * st
            rest = dims[len(idx):]
            if rest:
                return off, {'array': rest, 'of': r['of'], 'esize': r['esize']}
            return off, r['of']
        raise ValueError('not an array')

    # lookups ------------------------------------------------------------
    def find_globals(self, name):
        n = name.lower()
        return [g for g in self.globals if g['name'].lower() == n]

    def walk(self, expr):
        m = re.match(r'\s*(?:(\w+)\.)?([A-Za-z_]\w*)(.*)$', expr)
        if not m:
            raise ValueError('bad expression')
        unit, name, rest = m.groups()
        cands = self.find_globals(name)
        if unit:
            c2 = [g for g in cands if g['unit'].lower() == unit.lower()]
            if c2:
                cands = c2
            else:                                     # Name.Field of a global without a unit qualifier
                cands = self.find_globals(unit)
                rest = '.' + name + rest
        if not cands:
            return []
        out = []
        for g in cands:
            off, t = g['off'], g['t']
            try:
                off, t, path = self.apply(rest, off, t)
            except ValueError as e:
                out.append((g, None, None, str(e)))
                continue
            out.append((g, off, t, path))
        return out

    def apply(self, rest, off, t):
        path = ''
        while True:
            rest = rest.lstrip()
            if not rest:
                return off, t, path
            if rest[0] == '.':
                m = re.match(r'\.\s*(\w+)(.*)$', rest)
                f = self.field_of(t, m.group(1))
                if not f:
                    raise ValueError(f'no field {m.group(1)}')
                off += f[1]
                t = f[3]
                path += '.' + f[0]
                rest = m.group(2)
            elif rest[0] == '[':
                m = re.match(r'\[([^\]]*)\](.*)$', rest)
                idx = [int(x, 0) if not x.strip().startswith('$') else int(x.strip()[1:], 16) for x in m.group(1).split(',')]
                o2, t = self.elem(t, idx)
                off += o2
                path += '[' + ','.join(map(str, idx)) + ']'
                rest = m.group(2)
            else:
                raise ValueError(f'unexpected {rest!r}')

    def path_at(self, g, delta):
        """Field path inside global g at byte delta -> (path, offset_in_object, type)."""
        t, path, base = g['t'], '', 0
        while True:
            r = self.resolve(t)
            if isinstance(r, dict) and 'record' in r:
                hit = [f for f in r['record'] if f[1] <= delta < f[1] + (f[2] or 0)]
                if not hit:
                    return path, base + delta, None
                f = hit[0]
                path += '.' + f[0]
                base += f[1]
                delta -= f[1]
                t = f[3]
            elif isinstance(r, dict) and 'array' in r:
                dims = r['array']
                st = r['esize']
                if not st:
                    return path, base + delta, None
                idx = []
                rem = delta
                strides = []
                s = st
                for lo, hi in reversed(dims):
                    strides.append(s)
                    s *= hi - lo + 1
                strides.reverse()
                for (lo, hi), s_ in zip(dims, strides):
                    idx.append(lo + rem // s_)
                    rem %= s_
                path += '[' + ','.join(map(str, idx)) + ']'
                base += delta - rem
                delta = rem
                t = r['of']
            else:
                return path, base + delta, t

    def at_data(self, off):
        out = []
        for g in self.globals:
            if g['off'] is not None and g.get('size') and g['off'] <= off < g['off'] + g['size'] and 'alias_of' not in g:
                out.append(g)
        return out

    def at_code(self, seg, off):
        out = []
        for r in self.routines:
            if r['seg'] == seg and r['start'] <= off < r['start'] + r.get('length', 1):
                out.append(r)
        for c in self.o['cs_data']:
            if c['seg'] == seg and c['off'] <= off < c['off'] + c['size']:
                out.append(c)
        return out


def fmt_global(g, off=None, t=None, path=''):
    o = g['off'] if off is None else off
    ty = t if t is not None else g['t']
    return (f"{g['unit']}.{g['name']}{path}  DS:{o:04X}  seg 11  size {g['size'] if t is None else ''}  "
            f"{g['type'] if t is None else ty}  [{g['kind']}{' private' if g.get('private') else ''}"
            f"{' scope ' + g['scope'] if g.get('scope') else ''}{' derived-offset' if g.get('derived') else ''}]")


def fmt_routine(r):
    ps = ', '.join(('var ' if p[1] == 'var' else 'const ' if p[1] == 'const' else '') + f'{p[0]}: {p[2]} @bp+{p[3]}' for p in r.get('params', []))
    nest = f" nested in {r['nested_in']}" if r.get('nested_in') else ''
    res = f": {r['result']}" if r.get('result') else ''
    ln = f" len {r['length']}" if r.get('length') else ''
    loc = ''.join(f"  @bp{l[2]:+d} {l[0]}: {l[1]}\n" for l in r.get('locals', []))
    return (f"{r['unit']}.{r['name']}{nest}  {r['seg']}:{r['entry']:04X}{ln}  {'far' if r['far'] else 'near'}"
            f"{' frame ' + str(r['frame']) if 'frame' in r else ''}\n  ({ps}){res}" + ('\n' + loc.rstrip() if loc else ''))


def lookup(obj, q, exe_init=False):
    S = Sym(obj)
    q = q.strip()
    out = []
    m = re.fullmatch(r'(?i)(ds|[0-9]+|[0-9A-F]{4}):([0-9A-Fa-f]+)(?:\+(\w+))?', q)
    if m:
        seg = 11 if m.group(1).lower() == 'ds' else (int(m.group(1), 16) if len(m.group(1)) == 4 else int(m.group(1)))
        off = int(m.group(2), 16) + (int(m.group(3), 0) if m.group(3) else 0)
        if seg == 11:
            for g in S.at_data(off):
                path, o, t = S.path_at(g, off - g['off'])
                out.append(f"{g['unit']}.{g['name']}{path}  DS:{off:04X}  (object {g['off']:04X}+{off - g['off']}, size {g['size']})  "
                           f"{g['type']}  [{g['kind']}]")
            if not out:
                nxt = [x for x in obj['map']['data_publics'] if x[0] <= off]
                if nxt:
                    out.append(f"DS:{off:04X}  no source symbol; map public {nxt[-1][1]} at {nxt[-1][0]:04X}+{off - nxt[-1][0]}")
        else:
            for r in S.at_code(seg, off):
                if 'entry' in r:
                    out.append(f"{seg}:{off:04X} is inside " + fmt_routine(r) + (f"  (+{off - r['entry']} from entry)" if off != r['entry'] else '  (entry)'))
                else:
                    out.append(f"{seg}:{off:04X}  {r['unit']}.{r['name']} (code-segment data, {r['type']}, size {r['size']}, +{off - r['off']})")
            for u in obj['units']:
                if u.get('seg') == seg and u['start'] <= off < u['start'] + u['length'] and not out:
                    out.append(f"{seg}:{off:04X}  in unit {u['name']} code ({u['start']:04X}+{u['length']:X}); no routine symbol")
        return out
    # expression
    hits = S.walk(q)
    for g, off, t, path in hits:
        if off is None:
            out.append(f"{g['unit']}.{g['name']}: {path}")
            continue
        base = g['off']
        sz = S.tsize(t)
        tt = t if isinstance(t, str) else json.dumps(t, separators=(',', ':'))
        out.append(f"{g['unit']}.{g['name']}{path}  DS:{off:04X}  size {sz}  type {tt if len(tt) < 120 else tt[:117] + '...'}"
                   f"  [{g['kind']}{', private' if g.get('private') else ''}{', scope ' + g['scope'] if g.get('scope') else ''}"
                   f"{', derived offset' if g.get('derived') else ''}]" + (f"  (object {g['unit']}.{g['name']} {base:04X}, size {g['size']})" if path else ''))
        if exe_init and g['kind'] == 'const' and ORACLE_EXE.exists():
            from ne import NE
            d = NE.load(str(ORACLE_EXE)).segments[10].data
            n = min(sz or 0, 48)
            out.append('    initial bytes: ' + d[off:off + n].hex(' ') + (' ...' if (sz or 0) > 48 else ''))
    if hits:
        return out
    n = q.lower()
    for r in S.routines:
        if r['name'].lower() == n or f"{r['unit']}.{r['name']}".lower() == n:
            out.append(fmt_routine(r))
    for c in S.o['constants']:
        if c['name'].lower() == n:
            out.append(f"{c['unit']}.{c['name']} = {c['value']}" + (f"  ({c['expr']})" if 'expr' in c else '') + (f"  group {c['group']}" if 'group' in c else ''))
    for e in S.o['enums']:
        if e['type'].lower().endswith('.' + n) or e['type'].lower() == n:
            out.append(f"enum {e['type']}: " + ', '.join(f'{x}={i}' for i, x in enumerate(e['names'])))
        elif n in [x.lower() for x in e['names']]:
            out.append(f"{e['type']}.{[x for x in e['names'] if x.lower() == n][0]} = {[x.lower() for x in e['names']].index(n)}")
    for c in S.o['cs_data']:
        if c['name'].lower() == n:
            out.append(f"{c['unit']}.{c['name']}  {c['seg']}:{c['off']:04X}  code-segment data, {c['type']}, size {c['size']}")
    for t in S.o['types']:
        if t['name'].lower() == n or t['name'].lower().endswith('.' + n):
            if isinstance(t['def'], dict) and 'record' in t['def']:
                out.append(f"type {t['name']} (size {t['size']}) record")
                for f in t['def']['record']:
                    out.append(f"    +{f[1]:<4} {f[2]:<4} {f[0]}: {f[3] if isinstance(f[3], str) else json.dumps(f[3], separators=(',', ':'))}"
                               + (f"  [variant arm {f[4]}]" if f[4] is not None else ''))
            else:
                out.append(f"type {t['name']} (size {t['size']}) {json.dumps(t['def'], separators=(',', ':'))}")
    return out


def init_text(path_lines, line):
    """Initialiser text of the typed constant declared at 1-based `line` (from '=' to the closing ';')."""
    txt, depth, q, started = '', 0, None, False
    for ln in path_lines[line - 1:line + 80]:
        ln = re.sub(r'\{[^}]*\}', '', ln)
        for i, ch in enumerate(ln):
            if q:
                txt += ch
                if ch == q:
                    q = None
                continue
            if ch == "'":
                q = ch
            elif ch in '([':
                depth += 1
            elif ch in ')]':
                depth -= 1
            elif ch == ';' and depth == 0:
                return txt
            txt += ch
        txt += ' '
    return txt


def flat_values(text, consts):
    """Literal items of a typed-constant initialiser: ints and strings in order; None when not plain literals."""
    out = []
    pos = 0
    t = text.strip()
    for m in re.finditer(r"'(?:[^']|'')*'|\$[0-9A-Fa-f]+|-?\d+|[A-Za-z_]\w*|[(),:]|\S", t):
        tok = m.group(0)
        if tok[0] == "'":
            out.append(tok[1:-1].replace("''", "'"))
        elif tok[0] == '$':
            out.append(int(tok[1:], 16))
        elif re.fullmatch(r'-?\d+', tok):
            out.append(int(tok))
        elif tok in '(),':
            continue
        elif tok[0].isalpha() or tok[0] == '_':
            if tok in consts:
                out.append(consts[tok])
            elif tok.lower() in ('true', 'false'):
                out.append(1 if tok.lower() == 'true' else 0)
            else:
                return None
        else:
            return None
    return out


def leaf(S, t):
    """-> (element size, count) for a flat array/scalar of ints, else None."""
    cnt = 1
    r = S.resolve(t)
    while isinstance(r, dict) and 'array' in r:
        for lo, hi in r['array']:
            cnt *= hi - lo + 1
        t = r['of']
        r = S.resolve(t)
    if isinstance(r, tuple):
        sz = P.BUILTIN_SIZE.get(r[1].lower())
        if r[1].lower() in ('byte', 'shortint', 'char', 'boolean', 'integer', 'word', 'longint'):
            return sz, cnt, False
    if isinstance(r, dict) and 'string' in r:
        return r['string'] + 1, cnt, True
    if isinstance(r, dict) and ('range' in r or 'enum' in r):
        return S.tsize(t), cnt, False
    return None


def check_inits(obj, exe):
    """Typed-constant initial bytes in the data image vs the literal in the source: -> (checked, wrong, derived_checked)."""
    S = Sym(obj)
    d = exe.segments[10].data
    consts = {c['name']: c['value'] for c in obj['constants'] if isinstance(c['value'], int)}
    lines = {}
    bad = []
    n = nd = 0
    for g in obj['globals']:
        if g['kind'] != 'const' or g['off'] is None:
            continue
        lf = leaf(S, g['t'])
        if not lf:
            continue
        unit = g['unit']
        if unit not in lines:
            lines[unit] = (ROOT / 'src' / f'{unit}.PAS').read_text('latin-1').split(chr(10))
        # declaration line: search by name since the globals list does not keep it
        ln = next((i + 1 for i, x in enumerate(lines[unit]) if re.match(r'\s*' + re.escape(g['name']) + r'\s*:', x)), None)
        if ln is None:
            continue
        txt = init_text(lines[unit], ln)
        if '=' not in txt:
            continue
        vals = flat_values(txt.split('=', 1)[1], consts)
        if vals is None:
            continue
        es, cnt, isstr = lf
        if isstr:
            if len(vals) != cnt or not all(isinstance(v, str) for v in vals):
                continue
            pos = g['off']
            ok = True
            for v in vals:
                ok &= d[pos:pos + 1 + len(v)] == bytes([len(v)]) + v.encode('latin-1')
                pos += es
        else:
            if len(vals) != cnt or not all(isinstance(v, int) for v in vals):
                continue
            ok = all(int.from_bytes(d[g['off'] + i * es:g['off'] + (i + 1) * es], 'little', signed=False) == (v & ((1 << 8 * es) - 1))
                     for i, v in enumerate(vals))
        n += 1
        nd += bool(g.get('derived'))
        if not ok:
            bad.append((g['unit'], g['name'], g['off'], bool(g.get('derived'))))
    return n, bad, nd


# --------------------------------------------------------------------------- validation
def validate(obj, verbose=False):
    """Cross-check of the facts against the executable.  Returns the number of hard failures."""
    from ne import NE
    import capstone
    exe = NE.load(str(ORACLE_EXE))
    S = Sym(obj)
    fails = 0

    def report(ok, msg):
        nonlocal fails
        if not ok:
            fails += 1
        print(('ok   ' if ok else 'FAIL ') + msg)

    # 1. build identity: every code/data segment of the full build equals the original
    bp = ROOT / 'build' / 'full' / 'bpc' / 'JAZZ.EXE'
    if bp.exists():
        b = NE.load(str(bp))
        same = [i for i, (x, y) in enumerate(zip(b.segments, exe.segments), 1) if x.data == y.data]
        report(len(same) >= 11, f'build/full segments identical to the original: {len(same)} of {len(exe.segments)}')
    else:
        print('skip build identity (no build/full)')
    # 1b. code addresses against the proven ledger (final oracle layout)
    led = {}
    for p in sorted((ROOT / 'config' / 'ledger').glob('*.json')):
        for e in json.loads(p.read_text(encoding='utf-8')).get('entries', []):
            if ':' in e['oracle']:
                a, b = e['oracle'].split(':')
                led[(int(a), int(b, 16))] = e['length']
    lr = [r for r in obj['routines'] if r['how'] == 'ledger']
    miss = [r for r in lr if led.get((r['seg'], r['start'])) != r.get('length')]
    report(not miss, f'routines bound by the ledger have its start and length: {len(lr) - len(miss)} of {len(lr)}')
    for r in miss[:5]:
        print('   ', r['unit'], r['name'], hex(r['start']), r.get('length'), led.get((r['seg'], r['start'])))
    # 2. routine entries: far routines are targets of internal relocations; entries have prologues; map publics agree
    far_t = set()
    for s in exe.segments:
        for rl in s.relocs:
            if rl.target_type == 0 and rl.addr_type == 3 and rl.a != 0xFF:
                far_t.add((rl.a, rl.b))
    nfar = nhit = 0
    miss = []
    for r in obj['routines']:
        if r['far'] and r['kind'] != 'asm' and not r.get('nested_in'):
            nfar += 1
            if (r['seg'], r['entry']) in far_t:
                nhit += 1
            else:
                miss.append(r)
    report(nhit >= 0.8 * nfar, f'far routine entries that are relocation targets: {nhit} of {nfar}')
    for r in miss[:8 if not verbose else 999]:
        print('    never a far-call target (maybe unused or only near-called):', r['unit'], r['name'], hex(r['entry']))
    pubs = {(s, o): n for s, o, n in obj['map']['code_publics']}
    bad = [r for r in obj['routines'] if (r['seg'], r['entry']) in pubs and pubs[(r['seg'], r['entry'])].lower() != r['name'].lower()]
    report(not bad, f'routine entries agreeing with map publics (name at the same address): {len(bad)} disagree')
    for r in bad[:5]:
        print('   ', r['unit'], r['name'], hex(r['entry']), pubs[(r['seg'], r['entry'])])
    # 3. frame model against decoded bp operands
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    md.detail = True
    viol = tot = routines = 0
    details = []
    for r in obj['routines']:
        if r['kind'] == 'asm' or 'dir' in r and set(r['dir']) & {'external', 'inline', 'interrupt'}:
            continue
        if 'length' not in r or 'frame' not in r:
            continue
        data = exe.segments[r['seg'] - 1].data
        end = r['start'] + r['length']
        params = r.get('params', [])
        locs = list(r.get('locals', []))
        if r.get('result_slot'):
            locs.append(['result', '', r['result_slot'], -r['result_slot']])
        fsz = r['frame']
        pbase = min([p[3] for p in params], default=(6 if r['far'] else 4) + (2 if r.get('nested_in') else 0))
        pend = max([p[3] + p[4] for p in params], default=pbase)
        routines += 1
        code = data[r['entry']:end]
        for ins in md.disasm(code, r['entry']):
            for op in ins.operands:
                if op.type != capstone.x86.X86_OP_MEM or op.mem.base != capstone.x86.X86_REG_BP:
                    continue
                if op.mem.segment not in (0, capstone.x86.X86_REG_SS):
                    continue
                d = op.mem.disp
                if d > 0x7FFF:
                    d -= 0x10000
                if d == 0:
                    continue
                w = 1 if ins.mnemonic == 'lea' else op.size
                tot += 1
                ok = True
                if d > 0 and r.get('nested_in') and d == (6 if r['far'] else 4):
                    continue                          # reads the static link
                if d > 0:
                    okp = pbase <= d and (d < pend or r.get('result_ptr') is not None and d < r['result_ptr'] + 4)
                    if not okp:
                        # parent frame access through a static link is [bx+..], not bp; anything else is a violation
                        ok = False
                else:
                    if op.mem.index == 0 and d + w > 0:
                        ok = False
                    if -d > fsz + 0:
                        ok = False
                    if ok and locs and op.mem.index == 0:
                        lo = [l for l in locs if l[2] <= d < l[2] + l[3]]
                        # an access that straddles two declared locals or lies in the declared area but between objects
                        if not lo and -d <= max((-l[2] for l in locs), default=0):
                            ok = False
                        elif lo and d + w > lo[0][2] + lo[0][3]:
                            ok = False
                if not ok:
                    viol += 1
                    if len(details) < 25 or verbose:
                        details.append(f"{r['unit']}.{r['name']} {ins.address:04X} {ins.mnemonic} {ins.op_str} (frame {fsz}, params {[(p[0], p[3], p[4]) for p in params]}, locals {[(l[0], l[2], l[3]) for l in locs]})")
    report(viol <= 0.003 * max(tot, 1), f'bp-relative operands inside the derived parameter/local frame: {tot - viol} of {tot} in {routines} routines')
    for dd in details:
        print('    ', dd)
    n, bad, nd = check_inits(obj, exe)
    report(not bad, f'typed-constant initial values in the data image match the source literals: {n - len(bad)} of {n} ({nd} at derived offsets)')
    for b in bad[:10]:
        print('    mismatch', b)
    # 4. data operands: absolute DS references land inside a known data object
    ranges = sorted((g['off'], g['off'] + (g['size'] or 1)) for g in obj['globals'] if g['off'] is not None)
    pubs_d = obj['map']['data_publics']
    import bisect
    starts = [o for o, n in pubs_d]
    tot = inside = 0
    for sg in exe.segments[:10]:
        pass
    gl_off = sorted({g['off'] for g in obj['globals'] if g['off'] is not None})
    # operands (mod=00 r/m=110) with ds default: count accesses at addresses that are not inside any public's extent
    ext = {}
    for i, (o, n) in enumerate(pubs_d):
        nxt = pubs_d[i + 1][0] if i + 1 < len(pubs_d) else obj['map']['data_len']
        ext[o] = nxt
    name_at = {o: n for o, n in pubs_d}
    cnt_exact = cnt_in = cnt_out = 0
    by_size_bad = 0
    for sg in exe.segments[:10]:
        code = sg.data
        # linear sweep within unit ranges would be slow for 200KB; sweep per routine instead
    ru = [r for r in obj['routines'] if 'length' in r and r['kind'] != 'asm']
    for r in ru:
        data = exe.segments[r['seg'] - 1].data
        for ins in md.disasm(data[r['entry']:r['start'] + r['length']], r['entry']):
            for op in ins.operands:
                if op.type == capstone.x86.X86_OP_MEM and op.mem.base == 0 and op.mem.index == 0 and op.mem.segment in (0, capstone.x86.X86_REG_DS):
                    a = op.mem.disp & 0xFFFF
                    if ins.mnemonic in ('lea',) or a >= obj['map']['data_len']:
                        continue
                    k = bisect.bisect_right(starts, a) - 1
                    if k < 0:
                        cnt_out += 1
                        continue
                    if a == starts[k]:
                        cnt_exact += 1
                    elif a < ext[starts[k]]:
                        cnt_in += 1
                    else:
                        cnt_out += 1
    report(cnt_out == 0, f'absolute data operands: {cnt_exact} at a symbol start, {cnt_in} inside a symbol, {cnt_out} outside every symbol')
    return fails


# --------------------------------------------------------------------------- main
def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('query', nargs='?')
    ap.add_argument('--generate', action='store_true')
    ap.add_argument('--check', action='store_true')
    ap.add_argument('--validate', action='store_true')
    ap.add_argument('--signature', action='store_true')
    ap.add_argument('--map', help='link map of the full build (default build/full/bpc/JAZZ.MAP when generating)')
    ap.add_argument('--file', default=str(DEFAULT_OUT))
    ap.add_argument('--out')
    ap.add_argument('--init', action='store_true', help='show the initial bytes of a typed constant (needs the EXE)')
    ap.add_argument('-v', '--verbose', action='store_true')
    a = ap.parse_args(argv)
    if a.generate:
        mp = Path(a.map) if a.map else ROOT / 'build' / 'full' / 'bpc' / 'JAZZ.MAP'
        if not mp.exists():
            print(f'symmap: no link map at {mp} (build with tools/build_full.py)', file=sys.stderr)
            return 2
        obj = build(ROOT / 'src', read_map(mp))
        dump(obj, a.out or a.file)
        print(f"wrote {a.out or a.file}: {len(obj['globals'])} globals, {len(obj['routines'])} routines, "
              f"{len(obj['types'])} types, {len(obj['constants'])} constants")
        return 0
    if a.check:
        p = Path(a.file)
        if not p.exists():
            print(f'symmap: {p} missing (run --generate)', file=sys.stderr)
            return 1
        if not ORACLE_EXE.exists():
            print(f'symmap: {ORACLE_EXE} missing (the entry points are read from it)', file=sys.stderr)
            return 2
        try:
            import capstone  # noqa: F401
        except ImportError:
            print('symmap: capstone is needed (run with plain python, not -I/-P)', file=sys.stderr)
            return 2
        old = load(p)
        new = build(ROOT / 'src', read_map(a.map) if a.map else old['map'])
        # round trip through json so that tuples/lists compare equal
        new_j = json.loads(json.dumps(new))
        if new_j == {k: v for k, v in old.items() if k != 'header'}:
            print('symmap: up to date')
            return 0
        print('symmap: STALE - run python tools/symmap.py --generate (after the build) and commit research/data/symmap.json')
        for ln in diff_report({k: v for k, v in old.items() if k != 'header'}, new_j)[:30]:
            print(' ', ln)
        return 1
    if a.validate:
        return 1 if validate(load(a.file), a.verbose) else 0
    if a.signature:
        s = load(a.file)['signature']
        print(json.dumps(s, indent=1))
        return 0
    if a.query:
        res = lookup(load(a.file), a.query, a.init)
        if not res:
            print(f'symmap: nothing found for {a.query!r}', file=sys.stderr)
            return 1
        print('\n'.join(res))
        return 0
    ap.print_help()
    return 0


if __name__ == '__main__':
    sys.exit(main())
