#!/usr/bin/env python3
"""rtlasm.py - assemble the BP 7.01 RTL objects that System (DPMI) and Crt link, with listings.

Copies the 7.01 RTL .ASM sources into build/rtlasm and assembles each with the pinned BP 7.0
TASM 3.2 under MS-DOS Player, using the RTL makefile options:
    tasm -t -w- -z -e [-d_DPMI_ for .OBP objects]  X.ASM,X.OBJ,X.LST
Writes order.txt (the {$L} list of SYSTEM.PAS for DPMI + CRT.OBP).  Output feeds tools/rtlobj.py.

  python -P tools/rtlasm.py            -> build/rtlasm/*.OBJ, *.LST, order.txt
"""
import os
import re
import shutil
import subprocess

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
RTL = 'C:/tools/bp701/RTL'
TASM = 'C:/tools/bp70/TASM/TASM.EXE'
MSDOS = 'C:/tools/nmlgcdos/msdos.exe'
OUT = os.path.join(ROOT, 'build', 'rtlasm')


def link_list(pas, defs):
    txt = open(os.path.join(RTL, pas), encoding='latin-1').read()
    out, stack = [], []
    for m in re.finditer(r'\{\$(IFDEF|IFNDEF|ELSE|ENDIF|L)\s*([^}]*)\}', txt, re.I):
        d, a = m.group(1).upper(), m.group(2).strip().upper()
        if d == 'IFDEF':
            stack.append(a in defs)
        elif d == 'IFNDEF':
            stack.append(a not in defs)
        elif d == 'ELSE':
            stack[-1] = not stack[-1]
        elif d == 'ENDIF':
            stack.pop()
        elif d == 'L' and all(stack):
            out.append(a)
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(RTL):
        if f.upper().endswith('.ASM'):
            shutil.copy2(os.path.join(RTL, f), OUT)
    shutil.copy2(TASM, OUT)
    order = link_list('SYSTEM.PAS', {'DPMI'}) + ['CRT.OBP']
    with open(os.path.join(OUT, 'order.txt'), 'w') as fh:
        fh.write('\n'.join(order))
    for o in order:
        base, ext = os.path.splitext(o)
        if not os.path.exists(os.path.join(OUT, base + '.ASM')):
            print('no source (binary-only object):', o)
            continue
        args = [MSDOS, 'TASM.EXE', '-t', '-w-', '-z', '-e', '-l'] + (['-d_DPMI_'] if ext == '.OBP' else []) + \
               [f'{base}.ASM,{base}.OBJ,{base}.LST']
        r = subprocess.run(args, cwd=OUT, capture_output=True, text=True, errors='replace')
        if r.returncode or not os.path.exists(os.path.join(OUT, base + '.LST')):
            print(o, 'FAILED', r.returncode, r.stdout[-300:])
    os.remove(os.path.join(OUT, 'TASM.EXE'))
    print('assembled', len(order), 'objects ->', OUT)


if __name__ == '__main__':
    main()
