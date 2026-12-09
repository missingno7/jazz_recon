import sys, re, difflib, csv, json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import capstone
from oracle import load
md = capstone.Cs(capstone.CS_ARCH_X86, capstone.CS_MODE_16)
_exe = (ROOT / 'assets' / 'universal game editor' / 'LBM.EXE').read_bytes()
lbm = _exe[int.from_bytes(_exe[8:10], 'little') * 16:]   # MZ load image (header paragraphs skipped)
ne = load()
def norm(i):
    op = re.sub(r'0x[0-9a-f]+', 'I', i.op_str)
    op = re.sub(r'\[[^\]]*\]', 'M', op)
    m = i.mnemonic
    return m + ' ' + op
def dis(data, start, n):
    return [i for i in md.disasm(data[start:start + n], start)]
def lbm_seq(off, n): return dis(lbm, 0x870 + off, n)
def jz_seq(seg, off, n): return dis(ne.segments[seg - 1].data, off, n)
def cmp(a, b, label):
    ta = [norm(i) for i in a]; tb = [norm(i) for i in b]
    sm = difflib.SequenceMatcher(None, ta, tb, autojunk=False)
    r = sm.ratio()
    blocks = sum(bl.size for bl in sm.get_matching_blocks())
    print(f'{label}: lbm {len(ta)} insns, jazz {len(tb)} insns, ratio {r:.3f}, matched {blocks}')
    return r, len(ta), len(tb), blocks
res = {}
res['Palette'] = cmp(lbm_seq(0x0, 0x2e), jz_seq(6, 0x2766, 0x2e), 'Palette')
res['SetPage'] = cmp(lbm_seq(0x30, 0x1f), jz_seq(6, 0x2794, 0x1d), 'SetPage')
res['FileExist'] = cmp(lbm_seq(0x4f, 0x78), jz_seq(6, 0x3c84, 0x53), 'FileExist')
# SetUpMode screens loop: lbm 0x13f..0x175 vs jazz 1:2d70.. 2e3f minus
a = [i for i in lbm_seq(0xd6, 0xda) if 0x0124 <= i.address-0x870 <= 0x17d]
b = [i for i in jz_seq(1, 0x2d70, 0xd0) if i.address <= 0x2e3f]
res['SetUpMode_loop'] = cmp(a, b, 'SetUpMode loop')
json.dump(res, open(ROOT / 'build' / 'lbm_pairs_sim.json', 'w'))
