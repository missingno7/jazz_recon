#!/usr/bin/env python3
"""integrate.py - land one worker delivery (build/workers/NAME/deliver.json) atomically.

    python tools/integrate.py build/workers/NAME [--dry-run] [--no-verify]

Steps: validate deliver.json and destinations -> back up every file that will change -> copy files ->
write/extend config/ledger/<area>.json -> merge KB rows (tools/kb_merge.py) -> kb.py check -> verify.py
(full proof of the delivered area, then --fast for everything) -> on any failure restore the backup.
A log line is appended to build/workers/LANDED.log. Fails closed.
"""
from __future__ import annotations

import argparse
import csv
import datetime
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ALLOWED = ('src/', 'probes/', 'research/data/', 'docs/notes/', 'docs/engine/')
LEDGER = ROOT / 'config' / 'ledger'
KB_TABLES = ('symbols', 'types', 'terms')


def fail(msg):
    raise SystemExit(f'integrate: {msg}')


def allowed(dest: str) -> bool:
    if '..' in dest or dest.startswith('/') or ':' in dest:
        return False
    if dest.startswith('tools/'):
        return Path(dest).name.startswith('prove_') and dest.endswith('.py') and dest.count('/') == 1
    return dest.startswith(ALLOWED)


def run(argv, timeout=3600):
    p = subprocess.run(argv, cwd=ROOT, capture_output=True, text=True, errors='replace', timeout=timeout)
    return p.returncode, (p.stdout + p.stderr)


FORMS = ROOT / 'research/data/source_forms.csv'


def record_forms(d, wd):
    """Append the delivery's forms rows to research/data/source_forms.csv (self-contained evidence text)."""
    rows = d.get('forms', [])
    if not rows:
        return
    trials = wd / 'trials.jsonl'
    tl = trials.read_text(encoding='utf-8').splitlines() if trials.is_file() else []
    unit = next((Path(k).stem for k in d.get('files', {}) if k.upper().endswith('.PAS') and k.startswith('src/')), None)         or next((e['name'].split('.')[0] for e in (d.get('ledger') or {}).get('entries', []) if '.' in e['name']), '?')
    old = list(csv.DictReader(open(FORMS, newline='', encoding='utf-8')))
    keep = {r['routine'].lower() for r in rows}
    out = [r for r in old if r['routine'].split('.')[-1].lower() not in keep or not r['routine'].startswith(unit + '.')]
    import formcensus as fc
    fc.load_model()
    for r in rows:
        ev = r['evidence']
        if ev == 'hard':
            seg, off = (int(x, 16) for x in r['loc'].split(':'))
            framed, tells = fc.hard_evidence(fc.routine_code(seg, off, int(r['length']) if r.get('length') else None))
            text, label = ('frameless; ' if not framed else '') + ('hard: ' + ', '.join(tells) if tells else 'hard'), 'PROVEN'
        else:
            n = int(ev[6:])
            change = json.loads(tl[n - 1]).get('change', '') if 0 < n <= len(tl) else ''
            text, label = f'failed Pascal trial ({wd.name} trials.jsonl line {n}): {change}'[:400], 'STRONG'
        out.append(dict(loc=r['loc'], routine=f"{unit}.{r['routine']}", form=r['form'], label=label, evidence=text))
    with open(FORMS, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=['loc', 'routine', 'form', 'label', 'evidence'])
        w.writeheader()
        w.writerows(out)


DEBT = ROOT / 'docs/DEBT.md'


def record_debt(d, wd):
    """Append the delivery's "debt" rows to docs/DEBT.md (one table row each, tagged with the worker dir)."""
    rows = d.get('debt', [])
    if not rows:
        return
    unit = next((Path(k).stem for k in d.get('files', {}) if k.upper().endswith('.PAS') and k.startswith('src/')), None)         or next((e['name'].split('.')[0] for e in (d.get('ledger') or {}).get('entries', []) if '.' in e['name']), '?')
    cell = lambda x: str(x).replace('|', '/').replace(chr(10), ' ').strip()
    text = DEBT.read_text(encoding='utf-8')
    if not text.endswith(chr(10)):
        text += chr(10)
    for r in rows:
        line = (f"| {unit} | {cell(r.get('what', ''))} | {cell(r.get('where', ''))} | "
                f"{cell(r.get('evidence', ''))} ({wd.name}) | {cell(r.get('impact', ''))} |")
        if line not in text:
            text += line + chr(10)
    DEBT.write_text(text, encoding='utf-8')


