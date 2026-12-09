"""kbcheck_src.py - check kb/*.csv against the reconstructed source, the link map and the proven ledger.

    python tools/kbcheck_src.py [--build] [--probe] [--level ERR|WARN|INFO] [-v] [--json FILE] [--fix OUTDIR]

Facts come from three independent places and the tool reports every disagreement with the KB (one line each,
with the suggested value):
  * src/*.PAS     declarations parsed by tools/kbsrc_pas.py: types (records, arrays, enumerations, sets), SizeOf
                  and field offsets by the BP7 rules, global variables and typed constants, routine headers
                  (parameters, result, far/near, assembler, nesting);
  * the link map  (BPC -GD JAZZ.MAP): DS address of every data symbol, so a variable's footprint cross-checks the
                  layout engine against the compiler, and unit init/code ranges;
  * config/ledger proven oracle ranges of routines (final addresses; the map's line table holds pre-link
                  addresses and is not used for binding).
--probe additionally compiles a probe unit with the pinned BPC that stores SizeOf of every interface type and the
address of every field of every interface record in typed constants; sizes and offsets read from the linked
executable are compared with the layout engine.
Checks: types.csv (size, kind, member names/offsets/sizes/types, types and members the KB lacks), symbols.csv
(variable name/unit/kind/type at its DS offset, routine name/unit/kind/signature/location, unit ranges, rows the KB
lacks), links, stale names inside notes, size claims inside notes. --fix OUTDIR writes corrected copies of the
tables (structural columns from the source; names changed only for non-ORIG/XBIN rows, the old name moves to
`alt`; rows for things that no longer exist are dropped) and OUTDIR/changes.log.
Without --map the map is taken from <workdir>/bpc/JAZZ.MAP (workdir default build/kbcheck); --build creates it
(tools/build_full.py --files <src parent>).
Exit status 1 when any ERR remains. Layout rules and limits: docs/COMPILER.md (KB checker)."""
from __future__ import annotations

import csv
import re
import sys
from collections import defaultdict
from pathlib import Path

import kbsrc_pas as P
from kbsrc_model import MapInfo, Model, norm

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kb as kbmod  # noqa: E402
HEADERS = kbmod.HEADERS

# layout fillers carry no meaning: they get no KB row
FILLER = re.compile(r'(?:U|HG)_[0-9A-F]{4}$|Unused[0-9A-F]{4}$|Fill\d+$')

FOREIGN_UNITS = {'System', 'Crt', 'WinAPI', 'Dos', 'VGA29', 'ReadLBMTest', ''}
HEX = re.compile(r'^[0-9A-F]+$')


class Item:
    def __init__(self, code, table, line, key, msg, fix=None, level='ERR'):
        self.code, self.table, self.line, self.key, self.msg, self.fix, self.level = code, table, line, key, msg, fix, level

    def __str__(self):
        return f'{self.level} {self.code} {self.table}.csv:{self.line} {self.key}: {self.msg}'


# ---------------------------------------------------------------- signatures
def parse_signature(sig):
    """KB signature text -> dict(params, result, far, near, asm, interrupt, nested) or None when not parseable."""
    s = sig.strip()
    if not s:
        return dict(params=None, result=None, far=None, asm=False, interrupt=False, nested='')
    nested = ''
    m = re.search(r';?\s*nested in (\w+)', s)
    if m:
        nested = m.group(1)
        s = (s[:m.start()] + s[m.end():]).replace('(static link)', '').strip()
    s = re.sub(r'\(\s*nested;\s*static link\)', '', s).strip()
    s = re.sub(r'\(static link\)', '', s).strip()
    s = s.lstrip(';, ').strip()
    params, result = None, None
    if s.startswith('('):
        depth, i = 0, 0
        for i, ch in enumerate(s):
            if ch == '(':
                depth += 1
            elif ch == ')':
                depth -= 1
                if depth == 0:
                    break
        ptxt, rest = s[:i + 1], s[i + 1:]
        try:
            pr = P.Parser(ptxt, 'sig')
            params = [(p.name, p.mode, P.World([]).type_text(p.type) if p.type else '') for p in pr.params()]
        except Exception:
            return None
        s = rest
    s = s.strip()
    if s.startswith(':'):
        body, _, rest = s.partition(';')
        result = body[1:].strip()
        s = rest
    else:
        s = s.lstrip(';, ')
    d = {x.strip().lower() for x in re.split(r'[;,]', s) if x.strip()}
    known = {'far', 'near', 'assembler', 'interrupt', 'forward'}
    if d - known:
        # descriptive remainder ('12 param bytes', 'unit initialization part'): not a structural signature
        if not (d & known):
            return None
    far = True if 'far' in d else False if 'near' in d else None
    return dict(params=params, result=result, far=far, asm='assembler' in d, interrupt='interrupt' in d, nested=nested)


def canon_params(params):
    return [(n.lower(), m, norm(t)) for n, m, t in params]


def source_signature(rf, style_parens=None):
    """Canonical KB signature text of a routine fact."""
    groups, cur = [], None
    for n, m, t in rf.params:
        if cur and cur[1] == m and cur[2] == t:
            cur[0].append(n)
        else:
            cur = ([n], m, t)
            groups.append(cur)
    parts = []
    for names, m, t in groups:
        s = ', '.join(names)
        if t:
            s += ': ' + t
        parts.append((m + ' ' if m else '') + s)
    out = ''
    if parts:
        out = '(' + '; '.join(parts) + ')'
    elif rf.kind == 'func' or style_parens:
        out = '()'
    if rf.result:
        out += ': ' + rf.result
    out += '; ' + ('far' if rf.far else 'near')
    if rf.asm:
        out += '; assembler'
    if rf.interrupt:
        out = out.rsplit(';', 1)[0] + '; interrupt' if out.endswith('far') or out.endswith('near') else out + '; interrupt'
    if rf.nested_in:
        out += f'; nested in {rf.nested_in} (static link)'
    return out


