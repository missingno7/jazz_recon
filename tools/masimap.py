#!/usr/bin/env python3
"""masimap.py - MASI-specific correspondence between Jazz seg 9 and EPICTEST PLAY2/CONVERT.

Builds on routinemap.py:
  * treats the real-mode linker's intra-segment call form `push cs; call near`
    as equivalent to the protected-mode `call far` (9A + fixup);
  * pairs routines by structural matching and then propagates pairs through
    aligned call sites (callee of a matched call = matched callee);
  * classifies every Jazz routine in the range and lists the witness routines
    left unpaired (candidates for routines dropped by Jazz's smart linker).

Usage: python tools/masimap.py [--lo 21db --hi 375f] [--report OUT.md]
"""
import argparse
import collections
import difflib
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import routinemap as rm  # noqa: E402

JAZZ = 'assets/dos_v1.3_hh94/JAZZ.EXE'
PLAY2 = 'research/reference/epictest/x/PLAY2.EXE'
CONVERT = 'research/reference/epictest/x/CONVERT.EXE'
ORDER = ['EXACT', 'RELOC', 'OPERAND', 'NEAR', 'PARTIAL', 'NONE']


def far_target_ne(blob, o):
    """Target of the 9A at offset o in an NE blob, from the relocation table."""
    return blob.fixups.get(o + 1)


def ne_fixups(path, seg):
    b, r = rm.ne_parse(path)
    out = {}
    for x in r['segments'][seg - 1]['relocs']:
        if x['tgt'] == 'INTERNALREF':
            out[x['off']] = (x['a'], x['b'])
        else:
            out[x['off']] = (x['tgt'], x['a'], x['b'])
    return out


def ctoks(blob, lo, hi):
    """routinemap tokens with call-form canonicalisation; keeps call targets."""
    t = rm.tokens(blob, lo, hi)
    out = []
    k = 0
    while k < len(t):
        o, raw, rn, on, txt = t[k]
        if raw[:1] == b'\x0e' and k + 1 < len(t) and t[k + 1][1][:1] == b'\xe8':
            o2, raw2 = t[k + 1][0], t[k + 1][1]
            tgt = (o2 + 3 + struct.unpack_from('<h', raw2, 1)[0]) & 0xFFFF
            out.append((o, raw + raw2, b'CALLF', b'CALLF', f"call far(cs) {tgt:04x}", ('near', tgt)))
            k += 2
            continue
        if raw[:1] == b'\x9a':
            tg = None
            if hasattr(blob, 'fixups'):
                tg = blob.fixups.get(o + 3) or blob.fixups.get(o + 1)
            else:
                off, seg = struct.unpack_from('<HH', raw, 1)
                tg = ('mz', seg, off)
            out.append((o, raw, b'CALLF', b'CALLF', txt, tg))
            k += 1
            continue
        out.append((o, raw, rn, on, txt, None))
        k += 1
    return out


