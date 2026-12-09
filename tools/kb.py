#!/usr/bin/env python3
"""kb.py - semantic knowledge base: check, query, and emit Pascal drafts.

Files in kb/ (see kb/README.md): sources.csv, symbols.csv, types.csv, terms.csv, xref.csv.

Usage:
  python -P tools/kb.py check                 validate all tables (exit 1 on errors)
  python -P tools/kb.py stats                 counts per table / tier / kind
  python -P tools/kb.py find TEXT             search names, alternatives, terms, locations
  python -P tools/kb.py loc LOC               everything known about a location (+ xrefs)
  python -P tools/kb.py pascal TYPE           draft Pascal declaration for a type in types.csv

Library use (other tools):  import kb; K = kb.load(); kb.name_at(K, '9:21DB') -> (name, tier) | None
"""
import argparse
import collections
import csv
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'kb')
TIERS = ['ORIG', 'XBIN', 'IMPL', 'COMM', 'PROV']
HEADERS = {
    'sources': ['id', 'title', 'kind', 'location', 'default_tier', 'note'],
    'symbols': ['loc', 'kind', 'name', 'unit', 'signature', 'tier', 'evidence', 'alt', 'note'],
    'types': ['type', 'member', 'offset', 'size', 'ptype', 'name', 'tier', 'evidence', 'link', 'note'],
    'terms': ['domain', 'key', 'term', 'tier', 'evidence', 'link', 'note'],
    'xref': ['a', 'b', 'relation', 'evidence', 'note'],
}
KINDS = {'unit', 'segment', 'proc', 'func', 'var', 'tconst', 'const', 'label', 'import', 'data', 'table'}
LOC_RE = re.compile(r'^(-|DS:[0-9A-F]{4}|[0-9]{1,2}:[0-9A-F]{4}(-[0-9A-F]{4})?|[A-Z]+\.\d+|'
                    r'[A-Z][A-Z0-9_]*:(DS:)?[0-9A-F]{1,4}(:[0-9A-F]{4})?(-[0-9A-F]{4})?)$')
IDENT_RE = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*$')
ALT_RE = re.compile(r'^[^()]+\((ORIG|XBIN|IMPL|COMM|PROV)( [^)]*)?\)$')


def load(root=ROOT):
    K = {}
    for t, hdr in HEADERS.items():
        p = os.path.join(root, t + '.csv')
        if not os.path.exists(p):
            K[t] = []
            continue
        with open(p, encoding='utf-8', newline='') as f:
            r = csv.DictReader(f)
            if r.fieldnames != hdr:
                raise SystemExit(f'{p}: header {r.fieldnames} != {hdr}')
            K[t] = [dict(row, _line=i + 2) for i, row in enumerate(r)]
    return K


def check(K):
    err, warn = [], []
    src = {s['id'] for s in K['sources']}

    def ev(table, row):
        for item in filter(None, (x.strip() for x in row.get('evidence', '').split(';'))):
            sid = item.split(':', 1)[0].strip()
            if sid not in src:
                err.append(f"{table}.csv:{row['_line']}: unknown source {sid!r}")
        if not row.get('evidence', '').strip() and row.get('tier') != 'PROV':
            err.append(f"{table}.csv:{row['_line']}: non-PROV row without evidence")

    def tier(table, row):
        if row['tier'] not in TIERS:
            err.append(f"{table}.csv:{row['_line']}: bad tier {row['tier']!r}")

    def alts(table, row):
        for a in filter(None, (x.strip() for x in row.get('alt', '').split(';'))):
            if not ALT_RE.match(a):
                err.append(f"{table}.csv:{row['_line']}: alt {a!r} not 'Name(TIER src)'")
    seen = {}
    names = collections.defaultdict(list)
    for r in K['symbols']:
        tier('symbols', r), ev('symbols', r), alts('symbols', r)
        if not LOC_RE.match(r['loc']):
            err.append(f"symbols.csv:{r['_line']}: bad loc {r['loc']!r}")
        if r['kind'] not in KINDS:
            err.append(f"symbols.csv:{r['_line']}: bad kind {r['kind']!r}")
        if not IDENT_RE.match(r['name']):
            err.append(f"symbols.csv:{r['_line']}: name {r['name']!r} is not a Pascal identifier")
        key = (r['loc'], r['kind'])
        if r['loc'] != '-' and key in seen:
            err.append(f"symbols.csv:{r['_line']}: duplicate {key} (first at line {seen[key]})")
        seen[key] = r['_line']
        if r['kind'] not in ('import', 'segment'):
            names[(r['loc'].split(':')[0] if ':' in r['loc'] and not r['loc'][0].isdigit() else '', r['unit'], r['name'].lower())].append(r)
    for (bin_, unit, n), rs in names.items():
        locs = {x['loc'] for x in rs}
        if len(locs) > 1 and '-' not in locs:
            warn.append(f"symbols.csv: name {rs[0]['name']!r} used for {sorted(locs)} in unit {unit or '?'}")
    types = collections.OrderedDict()
    for r in K['types']:
        tier('types', r), ev('types', r)
        types.setdefault(r['type'], []).append(r)
    for t, rs in types.items():
        hdr = [x for x in rs if not x['member']]
        if len(hdr) != 1:
            err.append(f"types.csv: type {t!r} needs exactly one header row (empty member)")
            continue
        h = hdr[0]
        if h['ptype'] == 'record':
            # members of a variant part (note "variant N: ...") alias the fixed layout: they only have to lie inside it
            fields = sorted(((int(x['offset']), int(x['size'] or 0), x) for x in rs if x['member'] and x['offset'] != ''
                             and not x['note'].startswith('variant ')), key=lambda f: f[:2])
            for x in rs:
                if x['note'].startswith('variant ') and h['size'] and int(x['offset']) + int(x['size'] or 0) > int(h['size']):
                    err.append(f"types.csv:{x['_line']}: {t}.{x['member']} lies outside the record")
            end = 0
            for off, size, x in fields:
                if off < end:
                    warn.append(f"types.csv:{x['_line']}: {t}.{x['member']} overlaps previous field")
                elif off > end:
                    warn.append(f"types.csv: {t}: gap {end}..{off - 1} before {x['member']}")
                end = max(end, off + size)
            if h['size'] and fields and end != int(h['size']):
                warn.append(f"types.csv: {t}: fields end at {end}, header size {h['size']}")
    tk = {}
    for r in K['terms']:
        tier('terms', r), ev('terms', r)
        key = (r['domain'], r['key'])
        if key in tk:
            err.append(f"terms.csv:{r['_line']}: duplicate {key} (first at line {tk[key]})")
        tk[key] = r['_line']
    for r in K['xref']:
        ev('xref', r)
        for c in ('a', 'b'):
            if not LOC_RE.match(r[c]):
                err.append(f"xref.csv:{r['_line']}: bad loc {r[c]!r}")
    return err, warn