# ---------------------------------------------------------------- checker
class Checker:
    def __init__(self, K, model: Model, kbfiles=None):
        self.K, self.m, self.items = K, model, []
        self.stats = defaultdict(int)
        self.suggest = defaultdict(list)       # table -> rows (dicts)

    def add(self, *a, **k):
        it = Item(*a, **k)
        self.items.append(it)
        return it

    # ------------------------------------------------------------- types
    def check_types(self):
        K, m, w = self.K, self.m, self.m.world
        rows = defaultdict(list)
        for r in K['types']:
            rows[r['type']].append(r)
        kb_names = set()
        for t, rs in rows.items():
            hdr = [x for x in rs if not x['member']]
            if not hdr:
                continue
            h = hdr[0]
            if t.endswith('_file') or t.startswith('LBM.') or '.' in t:
                self.stats['types-foreign'] += 1
                continue
            kb_names.add(t.lower())
            cands = m.types.get(t.lower(), [])
            if not cands:
                self.add('type-gone', 'types', h['_line'], t,
                         f'type {t} is not declared in src/ (header size {h["size"]}, {len(rs) - 1} member rows)')
                continue
            if len(cands) > 1:
                pick = [c for c in cands if str(c[5]) == h['size']] or cands
                self.add('type-ambiguous', 'types', h['_line'], t,
                         f'declared in {[c[0] for c in cands]}; checking {pick[0][0]}', level='WARN')
            else:
                pick = cands
            unit, name, ast, line, ifc, size = pick[0]
            res, ru = w.resolve(ast, unit)
            kind = res[0]
            skind = {'record': 'record', 'array': 'array', 'range': 'range', 'enum': 'enum', 'string': 'string',
                     'ptr': 'pointer', 'set': 'set', 'builtin': 'alias'}.get(kind, kind)
            if size is None:
                self.add('type-size-unknown', 'types', h['_line'], t, 'size not derivable from src', level='WARN')
            elif h['size'] != str(size):
                self.add('type-size', 'types', h['_line'], t, f'header size {h["size"]} but src {unit}.{name} is {size}',
                         fix=dict(op='set', table='types', line=h['_line'], col='size', val=str(size)))
            hp = h['ptype']
            if skind == 'record' and hp != 'record':
                self.add('type-kind', 'types', h['_line'], t, f'ptype {hp!r} but src declares a record',
                         fix=dict(op='set', table='types', line=h['_line'], col='ptype', val='record'))
            elif skind != 'record' and hp == 'record':
                self.add('type-kind', 'types', h['_line'], t, f'ptype record but src declares {w.type_text(ast)}',
                         fix=dict(op='set', table='types', line=h['_line'], col='ptype', val=w.type_text(ast)))
            elif skind == 'array' and hp.startswith('array[') and norm(hp) != norm(w.type_text(ast)):
                self.add('type-kind', 'types', h['_line'], t, f'ptype {hp!r} but src {w.type_text(ast)!r}',
                         fix=dict(op='set', table='types', line=h['_line'], col='ptype', val=w.type_text(ast)))
            mm = re.search(r'^(\d+)-byte|\((\d+) bytes', h['note'])
            if mm and size is not None and int(mm.group(1) or mm.group(2)) != size:
                self.add('note-size-claim', 'types', h['_line'], t,
                         f'note says {mm.group(1) or mm.group(2)} bytes, src size is {size}: {h["note"][:80]!r}', level='WARN')
            if skind != 'record':
                continue
            flds, tot = w.layout(res, ru)
            members = [x for x in rs if x['member']]
            kbm = {x['member'].lower(): x for x in members}
            srcm = {f.lower(): (f, o, s, t_) for f, o, s, t_ in flds}
            unmatched_kb = [x for x in members if x['member'].lower() not in srcm]
            unmatched_src = [srcm[k] for k in srcm if k not in kbm]
            for f, o, s, t_ in flds:
                x = kbm.get(f.lower())
                tt = w.type_text(t_)
                if not x:
                    ren = [u for u in unmatched_kb if u['offset'] == str(o) and u['size'] == str(s)]
                    if ren:
                        self.add('member-renamed', 'types', ren[0]['_line'], f'{t}.{ren[0]["member"]}',
                                 f'src has {f} at +{o} size {s} where KB has {ren[0]["member"]}',
                                 fix=dict(op='rename-member', table='types', line=ren[0]['_line'], val=f, ptype=tt))
                    elif not FILLER.match(f):
                        self.add('member-missing', 'types', h['_line'], f'{t}.{f}',
                                 f'src member {f}: {tt} at +{o} size {s} has no KB row',
                                 fix=dict(op='add-member', type=t, member=f, offset=o, size=s, ptype=tt))
                    continue
                if x['offset'] != str(o):
                    self.add('member-offset', 'types', x['_line'], f'{t}.{f}', f'KB offset {x["offset"]} but src +{o}',
                             fix=dict(op='set', table='types', line=x['_line'], col='offset', val=str(o)))
                if x['size'] != str(s):
                    self.add('member-size', 'types', x['_line'], f'{t}.{f}', f'KB size {x["size"]} but src {s}',
                             fix=dict(op='set', table='types', line=x['_line'], col='size', val=str(s)))
                if norm(x['ptype']) != norm(tt):
                    self.add('member-type', 'types', x['_line'], f'{t}.{f}', f'KB type {x["ptype"]!r} but src {tt!r}',
                             fix=dict(op='set', table='types', line=x['_line'], col='ptype', val=tt))
            for x in unmatched_kb:
                if any(i.code == 'member-renamed' and i.line == x['_line'] for i in self.items):
                    continue
                self.add('member-gone', 'types', x['_line'], f'{t}.{x["member"]}',
                         f'KB member {x["member"]} (+{x["offset"]}, {x["size"]}) not in src {t}',
                         fix=dict(op='drop', table='types', line=x['_line']))
        # source record types that the KB does not know
        for ln, cands in m.types.items():
            if ln in kb_names:
                continue
            for unit, name, ast, line, ifc, size in cands:
                res, _ = w.resolve(ast, unit)
                self.add('type-unrecorded', 'types', 0, f'{unit}.{name}',
                         f'{w.type_text(ast) if res[0] != "record" else "record"} size {size} declared at '
                         f'{unit}.PAS:{line} has no KB header', level='INFO')

    # ------------------------------------------------------------- variables
    def expand_text(self, ast, unit, depth=0):
        """Type text with named non-record, non-enumerated aliases expanded (KB often records the expanded form)."""
        w = self.m.world
        if ast is None or depth > 6:
            return ''
        k = ast[0]
        if k == 'ident':
            try:
                u, t = w.find_type(ast[1], unit)
            except P.Unresolved:
                u, t = None, None
            if t is not None and t[1][0] in ('array', 'ptr', 'range', 'string', 'set'):
                return self.expand_text(t[1], u.name, depth + 1)
            return ast[1]
        if k == 'array':
            return 'array[' + ', '.join(w.type_text(i) for i in ast[1]) + '] of ' + self.expand_text(ast[2], unit, depth + 1)
        if k == 'ptr':
            return '^' + self.expand_text(ast[1], unit, depth + 1)
        return w.type_text(ast)

    def kb_type_size(self, text, unit):
        try:
            pr = P.Parser(text, 'kb')
            ast = pr.type_expr()
            if pr.cur.kind != 'eof':
                return None
            return self.m.world.size_of(ast, unit)
        except Exception:
            return None

    def var_ast(self, v):
        for u in self.m.units:
            if u.name == v.unit:
                for x in u.vars:
                    if x.name == v.name and x.line == v.line:
                        return x.type
        return None

    def check_vars(self):
        K, m, w = self.K, self.m, self.m.world
        if not m.map:
            return
        seen_off = set()
        pubname = defaultdict(list)
        for o, n in m.dpubs:
            pubname[o].append(n)
        for r in K['symbols']:
            if r['kind'] not in ('var', 'tconst', 'const') or not r['loc'].startswith('DS:'):
                continue
            if r['unit'] in FOREIGN_UNITS - {''}:
                continue
            off = int(r['loc'][3:], 16)
            seen_off.add(off)
            key = f'{r["loc"]} {r["name"]}'
            names = pubname.get(off, [])
            vs = m.var_at(off)
            if not names and not vs:
                inside = [v for v in m.vars if v.off is not None and v.footprint and v.off < off < v.off + v.footprint]
                dup = None
                for v2 in m.vars:
                    if v2.off is not None and 0 < v2.off - off <= 4 and not v2.scope:
                        tgt = [x for x in K['symbols'] if x['loc'] == f'DS:{v2.off:04X}' and x['kind'] in ('var', 'tconst', 'const')]
                        if tgt and (r['name'].lower() == v2.name.lower() or
                                    r['name'].lower() in (a.split('(')[0].strip().lower() for a in tgt[0]['alt'].split(';'))):
                            dup = (v2, tgt[0])
                if dup:
                    self.add('var-biased-duplicate', 'symbols', r['_line'], key,
                             f'{r["loc"]} is the origin-shifted base (-{dup[0].off - off}) of {dup[0].unit}.{dup[0].name} at '
                             f'DS:{dup[0].off:04X}, which has its own row', level='WARN',
                             fix=dict(op='merge-into', table='symbols', line=r['_line'], into=dup[1]['_line']))
                elif inside:
                    self.add('var-subobject', 'symbols', r['_line'], key,
                             f'{r["loc"]} lies inside src variable {inside[0].unit}.{inside[0].name} +{off - inside[0].off}'
                             f' ({inside[0].type_text}); the KB row names part of it', level='WARN')
                else:
                    self.add('var-no-symbol', 'symbols', r['_line'], key, f'no data symbol at {r["loc"]}')
                continue
            v = None
            for c in vs:
                if c.name.lower() == r['name'].lower():
                    v = c
            if v is None:
                if r['name'].lower() in (n.lower() for n in names):
                    self.stats['var-public-unbound'] += 1
                    continue
                cand = vs[0] if vs else None
                self.add('var-name', 'symbols', r['_line'], key,
                         f'src/map name at {r["loc"]} is {[x.name for x in vs] or names} (unit {cand.unit if cand else "?"})',
                         fix=dict(op='rename-var', table='symbols', line=r['_line'], val=(cand.name if cand else names[0])))
                v = cand
            if v is None:
                continue
            if v.derived:
                self.stats['var-local-const-offset-derived'] += 1
            if r['unit'] != v.unit:
                self.add('var-unit', 'symbols', r['_line'], key,
                         f'KB unit {r["unit"] or "(empty)"}, declared in {v.unit}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='unit', val=v.unit),
                         level='ERR' if r['unit'] else 'WARN')
            want = 'tconst' if v.tc else 'var'
            if r['kind'] != want:
                self.add('var-kind', 'symbols', r['_line'], key, f'KB kind {r["kind"]}, src declares a {want}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='kind', val=want))
            sig = r['signature']
            ast = self.var_ast(v)
            exp = self.expand_text(ast, v.unit) if ast else v.type_text
            if sig and norm(sig) not in (norm(v.type_text), norm(exp)) and not norm(sig).startswith(norm(v.type_text)):
                ks = self.kb_type_size(sig, v.unit)
                lvl = 'ERR' if (ks is not None and ks != v.size) else 'WARN'
                self.add('var-type' if lvl == 'ERR' else 'var-type-text', 'symbols', r['_line'], key,
                         f'KB type {sig!r} ({ks if ks is not None else "?"} bytes) but src {v.type_text!r} ({v.size} bytes)',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='signature', val=v.type_text), level=lvl)
            elif not sig:
                self.add('var-type-empty', 'symbols', r['_line'], key, f'no type recorded; src {v.type_text!r}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='signature', val=v.type_text), level='WARN')
        # source variables with no KB row
        for v in m.vars:
            if v.off is not None and v.off not in seen_off and not FILLER.match(v.name):
                self.add('var-unrecorded', 'symbols', 0, f'{v.unit}.{v.name}',
                         f'DS:{v.off:04X} {"tconst" if v.tc else "var"} {v.name}: {v.type_text} has no KB row', level='INFO',
                         fix=dict(op='add-var', v=v))
        for v in m.vars:
            if v.off is None:
                self.add('var-unbound', 'symbols', 0, f'{v.unit}.{v.name}', 'declared in src but no data public in the map'
                         ' (unreferenced local constant or ambiguous name)', level='INFO')
        for v in m.vars:
            if v.size is not None and v.footprint is not None and v.footprint > v.size + 1:
                self.add('data-gap', 'symbols', 0, f'{v.unit}.{v.name}',
                         f'DS:{v.off:04X} {v.type_text} is {v.size} bytes but {v.footprint} up to the next data symbol '
                         f'({v.footprint - v.size} unnamed bytes)', level='INFO')
            elif v.size is not None and v.footprint is not None and v.footprint < v.size:
                self.add('data-overlap', 'symbols', 0, f'{v.unit}.{v.name}',
                         f'size {v.size} exceeds footprint {v.footprint}: layout engine disagrees with the compiler')

    # ------------------------------------------------------------- routines
    def _ancestors(self, rf):
        out, cur = [], rf
        while cur is not None and cur.nested_in:
            par = [x for x in self.m.routines if x.unit == cur.unit and x.name.lower() == cur.nested_in.lower()
                   and x.r is not None and x.r.has_body]
            cur = par[0] if par else None
            if cur:
                out.append(cur)
        return out

    def ledger_range_at(self, seg, off):
        """Narrowest proven ledger range containing seg:off -> (name, start, length) or None."""
        best = None
        for name, es in self.m.ledger.items():
            for s_, o_, ln in es:
                if s_ == seg and o_ <= off < o_ + ln and (best is None or ln < best[2]):
                    best = (name, o_, ln)
        return best

    def check_routines(self):
        K, m = self.K, self.m
        matched = set()
        for r in K['symbols']:
            if r['kind'] not in ('proc', 'func', 'label') or r['unit'] in FOREIGN_UNITS - {''}:
                continue
            mo = re.match(r'^(\d+):([0-9A-F]{4})$', r['loc'])
            if not mo:
                continue
            seg, off = int(mo.group(1)), int(mo.group(2), 16)
            key = f'{r["loc"]} {r["name"]}'
            if not r['unit']:
                if r['kind'] == 'label' or seg > 9:
                    continue
                rng0 = self.ledger_range_at(seg, off)
                us = {c.unit for c in m.routines if c.name.lower() == r['name'].lower()}
                guess = rng0[0].split('.')[0] if rng0 else (next(iter(us)) if len(us) == 1 else '')
                if not guess:
                    continue
                r = dict(r, unit=guess)
                self.add('routine-unit', 'symbols', r['_line'], key, f'KB unit empty, declared in {guess}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='unit', val=guess), level='WARN')
            if r['kind'] == 'label' or 'initialization part' in r['signature'] or r['name'].endswith(('UnitInit', 'Init')):
                if m.map and r['kind'] in ('proc', 'func'):
                    ia = m.inits.get(r['unit'].lower())
                    if ia != (seg, off):
                        self.add('init-addr', 'symbols', r['_line'], key,
                                 f'unit initialisation of {r["unit"]} is at {ia[0]}:{ia[1]:04X}' if ia else
                                 f'unit {r["unit"]} has no initialisation part', level='WARN')
                continue
            nested_kb = re.search(r'nested in (\w+)', r['signature'])
            nk = nested_kb.group(1).lower() if nested_kb else ''
            unit_reported = False
            byname = [c for c in m.routines if c.name.lower() == r['name'].lower() and c.unit == r['unit']]
            if byname:
                sel = [c for c in byname if c.nested_in.lower() == nk]
                if not sel and nk:
                    self.add('routine-nesting', 'symbols', r['_line'], key,
                             f'KB says nested in {nested_kb.group(1)}; src has {[c.nested_in or "(top level)" for c in byname]}',
                             level='WARN')
                sel = sel or byname
                with_body = [c for c in sel if c.r is None or c.r.has_body]
                rf = (with_body or sel)[0]
            else:
                rf = None
            if rf is None:
                rng = self.ledger_range_at(seg, off)
                other = [c for c in m.routines if c.name.lower() == r['name'].lower() and c.nested_in.lower() == nk]
                other = other or [c for c in m.routines if c.name.lower() == r['name'].lower()]
                if other:
                    c = other[0]
                    self.add('routine-unit', 'symbols', r['_line'], key,
                             f'KB unit {r["unit"]}, but {c.name} is declared in {c.unit}',
                             fix=dict(op='set', table='symbols', line=r['_line'], col='unit', val=c.unit))
                    rf = c
                    unit_reported = True
                elif rng:
                    nm = rng[0].split('.')[-1]
                    cand = [c for c in m.routines if c.name.lower() == nm.lower() and c.unit == rng[0].split('.')[0]]
                    if cand:
                        self.add('routine-name', 'symbols', r['_line'], key,
                                 f'proven range {rng[0]} {rng[1]:#06x}+{rng[2]} covers {r["loc"]}; src declares {cand[0].name}',
                                 fix=dict(op='rename-routine', table='symbols', line=r['_line'], val=cand[0].name, rf=cand[0]))
                        rf = cand[0]
                    else:
                        self.add('routine-gone', 'symbols', r['_line'], key,
                                 f'no routine {r["name"]} in src ({rng[0]} covers {r["loc"]} in the ledger)',
                                 fix=dict(op='drop', table='symbols', line=r['_line']))
                        continue
                else:
                    self.add('routine-gone', 'symbols', r['_line'], key, f'no routine {r["name"]} in unit {r["unit"]}',
                             fix=dict(op='drop', table='symbols', line=r['_line']))
                    continue
            matched.add((rf.unit, rf.name.lower(), rf.nested_in.lower()))
            if r['unit'] != rf.unit and r['unit'] and not unit_reported:
                self.add('routine-unit', 'symbols', r['_line'], key, f'KB unit {r["unit"]}, declared in {rf.unit}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='unit', val=rf.unit))
            # address: only proven sources (ledger ranges, map publics)
            if rf.entry and rf.how in ('ledger', 'public'):
                lo = rf.entry[1]
                hi = lo + (rf.length or 1)
                if rf.entry[0] != seg or not (lo - 0x200 <= off < hi):
                    self.add('routine-addr', 'symbols', r['_line'], key,
                             f'src {rf.unit}.{rf.name} is at {rf.entry[0]}:{lo:04X} ({rf.how})',
                             fix=dict(op='set', table='symbols', line=r['_line'], col='loc', val=f'{rf.entry[0]}:{lo:04X}'))
                elif off != lo:
                    self.stats['routine-loc-differs-from-ledger-start'] += 1
            else:
                self.stats['routine-address-unproven'] += 1
            if rf.kind == 'asm':
                self.stats['routine-asm-object'] += 1
                ps = parse_signature(r['signature'])
                if ps and ps['far'] is not None and ps['far'] != rf.far:
                    self.add('sig', 'symbols', r['_line'], key,
                             f'far/near differs: KB {r["signature"]!r}, assembler object declares {"far" if rf.far else "near"}',
                             level='WARN')
                continue
            if (r['kind'] == 'func') != (rf.kind == 'func'):
                self.add('routine-kind', 'symbols', r['_line'], key, f'KB kind {r["kind"]}, src {rf.kind}',
                         fix=dict(op='set', table='symbols', line=r['_line'], col='kind', val=rf.kind))
            if rf.name.lower() == r['name'].lower() and rf.name != r['name']:
                self.add('routine-case', 'symbols', r['_line'], key, f'src spells {rf.name}',
                         fix=dict(op='rename-routine', table='symbols', line=r['_line'], val=rf.name, rf=rf), level='WARN')
            self.check_sig(r, rf, key)
        self.matched_routines = matched
        # source routines without a row
        seen = set()
        for rf in m.routines:
            k = (rf.unit, rf.name.lower(), rf.nested_in.lower())
            if k in matched or k in seen:
                continue
            if rf.r is not None and not rf.r.has_body:
                continue
            seen.add(k)
            if rf.entry:
                loc = f'{rf.entry[0]}:{rf.entry[1]:04X}'
            else:
                loc = '-'
            self.add('routine-unrecorded', 'symbols', 0, f'{rf.unit}.{rf.name}', f'{loc} {rf.kind} {rf.name}'
                     f'{" nested in " + rf.nested_in if rf.nested_in else ""} has no KB row',
                     level='INFO', fix=dict(op='add-routine', rf=rf, loc=loc))

    def check_sig(self, r, rf, key):
        ps = parse_signature(r['signature'])
        text = source_signature(rf)
        if ps is None:
            self.stats['sig-descriptive'] += 1
            return
        problems = []
        names_only = False
        if ps['params'] is None:
            if rf.params:
                problems.append('parameters not recorded')
        elif canon_params(ps['params']) != canon_params(rf.params):
            kp, sp = canon_params(ps['params']), canon_params(rf.params)
            if len(kp) == len(sp) and all(a[1:] == b[1:] for a, b in zip(kp, sp)):
                problems.append('parameter names differ')
                names_only = True
            else:
                problems.append('parameters differ')
        if rf.kind == 'func':
            if (ps['result'] or '') and norm(ps['result']) != norm(rf.result):
                problems.append(f'result {ps["result"]!r} vs {rf.result!r}')
            elif not ps['result']:
                problems.append('result type not recorded')
        elif ps['result']:
            problems.append('KB has a result type but src is a procedure')
        if ps['far'] is not None and ps['far'] != rf.far and not rf.interrupt:
            problems.append('far/near differs')
        elif ps['far'] is None and not ps['interrupt'] and not rf.interrupt:
            problems.append('far/near not recorded')
        if ps['asm'] != rf.asm:
            problems.append('assembler flag differs')
        if bool(ps['nested']) != bool(rf.nested_in) or (rf.nested_in and ps['nested'].lower() != rf.nested_in.lower()):
            problems.append('nesting differs')
        if problems:
            style = '()' in r['signature']
            self.add('sig', 'symbols', r['_line'], key, '; '.join(problems) + f'; KB {r["signature"]!r} src {text!r}',
                     fix=dict(op='set', table='symbols', line=r['_line'], col='signature', val=source_signature(rf, style)),
                     level='ERR' if any(p.startswith(('parameters differ', 'result ', 'KB has', 'nesting', 'far/near differs')) for p in problems)
                     else 'WARN')

    # ------------------------------------------------------------- units
    def check_units(self):
        if not self.m.map:
            return
        for r in self.K['symbols']:
            if r['kind'] != 'unit':
                continue
            mo = re.match(r'^(\d+):([0-9A-F]{4})-([0-9A-F]{4})$', r['loc'])
            mod = self.m.modules.get(r['name'].lower())
            if not mo or not mod:
                continue
            seg, a, b = int(mo.group(1)), int(mo.group(2), 16), int(mo.group(3), 16)
            ea = mod['start'] + mod['length'] - 1
            ok = seg == mod['seg'] and a in (mod['start'], mod['start'] - 2) and b <= ea + 2
            if not ok:
                self.add('unit-range', 'symbols', r['_line'], r['name'],
                         f'KB {r["loc"]} but map module {r["name"]} is {mod["seg"]}:{mod["start"]:04X}-{ea:04X}', level='WARN')

    # ------------------------------------------------------------- xref / links / stale names
    def check_xref(self):
        m = self.m
        if not m.map:
            return
        for r in self.K['xref']:
            for side in ('a', 'b'):
                v = r[side]
                mo = re.match(r'^(\d+):([0-9A-F]{4})$', v)
                if not mo:
                    continue
                seg, off = int(mo.group(1)), int(mo.group(2), 16)
                if not (m.routine_at(seg, off) or m.block_at(seg, off)):
                    kb = [x for x in self.K['symbols'] if x['loc'] == v]
                    if not kb:
                        self.add('xref-loc', 'xref', r['_line'], v, f'{v} is neither a KB symbol nor a routine entry in src',
                                 level='WARN')

    def check_links(self):
        ok = set()
        for r in self.K['types']:
            ok.add(r['type'])
            if r['member']:
                ok.add(f'{r["type"]}.{r["member"]}')
        for r in self.K['symbols']:
            ok.add(r['name'])
            ok.add(r['loc'])
            if r['unit']:
                ok.add(r['unit'])
        for r in self.K['terms']:
            ok.add(f'{r["domain"]}.{r["key"]}')
            ok.add(r['domain'])
        for tab in ('terms', 'types', 'symbols'):
            for r in self.K[tab]:
                lk = r.get('link', '') if tab != 'symbols' else ''
                for one in re.split(r'\s*;\s*', lk):
                    if one and one not in ok:
                        self.add('link-dangling', tab, r['_line'], one, 'link target is not a KB type, member, symbol, '
                                 'location, unit or term')

    def check_stale_names(self, srcdir):
        import glob
        import os
        ids = set()
        for p in glob.glob(os.path.join(srcdir, '*')):
            with open(p, encoding='latin-1') as f:
                ids.update(t.val.lower() for t in P.lex(f.read()) if t.kind == 'id')
        cur, cur_exact = {}, {}
        for r in self.K['symbols']:
            for a in filter(None, (x.strip() for x in r['alt'].split(';'))):
                old = a.split('(')[0].strip()
                cur.setdefault(old.lower(), r['name'])
                cur_exact.setdefault(old.lower(), old)
        addr_name = re.compile(r'\b([A-Z]{1,2}\d?_[0-9A-F]{4}|Proc\d_[0-9A-F]{4}|[PV][0-9]?_?[0-9A-F]{4})\b')
        for tab in ('symbols', 'types', 'terms'):
            for r in self.K[tab]:
                text = re.split(r' \| (?:ORIG|XBIN|IMPL|COMM|PROV): ', r.get('note', ''))[0]
                for mo in re.finditer(r'[A-Za-z_][A-Za-z0-9_]*', text):
                    w = mo.group(0)
                    lw = w.lower()
                    if lw in ids:
                        continue
                    if lw in cur and cur[lw] != w and len(w) > 3 and cur_exact.get(lw) == w and not w.isalpha():
                        self.add('note-stale-name', tab, r['_line'], w, f'note mentions former name {w}; now {cur[lw]}',
                                 level='WARN', fix=dict(op='note-replace', table=tab, line=r['_line'], old=w, new=cur[lw]))
                    elif addr_name.fullmatch(w) and not (tab == 'symbols' and w == r['name']):
                        self.add('note-stale-name', tab, r['_line'], w, f'note mentions address-style name {w} not in src',
                                 level='INFO')

    def run_all(self, srcdir):
        self.check_types()
        self.check_vars()
        self.check_routines()
        self.check_units()
        self.check_xref()
        self.check_links()
        self.check_stale_names(srcdir)
        return self.items


# ---------------------------------------------------------------- compiler probe
def run_probe(model, workdir, objdir):
    """Compile a probe unit with BPC that records SizeOf of every interface type and the address of every field of
    every interface record (typed pointer constants: the linker's relocation targets give the offsets), then compare
    with the layout engine. Returns (items, number of types, number of fields)."""
    import os
    import sys
    from pathlib import Path
    root = Path(__file__).resolve().parent.parent
    sys.path.insert(0, str(root / 'tools'))
    import bpc
    import ne
    w = model.world
    entries = []        # (unit, name, kind, fields)
    for u in model.units:
        for ln, (n, ast, line, ifc) in u.types.items():
            if not ifc:
                continue
            res, ru = w.resolve(ast, u.name)
            fl = w.layout(res, ru)[0] if res[0] == 'record' else None
            entries.append((u.name, n, res[0], fl))
    owners = sorted({e[0] for e in entries})
    lines = ['unit PROBEU;', 'interface', 'uses ' + ', '.join(owners) + ';', 'var']
    recs = [(i, e) for i, e in enumerate(entries) if e[3]]
    for i, e in recs:
        lines.append(f'  V{i}: {e[0]}.{e[1]};')
    lines.append('const')
    def wrap(head, parts):
        out, cur = [], head
        for k, p in enumerate(parts):
            piece = p + (',' if k < len(parts) - 1 else ');')
            if len(cur) + len(piece) > 100:
                out.append(cur)
                cur = '    '
            cur += piece + ' '
        out.append(cur.rstrip())
        return out

    lines += wrap(f'  Sz: array[0..{len(entries) - 1}] of Longint = (', [f'SizeOf({e[0]}.{e[1]})' for e in entries])
    for i, e in recs:
        ptrs = [f'@V{i}'] + [f'@V{i}.{f[0]}' for f in e[3]]
        lines += wrap(f'  Of{i}: array[0..{len(ptrs) - 1}] of Pointer = (', ptrs)
    lines += ['procedure Touch;', 'implementation', 'procedure Touch;', 'begin', '  if Sz[0] <> 0 then Halt(1);']
    for i, e in recs:
        lines.append(f'  if (Of{i}[0] = nil) and (Ofs(V{i}) <> 0) then Halt(2);')
    lines += ['end;', 'end.']
    # closure of units needed
    need, todo = set(), list(owners)
    byname = {u.name: u for u in model.units}
    while todo:
        n = todo.pop()
        if n in need or n not in byname:
            continue
        need.add(n)
        todo += byname[n].uses
    wd = Path(workdir)
    wd.mkdir(parents=True, exist_ok=True)
    (wd / 'PROBEU.PAS').write_text('\n'.join(lines) + '\n')
    (wd / 'PROBE.PAS').write_text('program Probe;\nuses PROBEU;\nbegin\n  Touch;\nend.\n')
    files = [wd / 'PROBE.PAS', wd / 'PROBEU.PAS'] + [Path(byname[n].path) for n in sorted(need)]
    for obj in Path(objdir).glob('*.OBJ'):
        files.append(obj)
    res = bpc.compile_pas([str(f) for f in files], main='PROBE.PAS', options=['-GD'], out=str(wd / 'out'))
    items = []
    if not res.ok:
        items.append(Item('probe-failed', 'types', 0, 'probe', 'probe compile failed: ' + res.log[-300:]))
        return items, 0, 0
    M = MapInfo(wd / 'out' / 'PROBE.MAP')
    pub = {n: (s, o) for s, o, n in M.publics}
    exe = ne.NE.load(wd / 'out' / 'PROBE.EXE')
    seg = exe.segments[M.data_seg - 1]
    import struct
    sz = struct.unpack_from(f'<{len(entries)}i', seg.data, pub['Sz'][1])
    nfields = 0
    for k, e in enumerate(entries):
        size = w.size_of(('ident', e[1]), e[0])
        if size != sz[k]:
            items.append(Item('probe-size', 'types', 0, f'{e[0]}.{e[1]}',
                              f'compiler SizeOf {sz[k]}, layout engine {size}'))
    for i, e in recs:
        base = pub[f'Of{i}'][1]
        tgt = {}
        for r in seg.relocs:
            for st in r.sites:
                if base <= st < base + 4 * (len(e[3]) + 1):
                    tgt[st] = r.b
        v0 = tgt.get(base)
        for j, (fname, off, size, t) in enumerate(e[3], start=1):
            got = tgt.get(base + 4 * j)
            nfields += 1
            if v0 is None or got is None or got - v0 != off:
                items.append(Item('probe-offset', 'types', 0, f'{e[0]}.{e[1]}.{fname}',
                                  f'compiler offset {None if got is None else got - v0}, layout engine {off}'))
    return items, len(entries), nfields


# ---------------------------------------------------------------- reconciliation (corrected copies of the tables)
SENS = ('ORIG', 'XBIN')


def first_source(row):
    for item in (row.get('evidence', '') or '').split(';'):
        item = item.strip()
        if item:
            return item.split(':')[0].strip()
    return 'S20'


def reconcile(K, items, model):
    """Apply the fixes of `items` to copies of the KB tables. Returns (tables, log) where tables maps a table
    name to its rows (dicts, file order) and log lists every change and every fix that was refused."""
    from copy import deepcopy
    T = {t: [dict(r) for r in K[t]] for t in K}
    byline = {t: {r['_line']: r for r in T[t]} for t in T}
    log = []
    renamed = {}

    def note(msg):
        log.append(msg)

    adds_sym, adds_typ = [], []
    for it in items:
        f = it.fix
        if not f:
            continue
        op = f['op']
        if op == 'set':
            row = byline[f['table']].get(f['line'])
            if row is None:
                continue
            if row[f['col']] != f['val']:
                note(f'{f["table"]}.csv:{f["line"]} {it.key}: {f["col"]} {row[f["col"]]!r} -> {f["val"]!r} ({it.code})')
                row[f['col']] = f['val']
        elif op in ('rename-var', 'rename-routine'):
            row = byline['symbols'].get(f['line'])
            if row is None or row['name'] == f['val']:
                continue
            if row['tier'] in SENS:
                note(f'symbols.csv:{f["line"]} {it.key}: REFUSED rename of {row["tier"]} name {row["name"]} to {f["val"]}'
                     f' ({it.code}): src contradicts a historical name - needs review')
                continue
            old = row['name']
            alt = [a for a in (x.strip() for x in row['alt'].split(';')) if a]
            tag = f'{old}({row["tier"]} {first_source(row)})'
            if tag not in alt and not any(a.startswith(old + '(') for a in alt):
                alt.append(tag)
            alt = [a for a in alt if not a.startswith(f['val'] + '(')]
            row['alt'] = '; '.join(alt)
            row['name'] = f['val']
            renamed[old] = f['val']
            note(f'symbols.csv:{f["line"]} {it.key}: name {old} -> {f["val"]} ({it.code}); old name kept in alt')
        elif op == 'rename-member':
            row = byline['types'].get(f['line'])
            if row is None:
                continue
            old = row['member']
            row['member'] = row['name'] = f['val']
            row['ptype'] = f['ptype'] if norm(row['ptype']) != norm(f['ptype']) else row['ptype']
            note(f'types.csv:{f["line"]} {it.key}: member {old} -> {f["val"]}')
        elif op == 'drop':
            row = byline[f['table']].get(f['line'])
            if row is not None:
                row['_drop'] = True
                note(f'{f["table"]}.csv:{f["line"]} {it.key}: DROPPED ({it.code}): {it.msg}')
        elif op == 'merge-into':
            a, b = byline['symbols'].get(f['into']), byline['symbols'].get(f['line'])
            if a is None or b is None:
                continue
            ev = [x.strip() for x in a['evidence'].split(';') if x.strip()]
            ev += [x for x in (y.strip() for y in b['evidence'].split(';')) if x and x not in ev]
            a['evidence'] = ' ; '.join(ev)
            alt = [x for x in (y.strip() for y in a['alt'].split(';')) if x]
            if b['name'].lower() != a['name'].lower() and b['name'] not in (y.split('(')[0] for y in alt):
                alt.append(f'{b["name"]}({b["tier"]} {first_source(b)})')
            a['alt'] = '; '.join(alt)
            tail = f'also listed at {b["loc"]} (origin-shifted array base)'
            if tail not in a['note']:
                a['note'] = (a['note'] + ' | ' if a['note'] else '') + tail
            b['_drop'] = True
            note(f'symbols.csv:{f["line"]} {it.key}: MERGED into {a["name"]} at {a["loc"]} ({it.code})')
        elif op == 'note-replace':
            row = byline[f['table']].get(f['line'])
            if row is not None:
                mo = re.search(r' \| (?:ORIG|XBIN|IMPL|COMM|PROV): ', row['note'])
                head = row['note'][:mo.start()] if mo else row['note']
                tail = row['note'][mo.start():] if mo else ''
                pat = r'(?<![A-Za-z0-9_])' + re.escape(f['old']) + r'(?![A-Za-z0-9_])'
                if not re.search(pat, head):
                    continue
                row['note'] = re.sub(pat, f['new'], head) + tail
                note(f'{f["table"]}.csv:{f["line"]} {it.key}: note {f["old"]} -> {f["new"]}')
        elif op == 'add-member':
            adds_typ.append(f)
        elif op == 'add-var':
            v = f['v']
            extra = ''
            if v.scope:
                extra = f'local typed constant of {v.scope}'
            if v.derived:
                extra = (extra + '; ' if extra else '') + 'offset derived from declaration order (not a map symbol)'
            if v.alias_of is not None:
                extra = (extra + '; ' if extra else '') + f'absolute overlay of {v.alias_of.name}'
            adds_sym.append(dict(loc=f'DS:{v.off:04X}', kind='tconst' if v.tc else 'var', name=v.name, unit=v.unit,
                                 signature=v.type_text, tier='PROV', evidence=f'S20:src/{v.unit}.PAS', alt='', note=extra))
        elif op == 'add-routine':
            rf = f['rf']
            sg = source_signature(rf) if rf.kind != 'asm' else ('far' if rf.far else 'near')
            adds_sym.append(dict(loc=f['loc'], kind='func' if rf.kind == 'func' else 'proc', name=rf.name, unit=rf.unit,
                                 signature=sg, tier='PROV', evidence=f'S20:src/{rf.unit}.PAS', alt='', note=''))
    # new members, grouped under their type
    newrows = defaultdict(list)
    for f in adds_typ:
        newrows[f['type']].append(dict(type=f['type'], member=f['member'], offset=str(f['offset']), size=str(f['size']),
                                       ptype=f['ptype'], name=f['member'], tier='PROV', evidence='', link='', note=''))
    out_types = []
    kbtype_ev = {}
    for r in T['types']:
        if r['member'] == '':
            kbtype_ev[r['type']] = r['evidence'] or 'S20'
    last = {}
    for i, r in enumerate(T['types']):
        last[r['type']] = i
    for i, r in enumerate(T['types']):
        if r.get('_drop'):
            continue
        out_types.append(r)
        if last[r['type']] == i and r['type'] in newrows:
            for nr in newrows[r['type']]:
                nr['evidence'] = 'S20:src/' + (model.types[r['type'].lower()][0][0] if r['type'].lower() in model.types else '') + '.PAS'
                out_types.append(nr)
                note(f'types.csv: ADDED {nr["type"]}.{nr["member"]} +{nr["offset"]} size {nr["size"]} {nr["ptype"]}')
    # types the KB lacks entirely
    w = model.world
    kb_names = {r['type'].lower() for r in T['types']}
    for ln, cands in model.types.items():
        if ln in kb_names:
            continue
        for unit, name, ast, line, ifc, size in cands:
            res, ru = w.resolve(ast, unit)
            if ast[0] == 'ptr':
                continue
            hdr = dict(type=name, member='', offset='', size='' if size is None else str(size),
                       ptype='record' if res[0] == 'record' else w.type_text(ast), name=name, tier='PROV',
                       evidence=f'S20:src/{unit}.PAS', link='', note=f'declared in {unit}')
            out_types.append(hdr)
            note(f'types.csv: ADDED type {name} (size {size}, unit {unit})')
            if res[0] == 'record':
                for fname, off, fsz, t in w.layout(res, ru)[0]:
                    out_types.append(dict(type=name, member=fname, offset=str(off), size=str(fsz), ptype=w.type_text(t),
                                          name=fname, tier='PROV', evidence=f'S20:src/{unit}.PAS', link='', note=''))
    T['types'] = out_types
    syms = [r for r in T['symbols'] if not r.get('_drop')]
    seen = {(r['loc'], r['kind']) for r in syms if r['loc'] != '-'}
    for r in adds_sym:
        if (r['loc'], r['kind']) in seen and r['loc'] != '-':
            continue
        seen.add((r['loc'], r['kind']))
        syms.append(r)
        note(f'symbols.csv: ADDED {r["kind"]} {r["name"]} at {r["loc"]} ({r["unit"]})')
    # rows that became duplicates (same location, proc/func counted as one kind) describe one entity: merge them
    byk, merged, drop = {}, 0, set()
    for i, r in enumerate(syms):
        if r['loc'] == '-' or r['kind'] in ('unit', 'label', 'segment', 'data', 'import', 'table'):
            continue
        k = (r['loc'], 'routine' if r['kind'] in ('proc', 'func') else r['kind'])
        if k not in byk:
            byk[k] = i
            continue
        a, b = syms[byk[k]], r
        if kbmod.TIERS.index(b['tier']) < kbmod.TIERS.index(a['tier']):
            a, b = b, a                       # the stronger row survives
        byk[k] = next(i2 for i2, x in enumerate(syms) if x is a)
        alt = [x for x in (y.strip() for y in a['alt'].split(';')) if x]
        for x in [y.strip() for y in b['alt'].split(';') if y.strip()]:
            if x.split('(')[0] != a['name'] and x.split('(')[0] not in (y.split('(')[0] for y in alt):
                alt.append(x)
        if b['name'] != a['name'] and b['name'] not in (y.split('(')[0] for y in alt):
            alt.append(f'{b["name"]}({b["tier"]} {first_source(b)})')
        a['alt'] = '; '.join(alt)
        ev = [x.strip() for x in a['evidence'].split(';') if x.strip()]
        for x in [y.strip() for y in b['evidence'].split(';') if y.strip()]:
            if x not in ev:
                ev.append(x)
        a['evidence'] = ' ; '.join(ev)
        if b['note'] and b['note'] not in a['note']:
            a['note'] = (a['note'] + ' | ' if a['note'] else '') + b['note']
        if not a['signature'] and b['signature']:
            a['signature'] = b['signature']
        drop.add(id(b))
        note(f'symbols.csv: MERGED duplicate rows at {a["loc"]}: {b["name"]} into {a["name"]}')
        merged += 1
    syms = [r for r in syms if id(r) not in drop]
    # one routine listed at two locations (body start after the literal pool, and the start of the proven range)
    groups = defaultdict(list)
    for r in syms:
        if r['kind'] in ('proc', 'func') and re.match(r'^\d+:[0-9A-F]{4}$', r['loc']) and r['unit'] not in FOREIGN_UNITS:
            mo = re.search(r'nested in (\w+)', r['signature'])
            groups[(r['unit'], r['name'].lower(), mo.group(1).lower() if mo else '')].append(r)
    drop = set()
    for k, rs in groups.items():
        if len(rs) < 2 or k[2]:
            continue
        rs.sort(key=lambda x: (int(x['loc'].split(':')[0]), int(x['loc'].split(':')[1], 16)))
        a = rs[0]
        for b in rs[1:]:
            if int(b['loc'].split(':')[1], 16) - int(a['loc'].split(':')[1], 16) > 0x200:
                continue
            for col in ('note',):
                if b['note'] and b['note'] not in a['note']:
                    a['note'] = (a['note'] + ' | ' if a['note'] else '') + b['note']
            ev = [x.strip() for x in a['evidence'].split(';') if x.strip()]
            ev += [x for x in (y.strip() for y in b['evidence'].split(';')) if x and x not in ev]
            a['evidence'] = ' ; '.join(ev)
            alt = [x for x in (y.strip() for y in a['alt'].split(';')) if x]
            alt += [x for x in (y.strip() for y in b['alt'].split(';')) if x and x.split('(')[0] not in (z.split('(')[0] for z in alt)
                    and x.split('(')[0] != a['name']]
            a['alt'] = '; '.join(alt)
            a['note'] += f' | body starts at {b["loc"]} after the string literals of the routine'
            drop.add(id(b))
            note(f'symbols.csv: MERGED {b["name"]} at {b["loc"]} into {a["name"]} at {a["loc"]} (same routine)')
    syms = [r for r in syms if id(r) not in drop]
    T['symbols'] = syms
    for t in ('terms', 'xref'):
        T[t] = [r for r in T[t] if not r.get('_drop')]
    return T, log


def write_tables(T, outdir):
    import csv
    from pathlib import Path
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    for t, hdr in HEADERS.items():
        if t == 'sources':
            continue
        with open(out / f'{t}.csv', 'w', encoding='utf-8', newline='') as f:
            w = csv.writer(f, lineterminator='\r\n')
            w.writerow(hdr)
            for r in T[t]:
                w.writerow([r.get(h, '') for h in hdr])


# ---------------------------------------------------------------- command line
def main(argv=None):
    import argparse
    import json
    import subprocess
    root = Path(__file__).resolve().parent.parent
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--root', default=str(root))
    ap.add_argument('--src')
    ap.add_argument('--kb')
    ap.add_argument('--map')
    ap.add_argument('--ledger')
    ap.add_argument('--build', action='store_true', help='build the program first (tools/build_full.py -> build/kbcheck)')
    ap.add_argument('--probe', action='store_true', help='compile the layout probe with the pinned BPC')
    ap.add_argument('--level', default='WARN', choices=('ERR', 'WARN', 'INFO'))
    ap.add_argument('-v', '--verbose', action='store_true', help='list every item, not the first 12 per code')
    ap.add_argument('--json')
    ap.add_argument('--fix', metavar='OUTDIR')
    ap.add_argument('--workdir', help='scratch directory for --build and --probe (default build/kbcheck)')
    a = ap.parse_args(argv)
    root = Path(a.root)
    src = Path(a.src or root / 'src')
    kbdir = Path(a.kb or root / 'kb')
    ledger = a.ledger or str(root / 'config' / 'ledger')
    build = Path(a.workdir) if a.workdir else root / 'build' / 'kbcheck'
    if a.build:
        tools = Path(__file__).resolve().parent
        r = subprocess.run([sys.executable, str(tools / 'build_full.py'), '--files', str(src.parent),
                            '--out', str(build)], cwd=tools.parent)
        if r.returncode:
            print('build failed', file=sys.stderr)
            return 2
    mp = Path(a.map) if a.map else build / 'bpc' / 'JAZZ.MAP'
    if not mp.exists():
        print(f'note: no link map at {mp}: variable, unit and init checks are skipped (use --build or --map)',
              file=sys.stderr)
        mp = None
    K = kbmod.load(str(kbdir))
    model = Model(str(src), str(mp) if mp else None, ledger)
    ch = Checker(K, model)
    items = ch.run_all(str(src))
    nprobe = None
    if a.probe:
        objdir = (mp.parent if mp else build / 'bpc')
        pit, nt, nf = run_probe(model, build / 'probe', objdir)
        items += pit
        nprobe = (nt, nf)
    order = {'ERR': 0, 'WARN': 1, 'INFO': 2}
    show = [i for i in items if order[i.level] <= order[a.level]]
    codes = defaultdict(list)
    for i in show:
        codes[(i.level, i.code)].append(i)
    for (lvl, code), its in sorted(codes.items(), key=lambda x: (order[x[0][0]], x[0][1])):
        print(f'== {lvl} {code}: {len(its)}')
        for i in its if a.verbose else its[:12]:
            print('  ' + str(i)[len(lvl) + len(code) + 2:])
        if not a.verbose and len(its) > 12:
            print(f'  ... {len(its) - 12} more (-v)')
    nerr = sum(1 for i in items if i.level == 'ERR')
    print(f'\nsummary: {nerr} ERR, {sum(1 for i in items if i.level == "WARN")} WARN, '
          f'{sum(1 for i in items if i.level == "INFO")} INFO; checked {len(K["symbols"])} symbol, {len(K["types"])} type rows;'
          f' {len(model.vars)} variables, {len(model.routines)} routines, {len(model.types)} types in src')
    if ch.stats:
        print('facts: ' + ', '.join(f'{k}={v}' for k, v in sorted(ch.stats.items())))
    if nprobe:
        print(f'probe: {nprobe[0]} types and {nprobe[1]} record fields measured by the compiler')
    if a.json:
        Path(a.json).write_text(json.dumps([dict(level=i.level, code=i.code, table=i.table, line=i.line, key=i.key,
                                                  msg=i.msg) for i in items], indent=1))
    if a.fix:
        T, log = reconcile(K, items, model)
        write_tables(T, a.fix)
        (Path(a.fix) / 'changes.log').write_text('\n'.join(log) + '\n')
        # sources.csv is not rewritten: validate against the original
        import shutil
        shutil.copy(kbdir / 'sources.csv', Path(a.fix) / 'sources.csv')
        K2 = kbmod.load(a.fix)
        err, warn = kbmod.check(K2)
        print(f'corrected tables in {a.fix}: {len(log)} changes; kb.py check: {len(err)} errors, {len(warn)} warnings')
        for e in err[:10] + warn[:10]:
            print('  ' + e)
        (Path(a.fix) / 'sources.csv').unlink()
    return 1 if nerr else 0


if __name__ == '__main__':
    sys.exit(main())
