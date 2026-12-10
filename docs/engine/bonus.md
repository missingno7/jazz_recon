# Bonus stage (Bonus)

Source: `src/BONUS.PAS`. Labels: PROVEN (data flow in the source or the shipped files) / STRONG / HYPOTHESIS.
Everything below is for the v1.3 HH94 files (`BONUSMAP.027..029`, `CDBONUS1.000` tile set, `BONUS.000`), checked against the CD's 30 maps (018..020 = 027..029; 024 RUN):
floor class 3 (soft) and 5 (turntable) occur in `CDBONUS2/3` and the registered sets, class 2 nowhere.

## Entry, frame order, results
`BonusLevel` is entered from `RunGameSession` (hidden warp, LevelResult 9; debug start `B n`), from the bonus statistics
loop and from the attract mode (a demo macro, MacroNo > 0, replays it). It first discards the sound state and loads
everything itself, so the caller needs no preparation. Frame (59.7 Hz, one page flip per frame, `GameTick` counts frames):

1. Input, only every 4th tick: demo macro byte (bit 0-1 X+1, bit 2-3 Y+1, $10 fire, $40 jump, $80 end) or joystick
   (buttons $10 fire/accelerate, $20 jump, $80 dash). Keys are read every tick. Opening spin and finish bypass input.
2. Dash timer, `FloorDiv`/`JumpY` integration, `MovePlayer`.
3. HUD redraw on both pages when the clock or the gem count changes; TIME UP text.
4. `UpdateFloorTexture`, floor renderer, `DrawSky`, `WarpRows`, `UpdateBonus` (events, hero, shadow, sprites).
5. Page flip on retrace, `CyclePalette`, fade step.

`LevelResult`: 0 gem goal reached (fade to white, caller gives +1 life and the next map), 1 demo ended (also LivesLeft := 0),
2 exit event touched, 3 time up, 8 ESC then Y/Z. The loop ends 60 frames after `LevelEndTimer` starts; during that time
input is ignored and the camera spins (TurnSpeed up to 30). PROVEN.

## Map file (BONUSMAP.0nn)
Layout is in the header of `LoadBonusMap`. Both 256 x 256 chunks are expanded to offset $4040 of a 64 KB segment and wrap,
so file byte i is map offset (i + $4040) mod $10000: the map is a torus rotated by 64 cells in each direction (PROVEN: `rep
stosb` wrap, $FFFF chunk). The engine indexes it as `Mem[MapSeg: row shl 8 + column]`; the community note that the file is
stored column by column is consistent with that and means file "x" is the engine row (HYPOTHESIS, not needed by the code).
Trailer words (first = $FFFF marker, else the three values keep their earlier contents): time s, gem goal, start tile X,
start tile Y. Shipped: 027 = 120 s / 35 gems / (19, 7); 028 = 120 / 45 / (1, 1); 029 = 15 / 35 / (1, 1) (PROVEN, data). CD: 021 = 120 / 45 / (1, 1); 022 = 120 / 45 / (13, 7); 023 = 120 / 45 / (1, 1); 024 = 100 / 50 / (1, 1); 025 = 100 / 35 / (1, 1); 026 = 30 / 45 / (1, 1).
The hero starts at map cell (StartTileX + 64, StartTileY + 64) = file cell (StartTileX, StartTileY): the camera starts at
x StartTileX + 52.5 tiles, `ResetFloorTexture` moves it on by 8 ($80000), and the hero is 4 tiles ahead (64.5; likewise y,
+ 60.5 + 4). In the files that cell holds the start tile (3) in maps 027 and 028. Heading $80 after the opening spin.

Event table (16 x 16 bytes, identical in maps 018..029; `BonusEvent`):

| ev | anim | sprite | Kind | Sound | meaning |
|----|------|--------|------|-------|---------|
| 1 | 11 | 46 | 1 | 3 GODLIKE | +60 s (max 599) |
| 2 | 12 | 47 | 2 | 3 GODLIKE | gem (5 frames, all sprite 47; the bob offsets in the anim are ignored; `Frame` advances once per cell of the event in the 8 x 8 window on odd frames, so faster with more gems near) |
| 3 | 13 | 48 | 8 | 0 | bounce back: reverses speed (-5 - v, limited to +-30), stays on the map |
| 4 | 14 | 49 | 7 | 4 OW | exit: LevelResult 2, fade to black |
| 5 | 15 | 50 | 5 | 0 | defined, no effect other than vanishing; placed in no shipped map |

