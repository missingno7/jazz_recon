# Levels, background and rendering (Loader, Backgrnd, Vga; drawing in Game, sprite compiler in U6A)

Labels: PROVEN = complete data flow, or decoded from every shipped file (54 level files of v0.9, v1.0, v1.3 and HH95 and the CD's 25 others, all
BLOCKS, a sample of 7 SPRITES and 2 MAINCHAR files, read with no bytes left over); STRONG; HYPOTHESIS. File layouts are in the comments of
`LoadLevel`, `LoadBlocks`, `LoadSprites`, `LoadPanel` (Loader).

## Coordinates
| Unit | Used for |
|---|---|
| pixel | `ScrollX/Y`, `PlayerX/Y`, sprite rows, all Y |
| byte column = 4 pixels | `ScrollCol` = ScrollX shr 2, `PlayerCol`, actor `ActX`, sprite widths, `CellFree` X. One byte of a VGA plane |
| block = 32 pixels = 8 columns | `LevelTiles` [0..255][0..63], event positions (`StartX/Y`) |
| collision cell = 4 x 4 pixels | `BlockMask[block][row 0..7]`, bit = column |

The level is 8192 x 2048 pixels, the window 81 columns x 167 rows (80 visible; the 81st is for the pixel pan). Collision
wraps at the level edges (`and 7FFh`); scrolling stops at ScrollY 759h and ScrollCol 7ABh. PROVEN.

## Map word
Bits 0..7 block, 8..14 event, 15 "no sky": sky pixels (7Fh) of this block are drawn black (1Fh). `StartLevel` clears bit 15
everywhere in theme 0. Events 1..79h start an actor once per visit (`EventSpawned`). The others are read directly from the
map: 7Ah one-way (hero may jump up into it), 7Bh animated foreground (blocks `EventDefs[7Bh].Par16/17` in turn, by
`FrameParity`), 7Ch foreground with transparent FFh, 7Dh foreground with transparent 7Fh, 7Eh hurts. The other foreground
kinds are event types 25h, 26h, 28h, 2Dh, which never become actors. PROVEN.

**Blocks F0h..FFh** exist only at run time. A destructible block (event type 15h) takes a free slot N of 16 (`Par1B`), and the
map gets block F0h + N with a copy of picture pointer and mask; `Par1A` remembers the real block. So `Par1B + $F0` is at
most 255: there is no out-of-range index. `Par1B` has other values only in other event types. With all 16 slots in use the
block is not replaced, but the actor slot just taken stays in use with stale position fields (`ActivateTileEvent` frees actor
slot 16, the block index, instead) and `EventSpawned` returns to 0, so each retry leaks another. PROVEN. Quirk: slots 14 and 15 reuse mask entries 254 (empty) and 255 (solid) set by `LoadLevel`.

**`BlockFlags`** do not affect play. 0: `LoadBlocks` turns pixels 1..3 of each group of four into FFh when they equal pixel 0,
so that the background drawing (pixel 0 to all planes, then planes 1..3 only where not FFh) saves writes. 1: kept raw, because
the block is also drawn over sprites with transparent 7Fh or is one of the four sky orb blocks. In the files exactly the
blocks used that way carry the flag (PROVEN); it is set at load time for blocks without any repetition.

## Video memory (bytes per plane; 84-byte rows)
`0000` panel (33 rows, shown under the split line: line compare 14Dh, 167 rows above it) - `0AD4`, `4590`, `804C` ring of
three pages of 3ABCh bytes (179 rows) - `BB08` sprite pixels for latch copies, at most to `FCBE` - `FCBF` panel glyphs.

**Ring.** `PageBaseOfs` P (0AD4h..4590h) is the window origin; the pages are P (parity 0), P + 3ABCh (parity 1) and
P + 7578h (clean background), addresses above the third page wrapping by B034h. Scrolling moves P by 1 or 84 and draws one
strip, always into all three pages. When P leaves its range it jumps by 3ABCh: each role moves to the neighbouring page.
`ScrollWrap` is set, `FrameParity` toggled, and `RenderFrame` then restores the dirty rectangles of both pages. PROVEN.
Game rules depend on `FrameParity`, so this toggle changes play (exactness.md).

**Scroll step**: down: P += 84, ScrollY + 1, strip at row 166; right: P + 1, strip at column 80 drawn with the old ScrollCol
(+81), then ScrollCol + 1; up and left: decrement first, strip at P. Strips go through `OnScroll...`, set by `PlayLevel`:

