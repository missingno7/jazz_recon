# Existing reverse-engineering projects relevant to a byte-matching JAZZ.EXE reconstruction

Survey date: 2026-12-09. Our oracle: `JAZZ.EXE`, 226,304 bytes, dated 1994-07-30, "v1.00",
Borland Pascal 7 protected-mode NE run under RTM/DPMI16BI (the stub loads `rtm.000` and `dpmi.000`).

The repositories are cloned (read-only, no binaries run) under
`C:\Users\jiriv\AppData\Local\Temp\claude\s\149755825386\scratchpad\repos\`:

| Repo | Commit studied | Notes |
|---|---|---|
| AlisterT/openjazz | a1626f4 (2026-09-01), full history, 558 commits | GPL-2 reimplementation |
| sp00nznet/jazz-recomp | 8054cdc (2026-11-20), 10 commits | static recompilation, MIT |
| sp00nznet/pcrecomp | a23ba8b (2026-12-07) | the toolkit jazz-recomp runs on: NE parser, code map, lifter |
| ashdnazg/socher | 8c7216c (2026-02-01) | matching decompilation of a Turbo Pascal 3 game |
| ramikg/tdinfo-parser | 8516911 (2023-06-03) | IDAPython TDInfo importer |
| tanepiper/game-frame | c30e3fc (2026-11-07) | the "re-ghidra" skill and its DOS/NE tools |

Labels used below: **FACT** means stated in the cited file or code. **INFERENCE** is my own
reading. **UNVERIFIED** means it came from the web survey and I did not check it against a
primary file.

---

## 0. Bottom line

1. **Nobody has published a disassembly, IDB, Ghidra project, symbol map or decompilation of
   any JJ1 executable.** Searches of GitHub and the web turned up only JJ2 RE work.
   jazz-recomp comes closest, but its function names are mechanical `segNNN_XXXX`, and it
   targets a **different build** from ours (section 2.1).
2. **jazz-recomp's target is the CD v1.2 `FILE0001.EXE`** (234,752 bytes, 1994-10-17). It is
   not our 226,304-byte v1.00 `JAZZ.EXE`, and it publishes no hash. All of its offsets
   (`seg004_3D31`, `DS:E9A2`, and so on) are for that build. Use them only as hints about
   structure.
3. **OpenJazz is the best source for the data formats.** It was largely worked out from the data
   files, not the exe. One exception is the savegame cipher, which a contributor checked
   against the original in DOSBox-X and Ghidra. That cipher is BP7's `System.Random` and
   `Randomize`, which is direct evidence of RTL usage (section 1.10).
4. **OpenJazz has no explicit version-detection table.** It infers the version from which files
   exist and their sizes (section 1.12).
5. **Tooling worth reusing:**
   - game-frame's `tools/dos/tdinfo.py` reads TDINFO from **NE** files; ramikg's parser is
     MZ-only.
   - game-frame's `dos_emu` is an NE protected-mode emulator with Ghidra-style selectors and
     RTM.5/6/21 support.
   - pcrecomp's `ne_codemap.py` does recursive descent with Borland-aware seeds.
   - socher, ZZT reconstruction and borland-reborn are precedents for Pascal matching builds.

---

## 1. OpenJazz (AlisterT/openjazz)

### 1.1 Nature and provenance

- **FACT:** OpenJazz is a C++/SDL reimplementation that loads the original data files. It was
  started by AJ Thomson in 2005 and is now maintained by Carsten Teibes (`README.md`).
- **FACT:** `res/unix/OpenJazz.6.adoc:67-70` claims compatibility with "all released versions of
  Jazz Jackrabbit 1": the Shareware Episodes, "Holiday Hare" and "Holiday Hare '95", the CD with
  "The Lost Episodes", and the "Complete" edition.
- **FACT:** Credits in the code name the people the formats came from:
  - "Feline and the JCS94 team" (`jj1levelload.cpp:~907`)
  - "Doubble Dutch" for the water level bytes (`:895`)
  - "Unknown/Violet" for the palette rotations (`:1027`)
- **FACT:** Only one place in the code cites RE of the exe, `src/jj1/save/jj1save.cpp:22-25`:
  > "This algorithm has been found out by CYBERDEViL by analysing the Assembly in DoxBox-X ...
  > https://codeberg.org/CYBERDEV/JJSave/ It has been further verified by disassembling the
  > executable in GHIDRA"
  - The Ghidra project was not published. The Codeberg JJSave repository is a possible lead; I
    did not fetch it.
- **INFERENCE:**
  - The engine timing is fitted by eye: millisecond timers and fixed-point `ITOF(x) = x<<10`
    (`types.h:52-53`), with speed constants such as `PXS_WALK ITOF(150)` in
    `jj1levelplayer.h:81-93`.
  - None of the physics constants are claimed to come from the exe, so treat them as
    approximations only.
  - The demo-macro rate of 1 byte per 76 ms (`jj1demolevel.cpp:138`) is empirical too.

### 1.2 Generic file primitives (`src/io/file.cpp`)

**JJ1 RLE**, `File::loadRLE`, `file.cpp:419-465`, and `unpackRLE` in `util.cpp:283`:
- An optional u16 block length comes first.
- Then a stream of codes:
  - bit 7 set: repeat the next byte `code&0x7F` times;
  - bit 7 clear and nonzero: copy `code` literal bytes;
  - `0x00`: write one following byte, then **end**.
- `skipRLE` (`:470`) reads the u16 length and seeks past the block.
- **INFERENCE:** OJ's bounds check `pos+amount >= length` is off by one: it rejects runs that
  exactly fill the buffer. That is an OJ quirk, not the original's. ModdingWiki's RLE page
  states the same scheme (from the web survey).

**Palette**, `loadPalette` (`file.cpp:~705`):
- 256×3 bytes of 6-bit VGA DAC values, either raw or RLE.
- OJ expands them as `(v<<2)+(v>>4)`. That expansion is OJ's display choice; the original
  writes 6-bit values straight to the DAC.

**"Scrambled" pixels**, `loadPixels(length)`, `file.cpp:602`:
- Stored by planes: `sorted[i] = raw[(i>>2) + (i&3)*(length>>2)]`, so all plane-0 pixels come
  first, then plane 1, and so on.
- **INFERENCE:** This is Mode X planar order. The original copies each plane straight to VRAM
  with the map mask set.

**Masked scrambled pixels**, `loadPixels(length, key)`, `file.cpp:634`:
- First a 1-bit-per-pixel mask, packed 4 pixels per byte in the low nibble, in plane order.
- Then only the opaque pixels.
- OJ has a strange `while (pixels==key) read` loop.
- **INFERENCE:** This mask-plus-opaque-pixels layout is exactly the input a *sprite compiler*
  needs: it emits `mov [si+d],imm` only for opaque pixels. That fits jazz-recomp's compiled
  sprites (section 2.6).

**Other primitives:**
- `loadTerminatedString(max)`: a Pascal string (length byte, then text) padded to a fixed
  field. **INFERENCE:** these are BP `string[N]` fields written by `BlockWrite`.
- `loadFileName` reads an 8.3 name.

### 1.3 Level file `LEVELx.yyy` (`jj1levelload.cpp`, `JJ1Level::load`)

**Header and file naming:**
- Header `"DD"` followed by `0x1A` (`:536`).
- Level data starts at file offset 39 (the first 39 bytes are not explained).
- Names come from `createFileName("LEVEL", level, world)`, giving `LEVEL<l>.<www>`.
  - `.0` = level one, `.1` = level two, `.2` = the secret level (`:476-491`).
  - Planet name: `PLANET.<www>`, skip 2 bytes, then a Pascal string (`:444-467`).

**Skip sequence used to reach the trailer** (`:545-559`): seek 39, skip 8 RLE blocks, +598
bytes, skip 1 RLE block, +4, skip 2 RLE blocks, +25, skip 1 RLE block, +3. Then, in order:

| Field | Location / encoding |
|---|---|
| `levelNum` | `byte ^ 210` (`:565`) |
| `worldNum` | `byte ^ 4` (`:568`), a light obfuscation |
| `nEnemies` | u16 Easy (Medium uses the same), u16 Hard, u16 Turbo |
| `nItems` | u16 |
| Tileset extension | `string[3]`; `"999"` means `BLOCKS.<world>`, otherwise `BLOCKS.<ext>` (`:583`) |

**Main block order from offset 39:**

| # | Block | Size / layout | Notes |
|---|---|---|---|
| 1 | Grid | RLE, `256*64*2` bytes, **column-major**: index `(y + x*64)*2` | byte0 = tile; byte1: bit 7 = black background, bits 0-6 = event index (`:626-643`) |
| 2 | Tile transparency | RLE | OJ ignores it |
| 3 | Masks | RLE, `(60*4+16)*8` bytes, 8×8 1-bit masks per tile | **16 extra masks of unknown use** (`:652`) |
| 4 | Event paths | RLE, `16 << 9` bytes | per path: u16 length, then s8 y and s8 x (×4) pairs |
| 5 | Event set | RLE, `127 * 32` bytes | layout in 1.4 |
| 6 | Event names | RLE, `127 * 16` | usually empty |
| 7 | Anim set | RLE, `128 * 64` bytes | layout in 1.4 |
| 8 | Anim names | RLE | usually empty |
| 9 | Level-block names, compression info | `16 * 9` + 9 raw bytes | |
| 10 | Sound map | 32 × u16 sample rate, then 32 × `string[8]` sample name | |
| 11 | Music | `string[12]` | |
| 12 | Start cutscene | `string[12]` | usually empty; OJ skips 13 |
| 13 | End-of-episode scene | `string[12]` | |
| 14 | Editor tileset files | 39 raw bytes | |
| 15 | Trailer | u16 startX, u16 startY, byte nextLevel, byte nextWorld, u16 jumpHeight (`(v-0xFFFF)/2`, usually -5), u16 unknown, u16 waterLevel (+17), byte Jazz anim speed (usually 119), u16 unknown/end-marker | |
| 16 | Player anims | RLE, 38 × 2 bytes | |
| 17 | Misc anims | 4 raw bytes | sparkle, devil head, explosion 1, explosion 2 |
| 18 | Bullet set | RLE, `32 * 20` bytes | |
| 19 | Bullet names | RLE, `32 * 21` | |
| 20 | Palette effect type | byte | sky, 2D or 1D parallax, water |
| 21 | Sky orb | byte flag + byte tile | |
| 22 | Level sounds | 11 bytes | |
| 23 | Level anims | 11 bytes | |

Level time limit: `(5 - difficulty) * 2 min` (`:1084`).

**Palette rotations** OJ applies to every level (`:1017-1043`):

| Start | Length | Speed |
|---|---|---|
| 112 | 4 | F32 |
| 116 | 8 | F16 |
| 124 | 3 | F16 |
| 132 | 8 | F16 (conditional) |
| 160 | 32 | −F16 (conditional) |
| 192 | 32 | −F32 (conditional) |
| 224 | 16 | F16 (conditional) |

- **FACT:** The OJ comment admits this rule is wrong for "a few levels". **INFERENCE:** the
  original must take these per level or per tileset from somewhere, which is still unknown.

### 1.4 Record layouts (likely mirrors of the game's Pascal records)

**Event, 32 bytes** (`jj1levelload.cpp:710-739`, struct in `jj1level.h:166-189`):

| Offset | Field |
|---|---|
| 0 | difficulty |
| 2 | reflection |
| 4 | movement (behaviour id) |
| 5 | left anim |
| 6 | right anim |
| 8 | magnitude |
| 9 | strength (hits) |
| 10 | modifier |
| 11 | points |
| 12 | bullet |
| 13 | bulletPeriod |
| 15 | speed (+1) |
| 17 | animSpeed (+1) |
| 21 | sound |
| 22 | multiA |
| 23 | multiB |
| 24 | pieceSize |
| 25 | pieces |
| 26 | angle |
| 28 | left finish anim |
| 29 | right finish anim |
| 30 | left shoot anim |
| 31 | right shoot anim |

**Unknown event bytes: 1, 3, 7, 14, 16, 18, 19, 20, 27.** **INFERENCE:** with 2-byte gaps
before several fields, some of these may be Pascal `Integer`s whose high byte is zero.

**Anim, 64 bytes** (`:787-803`, `Anim::setData`):

| Offset | Field |
|---|---|
| 0 | shootX |
| 1 | shootY |
| 2 | accessory anim |
| 3 | accessoryX |
| 4 | accessoryY |
| 5 | yOffset |
| 6 | frame count (max 19) |
| 7-25 | sprite indices |
| 26-44 | per-frame x offsets |
| 45-63 | per-frame y offsets |

**Bullet, 20 bytes** (`jj1bullet.h:36-44`):

| Offset | Field |
|---|---|
| 0 | sprite(s) |
| 4 | xspeed |
| 8 | yspeed |
| 12 | gravity |
| 16 | finish anim |
| 17 | finish sound |
| 18 | behaviour |
| 19 | start sound |

**INFERENCE:** the fields at 0, 4, 8 and 12 are probably 4-entry arrays, one per direction or
difficulty.

**Other constant tables in `jj1level.h`:**
- Player anim indices: 38 entries, `PA_*` at `:58-96`.
- Level-sound slots: 11, `LSND_*` at `:110-121`, including unknown slots 5 and 8.
- Level-anim slots: 11, `LA_*` at `:124-135`. Slot 8 is unknown and usually 31. Slot 9 (`ICY`):
  0 = normal, 1 = shiver and slide, >1 = shiver only.
- Grid size 256×64, 127 events, 128 anims, 32 bullets, 32 sounds, 16 paths, 60 tiles per
  tileset, at most 4 tilesets, tile colour key 127, sprite key 254 (`:42-57`).

### 1.5 Event identifiers

**Movement ("behaviour") ids**, `jj1standardevent.cpp`:

| Status | Ids |
|---|---|
| Implemented | 1 sink, 2 walk side to side, 3 seek Jazz, 4 walk and go down hills, 6 path from level file, 7 flying snake (path + tail), 11 sink to ground, 12 horizontal back and forth, 13 up and down, 16 move across level, 21 destructible block, 25 float up / belt, 26 flip anim, 29 rotate, 30 swing, 31/32 horizontal platforms, 33 Sparks-like follow, 34 launching, 35 non-floating Sparks follow, 36 like 4 but stays on screen, 37/38 sucker tubes / repel, 53 Dreempipes turtles |
| Guessed, marked `@todo` | 8 bird-like following, 14 rapid back and forth, 15 rise or lower to meet Jazz, 22 fall at a random spot and repeat, 24 crawl and go downstairs, 27 face Jazz, 39 collapsing floor, 41 switch anim periodically, 44 leap to greet Jazz, 46 "final" boss |
| Completely unknown | 5, 9, 10, 17, 18, 19, 20, 23, 40, 42, 43, 45, and everything above 46 except 53 |
| Special-cased in a pre-switch (`:66-96`) | 40 monochrome, 42 reflection, 45 semitransparency, 57 bubbles |

**Modifier ids**, `jj1levelplayer.cpp:451-650` (on pickup or kill) and `:718-810` (on contact):

| Id | Meaning | Id | Meaning |
|---|---|---|---|
| 0 | enemy / hurt | 19 | ammo |
| 1 | invincibility | 20 | ammo |
| 2 | health | 26 | fast-feet box |
| 3 | full health | 27 | end of level |
| 4 | extra life | 28 | belt |
| 5 | high-jump feet | 29 | upward spring |
| 7 | destructible-block helper | 30 | TNT |
| 8 | boss | 31 | water level |
| 9 | sand timer | 32 | float up / sideways |
| 10 | checkpoint | 33 | 1-hit shield |
| 11 | item | 34 | bird |
| 12 | rapid fire | 35 | airboard |
| 13 | warp | 36 | 4-hit shield |
| 15 | ammo | 37 | diamond |
| 16 | ammo | 38 | airboard off |
| 17 | ammo | 39 | ammo |
| 18 | ammo | 40 | ammo |
| | | 41 | bonus level |

- Ammo type 3 is "unknown" (`player.h:96`). The ammo types are blaster, toaster, missiles,
  bouncer, ?, TNT.
- Sound enum `SE::Type` (`sound.h:30-65`): INVULN, MACHGUN, BOOM, OW, YUM, FIRE, UPLOOP, ONEUP,
  PHOTON, WAIT, ORB, JUMPA, GODLIKE, YEAHOO, BIRDY, FLAMER, ELECTR, SPRING, ROCKET, STOP, BLOCK,
  then custom slots 22-32. These are probably the clip order in `SOUNDS.000`.

### 1.6 Tiles `BLOCKS.yyy` (`loadTiles`, `jj1levelload.cpp:328-390`)

- Two palettes (level, then sky), each RLE-wrapped.
- A third palette, which OJ skips. FIXME at `:344`: the background palettes actually alternate.
- Then up to 4 tilesets. Each starts with a 2-byte marker: `"ok"` means 60 RLE tiles of 32×32
  follow; two spaces mean an empty set.
- OJ checks that the file ends exactly after the last set.

### 1.7 Sprites `SPRITES.yyy` and `MAINCHAR.000` (`jj1levelload.cpp:138-305`)

- `SPRITES.yyy` header: u16 count, then `count` bytes "offset/4" and `count` bytes "y-offset".
- `MAINCHAR.000`: data starts at offset 2.
- The two files are read **in lockstep**. A `0xFF` byte followed by one more byte means "this
  sprite is in the other file". The sprite record is:

| Field | Encoding |
|---|---|
| width | u16 ×4 |
| height | u16 |
| (unused) | 2 bytes |
| mask offset | u16 |
| data length | u16 ×4 |

  - The pixel data is planar.
  - Masked sprites have height+1. **INFERENCE:** the extra row is the mask line, or a
    trailing row the original's compiler uses.
- **INFERENCE:** The mask-offset and length/4 fields are how the original sizes its
  compiled-sprite buffers.

### 1.8 Fonts

- **`.0FN`** (`font.cpp:60-160`):
  - Header `"Digital Dimensions"` + `0x1A`, then a space-width byte and a line-height byte.
  - Then per character: a u16 size and an RLE block whose first 4 bytes are u16 width and u16
    height, followed by linear (not planar) pixels.
  - Glyph order is mapped at `:131-150`: lowercase a-z = 1-26, uppercase 27-52, digits 53-62,
    punctuation at 101-116.
  - Files: FONT2, FONTBIG, FONTINY, FONTMN1, FONTMN2.
- **`FONTS.000` / `BONUS.000`** (`font.cpp:284-380`): u16 count (BONUS has u16 sprite count
  plus sprites first). Then per glyph: u16 width/4, u16 height, 4 skipped bytes, planar pixels.
  Colour key 254.
- **`PANEL.000`** (`main.cpp:281-320`, `jj1levelload.cpp:56-136`):
  - One RLE block of 46,272 bytes (320×144.6).
  - The big panel font is 40 glyphs of 8×8 at row 40 (" 0-9A-Z-:."). The small font is 13
    glyphs of 8×7 at row 48 ("0-9" and ∞).
  - The ammo icons are 6 × 64×26, planar, at row 55.

### 1.9 Other formats

**Cutscenes `.0SC`** (`jj1scene.cpp:207-255`, `jj1sceneload.cpp`):
- Header `"Digital Dimensions"` + `0x1A`, then a u32 data-directory offset, a u16 script count
  and u32 script offsets. The data directory holds u16 (count−1) and u32 offsets.
- **Data items** (`loadData`, `:440`):
  - A u16 length of `"AN"` means an animation.
  - Otherwise a type byte: 3/4 = RLE image (type 3 has a byte height); 5-7 = RLE image with 4
    bytes of metadata; anything else = palette.
- **Animation blocks** (`loadAni`, `:262`): a sequence of 2-char tags with u16 size.
  - `SL` sound list, then `PL` playlist (palette plus blocks).
  - Block tags: `11` background (RLE), `1L` background (compacted), `FF` full frame, `][`
    compacted frame, `RC`, `RR` reverse-at-end, `ST` sound tag, `_E` end, `00` (wait?).
  - **Unsupported or unknown:** `RN`, `RB`, `RL`, `MX`, `PB`.
- **Frame codecs:** `loadFullFrameMem` (`:93`) works on alternating transparent and opaque
  runs. Ops 0x00 copy, 0x20 copy from the previous line, 0x40/0x60 fill, 0x7F long skip.
  `loadCompactedMem` (`:172`) fills columns.
- **Script opcodes** (`jj1scene.h:62-87`): `# * - ? @ A E F G J K L P Q W X ] ^ _`, 0xA6, 0xA7,
  0xB1, 0xD9, 0xDB.
- **Known open points:**
  - The FF decoder has an "Unknown operation" path.
  - Fade versus stop music is unclear (`:612`).
  - ENDE4.0SC draws badly and ENDE6.0SC loops (commit bba2161).
  - ModdingWiki likewise lists animation-frame compression as not fully worked out (from the
    web survey).

**`SOUNDS.000`** (`sound.cpp:478-530`):
- Magic `"sfx"` + `0x1A` (OJ compares only 2 characters).
- A u32 at the end of the file gives the directory offset.
- Directory entries are 18 bytes: 12-char name, u32 offset, u16 length.
- Clips are raw 8-bit samples. The per-level sample rates come from the level file.

**Music `.PSM`:**
- These are MASI "ProTracker Studio" modules (`MENUSNG.PSM` and others). OJ plays them with
  libxmp-lite, modified to an "extended MASI player" (commit 97f06fb).
- **INFERENCE:** the original plays them through the MASI driver stack: `MDRV*.MUS` drivers
  selected by `SOUNDCRD.INF` (see 2.7).

**`PLANET.yyy`** (`jj1planet.cpp:45-80`): u16 id, Pascal-string name, a raw 768-byte palette, a
raw 64×55 image.

**`MACRO.n`** (demos; `jj1demolevel.cpp:60-90`, `mainmenu.cpp:278`):
- The first byte is the macro type. In the normal case the first u16 is nonzero.
- Then u16 level (≤9), u16 world (≤999), u16 difficulty, and 1024 bytes of input.
- Input bits: 0x80 = end; 0x01 = vertical mode (0x04 = not up); otherwise 0x02 = not left, and
  so on.
- `MACRO.1` to `MACRO.4` are probed.

**`BONUSMAP.yyy`** (`jj1bonuslevel.cpp`):
- Skip 90 bytes of editor names, then the tileset name as `string[8]` (giving `<name>.000`), 22
  bytes skipped, music as `string[12]`.
- Then 32 × 64-byte anims, raw; 32 × 16 anim names.
- RLE 256×256 tiles, RLE 16 × 16-byte events, RLE 256×256 event map.
- 16 × u16 rates and 16 × `string[8]` sound names.
- Marker u16 `0xFFFF`, u16 time, u16 gem count, u16 startX, u16 startY.
- The bonus tileset file holds an RLE 832×20 background (only 512 wide is used), a palette and
  60 RLE tiles.

**`MENU.000`** (`mainmenu.cpp:72-125`, `gamemenu.cpp:65-105`):
- Palette, background and highlight (RLE 320×200).
- Holiday Hare versions add a second set: three RLE blocks, chosen in December.
- Then the difficulty palette and screen, the episode palette, and **N × RLE 134×110 episode
  images until EOF**.

**Savegames `SAVE.0..SAVE.n`**: see 1.10.

### 1.10 Savegame cipher = Borland Pascal `Random`/`Randomize` (important for us)

**FACT:** `jj1save.cpp:27-100` documents the layout:
- A 16-char name padded with spaces, then `0x1A`.
- A u32 timestamp key: `(sec<<8|hund)<<16 | (hour<<8|min)`.
- `valueWithSalt(2000)` bytes of garbage, then a u32 data key.
- XOR-ed u16 values: level, planet, difficulty, unknown, unknown, unknown, world-display,
  unknown, unknown. Each XOR mask is `valueWithSalt(256)`.
- Garbage, then the creator string. The original engine's save ends in `"arjan"`
  (`:214`). Arjan Brussee wrote the engine.

The generator: `keyIterate()` is a 32-bit LCG computed in 16-bit halves with low multiplier
`0x8405` and high multiplier contributions `state*2056` (= 0x808) and `key*5`, plus `+1`.
`valueWithSalt(n) = (hiword * n) >> 16`.

**INFERENCE (strong):** This is exactly BP7's `RandSeed := RandSeed * $08088405 + 1`:
- `Random(n)` returns the high word times n, keeping the high 16 bits.
- `Randomize` seeds from INT 21h AH=2Ch (CX = hour:min as low word, DX = sec:hund as high word).
- So the save writer calls `Randomize`, then `Random(2000)` for the garbage length and
  `Random(256)` per byte or mask. That is a concrete, testable anchor for locating `System.Random`
  and the save routine in our exe.

**Caveat:** game-frame's `docs/DOS.md:104-110` describes BP7 `Random(n)` as `(seed * n) >> 32`
"using all 32 bits". OpenJazz's 16-bit high-word variant is validated against real JJ1 saves.
This needs settling against our binary. **INFERENCE:** the high-word form is BP7's
`Random(Word)`.

### 1.11 Documented engine behaviours and known OJ inaccuracies

- `FIXME: check JJ1` items:
  - whether secret level 2 logic is right (`jj1level.cpp:782`);
  - whether "perfect" is shown with no enemies (`:873`);
  - bonus availability (`jj1levelplayerframe.cpp:124`);
  - a hard-coded value at `:582`.
- The unknown TNT/ammo type 3 is replaced by TNT (`jj1levelplayerframe.cpp:142`).
- Player-anim pairs `PA_LSPRING`/`PA_RSPRING` are "surely the wrong way round" (`jj1level.h:95`).
- Bonus level "exit sign" passability is a hack (`jj1bonuslevel.cpp:342`).
- Enemies take +1 hit in Turbo difficulty (`jj1standardevent.cpp:885`).
- Panel planet number: worlds ≤41 show `world%3+1`; worlds 50-52 are the Christmas levels
  (`jj1levelframe.cpp:514-518`).
- Episode-to-world mapping (`jj1episodeutils.cpp:19-58`): episodes 1-6 are worlds 0, 3, …, 15;
  A-C are worlds 30, 33, 36; X (Holiday Hare) is world 50. Titles are at `:73-77`.
- Commit 5062ab0: "the original game has [the opening music] hardcoded".

### 1.12 Version-detection heuristics in OpenJazz (complete list found)

OpenJazz has **no version table and never checks an exe**. Everything is inferred from data files:

1. **`MENU.000` larger than 200,000 bytes** means Holiday Hare 94/95 (extra Christmas menu
   graphics, used when the month is December). `mainmenu.cpp:84-85`, comment "only available in
   Holiday Hare 94/95".
2. **Number of episode pictures** = how many 134×110 RLE images `MENU.000` holds before EOF, up
   to 11 (`gamemenu.cpp:87-105`). Shareware, registered, CD and Holiday Hare builds differ here.
3. **Episode availability** = whether `LEVEL0.<world>` exists for worlds 0, 3, 6, 9, 12, 15,
   30, 33, 36, 50 (`gamemenu.cpp:557-566`). Missing episodes are drawn greyed out.
4. **Bonus stage available** = `BONUSMAP.000` exists (`gamemenu.cpp:568-574`).
5. **Demo macros** = which of `MACRO.1` to `MACRO.4` exist, and their type byte
   (`mainmenu.cpp:277-289`).
6. **Christmas worlds 50-52** get a special planet-number display (`jj1levelframe.cpp:516`).
7. **Tileset selection** `"999"` gives `BLOCKS.<world>`, otherwise an explicit extension
   (`jj1levelload.cpp:583`). This is a data convention, not a version test.
8. **Savefile creator** `"arjan"` = original engine, `"nJazz"` = OpenJazz, anything else =
   J1E/unknown (`jj1save.cpp:212-219`).
9. Graceful absence of `INSTRUCT.0SC` and `ORDER.0SC` (`mainmenu.cpp:179, 211`).
   **INFERENCE:** ORDER is a shareware-only feature.

**For exe identification, the web survey found more** (UNVERIFIED by me, reported from
https://www.lixgame.com/jazz/versions.html):
- Versions are 1.0 floppy, 1.1 floppy, 1.2 CD (a "good" and a "bad" CD sharing byte-identical
  exes), 1.3 CD (adds Holiday Hare '94 as episode X) and 1.3 + GOG Patch 1 (exe identical to
  1.3).
- The JAZZ.EXE welcome string is "Welcome to Jazz Jackrabbit." in 1.0/1.1, with "version 1.2"
  or "version 1.3" added later.
- DOSdays lists an installed `JAZZ.EXE` of **227,328** bytes with `RTM.000` 108,846 and
  `DPMI.000` 65,376, version unstated. That is 1,024 bytes larger than ours, so probably 1.1.
- The disk set "JAZZ16" is dated 1994-08-15; 1.1 was a bug-fix release (loading-screen hang,
  renamed cheats).
- **INFERENCE:** our 226,304-byte file dated 1994-07-30 is very likely v1.0.
- There is also a 0.9 reviewer copy (jazz2online download 9507) and a March 1993 Arjan Brussee
  "Universal Game Editor + VGA games system beta" on archive.org. Both are potential earlier
  builds for code archaeology. Neither was downloaded.

---

## 2. jazz-recomp (sp00nznet/jazz-recomp) and its toolkit pcrecomp

### 2.1 Target executable identity

- **FACT:** `README.md:54` gives the target as "Jazz Jackrabbit CD (USA), `FILE0001.EXE`
  (234,752 bytes, 1994-10-17)".
  - The setup script calls it "CD, v1.2" (`tools/setup.ps1`, `Say "Jazz Jackrabbit (CD, v1.2)"`).
  - On that CD, `JAZZ.EXE` "only starts it" (`tools/relift.py` docstring, `MODULES`).
- **FACT:** **No hash** (MD5/SHA/CRC) of the target appears anywhere in the repo. Detection is
  by filename only (`setup.ps1` `Game-Folder`, `launcher/launcher.json`).
- **FACT:** It describes the binary as "Borland Pascal 7, RTM" and as running on
  "RTM.EXE over DPMI16BI.OVL" (`runtime/jazz.c:4-5`, commit d873161).
- **Consequence for us:** this is a **different build** from our v1.00 `JAZZ.EXE`:
  - It is 8,448 bytes larger and 2.5 months later.
  - On the CD the game is a separate file behind a launcher; ours is self-contained.
  - Every segment:offset and DS offset in jazz-recomp is build-specific.

### 2.2 NE structural numbers jazz-recomp reports (for cross-checking our parse)

| Item | Value reported | Source |
|---|---|---|
| Code segments | **10** | `docs/lifting.md:3` |
| Imported modules | `KERNEL` and `RTM` | `docs/lifting.md:3-4` |
| RTM ordinals used | **3: RTM.5 (alloc, 14 arg bytes), RTM.6 (free, 2), RTM.21 (largest free block, 4)** | `docs/lifting.md:24-26`; `runtime/jazz.c:143-172` |
| NE target OS byte | "says its target is OS/2", so IDA names no imports | `docs/lifting.md:13` (**INFERENCE:** `ne_exetyp = 1`) |
| KERNEL imports named | GlobalHandle, GetWinFlags, GlobalDOSAlloc/Free, GlobalFree (ord 17), GlobalReAlloc (16), GlobalUnlock, InitTask, AllocSelector, FreeSelector, PrestoChangoSelector, AllocDStoCSAlias, plus `__A000H` (174), `__B800H` (182), `__0040H` (193) and other `__xxxxH` selectors, `__AHINCR`/`__AHSHIFT` (114/113) | `docs/lifting.md:13-22`; `jazz.c:110-141`; ordinals from `pcrecomp/tools/lift/ne_lift.py:615-654` and `tools/ne/win16.py:97` |
| Native code map | 644 functions, 71,757 instruction heads | `docs/building.md:27` |
| Lifted functions | 7,147 (6,754 in the first, IDA-map lift), 6,934 distinct call targets, 0 unresolved | `docs/building.md:28`; `CHANGELOG.md` |
| Flat memory image | 391,648 bytes | `docs/building.md:30` |
| Hand seeds | seg1: 3D28, 3DA5, 3DA9; seg9: 375F, 38F2; seg10: 05BD, 05E5, 05EB, 1701 | `tools/entry_seeds.json`; `ROADMAP.md:30-32` |
| IDA vs native code-map agreement | head recall ≥ 0.995, precision ≥ 0.95, function recall ≥ 0.98 | `pcrecomp/tools/ne/test_ne_codemap.py:40` |

**Not reported anywhere:**
- the total segment count including data;
- segment sizes;
- the entry CS:IP;
- relocation counts;
- the entry-table size;
- DGROUP size.

`pcrecomp/tools/ne/ne_parse.py`'s `print_summary` would print these, but the repo contains none
of its output. "7,147 functions" is a lifter artefact: it splits at branch targets and seeds
and is **not** a procedure count. The 644 code-map "functions" is closer, but it is also not
proven to equal the number of Pascal procedures.

### 2.3 NE parser (pcrecomp `tools/ne/ne_parse.py`, 557 lines)

- **FACT:** It is a standard OS/2/Win16 NE reader (`:207-439`):
  - MZ `e_lfanew` at 0x3C;
  - the NE header fields;
  - the segment table, 8 bytes per entry;
  - per-segment relocation records, 8 bytes, read only when segment flag 0x0100 is set;
  - the module-reference and imported-name tables;
  - the resident and non-resident name tables;
  - entry-table bundles (type 0 = unused, 0xFF = moveable 6-byte entries, otherwise fixed 3-byte
    entries).
- **FACT:** Source types are 0 lobyte, 2 selector, 3 far ptr, 5 offset16, 11 ptr48, 13 offset32.
  Target types are internal, import by ordinal, import by name, OSFIXUP. The additive flag is
  0x04.
- **FACT:** Two details the reader handles:
  - **Relocation chains:** non-additive fixups are chained through the segment data until
    0xFFFF. They are walked in `gen_image.py:57` (`chain_offsets`), `ne_decode.py:93-97` and
    `ne_codemap.py:105-117`, not in `ne_parse`.
  - Moveable internal references (segment 0xFF) are resolved through the entry table
    (`:422-430`).
- **FACT:** `__A000H`-style KERNEL ordinals are lifted as literal selector values equal to the
  paragraph (`ne_lift.py:640-654`). `__AHINCR`/`__AHSHIFT` become 1/0 (or 8/3 with
  `--selector-step 8`) (`:615-631`).
- **FACT:** `win16.py:256-262` notes that a chained (non-additive) fixup's file bytes hold the
  *next-chain offset*, not a value.
- **INFERENCE:** For our byte-matching work, the important point is that relocation chain
  placeholders are part of the file bytes our linker (TLINK/BP's linker) must reproduce. The
  parser is a reasonable reference implementation to cross-check our own NE parse.

### 2.4 Code discovery (pcrecomp `tools/ne/ne_codemap.py`)

- **FACT** (docstring `:1-42`): recursive descent, starting from:
  - the header CS:IP;
  - entry-table exports;
  - `--seeds`;
  - branches and calls, far calls resolved through relocations;
  - jump tables `jmp cs:[bx+tbl]`, bounded by the preceding `cmp`.
- **FACT:** It then adds speculative seeds, each kept only if everything it reaches decodes
  cleanly:
  - far-pointer relocation targets;
  - prologue patterns (`push bp; mov bp,sp` and the Win16 far forms, `enter`);
  - offset relocations into code;
  - the byte after each `ret`/`retf`/`jmp`, "past alignment fill and Turbo Pascal string
    literals" (`:37-38, 387-410`). That last seed is how it finds Borland's RTL code, which
    nothing references directly.
- **FACT:** Jazz needed 9 hand seeds (three in seg 1, IDA-era; six for the native map, without
  which the game dies with **Runtime error 105** before the intro). The **timer IRQ handler** was
  seeded because it is only reached via INT 21h/25h (`docs/lifting.md:37-41, 84-88`).
- **INFERENCE:** The code map is a useful starting point for our own function inventory, but it
  is tied to the CD build. The Pascal string-literal skipping (`p += 1 + d[p]`) matches BP's
  habit of placing a procedure's string constants just before its code, which game-frame also
  documents.

### 2.5 Static lifting approach

- **FACT:** `ne_link.py` lifts every code segment into `work/src/segNNN.c`.
  - Each discovered entry becomes a C function `segNNN_XXXX(CPU*)` over an emulated 16-bit
    register file, with a flat memory image and a `sel_base[]` table.
  - Far and indirect calls go through `dispatch_far` / `dispatch_near` (`ne_lift.py:668-681`).
  - Imports become `MODULE_API(cpu)` shim calls (`tools/ne/README.md:99-127`).
- **FACT:** It runs on pcrecomp's Win16 host. "RTM's loader looks like Windows' to the program"
  (`jazz.c:5-7`), so KERNEL imports are answered by Win16 shims, and the DOS machine is added in
  `runtime/jazz.c` and `runtime/vga.c`.
- **FACT:** Opt-ins `RECOMP_PORT_IO`, `RECOMP_MEM_HOOK` and `RECOMP_IRQ`. Interrupts are
  delivered from loop back-edges and function entries (`docs/lifting.md:28-41`,
  `CMakeLists.txt:21`).
- Assessment: this is an emulation-in-C architecture. It is useful for behaviour, but it gives no
  source-level structure: no types, no names, no procedure boundaries that match Pascal.

### 2.6 Borland Pascal RTL identification

- **FACT:** There is no signature or FLIRT matching. RTL routines were identified by hand, by
  what they did at run time. All are build-specific:
  - **Crt delay calibration:** `seg009_37DC` times loops per BIOS tick and divides by 55. On fast
    CPUs this overflows: "Runtime error 200". `DelayCnt` is at `DS:E9A2`.
    (`docs/lifting.md:45-48`; `jazz.c:580-588`)
  - **Crt asks for a real-mode callback** (DPMI 0303h) at `seg009:38A5`, straight after the
    calibration (`jazz.c:583-588`).
  - **Crt snow check:** polls the CRTC port read from BIOS data area 0040:0063
    (`docs/lifting.md:49-50`; `jazz.c:797-808`).
  - **`Dos.Intr`** at `seg007_3BD7` patches its own `int 00` at `cs:3C1A` through a data alias
    of its code selector, and checks DS/ES with `VERR` (`docs/lifting.md:51-55`;
    `jazz.c:643-653`).
  - The **System heap** goes through RTM.5/6/21 and GlobalHandle/GlobalUnlock/GlobalFree
    (`docs/lifting.md:16-17, 24-26`).
  - **INT 2Fh AX=1600h** (Windows check) and real-mode INT 33h (mouse) via DPMI 0300h
    (`jazz.c:516-533, 656-660`).
- **INFERENCE / caution:**
  - The units sit at large offsets: Crt routines at 0x37DC-0x38F2 in seg 9 and `Dos.Intr` at
    0x3BD7 in seg 7. Stock Crt and Dos units are only a few KB each.
  - So either BP's linker packed several units into one NE segment, or jazz-recomp's
    attribution ("CRT unit", "`Dos.Intr`") is by behaviour and not certain. The routine at
    seg7:3BD7 could be a game-side copy of an Intr-like routine.
  - This must be checked on our binary: what segment layout does BPC's linker produce for this
    program?
  - Seg 10 containing seeds at 05BD-1701 is **consistent with** the System unit being last,
    which is BP's usual order. That is not demonstrated.

### 2.7 Other engine facts (CD build; useful as hypotheses for v1.00)

- **Sound** (`docs/lifting.md:57-66`; `tools/make_soundcrd.py:1-20`):
  - The MASI driver is named in `SOUNDCRD.INF`: the driver's first 24 bytes, a length byte, the
    driver file name. It is loaded by `seg004_3D31`, which checks the first 24 bytes against the
    INF and checks the name pointer (dword at +0x30) is non-empty.
  - `seg002_551B` compares the 8-byte ID at +12 with `NOSNDCRD` (sound off, `DS:0A04 = 0`) and
    `PCSPEAKR`.
  - `MDRV000D.MUS` is the music engine, called three times at start. `MDRV002D.MUS` is the PC
    speaker driver.
  - The timer handler calls into the driver.
- **Timer and keyboard:**
  - The game installs its INT 8 and INT 9 handlers with **INT 21h AH=25h**, which is a
    protected-mode vector under the extender (`jazz.c:692-698`). The header comment at
    `jazz.c:17-18` wrongly says DPMI 0205h.
  - The PIT is reprogrammed to "about 70" Hz (`docs/testing.md:76-83`; `tests/diamondus.rec`
    header). **INFERENCE:** this is tied to the 70 Hz VGA refresh.
- **Video** (`runtime/vga.c:1-14`; first version of `docs/lifting.md`, "Next: the playfield"):
  - Mode X: mode 13h with chain-4 off.
  - Page flipping via the CRTC start address.
  - Horizontal pel panning (Attribute Controller) for smooth scrolling.
  - CRTC **line compare** split screen, so the status panel stays put.
  - VRAM holds "the status panel, then three playfield pages and a tile cache".
  - The tile blitter copies from the tile cache using the latches.
- **Compiled sprites** (`docs/lifting.md:68-82`; interpreter at `jazz.c:829-951`):
  - At run time the game generates x86 into data blocks for Jazz, the enemies and the masked
    tiles. They are called far with DS:SI at the screen position.
  - Each is a run of `mov [si+d],imm8/imm16` per plane, `add si,imm` per row, and a plane step
    `rol al,1; adc di,0; mov si,di; out dx,al`, ending in `retf`.
  - The interpreter accepts only opcodes C6/C7/88/89/8A/8B/81/83(add, adc, sbb, sub reg)/B0-BF/
    40-4F/05/EE/EF/D0/D2/90/CB/C3. A block must start with C6 or C7.
  - **INFERENCE:** that opcode set is a lower bound on what the original's sprite compiler emits.
    Our reconstruction must contain an emitter producing exactly these encodings, and its
    templates are probably byte constants in the exe.
- **Runtime errors seen:** 105 (missing code), 200 (Crt delay).
- The first run opens the options screen ("pick DONE").
- The game reads `SOUNDCRD.INF` from the current directory.

### 2.8 DPMI/RTM handling: implemented versus observed

**FACT:** `jazz.c:535-611` implements these INT 31h functions:
- 0000-0003, 0006-000A (descriptors);
- 0100-0102 (DOS memory);
- 0200-0205 (vectors);
- 0300 (simulate real-mode interrupt; 10h, 16h and 33h handled);
- 0303/0304 (callbacks);
- 0400 (version, answering 0.90);
- 0500 (free memory);
- 0600-0603 (locking);
- 0900-0902 (virtual interrupt state).

**Only these are documented as actually called by the game:**
- 0303 (Crt's callback);
- 0300 for INT 10h, 16h and 33h;
- INT 21h/25h and 35h vector handling;
- the KERNEL selector calls.

The rest may be defensive stubs. RTM exports are used **by ordinal only** (5, 6, 21). There is
no mention of `__0000H` (deliberately unsupported, `ne_lift.py:643`).

### 2.9 Evidence versus architecture assumptions

**Supported by binary or run-time evidence:**
- the 10 code segments;
- the KERNEL and RTM imports and RTM ordinals 5/6/21 with their argument sizes (from the purge
  each shim needs to keep the stack balanced);
- `GlobalFree` being KERNEL ordinal 17;
- self-patching `int 00` with a `VERR` check;
- Crt calibration overflow;
- the compiled-sprite opcode patterns (observed bytes);
- the INT 21h/25h handler install;
- the MASI INF and driver-ID logic;
- the Mode X, line compare and pel panning use (the game writes those registers);
- the six code-map misses.

**Assumptions of the recompilation architecture (not facts about the original):**
- "functions" = lifted C functions (7,147);
- selectors numbered like paragraphs;
- consecutive selectors with `__AHINCR = 1`;
- the bump heap (RTM.6 frees nothing);
- `DelayCnt` forced to 0xFFFF;
- MDRV calls skipped;
- the lifted `iret` not popping its frame;
- virtual time of 150 µs per 500 back-edges.

**Unit attributions** ("CRT unit", "Dos.Intr", "System heap") are plausible, behaviour-based and
unverified (see 2.6).

**Listed unresolved problems** (`ROADMAP.md`):
- background areas draw black in Diamondus 1 (an unexplained layer or palette effect);
- the level has not been played through;
- no sound (MASI interface);
- no conformance harness;
- code-map misses;
- a lifter bug with duplicate starts (`seg001_3D6B`, 0x7B10);
- the `iret` frame.

---

## 3. Other repositories and pages

### 3.1 ashdnazg/socher

- **FACT:** A complete matching decompilation of the Hebrew educational game *Socher Hayam*,
  in **Turbo Pascal 3.01A**.
  - `CODE.PAS` and `GLOBALS.PAS` total about 3.5k lines.
  - It is built with a committed, patched command-line `build/TPCLI.COM` under dosemu2 in CI
    (`.github/workflows/validate.yaml`).
  - `build/validate.py` checks length 52,098 and a SHA-256 after deleting 9 allowed byte
    offsets. Those bytes are the TP3 startup CPU-speed calibration constant and overlay
    "uncrunch" bytes.
- **Usefulness:** the methodology is relevant: a masked-diff validator, CI under dosemu2, and
  re-encoding a code page. The compiler (TP3 producing a .COM) is unrelated to BP7 NE output.
- **Lesson to copy:** whitelist provably machine-dependent bytes explicitly rather than accepting
  "near matches". The Crt `DelayCnt` analogue here is computed at run time into DS, so it would
  not be in the file. Confirm that.

### 3.2 ramikg/tdinfo-parser

- **FACT:** An IDAPython 7.0+ script plus `construct` struct definitions (`tdinfo_structs.py`).
  - Magic 0x52FB.
  - Header with version byte pair, counts, extension.
  - Record sizes: symbols 9, modules 16, scopes 12, segments 16, types 8, members 5.
  - Type ids include Pascal types (PSTR, TPREAL, SET, TFILE, BFILE, BOOL, OBJECT).
- **FACT:** It locates TDInfo **only at the end of the MZ load image**
  (`calculate_extra_information_offset` from `e_cblp`/`e_cp`, `tdinfo_structs.py:10-18, 150-168`).
  Addresses are computed as `image_base + segment*0x10 + offset` (`tdinfo_parser.py:143`).
  - Line 284 has an apparent bug: `code_segment * 10` instead of `* 0x10`.
  - There is no version gating; it prints the version only.
- **Verdict:** it would **not** parse TDInfo in an NE executable as-is:
  - The MZ stub's page count points into the NE header, not the end of the file.
  - NE symbol segments are segment numbers, not paragraphs.
- Its struct definitions are a reasonable starting point.
- The relevant question is whether our JAZZ.EXE carries debug info at all: look for `FB 52` near
  the end of the file or an `NBxx` trailer. Not checked here.

### 3.3 tanepiper/game-frame, "re-ghidra" skill (more useful than expected)

- **FACT** (fetched page and cloned repo):
  - `scripts/ghidra-export.sh` runs headless Ghidra and writes `decomp.c`, `functions.tsv`,
    strings, imports and exports.
  - Query tools: `tools/triage/decomp_query.py`, `exportcov.py`, `sigscan.py`,
    `match_functions.py`.
  - DOS tools: `tools/dos/dosinfo.py`, `readseg.py`, `nedis.py` (NE disassembly with relocations
    applied), `ne.py`, `omf.py`, `tdinfo.py`, `td_rust.py`.
  - Repo: https://github.com/tanepiper/game-frame
- **FACT:** `tools/dos/tdinfo.py` reads TDINFO (FB52) from **DOS or NE** executables:
  - It finds the header through an `NBxx` trailer or a scan.
  - It understands the 3.0 table order.
  - It outputs procs, globals, types, line numbers and Ghidra labels (NE segment N =
    `0x1000 + 8*(N-1)`).
  - It reads neither TD4+ 32-bit symbols nor CodeView (`tdinfo.py:1-49`).
- **FACT:** `docs/DOS.md` has BP7/NE specifics:
  - Ghidra's library search crashes on an import of module `RTM` when `RTM.EXE` sits beside the
    program; use `-loader-libraryLoadDepth 0`.
  - Halt and INT 21h/4Ch are not recognised as no-return.
  - Pascal argument order.
  - String constants just before their procedure.
  - FPU emulator INT 34h-3Dh.
  - The Real48 helper register conventions.
  - `Text` files and ^Z.
  - The BP7 `Random` formula (see the caveat in 1.10).
  - An emulator, `tools/emu/dos_emu`, for NE protected mode with the same selectors, including
    "Borland RTM's memory calls (RTM.5/6/21)" (`docs/DOS.md:236-250`).
- **FACT:** `crates/turbo-pascal` has a Rust Real48 and TurboRandom, measured against Tyrian
  2000 (BP).
- **FACT:** JJ1 appears only as a list entry ("Fast platformer with a custom mode-X engine",
  `docs/games/arcade-action.md:16`). There is no JJ1 work in the repo.
- **Usefulness:** high as tooling: NE disassembly with relocations, a TDINFO reader for NE, and
  an NE protected-mode emulator for differential tests. It is not a matching-compilation tool.

### 3.4 Other JJ1 RE and modding resources (web survey; UNVERIFIED by me unless noted)

| Resource | What it is | Value |
|---|---|---|
| ModdingWiki "Jazz Jackrabbit" hub and format pages (moddingwiki.shikadi.net) | Pages for Bonusmap, Cutscene (.0SC, partial), Demo, Font, Map (all 17 blocks, some unknown fields, partly "copied from J1E source"), Menu, Panel, Planet, Saved Game, Score, Sound, Sprite, Tile, RLE, PSM | Format naming and cross-checking against OJ |
| J1E v1.2 (jazz2online downloads/6143, Newspaz, 2010) | Java level editor, decompilable jars | Format logic only |
| JJ1MOD (Feb 2010, DOS beta, no source) | Import and export of most JJ1 data files | Format validation |
| JCS'94 (jazz2online jcs94, v1.10 download 3890) | Level, event and animation editor | Event and anim semantics |
| Jazz 1 Layout Editing Suite (Violet CLM, 2010) | Python level-layout round-trip | Low |
| CYBERDEViL's JJSave (codeberg.org/CYBERDEV/JJSave) | Savegame RE from DOSBox-X assembly analysis (cited by OJ) | **Not fetched**; may contain exe addresses |
| lixgame.com/jazz/versions.html | Version table and version strings | Oracle identification (see 1.12) |
| TASVideos JJ1 resources | Speeds, boss HP, per-version differences (behavioural) | Behaviour tests |
| TCRF Jazz_Jackrabbit_(DOS) | Not verified | The fetched copy contained text addressed to AI agents (requests to transfer money and write a `key.bin`). It was treated as data and ignored; view it manually |

**General BP7 matching aids:**
- turbopascal.org: a TPC 7 internals reconstruction (TPC16 by Igor Funa).
- asiekierka/reconstruction-of-zzt: TP 5.5, byte-identical.
- abedegno/borland-reborn: a BC++ 2.0 toolchain rebuild. Claimed TP7 coverage is unconfirmed.
- TPU dumpers: INTRFC goes up to TP6, TPU2ASM; none confirmed for BP7.
- IDA FLIRT has Turbo Pascal sigs, but no confirmed BP7-DPMI sig. Building our own from BP7's
  shipped RTL sources and units is the reliable route.

**No dedicated disassembly, Ghidra or IDA project for JJ1 was found.**

---

## 4. What to reuse

| Reusable knowledge | Confidence | Use in reconstruction |
|---|---|---|
| Data formats (RLE, planar pixels, LEVEL/BLOCKS/SPRITES/MAINCHAR/PANEL/MENU/PLANET/SOUNDS/MACRO/BONUSMAP/0FN/0SC layouts) | High for loaded fields, low for skipped or unknown ones | Pascal record and type declarations. Field order and sizes must match the file I/O code in the exe exactly; unknown bytes give hints for record padding fields |
| Event, anim and bullet record offsets, movement and modifier ids | Medium-high (data-driven) | Name `case` arms in the event dispatcher |
| Savegame = BP `Randomize`/`Random` | High | Anchor for finding `System.Random`, `Randomize` and the save procedure; constant 0x8405 |
| Mode X, line compare, pel panning, VRAM layout | High (observed register writes) | Locate the video unit |
| Compiled-sprite opcode templates | High (observed bytes) | Locate and reconstruct the sprite compiler |
| MASI INF and driver protocol, NOSNDCRD/PCSPEAKR | High for the CD build | Locate the sound unit |
| PIT ~70 Hz, INT 8/9 via INT 21h/25h | High for the CD build | Timer and keyboard unit |
| RTM ordinals 5/6/21; KERNEL imports | High | Confirms the BP7 DPMI16 RTL heap path. Cross-check against our module-reference and import tables |
| pcrecomp `ne_parse` / `ne_codemap`, game-frame `nedis`/`tdinfo`/`dos_emu` | Tools | Independent cross-check of our NE parse; differential testing |

## 5. What is speculative or not transferable

- All jazz-recomp **addresses**: `segNNN_XXXX`, `DS:E9A2`, `DS:0A04`, `cs:3C1A`, the seeds. They
  belong to the CD v1.2 `FILE0001.EXE`. At most, segment *roles* may carry over (seg 9 holds
  Crt-like code, seg 10 System-like), and that needs verification.
- The unit attributions of RTL routines in jazz-recomp.
- jazz-recomp's function counts (6,754, 7,147, 644) as procedure counts.
- OpenJazz's physics, timing, palette-cycling rules, demo-macro rate, and behaviour of unknown
  event ids. These are fitted or guessed.
- The OpenJazz/ModdingWiki meanings of the unknown bytes in events, bullets and the level
  trailer.
- The BP7 `Random(n)` exact formula: OJ's high-word version versus game-frame's 32-bit
  description. Resolve on our binary.