def normalise_kb(table, path):
    """Mechanical fixes of worker KB rows (written to a copy under build/merge): a nested routine named
    `Parent.Child` becomes `Child` with "nested in Parent (static link)" in its signature (kb.py refuses dots);
    hexadecimal type-member offsets (0x10) become decimal."""
    rows = list(csv.DictReader(open(path, newline='', encoding='utf-8')))
    if not rows:
        return path
    changed = False
    for r in rows:
        if table == 'symbols' and '.' in r.get('name', '') and r.get('kind') == 'proc':
            parent, child = r['name'].rsplit('.', 1)
            sig = r.get('signature', '')
            sig = sig.replace('nested (static link)', '').replace('near nested', 'near').strip().rstrip(';').strip()
            r['name'] = child
            r['signature'] = (sig + '; ' if sig else '') + f'nested in {parent} (static link)'
            changed = True
        if table == 'types' and r.get('offset', '').lower().startswith('0x'):
            r['offset'] = str(int(r['offset'], 16))
            changed = True
    if table == 'types':  # a record type delivered with members only gets its header row (size from the members)
        heads = {r['type'] for r in rows if not r.get('member')}
        for t in dict.fromkeys(r['type'] for r in rows if r.get('member') and r['type'] not in heads):
            mem = [r for r in rows if r['type'] == t and r.get('member')]
            size = max(int(r['offset']) + int(r['size'] or 0) for r in mem if r.get('offset', '').isdigit())
            h = {k: '' for k in rows[0]}
            h.update(type=t, size=str(size), ptype='record', name=t, tier=mem[0].get('tier', 'PROV'),
                     evidence=mem[0].get('evidence', ''), note=mem[0].get('note', ''))
            rows.insert(rows.index(mem[0]), h)
            changed = True
    if not changed:
        return path
    out = ROOT / 'build' / 'merge' / f'{path.parent.name}_{path.name}'
    out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        w.writeheader()
        w.writerows(rows)
    print(f'kb {table}: normalised nested names / hex offsets -> {out.relative_to(ROOT)}')
    return out


