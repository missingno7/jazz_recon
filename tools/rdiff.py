#!/usr/bin/env python3
"""rdiff.py - compact instruction diff of a built range against the oracle (token-cheap trial feedback).

    python tools/rdiff.py BUILT.EXE BSEG:OFF OSEG:OFF LEN [-C 2] [--max-hunks 6] [--all] [--seg B=O ...]

Both ranges are disassembled linearly and aligned instruction by instruction (difflib on normalised text).
Relocated operands print as their target (`<10:0E89 SStore>`, `<KERNEL.184>`) with names from kb/symbols.csv;
built internal targets inside the compared range are shown relative to the range start (`<+01A2>`) on both
sides, so a code-relative difference shows only when it is real. Only differing hunks with C lines of
context are printed, then one summary line: `SAME` or `DIFF n_ins_diff first=+XXXX`.
Use it after compare.py/proofkit report MISMATCH instead of dumping both disassemblies.

Trial journal: `--log build/workers/NAME/trials.jsonl --change "what you changed"` appends one line
(oracle, change, hash of the normalised built range, result, first diff, n) and prints `REPEAT of trial K`
when the same output was already produced: that source change had no effect, do not explore around it.
tools/capsule.py shows these journals for a routine.
"""
from __future__ import annotations

import argparse
import difflib
import hashlib
import json
import time
import sys
from pathlib import Path

import capstone

sys.path.insert(0, str(Path(__file__).resolve().parent))
import oracle as orc  # noqa: E402
from ne import NE  # noqa: E402

_names = None


def kbname(loc):
    global _names
    if _names is None:
        _names = {}
        try:
            import kb
            for r in kb.load()['symbols']:
                _names.setdefault(r['loc'], r['name'])
        except Exception:  # noqa: BLE001 - names are a convenience
            pass
    return _names.get(loc, '')


def relocmap(ne: NE, seg: int, off: int, n: int, base: int, segmap=None):
    out, segmap = {}, segmap or {}
    for r in ne.segments[seg - 1].relocs:
        for s in r.sites:
            if off <= s < off + n:
                if r.target_type == 0:
                    if r.a == seg and off <= r.b < off + n:
                        t = f'+{r.b - off:04X}'
                    else:
                        loc = f'{segmap.get(r.a, r.a)}:{r.b:04X}'
                        t = (loc + ' ' + kbname(loc)).strip()
                elif r.target_type in (1, 2):
                    mod = ne.modules[r.a - 1].upper()
                    loc = f'{mod}.{r.b}' if r.target_type == 1 else f'{mod}.{ne.imp_name(r.b)}'
                    t = (loc + ' ' + kbname(loc)).strip()
                else:
                    t = f'os{r.a}:{r.b}'
                out[s] = t
    return out


def lines(ne: NE, seg: int, off: int, n: int, segmap=None):
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    data = bytes(ne.segments[seg - 1].data[off:off + n])
    rel = relocmap(ne, seg, off, n, off, segmap)
    out, pos = [], 0
    while pos < len(data):
        ins = next(md.disasm(data[pos:pos + 16], off + pos, 1), None)
        if ins is None:
            out.append((pos, f'db {data[pos]:02X}', f'{data[pos]:02X}'))
            pos += 1
            continue
        sites = [rel[s] for s in range(ins.address, ins.address + ins.size) if s in rel]
        ops = ins.op_str
        if sites:
            text = f'{ins.mnemonic} <{sites[0]}>' + (f' <{sites[1]}>' if len(sites) > 1 else '')
        else:
            # near branches/calls: show the target relative to the range start (layout independent)
            if ins.mnemonic.startswith(('j', 'call', 'loop')) and ops.startswith('0x'):
                tgt = int(ops, 16)
                ops = f'+{tgt - off:04X}' if off <= tgt < off + n else f'{tgt:04X}'
            text = f'{ins.mnemonic} {ops}'.strip()
        out.append((pos, text, ins.bytes.hex()))
        pos += ins.size
    return out


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('built')
    ap.add_argument('baddr')
    ap.add_argument('oaddr')
    ap.add_argument('length', type=lambda x: int(x, 0))
    ap.add_argument('-C', type=int, default=2)
    ap.add_argument('--max-hunks', type=int, default=6)
    ap.add_argument('--all', action='store_true', help='print every hunk')
    ap.add_argument('--seg', action='append', default=[], metavar='B=O',
                    help='built segment B corresponds to oracle segment O (auto-DS is mapped by default)')
    ap.add_argument('--log', help='append this trial to a worker trials.jsonl journal')
    ap.add_argument('--change', default='', help='one-line description of the source change (with --log)')
    a = ap.parse_args(argv)
    b = NE.load(a.built)
    o = orc.load()
    bs, bo = orc.parse_addr(a.baddr)
    os_, oo = orc.parse_addr(a.oaddr)
    segmap = {b.auto_ds: o.auto_ds}
    for x in a.seg:
        k, v = x.split('=')
        segmap[int(k)] = int(v)
    L = lines(b, bs, bo, a.length, segmap)
    R = lines(o, os_, oo, a.length)
    sm = difflib.SequenceMatcher(None, [x[1] for x in L], [x[1] for x in R], autojunk=False)
    hunks = [g for g in sm.get_grouped_opcodes(a.C)]
    ndiff, first = 0, None
    for g in hunks:
        for tag, i1, i2, j1, j2 in g:
            if tag != 'equal':
                ndiff += max(i2 - i1, j2 - j1)
                if first is None:
                    first = R[j1][0] if j1 < len(R) else (L[i1][0] if i1 < len(L) else a.length)
    shown = hunks if a.all else hunks[:a.max_hunks]
    for g in shown:
        print('@@')
        for tag, i1, i2, j1, j2 in g:
            if tag == 'equal':
                for k in range(i1, i2):
                    print(f'  +{L[k][0]:04X}  {L[k][1]}')
                continue
            for k in range(i1, i2):
                print(f'- +{L[k][0]:04X}  {L[k][1]:42s} [{L[k][2]}]')
            for k in range(j1, j2):
                print(f'+ +{R[k][0]:04X}  {R[k][1]:42s} [{R[k][2]}]')
    if len(hunks) > len(shown):
        print(f'... {len(hunks) - len(shown)} more hunks (--all)')
    summary = 'SAME' if not ndiff else f'DIFF {ndiff} ins in {len(hunks)} hunks, first=+{first:04X} (- built, + oracle)'
    if a.log:
        h = hashlib.sha256('\n'.join(x[1] for x in L).encode()).hexdigest()[:16]
        log = Path(a.log)
        prev = [json.loads(x) for x in log.read_text(encoding='utf-8').splitlines() if x.strip()] if log.exists() else []
        oloc = f'{os_}:{oo:04X}'
        same = [k for k, t in enumerate(prev, 1) if t.get('oracle') == oloc and t.get('hash') == h]
        log.parent.mkdir(parents=True, exist_ok=True)
        with log.open('a', encoding='utf-8') as f:
            f.write(json.dumps({'t': time.strftime('%H:%M:%S'), 'oracle': oloc, 'len': a.length, 'change': a.change,
                                'hash': h, 'cls': 'SAME' if not ndiff else 'DIFF', 'n': ndiff,
                                'first_diff': '' if not ndiff else f'+{first:04X}'}) + '\n')
        n = len(prev) + 1
        summary += f'  [trial {n}' + (f'; REPEAT of trial {same[0]} - change had no effect]' if same else ']')
    print(summary)
    return 0 if not ndiff else 1


if __name__ == '__main__':
    sys.exit(main())