| Theme | Strips | Full redraw | Palette animation |
|---|---|---|---|
| 0 | Plain | gradient code, RowShade = 7Fh | cycling colours only |
| 1 | Dark (honour bit 15) | same | same |
| 2 | Gradient | RowShade[row] = 9Ch + (row/2 mod 100) | colours 9Ch..FFh from the 768-colour sky table |
| 3..7, 11 | Water | above water gradient code, else + 80h | F0h..FEh cycle too; 11 darkens with depth |
| 8, 9, 10 | Plain | as 0 | 80h..DFh: pattern, diagonal bands, plain cycling |

Shipped levels use 0, 2, 6, 8, 9, 10 and (CD worlds 38 and 41) 11. All themes: every second frame colours 70h-73h, 74h-7Bh, 7Ch-7Eh rotate.

**Sky gradient (theme 2).** Each level row has a fixed colour number; every two rows use the next of 100 numbers. Per frame the
100 colours are loaded from sky table entry (ScrollY - 10)/3, rotated to fit the numbering. The sky thus moves at 1/3 of
the vertical scroll speed (a colour lasts 2 rows on screen, 3 in the table) although no pixel is redrawn. PROVEN.

**Water.** The upper half of the palette is the under-water version of the lower half, so "+ 80h" below the water line is the
whole effect. `WaterLevel` 9999 in a file (none) becomes 8A6h, below the level.

## Frame (`RenderFrame`)
Everything drawn is a `DrawQueue` entry (128 at most, drawing order = queue order). Entries before `SpritePassLast` are sprites
and effects; the entries after it (messages, results numbers) are the overlay, drawn after the foreground tiles. PROVEN.
1. Queue: sky orb (mode FFh, `LevelKind` 1 and full detail only), sparkles, bird, boss bar, text.
2. Latch-copy mode (write mode 1: a byte written is the four latched bytes): copy back every rectangle in
   `SpanPages[parity * 128 + n]` from the clean page (`BackOfs` is the rectangle's address in the first page, the clean copy
   is 7578h later); then `BuildSpan` records the new rectangles of this page. A rectangle is clipped to the 167-row window,
   one byte column wider for sprites that start at a pixel shift (the last pixels spill into the next byte).
3. `DrawEntry` for all sprites, those with Attr bit 7 last; then `DrawForegroundTiles` redraws foreground blocks over each normal
   sprite's rectangle (nothing else redraws foreground); then text and boss bar, unmasked.
4. Water themes: `UpdateWaterLine` (below).
5. The caller flips: CRTC start address, then pixel pan (ScrollX and 3).

**Sprite drawing (`DrawEntry`).** Four forms by `FrameInfo` (shots.md): latch sprites (offset >= BB08h in video memory) run their
compiled code when they lie wholly inside the window, else a group list is walked; CPU sprites (FrameInfo 1) are stored plane by
plane, starting at the plane of the pixel shift; font glyphs run their code. A non-zero `Attr and 7Fh` draws the sprite as a
silhouette in that colour (hit flash); colour 35h (hurt blink, bird, speed boost at FA00h) on FrameInfo 1/3 sprites XORs
through the latch byte 20h at video offset 52h with bit mask 0Fh: every opaque pixel becomes 20h + (pixel and 0Fh). Clipping uses a counter pair (columns to cut, columns of the row) in one register. PROVEN.

**Special entry types** (`DrawRec.Mode` >= 80h; Mode 0..3 is the pixel shift of an ordinary sprite). `SprNo` of block entries is
a level block number.

| Mode | Name | Does | Queued by |
|---|---|---|---|
| FF | dmSkyOrb | block on sky pixels only (screen colour >= 7Fh, block pixel <> 7Fh), 8 columns x 28 rows, unclipped | RenderFrame |
| FC | dmTile | packed block into all three ring pages (sky 7Fh becomes black 1Fh, + 80h below the water line): the tile becomes background | SetTile, destroyed scenery |
| FA, F9 | dmMirrorA, B | 8 x 16 strip made of the screen above, recoloured to palette 20h.. / 30h.. | Actors (mirror floors, IntelType 2Ah, 2Bh) |
| FB, FD, FE, F0, 80 | | clipped sky block / raw block / packed block, sprite without restore span, ignored | nothing in the shipped game (PROVEN) |

The mirror strip row k copies the screen row 4k rows above itself (row 0: itself), keeps the colour's low nibble and adds 20h or
30h: a 3:1 compressed, upside-down copy of what is above the strip, drawn after the sprites so they appear in it (STRONG; the
palette entries were not inspected). No span is recorded for it.

