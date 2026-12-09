#!/usr/bin/env python3
"""formcensus.py - hard evidence that a routine is not (only) compiled Pascal (docs/notes/source_forms.md).

    python tools/formcensus.py train            # derive the never-compiled instruction set from the TV corpus
    python tools/formcensus.py census           # every Jazz routine -> research/data/source_forms_census.csv
    python tools/formcensus.py SEG:OFF [LEN]    # one routine, marking the hard evidence

Source form is decided during matching: a routine is compiled Pascal when Pascal source reproduces it, and the
census only says where asm is certain. Hard evidence, each PROVEN:
  * frameless entry: every Pascal routine (except the program body) starts push bp/mov bp,sp or enter (BP-FORM);
  * BP written as data: compiled Pascal never does (0 of ~40k compiled instructions in the corpus);
  * an instruction compiled Pascal never produced: derived by `train` from Borland's Turbo Vision sources plus
    research/formcorpus/PASPROBE.PAS built by the pinned BPC with line numbers (asm-block lines vs Pascal lines).
Without hard evidence the routine is matched in Pascal first; asm only after a recorded failed Pascal trial
(tools/integrate.py checks this). A statistical shape score was tried and rejected: naive Bayes over instruction
bigrams reached 98-99% on held-out TV units but flagged byte-matched Jazz Pascal (U4D) as asm, and missed most
asm once unseen bigrams were made neutral - Jazz idioms differ from Turbo Vision's.
"""
from __future__ import annotations

import argparse
import csv
import json
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / 'tools'))
from ne import NE  # noqa: E402

TV = ROOT / 'build/formcorpus/tv'
RTL = Path(r'C:\tools\bp70\RTL')
MODEL = ROOT / 'research/formcorpus/model.json'
CENSUS = ROOT / 'research/data/source_forms_census.csv'
# Mnemonics that compiled Pascal never produced in the corpus but hand-written lines did: derived by `train` and
# stored in the model ('never'); a routine containing one is not pure compiled Pascal. Hand-picked lists were wrong:
# BPC itself emits xchg (mod), cld/lodsb/rep movsb (string value parameters) and in/out (Port[]).
PASCAL_NEVER: set[str] = set()

NL = chr(10)
_md = None


def md():
    global _md
    if _md is None:
        import capstone
        _md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
    return _md


def norm(i) -> str:
    """Instruction shape: mnemonic + registers + memory addressing form; numbers abstracted."""
    m = i.mnemonic
    if m.startswith(('j', 'call', 'lcall', 'ljmp', 'loop')):
        return m.split()[0] if ('[' not in i.op_str and ' ' not in i.op_str) else m + ' ' + re.sub(r'0x[0-9a-f]+|\d+', 'n', i.op_str)
    ops = re.sub(r'(?<![\w])-?0x[0-9a-f]+|(?<![\w])-?\d+', 'n', i.op_str)
    ops = re.sub(r'\[n\]', '[m]', ops)  # absolute memory operand
    return (m + ' ' + ops).strip()


def code_only(ins, first=False):
    """Drop what follows the last return: the routine's literal pool (BP-LITPOOL) decodes as junk instructions.
    first=True (one source line's code) cuts at the first return: a line ends with at most one."""
    rets = [k for k, i in enumerate(ins) if i.mnemonic in ('ret', 'retf', 'iret')]
    last = (rets[0] if first else rets[-1]) if rets else None
    return ins if last is None else ins[:last + 1]


def bigrams(ins):
    toks = ['^'] + [norm(i) for i in ins] + ['$']
    return list(zip(toks, toks[1:]))


# ---------------------------------------------------------------- corpus

def asm_lines(text: str) -> set[int]:
    """1-based line numbers inside asm..end blocks (comments and strings skipped)."""
    out, inside, depth_c, line = set(), False, None, 1
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == '\n':
            line += 1
            if inside:
                out.add(line)
            i += 1
            continue
        if depth_c:
            if text.startswith(depth_c, i):
                i += len(depth_c)
                depth_c = None
            else:
                i += 1
            continue
        if c == '{':
            depth_c = '}'; i += 1; continue
        if text.startswith('(*', i):
            depth_c = '*)'; i += 2; continue
        if c == "'":
            j = text.find("'", i + 1)
            i = (j + 1) if j >= 0 else n
            continue
        if c.isalpha() or c == '_':
            j = i
            while j < n and (text[j].isalnum() or text[j] in '_@'):
                j += 1
            w = text[i:j].lower()
            if not inside and w == 'asm':
                inside = True
                out.add(line)
            elif inside and w == 'end':
                inside = False
            i = j
            continue
        i += 1
    return out