def classify(A, B):
    for level, idx in (('EXACT', 1), ('RELOC', 2), ('OPERAND', 3)):
        if [x[idx] for x in A] == [x[idx] for x in B]:
            return level, 1.0, []
    sm = difflib.SequenceMatcher(None, [x[3] for x in A], [x[3] for x in B], autojunk=False)
    r = sm.ratio()
    d = [(tag, A[i1:i2], B[j1:j2]) for tag, i1, i2, j1, j2 in sm.get_opcodes() if tag != 'equal']
    return ('NEAR' if r >= 0.85 else 'PARTIAL' if r >= 0.5 else 'NONE'), r, d, sm


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--lo', default='21db')
    ap.add_argument('--hi', default='375f')
    ap.add_argument('--report')
    a = ap.parse_args()
    lo, hi = int(a.lo, 16), int(a.hi, 16)
    J = rm.load_ne(JAZZ, 9)
    J.fixups = ne_fixups(JAZZ, 9)
    P = {b.label: b for b in rm.load_mz(PLAY2)}
    C = {b.label: b for b in rm.load_mz(CONVERT)}
    W = list(P.values()) + list(C.values())
    jr = rm.routines(J, lo, hi)
    jt = {s: ctoks(J, s, e) for s, e in jr}
    wr = {(b.label, s): (b, s, e, ctoks(b, s, e)) for b in W if not b.label.endswith(('03cb', '07e3'))
          for s, e in rm.routines(b)}
    pairs = {}
    # pass 1: structural best match per Jazz routine
    for s, e in jr:
        best = None
        for key, (b, ws, we, tb) in wr.items():
            ta = jt[s]
            if abs(len(tb) - len(ta)) > max(len(ta), len(tb)) * 0.6 + 3:
                continue
            res = classify(ta, tb)
            rank = (ORDER.index(res[0]), -res[1], 0 if b.label.startswith('PLAY2') else 1)
            if best is None or rank < best[0]:
                best = (rank, key, res)
        if best and best[2][0] != 'NONE':
            pairs[s] = (best[1], best[2])
    # pass 2: propagate through aligned far calls (Jazz) / call far(cs) (PLAY2)
    callpairs = collections.defaultdict(collections.Counter)
    for s, (key, res) in pairs.items():
        if res[0] in ('EXACT', 'RELOC', 'OPERAND'):
            A, B = jt[s], wr[key][3]
            seq = list(zip(A, B))
        else:
            sm = res[3]
            A, B = jt[s], wr[key][3]
            seq = [(A[bl.a + k], B[bl.b + k]) for bl in sm.get_matching_blocks() for k in range(bl.size)]
        for x, y in seq:
            if x[5] and y[5] and isinstance(x[5], tuple) and x[5][0] == 9 and y[5][0] == 'near':
                callpairs[x[5][1]][(key[0], y[5][1])] += 1
    lines = []
    out = lines.append
    out(f"| Jazz | bytes | insns | class | ratio | witness | w.bytes | via |")
    out("|---|---:|---:|---|---:|---|---:|---|")
    paired_w = set()
    rows = []
    for s, e in jr:
        via = 'shape'
        if s in pairs:
            key, res = pairs[s]
            cls, r = res[0], res[1]
        else:
            key, cls, r = None, 'NONE', 0.0
        cp = callpairs.get(s)
        if cp:
            (lab, wt), n = cp.most_common(1)[0]
            ck = (lab, wt)
            if ck in wr and (key is None or ORDER.index(cls) >= 3) and ck != key:
                res = classify(jt[s], wr[ck][3])
                if key is None or res[1] > r:
                    key, cls, r, via = ck, res[0], res[1], f'call-site ({n})'
        if key:
            paired_w.add(key)
        rows.append((s, e, key, cls, r, via))
        b = wr[key][0] if key else None
        out(f"| 9:{s:04x} | {e - s} | {len(jt[s])} | {cls} | {r:.3f} | "
            f"{(b.name(key[1]) if key else '—')} | {(wr[key][2] - key[1]) if key else ''} | {via if key else ''} |")
    cnt = collections.Counter(r[3] for r in rows)
    out('')
    out('Summary: ' + ', '.join(f'{k} {cnt[k]}' for k in ORDER if cnt[k]))
    out('')
    out('Witness routines in the MASI segments without a Jazz partner:')
    for (lab, ws), (b, _, we, tb) in sorted(wr.items()):
        if lab not in ('PLAY2@0126',) or (lab, ws) in paired_w:
            continue
        callers = [f"9:{js:04x}" for js, cc in callpairs.items() for (l2, t2) in cc if (l2, t2) == (lab, ws)]
        out(f"- {b.name(ws)} ({we - ws} B, starts `{tb[0][4] if tb else ''}`)"
            + (f" — called where Jazz calls {', '.join(callers)}" if callers else ''))
    text = '\n'.join(lines)
    print(text)
    if a.report:
        open(a.report, 'w', encoding='utf-8').write(text + '\n')


if __name__ == '__main__':
    main()
