# Visual effects, palettes and asset pixels (what is computed, not how VGA does it)

Sources: `src/MENUS.PAS` (title, menus), `APPROACH.PAS` (approach), `SCENES.PAS` (scenes, text), `VGA.PAS` (fades), `BACKGRND.PAS`
(level palette), `Loader SprComp U6A` (asset decoding), `BONUS.PAS` (bonus sky). Labels: PROVEN (read from the code or parsed from the
shipped files) / STRONG (derived, not run) / HYPOTHESIS. Nothing here was run in the game; where a look is described it is
computed, not seen. Commands of the scene files, file layouts and the menu flow are in [ui.md](ui.md), the level palette in
[world.md](world.md), the bonus stage in [bonus.md](bonus.md); this page adds what those lack.

## 1. Clocks and conventions
- **Tick** = the 70 Hz timer counter `Ticks`; `SubSecond` counts the same ticks inside a "second" of 69 (`TimeLeft` falls by one per
  69 ticks). **Retrace** = one vertical retrace of the screen: 70 per second in the 320 x 200 modes of the menus, scenes and
  approach screen. `ChainCount` is the 18.2 Hz BIOS tick (scene page times only). A "pass" is one turn of a loop.
- **Palette**: every colour is three 6-bit DAC components 0..63 (`PaletteType`, 768 bytes); no scaling anywhere. `CurPal` is the
  game's copy of the palette on screen, `LevelPal` the palette just loaded, `BasePal` the level palette before the theme changes it.
  Fades work from a source palette each step (never cumulative) with floor arithmetic: `c * F >> 8` (shift of a 16-bit product).
- Pixel value 0 is transparent in glyphs, sprites and animation drawing; `BlitImage` copies it anyway (scene pictures are opaque).
  `$FE` is transparent in CPU-drawn sprite frames (section 6).
- Palette index use: scenes and menus have no fixed convention, the file palette decides. Menu screens: `0..15` the plasma ramp
  (one hue, 0..8..1 in brightness), `$10..$4F` the grey ramp of the cross-fade (grey level = index - $10), `$50..$EF` picture,
  `$F0..$F7` grey ramp of FONTMN2 and snow (`$F7` white = 63, 63, 63), `$F8..$FF` the dim variant. Approach screen: `$C0 + 2 v` the
  banner (v = glyph pixel), `$F0..$FE` cyan ramp (59 down to 5), `$FF` black (forced), planet colours below `$80`.

## 2. Fades and wipes (Vga)
Let `F = (256 div S) * n`. The shipped `S` are 15, 31, 63 and 7 (`2^k - 1`), so the last factor is below 256: 255, 248, 252, 252.
| routine | what each step does | steps, duration |
|---|---|---|
| `FadeOut(S)` | step n = S..0: DAC := `c * F >> 8` of `CurPalPtr^` (so n = S is already 1 level dark), 0 = black | S + 1 retraces (S = 15: 0.23 s, 31: 0.46 s) |
| `FadeIn(P, S)` | step n = 0..S: DAC := `c * F >> 8` of P; afterwards P is copied to `CurPalPtr^` **without** loading the DAC, so the DAC holds `c - 1` (c > 0) until the next palette write | S + 1 retraces |
| `StartFade(T, Start, S)` + `StepFade` / `StepFadeSync` | step n = 0..S: component := Start + sign(d) * (`|d| * F >> 8`), d = T - Start (rounds toward Start); the work palette is the 768 bytes after T. `StepFadeSync` loads Target itself on the last step, `StepFade` does not (the DAC stays below T by up to 1 level); both copy T to `CurPalPtr^` at the end | S + 1 calls, one per frame (S = $3F: 64 frames) |
| `FadeToPalette(T, _)` | moves every component of `CurPal` 1 level toward T and loads it, 32 times (the "at most 2" step in the code cannot happen) | 32 retraces; a component further than 32 levels away does not arrive |
| `Dissolve(Src, D)` | state := (state + $2B0F) * $35C5 (16 bit), seeded with the value of Src; pixel at offset state is copied when state < 64000; 256 passes x 256 steps; full period, so every pixel is copied exactly once | one retrace wait per D + 1 passes: D = 8 (scenes) gives 28 retraces, 0.4 s |
| `CircleWipe(Src)` | outlines of radius r = 0..219 around (160, 100), 3 per retrace (midpoint circle; each plot copies 2 neighbouring pixels) | 74 retraces, 1.06 s |
| `ScrollClear` | one 4-pixel column cleared per retrace from the left over 200 rows, start address advanced one byte | 80 retraces |
| `MapPalette(P, T, k)` | T[i] := index of the colour of P nearest to `P[i] * k >> 8` (sum of absolute component differences, lowest index wins, a distance of 1000 or more gives 0); k = $80 darkens to half | none |
PROVEN (code). `Palette(P)` loads P in a retrace; `SetPaletteBios` is the same through INT 10h.

