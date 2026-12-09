"""kbsrc_model.py - facts derived from src/, the link map and the proven ledger: types, variables, routines."""
from __future__ import annotations

import re
from dataclasses import dataclass, field
from pathlib import Path

import kbsrc_pas as P




class MapInfo:
    def __init__(self, path):
        self.modules = []        # dict(seg, start, length, name, kind)
        self.publics = []        # (seg, off, name)
        self.lines = {}          # unit name -> [(line, seg, off)]
        cur = None
        state = 'seg'
        for line in Path(path).read_text('latin-1').splitlines():
            m = re.match(r'\s*Line numbers for (\S+)\((\S+)\) segment (\S+)', line)
            if m:
                cur = m.group(1)
                self.lines[cur] = []
                state = 'lines'
                continue
            if 'Publics by Value' in line:
                state = 'pub'
                continue
            if state == 'seg':
                m = re.match(r'\s+([\dA-F]{4}):([\dA-F]{4})\s+([\dA-F]+)H\s+(\S+)\s+(CODE|DATA|STACK)\s*$', line)
                if m:
                    s, o, l, n, k = m.groups()
                    self.modules.append(dict(seg=int(s, 16), start=int(o, 16), length=int(l, 16), name=n, kind=k))
            elif state == 'pub':
                m = re.match(r'\s+([\dA-F]{4}):([\dA-F]{4})\s+(\S+)\s*$', line)
                if m:
                    self.publics.append((int(m.group(1), 16), int(m.group(2), 16), m.group(3)))
            elif state == 'lines':
                for ln, s, o in re.findall(r'(\d+)\s+([\dA-F]{4}):([\dA-F]{4})', line):
                    self.lines[cur].append((int(ln), int(s, 16), int(o, 16)))
        self.data_seg = next(m['seg'] for m in self.modules if m['kind'] == 'DATA')
        self.data_len = next(m['length'] for m in self.modules if m['kind'] == 'DATA')

    def data_publics(self):
        return sorted((o, n) for s, o, n in self.publics if s == self.data_seg and n != '@')


@dataclass
class VarFact:
    unit: str
    name: str
    tc: bool
    type_text: str
    size: int | None
    line: int
    off: int | None = None        # DS offset (from the map) when bound
    footprint: int | None = None  # bytes up to the next data public
    ambiguous: bool = False
    absolute: bool = False
    private: bool = False
    scope: str = ''
    derived: bool = False
    abs_of: str = ''
    alias_of: object = None


@dataclass
class RoutineFact:
    unit: str
    name: str
    kind: str                   # proc | func
    r: P.Routine
    params: list                # [(name, mode, type_text)]
    result: str
    far: bool
    nested_in: str
    asm: bool
    interrupt: bool
    entry: tuple | None = None  # (seg, off) of the routine itself
    start: tuple | None = None  # (seg, off) of the code block start (includes nested routines)
    how: str = ''               # ledger | public | ''
    length: int = 0


def norm(s):
    return re.sub(r'\s+', '', s or '').lower()