def name_at(K, loc, kind=None):
    for r in K['symbols']:
        if r['loc'] == loc and (kind is None or r['kind'] == kind):
            return r['name'], r['tier']
    for x in K['xref']:
        other = x['b'] if x['a'] == loc else x['a'] if x['b'] == loc else None
        if other:
            for r in K['symbols']:
                if r['loc'] == other:
                    return r['name'], r['tier'] + '~'
    return None


def show(r, table):
    cols = [c for c in HEADERS[table] if r.get(c)]
    return f"[{table}:{r['_line']}] " + ' | '.join(f"{c}={r[c]}" for c in cols)


def pascal(K, t):
    rs = [r for r in K['types'] if r['type'] == t]
    if not rs:
        raise SystemExit(f'no type {t}')
    h = [r for r in rs if not r['member']][0]
    out = [f"{{ {t}: {h['note']} [{h['tier']}] }}"]
    if h['ptype'] == 'enum':
        vals = sorted((int(r['member']), r) for r in rs if r['member'])
        out.append(f"type {h['name']} = (")
        out += [f"  {r['name']}{',' if i < len(vals) - 1 else ''}   {{ {v} [{r['tier']}] {r['note']} }}"
                for i, (v, r) in enumerate(vals)]
        out.append(');')
    else:
        out.append(f"type {h['name']} = record")
        for r in sorted((r for r in rs if r['member']), key=lambda r: int(r['offset'] or 0)):
            out.append(f"  {r['name']}: {r['ptype']};   {{ +{r['offset']} [{r['tier']}] {r['note']} }}")
        out.append('end;' + (f"   {{ SizeOf = {h['size']} }}" if h['size'] else ''))
    return '\n'.join(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd', choices=['check', 'stats', 'find', 'loc', 'pascal'])
    ap.add_argument('arg', nargs='?')
    a = ap.parse_args()
    K = load()
    if a.cmd == 'check':
        err, warn = check(K)
        for w in warn:
            print('warn:', w)
        for e in err:
            print('ERROR:', e)
        print(f"{sum(len(v) for v in K.values())} rows; {len(err)} errors, {len(warn)} warnings")
        sys.exit(1 if err else 0)
    if a.cmd == 'stats':
        for t in ('symbols', 'types', 'terms', 'xref'):
            c = collections.Counter(r.get('tier', '') for r in K[t])
            print(f"{t:8s} {len(K[t]):5d}  " + '  '.join(f'{k}:{c[k]}' for k in TIERS if c[k]))
        print('symbol kinds:', dict(collections.Counter(r['kind'] for r in K['symbols'])))
        print('term domains:', dict(collections.Counter(r['domain'] for r in K['terms'])))
        return
    if a.cmd == 'find':
        q = a.arg.lower()
        for t in ('symbols', 'types', 'terms', 'xref'):
            for r in K[t]:
                if any(q in (r.get(c) or '').lower() for c in HEADERS[t]):
                    print(show(r, t))
        return
    if a.cmd == 'loc':
        locs = {a.arg}
        locs |= {x['b'] for x in K['xref'] if x['a'] == a.arg} | {x['a'] for x in K['xref'] if x['b'] == a.arg}
        for t in ('symbols', 'xref'):
            for r in K[t]:
                if (r['loc'] in locs) if t == 'symbols' else (r['a'] in locs or r['b'] in locs):
                    print(show(r, t))
        for r in K['terms'] + K['types']:
            if a.arg in (r.get('link') or ''):
                print(show(r, 'terms' if 'domain' in r else 'types'))
        return
    if a.cmd == 'pascal':
        print(pascal(K, a.arg))


if __name__ == '__main__':
    main()
