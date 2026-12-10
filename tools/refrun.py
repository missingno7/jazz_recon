"""Reference runs of the original game: one row of state per pass, for checking another engine against it.

    python tools/refrun.py record 0 0 [--seed N] [--start X Y]   record one level (world level) into research/reference_runs
    python tools/refrun.py bonus 3                               the same for a bonus map
    python tools/refrun.py record --file assets/dos_v1.3_cd/MACRO.1     a demo that came with the game
                 [--suffix NAME] [--difficulty N] [--macro "R9 J2 E"] [--extra VARIABLE,...]     a particular situation
    python tools/refrun.py all [--jobs N]                        every level and some bonus maps that have no run yet
    python tools/refrun.py recheck [NAME ...] [--jobs N]         play recorded runs again and correct rows that were read wrongly
    python tools/refrun.py macro NAME FILE                       write a run's input as a MACRO.n file for the game
    python tools/refrun.py compare REF.csv.gz OTHER.csv[.gz] [--columns A,B] [--passes FROM-TO]
                                                                 0 = all agree, 1 = a value differs, 2 = OTHER is incomplete

A run is repeated until nearly every pass has been seen alike twice (passes that could not be read at the right moment are
left out) and dropped if runs disagree. The input is a demo macro (docs/engine/exactness.md section 5);
research/reference_runs/README.md explains the files. Needs DOSBox-X and the game data in assets/ (see tools/observe.py)."""
import argparse, csv, gzip, io, json, random, re, struct, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import observe as o

OUT = o.ROOT / 'research/reference_runs'
LEVEL = ['PlayerX', 'PlayerY', 'HeroSpeedX', 'HeroSpeedY', 'PlayerVy', 'ScrollX', 'ScrollY', 'PlayerEnergy', 'LivesLeft', 'ShieldHits',
         'JumpPower', 'FlyMode', 'WaterLevel', 'IdleTimer', 'DeathTimer', 'HurtTimer', 'InvincibleTime', 'BossEnergy', 'BossDeathTimer',
         'PlayerFrame', 'BirdState', 'BirdX', 'BirdY', 'ItemsCollected', 'EnemiesKilled', 'MacroPos', 'FrameParity', 'HeroAnim',
         'FacingRight', 'FeetFree', 'HeadFree', 'Weapon', 'LevelEndTimer', 'PlayerScore', 'RandSeed']
BONUS = ['CamAngle', 'TurnSpeed', 'ForwardSpeed', 'JumpY', 'JumpVel', 'FloorDiv', 'FloorDivVel', 'DashTimer', 'IntroSpin', 'CamTileX',
         'CamTileY', 'BonusGems', 'MacroPos', 'CamX', 'CamY', 'PlayerScore', 'RandSeed']

FIELD, get = o.FIELD, o.get                         # address and Pascal type of a variable, from the symbol map; its value in an image of DS

def row(d, bonus, extra=()):
    r = {n: get(d, n) for n in ['GameTick', *((BONUS) if bonus else LEVEL), *extra]}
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

def words(data):
    """The input of a MACRO.n file in the notation of the .json files (the opposite of observe.macro_file)."""
    out = []
    for b in data:
        w = 'L.R'[b & 3].strip('.') + 'U.D'[b >> 2 & 3].strip('.') + ''.join(c for c, v in (('F', 16), ('W', 32), ('J', 64)) if b & v) or '.'
        if b & 0x80: return ' '.join(f'{k}{n}' for k, n in out) + ' E'
        if out and out[-1][0] == w: out[-1][1] += 1
        else: out.append([w, 1])

def given_macro(m):
    """The input of a run: in its .json, or in one of the game's own demo files that the .json names (not kept here)."""
    return m['macro'] if 'file' not in m else words((o.ROOT / m['file']).read_bytes()[8:])