## 3. Title and menus (Menus)
**Plasma** (`DrawPlasma`, `DrawTitleFx`; title screen and every menu backdrop, PROVEN). The texture is 256 x 256 bytes,
texel(x, y), x and y -128..127 = column and row minus 128, `S` = `SinTab` (`round(32767 sin(2 pi i / 1024))`):
`(S[(|x|/2 * |y|/2) & 3FF] + S[(16x + 256) & 3FF] + S[16y & 3FF]) div 4096` in 16-bit arithmetic: -8..7 stored as a byte.
Each frame f (`TitleFxFrame`, +1 per call, at most one call per tick) reads the texture through two 160 x 100 windows with origin
(column, row) `W1 = (round(48 + 48 cos(f/256)), round(48 + 47 sin(f/192)))` and `W2 = (round(48 + 48 sin(f/144)), round(48 + 47 cos(f/128)))`
(radians) and gives the picture pixels 0..15 the colour `(T1 + T2) & 15`: window row k, byte j colours the screen pair
(2j, 2j+1) on scan line 2k + (f & 1); the other lines keep what the previous frame wrote. Which pixels: the word compare tests the
pair as (right, left) and recolours it unless right > 15, or right = 15 and left > 15: a pair whose left pixel is a picture colour
and right is a plasma colour loses its left pixel. Plasma colours are 0..15 only, so the pictures (> 15) stay.
**Snow** (holiday season only, `SeedDrop`, `StepDrops`, `RestoreDrops`; PROVEN, look RUN): 512 flakes,
0..255 slow (1 row per step), 256..511 fast (2). Column = base + base/4 + `SinMul(16, phase)` clamped to 0..319 (base 0..255 at
respawn, 0..254 at first seeding); phase changes by -8..-5 per step (fixed per flake), i.e. one sway per 128..205 steps; rows
0..199, respawn at row 0..9 above. A flake draws `$F7` and remembers the pixel under it. A slow flake whose next pixel is a
picture colour (> 15) becomes a "slider" (bit 14 of its state): it keeps going down (or down-left, down-right) through pixels below 16
and settles as a permanent `$F7` (on a pixel below 16, also written to pages 6, 7 and 8) where it cannot go on or at row 199.
**Difficulty portraits** (`TransitionEffect`, PROVEN): a 128 x 98 window, 32 frames of 128 x 100 bytes, one frame per retrace (0.46 s).
Each opaque pixel of the old portrait follows a line to its target in 32 steps of (target - start)/32 in 8.8 fixed point, colour index
interpolated the same way; frame k shows the pixel after k + 1 steps. Mode 0 (choice changed): target = a pixel of the new portrait,
both scanned through the shuffled permutation `ScratchTab` and the shorter list wrapped; mode 1 (Esc): a random border point,
colour kept; mode 2 (Enter): the middle (64, 50), colour kept.
**Episode picture cross-fade** (`EpisodeMenu`, `Blend`, PROVEN): pictures are 134 x 110 at (164, 50), MENU.000 chunks 9..19, 14740 bytes
each (the `$3888` size in the call is not used). `GrayPalette` first moves colours `$50..$EF` toward their grey
`g = (30R + 59G + 11B) div 100` by 1 level per retrace (32 retraces). Then per pass: out = `$10 + (g_new * 2I) >> 7 + (g_old * (128 - 2I)) >> 7`
(each product shifted alone; index `$10 + g` is the grey ramp), the old picture read `Y` bytes sideways (Y += 2 per pass, sign by
direction), one pass per tick at most, `I += ticks passed`, until I > 63 (about 64 ticks, 0.9 s) or a key/button; then the new picture is
drawn and the colours go back by `FadeToPalette` (32 retraces).
**Highlight**: the entry box (146 x 15 at (8 + 6, MenuY + 2); right column x = 156) is redrawn with pixel := Delta - (pixel & 7), Delta
$F7 (available, ramp `$F0..$F7`) or $FF (not available, `$F8..$FF`).
**Panel** (`DrawPanel`): body colour $10, bevel $F1/$F2, border strips and the 21-row title bar darkened by `MapPalette(LevelPal, T, $80)`
(plasma colours become $22). **Hi-score table**: right-aligned score at x = 292; 4..6 digits get a dot before the last 3, 7+ digits
"x.nn MIL"; a negative score (HACKED) has 6 letters and so comes out as `HAC.KED` (PROVEN, code).
**Loading banner** (`ShowLevelTitle`): all video memory cleared, colour 1 black, `$F0..$F7` = 4, $C, $15, $1D, $26, $2E, $37, $3F; black bar 28 rows at
row 116, text (FONTMN2) centred, copied to row 120 (bonus level: 52-row bar at row 68, text rows 72 and 94).
**Exit** (`ExitScreen`): volumes -8 per retrace to 1; ENDING.000 (4000 bytes) shown after screen byte i := (b - c) xor c, c = (4000 - i) & $FF;
prompt line only for `PROMPT=$P$G` (program directory + `>`); `SweepTextHighlight`: 90 retraces, cell (row r, column s - r) of step s
gets foreground 15, the previous step restored, any key ends it.

