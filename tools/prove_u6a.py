"""Proof for the Jazz unit U6A (JAZZ.EXE 6:2222-23DA: RLE chunk reader, chunky-to-planar blit).

Builds probes/harness/u6a.json (src/U6A.PAS at 6:2222, RowOfs at DS:079C) with the real units U6_2CB1, U6_3CD7 and U7B as
dependencies (stubs only for the owners of data U6_2CB1 reads) and compares every routine strictly (tools/compare.py).
System is bound as a whole; the callees SelectAllPlanes, SelectPlane, ReadBlock and SeekPos are bound to their
oracle ranges (each proven by its own ledger area u6_2cb1 / u6_3cd7).

    python tools/prove_u6a.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'harness.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u6a.json'
ROUTINES = [  # name, oracle offset in seg 6, length
    ('SkipRleChunk', 0x2222, 57),
    ('ReadRleChunk', 0x225B, 89),
    ('BlitToPlanes.Step', 0x22B4, 206),
    ('BlitToPlanes', 0x2382, 89),
]


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u6a'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    spec['sources'] = [str((base / x) if (base / x).is_file() else ROOT / x) for x in spec['sources']]
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    for pub, n, ooff in (('SELECTALLPLANES', 8, 0x266B), ('SELECTPLANE', 22, 0x26DE),
                         ('READBLOCK', 92, 0x3B77), ('SEEKPOS', 77, 0x3BD3)):
        bseg, boff = pubs[pub][0]
        bind.append(Binding(bseg, boff, n, 6, ooff))
    ranges = [(f'6:{off:04X}', f'6:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U6A.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