def corpus():
    """[(unit, label, [instructions])] per line-number record of the TV build."""
    mp = (TV / 'TVALL.MAP').read_text('latin-1')
    ne = NE.load(str(TV / 'TVALL.EXE'))
    recs = []  # (seg, off, unit, line)
    for m in re.finditer(r'Line numbers for (\w+)\((\w+\.PAS)\) segment \w+\r?\n\r?\n(.*?)(?:\r?\n\r?\n)', mp, re.S):
        unit, fname, body = m.group(1), m.group(2), m.group(3)
        if unit == 'TVAll':
            continue
        path = ROOT / 'research/formcorpus' / fname
        labels = asm_lines((path if path.exists() else RTL / fname).read_text('latin-1'))
        for ln, s, o in re.findall(r'(\d+) ([0-9A-F]{4}):([0-9A-F]{4})', body):
            recs.append((int(s, 16), int(o, 16), unit, 'ASM' if int(ln) in labels else 'PAS'))
    segs = {}
    for m in re.finditer(r' ([0-9A-F]{4}):([0-9A-F]{4})\s+([0-9A-F]{4})H\s+(\w+)\s+CODE', mp):
        segs.setdefault(int(m.group(1), 16), []).append((int(m.group(2), 16), int(m.group(2), 16) + int(m.group(3), 16)))
    recs.sort()
    out = []
    for k, (s, o, unit, lab) in enumerate(recs):
        end = next(e for b, e in segs[s] if b <= o < e)
        if k + 1 < len(recs) and recs[k + 1][0] == s:
            end = min(end, recs[k + 1][1])
        data = bytes(ne.segments[s - 1].data[o:end])
        out.append((unit, lab, code_only(list(md().disasm(data, o)), first=True)))
    return out


# ---------------------------------------------------------------- Jazz routines

PREFIXES = {0x26, 0x2E, 0x36, 0x3E, 0x64, 0x65, 0x66, 0x67, 0xF0, 0xF2, 0xF3}


def size_prefix(code):
    """True if the instruction's leading prefix bytes include 66h/67h (32-bit operand or address size)."""
    for b in code:
        if b not in PREFIXES:
            return False
        if b in (0x66, 0x67):
            return True
    return False


def hard_evidence(ins):
    tells = sorted({i.mnemonic for i in ins} & PASCAL_NEVER)
    if any(i.op_str.startswith('bp,') and i.mnemonic in ('mov', 'xor', 'add', 'sub', 'inc', 'shr', 'shl')
           and 'sp' not in i.op_str for i in ins):
        tells.append('BP as data')
    if any(size_prefix(i.bytes) for i in ins):
        tells.append('386 operand/address size (66h/67h)')  # BPC 7 emits 8086/80286 code only ($G+), never 32-bit
    framed = bool(ins) and (norm(ins[0]) == 'enter n, n' or [norm(x) for x in ins[:2]] == ['push bp', 'mov bp, sp']
                            or [norm(x) for x in ins[:3]] == ['push ax', 'push bx', 'push cx'])  # interrupt procedure
    return framed, tells


def classify(ins, main_block=False):
    framed, tells = hard_evidence(ins)
    if not framed and not main_block:
        form, label = 'ASM: frameless, never Pascal', 'PROVEN'
    elif tells:
        form, label = 'ASM present: assembler routine or asm statement (decide by matching, BP-ASMFN)', 'PROVEN'
    else:
        form, label = 'no hard evidence: match in Pascal first', '-'
    return dict(framed=framed, tells=','.join(tells), form=form, label=label)


def routine_code(seg, off, n=None):
    """Oracle instructions of a routine (literal pool after the last return dropped)."""
    if n is None:
        n = next((r[2] for r in jazz_routines() if (r[0], r[1]) == (seg, off)), 0x40)
    ne = NE.load(str(ROOT / 'assets/dos_v1.3_hh94/JAZZ.EXE'))
    return code_only(list(md().disasm(bytes(ne.segments[seg - 1].data[off:off + n]), off)))