## 4. Scenes (.0SC, Scenes)
Strings in a `@`/`^` command are already **glyph codes** (glyph index + 1; the order is in ui.md, "Fonts"): the scene files are not ASCII;
`^` expands the macro codes $8A..$90 to decimal numbers. Space is code 127 (no glyph, advance `FontAdvance`).
**Decoders** (chunks are 4-byte headers: 2 letters + size word + data), all into a 320-byte-per-row picture, PROVEN:
| decoder | stream |
|---|---|
| `UnpackRle` (tags 11, RN; chunks of P/L/T/fonts) | c = 1..127: c literal bytes; 128 + n: byte repeated n times; 0 or 128 ends; one extra source byte is copied after the end |
| `UnpackRleAbove` (1L, ][, RL) | c = 0..63: c + 1 literals (a literal $FF means "the pixel above"); 64..127: run of the next byte, count c - 63 (64: 16-bit count follows); 128..255: copy of the row above, count c - 127 (128: 16-bit count follows); ends at 64000 bytes |
| `UnpackDelta` (PB, RB) | skip s ($FF: 16-bit w follows, skip $FF + w), then runs: c = 0 ends; bit 7 = another run follows without a skip; 64..127 fill (count c - 64, 63: 16-bit count; value byte follows); 1..63 literal |
| `UnpackDeltaAbove` (FF, RC) | as `UnpackDelta`, plus 32..63: copy c - 32 bytes from the row above (literals are 1..31) |
Chunk tags in an animation: first image `11` / `1L` / `FF` (decoded at offset 0 whatever the slot offset); frames `PB`, `RB`, `FF`, `RC`, `11`,
`RN`, `1L`, `][`, `RL`, `00` (empty frame), `ST` sound, `_E` end, `RR` restart at the image; `RB`, `RC`, `RL` are the last frame of a loop: after
drawing they rewind to `LoopPos` (the chunk after the first image). Frame time: a slot with rate R shows a frame when more than
`70 div R` ticks have passed since the last one, i.e. every `70 div R + 1` ticks (R 14: 6 ticks, 11.7/s; R 7: 11 ticks, 6.4/s);
ticks restart at 0 with every page. The scenes use slot 1 at (0, 0), ENDE6 slot 0; rates 7, 10 and 14. Page time-out: `]` time n resets `ChainCount` and the page
ends when it exceeds 18 n (about n seconds from the command, a transition after the command counts).
**Text**: a glyph is width + 1 pixels wide (advance), 0 transparent, drawn without clipping at the cursor; line = height + `LineSpacing`;
`J` 1: right edge at `WinRight`; `J` 2: centred at `(WinRight - WinLeft + 1) div 2` ignoring `WinLeft` (so a window not starting at 0 is
not centred: PROVEN by code; ORDER.0SC has one, W 20..310, so its centred lines sit 10 pixels left of the window middle); shadow: the line drawn first in the
shadow colour 1 pixel left and 2 down (`DrawText`: 1 down); `A` adds the low byte of its value to every glyph pixel (palette shift);
`space` fills (WinRight - WinLeft) rounded down to even x (WinBottom - WinTop); `$B1` k remaps the window rectangle (right and bottom included)
through `MapPalette(page palette, T, k)`.
**Transitions** (`?`, entering a page by `S`/`E`): 0 and 3 copy the page and `FadeIn(pal, 15)` (16 retraces); 1 clears the screen, loads the
palette and `Dissolve(page, 8)`; 2 the same with `CircleWipe`; 4 copies and loads the palette at once. Leaving: 3 `ScrollClear`, 4 nothing,
else `FadeOut(15)`.

