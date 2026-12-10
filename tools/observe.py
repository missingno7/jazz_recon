"""Run a COPY of the pinned original JAZZ.EXE silently in DOSBox-X and log its variables, one row per game tick.

    python tools/observe.py --world 50 --level 0 --macro ".8 R25 RJ12 R5 E" --ticks 240 --out jump.csv
    python tools/observe.py --bonus 28 --macro ".80 J30 E" --words "FloorDiv JumpY" --out bonus.csv
    python tools/observe.py --cmd "JAZZ LAMEPLAY B 28 0" --wait none --ticks 400 --dump ds.bin

    python tools/observe.py --data registered --world 22 --level 0 --start 20 30 --poke "0- InvincibleTime=1000" ...

--data registered adds the data of the CD (worlds 0-23 and 30-41) to the copy of v1.3 HH94. --start X Y moves the hero's start to
that tile and --event X Y N puts event N there (in the copied level file). --poke "FROM[-[TO]] NAME=VALUE ..." (repeatable) writes
game variables (words; NAME+k = byte offset, NAME=VALUEb = a byte) after each pass in the range. --game NAME uses its own copy
of the game, so that several runs can go on at once.

For single questions about the original (docs/notes/runtime_experiments.md), not a test framework. Input comes from a generated
MACRO.1 that the menu's attract cycle plays after 10 idle seconds, so no keys are needed. Macro words: letters L R U D
(direction) F (fire) W (weapon) J (jump) or . (nothing), then the number of samples (1 sample = 4 passes); E = end of demo.
The Actors column lists the live actors as slot:kind:EventNo:x:y:hitpoints:facing:frame, Shots the shots as slot:x:y:vx:vy:sprite:tag. A row sampled while the game was busy (level load) can be torn.
Addresses come from build/full/bpc/JAZZ.MAP (run tools/verify.py or build_full.py first), copied once to build/observe/JAZZ.MAP
(the addresses never change; delete the copy after renaming variables). The game copy and all output live
in build/observe/. One emulator per run, killed by a job object when the script ends."""
import argparse, csv, ctypes as C, ctypes.wintypes as W, hashlib, json, re, shutil, struct, subprocess, sys, time
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
HERE = ROOT / 'build' / 'observe'
ASSET = ROOT / 'assets/dos_v1.3_hh94'
DOSBOX = 'C:/tools/dosbox-x/dosbox-x.exe'
EXE_SHA = '928d2623'
k = C.WinDLL('kernel32', use_last_error=True)
k.OpenProcess.restype = W.HANDLE
k.CreateJobObjectW.restype = W.HANDLE
k.VirtualQueryEx.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t]
k.VirtualQueryEx.restype = C.c_size_t
k.WriteProcessMemory.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t, C.POINTER(C.c_size_t)]
k.ReadProcessMemory.argtypes = [W.HANDLE, C.c_void_p, C.c_void_p, C.c_size_t, C.POINTER(C.c_size_t)]
k.AssignProcessToJobObject.argtypes = [W.HANDLE, W.HANDLE]
k.SetInformationJobObject.argtypes = [W.HANDLE, C.c_int, C.c_void_p, W.DWORD]
C.WinDLL('winmm').timeBeginPeriod(1)

class MBI(C.Structure):
    _fields_ = [('Base', C.c_void_p), ('AllocBase', C.c_void_p), ('AllocProt', W.DWORD), ('Part', W.WORD),
                ('Size', C.c_size_t), ('State', W.DWORD), ('Prot', W.DWORD), ('Type', W.DWORD)]

def data_image():
    """Initialised part of the DATA segment (NE segment 11) of the game."""
    d = (ASSET / 'JAZZ.EXE').read_bytes()
    assert hashlib.sha256(d).hexdigest().startswith(EXE_SHA)
    ne = struct.unpack_from('<I', d, 0x3C)[0]
    segtab = ne + struct.unpack_from('<H', d, ne + 0x22)[0]
    shift = struct.unpack_from('<H', d, ne + 0x32)[0]
    n = struct.unpack_from('<H', d, ne + 0x0E)[0]          # automatic data segment number
    ofs, ln, fl, alloc = struct.unpack_from('<4H', d, segtab + 8 * (n - 1))
    return d[ofs << shift:(ofs << shift) + (ln or 65536)]