def check_forms(d, plan, wd):
    """Pascal where the original was compiled: every delivered routine with an `assembler` body or an `asm`
    statement needs a deliver.json "forms" row {routine, loc, form, evidence}. Evidence is "hard" (frameless entry,
    BP as data, or an instruction compiled Pascal never produces - re-checked here on the oracle by
    tools/formcensus.py) or "trial:N" (a trials.jsonl entry where the Pascal form was tried and failed)."""
    import formcensus as fc
    rows = {r['routine'].lower(): r for r in d.get('forms', [])}
    landed = {}  # forms of routines landed earlier (research/data/source_forms.csv, unit-qualified)
    for r in csv.DictReader(open(FORMS, newline='', encoding='utf-8')):
        landed[r['routine'].lower()] = r
    trials = wd / 'trials.jsonl'
    ntrials = len(trials.read_text(encoding='utf-8').splitlines()) if trials.is_file() else 0
    model = fc.load_model()
    for src, dest in plan:
        if not dest.suffix.upper() == '.PAS' or 'src' not in dest.parts:
            continue
        for name in fc.asm_routines(src.read_text('latin-1')):
            r = rows.get(name.lower())
            if not r and f'{dest.stem}.{name}'.lower() in landed:
                continue  # unchanged routine whose form evidence was recorded when it landed
            if not r:
                fail(f'{dest.name}: {name} uses asm but deliver.json "forms" has no row for it (docs/workers/COMMON.md '
                     f'"Source form": Pascal first; asm needs hard evidence or a failed Pascal trial)')
            ev = r.get('evidence', '')
            if ev.startswith('trial:'):
                if not ev[6:].isdigit() or not 1 <= int(ev[6:]) <= ntrials:
                    fail(f'{name}: evidence {ev} names no trials.jsonl line')
            elif ev == 'hard':
                seg, off = (int(x, 16) for x in r['loc'].split(':'))
                ins = fc.routine_code(seg, off, int(r['length']) if r.get('length') else None)
                framed, tells = fc.hard_evidence(ins)
                if framed and not tells and not r.get('statement_only'):
                    fail(f'{name} at {r["loc"]}: claimed hard evidence, but the oracle code is framed and has no '
                         f'Pascal-never instruction; give a trial:N with the failed Pascal attempt')
            else:
                fail(f'{name}: evidence must be "hard" or "trial:N", got {ev!r}')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('workdir')
    ap.add_argument('--dry-run', action='store_true')
    ap.add_argument('--no-verify', action='store_true', help='skip the gate (only for evidence-only deliveries)')
    a = ap.parse_args()
    wd = (ROOT / a.workdir).resolve()
    dj = wd / 'deliver.json'
    if not dj.is_file():
        fail(f'no {dj}')
    d = json.loads(dj.read_text(encoding='utf-8'))
    plan = []  # (src, dest)
    for dest, src in d.get('files', {}).items():
        if not allowed(dest):
            fail(f'destination not allowed: {dest}')
        plan.append((wd / src, ROOT / dest))
    for dest, src in d.get('data', {}).items():
        if not allowed(dest):
            fail(f'data destination not allowed: {dest}')
        plan.append((wd / src, ROOT / dest))
    for s, _ in plan:
        if not s.is_file():
            fail(f'missing delivered file {s}')
    led = d.get('ledger')
    ledpath = None
    if led:
        if not led.get('area', '').isidentifier() or not led.get('entries'):
            fail('ledger needs an identifier area and entries')
        ledpath = LEDGER / f"{led['area']}.json"
        for e in led['entries']:
            for k in ('name', 'oracle', 'length', 'class', 'category', 'source'):
                if k not in e:
                    fail(f'ledger entry lacks {k}: {e}')
    check_forms(d, plan, wd)
    kbrows = {t: wd / f for t, f in d.get('kb', {}).items()}
    for t, p in kbrows.items():
        if t not in KB_TABLES or not p.is_file():
            fail(f'bad kb delivery {t}: {p}')
    kbrows = {t: normalise_kb(t, p) for t, p in kbrows.items()}
    touched = [dst for _, dst in plan] + ([ledpath] if ledpath else []) + [ROOT / 'kb' / f'{t}.csv' for t in kbrows]
    print('will change:', *[str(p.relative_to(ROOT)) for p in touched], sep='\n  ')
    if a.dry_run:
        return
    if not a.no_verify:
        rc, out = run([sys.executable, 'tools/verify.py', '--record-upgrades'])
        if rc:
            fail(f'gate is red before landing; fix it first: {out[-800:]}')
    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    bdir = ROOT / 'build' / 'landing_backup' / f'{wd.name}-{stamp}'
    bdir.mkdir(parents=True)
    touched = list(touched) + [ROOT / 'docs' / 'STATUS.md', FORMS, DEBT]   # regenerated below, restored on rollback
    existed = {}
    for p in touched:
        existed[p] = p.exists()
        if p.exists():
            (bdir / p.relative_to(ROOT)).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(p, bdir / p.relative_to(ROOT))

    def rollback(why):
        for p in touched:
            if existed[p]:
                shutil.copy2(bdir / p.relative_to(ROOT), p)
            elif p.exists():
                p.unlink()
        fail(f'rolled back: {why}')

    try:
        for s, dst in plan:
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(s, dst)
        if ledpath:
            cur = json.loads(ledpath.read_text(encoding='utf-8')) if ledpath.exists() else \
                {'area': led['area'], 'proof': led['proof'], 'entries': []}
            cur['proof'] = led.get('proof', cur['proof'])
            keys = {(e['oracle'].upper(), e['length']) for e in led['entries']}
            cur['entries'] = [e for e in cur['entries'] if (e['oracle'].upper(), e['length']) not in keys] + led['entries']
            ledpath.write_text(json.dumps(cur, indent=2) + '\n', encoding='utf-8')
        record_forms(d, wd)
        record_debt(d, wd)
        for t, p in kbrows.items():
            rc, out = run([sys.executable, '-P', 'tools/kb_merge.py', t, str(p)])
            print(out.strip())
            if rc:
                rollback(f'kb_merge {t}: {out[-500:]}')
        rc, out = run([sys.executable, '-P', 'tools/kb.py', 'check'])
        print(out.strip().splitlines()[-1] if out.strip() else '')
        if rc:
            rollback(f'kb check: {out[-800:]}')
        if not a.no_verify:
            # the complete gate (every ledger proof rebuilt) inside the rollback boundary: a delivery that
            # changes a shared source, probe or harness and breaks another area's proof is rolled back
            run([sys.executable, 'tools/status.py'])
            rc, out = run([sys.executable, 'tools/verify.py', '--record-upgrades'])
            print(out.strip()[-1500:])
            if rc:
                rollback(f'verify (full incremental gate): {out[-800:]}')
    except SystemExit:
        raise
    except Exception as exc:  # noqa: BLE001
        rollback(repr(exc))
    with open(ROOT / 'build' / 'workers' / 'LANDED.log', 'a', encoding='utf-8') as fh:
        fh.write(f"{stamp} {wd.name} files={len(plan)} ledger={led['area'] if led else '-'} kb={','.join(kbrows) or '-'}\n")
    print(f'landed {wd.name} (backup {bdir.relative_to(ROOT)})')


if __name__ == '__main__':
    main()