**Foreground tiles (`DrawForegroundTiles`).** A tile that overlaps a sprite rectangle is blitted again over it, clipped to the rectangle,
when it is: event 7Dh (raw block, 7Fh transparent) or tube `itTubeOpen`; 7Ch (packed block, opaque) or `itTubeClosed`; with
detail >= 1 also 7Bh (the two blocks `Par16`/`Par17` of event 7Bh alternate with `FrameParity`), `itXray` (every pixel of the
rectangle ANDed with 8Fh: the sprite loses colour bits 4..6) and `itMergeTile` (block pixels >= 80h turn the pixel under them into
80h + its low nibble: a translucent tint). Sprites with Attr bit 7 are never covered. On a 386 (`Test8086` = 2; the game refuses
anything less, Loader) with detail 0 the pass is skipped.

**Water surface.** `WaterLevel` = `WaterBase` + 16 + 15 sin(8 `GameTick`) (period 128 passes). Rows the surface crosses are
switched in all three ring pages by one latch read and write per byte: OR 80h when the surface rises (the row is under water, colours
+ 80h), AND 7Fh when it sinks. Sprites are drawn with their own colours, so after the frame every queued rectangle below the surface
is ORed with 80h on the display page (a rectangle one column and three rows larger than recorded, at most 40 bytes wide). PROVEN.

The sky orb is drawn only on pixels >= 7Fh, i.e. behind the blocks. Four consecutive blocks hold it shifted by 0..3 pixels.

## Loading transformations that matter for a port
- Event definitions: bosses (Modifier 8) +20/30/40 hit points on difficulty 1/2/3; on 3 also +1 for every enemy (Modifier 0);
  `Facing` 0 becomes -1 except for types 25h, 26h and Modifier 20h; `InFront` becomes 0/80h; `EventNo` becomes the event number;
  type 15h gets animation 128 (an invisible 32 x 32 box).
- Shots: `Mode` 0..3 becomes bits 6..7; 4 starts an actor with event number `Spr`.
- Animations: `FootOfs` 0 becomes 31; `Count` at most 19; the per-frame offsets of the sprite file are added to the
  animation's own, so `Frames`/`OffX`/`OffY` are final positions.
- Start position and time: the time limit in the file is not used. Header check word xor 1234 = world * 256 + level.
- `TileSetNo` '999' (or '9.999') means BLOCKS.<world>; otherwise it names the file.
- Last level bytes: `LevelKind` 0 ordinary, 1 sky orb, 3 boss level: hero shown 30 rows lower, 4 (LEVEL0.040) 50 rows; from 3 on
  bosses stay active off screen (value 2 is in no file; LEVEL0.039 is a boss level with 0). Slippery-ground byte `SlideMode` = 1 in world 10 and HH94 (STRONG).

## Fades
`StartFade(Target, Start, n)` runs n + 1 steps, one per `StepFade`/`StepFadeSync` call; colour = Start + (Target - Start) * k/256.
The work palette is the 768 bytes **after** Target: `FadeWork` behind `CurPal`, `FadePal[1]` behind `FadePal[0]`. While `FadeOn`,
palette animation writes only `CurPal`, which shows through when `CurPal` is the fade's target or start. PROVEN.

## Quirks
- `Palette()` copies 768 bytes from offset 6 of the data segment (its own frame offset) instead of the given palette to `CurPal`.
- `StartLevel` clears bit 15 for theme 8 inside the branch for themes 3..7 and 11: never executed. Scroll strips of themes 8..10
  ignore bit 15 but the full redraw obeys it, so such blocks can change when a menu closes or a level starts.
- Theme 11 (LEVEL0.038, 1.038, 0.041) stores the blue of colour FFh 180h bytes too far: in `FadeWork`, colour 7Fh (RUN). The DAC gets the right value.
- The ring test is `> 4590h`, so a strip byte may land on 4590h, which also belongs to the next page; it is overwritten there.

## Open
- (experiment) Themes 8..10, quirk 2: world 1 level 0, colour 7Fh is dark blue (0,0,33). Open and close the in-game menu where
  bit-15 blocks show sky and watch whether their sky turns black, and turns back after scrolling away and back.
- Level bytes that the game never reads: the 99h gap before the SFX rates (editor file names: 4 + 12 + 1 string[8]), the
  27h gap (three string[12] editor picture names) and the 20h byte chunk `EditorData`; nonzero only in the 20 early
  files that keep editor names, zero in the others. Also loaded and unread: the spare sounds and animations
  (`Explosion2Anim`, `Explosion3Anim`, `SfxBored2`, `SfxUnused1..3`, `UnusedLevelAnim`) and the first 3 bytes of
  `LevelSpare` (0 in all files).