SYM = {}
MAP = HERE / 'JAZZ.MAP'                                     # own copy: a build removes the other for a while
if not MAP.exists(): HERE.mkdir(parents=True, exist_ok=True); shutil.copy(ROOT / 'build/full/bpc/JAZZ.MAP', MAP)
for line in MAP.read_text('latin-1').splitlines():
    m = re.match(r' 000B:([0-9A-F]{4})\s+(\S+)', line)
    if m: SYM.setdefault(m[2], int(m[1], 16))

class Game:
    def __init__(s, cmd, limit, cycles='fixed 60000', game='game'):
        s.game = HERE / game
        s.deadline = time.perf_counter() + limit
        args = [DOSBOX, '-silent', '-nogui', '-nomenu', '-fastlaunch', '-defaultconf',
                '-set', 'cpu core=normal', '-set', 'cpu cputype=486', '-set', f'cpu cycles={cycles}',
                '-set', 'dos xms=true', '-set', 'mixer nosound=true', '-set', 'speaker pcspeaker=false',
                '-set', 'joystick joysticktype=none', '-set', 'sblaster sbtype=none',
                '-c', f'mount c {s.game}', '-c', 'c:', *[x for c in cmd.split(';') for x in ('-c', c.strip())], '-c', 'exit']
        s.job = k.CreateJobObjectW(None, None)
        info = (C.c_byte * 144)()
        C.cast(info, C.POINTER(W.DWORD))[4] = 0x2000        # KILL_ON_JOB_CLOSE
        k.SetInformationJobObject(s.job, 9, info, 144)
        s.p = subprocess.Popen(args, cwd=s.game, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                               stderr=subprocess.DEVNULL, creationflags=0x08000000)
        k.AssignProcessToJobObject(s.job, int(s.p._handle))
        s.h = k.OpenProcess(0x0438, False, s.p.pid)         # QUERY_INFORMATION | VM_READ | VM_WRITE | VM_OPERATION
        s.base = None

    def read(s, addr, n):
        b = C.create_string_buffer(n); got = C.c_size_t()
        if not k.ReadProcessMemory(W.HANDLE(s.h), addr, b, n, C.byref(got)): return None
        return b.raw

    def write(s, addr, b):
        n = C.c_size_t()
        assert k.WriteProcessMemory(W.HANDLE(s.h), addr, bytes(b), len(b), C.byref(n))

    def poke(s, spec):
        """NAME=VALUE: a word; NAME+k: k bytes further; a value that ends in b: one byte."""
        name, v = spec.split('='); name, _, o = name.partition('+')
        b = v.endswith('b'); n = int(v.rstrip('b'), 0)
        s.write(s.base + SYM[name] + int(o or "0", 0), struct.pack('<B', n & 255) if b else struct.pack('<H', n & 0xFFFF))

    def find(s):
        img = data_image(); sig = img[0x1B2:0x1C2]
        a, hits = 0, []
        m = MBI()
        while k.VirtualQueryEx(s.h, a, C.byref(m), C.sizeof(m)):
            if m.State == 0x1000 and m.Prot in (4, 0x40) and m.Size <= 1 << 30:
                buf = s.read(m.Base, m.Size)
                i = buf.find(sig) if buf else -1
                while i >= 0:
                    if i >= 0x1B2: hits.append((m.Base or 0) + i - 0x1B2)
                    i = buf.find(sig, i + 1)
            a = (m.Base or 0) + m.Size
        return hits

    def locate(s):
        """DGROUP = the hit whose BSS is live: SegA000-like selectors aside, its Ticks variable advances."""
        while time.perf_counter() < s.deadline and s.p.poll() is None:
            hits = s.find()
            if hits:
                t = [s.read(h + SYM['Ticks'], 4) for h in hits]
                time.sleep(0.2)
                live = [h for h, x in zip(hits, t) if s.read(h + SYM['Ticks'], 4) != x]
                print(f'signature hits {[hex(h) for h in hits]} live {[hex(h) for h in live]}', flush=True)
                if len(live) == 1:
                    s.base = live[0]
                    return True
            time.sleep(0.3)
        return False

    def u16(s, name):
        return struct.unpack('<H', s.read(s.base + SYM[name], 2))[0]

    def close(s):
        if s.p.poll() is None: s.p.kill()
        s.p.wait(10)
        k.CloseHandle(W.HANDLE(s.h)); k.CloseHandle(W.HANDLE(s.job))

