"""Proof for the Jazz unit U8 prefix (JAZZ.EXE 8:0002-3D2A: end-of-level statistics and actor/object logic).

Builds probes/harness/u8.json (src/U8.PAS at 8:0002, unit variables at DS:3B8C-3DCB; the real units
src/U4D.PAS, src/U6_3CD7.PAS, src/U6_2CB1.PAS, src/U9.PAS and src/U7B.PAS own the
other data and the callees; U1C, U6B and MASI are harness stubs) and compares every routine strictly (tools/compare.py).
Routines called only from the unfinished remainder of U8 are near and not exported: the proof appends a
harness-only procedure calling them to a copy of src/U8.PAS (after the compared ranges) so smart linking keeps them.

    python tools/prove_u8.py [--work DIR] [--files DIR]   (--files: read src/ and probes/ from DIR, for trials)
"""
import json
import re
import shutil
import sys
from pathlib import Path

ROOT = next(p for p in Path(__file__).resolve().parents if (p / 'tools' / 'bpc.py').is_file())
sys.path.insert(0, str(ROOT / 'tools'))
import bpc  # noqa: E402,F401
from harness import build_harness, mapfile  # noqa: E402
from compare import Binding  # noqa: E402
from proofkit import check, emit  # noqa: E402

SPEC = 'probes/harness/u8.json'
ROUTINES = [  # name, oracle offset in seg 8, length
    ('CalcLevelStats', 0x0002, 306), ('StartBridge', 0x0134, 337), ('ReleaseBridge', 0x0285, 26),
    ('UpdateBridge', 0x029F, 764), ('MoveSwingA', 0x059B, 574), ('MoveSwingB', 0x07D9, 430),
    ('MoveSwingC', 0x0987, 729), ('MoveSwingD', 0x0C60, 709),
    ('MovePathActor', 0x0F25, 614), ('MoveDropActor', 0x118B, 969), ('MoveBoss', 0x1554, 647), ('MoveStateActor', 0x17DB, 999), ('MoveFlyActor', 0x1BC2, 877), ('MoveWalkActor', 0x1F2F, 1077), ('StepSideways', 0x2364, 285), ('MoveShuttleActor', 0x2481, 797), ('MoveGunner', 0x279E, 1455), ('SetTile', 0x2D4D, 83), ('SpawnTemplate', 0x2DA0, 238), ('MoveSpawner', 0x2E8E, 866), ('MoveHomingActor', 0x31F0, 657), ('MoveCurtainBoss', 0x3481, 1467), ('MoveFallActor', 0x3A3C, 501), ('ClearActors', 0x3C31, 250),
]
KEEP = ['ReleaseBridge(0)', 'UpdateBridge(0)', 'MoveSwingA(0)', 'MoveSwingB(0)', 'MoveSwingC(0)', 'MoveSwingD(0)', 'MovePathActor(0)', 'MoveDropActor(0, 0, 0)', 'MoveBoss(0)', 'MoveStateActor(0, 0)', 'MoveFlyActor(0, 0)', 'MoveWalkActor(0)', 'StepSideways(0, 0, 0)', 'MoveShuttleActor(0, 0)', 'MoveGunner(0)', 'SetTile(0, 0, 0)', 'SpawnTemplate(0, 0, 0, 0, 0)', 'MoveSpawner(0)', 'MoveHomingActor(0)', 'MoveCurtainBoss(0)', 'MoveFallActor(0)']  # implementation-only (near) routines, called by the harness-only tail


def main():
    args = sys.argv
    work = Path(args[args.index('--work') + 1]) if '--work' in args else ROOT / 'build/proof/u8'
    work = work.resolve()
    base = Path(args[args.index('--files') + 1]).resolve() if '--files' in args else ROOT
    if work.exists():
        shutil.rmtree(work)
    work.mkdir(parents=True)
    spec = json.loads((base / SPEC).read_text(encoding='utf-8'))
    srcs = []
    for x in spec['sources']:
        p = (base / x) if (base / x).is_file() else ROOT / x
        if x == 'src/U8.PAS':
            text = p.read_text(encoding='latin-1')
            tail = 'procedure HarnessKeep;\nbegin\n' + ''.join(f'  {k};\n' for k in KEEP) + 'end;\n\n' if KEEP else ''
            if KEEP:
                text = text.replace('\nimplementation', '\nprocedure HarnessKeep;\n\nimplementation', 1)
            i = text.rindex('\nend.')
            p = work / 'U8.PAS'
            p.write_text(text[:i + 1] + tail + text[i + 1:], encoding='latin-1', newline='')
        srcs.append(str(p))
    spec['sources'] = srcs
    if KEEP:
        spec['retain'] = spec['retain'] + ['U8.HarnessKeep']
    h = build_harness(spec, out=work / 'harness')
    mods, pubs = mapfile(h.map)
    sysm = next(m for m in mods if m['name'].upper() == 'SYSTEM' and m['kind'] == 'CODE')
    lib = {k: v for k, v in h.lib.items() if k != sysm['seg']}
    bind = [Binding(sysm['seg'], sysm['start'], sysm['length'], 10, 2)]
    # real dependencies placed elsewhere in the harness: bound to their oracle ranges (each proven by its own area)
    for pub, delta, n, oseg, ooff in (('MOVEBYTES', 0, 28, 6, 0x2683), ('FILLBYTES', 0, 26, 6, 0x269F), ('SINMUL', 0, 32, 6, 0x39F0), ('COSMUL', 0, 36, 6, 0x3A10),
                                      ('QUEUEANIM', -316, 333, 4, 0x3756)):
        if pub not in pubs:
            continue
        bseg, boff = pubs[pub][0]
        bind.append(Binding(bseg, boff + delta, n, oseg, ooff))
    # U9 is a real, separately proven unit (tools/prove_u9.py); its routines sit at the oracle offsets of seg 9 here too,
    # but only a binding establishes identity
    for pub, ooff, n in (('CELLFREE', 0x0002, 84), ('SPAWNACTOR', 0x01C2, 226), ('NEWFX2', 0x02A4, 79),
                         ('NEWFX1', 0x02F3, 88), ('NEWFX4', 0x034B, 91), ('NEWFX0', 0x03A6, 91),
                         ('NEWFX3', 0x0401, 91), ('SPAWNSPARK', 0x0883, 158), ('FIRESHOT', 0x0D72, 1744)):
        if pub in pubs:
            bseg, boff = pubs[pub][0]
            bind.append(Binding(bseg, boff, n, 9, ooff))
    ranges = [(f'8:{off:04X}', f'8:{off:04X}', n) for _, off, n in ROUTINES]
    results = [check(h.exe, r[0], r[1], r[2], lib=lib, bind=bind, name=f'U8.{name}',
                     peers=[x for x in ranges if x != r])
               for (name, _, _), r in zip(ROUTINES, ranges)]
    emit(results)
    print(h.path, file=sys.stderr)


if __name__ == '__main__':
    main()
