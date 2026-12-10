# Bonus stage

OpenJazz files are in `jj1/bonuslevel/` unless a path is given. File facts come from the shipped `BONUSMAP.0nn` files.

Unit conversions used below. Original: one pass = 1/59.7 s. Speed unit v of `ForwardSpeed` = 1 sub-step per pass of sin/128 = 256 of 2048
units = 1/8 texel, so **1 v = 0.125 texel/pass = 7.46 texel/s**. Heading: 512 per turn. Texel = pixel = 1/32 tile. OpenJazz: 60 steps/s
(each moves 16 ms worth), 1 px = 1024 fixed units, 1 tile = 32768, heading 1024 per turn; a speed `dr` moves `dr*16/1024` units per step,
so **`dr` = 40*1024 (PRS_WALK) = 37.5 px/s**, PRS_RUN 75 px/s, PRS_REVERSE 28.1 px/s, PRS_CRASH -56.3 px/s.

## 1 Entry, map choice, reward, failure

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Picks the file `BONUSMAP.<worldToEpisode(world)>` = world/3 (50 -> 9, worlds 30.. -> episode-4, above 50 -> 0), always the same map per world (jj1level.cpp:690, jj1episodeutils.cpp:39). For HH94 this is `BONUSMAP.009` (world 50) or `.000` (51, 52); neither is shipped (files are 027..029), so the file open throws instead of entering the stage. For episode 2+ it is also the wrong map (world 3 -> `.001`). | A running counter `BonusMapNo`, file `BONUSMAP.0nn` (MENUS.EpisodeAvailable): 0,3,6,9,12 for episodes 1-5 (= first WorldNo), 15 (ep 6), 18, 21, 24, 27 for A, B, C, X. +1 only after a WON stage (MENUS.RunGameSession), so a failed stage is replayed at the next gem; 3 maps per episode, then the next episode's files. HH94: 27, 28, 29, then a 4th win asks for `.030` and `LoadBonusMap` ends with `Fatal(1, name)`. Title "bonus level one/two/three" = `BonusMapNo mod 3`. |
| 2 | Enters the stage right after the level's end scene when the Diamond (item 37) was taken (jj1level.cpp:685-789). | `GetBonusGem` (GAME) only sets `BonusWarp`; the level goes on and ends as usual, the tally ends with `LevelResult 9` + SfxBonusWarp (UpdateResultTally), then the end scene, `ShowLevelTitle(2)`, `BonusLevel`. Same order as OpenJazz. Also: a pickup with modifier 7 of the cheat list (HOOKER) sets the warp. |
| 3 | Bonus-only episode "BONUS LEVELS" and the statistics screen: not present (game.cpp:361 only chains +1 map after a win). | MENUS.BonusStats: plays `.000..` in order (skips missing, up to $3C), stops at ESC+Y, shows stages finished, total gems, average time left. Extra mode, not part of normal play. |

## 2 File format (BONUSMAP.0nn), field by field

Original reader: `BONUS.LoadBonusMap`. Offsets from file start.

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | 32 animations x 64 bytes (:262): uses count, sprite list, x and y offsets. Hero animations 0..6 (file names "J Walk straight, J Skew left/right, J Face user, J jump up, J Krash boom, J other ???, J pogo") are what OpenJazz draws the hero with. | Same table read to `AnimDefs`, but **the hero is not drawn from it**: the code chooses BONUS.000 sprites 0..45 itself (run 0-9, jump 10-13, brake 15-18, turn 21/28, idle 29-33, dash 34-37, bump 38-45, spin 19..28). Only anims 11..15 are used (events). In the HH94 files anim 0 = sprites 0..5, anims 1..6 = sprite 0 only, so OpenJazz shows a 6-frame run and a frozen sprite 0 otherwise (see section 5). |
| 3 | RLE 256 B event table, 16 x 16; reads byte 5 (anim), 7 (type), 8 ("passable"), 9 ("used"), 13 (sound) (:325-345). | Same table (`BonusEvent`): 4 Level, 5 Anim, 6 Frame, 7 Kind, 8 / 9 / 10 unused flags, 11 Size, 13 Sound. **Level** (event shown only if Level <= difficulty) and **Size** (Size+1 sprites stacked upward = tall pole) are read by the original and ignored by OpenJazz. HH94 maps: Level = 0 and Size = 0 everywhere, so no effect there; other versions: maps 003-005 have Size 7 / 4 for bounce-back and exit (a tall pole), OpenJazz draws one sprite. Bytes 8 and 9 are never read by the original (OpenJazz turns them into "solid" semantics, see 3). |
| 3 | Trailer: $FFFF marker (else throws E_FILE), seconds x 1000, gem goal, start X, start Y (:380-395). Remaining 12 bytes ignored. | Marker $FFFF, then TimeLeft, GemGoal, StartTileX, StartTileY, then 6 words read and dropped (all 0 in every shipped map). Without the marker the original does **not** fail: it keeps the previous TimeLeft (120 s preset in BonusStats) and the previous goal/start. Shipped 027 = 120 s / 35 gems / (19,7), 028 = 120 / 45 / (1,1), 029 = 15 / 35 / (1,1). |
| 3 | Tile set: background 832x20 RLE (only the first 512 columns kept, :189), palette, 60 tiles x 1024 (:195). | Same file layout (bg chunk, palette 768, tiles); keeps the 832-wide strip and a second copy shifted by 2 px for odd heading. |