REG = ROOT / 'assets/dos_v1.3_cd'                           # same JAZZ.EXE (as FILE0001.EXE) with all the levels

def unrle(b, o):
    """(data, offset after the chunk) of the run-length chunk at o."""
    end = o + 2 + struct.unpack_from('<H', b, o)[0]
    p, out = o + 2, bytearray()
    while p < end:
        n = b[p] & 127
        if b[p] & 128: out += b[p + 1:p + 2] * n; p += 2
        elif n: out += b[p + 1:p + 1 + n]; p += 1 + n
        else: out += b[p + 1:p + 2]; break
    return out, end

def rle(d):
    out = bytearray()
    for i in range(0, len(d) - 1, 127):
        c = d[i:min(i + 127, len(d) - 1)]
        out += bytes([len(c)]) + c
    out += bytes([0, d[-1]])
    return struct.pack('<H', len(out)) + out

def patch_level(g, world, level, start, events):
    name = f'LEVEL{level}.{world:03}'
    b = (REG if not (ASSET / name).exists() else ASSET).joinpath(name).read_bytes()
    tiles, p0 = unrle(b, 39)
    for x, y, n in events:
        o = (x * 64 + y) * 2; w = struct.unpack_from('<H', tiles, o)[0]
        struct.pack_into('<H', tiles, o, w & 0x80FF | n << 8)
    p = p0
    for _ in range(7): p += 2 + struct.unpack_from('<H', b, p)[0]
    p += 0x99 + 0x40 + 0x120 + 39 + 0x27
    rest = bytearray(b[p0:])
    if start: struct.pack_into('<HH', rest, p - p0, *start)
    (g / name).write_bytes(b[:39] + (rle(tiles) if events else b[39:p0]) + rest)

def patch_bonus(g, bonus, start):
    name = f'BONUSMAP.{bonus:03}'
    b = bytearray((REG if not (ASSET / name).exists() else ASSET).joinpath(name).read_bytes())
    p = 90 + 9 + 22 + 13 + 0x800 + 0x200                   # LoadBonusMap: editor text .. animation names, then three chunks
    for _ in range(3): p += 2 + struct.unpack_from('<H', b, p)[0]
    struct.pack_into('<HH', b, p + 0x20 + 0x90 + 6, *start)
    (g / name).write_bytes(b)

def prepare(world, level, macro, diff, bonus=0xFFFF, game='game', data='hh94', start=None, events=()):
    g = HERE / game
    HERE.mkdir(parents=True, exist_ok=True)
    if not g.exists():
        shutil.copytree(ASSET, g, ignore=shutil.ignore_patterns('*.zip', 'SETUP.EXE', 'HELPME.EXE'))
    if data == 'registered' and not (g / 'LEVEL0.000').exists():
        for f in REG.iterdir():
            if re.match(r'(LEVEL|BLOCKS|SPRITES|PLANET|BONUS|CDBONUS|SONG|SECRET|SOUNDS|ENDE|BOSS)', f.name) and not (g / f.name).exists():
                shutil.copy(f, g / f.name)
    if bonus == 0xFFFF and (g / f'LEVEL{level}.{world:03}').exists(): patch_level(g, world, level, start, events)
    if bonus != 0xFFFF and start: patch_bonus(g, bonus, start)
    drv = (g / 'MDRV002D.MUS').read_bytes()                 # PC speaker "card"
    (g / 'SOUNDCRD.INF').write_bytes(drv[:24] + b'\x0cMDRV002D.MUS\0')
    cfg = bytes([0, 0, 0x4B, 0x4D, 0x48, 0x50, 0x38, 0x39, 0x1D, 0x36]) + struct.pack('<4H', 0, 0, 0, 0) \
        + bytes([0, 0, 0, 0x8C, 0xB4]) + struct.pack('<HH', 1, 2) + bytes([3]) + struct.pack('<I', 28)
    assert len(cfg) == 32
    (g / 'CONFIG.000').write_bytes(cfg)
    for f in g.glob('MACRO.*'): f.unlink()
    if macro: (g / 'MACRO.1').write_bytes(macro_file(macro, diff, level, world, bonus))

