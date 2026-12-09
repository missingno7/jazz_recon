"""Bring harness/skeleton spec data rows in line with the declarations in src/ (integrator tool).

    python tools/specsync.py [--write]

Per-unit proof harnesses re-declare other units' variables and typed constants as `data` rows (anchors at their
DS offsets). When src/ changes a declaration's type (e.g. Byte -> Boolean) without changing its size, those rows
go stale and the harness stops compiling. This tool reads the unit-level `var`/`const` declarations of every
src/*.PAS and rewrites the `type` of each spec data row whose (unit, name) is declared there with a different
type text. Typed-constant values are left alone; a row whose new type is a different size is reported, not
changed. Types that src/ defines itself (records, enums) must be known to the harness: rows using a src type the
spec does not declare are reported.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DECL = re.compile(r'^\s{1,4}([A-Za-z_]\w*(?:\s*,\s*[A-Za-z_]\w*)*)\s*:\s*([^=;]+?)\s*(?:=|;|absolute)', re.I)


def unit_decls(text):
    """name.upper() -> type text, for unit-level var/const declarations (not inside routines)."""
    out = {}
    section = None
    depth = 0
    for line in text.splitlines():
        s = line.strip()
        low = s.lower()
        if re.match(r'^(procedure|function|constructor|destructor)\b', low) and not line.startswith(' '):
            section = None
        if re.match(r'^(begin|asm)\b', low) and not line.startswith(' '):
            depth = 1
        if depth:
            if re.match(r'^end[;.]', low) and not line.startswith(' '):
                depth = 0
            continue
        if re.match(r'^(var|const)\b', low) and not line.startswith(' '):
            section = low.split()[0]
            continue
        if re.match(r'^(type|uses|implementation|interface|label)\b', low) and not line.startswith(' '):
            section = None
            continue
        if section and not line.startswith('     ') and '(' not in s.split(':')[0]:
            m = DECL.match(line)
            if m:
                for n in m.group(1).split(','):
                    out[n.strip().upper()] = re.sub(r'\s+', ' ', m.group(2).strip())
    return out


SIMPLE = {'byte': 1, 'shortint': 1, 'char': 1, 'boolean': 1, 'word': 2, 'integer': 2, 'longint': 4,
          'pointer': 4}


def size_of(t):
    """Byte size of a type built from simple types (arrays included); None for named/other types."""
    t = t.strip().lower()
    if t in SIMPLE:
        return SIMPLE[t]
    m = re.match(r'^string\[(\d+)\]$', t)
    if m:
        return int(m.group(1)) + 1
    m = re.match(r'^array\s*\[(.+?)\]\s*of\s+(.+)$', t)
    if m:
        el = size_of(m.group(2))
        if el is None:
            return None
        n = 1
        for dim in m.group(1).split(','):
            try:
                lo, hi = (int(x.strip().replace('$', '0x'), 0) for x in dim.split('..'))
            except ValueError:             # a bound named by a constant the harness does not declare
                return None
            n *= hi - lo + 1
        return n * el
    return None


def main():
    write = '--write' in sys.argv
    decls = {p.stem.upper(): unit_decls(p.read_text(encoding='latin-1')) for p in (ROOT / 'src').glob('*.PAS')}
    total = 0
    for f in sorted(list((ROOT / 'probes' / 'harness').glob('*.json')) + list((ROOT / 'probes' / 'skeleton').glob('*.json'))):
        spec = json.loads(f.read_text(encoding='utf-8'))
        rows = list(spec.get('data', [])) + list(spec.get('harness', {}).get('data', []))
        n = 0
        for r in rows:
            u, nm = (r.get('unit') or spec.get('unit') or '').upper(), (r.get('name') or '').upper()
            t = decls.get(u, {}).get(nm)
            if not t or 'type' not in r:
                continue
            if re.sub(r'\s+', ' ', r['type']).lower() != t.lower():
                new, old = size_of(t), size_of(r['type'])
                if new is None:
                    continue                       # a named src type the harness does not declare: keep raw form
                was = r.get('size') or old
                if new != was:
                    if not (was and new < was and r.get('offset') and r.get('storage') == 'var'):
                        print(f'SIZE  {f.relative_to(ROOT)}: {r.get("unit")}.{r["name"]}: {r["type"]} -> {t} '
                              f'({was} -> {new} bytes): fix the row by hand')
                        continue
                    # the declaration shrank: the rest of the old slot becomes a filler, as in src/
                    off = int(str(r['offset']), 16) + new
                    rest = was - new
                    filler = dict(r, name=f'U_{off:04X}', type='Byte' if rest == 1 else f'array[0..{rest - 1}] of Byte',
                                  offset=f'0x{off:04X}', size=rest)
                    lst = spec['data'] if r in spec.get('data', []) else spec['harness']['data']
                    lst.insert(lst.index(r) + 1, filler)
                    r['size'] = new
                    print(f'SPLIT {f.relative_to(ROOT)}: {r.get("unit")}.{r["name"]} -> {t} + {filler["name"]}')
                print(f'{f.relative_to(ROOT)}: {r.get("unit")}.{r["name"]}: {r["type"]} -> {t}')
                r['type'] = t
                n += 1
        # harness stub units declare variables as text lines ("    Name: Type;") in their `types` blocks
        for st in spec.get('stubs', []) + spec.get('harness', {}).get('stubs', []):
            for i, line in enumerate(st.get('types') or []):
                m = re.match(r'^(\s*)([A-Za-z_]\w*)\s*:\s*([^=]+?)\s*;\s*$', line)
                t = m and decls.get((st.get('unit') or '').upper(), {}).get(m.group(2).upper())
                if t and t.lower() != re.sub(r'\s+', ' ', m.group(3)).lower() and size_of(t) is not None                         and size_of(t) == size_of(m.group(3)):
                    st['types'][i] = f'{m.group(1)}{m.group(2)}: {t};'
                    print(f'{f.relative_to(ROOT)}: stub {st["unit"]}.{m.group(2)}: {m.group(3)} -> {t}')
                    n += 1
        if n:
            total += n
            if write:
                f.write_text(json.dumps(spec, indent=1) + '\n', encoding='utf-8')
    print(f'{total} rows' + ('' if write else ' (dry run; --write to apply)'))


if __name__ == '__main__':
    main()
