"""Reference runs of the original game: one row of state per pass, for checking another engine against it.

    python tools/refrun.py record 0 0 [--seed N] [--start X Y]   record one level (world level) into research/reference_runs
    python tools/refrun.py bonus 3                               the same for a bonus map
    python tools/refrun.py all [--jobs N]                        every level and some bonus maps that have no run yet
    python tools/refrun.py compare REF.csv.gz OTHER.csv[.gz]     first differing pass, over the columns both files have

A run is repeated until nearly every pass has been seen alike twice (a single sample can be late or missed: those passes
are left out) and dropped if runs disagree. The input is a generated demo macro (docs/engine/exactness.md section 5);
research/reference_runs/README.md explains the files. Needs DOSBox-X and the game data in assets/ (see tools/observe.py)."""
import argparse, csv, gzip, io, json, random, struct, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import observe as o

OUT = o.ROOT / 'research/reference_runs'
INT = ['PlayerX', 'PlayerY', 'HeroSpeedX', 'HeroSpeedY', 'PlayerVy', 'ScrollX', 'ScrollY', 'PlayerEnergy', 'LivesLeft', 'ShieldHits',
       'JumpPower', 'FlyMode', 'WaterLevel', 'IdleTimer', 'DeathTimer', 'HurtTimer', 'InvincibleTime', 'BossEnergy', 'BossDeathTimer',
       'PlayerFrame', 'BirdState', 'BirdX', 'BirdY', 'ItemsCollected', 'EnemiesKilled', 'MacroPos']
BYTE = ['FrameParity', 'HeroAnim', 'FacingRight', 'FeetFree', 'HeadFree', 'Weapon', 'LevelEndTimer']
LONG = ['PlayerScore', 'RandSeed']
BINT = ['CamAngle', 'TurnSpeed', 'ForwardSpeed', 'JumpY', 'JumpVel', 'FloorDiv', 'FloorDivVel', 'DashTimer', 'IntroSpin', 'CamTileX',
        'CamTileY', 'BonusGems', 'MacroPos']
BLONG = ['CamX', 'CamY', 'PlayerScore', 'RandSeed']

def row(d, bonus):
    i = lambda n: struct.unpack_from('<h', d, o.SYM[n])[0]
    l = lambda n: struct.unpack_from('<i', d, o.SYM[n])[0]
    r = {'GameTick': i('GameTick') & 0xFFFF}
    for n in BINT if bonus else INT: r[n] = i(n)
    if not bonus:
        for n in BYTE: r[n] = d[o.SYM[n]]
    for n in BLONG if bonus else LONG: r[n] = l(n) & 0xFFFFFFFF
    if not bonus:
        s = o.snapshot(d); r['Ammo'] = ' '.join(map(str, struct.unpack_from('<8H', d, o.SYM['WeaponAmmo'])))
        r['Actors'] = s['Actors']; r['Shots'] = s['Shots']
    return r

def macro(seed, bonus):
    """About 1000 samples of plausible play: mostly rightwards, with jumps, shots and some turns."""
    rnd = random.Random(seed); out = []; n = 0
    while n < 1000:
        k = rnd.randint(2, 24)
        way = rnd.choices(['R', 'L', '', 'D', 'U'], [62, 14, 10, 6, 8] if not bonus else [14, 14, 6, 2, 64])[0]
        if bonus and way in 'LR' and way: k = rnd.randint(1, 6)
        w = way + rnd.choice(['', '', 'J', 'J', 'F', 'F', 'JF'])
        out.append(f"{w or '.'}{k}"); n += k
        if rnd.random() < .04 and not bonus: out.append('W1'); n += 1
    return '.8 ' + ' '.join(out) + ' E'

def play(world, level, seed, game, start=None, bonus=None):
    data = 'registered' if (world < 50 if bonus is None else not (o.ASSET / f'BONUSMAP.{bonus:03}').exists()) else 'hh94'
    o.prepare(world, level, macro(seed, bonus is not None), 1, 0xFFFF if bonus is None else bonus, game, data, start)
    g = o.Game('JAZZ LAMEPLAY 50 0', 130, game=game); rows = {}; last = None; missed = 0
    try:
        if not g.locate(): return None, 'no DGROUP'
        while time.perf_counter() < g.deadline and not (g.u16('MacroNo') == 1 and g.u16('GameTick') == 0): time.sleep(0.001)
        while time.perf_counter() < g.deadline and g.p.poll() is None:
            t = g.u16('GameTick')
            if t == last: time.sleep(0.0005); continue
            time.sleep(0.004); d = g.read(g.base, o.HI)
            if d[o.SYM['MacroNo']] == 0 and len(rows) > 9: break
            r = row(d, bonus is not None); t = r['GameTick']
            if last is not None and t != last + 1:
                if t < last: break
                missed += t - last - 1
            rows[t] = r; last = t
    finally: g.close()
    return rows, f'{len(rows)} rows, {missed} missed'

