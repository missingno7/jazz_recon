"""Compare the argument push sequence before each MASI far call: probe build vs oracle call sites.
Memory displacements/DS offsets are masked (probe globals are not anchored); everything else is compared exactly
(opcode bytes shape via text; push widths; register use; immediates of push/mov)."""
import sys, re
from pathlib import Path as _P
ROOT=_P(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import oracle as orc, capstone
from ne import NE
from pathlib import Path
md=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_16)
STOP=('j','call','lcall','ret','retf','lret','loop')
def norm(i):
    t=f"{i.mnemonic} {i.op_str}"
    t=re.sub(r'\[(?:0x[0-9a-f]+|0x[0-9a-f]+ )\]','[M]',t)          # [disp16]
    t=re.sub(r'(\[(?:bx|si|di|bp)(?: [+-] (?:bx|si|di|bp))?) [+-] (?:0x)?[0-9a-f]+\]',r'\1+D]',t)
    t=re.sub(r'\[(bp|si|di|bx)\b[^\]]*\]',lambda m:m.group(0),t)
    # di/bx + disp (array base) masked
    t=re.sub(r'\[di \+ 0x[0-9a-f]+\]','[di+D]',t)
    t=re.sub(r'(mov di, )0x[0-9a-f]{2,4}$',r'\1ADDR',t)
    t=re.sub(r'(add di, )0x[0-9a-f]{2,4}$',r'\1ADDR',t)
    return t
def window(data,call,maxb=40):
    best=None
    for st in range(max(0,call-maxb),call-1):
        ins=list(md.disasm(data[st:call+5],st))
        if ins and ins[-1].address==call and ins[-1].mnemonic=='lcall':
            best=ins;break
    seq=[]
    for i in reversed(best[:-1]):
        if i.mnemonic.startswith(STOP) : break
        seq.append(i)
    return [norm(i) for i in reversed(seq)]
def sites_of(ne,targets_fn):
    out={}
    for sn,s in enumerate(ne.segments,1):
        for r in s.relocs:
            if r.target_type==0:
                nm=targets_fn(r)
                if nm:
                    for site in r.sites: out.setdefault(nm,[]).append((sn,site-1))
    return out
# oracle
one=orc.load()
ORA=sites_of(one,lambda r:(f'{r.b:04X}' if r.a==9 else None))
# probe
pe=ROOT/'build'/'masi_iface'/'build_probe'
ne=NE((pe/'MIPROBE.EXE').read_bytes())
mp=(pe/'MIPROBE.MAP').read_text('latin-1')
# find MASI segment number & publics
pub={}
for m in re.finditer(r'^\s+([0-9A-F]{4}):([0-9A-F]{4})\s+(\S+)\s*$',mp,re.M):
    pub.setdefault((int(m.group(1),16),int(m.group(2),16)),m.group(3))
names={'StartPsm':'33FC','StopSong':'3503','PlaySample':'355C','StopVoice':'359D','SetVoicePan':'35D4','PollMusic':'364A','SETMIXER':'365E','SetTempo':'367B','SetMusicVolume':'3716','SetSfxVolume':'3730','STOPALLVOICES':'374A'}
def tf(r):
    nm=pub.get((r.a,r.b))
    return names.get(nm.upper()) if nm else None
PRB=sites_of(ne,tf)
ok=True
for key in ['33FC','3503','355C','359D','35D4','364A','365E','367B','3716','3730','374A']:
    ow=[tuple(window(one.segments[sn-1].data,c)) for sn,c in ORA.get(key,[])]
    pw=[tuple(window(ne.segments[sn-1].data,c)) for sn,c in PRB.get(key,[])]
    print('==',key,'probe sites',len(pw),'oracle sites',len(ow))
    for w in pw:
        hit=w in ow
        # also accept probe window being a suffix of an oracle window (oracle window may include non-arg prelude)
        suf=[o for o in ow if len(o)>=len(w) and o[len(o)-len(w):]==w] if w else [o for o in ow]
        res='MATCH-EXACT' if hit else ('MATCH-SUFFIX' if suf and w else ('EMPTY(no pushes both)' if not w and any(not o for o in ow) else 'NOMATCH'))
        print('  probe:',list(w),'->',res)
        if res=='NOMATCH': ok=False; [print('    ora:',list(o)) for o in ow[:6]]
print('ALL OK' if ok else 'MISMATCH')