def macro_file(macro, diff, level, world, bonus):
    out = bytearray()
    for w in macro.split():
        m = re.match(r'([LRUDFWJE.]+)(\d*)$', w); keys = m[1]; n = int(m[2] or 1)
        x = 1 - ('L' in keys) + ('R' in keys); y = 1 - ('U' in keys) + ('D' in keys)
        out += bytes([x | y << 2 | 0x10 * ('F' in keys) | 0x20 * ('W' in keys) | 0x40 * ('J' in keys) | 0x80 * ('E' in keys)]) * n
    out = out[:1023] + bytes([0x85]) * (1024 - len(out[:1023]))
    return struct.pack('<4H', bonus, level, world, diff) + out

NAMES = ['GameTick', 'PlayerX', 'PlayerY', 'HeroSpeedX', 'HeroSpeedY', 'PlayerVy', 'ScrollX', 'ScrollY', 'MacroPos', 'JumpPower',
         'WaterLevel', 'FlyMode', 'IdleTimer', 'DeathTimer', 'RespawnTimer', 'FrameParity', 'FacingRight', 'SlideMode', 'LevelEndTimer',
         'FeetFree', 'HeadFree', 'JumpPressed', 'SubSecond', 'TimeLeft']
FORMAT = {'Integer': '<h', 'Word': '<H', 'Byte': '<B', 'ShortInt': '<b', 'Boolean': '<B', 'Longint': '<i'}
FIELD = {g['name']: (g['off'], FORMAT[g['t']]) for g in json.loads((ROOT / 'research/data/symmap.json').read_text())['globals']
         if isinstance(g['t'], str) and g['t'] in FORMAT}         # address and Pascal type of every plain variable
FIELD['RandSeed'] = (SYM['RandSeed'], '<I')                       # System's; here unsigned, as Random uses it

def get(d, name):
    off, fmt = FIELD[name]; return struct.unpack_from(fmt, d, off)[0]

LO, HI = 0, 0xF710

