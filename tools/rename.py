"""Apply a batch of identifier renames across the reconstruction (integrator tool).

    python tools/rename.py RENAMES.csv [--write]

RENAMES.csv columns (header required): old,new[,loc,type,tier,evidence,note]
  old, new   identifiers (new must be a valid Pascal identifier, unique case-insensitively in src/)
  loc        KB loc of the symbol (e.g. 5:6828, DS:E1D4); used when no KB row is named `old`
  type       optional: new KB signature/type text for that row
  tier       optional: KB tier for the new name (default: keep the row's tier)
  evidence   optional: appended to the row's evidence
  note       optional: replaces the row's note when given

Renames are whole-word and case-insensitive (Pascal and TASM identifiers are), applied to src/*.PAS,
src/*.ASM, harness/skeleton specs, probes/main and probes/lib sources, tools/prove_*.py, config/ledger/*.json,
research/data/source_forms.csv, docs/DEBT.md, docs/QUEUE.md and kb/*.csv (the old name moves to `alt`).
Numbered docs and COMPILER.md keep the names they were written with (history). Code bytes do not depend on
identifier names, so the gate (`python tools/verify.py`) must stay green; run it after --write.
"""
import csv
import io
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
IDENT = re.compile(r'^[A-Za-z_][A-Za-z0-9_]*$')
RESERVED = set('''and array asm begin case const constructor destructor div do downto else end exports file for
function goto if implementation in inherited inline interface label library mod nil not object of or packed
procedure program record repeat set shl shr string then to type unit until uses var while with xor absolute
assembler export external far forward interrupt near private public virtual'''.split())


def targets():
    pats = ['src/*.PAS', 'src/*.ASM', 'src/*.INC', 'probes/harness/*.json', 'probes/skeleton/*.json',
            'probes/main/*.PAS', 'probes/lib/*.PAS', 'tools/prove_*.py', 'config/ledger/*.json',
            'probes/masiasm/*.PAS', 'probes/masiasm/*.ASM', 'probes/masiasm/*.json', 'probes/masi_iface/*', 'research/data/source_forms.csv', 'docs/DEBT.md', 'docs/QUEUE.md', 'docs/engine/*.md']
    out = []
    for p in pats:
        out += sorted(ROOT.glob(p))
    return out


def words(text):
    return {w.upper() for w in re.findall(r'[A-Za-z_][A-Za-z0-9_]*', text)}


def read_csv(p):
    raw = p.read_bytes().decode('utf-8')
    nl = '\r\n' if '\r\n' in raw else '\n'
    return list(csv.reader(io.StringIO(raw))), nl


def write_csv(p, rows, nl):
    b = io.StringIO()
    csv.writer(b, lineterminator=nl).writerows(rows)
    p.write_bytes(b.getvalue().encode('utf-8'))