## 3 Cells, events, collision, pickup

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | **Bounce-back pole (event 3, kind 8)** is a solid obstacle: `checkMask` blocks any move into its 8x8 px centre (x,y mod 32 in 12..20) when `used && !passable` (:476-486). Crash (`PA_CRASH`, dr -56.3 px/s decaying 150*16/step, about 430 ms, controls ignored) only when the FIRE "run" flag is on. Walking into it just stops you. | Not solid at all. `UpdateBonus`: when its projected spot is in the touch box the speed is **reflected and boosted**: `ForwardSpeed := -5 - ForwardSpeed` (clamped -30), or if already negative `5 - ForwardSpeed` (clamped +30). The pole stays. So at v 10 you leave at -15 (112 texel/s), at dash 20 at -25; you can run into it from a standstill and get -5. Decays +1 per other pass: from -15 about 30 passes (0.5 s), about 30 texels back. |
| 1 | **Pickup test** (gem, time, exit): the player's (pre-move) position must be within the 8x8 px centre of the tile `(x,y) mod 32 in 12..20`, axis-aligned to the map, and `z < 512` (:538-547). | **Screen-box test in the hero's frame** (`UpdateBonus`): event projected (`ProjectSprite`) with depth < 180, ProjX in 97..203, ProjY in 151..189, and FloorDiv > 530 (or Size > 1). By hand at ground level: window about 5.4 texels deep (3 behind to 2.3 ahead) and about 9 texels wide (5.3 left, 3.6 right), rotated with the heading; not tied to the cell. A diagonal approach and the sides therefore behave differently (UNSURE by +-1 texel, derived from TouchMin/Max and the projection constants). |
| 2 | Airborne avoidance: `z >= FH` (z >= 0.5 of max 1.0, peak 0.72 reached after 32 steps) skips pickups; 34 of 65 steps = 567 ms (simulated from PZS_JUMP 3 px, gravity -6*16/step). | FloorDiv <= 530 skips: 37 of the 61 passes of a normal jump = 620 ms (simulated, peak JumpY -48 lines, FloorDiv bottoms 488). Close but not equal. |
| 1 | Exit (kind 7, event 4): touching it returns LOST at once (white-out, 2 s, no black fade) (:595). Also forced "passable" by a hack (:344) so it is not solid. | `EvExit`: `LevelResult 2`, `LevelEndTimer := 1`, fade to black, 60 passes of end spin, no reward. Same effect for play. |
| 3 | Event 1 time: `addTimer(60)`, capped to 599.999 s from now; event 2 gem: `addGem`, event removed; `>= goal` -> WON immediately at the pickup (:565-584). | Time: `Inc(TimeLeft, 60)` max 599; gem: `BonusGems+1`; win is tested once per pass after the events (`BonusGems >= GemGoal`, `LevelEndTimer = 0`), fade to white. 60 "seconds" here are 60 x 69/70 s = 59.1 s real. Equivalent. |
| 3 | Event 5 ("hand") does nothing but is not removed (:589). | Kind 5: vanishes when touched, no effect (placed in no map). |
| 3 | Events with `type == 0` are not drawn; events drawn for every cell in a 12 x 12 window (:686). | 8 x 8 cell window around the camera (`UpdateBonus`), culled beyond +-450 quarter texels (3.5 tiles). |

## 4 Movement, turning, jump, dash, wall