def sample(g, bonus, extra, seen):
    """Rows by pass, each read at a moment when the pass is complete. In a level GameTick steps in the middle of the pass and the
    second half ends by emptying DrawQueue, so a row is taken between that and the next pass (not later than 9 ms after the
    step; the pass lasts 16.7). In the bonus stage GameTick steps at the very end, so the last read before the step counts."""
    rows = {}; t = g.u16('GameTick'); before = time.perf_counter(); d = None; steady = 0
    while time.perf_counter() < g.deadline and g.p.poll() is None:
        if bonus:
            e = g.read(g.base, o.HI); n = get(e, 'GameTick'); now = time.perf_counter()
            if n != t:
                if n < t or (e[o.SYM['MacroNo']] == 0 and len(rows) > 9): return rows
                if d and steady > 1 and now - before < .0025: rows[t] = d
                d = None; t = n; steady = 0
            x = row(e, True, extra); steady = steady + 1 if x == d else 0; d = x
            before = now; time.sleep(.0006); continue
        n = g.u16('GameTick'); now = time.perf_counter()
        if n == t: before = now; time.sleep(.0004); continue
        if n < t: return rows
        sharp = now - before < .0025; t = n
        time.sleep(.003)
        while g.u16('DrawQueueLen') and time.perf_counter() < now + .009: time.sleep(.0002)
        d = g.read(g.base, o.HI); before = time.perf_counter()
        if d[o.SYM['MacroNo']] == 0 and len(rows) > 9: return rows
        if sharp and before < now + .009 and get(d, 'GameTick') == t and not struct.unpack_from('<H', d, o.SYM['DrawQueueLen'])[0]:
            rows[t] = row(d, False, extra)
        if seen: seen(g, t)
    return rows

def play(world, level, mac, game, start=None, bonus=None, events=(), extra=(), difficulty=1, seen=None):
    data = 'registered' if (world < 50 if bonus is None else not (o.ASSET / f'BONUSMAP.{bonus:03}').exists()) else 'hh94'
    o.prepare(world, level, mac, difficulty, 0xFFFF if bonus is None else bonus, game, data, start, events)
    g = o.Game('JAZZ LAMEPLAY 50 0', 130, game=game)
    try:
        if not g.locate(): return None
        while time.perf_counter() < g.deadline and not (g.u16('MacroNo') == 1 and g.u16('GameTick') == 0): time.sleep(0.001)
        if difficulty != 1:                                       # v1.3 plays every demo on Normal, whatever the file says
            until = time.perf_counter() + 8                       # MACRO.1 is read, the fade and the load are still to come
            while time.perf_counter() < until and not (g.u16('GameTick') and g.u16('DrawQueueLen')): g.poke(f'DifficultyLevel={difficulty}b')
            if get(g.read(g.base, o.HI), 'DifficultyLevel') != difficulty: return None
        return sample(g, bonus is not None, extra, seen)
    finally: g.close()