## 5. Approach screen (Approach `ShowApproach`)
Y counts passes (-140..900); a pass waits for the next tick when it is faster (and raises `StarCap` by 2), and lowers it by 3 when slower
(down to 100). Y < -20: stars only. -20..350: banner `Zoom` 2..64 (+1 per pass; both lines drawn `SrcW * Zoom >> 6` wide), the planet-name line
moves down from row 120 to 187 (+1 per pass), "NOW APPROACHING" up (row 75 - Zoom); from Y > 0 the planet is drawn `Pos` wide (2..64, +1 per pass),
`Pos * 51 >> 6` rows, nearest-pixel (16.16 steps 64/W and 51/H), sound effect 9 at Pos = 8 (Y = 7); Y > 350: Y := 701,
sound effect 1, then Accel += ticks, Pos += Accel per pass until Pos > 200 (about 17 passes). Exit: all 256 colours to white, screen cleared,
so the level start fades in from white. Stars (arithmetic PROVEN, look RUN): each of 512 stars has an erase slot and a draw slot 16 depth
units behind; position `(x << 8) div z + 160` in 16-bit arithmetic (|x| >= 128 wraps), depth falls by 2 per pass; drawing and erasing are
byte additions on the pixel (`(v >> 7) * k`, k 1 or 2; only values >= $80, i.e. the background $FF and the cyan ramp, change), so a star is
a short radial cyan streak between its two slots, larger below depth 400/300/200/100 (1, 1, 2 x 2, 5 and 13 pixels). On screen (RUN):
black background, sparse dim cyan-green points at first, then a dense field of radial cyan dashes that get longer towards the edges; the planet
and both lines of text are never touched by them.

## 6. Asset pixels in short (PROVEN against the shipped files unless noted)
- **Chunk** (`ReadRleChunk`): word stored size, then `UnpackRle` data. **MENU.000**: 20 chunks: 0 palette, 1 menu picture (320 x 200), 2 the same
  with the item boxes highlighted, 3 palette + 4, 5 pictures of the holiday variant, 6 palette + 7 picture of the difficulty/episode screens
  (four 128 x 99 portraits in 160 x 100 cells), 8 episode palette, 9..19 episode pictures (134 x 110).
- **BLOCKS.nnn**: chunks 0 level palette, 1 and 2 sky palettes (256 colours each; with the 256 of the level palette the sky table has 768
  entries), then four groups: 2 bytes `ok` + 60 chunks of 1024 bytes (a block = 32 rows x 32 pixels, row by row), or 2 other bytes when the group
  is absent; block index = 60 * group + j. Pixel value `$7F` is sky, bit 15 of a map word turns it into `$1F`; `$FF` in `BlockPtrs` data marks
  "same as the first pixel of the group of four" (a preparation of the loader, not in the file).
- **SPRITES.nnn / MAINCHAR.000** (`LoadSprites`, Loader header): frame = word width in 4-pixel groups, word height, word Size, word RowTabSize
  (2 * (height + 1)), word PlaneSize. `$FFFF`: 4 planes of width * height bytes drawn by the CPU, `$FE` transparent, plane p holds pixels x = 4 i + p.
  Otherwise (latch frames): RowTab (word per row = index of the row's first non-empty group), Size mask bytes (one per group of the full width x
  height grid, 0 = transparent, bits 0..3 = which of the 4 pixels of the group are opaque), then 4 planes of PlaneSize bytes holding only the
  non-empty groups in raster order (STRONG for the mask-to-pixel mapping: it follows `CompileLatchSprite`). `FrameOffX/Y` per frame are added to
  `AnimDef.OffX/OffY` at level load (`LoadWorld`).
- **FONTS.000, .0FN**: glyph = width, height, pixels (0 transparent); .0FN header 19 + advance + height, glyphs in code order. Pixel values:
  FONTMN2 $F1..$F7, FONTMN1 $E0..$E7, FONT2 $10..$1F, FONTBIG $10..$41 (+ a few), FONTINY 8 and $10..$16.
- **PANEL.000**: one picture of `$B4C0` bytes, 320 per row; rows 0..$1F status panel, $28..$36 digits and letters, from byte `$44C0` the weapon pictures.
- **PLANET.nnn**: word, name string, 768 byte palette, 64 x 55 bitmap (3520 bytes, rows 0..49 non-empty; 51 are drawn).

