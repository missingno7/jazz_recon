import hashlib, json, os, sys
R = sys.argv[1]
cd = os.path.join(R, 'research', 'reference', 'community_docs')
info = {'Format-events.txt': ('https://www.jazz2online.com/downloads/files/12641/Format-events.txt/download/', 'https://www.jazz2online.com/downloads/12641/formateventstxt/info'),
        'Format-levels.txt': ('https://www.jazz2online.com/downloads/files/12642/Format-levels.txt/download/', 'https://www.jazz2online.com/downloads/12642/formatlevelstxt/info/')}
out = []
for fn, (u, i) in info.items():
    b = open(os.path.join(cd, fn), 'rb').read()
    out.append({'file': fn, 'url': u, 'info_page': i, 'size': len(b), 'sha256': hashlib.sha256(b).hexdigest(), 'acquired': '2026-12-09', 'source_id': 'S17'})
json.dump(out, open(os.path.join(cd, 'PROVENANCE.json'), 'w', encoding='utf-8', newline='\n'), indent=2)
md = os.path.join(R, 'research', 'reference', 'moddingwiki')
out = []
for fn in sorted(os.listdir(md)):
    if not fn.endswith('.txt'):
        continue
    p = fn[:-4]
    b = open(os.path.join(md, fn), 'rb').read()
    out.append({'file': fn, 'url': 'https://moddingwiki.shikadi.net/w/index.php?title=%s&action=raw' % p,
                'page_url': 'https://moddingwiki.shikadi.net/wiki/%s' % p, 'size': len(b), 'sha256': hashlib.sha256(b).hexdigest(),
                'fetched': '2026-12-09', 'format': 'MediaWiki wikitext (action=raw)', 'source_id': 'S18'})
json.dump(out, open(os.path.join(md, 'PROVENANCE.json'), 'w', encoding='utf-8', newline='\n'), indent=2)
for o in out: print(o['file'], o['size'], o['sha256'][:12])
