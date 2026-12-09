"""Assemble the Dos unit objects (DPMI) of the BP 7.01 RTL into research/unitmap/rtl (as tools/rtlasm.py)."""
import os, shutil, subprocess, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import rtlasm
OUT = os.path.join(ROOT, 'build', 'unitmap_rtl')
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(rtlasm.RTL):
    if f.upper().endswith(('.ASM', '.INC')):
        shutil.copy2(os.path.join(rtlasm.RTL, f), OUT)
shutil.copy2(rtlasm.TASM, OUT)
order = rtlasm.link_list('DOS.PAS', {'DPMI'})
open(os.path.join(OUT, 'order.txt'), 'w').write('\n'.join(order))
for o in order:
    base, ext = os.path.splitext(o)
    args = [rtlasm.MSDOS, 'TASM.EXE', '-t', '-w-', '-z', '-e', '-l'] + (['-d_DPMI_'] if ext == '.OBP' else []) + [f'{base}.ASM,{base}.OBJ,{base}.LST']
    r = subprocess.run(args, cwd=OUT, capture_output=True, text=True, errors='replace')
    print(o, r.returncode, os.path.exists(os.path.join(OUT, base + '.OBJ')))
os.remove(os.path.join(OUT, 'TASM.EXE'))
for f in os.listdir(OUT):
    if f.upper().endswith('.ASM') and os.path.splitext(f)[0].upper() + '.OBJ' not in [x.upper() for x in os.listdir(OUT)]:
        pass
print(order)