def score(rows): return len({(r['PlayerX'] // 32, r['PlayerY'] // 32) if 'PlayerX' in r else (r['CamTileX'], r['CamTileY']) for r in rows.values()})

def agree(name, once, runs=()):
    """The rows that two runs saw alike; None when they contradict each other."""
    runs = list(runs)
    for _ in range(6):
        again = once()
        if again: runs.append(again)
        votes = {}
        for r in runs:
            for t, x in r.items(): votes.setdefault(t, {}).setdefault(tuple((k, str(v)) for k, v in x.items()), []).append(1)
        good = {t: dict(max(v, key=lambda x: len(v[x]))) for t, v in votes.items() if max(map(len, v.values())) > 1}
        split = [t for t, v in votes.items() if t > 3 and sum(len(x) > 1 for x in v.values()) > 1]
        end = max(good, default=0); holes = [t for t in range(4, end) if t not in good]
        print(name, len(runs), 'runs', again and len(again), 'rows, agreed to', end, 'not seen', len(holes), 'contradictions', split[:3], flush=True)
        if len(split) > 3: return None
        for t in split: good.pop(t, None)
        if end > 200 and len(holes) <= end // 400: return {t: good[t] for t in sorted(good) if t > 3}

def save(name, meta, rows):
    OUT.mkdir(parents=True, exist_ok=True); buf = io.StringIO(); ts = sorted(rows)
    w = csv.DictWriter(buf, rows[ts[0]].keys(), lineterminator='\n'); w.writeheader(); w.writerows(rows[t] for t in ts)
    (OUT / f'{name}.csv.gz').write_bytes(gzip.compress(buf.getvalue().encode(), 9, mtime=0))
    meta.update(passes=len(rows), first=ts[0], last=ts[-1], not_seen=[t for t in range(ts[0], ts[-1]) if t not in rows])
    s = json.dumps(meta, indent=1); s = re.sub(r'\[[\d,\s]+\]', lambda m: re.sub(r'\s+', ' ', m[0]), s)
    (OUT / f'{name}.json').write_text(s + '\n', encoding='utf-8', newline='\n')

def record(world, level, seeds, game, start=None, bonus=None, difficulty=1, extra=(), suffix='', given=None, file=None):
    name = (f'bonus{bonus:03}' if bonus is not None else f'w{world:02}l{level}') + (suffix and '_' + suffix)
    best = None; kw = dict(start=start, bonus=bonus, difficulty=difficulty, extra=extra)
    for s in seeds:
        mac = given or macro(s, bonus is not None); rows = play(world, level, mac, game, **kw)
        if rows and (best is None or score(rows) > score(best[1])): best = (None if given else s, rows, mac)
    if not best: return
    rows = agree(name, lambda: play(world, level, best[2], game, **kw), [best[1]])
    if rows: save(name, {'world': world, 'level': level, 'bonus': bonus, 'difficulty': difficulty, 'start': start, 'seed': best[0],
                          **({'file': Path(file).as_posix()} if file else {'macro': best[2]})}, rows)

def recheck(name, game):
    m = json.loads((OUT / f'{name}.json').read_text()); old = openrows(OUT / f'{name}.csv.gz')
    extra = [c for c in next(iter(old.values())) if c in FIELD and c not in LEVEL + BONUS + ['GameTick']]
    rows = agree(name, lambda: play(m['world'], m['level'], given_macro(m), game, m['start'], m['bonus'], m.get('events') or (), extra, m.get('difficulty', 1)))
    if not rows: print(name, 'NOT RECHECKED'); return
    bad = {t: [c for c in old[t] if old[t][c] != rows[t][c]] for t in rows if t in old and old[t] != rows[t]}
    gone = [t for t in old if t not in rows]
    print(f'{name}: {len(rows)} rows, {len(bad)} corrected {sorted({c for x in bad.values() for c in x})}, '
          f'{len([t for t in rows if t not in old])} added, {len(gone)} no longer confirmed', flush=True)
    save(name, m, rows)

def openrows(p):
    f = gzip.open(p, 'rt') if str(p).endswith('.gz') else open(p, newline='')
    return {int(r['GameTick']): r for r in csv.DictReader(f)}

LISTS = ('Ammo', 'Actors', 'Shots')

def compare(refname, othername, columns=None, span=None):
    ref, other = openrows(refname), openrows(othername)
    if not ref: print('the reference holds no rows'); return 2
    ts = [t for t in sorted(ref) if span is None or span[0] <= t <= span[1]]
    if not ts: print('the reference holds no rows in that range'); return 2
    all_cols = [c for c in next(iter(ref.values())) if c != 'GameTick']
    have = next(iter(other.values()), {}); want = columns or all_cols
    unknown = [c for c in want if c not in all_cols]
    if unknown: print('no such column in the reference:', *unknown); return 2
    norm = lambda c, v: None if v is None else ' '.join(v.split()) if c in LISTS else v.strip()
    absent = [c for c in want if c not in have]; cols = [c for c in want if c in have]
    gaps = [t for t in ts if t not in other]
    bad = None
    for t in ts:
        if t in other:
            bad = [c for c in cols if norm(c, ref[t][c]) != norm(c, other[t][c])]
            if bad: break
    brief = lambda x: f"{len(x)} ({', '.join(map(str, x[:8]))}{', ...' if len(x) > 8 else ''})"
    print(f'reference: passes {ts[0]}-{ts[-1]}, {len(ts)} recorded, {ts[-1] - ts[0] + 1 - len(ts)} not seen in the original (no statement about them)')
    print(f'tested:    {len(ts) - len(gaps)} passes x {len(cols)} of {len(all_cols)} columns')
    if columns and len(want) < len(all_cols): print('not asked for:', *[c for c in all_cols if c not in want])
    if absent: print('INCOMPLETE: columns missing in the tested file:', *absent)
    if gaps: print('INCOMPLETE: passes missing in the tested file:', brief(gaps))
    if bad:
        print(f'DIFFERENT at pass {t}:', *(f'  {c}: reference {ref[t][c]} | tested {other[t][c]}' for c in bad), sep='\n'); return 1
    if absent or gaps: print('no difference in what could be compared, but the tested file is incomplete'); return 2
    print('SAME'); return 0

def main():
    ap = argparse.ArgumentParser(); ap.add_argument('what', choices=['record', 'bonus', 'all', 'recheck', 'macro', 'compare']); ap.add_argument('args', nargs='*')
    ap.add_argument('--seed', type=int, nargs='*', default=[1, 2]); ap.add_argument('--jobs', type=int, default=5); ap.add_argument('--start', type=int, nargs=2)
    ap.add_argument('--columns', type=lambda s: s.split(',')); ap.add_argument('--passes', type=lambda s: tuple(map(int, s.split('-'))))
    ap.add_argument('--difficulty', type=int, default=1); ap.add_argument('--extra', type=lambda s: s.split(','), default=()); ap.add_argument('--game', default='ref0')
    ap.add_argument('--suffix', default=''); ap.add_argument('--file', help='a MACRO.n file: its level and its input'); ap.add_argument('--macro', help='this input instead of a random one')
    a = ap.parse_args()
    if a.what == 'compare': return compare(*a.args, a.columns, a.passes)
    if a.what == 'macro':
        m = json.loads((OUT / f'{a.args[0]}.json').read_text())
        Path(a.args[1]).write_bytes(o.macro_file(given_macro(m), m.get('difficulty', 1), m['level'], m['world'], 0xFFFF if m['bonus'] is None else m['bonus'])); return
    if a.file:
        b = Path(a.file).read_bytes(); bonus, level, world, _ = struct.unpack_from('<4H', b); mac = words(b[8:])
        end = next(i for i, x in enumerate(b[8:]) if x & 0x80); assert o.macro_file(mac, 0, 0, 0, 0)[8:8 + end] == b[8:8 + end]
        return record(world if bonus == 0xFFFF else 50, level, a.seed, a.game, bonus=None if bonus == 0xFFFF else bonus, difficulty=a.difficulty, extra=a.extra, suffix=a.suffix, given=mac, file=a.file)
    given = {'start': a.start, 'difficulty': a.difficulty, 'extra': a.extra, 'suffix': a.suffix, 'given': a.macro}
    if a.what == 'record': return record(int(a.args[0]), int(a.args[1]), a.seed, a.game, **given)
    if a.what == 'bonus': return record(50, 0, a.seed, a.game, bonus=int(a.args[0]), **given)
    if a.what == 'recheck':
        free = [f'ref{i}' for i in range(a.jobs)]
        def again(n):
            g = free.pop()
            try: recheck(n, g)
            except Exception as e: print(n, repr(e), flush=True)
            finally: free.append(g)
        with ThreadPoolExecutor(a.jobs) as ex: list(ex.map(again, a.args or [f.name[:-5] for f in sorted(OUT.glob('*.json'))]))
        return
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
