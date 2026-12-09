#!/usr/bin/env python3
"""capsule.py - compact context packet for one oracle routine (read this instead of exploring).

    python tools/capsule.py SEG:OFF [--end HEX] [--no-asm] [--out FILE]

Prints, for the routine at SEG:OFF of the Jazz oracle:
  * KB name/tier/signature/note of the routine and its unit (kb/symbols.csv);
  * extent (to --end, else the KB/unit-map end if known, else through the first ret/retf);
  * callers: far (NE relocations from every code segment) and near (E8 rel16 in the same segment),
    each with the KB name of the containing routine when known;
  * callees, DS variables read/written, port and interrupt use, all with KB names;
  * prior trials of this routine recorded in build/workers/*/trials.jsonl (hash, class, first diff);
  * the disassembly in rdiff's normalised form (relocated operands named).
Pattern from pop2_recon tools/context.py and pre2_recon tools/graph.py.
"""
from __future__ import annotations

import argparse
import bisect
import csv
import json
import sys
from pathlib import Path

import capstone

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kb  # noqa: E402
import oracle as orc  # noqa: E402
from compare import routine_extent  # noqa: E402
from rdiff import lines  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
CACHE = ROOT / 'build' / 'cache'
PROLOGUES = (bytes.fromhex('5589e5'), bytes.fromhex('558bec'))


def near_calls(ne, seg):
    """{target: [call sites]} for every E8 rel16 found by a linear sweep (cached per oracle)."""
    CACHE.mkdir(parents=True, exist_ok=True)
    p = CACHE / f'nearcalls_{orc.ORACLE_SHA[:8]}_{seg}.json'
    if p.exists():
        return {int(k): v for k, v in json.loads(p.read_text()).items()}
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    data = bytes(ne.segments[seg - 1].data)
    out, pos = {}, 0
    while pos < len(data):
        ins = next(md.disasm(data[pos:pos + 16], pos, 1), None)
        if ins is None:
            pos += 1
            continue
        if ins.bytes[0] == 0xE8 and ins.size == 3:
            t = (pos + 3 + int.from_bytes(ins.bytes[1:3], 'little')) & 0xFFFF
            out.setdefault(t, []).append(pos)
        pos += ins.size
    p.write_text(json.dumps(out))
    return out


def entries(ne, seg):
    """offsets in seg with entry evidence: far-call/reloc targets, near-call targets, frame prologues"""
    out = set(near_calls(ne, seg))
    for sg in ne.segments:
        for r in sg.relocs:
            if r.target_type == 0 and r.a == seg:
                out.add(r.b)
    d = bytes(ne.segments[seg - 1].data)
    for i in range(len(d) - 3):
        if (d[i] == 0xC8 and d[i + 3] == 0) or d[i:i + 3] in PROLOGUES:
            out.add(i)
    return out


def routine_index(K):
    """sorted [(seg, off, name, tier)] of KB procs/labels with numeric locations"""
    rows = []
    for r in K['symbols']:
        loc = r['loc']
        if r['kind'] in ('proc', 'func', 'label') and loc[:1].isdigit() and ':' in loc:
            s, o = loc.split(':')
            rows.append((int(s), int(o[:4], 16), r['name'], r['tier']))
    return sorted(rows)


def owner(idx, seg, off):
    i = bisect.bisect_right(idx, (seg, off, '￿', '')) - 1
    if i >= 0 and idx[i][0] == seg:
        return f'{idx[i][2]}+{off - idx[i][1]:X}' if off != idx[i][1] else idx[i][2]
    return '?'


PASCAL_NEVER = {'cli', 'sti', 'loop', 'in', 'pushad', 'popad', 'lodsb', 'stosb', 'movsb', 'outsb', 'insb', 'pushf'}


