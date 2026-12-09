import sys
from pathlib import Path
from pathlib import Path as _P
ROOT=_P(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT/'tools'))
import bpc
W=ROOT/'build'/'masi_iface'
a=bpc.tasm(ROOT/'src'/'MASIASM.ASM',options=('/ml','/m'),out=W/'build_asm')
assert a.ok,a.log
r=bpc.compile_pas([ROOT/'src/MASI.PAS',ROOT/'probes/masi_iface/MIPROBE.PAS',a.exe],main='MIPROBE.PAS',options=('-GD',),out=W/'build_probe')
print(r.ok); print(r.log[-1500:]); print(r.exe)