def score(rows): return len({(r['PlayerX'] // 32, r['PlayerY'] // 32) if 'PlayerX' in r else (r['CamTileX'], r['CamTileY']) for r in rows.values()})

def record(world, level, seeds, game, start=None, bonus=None):
    name = f'bonus{bonus:03}' if bonus is not None else f'w{world:02}l{level}'
    best = None
    for s in seeds:
        rows, msg = play(world, level, s, game, start, bonus)
        if rows and (best is None or score(rows) > score(best[1])): best = (s, rows)
        print(name, 'seed', s, msg, 'cells', rows and score(rows), flush=True)
    if not best: return
    runs = [best[1]]
    for _ in range(4):
        again, msg = play(world, level, best[0], game, start, bonus)
        if again: runs.append(again)
        votes = {}                                           # a row counts when two runs saw the same one
        for r in runs:
            for t, x in r.items(): votes.setdefault(t, {}).setdefault(tuple(x.items()), []).append(1)
        good = {t: dict(max(v, key=lambda x: len(v[x]))) for t, v in votes.items() if max(map(len, v.values())) > 1}
        split = [t for t, v in votes.items() if t > 3 and sum(len(x) > 1 for x in v.values()) > 1]
        end = max(good, default=0); holes = [t for t in range(4, end) if t not in good]
        print(name, msg, 'agreed to', end, 'open', holes[:6], 'contradictions', split[:3], flush=True)
        if len(split) > 3: return
        for t in split: good.pop(t, None)
        if end > 200 and len(holes) <= end // 50: break
    else: return
    rows = [good[t] for t in sorted(good) if t > 3]
    OUT.mkdir(parents=True, exist_ok=True); buf = io.StringIO()
    w = csv.DictWriter(buf, rows[0].keys(), lineterminator='\n'); w.writeheader(); w.writerows(rows)
    (OUT / f'{name}.csv.gz').write_bytes(gzip.compress(buf.getvalue().encode(), 9, mtime=0))
    (OUT / f'{name}.json').write_text(json.dumps({'world': world, 'level': level, 'bonus': bonus, 'start': start, 'seed': best[0],
        'passes': len(rows), 'macro': macro(best[0], bonus is not None)}, indent=1) + '\n', encoding='utf-8', newline='\n')

def openrows(p):
    f = gzip.open(p, 'rt') if str(p).endswith('.gz') else open(p, newline='')
    return {int(r['GameTick']): r for r in csv.DictReader(f)}

def compare(a, b):
    a, b = openrows(a), openrows(b)
    cols = [c for c in next(iter(a.values())) if c in next(iter(b.values()))]
    for t in sorted(set(a) & set(b)):
        bad = [c for c in cols if a[t][c] != b[t][c]]
        if bad:
            print(f'first difference at pass {t}:', *(f'  {c}: {a[t][c]} | {b[t][c]}' for c in bad), sep='\n'); return 1
    print(f'{len(set(a) & set(b))} passes agree in {len(cols)} columns'); return 0

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('what', choices=['record', 'bonus', 'all', 'compare']); ap.add_argument('args', nargs='*')
    ap.add_argument('--seed', type=int, nargs='*', default=[1, 2]); ap.add_argument('--jobs', type=int, default=5); ap.add_argument('--start', type=int, nargs=2)
    a = ap.parse_args()
    if a.what == 'compare': return compare(*a.args)
    if a.what == 'record': return record(int(a.args[0]), int(a.args[1]), a.seed, 'ref0', a.start)
    if a.what == 'bonus': return record(50, 0, a.seed, 'ref0', None, int(a.args[0]))
    jobs = [(int(f.name[7:]), int(f.name[5]), None) for d in (o.ASSET, o.REG) for f in sorted(d.glob('LEVEL?.0*'))
            if f.name != 'LEVEL7.030']                    # an editor's copy of LEVEL0.000 that the game refuses to load
    jobs += [(50, 0, b) for b in (0, 3, 7, 12, 28)]
    jobs = [j for j in jobs if not (OUT / ((f'bonus{j[2]:03}' if j[2] is not None else f'w{j[0]:02}l{j[1]}') + '.csv.gz')).exists()]
    free = [f'ref{i}' for i in range(a.jobs)]
    def job(j):
        g = free.pop()
        try: record(j[0], j[1], a.seed, g, None, j[2])
        except Exception as e: print(j, repr(e), flush=True)
        finally: free.append(g)
    with ThreadPoolExecutor(a.jobs) as ex: list(ex.map(job, jobs))

if __name__ == '__main__': sys.exit(main())