def source_form(ne, seg, off, n):
    """Evidence for the original source form (docs/notes/source_forms.md, COMPILER.md BP-FORM)."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    d = bytes(ne.segments[seg - 1].data[off:off + n])
    ins = list(md.disasm(d, off))
    never = sorted({i.mnemonic for i in ins} & PASCAL_NEVER)
    bpdata = any(i.op_str.startswith('bp,') and 'sp' not in i.op_str and i.mnemonic in ('mov', 'xor', 'add', 'shr', 'inc')
                 for i in ins)
    framed = d[:3] in (bytes.fromhex('5589e5'), bytes.fromhex('558bec')) or (d[:1] == bytes.fromhex('c8') and d[3:4] == bytes.fromhex('00'))
    tells = (', '.join(never) + (' +BP as data register' if bpdata else '')) or 'none'
    if not framed:
        return (f'source form: FRAMELESS - not a Pascal routine (every Pascal procedure gets push bp/mov bp,sp, '
                f'BP-FORM): BASM `assembler` procedure, or {{$L}} object code if it lies after the unit init '
                f'(BP-INITEND). Pascal-never instructions: {tells}')
    return (f'source form: framed - Pascal by default; an `assembler` routine only with evidence (Pascal-never '
            f'instructions: {tells}; assembler functions return without a result slot, BP-ASMFN; a Pascal routine '
            f'with an `asm` statement keeps the Pascal frame)')


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('addr')
    ap.add_argument('--end')
    ap.add_argument('--no-asm', action='store_true')
    ap.add_argument('--out')
    a = ap.parse_args(argv)
    ne = orc.load()
    seg, off = orc.parse_addr(a.addr)
    K = kb.load()
    idx = routine_index(K)
    procs = {(int(r['loc'].split(':')[0]), int(r['loc'].split(':')[1][:4], 16)): 1 for r in K['symbols']
             if r['kind'] in ('proc', 'func') and r['loc'][:1].isdigit() and ':' in r['loc']}
    loc = f'{seg}:{off:04X}'
    out = []
    w = out.append
    rows = [r for r in K['symbols'] if r['loc'] == loc]
    for r in rows:
        w(f"KB {r['kind']} {r['name']} [{r['tier']}] unit={r['unit'] or '?'} sig={r['signature'] or '-'} "
          f"alt={r['alt'] or '-'} note={r['note'][:160]}")
    if not rows:
        w(f'KB: no row for {loc} (containing: {owner(idx, seg, off)})')
    ext = routine_extent(ne, seg, off)
    nxt = [o for (s_, o) in procs if s_ == seg and o > off] + [o for o in entries(ne, seg) if o > off]
    nent = min(nxt) if nxt else None
    if a.end:
        end, how = int(a.end, 16), 'given'
    elif nent:
        end, how = nent, f'to next entry evidence (call target/prologue/KB proc); first ret/jmp end at +{ext:X}'
    else:
        end, how = off + ext, 'first ret/jmp end; no later entry evidence'
    n = end - off
    w(f'extent {loc}-{end - 1:04X} ({n} B) [{how}; verify, early returns and shared tails exist]')
    w(source_form(ne, seg, off, n))
    # callers
    far = []
    for sn, s in enumerate(ne.segments, 1):
        for r in s.relocs:
            if r.target_type == 0 and r.a == seg and r.b == off:
                for site in r.sites:
                    far.append(f'{sn}:{site:04X} in {owner(idx, sn, site)}')
    near = [f'{seg}:{x:04X} in {owner(idx, seg, x)}' for x in near_calls(ne, seg).get(off, [])]
    w(f'callers far ({len(far)}): ' + ('; '.join(far[:12]) + (' ...' if len(far) > 12 else '') if far else '-'))
    w(f'callers near ({len(near)}): ' + ('; '.join(near[:12]) + (' ...' if len(near) > 12 else '') if near else '-'))
    L = lines(ne, seg, off, n)
    callees, ds, io = [], {}, set()
    for pos, text, hx in L:
        m = text.split(' ', 1)
        mn, ops = m[0], (m[1] if len(m) > 1 else '')
        if mn in ('call', 'lcall'):
            if ops.startswith('<'):
                callees.append(ops.strip('<>'))
            elif ops.startswith('+'):
                callees.append(f'{seg}:{off + int(ops[1:], 16):04X} (internal)')
            else:
                try:
                    t = int(ops, 16)
                    callees.append(f'{seg}:{t:04X} {owner(idx, seg, t)}')
                except ValueError:
                    callees.append(ops)
        if mn in ('in', 'out', 'int', 'insb', 'outsb', 'insw', 'outsw'):
            io.add(f'{mn} {ops}')
        if 'ptr [0x' in ops and 'ss:' not in ops and 'cs:' not in ops and 'es:' not in ops:
            a0 = ops.index('ptr [0x') + 7
            v = int(ops[a0:].split(']')[0].split('+')[0], 16)
            wr = ops.find(',') > ops.find('ptr [')
            ds.setdefault(v, set()).add('w' if (mn.startswith('mov') and wr) or mn in ('inc', 'dec', 'pop') else 'r')
    w('callees: ' + ('; '.join(dict.fromkeys(callees)) if callees else '-'))
    dsl = []
    for v in sorted(ds):
        r = kb.name_at(K, f'DS:{v:04X}')
        nm = f'{r[0]}[{r[1]}]' if r else ''
        dsl.append(f"DS:{v:04X}{'/' + ''.join(sorted(ds[v]))}{' ' + nm if nm else ''}")
    dsw = any(t.startswith('mov ds,') or t.startswith('pop ds') or t.startswith('lds ') for _, t, _ in L)
    w('DS refs: ' + (', '.join(dsl) if dsl else '-') + (' (WARNING: routine loads DS)' if dsw else ' (assumes DS = DGROUP; MASI asm switches DS in callers)'))
    if io:
        w('io: ' + ', '.join(sorted(io)))
    trials = []
    for p in (ROOT / 'build' / 'workers').glob('*/trials.jsonl'):
        for line in p.read_text(encoding='utf-8').splitlines():
            try:
                t = json.loads(line)
            except ValueError:
                continue
            if t.get('oracle', '').upper() == loc:
                trials.append(f"{p.parent.name}:{t.get('cls')} {t.get('first_diff', '')} h={t.get('hash', '')[:8]}")
    if trials:
        w(f'trials ({len(trials)}): ' + '; '.join(trials[-8:]))
    if not a.no_asm:
        w('asm:')
        for pos, text, hx in L:
            w(f'  +{pos:04X} {text}')
    s = '\n'.join(out)
    if a.out:
        Path(a.out).write_text(s + '\n', encoding='utf-8')
        print(f'capsule {loc}: {len(s)} chars -> {a.out}')
    else:
        print(s)


if __name__ == '__main__':
    main()
