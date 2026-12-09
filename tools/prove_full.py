"""Ledger proof `full`: the ranges only the whole-program build covers.

    python tools/prove_full.py [--out build/full_proof]

Builds JAZZ.EXE from src/ alone (tools/build_full.py, fresh directory) and compares, byte for byte with the oracle:
  - the linker's segment-number word at offset 0 of code segments 1-10 (category header);
  - the DGROUP initialised image (segment 11) outside the Globals typed constants, which its own unit proof
    covers: the typed constants of every other unit, laid out by the link (category data).
Prints {"results": [...]} like every prove_*.py; a range that differs is reported as DIFF.
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import oracle as orc  # noqa: E402
from ne import NE  # noqa: E402

DGROUP = 11
U6_3CD7_CONSTS = (0x0AF0, 2862)      # config/ledger/u6_3cd7.json "Globals typed constants"


def ranges(seg11_len):
    out = [(f'segment-number word {s}', s, 0, 2, 'header') for s in range(1, 11)]
    lo, n = U6_3CD7_CONSTS
    out.append(('DGROUP typed constants before Globals', DGROUP, 0, lo, 'data'))
    out.append(('DGROUP typed constants after Globals', DGROUP, lo + n, seg11_len - lo - n, 'data'))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--out', default=str(ROOT / 'build' / 'full_proof'))
    a = ap.parse_args()
    p = subprocess.run([sys.executable, str(ROOT / 'tools' / 'build_full.py'), '--out', a.out], cwd=ROOT,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    if p.returncode:
        sys.stderr.write(p.stderr.decode('latin-1')[-1500:])
        raise SystemExit(1)
    built = NE(Path(p.stdout.decode().strip().splitlines()[-1]).read_bytes())
    orig = orc.load()
    res = []
    for name, seg, off, n, cat in ranges(len(orig.segments[DGROUP - 1].data)):
        b = built.segments[seg - 1].data[off:off + n]
        o = orig.segments[seg - 1].data[off:off + n]
        res.append(dict(name=name, oracle=f'{seg}:{off:04X}', length=n, category=cat,
                        **{'class': 'STRICT EXACT' if b == o and len(b) == n else 'DIFF'}))
    print(json.dumps(dict(results=res), indent=1))


if __name__ == '__main__':
    main()