def snapshot(d):
    r = {}
    for n in NAMES + ['RandSeed', 'Ticks']: r[n] = get(d, n)
    used = d[SYM['ActorUsed']:SYM['ActorUsed'] + 48]
    acts = []
    for i in range(48):
        o = SYM['ActorTab'] + i * 0x2A
        x, y = struct.unpack_from('<hh', d, o + 0x26); fac, hp = struct.unpack_from('<bb', d, o + 8)
        if used[i]: acts.append(f'{i}:{d[o+4]}:{d[o+0x14]}:{x}:{y}:{hp}:{fac}:{d[o+7]}')
    r['Actors'] = ' '.join(acts)
    sh = []
    for i in range(16):
        x, y, vx, vy, tm, st, spr, tag = struct.unpack_from('<hhbbBBBB', d, SYM['ShotTab'] + i * 10)
        if spr: sh.append(f'{i}:{x}:{y}:{vx}:{vy}:{spr}:{tag}')
    r['Shots'] = ' '.join(sh)
    return r

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--world', type=int, default=50); ap.add_argument('--level', type=int, default=0)
    ap.add_argument('--macro', default=''); ap.add_argument('--diff', type=int, default=1)
    ap.add_argument('--cmd', default=''); ap.add_argument('--ticks', type=int, default=700)
    ap.add_argument('--limit', type=float, default=80); ap.add_argument('--out', default='run.csv')
    ap.add_argument('--cycles', default='fixed 60000'); ap.add_argument('--wait', default='macro')
    ap.add_argument('--dump', default=''); ap.add_argument('--bonus', type=int, default=0xFFFF)
    ap.add_argument('--trace', default=''); ap.add_argument('--words', default='', help='more variables, by name; their types come from the symbol map')
    ap.add_argument('--data', default='hh94', choices=['hh94', 'registered']); ap.add_argument('--game', default='')
    ap.add_argument('--start', type=int, nargs=2); ap.add_argument('--poke', action='append', default=[])
    ap.add_argument('--event', type=int, nargs=3, action='append', default=[])
    a = ap.parse_args()
    a.game = a.game or ('game' if a.data == 'hh94' else a.data)
    pokes = []
    for s in a.poke:
        rng, *specs = s.split(); lo, dash, hi = rng.partition('-')
        pokes.append((int(lo), int(hi or 1 << 30) if dash else int(lo), specs))
    NAMES.extend(a.words.split())
    prepare(a.world, a.level, a.macro, a.diff, a.bonus, a.game, a.data, a.start, a.event)
    g = Game(a.cmd or f'JAZZ LAMEPLAY {a.world} {a.level}', a.limit, a.cycles, a.game)
    rows, missed, torn, tlast, pre = [], 0, 0, None, None
    try:
        if not g.locate():
            print('DGROUP not found; process state', g.p.poll()); return
        t0 = time.perf_counter()
        if a.wait == 'macro':
            while time.perf_counter() < g.deadline and not (g.u16('MacroNo') == 1 and g.u16('GameTick') == 0): time.sleep(0.001)
        last = None
        while time.perf_counter() < g.deadline and len(rows) < a.ticks and g.p.poll() is None:
            t = g.u16('GameTick')
            if t == last:
                if a.trace and t == 0:                       # before / during pass 0: state changes and the last sample
                    d = g.read(g.base, HI); s0 = snapshot(d)
                    tup = {n: s0[n] for n in a.trace.split()}
                    if tup != tlast:
                        print(round(time.perf_counter() - t0, 2), tup, flush=True); tlast = tup
                    pre = {n: s0[n] for n in ('GameTick', 'FrameParity', 'RandSeed')}
                time.sleep(0.0005); continue
            if a.trace and pre: print('last sample before', t, pre); pre = None
            now = time.perf_counter()
            time.sleep(0.004)
            while g.u16('DrawQueueLen') and time.perf_counter() < now + 0.012: time.sleep(0.0003)  # the pass ends by emptying it
            d = g.read(g.base, HI)
            r = snapshot(d)
            if r['GameTick'] != t:  torn += 1
            if last is not None and ((t - last) & 0xFFFF) != 1: missed += 1
            last = r['GameTick'] & 0xFFFF
            for lo, hi, specs in pokes:
                if lo <= last <= hi:
                    for x in specs: g.poke(x)
            r['ms'] = round((now - t0) * 1000, 1)
            rows.append(r)
            if a.dump and len(rows) == a.ticks: Path(HERE / a.dump).write_bytes(d)
            if a.wait == 'macro' and g.u16('MacroNo') == 0 and r['LevelEndTimer'] > 0x40: break
        if a.dump: Path(HERE / a.dump).write_bytes(g.read(g.base, HI))
    finally:
        g.close()
    print(f'rows {len(rows)} missed {missed} late {torn} exit {g.p.returncode}')
    if rows:
        out = HERE / a.out; out.parent.mkdir(parents=True, exist_ok=True)
        with out.open('w', newline='') as f:
            w = csv.DictWriter(f, rows[0].keys()); w.writeheader(); w.writerows(rows)
if __name__ == '__main__':
    main()
