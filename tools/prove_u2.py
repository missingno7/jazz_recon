"""Proof for the matched routines of Jazz unit Menus (JAZZ.EXE seg 2, 0002-7ABA) built in its SKELETON.

tools/skeleton.py composes src/MENUS.PAS (matched routines, oracle order) with size-exact harness-only stubs for
every other routine (probes/skeleton/u2.json), builds it at 2:0002 with tools/harness.py and verifies every stub
byte for byte at its oracle entry. Each matched routine (with its literal pool) is then compared strictly; the
other matched routines are peers, System is bound as a whole, landed foreign routines by MAP publics (spec
`bind`, verified in the same build). A near call into a stub stays "identity unproven" (PARTIAL): the caller's
bytes depend on the stub's declaration until the callee is matched.

    python tools/prove_u2.py [--work DIR] [--files DIR]   (--files: read src/, probes/, tools/ copies from DIR)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
_args = sys.argv
_base = Path(_args[_args.index('--files') + 1]).resolve() if '--files' in _args else ROOT
sys.path.insert(0, str(ROOT / 'tools'))
if (_base / 'tools' / 'skeleton.py').is_file():
    sys.path.insert(0, str(_base / 'tools'))
from compare import Binding  # noqa: E402  (first: a --files copy of compare.py wins)
import compare as _compare  # noqa: E402
if not hasattr(_compare, '_near_exits'):
    raise SystemExit('prove_u2 needs the near-call identity rule in tools/compare.py (skeleton stubs would pass as STRICT)')
import bpc  # noqa: E402
import harness  # noqa: E402
import skeleton  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/skeleton/u2.json'


def main():
    work = Path(_args[_args.index('--work') + 1]) if '--work' in _args else ROOT / 'build/proof/u2'
    work = work.resolve()
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    pick = lambda x: (_base / x) if (_base / x).is_file() else ROOT / x  # noqa: E731
    spec = json.loads(pick(SPEC).read_text(encoding='utf-8'))
    extra = []
    for asm in spec.get('objects', []):          # {$L} objects of real dependencies (e.g. MASI)
        a = bpc.tasm(pick(asm), options=('/ml', '/m'), out=work / 'obj')
        if not a.ok:
            raise SystemExit('assembly failed:\n' + a.log)
        extra.append(a.exe)
    spec['harness'] = dict(spec['harness'], sources=[str(pick(x)) for x in spec['harness'].get('sources', [])])
    src = pick(spec['source']).read_text(encoding='latin-1')
    h, rep = skeleton.build(spec, src, work / 'skel', extra=extra, harness_mod=harness)
    if not rep['ok']:
        raise SystemExit(f"skeleton layout not verified: {json.dumps(rep)[:2000]}")
    mods, pubs = harness.mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    for b in spec.get('bind', []):               # landed foreign routines, each verified in this build
        (bseg, boff), = pubs[b['public'].upper()]
        oseg, oent = b['oracle'].split(':')           # the public's oracle entry
        _, ofrom = b.get('from', b['oracle']).split(':')   # range start (literal pool / object start)
        start = boff - (int(oent, 16) - int(ofrom, 16))
        bind.append(Binding(bseg, start, int(b['length']), int(oseg), int(ofrom, 16)))
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    rs, _, _ = skeleton.analyse(spec)
    matched = set(rep['source'])
    seg = int(spec['seg'])
    ranges = []
    for r in rs:
        rname = (spec['routines'].get(f'{seg}:{r.entry:04X}', {}).get('name') or f'P{seg}_{r.entry:04X}')
        if rname in matched or (r.entry == int(spec['init'], 0) and rep.get('init_source')):
            ranges.append((rname, f'{seg}:{r.start:04X}', r.end + 1 - r.start))
    peers = [(a, a, n) for _, a, n in ranges]
    results = [check(h.exe, a, a, n, lib=lib, bind=bind, name=f"{spec['unit']}.{name}",
                     peers=[p for p in peers if p[0] != a]) for name, a, n in ranges]
    emit(results)
    print(f"skeleton: {rep['stubs_verified']} stubs verified, module {rep['module']}", file=sys.stderr)


if __name__ == '__main__':
    main()