def main():
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    write = '--write' in sys.argv
    rows, _ = read_csv(Path(sys.argv[1]))
    h = rows[0]
    reqs = [dict(zip(h, r)) for r in rows[1:] if r and r[0].strip()]
    src_words = set()
    for f in list(ROOT.glob('src/*.PAS')) + list(ROOT.glob('src/*.ASM')):
        src_words |= words(f.read_text(encoding='latin-1'))
    olds = {r['old'].upper() for r in reqs}
    news = {}
    bad = 0
    for r in reqs:
        o, n = r['old'].strip(), r['new'].strip()
        if not IDENT.match(n) or n.lower() in RESERVED:
            print(f'ERROR {o} -> {n}: not a valid identifier'); bad += 1
        if n.upper() in src_words and n.upper() not in olds and o.upper() in src_words:
            print(f'ERROR {o} -> {n}: {n} already exists in src/ (case-insensitive)'); bad += 1
        if n.upper() in news:
            print(f'ERROR {o} -> {n}: also the new name of {news[n.upper()]}'); bad += 1
        news[n.upper()] = o
        if o.upper() not in src_words:
            print(f'WARN  {o}: not found in src/ (KB/ledger only)')
    if bad:
        raise SystemExit(f'{bad} error(s); nothing written')
    # one pass with an alternation so that chains (A->B, B->C) do not cascade
    m = {r['old'].upper(): r['new'].strip() for r in reqs}
    names = {r['old'].upper(): r['old'].strip() for r in reqs}
    rx = re.compile(r'(?<![A-Za-z0-9_$])(' + '|'.join(re.escape(r['old']) for r in
                    sorted(reqs, key=lambda r: -len(r['old']))) + r')(?![A-Za-z0-9_])', re.I)
    total = 0
    for f in targets():
        enc = 'utf-8' if f.suffix in ('.json', '.csv', '.md', '.py') else 'latin-1'
        t = f.read_bytes().decode(enc)
        # the proof scripts look public names up in upper case: an upper-case occurrence there stays upper case
        def sub(mm, upper=f.suffix == '.py'):
            new = m[mm.group(1).upper()]
            return new.upper() if upper and mm.group(1).isupper() and mm.group(1) != names[mm.group(1).upper()] else new
        t2, k = rx.subn(sub, t)
        if k:
            total += k
            print(f'{k:5} {f.relative_to(ROOT)}')
            if write:
                f.write_bytes(t2.encode(enc))
    # skeleton specs name unlisted routines P<seg>_<entry> by default: a renamed default needs an explicit override
    import json
    for f in sorted(ROOT.glob('probes/skeleton/*.json')):
        spec = json.loads(f.read_text(encoding='utf-8'))
        added = 0
        for r in reqs:
            mm = re.match(r'^[PF](\d+)_([0-9A-F]{4})$', r['old'].strip(), re.I)
            if mm and int(mm.group(1)) == spec.get('seg'):
                addr = f"{spec['seg']}:{mm.group(2).upper()}"
                ov = spec.setdefault('routines', {}).setdefault(addr, {})
                if not ov.get('name'):
                    ov['name'] = r['new'].strip()
                    added += 1
        if added:
            print(f'{added:5} default-name overrides in {f.relative_to(ROOT)}')
            if write:
                f.write_text(json.dumps(spec, indent=1) + '\n', encoding='utf-8')
    # BP rejects source lines over 127 characters
    for f in sorted(ROOT.glob('src/*.PAS')):
        for i, line in enumerate(f.read_text(encoding='latin-1').splitlines(), 1):
            if len(line) > 126:
                print(f'LONG  {f.relative_to(ROOT)}:{i}: {len(line)} characters (BP limit 127); wrap it')
    # KB: symbols rows named `old` (or at `loc`) take the new name; old name goes to alt
    kp = ROOT / 'kb' / 'symbols.csv'
    krows, nl = read_csv(kp)
    kh = krows[0]
    ci = {c: kh.index(c) for c in kh}
    kb_done = 0
    for r in reqs:
        o, n = r['old'].strip(), r['new'].strip()
        hit = [x for x in krows[1:] if x[ci['name']].upper() == o.upper()]
        if not hit and r.get('loc'):
            hit = [x for x in krows[1:] if x[ci['loc']].upper() == r['loc'].strip().upper()]
        if not hit and r.get('loc'):
            x = [''] * len(kh)
            x[ci['loc']] = r['loc'].strip()
            x[ci['kind']] = 'var' if r['loc'].upper().startswith('DS:') else 'proc'
            x[ci['tier']] = 'PROV'
            krows.append(x)
            hit = [x]
        for x in hit:
            if x[ci['name']] and x[ci['name']].upper() != n.upper():
                prev = f"{x[ci['name']]}({x[ci['tier']] or 'PROV'} S20:tools/rename.py)"
                x[ci['alt']] = '; '.join(a for a in (x[ci['alt']], prev) if a)
            x[ci['name']] = n
            if r.get('type'):
                x[ci['signature']] = r['type']
            if r.get('tier'):
                x[ci['tier']] = r['tier']
            if r.get('evidence'):
                ev = r['evidence'].replace(';', ' /')     # ';' separates sources in the KB
                if not re.match(r'S\d', ev):
                    ev = 'S20:' + ev
                have = [a.strip() for a in x[ci['evidence']].split(';') if a.strip()]
                if ev.strip() not in have:
                    x[ci['evidence']] = ' ; '.join(have + [ev.strip()])
            if r.get('note'):
                x[ci['note']] = r['note']
            kb_done += 1
    # other KB columns and files mention names in free text (signatures, notes, type fields)
    for x in krows[1:]:
        for c in ('signature', 'note'):
            x[ci[c]] = rx.sub(lambda mm: m[mm.group(1).upper()], x[ci[c]])
    if write:
        write_csv(kp, krows, nl)
        for p in ROOT.glob('kb/*.csv'):
            if p.name == 'symbols.csv':
                continue
            t = p.read_bytes().decode('utf-8')
            t2 = rx.sub(lambda mm: m[mm.group(1).upper()], t)
            if t2 != t:
                p.write_bytes(t2.encode('utf-8'))
    print(f'{len(reqs)} renames, {total} source/spec/ledger replacements, {kb_done} KB rows'
          + ('' if write else ' (dry run; --write to apply)'))


if __name__ == '__main__':
    main()