Placed counts (event map): 027 time x1, gems x42; 028 gems x51, bounce-backs x9, exit x1; 029 time x3, gems x38, bounce-backs x5, exit x1.
Unnamed bytes: Unused0, UnusedC, UnusedE, Unused8[10] are 0 everywhere; Unused8[8] is 1 for events 1, 2, 5 and 0 for 3, 4; Unused8[9] is 3 for all. Nothing
in `JAZZ.EXE` reads any of them (PROVEN, whole-unit data flow); their purpose is unknown. Sound numbers are slots 1..4 of the
map's sound list: JUMPA11, STOP1, GODLIKE, OW; jump uses 1, braking 2, time-up 4 (speaker: +32). The event index is not range
checked: `Events` has 16 entries and the code would read past it for a map byte above 15 (no shipped map does this).

## Memory overlays
Five arrays sit at fixed DS addresses of main-game data: `Tabs` (BonusTables, 2304 B) on BlockMask + BlockFlags, `FramePtr`
(2048 B) on ActorTab (+32 B of ActorHitTimer), `Events` (256 B) on the first half of EventDefs, `DrawList` on DrawQueue,
`RowDistance` (168 B) on the start of Paths. Accessed with direct DS addressing, so neither a pointer nor a copy: `absolute`
or an equivalent fixed declaration (PROVEN for the addressing; `absolute` itself is the natural Pascal form, STRONG, a variant
record cannot be excluded). The sizes fit exactly (BonusTables = 2304 = BlockMask 2048 + BlockFlags 256; FirstFrame = BlockFlags).
Nothing of the main game needs to survive: after every call the caller runs the level load again (`LoadLevel` reads
BlockFlags, BlockMask, Paths, EventDefs; `LoadBlocks` BlockPtrs, which InitTables also touches; `StartLevel` clears ActorUsed and
DrawQueue and the sprite loader redoes FrameData/FrameInfo/...). The stale tail of ActorHitTimer is zero (LoadSprites clears the
2048 B before use, and only 246 of 512 slots are filled). Lives, score, weapons are untouched (PROVEN).
InitTables' ramp and `RowOfs` table are dead code: built, never read.

## Fixed point and coordinates
- `CamX/CamY`: 24 bits, tile in bits 16..23, texel in bits 11..15, so 1 texel = 2048 units; wraps at 256 tiles. `CamTile` is `Cam shr 16`.
- The hero is 4 tiles ahead of the camera: floor origin `FloorOrg = Cam * 32 + $800000` (16.16 texels, +128 texels), and
  `MovePlayer` tests `Cam + $40000`. This is a fixed offset of (+4, +4) tiles in map space, not "ahead" along the
  heading: the hero's map cell is always `CamTile + 4` in both axes. Two coordinate frames follow from it (PROVEN, data
  flow): floor and collision use the map as stored (cell = `Cam` tile + 4); sprites use `Cam` itself as the origin
  of the projection, so an event is read from event-map cell c (`CamTile + 0..7`) but registered at texel
  `(c - 4) * 32`. An event in the hero's own cell is therefore at relative position 0 (+16 texels, the cell centre).
- `CamAngle`: 512 per turn (SinTab index = 2 * angle; cos = +$80). Heading 0 steps -Y; positive TurnSpeed turns toward +X.
- Heading step per sub-step = sin/128 (<= 255 units, about 1/8 texel); speed unit = one sub-step per frame.
- `FloorDiv`: camera height divisor, 600 on the ground; sin/cos for the floor are divided by it, sprites use `$400 - FloorDiv`.

