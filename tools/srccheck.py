"""Source-tree consistency: compile every landed unit in src/ together, against the other landed units only.

    python tools/srccheck.py [--out build/srccheck]

Proofs build each unit in its own harness (with stubs and copies), so src/ as a whole can drift: a rename in one
unit or a stale declaration can leave another landed unit that no longer compiles against the real owner. This
check builds a driver program that `uses` every src unit whose `uses` clause names only src units and stock units;
TASM objects ({$L}) are assembled first. Units that depend on a unit not yet in src/, and skeleton units (their
stubs exist only in the generated copy; probes/skeleton/*.json), are listed as skipped. Exit 1 on a compile error.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402

STOCK = {'SYSTEM', 'CRT', 'DOS', 'WINAPI', 'STRINGS', 'WINDOS', 'OBJECTS'}


def uses_of(text: str) -> list[str]:
    t = re.sub(r'\{[^}]*\}|\(\*.*?\*\)', ' ', text, flags=re.S)      # comments out
    return [u.strip().upper() for m in re.finditer(r'(?is)\buses\b([^;]*);', t) for u in m.group(1).split(',')]


def main(argv=None) -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=str(ROOT / 'build' / 'srccheck'))
    a = ap.parse_args(argv)
    src = {p.stem.upper(): p for p in (ROOT / 'src').glob('*.PAS')}
    src = {u: p for u, p in src.items() if not p.read_text('latin-1').lstrip().lower().startswith('program')}
    skel = set()                                     # skeleton units whose spec still declares harness stubs
    for p in (ROOT / 'probes' / 'skeleton').glob('*.json'):
        h = json.loads(p.read_text(encoding='utf-8')).get('harness', {})
        if any(st.get('routines') for st in h.get('stubs', [])):
            skel.add(p.stem.upper())
    deps = {u: uses_of(p.read_text('latin-1')) for u, p in src.items()}
    ok = {u for u in src if u not in skel}
    changed = True
    while changed:                                   # drop units that (transitively) need a missing owner
        changed = False
        for u in sorted(ok):
            missing = [d for d in deps[u] if d not in ok and d not in STOCK]
            if missing:
                ok.discard(u)
                print(f'skip {u}: needs {", ".join(missing)}')
                changed = True
    for u in sorted(skel & set(src)):
        print(f'skip {u}: skeleton unit (stubs exist only in the generated copy)')
    out = Path(a.out)
    objs = []
    for asm in sorted((ROOT / 'src').glob('*.ASM')):
        r = bpc.tasm(asm, options=('/ml', '/m'), out=out / ('tasm_' + asm.stem))
        if not r.ok:
            print(f'srccheck: TASM {asm.name} failed:{chr(10)}{r.log[-800:]}')
            return 1
        objs.append(r.exe)
    done_ranges = covered()
    kbloc = {}
    for row in csv.DictReader(open(ROOT / 'kb' / 'symbols.csv', encoding='utf-8')):
        kbloc.setdefault(row['name'].upper(), row['loc'])
    good, waiting, failed = [], {}, {}
    for u in topo(ok, deps):
        bad = [d for d in deps[u] if d in waiting or d in failed]
        if bad:
            waiting[u] = f'needs {", ".join(bad)}'
            continue
        drv = out / 'drv' / u
        drv.mkdir(parents=True, exist_ok=True)
        m = drv / 'SRCCHECK.PAS'
        m.write_text(f'program SrcCheck;\r\nuses {u};\r\nbegin\r\nend.\r\n', encoding='latin-1')
        r = bpc.compile_pas([m, *[src[x] for x in ok], *objs], main='SRCCHECK.PAS', out=out / 'bpc' / u)
        lines = r.log.splitlines()
        err = next((i for i, l in enumerate(lines) if 'Error' in l), None)
        if err is None and r.ok:
            good.append(u)
            continue
        msg = ' | '.join(l.strip() for l in lines[err:err + 3]) if err is not None else r.log[-300:]
        ident = None
        if err is not None and 'Unknown identifier' in lines[err] and err + 2 < len(lines):
            col = lines[err + 2].find('^')
            m2 = re.match(r'[A-Za-z_][\w]*', lines[err + 1][col:]) if col >= 0 else None
            ident = m2.group(0) if m2 else None
        loc = kbloc.get((ident or '').upper())
        if loc and ':' in loc and not loc.startswith('DS') and not in_ranges(loc, done_ranges):
            waiting[u] = f'calls {ident} ({loc}), not reconstructed yet'
        else:
            failed[u] = msg
    for u, why in waiting.items():
        print(f'wait {u}: {why}')
    for u, why in failed.items():
        print(f'FAIL {u}: {why}')
    print(f'srccheck: {"FAIL" if failed else "OK"} ({len(good)} units compile against src/: {" ".join(good)}; '
          f'{len(waiting)} waiting)')
    return 1 if failed else 0


def topo(units, deps):
    seen, out = set(), []

    def visit(u):
        if u in seen:
            return
        seen.add(u)
        for d in deps[u]:
            if d in units:
                visit(d)
        out.append(u)
    for u in sorted(units):
        visit(u)
    return out


def covered():
    rng = []
    for p in (ROOT / 'config' / 'ledger').glob('*.json'):
        for e in json.loads(p.read_text(encoding='utf-8'))['entries']:
            sg, of = e['oracle'].split(':')
            rng.append((int(sg), int(of, 16), int(of, 16) + int(e['length'])))
    return rng


def in_ranges(loc, rng):
    sg, of = loc.split(':')
    sg, of = int(sg), int(of, 16)
    return any(s == sg and a <= of < b for s, a, b in rng)


if __name__ == '__main__':
    sys.exit(main())