All speeds in texel (= px) per second, see the conversion at the top.

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Walk top speed PRS_WALK 40 = **37.5 px/s**, +100*16 per step: top in 25.6 steps (0.43 s) (player.cpp:190-215). | `ForwardSpeed` up to MaxRunSpeed **10 = 75 texel/s**, +1 every other pass: top in 20 passes (0.34 s) (BonusLevel input block). OpenJazz is half as fast. |
| 1 | FIRE = "run": `dr = PRS_RUN 80` at once = **75 px/s**, held as long as FIRE is down or until you stop; no time limit (:188-196). | FIRE (or UP double tap 2..5 passes apart, or joystick button 4) = **dash**: `DashTimer` 60 passes (1.0 s); while > 20 the speed climbs +1 per pass to MaxDashSpeed **20 = 149 texel/s** and does not decay. After the timer the decay (-1 per 4 passes) only runs when UP is not held, so by the code the dash speed stays while UP is held (STRONG, not run). OpenJazz's run equals the original's normal top speed, not the dash. |
| 1 | Release UP: slow down 200*16 per step: 37.5 px/s -> 0 in 12.8 steps = 0.2 s. Reverse: DOWN brakes 450*16 per step, then backwards at most -30 = **-28 px/s** (:206-215). | Release: -1 per 4 passes (when no dash), 10 -> 0 in 40 passes = 0.67 s. DOWN: -1 per other pass down to -8 = **-60 texel/s**; speed above 7 on the ground first snaps to 7 with the STOP13HZ sound, "braking" sprites 15-18. |
| 1 | Turn: `da` +-1*16 per step to PAS_TURN 384 -> 6/1024 turn per step = **0.35 turn/s** (127 deg/s), full in 24 steps; stops in 4 steps (:218-246). | TurnSpeed +-1 every other pass to **5 / 512 per pass = 0.58 turn/s (210 deg/s)** by key (joystick 4 every 4th pass = 0.47); release: negative side 1 per pass, positive side 1 per two passes (asymmetric). OpenJazz turns 60 % as fast. |
| 1 | Jump: only on the ground, any time (`z == 0`, :274); forces forward speed to at least 40 (37.5 px/s) even from a standstill (:279). Duration 65 steps = 1.08 s, peak z 0.72 (z*80 px = 57 px of hero sprite rise). The camera does not move. | Jump needs FloorDivVel >= 8 (on the ground) and no bump; no forced speed, but `Speed = ForwardSpeed - JumpY div 16` adds up to +3 sub-steps (22 texel/s) while in the air. 61 passes = 1.02 s, hero sprite peak 48 lines, **and the camera drops** (FloorDiv 600 -> 488): the floor step grows 23 % so the view widens/lengthens at the top. Sound JUMPA11 (slot 1) at take-off. |
| 1 | **No jump pads, no soft floor, no turntable.** Only the colour group `$C0` is solid (8x8 mask per tile, :163-171). The HH94 tiles 23, 24, 27, 28, 33, 34 have `$F0` pad pixels (1391 / 6379 / 3080 px on the maps 027 / 028 / 029), walked over as plain floor. | Floor class by texel colour (`CellKind`): `$C0` wall (1), `$D0` (2) and `$E0` (3) soft (speed capped at 5, or 10 while dashing; class 2 also blocks when jumping low), **`$F0` pad (4): launches a jump** (64 passes, peak -76, FloorDiv down to 464, plays the jump sound), `$70` turntable (5: heading +1 per pass, TurnSpeed up to 8). In HH94 only `$C0` and `$F0` exist in the tile set (checked on all 60 tiles and the three maps); `$70` / `$E0` occur in the other versions' tile sets (BONUSY, BONUS2..6). |
| 1 | Wall hit: only when the "run" flag is on and `checkMask(x+cdx, y+cdy)`: `dr = -60`, anim CRASH, about 430 ms, controls ignored (:300-312). A walking player just slides/stops, per axis separately. | Wall: per sub-step per axis the floor texel class is tested; a blocked axis stops. Only if `ForwardSpeed > 12` (dash only) and not already bumping: **bump**: speed negated (-20 at dash), dash ends, hero plays sprites 38..45 (BumpAnim advances every 4th pass, speed forced 0 from step 9 = pass 32, ends after step 20 = 80 passes = 1.3 s); turn/accelerate/dash keys ignored for that time. |
| 2 | Collision resolution: the mask is 8 x 8 per tile (4x4 px blocks, any wall pixel marks the whole block), checked at the new x and y separately (:476-486). | Texel-exact: the colour of the floor texel under the hero at each sub-step (1/8 texel). OpenJazz walls are up to 3 px fatter. |
| 3 | Heading step per sub-step is not quantized; position in fixed point, one move per 16 ms step. | Whole-pass, 1/8-texel sub-steps (`Speed` of them), position 24-bit (tile in bits 16..23); no wrap guard at the map seam: one step across it reads the neighbouring row's cell (exactness.md). |