## Floor and sky
Screen: 84-byte rows (336 px), 200 lines (the mode shows 199): sky gradient to line 95, 20-line horizon panorama 96..115, floor 116..199
(84 lines, drawn from line 199 upward). Floor line r (0 = bottom) has `d = RowDistance[r] = 66736 div (446 - 5r)` (149..2152).
Per line: start = org + d * SinA * (r-30) in U and d * CosA * (30-r) in V; step per sample = d * (CosA, SinA); the line is
centred 40 steps in; only the integer byte indexes the 256 x 256 texture, so the texture is a torus. Line 30 has zero forward
offset. Sampling width: `DrawFloor` 80 samples of 4 pixels, `DrawFloorHalf` 160 of 2 (planes 0+1, then 2+3 half a step
later), `DrawFloorFull` 320 (one plane per pass, quarter steps). Start-up choice: 386 (Test8086 = 2) mode 0, else mode 1; F1 cycles.
`UpdateFloorTexture` keeps the texture current by rebuilding the columns/rows that scrolled in (at most a few per frame);
`ResetFloorTexture` forces a full rebuild by jumping the camera 256 texels. The sky redraw starts at the highest line a sprite
reached on that page (`SpriteTop`), at most line 80. The panorama (832 x 20, copied twice to video memory, once shifted by
2 pixels) advances 2 pixels per heading unit and repeats every 256 units. The shadow ORs colour 3 under the hero.

## Sprites and projection
`BONUS.000`: 91 entries = 46 masked hero sprites (0..45) + 5 plain object sprites (46..50) + 40 font entries (a-z, 0-9, ':',
'!', '/', '.'): parsed to the byte (PROVEN). Plain sprites are compiled in 32 sizes (k/10, k = 1..32); the whole set is 246
frames. Hero entries used: 0-9 run, 10-13 jump (by vertical speed), 15-18 braking, 19 standing (rear view), 21 / 28 turning right / left,
29-33 idle, 34-37 dash, 38-45 bump; 19, 21-26 and 28 are also the eight headings `HeroAnimByAngle` picks for the spins.

`ProjectSprite(X, Y)` (texels): rel = ((pos + 16) * 4) - Cam texel*4 in quarter texels, culled beyond +-450 (no wrap handling:
across the torus seam an object simply disappears); rotate with CA/CB = sin/cos / ($400 - FloorDiv); depth `Z = (RelX*CA -
RelY*CB) div 64` must lie in (-41, 450]; row = 112 + 2024 div (Z+41), column = 160 + lateral * 50 div (Z div 4 + 20); accepted
when 0 < row < 210, -8 < column < 320. Queue depth is Z + 100. Hero is queued at depth 90 so objects with Z < -10 draw in front
of it. Draw: bubble sort far first; frame = first + 31 - clamp(((600 - FloorDiv) div 2 + depth) div 16, 0..31), size = (32 - Scale)/10 of
the original (2.6x at depth 100; depth < 100 jumps to 3.2x); Size+1 copies stacked upward by SH = k*H div 10 + 1, none at row
<= 60. Left edge = column - 4 * ((SW - 1) div 16) with SW = k*W div 10 + 1, bottom row = the projected row. The hero sprite's
top left is at byte column 31 (124 px), row JumpY + 94. The floor and sprite perspectives are separate
formulas (the divisors 446-5r, Z+41 and Z+80 differ); they do not match. An object stands higher
on the screen and nearer to the middle than the floor spot of its own cell, and reaches it only at the hero (computed; the floor formula RUN). Rows, and
columns from the middle for a spot 16 texels to the right, at FloorDiv 600:

| texels ahead of the hero | 0 | 8 | 16 | 32 | 48 | 64 | 80 |
|---|---|---|---|---|---|---|---|
| floor row / object row | 169 / 161 | 144 / 137 | 134 / 129 | 125 / 122 | 121 / 119 | 119 / 117 | 117 / 116 |
| floor column / object column | 341 / 192 | 197 / 132 | 139 / 98 | 87 / 66 | 64 / 50 | 53 / 39 | 41 / 33 |

An engine that puts the objects on its floor therefore looks different: in the original they slide across the floor as one drives by.