def asm_routines(text: str) -> list[str]:
    """Names of routines whose body holds asm (an `assembler` body or an `asm` statement); an asm line belongs to
    the nearest routine header above it."""
    lines = asm_lines(text)
    impl = re.search(r'(?im)^\s*implementation\b', text)
    start = text[:impl.start()].count(NL) + 1 if impl else 1
    heads = [(text[:m.start()].count(NL) + 1, m.group(1)) for m in
             re.finditer(r'(?im)^\s*(?:procedure|function|constructor|destructor)\s+([A-Za-z_][\w.]*)', text)]
    heads = [h for h in heads if h[0] >= start]
    out = []
    for ln in sorted(lines):
        owner = [n for h, n in heads if h <= ln]
        if owner and owner[-1] not in out:
            out.append(owner[-1])
    return out


def jazz_routines():
    um = list(csv.DictReader(open(ROOT / 'research/data/unitmap.csv', newline='')))

    def owner(seg, off):
        for u in um:
            if u['seg'] == str(seg) and int(u['start'], 16) <= off <= int(u['end'], 16):
                return u
        return None
    for r in csv.DictReader(open(ROOT / 'research/data/routines.csv', newline='')):
        seg, off, n = int(r['seg']), int(r['entry'], 16), int(r['len'])
        u = owner(seg, off)
        yield seg, off, n, r['frame'], (u['unit_id'] if u else '?'), (u['kind'] if u else '?')


def load_model():
    model = json.loads(MODEL.read_text())
    PASCAL_NEVER.update(model['never'])
    return model


def main(argv=None):
    ap = argparse.ArgumentParser()
    ap.add_argument('cmd')
    ap.add_argument('length', nargs='?')
    a = ap.parse_args(argv)
    if a.cmd == 'train':
        ch = corpus()
        mn = {lab: Counter(i.mnemonic for _, l_, ins in ch if l_ == lab for i in ins) for lab in ('ASM', 'PAS')}
        bp = sum(1 for _, l_, ins in ch if l_ == 'PAS' for i in ins if i.op_str.startswith('bp,') and 'sp' not in i.op_str)
        model = {'never': sorted(m for m in mn['ASM'] if m not in mn['PAS']),
                 'corpus': {lab: sum(c.values()) for lab, c in mn.items()}, 'pascal_bp_writes': bp}
        print(f"{len(ch)} line records; instructions {model['corpus']}; BP written by compiled Pascal: {bp}")
        print('never in compiled Pascal, seen in asm:', {m: mn['ASM'][m] for m in model['never']})
        MODEL.parent.mkdir(parents=True, exist_ok=True)
        MODEL.write_text(json.dumps(model, indent=1, sort_keys=True) + NL)
        return
    load_model()
    if a.cmd == 'census':
        ne = NE.load(str(ROOT / 'assets/dos_v1.3_hh94/JAZZ.EXE'))
        rows = []
        for seg, off, n, frame, unit, kind in jazz_routines():
            ins = code_only(list(md().disasm(bytes(ne.segments[seg - 1].data[off:off + n]), off)))
            rows.append(dict(loc=f'{seg}:{off:04X}', len=n, unit=unit, kind=kind,
                             **classify(ins, main_block=unit == 'MAIN' and off == 2)))
        with open(CENSUS, 'w', newline='') as f:
            w = csv.DictWriter(f, fieldnames=list(rows[0]))
            w.writeheader()
            w.writerows(rows)
        agg = defaultdict(Counter)
        for r in rows:
            agg[r['kind']][r['form'].split(':')[0]] += r['len']
        for k, v in agg.items():
            print(k, dict(v))
        print('wrote', CENSUS.relative_to(ROOT))
        return
    seg, off = (int(x, 16) for x in a.cmd.split(':'))
    ins = routine_code(seg, off, int(a.length, 16) if a.length else None)
    print(json.dumps(classify(ins)))
    for x in ins:
        flag = ' <never in compiled Pascal' if x.mnemonic in PASCAL_NEVER else ''
        if x.op_str.startswith('bp,') and 'sp' not in x.op_str:
            flag = ' <BP as data'
        print(f'  {x.address:04X} {x.mnemonic} {x.op_str}{flag}')


if __name__ == '__main__':
    main()