class Model:
    def __init__(self, srcdir, mapfile=None, ledger_dir=None):
        self.ledger_dir = ledger_dir
        from pathlib import Path
        self.units = [P.parse_file(p) for p in sorted(Path(srcdir).glob('*.PAS'))]
        self.world = P.World(self.units)
        self.byunit = {u.name.lower(): u for u in self.units}
        self.map = MapInfo(mapfile) if mapfile else None
        self.vars = []          # VarFact
        self.routines = []      # RoutineFact (Pascal routines and procs of the {$L} assembler objects)
        self.srcdir = srcdir
        self.types = {}         # name.lower() -> [(unit, name, ast, line, iface, size)]
        self._build_types()
        self._build_vars()
        self._build_routines()
        self._build_asm()
        self._bind_ledger()
        if self.map:
            self._bind_map()

    # ------------------------------------------------------------------ types
    def _build_types(self):
        for u in self.units:
            for ln, (n, ast, line, ifc) in u.types.items():
                self.types.setdefault(ln, []).append((u.name, n, ast, line, ifc, self.world.size_of(ast, u.name)))

    def record_layout(self, unit, name):
        """-> (size, [(member, offset, size, type_text)]) for a record type, else None."""
        for un, n, ast, line, ifc, size in self.types.get(name.lower(), []):
            if un.lower() == unit.lower():
                r, ru = self.world.resolve(ast, un)
                if r[0] == 'record':
                    flds, tot = self.world.layout(r, ru)
                    return tot, [(f, o, s, self.world.type_text(t)) for f, o, s, t in flds]
        return None

    # ------------------------------------------------------------------ variables
    def _build_vars(self):
        for u in self.units:
            for v in u.vars:
                self.vars.append(VarFact(u.name, v.name, v.typed_const, self.world.type_text(v.type),
                                         self.world.size_of(v.type, u.name), v.line, absolute=v.absolute,
                                         private=v.private, scope=v.scope, abs_of=v.abs_of))

    # ------------------------------------------------------------------ routines
    def _build_routines(self):
        w = self.world
        for u in self.units:
            ifc = {r.name.lower() for r in u.routines if r.in_interface and not r.nested_in}
            for r in u.routines:
                params = [(p.name, p.mode, w.type_text(p.type) if p.type else '') for p in r.params]
                far = (not r.nested_in) and (r.name.lower() in ifc or 'far' in r.directives) or 'far' in r.directives
                rf = RoutineFact(u.name, r.name, 'func' if r.kind == 'function' else 'proc', r, params,
                                 w.type_text(r.result) if r.result else '', far, r.nested_in,
                                 'assembler' in r.directives, 'interrupt' in r.directives)
                self.routines.append(rf)

    def _build_asm(self):
        """Procs of the TASM objects linked with {$L}: name, near/far; addresses come from the map publics."""
        import re as _re
        from pathlib import Path
        self.asm_publics = {}
        for u in self.units:
            text = Path(u.path).read_text('latin-1')
            for obj in _re.findall(r'\{\$L\s+(\w+)', text):
                p = Path(self.srcdir) / (obj.upper() + '.ASM')
                if not p.exists():
                    continue
                src = p.read_text('latin-1')
                pub = set()
                for mo in _re.finditer(r'^\s*public\s+([^;\n]+)', src, _re.I | _re.M):
                    pub.update(x.strip().lower() for x in mo.group(1).split(',') if x.strip())
                model_near = bool(_re.search(r'^\s*model\s+(small|tiny|compact)', src, _re.I | _re.M))
                for mo in _re.finditer(r'^\s*proc\s+(\w+)(?:\s+(near|far))?', src, _re.I | _re.M):
                    far = (mo.group(2) or ('near' if model_near else 'far')).lower() == 'far'
                    rf = RoutineFact(u.name, mo.group(1), 'asm', None, [], '', far, '', True, False)
                    rf.public = mo.group(1).lower() in pub
                    rf.obj = obj
                    self.routines.append(rf)

    def _bind_ledger(self):
        # routine addresses: proven ledger ranges (final oracle layout) first, then map publics; the map's line table
        # holds pre-link addresses that drift from the final layout and is not used for binding
        led = {}
        if self.ledger_dir:
            import glob as _glob
            import json as _json
            import os as _os
            for p in sorted(_glob.glob(_os.path.join(self.ledger_dir, '*.json'))):
                for e in _json.load(open(p)).get('entries', []):
                    if e.get('category') in ('application', 'masi') and ':' in e['oracle']:
                        led.setdefault(e['name'], []).append((int(e['oracle'].split(':')[0]),
                                                              int(e['oracle'].split(':')[1], 16), e['length']))
        self.ledger = led
        for rf in self.routines:
            nm = f'{rf.unit}.{rf.nested_in + "." if rf.nested_in else ""}{rf.name}'
            c = led.get(nm, [])
            if not c and rf.nested_in and not any(x.unit == rf.unit and not x.nested_in and x.name == rf.name
                                                  for x in self.routines):
                c = led.get(f'{rf.unit}.{rf.name}', [])
            if len(c) == 1:
                rf.entry = (c[0][0], c[0][1])
                rf.length = c[0][2]
                rf.how = 'ledger'

    # ------------------------------------------------------------------ map binding
    def _bind_map(self):
        M = self.map
        mod = {m['name'].lower(): m for m in M.modules if m['kind'] == 'CODE'}
        self.modules = mod
        pubs = {}
        for s, o, n in M.publics:
            pubs.setdefault(n.lower(), []).append((s, o))
        for rf in self.routines:
            if rf.entry is None and not rf.nested_in and (rf.r is None or rf.r.has_body or rf.r.directives):
                m = mod.get(rf.unit.lower())
                if not m:
                    continue
                cands = [(s_, o_) for s_, o_ in pubs.get(rf.name.lower(), [])
                         if s_ == m['seg'] and m['start'] <= o_ < m['start'] + m['length']]
                if len(cands) == 1:
                    rf.entry = cands[0]
                    rf.how = 'public'
        for rf in self.routines:
            rf.start = rf.entry
        # unit initialisation parts: the '@' publics of the unit module
        self.inits = {}
        for s_, o_, n_ in M.publics:
            if n_ == '@':
                for name, m_ in mod.items():
                    if m_['seg'] == s_ and m_['start'] <= o_ < m_['start'] + m_['length']:
                        self.inits[name] = (s_, o_)
        # variables: bind to data publics by name
        dpubs = M.data_publics()
        self.dpubs = dpubs
        offs = [o for o, n in dpubs]
        byname = {}
        for o, n in dpubs:
            byname.setdefault(n.lower(), []).append(o)
        for v in self.vars:
            c = byname.get(v.name.lower(), [])
            same = [x for x in self.vars if x.name.lower() == v.name.lower()]
            if len(c) == 1 and len(same) == 1:
                v.off = c[0]
            elif c:
                v.ambiguous = True
        for v in self.vars:
            if v.off is not None:
                nxt = [o for o in offs if o > v.off]
                end = nxt[0] if nxt else M.data_len
                v.footprint = end - v.off
        for v in self.vars:                 # absolute variables share the address of their target
            if v.abs_of:
                tg = [x for x in self.vars if x.name.lower() == v.abs_of.lower() and x is not v and x.off is not None]
                if tg:
                    v.off = tg[0].off
                    v.alias_of = tg[0]
        # typed constants declared inside routines are not map symbols: place them after the preceding typed
        # constant of the unit in declaration order (word alignment for objects of 2 or more bytes, {$A+})
        for u in self.units:
            seq = sorted((v for v in self.vars if v.unit == u.name and v.tc), key=lambda v: v.line)
            cur = None
            for v in seq:
                pad = lambda n: n + (n & 1) if n and n > 1 else n   # objects over one byte occupy whole words
                if v.off is not None:
                    cur = v.off + pad(v.size or 0)
                elif cur is not None and v.size:
                    if v.size >= 2 and cur & 1:
                        cur += 1
                    v.off = cur
                    v.derived = True
                    cur += pad(v.size)

    # ------------------------------------------------------------------ lookups
    def routine_at(self, seg, off):
        return [rf for rf in self.routines if rf.entry == (seg, off)]

    def block_at(self, seg, off):
        return [rf for rf in self.routines if rf.start == (seg, off) and rf.entry != rf.start]

    def var_at(self, off):
        return [v for v in self.vars if v.off == off]