## Player physics (frames at 59.7 Hz)
| thing | rule |
|---|---|
| turn | key: TurnSpeed -/+1 every other frame up to +-5; joystick -/+1 every 4th frame up to +-4; release: negative side decays 1 per frame, positive side 1 per other frame (asymmetric) |
| accelerate | UP (or joystick fire): +1 every other frame to 10; release: -1 every 4th frame (not while dashing); DOWN: -1 every other frame to -8; at speed > 7 on the ground it first snaps to 7 with the skid sound |
| dash | FIRE key, joystick button 4, or UP tapped twice 2..5 frames apart: DashTimer 60; while > 20 speed climbs +1/frame to 20 and does not decay |
| jump | JUMP key/button on the ground (FloorDivVel >= 8) or a pad tile: FloorDiv 600, JumpY 0, FloorDivVel -8, JumpVel -4; JumpVel +1 every 8th tick, FloorDivVel +1 every 4th; ends when FloorDivVel reaches 8 (61 frames), peak JumpY -48 lines, FloorDiv bottoms at 488 (simulated; clamp 400 never reached) |
| step | Speed = ForwardSpeed - JumpY div 16 (jumping adds up to 3, off a pad 4), X and Y tested separately against the floor class, one sub-step ahead of the moved position; a blocked axis stops for the rest of the frame; the first non-zero class of the frame selects the reaction |
| floor class | colour of the floor texel under the hero, group = pixel shr 4: $70 turntable (5), $C0 wall (1), $D0 (2), $E0 (3), $F0 pad (4), else 0 |
| class 1 | blocks; if ForwardSpeed > 12 (dash only) and not bumping: BumpAnim 1, speed negated, dash ends, fire key cleared |
| classes 2, 3 | on the ground (FloorDiv > 530): speed capped at 5 (10 while dashing); class 2 also blocks while FloorDiv < 530 (airborne) |
| class 4 | on the ground: jump launch as above, but in `MovePlayer`, after this frame's integration: 64 frames, peak -76, FloorDiv down to 464, ending with a snap from JumpY -24 / FloorDiv 584 to the ground (simulated); class 5: heading +1 per frame and TurnSpeed +1 up to 8 |
| bump | BumpAnim advances every 4th frame, sprites 38..45, speed forced to 0 from step 9, ends after step 20; keys for turn/accelerate/dash ignored meanwhile |
| pickups | touched when the projected spot is in screen box x 97..203, y 151..189, depth < 180, and FloorDiv > 530 (or Size > 1): a jump high enough avoids them. On the map, on the ground, at any heading: the object's cell centre from 3.0 texels behind to 2.0 ahead of the hero and from 5.8 left to 3.8 right (computed from the projection) |

HUD: clock `m:ss` (TimeLeft is decremented by the 70 Hz timer interrupt every 69 ticks, saved/restored around pause and ESC), gems shown
`!nn/gg` (the displayed value follows BonusGems one step per frame; the goal is a 2-character string, so goals above 99 show their
first two digits). "GET n GEMS" is wiped by `WarpRows` after 180 frames; pause (P) and ESC are accepted after that. P: PAUSE text
bounces up, any key resumes. ESC: QUIT Y/N; Y or Z ends with result 8. Random: none (Bonus never calls it).

## Quirks that matter for a port
- `DrawSprites` tests `FrameInfo[First]` (compiled frame number) where `FrameInfo` is filled per sprite number: sprites 46, 47 work
  by coincidence, 48 is special-cased, 49 (exit) and 50 depend on stale FrameInfo[142]/[174] left by the main game: those are 1
  in all HH94 worlds and 0 in a fresh debug start, and both values draw, so 49 and 50 always appear (PROVEN, data).
- Write-only state: Unread2886, Unread2888, Unread288A, Unread289C/E, Unread0190/2, Unread2F4C, Unread2F50, Unread2F54, Unread2F5E; they only mark where an earlier
  version kept data. `Hits` has 64 entries for 64 cells; U_2EA0 behind it is unused.
- The three floor routines are one algorithm written out 80 / 160 / 320 times per line: every pass is the same 440 lines
  (40 repetitions of an 11-line pair of samples, store offsets 0..4Eh), and the pass text is identical across `DrawFloor` (all
  planes via STOSW), `DrawFloorHalf` and `DrawFloorFull`. BASM has no macro or repeat; textual `{$I}` includes would also be legal
  but need one file per distinct store form, so the evidence (byte-identical repeated text, no per-pass variation except the
  plane mask and the start shift) fits unrolling by an editor or generator as well as includes: not decidable from the bytes.
- The unused animation fields of `AnimDef` (offsets, hot spots) are ignored for events.