## 5 Timer, HUD, texts

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Clock in milliseconds: `endTime = seconds*1000`; at `ticks > endTime` the stage ends at once with the OW sound and white-out, no message (:536-541). | `TimeLeft` is decremented by the 70 Hz timer interrupt every **69 ticks = 0.9857 s** (`CLOCK.TimerInt`), so 120 "seconds" = 118.3 s real, 15 s = 14.8 s. At TimeLeft = 0: text "TIME UP" at (120,40), 30 passes later fade to black and the OW sound (slot 4), result 3 at LevelEndTimer > 60. The clock also runs during the opening spin and message. |
| 3 | HUD: gem icon `*` at x 0, current gems at 50/68, "/" 65, goal at 124 (goals > 99 show 3 digits); time `m:ss` at x 250.. (:600-613). Shows "0:00" for the whole last second. | Gem icon (`!`) + `nn/gg` at (0,0) (goal printed with 2 characters: a goal above 99 shows its first two digits); the displayed gem count follows `BonusGems` one step per pass; time `m:ss` at x 230, y 0. |
| 2 | No "GET n GEMS" message, no PAUSE / TIME UP / QUIT texts of its own (uses the common pause menu). | After the opening spin: "GET <goal> GEMS" at (80,20) for 180 passes then wiped by a shifting-rows effect (`WarpRows`, 40 passes); pause (P: "PAUSE" bounces up, any key resumes) and ESC "QUIT Y/N" (Y/Z ends with result 8) are accepted only after that (WarpCounter > 38, 3.7 s). Clock and subsecond are saved and restored around pause and quit. |

## 6 Opening spin, ending

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | No opening: controls active from the first step, heading starts at 256/1024 (east), palette not faded in. | `IntroSpin` 64 passes (1.07 s): heading starts at $180 and falls 4 per pass to **$80** (+X, the same start heading), the hero sprite turns through the eight view sprites (19, 21-26, 28), input ignored, fade in from black. |
| 3 | End: white-out 2000 ms (T_BONUS_END) both on win and loss; heading spins faster as `returnTime` nears (:797). Scene BONUS.0SC after a win. | End: `LevelEndTimer` runs 60 passes (1.0 s) with input ignored, TurnSpeed +1 per pass to 30 (3.5 turns/s), hero shown by view; win fades to white, exit/time/quit to black; music fades out (4 per pass); then a fade-out loop. |

