"""Proof for the MASI assembler object (oracle 9:31E9-375E, 0x576 bytes; doc 12).

1. Assembles src/MASIASM.ASM with the pinned TASM 3.2 (`TASM /ml /m`) under DOSBox-X with the DOS clock set
   to 07/13/1994 19:16:02, because the banner holds TASM's ??date/??time.  The clock is only a build input:
   if the assembly second rolled over before TASM read the clock (host timing), the assembly is repeated;
   the check compares the OBJ against the requested clock, never against the oracle.
2. Links the object through the code-free stub unit probes/masiasm/MASIOBJ.PAS, placed at 9:31E9 by
   tools/harness.py (probes/masiasm/masiasm.json).
3. Compares 9:31E9 len 0x576 strictly (tools/compare.py via proofkit.check).

    python tools/prove_masiasm.py [--src-root DIR]   (--src-root only to test an unlanded copy)
"""
import json
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpc  # noqa: E402
from harness import build_harness  # noqa: E402
from proofkit import check, emit  # noqa: E402

ROOT = bpc.ROOT
CLOCK_DATE, CLOCK_TIME = '07/13/1994', '19:16:02'          # DOSBox-X DATE/TIME syntax (US country)
STAMP = b'07/13/94 19:16:02'                                # TASM ??date ??time as the clock above yields
OUT = ROOT / 'build' / 'proof' / 'masiasm'

base = ROOT
if '--src-root' in sys.argv:
    base = Path(sys.argv[sys.argv.index('--src-root') + 1]).resolve()
asm = base / 'src' / 'MASIASM.ASM'
spec_path = base / 'probes' / 'masiasm' / 'masiasm.json'


def assemble():
    rel = 'TASM/TASM.EXE'
    tasm = bpc.BP / rel
    bpc._check(tasm, bpc.CONFIG['bp70']['files'][rel])
    for attempt in range(3):
        work = bpc.scratch_dir(OUT / 'tasm')
        shutil.copy2(tasm, work / 'TASM.EXE')
        shutil.copy2(asm, work / 'MASIASM.ASM')
        bpc.run_dosbox(work, [f'DATE {CLOCK_DATE}', f'TIME {CLOCK_TIME}', 'TASM /ml /m MASIASM.ASM > TASM.LOG'])
        obj = work / 'MASIASM.OBJ'
        log = (work / 'TASM.LOG').read_text('latin-1') if (work / 'TASM.LOG').exists() else ''
        if not obj.is_file() or 'Error messages:    None' not in log:
            raise SystemExit(f'TASM failed in {work}:\n{log}')
        if STAMP in obj.read_bytes():
            return obj
        print(f'[proof] clock not applied on attempt {attempt}, retrying', file=sys.stderr)
    raise SystemExit('could not assemble with the requested DOS clock')


obj = assemble()
spec = json.loads(spec_path.read_text(encoding='utf-8'))
spec['sources'] = [str(base / s) for s in spec['sources']] + [str(obj)]
h = build_harness(spec, out=OUT / 'harness')
emit([check(h.exe, '9:31E9', '9:31E9', 0x576, name='MASI object (MASIASM.ASM: banner, code variables, 39 routines)')])