## 7. Level palette animation (Backgrnd `AnimateLevelPalette`; per frame, only with `ColorAnimOn`)
`T = GameTick`. Themes 0, 1, 3..7 have no theme animation (water themes only have the rings below and the water palette built at load).
| theme | colours | formula |
|---|---|---|
| 11 deep water | `$80..$EF`, `$FF` | with d = ScrollY - WaterLevel >= 0: Light = 255 - d div 2 (0 when d > 510); colour := water palette `LevelPal[$80..]` * Light >> 8; `$FF` := (0, 0, 63 * Light >> 8) |
| 2 sky gradient | `$9C..$FF` (100) | entries `Row div 3 ...` of the sky table (Row = max(ScrollY - 10, 0)), starting at colour `RowShade[Row]` and wrapping `$FF` to `$9C`; level row r has colour `$9C + (r div 2) mod 100`: window row d shows entry `Row div 3 + d div 2`, a parallax of 2/3 |
| 8 pattern | `$80..$BF`, `$C0..$DF` | `CurPal[$80 + 8((n + ScrollY/4) & 7) + ((m + ScrollX/4) & 7)] := BasePal[$80 + m + 8n]`; ring: `CurPal[$C0 + k] := BasePal[$C0 + ((T + k) & 31)]` |
| 9 diagonal | `$80..$9F`, `$A0..$BF`, `$C0..$DF` | `CurPal[$80 + ((ScrollX/2 + k + ScrollY) & $1F)] := BasePal[$80 + k]`; rings as theme 8 for `$A0` and `$C0` |
| 10 cycling | `$80..$9F` + the two rings of 9 | `CurPal[$80 + k] := BasePal[$80 + ((T + k) & 31)]` |
Rings (every second frame, `FrameParity <> 0`; `FrameParity` is toggled once per frame in the main loop): `CycleStep` += $10 colours, back to 0 after $70
(8 phases). Colours `$70..$7E` are `CyclePal[CycleStep ..+14]`: three rings, 4 colours (`$70..$73`), 8 (`$74..$7B`, read in reverse) and 3 (`$7C..$7E`),
each moved one place per phase; since 8 is not a multiple of 3, the ring of 3 jumps at the wrap. In water themes (3..7, 11) with
`ScrollY + 167 >= WaterLevel` also `$F0..$FE` from the second half of `CyclePal`.
**Water palettes** (colours `$80..$FF` from `BasePal[0..$7F]`, built at level load): blue `(R/2, G/2 + 8, B - B/4)`; negative `($17 - R/4, $2B - G/2, $21 - B/2)`;
green `(R/4, G/2 + 30, B/2 + 10)`; violet `(3R/4 + $F, 2G/3, 3B/4 + $F)`; yellow `(5R/4, 5G/4, B/4)` each capped at 63 (shift and division
truncate).
**Bonus stage** (Bonus, in addition to bonus.md): sky lines 0..52 are colour 0, line 52 + k is colour `$7F + k`, k = 1..43 (`$80` at line 53 to `$AA` at
line 95; in `CDBONUS1` a (1, 0, 0) to (55, 42, 53) gradient). `CyclePalette` every frame rotates the 16-colour ranges `$70`, `$C0`, `$D0`, `$E0`,
`$F0`: colour k := k + 1 for k = 0..14 and colour 15 := the new colour 0, so colour 0 of a range is lost at the first step and the rest is a ring of
colours 1..15 (period 15 frames) with colour 15 repeating colour 0. In `CDBONUS1`, `$70` and `$D0` are constant (63, 32, 63); `$C0` is a yellow ramp,
`$E0` green up-down, `$F0` red to yellow. `CDBONUS2` (CD maps 21-23): sky (1, 0, 0) to (42, 16, 10), `$70` red to yellow, `$C0` red to white, `$E0` green
up-down, `$F0` red to yellow. `CDBONUS3` (24-26): sky (0, 0, 2) to (0, 22, 42), `$70` red to yellow, `$C0` green to white, `$E0` blue, `$F0` red to white.

## 8. Checked on the screen (RUN, 2026-12-10)
The video memory and the palette of the running game were read and looked at:
- The star field, the menu snow, the mirror floors and the X-ray tiles (world.md) look as the source says.
- Scene animations: with interval byte 5 a new picture every 6 timer ticks, 11.7 per second (ENDEX, STARTUP): a slot advances when *more than* its
  interval has passed, so interval n gives 70 / (n + 1) per second. While it plays nothing else on the page changes.
- Scene pages open with a round mask growing from the middle where the page asks for it (ORDER), or with a palette fade.
- Centred scene text stands `WinLeft` pixels left of the window's middle, as `DrawTextAligned` computes it: in ORDER.0SC, around column 150 in the pages
  with the window 10..310 and 145 in those with 20..310. An original quirk, not an uncertainty.
- The in-game menu leaves nothing behind: after closing it the picture is the same, pixel by pixel, apart from what moved. The level does not run meanwhile.
- The bonus stage floor: a program that follows bonus.md draws the same floor, pixel by pixel (96 % of the area; the rest is hero and text).