## 7 Perspective, drawing distance, objects

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Every event sprite is drawn at **the same screen row** (`ITOF(canvasH >> 1)` = line 100), only scaled by `64/divisor` and moved sideways (:705-707): objects hover at eye level and grow when you approach, they do not sit on the floor and slide down the screen. | Objects stand on the floor at the projected ground spot: row = `112 + 2024 div (Z + 41)` (line 116 at the horizon, 190 at the hero), column = `160 + lat*50 / (Z div 4 + 20)`, accepted for -41 < Z <= 450 (`ProjectSprite`); drawn with 32 pre-scaled sizes (k/10, size from depth; stacked copies for Size). |
| 2 | Draw order: events in a 12 x 12 window in loop order flipped by half-plane of the heading (:686-690); the hero is drawn last, always on top. Correct only near the axes. | Depth-sorted (bubble sort far first, `Z + 100`); the hero is queued at depth 90 so objects nearer than Z < -10 are drawn in front of it; shadow of the hero (colour 3 OR) is drawn under it. OpenJazz has no hero shadow. |
| 2 | Floor: rows y = 1..(H/2-16) = 84 lines, `distance = 800/(92 - y)` px, forward offset `distance - 16`, width one `distance` per row (:657-678). Horizon 3.5 tiles ahead at 98 px. | 84 lines, `d = 66736 div (446 - 5r)`; forward offset at the horizon line r = 83 is **95 texels**, width 143 texels there (OpenJazz 114 px = 20 % narrower); at r = 70 23 vs 22, r = 80 60 vs 57 texels. So the two floor perspectives agree within about 10-15 %; the original widens a bit more. When jumping FloorDiv shrinks and the whole view lengthens (not in OpenJazz). Dynamic: floor drawn 80/160/320 samples per line by speed mode (`DrawMode`, F1 key): the start-up default is 80 samples of 4 px on a 386 (`Test8086 = 2`), 160 samples of 2 px otherwise (BonusLevel). OpenJazz is full resolution. |
| 3 | Sky: lines above the horizon gradient from colour 171 (line 95) down to 128, solid 128 above (:636-642). | Lines 0..52 colour 0 (black), line 53..95 colours $80..$AA (43 steps), then the 20-line panorama strip at lines 96..115. Palette-wise nearly identical (colour $80 is (1,0,0)). |
| 2 | Palette cycling: ranges 112, 192, 240 (16 colours), `F32` = 31 colours/s (:410-416). | Every pass (59.7/s, period 15 colours) the five ranges $70, $C0, $D0, $E0, $F0 rotate (`CyclePalette`), one place per pass. In HH94 the visible rings are $C0 (yellow), $E0 (green up/down) and $F0 (red/yellow). OpenJazz is half as fast, rotates 16 not 15, and has no $E0 ring (HH94 tile set has no $E0 pixel in the floor, but the palette entries are cycled in the original). |
| 2 | Hero sprite: 6-frame run from anim 0 at 75 ms/frame, always (walk, or anim set 0 even when slow); every other state (turn, jump, crash, idle, braking) shows sprite 0 unchanged (the file's anims 1..6 hold only sprite 0), so a hero who moves while a turn key or no key is held looks frozen. Placed at the bottom centre, rises z*80 px. | 46 hero sprites: run cycle 0..9 whose speed depends on `ForwardSpeed` (frame every 16 / 6 / 3 passes), jump 10..13 by vertical speed, braking 15..18, turn right 21 / left 28 when abs(TurnSpeed) > 3, rear view 19 standing, idle show after 200 idle passes 29..33, dash 34..37, bump 38..45, spin 19/21-26/28. Top left at column 124 px, line `JumpY + 94`. |
| 3 | Gem animation `anim->setFrame(ticks/75)`; offsets ignored by `drawScaled`. | 5 frames all sprite 47; the bob offsets are ignored too; frame advances once per event of that type in the window on odd passes. No visible difference. |

## 8 Sounds and music

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Plays only the event sound (gem/time = slot 3 GODLIKE, exit = slot 4 OW) and OW at time-up (:536). No jump, brake or pad sound; no bounce sound (the event's sound is 0 for bounce in the data). | Jump and pad launch: slot 1 JUMPA11; speed snap when braking: slot 2 STOP13HZ; gem/time: slot 3; exit and time-up: slot 4 OW (time-up 30 passes after the text). PC-speaker variants (+32) exist. Music `bonus.psm` plays throughout and fades out 4 volume units per pass at the end. |

## Confirmed equal (the important things OpenJazz gets right)
- Map file layout up to the trailer (marker, seconds, goal, start x/y), tile and event maps read row-major, start cell = file cell (StartTileX, StartTileY), start heading +X.
- Event kinds 1 time (+60), 2 gem, 7 exit, 8 bounce-back stay on the map; sound byte -> sound slot (index+1); music file.
- Win condition = gem goal (all three HH94 maps: 35 / 45 / 35), reward +1 life then BONUS.0SC; exit, time-up and quit give nothing and the level goes on.
- Time cap at about 599 s after a time pick-up, +60 per time event.
- Only colour group $C0 blocks (wall), at the same palette range, so track edges are walls.
- Panorama strip placement (lines 96..115), rate of 1024 px per turn, 84 floor lines, similar floor perspective within about 15 %.
- Order after a level: end scene, then bonus stage; the stage is entered only after taking the bonus gem.
- Jump duration (1.08 s vs 1.02 s) and pickup immunity window are close (34 vs 37 steps).

## Unsure
- Exact pickup box in map units for any heading and for a jump height other than the ground (hand derivation from TouchMin/Max, +-1 texel).
- The scroll direction of the panorama relative to turning (not read in `DrawSky`, which uses the heading only as an index).
- Whether OpenJazz hero y placement matches the original's line 94 + JumpY: the OpenJazz sprite heights were not measured.
- "Dash speed never decays while UP is held": read from the code, not run.
- Which of the 8-step `FloorDiv` camera effects (view widening by 23 %) is visible against OpenJazz at the top of a jump: computed from FloorDiv, not measured.

## Extras (deliberate OpenJazz additions)
- Widescreen / scaling: floor, sky and hero scaled by `canvasW / SW`; the 84-row floor is derived from canvas height.
- Multiplayer receive hooks (`receive`, `send`), per-player palette (not used), `DC_BONUS` debug cheat to start the stage.
- Time-based end spin / 2000 ms white-out with the generic overlay pause menu instead of the original P and ESC handling.
