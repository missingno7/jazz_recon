#!/usr/bin/env python3
"""kb_merge.py - merge a staged import (kb/import/*.csv) into a curated KB table.

Rules (kb/README.md): curated rows win. When an imported row has the same key as an
existing row, the existing row is kept and the imported reading is appended to its
`note` as "<TIER>: <term/name> (<evidence>)". Imported rows with new keys are appended.

symbols (worker deliveries): key (loc, kind). A row with a stronger tier (kb.TIERS order) replaces
the existing row and the old name goes to `alt` as Name(TIER src); otherwise as above.

Usage: python -P tools/kb_merge.py terms|types|symbols IMPORT.csv [--dry-run]
"""
import argparse
import csv
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import kb  # noqa: E402

KEYS = {'terms': ('domain', 'key'), 'types': ('type', 'member'), 'symbols': ('loc', 'kind')}
TEXT = {'terms': 'term', 'types': 'name', 'symbols': 'name'}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('table', choices=list(KEYS))
    ap.add_argument('src')
    ap.add_argument('--dry-run', action='store_true')
    a = ap.parse_args()
    K = kb.load()
    cur = K[a.table]
    idx = {tuple(r[k] for k in KEYS[a.table]): r for r in cur}
    added = merged = 0
    with open(a.src, encoding='utf-8', newline='') as f:
        rows = list(csv.DictReader(f))
    for r in rows:
        key = tuple(r[k] for k in KEYS[a.table])
        if key in idx and a.table == 'symbols' and key[0] != '-' and                 kb.TIERS.index(r['tier']) < kb.TIERS.index(idx[key]['tier']):
            old = idx[key]
            src = old['evidence'].split(';')[0].split(':')[0].strip() or 'S20'
            prev = f"{old['name']}({old['tier']} {src})"
            seen = []
            for part in (r.get('alt', ''), old.get('alt', ''), prev):
                for x in (y.strip() for y in (part or '').split(';')):
                    if x and x.split('(')[0] != r['name'] and x not in seen:
                        seen.append(x)
            alts = '; '.join(seen)
            old.update({k: r.get(k, '') for k in kb.HEADERS['symbols']}, alt=alts)
            merged += 1
        elif key in idx:
            old = idx[key]
            tag = f"{r['tier']}: {r[TEXT[a.table]]} ({r['evidence']})"
            if tag not in old['note']:
                old['note'] = (old['note'] + ' | ' if old['note'] else '') + tag + \
                    (f" [{r['note']}]" if r['note'] and 'CONFLICT' in r['note'] else '')
            if not old.get('link') and r.get('link'):
                old['link'] = r['link']
            merged += 1
        else:
            cur.append(dict(r, _line=0))
            idx[key] = cur[-1]
            added += 1
    print(f'{a.table}: {added} added, {merged} merged into existing rows')
    if a.dry_run:
        return
    p = os.path.join(kb.ROOT, a.table + '.csv')
    with open(p, 'w', newline='', encoding='utf-8') as f:
        w = csv.DictWriter(f, fieldnames=kb.HEADERS[a.table])
        w.writeheader()
        for r in cur:
            w.writerow({k: r.get(k, '') for k in kb.HEADERS[a.table]})


if __name__ == '__main__':
    main()
