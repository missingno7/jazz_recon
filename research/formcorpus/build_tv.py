"""Build Borland's Turbo Vision sources (BP 7.0 RTL dir) with the pinned BPC -CP, map with line numbers.

    python research/formcorpus/build_tv.py   -> build/formcorpus/tv/TVALL.{EXE,MAP}

Labeled corpus for the compiled-vs-hand-asm shape classifier (tools/formcensus.py): same compiler, same target as
JAZZ.EXE, Borland's own mix of Pascal, `assembler` routines and `asm` statements. Objects FORMAT.OBJ and SYSINT.OBP
are assembled with the pinned TASM 3.2 using the RTL MAKEFILE flags (tasm -t -w- -z -e [-d_DPMI_]). A generated
driver takes the address of every routine and method a program can name, so smart linking keeps the code; names
BPC rejects (private methods, ...) are dropped one by one.
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402

RTL = Path(r'C:\tools\bp70\RTL')
UNITS = ['STRINGS', 'OBJECTS', 'DRIVERS', 'MEMORY', 'VIEWS', 'MENUS', 'DIALOGS', 'STDDLG', 'MSGBOX', 'TEXTVIEW',
         'COLORSEL', 'EDITORS', 'APP', 'VALIDATE', 'OUTLINE', 'HISTLIST', 'PASPROBE']
HERE = Path(__file__).resolve().parent


def src(u):
    """Source of a corpus unit: Borland's RTL dir, or research/formcorpus for our own probe units."""
    return (HERE if (HERE / f'{u}.PAS').exists() else RTL) / f'{u}.PAS'
HEAD = 5  # driver lines before the first reference
IMPL = re.compile(r'(?im)^\s*implementation\b')
HDR = re.compile(r'(?im)^\s*(?:procedure|function|constructor|destructor)\s+([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)?)')


def references():
    refs = []
    for u in UNITS:
        text = src(u).read_text('latin-1')
        iface, impl = IMPL.split(text, 1)
        seen = set()
        for m in HDR.finditer(impl):
            name = m.group(1)
            if name.lower() in seen:
                continue
            seen.add(name.lower())
            plain = re.search(r'(?im)^\s*(?:procedure|function)\s+' + re.escape(name) + r'\b', iface)
            if '.' in name or plain:
                refs.append(f'{u}.{name}')
    return refs


def write_driver(path, refs):
    lines = ['program TVAll;', 'uses ' + ', '.join(UNITS[:9]) + ',', '  ' + ', '.join(UNITS[9:]) + ';', 'var P: Pointer;', 'begin']
    lines += [f'  P := @{r};' for r in refs]
    lines += ['end.']
    path.write_bytes(('\r\n'.join(lines) + '\r\n').encode('latin-1'))


def main():
    out = ROOT / 'build/formcorpus/tv'
    asm = ROOT / 'build/formcorpus/asm'
    if asm.exists():
        shutil.rmtree(asm)
    asm.mkdir(parents=True)
    shutil.copy2(bpc.BP / 'TASM/TASM.EXE', asm / 'TASM.EXE')
    for f in ('FORMAT.ASM', 'SYSINT.ASM'):
        shutil.copy2(RTL / f, asm / f)
    for args in (['FORMAT,FORMAT.OBJ'], ['-d_DPMI_', 'SYSINT,SYSINT.OBP']):
        bpc.run_msdos(asm, ['TASM.EXE', '-t', '-w-', '-z', '-e', *args])
    refs = references()
    drv = ROOT / 'build/formcorpus/TVALL.PAS'
    files = [str(src(u)) for u in UNITS] + [str(asm / 'FORMAT.OBJ'), str(asm / 'SYSINT.OBP'), str(drv)]
    for _ in range(300):
        write_driver(drv, refs)
        r = bpc.compile_pas(files, main='TVALL.PAS', options=['-B', '-GD', '-$D+', '-$L+'], out=out)
        if r.ok:
            break
        m = re.search(r'TVALL\.PAS\((\d+)\): Error', r.log or '')
        if not m:
            print(r.log)
            raise SystemExit('build failed outside the driver')
        bad = int(m.group(1)) - HEAD - 1
        if not 0 <= bad < len(refs):
            print(r.log)
            raise SystemExit('driver error outside the reference lines')
        err = [ln for ln in (r.log or '').splitlines() if 'Error' in ln]
        print('drop', refs[bad], '|', err[-1].strip() if err else '?')
        del refs[bad]
    print(r.log.strip().splitlines()[-1], len(refs), 'references', r.map)


if __name__ == '__main__':
    main()
