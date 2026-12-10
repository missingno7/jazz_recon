# Player, main loop, timing and camera (Game PlayLevel, Clock, Panel)

Labels: PROVEN = read from the code/data flow of src/ (bytes match); STRONG = consistent code plus a second source;
HYPOTHESIS = reading not decided by the code. Names in `code font` are identifiers of src/.

## Units and coordinates (PROVEN)
- `PlayerX`, `ScrollX`, `PlayerY`, `ScrollY` are **pixels**; `PlayerCol = PlayerX shr 2`, `ScrollCol = ScrollX shr 2` are the
  same positions in **columns of 4 pixels** (one byte of a mode-X plane). Actors (`ActX`, `OrgX`), draw queue entries and
  `CellFree(col, y)` use columns; `StartX/StartY` and the tile map use tiles (32x32 pixels = 8 columns x 32 rows).
  `PlayerX and 3` is the plane shift of the sprite. World: 256x64 tiles (PlayerX <= $1FE0, PlayerY <= $7FF).
- The hero box is 8 columns (32 px) wide and 32 rows high; PlayerY is the top row. Tile mask: 8x8 cells of 4x4 pixels per
  tile (`BlockMask`); `CellFree` is true when the cell is not solid.
- Tile map word: low byte = tile, high byte bits 0..6 = event number (bit 7 kept when an event is used up).
  Event numbers $7A..$7F never start an actor: $7A one-way tile (hero may rise through it), $7E spikes.
- Energy in `PlayerEnergy`: 8 units per bar step, `MaxEnergy` $20/$18/$10 (Easy/Normal/Hard+Turbo); a hit costs 8;
  death needs energy < 0, so energy 0 still lives.

## Timing (PROVEN)
- `StartTimer($46)`: PIT channel 0 mode 3, divisor 1193180 div 70 = 17045: **70 Hz**. `TimerInt` counts `Ticks`,
  steps the music driver while `SongPlaying`, and chains the BIOS INT 8 when `Accum` (+1000 per tick) reaches
  `Period` = 65536000 div divisor = 3844: every 3.844 ticks, i.e. the BIOS 18.2 Hz.
- `SubSecond` counts 69..0 per tick; every time it reaches 0 `TimeLeft` drops by 1: one "second" is **69 ticks**
  (0.986 s). `TimeLimit` by difficulty: $258 / $1E0 / $168 / $F0 s (10, 8, 6, 4 min); the value in the level file is
  read but overwritten by PlayLevel (PROVEN: files hold 1297, -10192, ...). The panel clamps `TimeLeft` to $257 and shows
  `SubSecond div 7` as the tenth digit. At exactly 0 Hard and Turbo kill the hero ("TIME UP", countdown text under 60 s):
  one life; the clock is full again after the respawn. Easy and Normal: nothing happens at 0.
- The level loop is locked to the display: after drawing, it waits for the end of vertical retrace, loads the CRTC
  start address (`VisPageOfs`), waits for the next retrace and sets the pixel panning `(ScrollX and 3) * 2`. One pass =
  one refresh. The refresh is **59.7 Hz**, not the timer's 70: `SetModeX` programs 527 lines (exactness.md). Difficulty
  Turbo sets `UseUnchain`, hence 70.1 Hz whenever `SetUpVideoMode` sets the mode; on HH94's normal route the planet approaches
  set it last, so Turbo measured 59.7 Hz too.
  During the level the sound buffer is refilled once per pass (`PollMusic`); `SongPlaying` is True in menus, scenes, after a
  death until the respawn and from the level end on, when the interrupt refills it (too). The music's speed does not depend
  on it (sound.md).
- `GameTick` counts passes from 0 (Word, wraps); `GravityTick` is 1 when `GameTick and 3 = 0`; `FrameParity` toggles every
  pass (and once more when the page ring wraps, which affects play: exactness.md) and selects the display page (`VisPageOfs += $3ABC`). Things on a divider:
  every 4th pass `GameTick and 3 = 1`: demo macro byte or joystick sample; every 2nd: animation choice, status bar
  energy/score, gravity step; the hero's animation step (`PlayerFrame`: of any animation,
  not reset when it changes) advances when `GameTick mod FrameDivTab[|HeroSpeedX|]` = 0 (divider 5 at rest .. 1).
- `RandSeed := 0` at level start. The random stream, every consumer in order and the conditions under which a demo replays
  identically are in exactness.md.

## Pass order of PlayLevel (PROVEN)
1 respawn / warp timers (`RespawnTimer` 31 passes after death; `FlashTimer` = pending warp after a fade)
2 `WaterBase` eases to `WaterTarget` by 2 px
3 `CheckPlayerTiles` (flags below, wind) 4 input and speed changes (skipped while `KnockedBack` or dying)
5 idle timer 6 wind 7 x move 8 y speed and y move 9 `UpdateActors` (Actors; platforms set `PlatformDX/DY`)
10 hero animation (every 2nd pass or after a shot) 11 platform carry 12 shake, camera, `ScrollBy`, `GameTick` +1
13 `UpdateTileWindow` (spikes, new actors at the edge) 14 `UpdateHero` (queues sprites, death logic)
15 `HeroVsActors` 16 `UpdateShots`, `UpdateSparks`, `UpdateFx`, `UpdateStatus` 17 `RenderFrame` (drawing, but it also counts
`InvincibleTime` down, clears `ShieldOneHit` if `ShieldHits` > 0 and not invincible, and moves the bird and its trail), water line,
results screen 18 retrace wait and page flip, palette animation, fades, pause (`CheatInput`), slow motion.
Level ends when `LevelEndTimer` (set to $2D..$46 by the cause; counts once > 0) passes $40.

**Level start**: `PlayerX/Y` = start tile * 32 (may be in mid-air), `ScrollX` = `PlayerX`, `ScrollY` = `PlayerY` - $4E (not below 0), so the
hero starts at the left edge and the window slides left by `MaxSpeedX` per pass; `FrameParity` as it was, `FacingRight` True. (RUN)
**`UpdateHero`** stops after the walking step while `RespawnTimer` > 0, or `LevelEndTimer` > 0 with `LevelResult` = 0: `HurtTimer` and
the speed boost then stand still.

## Hero physics (PROVEN unless noted; px = pixels, per pass)
Checked by a model written from this page and the source: it follows the original over 23 000 passes of the four
HH94 levels (RUN). Water, wind, airboard, platforms and level end did not occur in them.
- Probe flags (`CheckPlayerTiles`, columns +3/+5 are the feet): `FeetFree` nothing at y+$1F and not on platform/bridge;
  `NoFloorNear` also free at +3 px below, `NoFloorFar` at +9; `HeadFree` at y; `LedgeLeft/Right` (no ground under that foot
  within 9 px: balance animation).
- x acceleration, by the phase of `GameTick` = t (all HH94 levels have `SlideMode` 1):

  | | `SlideMode` 0 | `SlideMode` 1 | water (y > `WaterLevel`) |
  |---|---|---|---|
  | pressed, speed 0 | +-1 at once | same | same |
  | pressed along the motion | t and 7 = 0 | t and 7 = 0 | t and 15 = 0 |
  | pressed against it (brake) | t and 1 = 0 | t and 3 = 0 | t and 15 = 0 |
  | direction not pressed (decay) | t and 3 = 0 | t and 7 = 0 | t and 1 = 0 |

  The code does left first (press, else decay of a leftward speed), then right. A reversal therefore brakes **and** decays: 3 per 4 passes
  (`SlideMode` 1: 3 per 8). Reversing to the right the decay comes first, so speed -1 can become +1 in one pass; to the left there is
  always a pass at 0.
  Speed boost: +-1 when `FrameParity` = 1 replaces the phases of a pressed direction.
  Limits: 6 (2 in water); boost or wind `MaxSpeedX` 8/10/12 (4 in water); 5 uphill.
- x move (v = |speed| after the limit; columns as in `CellFree`):
  1. wall test at the position **before** the move, column +0 going left, +8 (just outside the box) going right, rows y+6
     and y+$12: both solid = speed 0, no move (never a partial move up to the wall); else x moves by v at once;
  2. uphill: foot column +0 (left) / +7 (right) at y+$1E solid: y - v at once (45-degree slopes), and without boost a v
     above 5 becomes 5 from the next pass on (on the airboard only if the cell v+1 above the hero is free there);
  3. else downhill, only while `PlayerVy` >= 0 and `FlyMode` = 0: if column +4 (left) / +3 (right) is solid at y+$20+v,
     y + 1 up to v times while column +3 (left) / +4 (right) is free at y+$20.
- `PlayerVy` is the upward impulse (jump, spring, knockback), `HeroSpeedY` the speed really used. While `PlayerVy` < 0 it
  gets the gravity +1 (in the phase of `LastJumpFrame`, so already in the pass of the jump) and `HeroSpeedY` := `PlayerVy`;
  otherwise `HeroSpeedY` itself gets the +1. The caps below apply to `HeroSpeedY` only. The floor clears only `HeroSpeedY`.
  A ceiling reached **inside** the move also clears only `HeroSpeedY`: `PlayerVy` stays negative until step 3 of the next
  pass finds `HeadFree` False. Step 8 uses the flags of step 3, taken before input, wind and x move. So a standing
  hero gets `HeroSpeedY` 1 on every gravity pass and step 8 sets it to 0 again (`FeetFree` False); that ends `KnockedBack`.
- Jump (key/pad when `HeroSpeedY >= 0`, above water, `HeadFree`, not `NoFloorNear`: the floor may be up to 3 px away):
  `PlayerVy := JumpPower` (-11 in all four level files) `- |HeroSpeedX| div 2` (`- 2` boosted); `PlayerVy` +1 every 2nd pass
  (every 4th in water); rising speed is capped at -5 in a jump, -12 otherwise (springs); the loops move |speed|+1 px per pass
  and stop when **both** probes (+3 and +6; at y-1 rising, y+$20 falling) are solid. `FeetFree`/`HeadFree`, which start the
  move, use +3/+5 and need both free. Inside a one-way tile the rise is exactly |speed| px without any test. Releasing the key early adds +1 per pass. Measured: 100 px rise standing (20 passes up, 41 in
  the air), 136 px at speed 6 (26 passes up); a held key jumps again on landing. Fall: speed +1 every 2nd pass, cap 5 (8 boosted/wind), |speed|+1 px per pass. Water: no
  gravity; `HeroSpeedY := FrameParity` (+1 holding down; boosted 2 * `FrameParity`), so the hero sinks 2 px every second
  pass, holding down 2 and 3 px alternately; a stroke below 10 px depth gives `JumpPower div 3`.
- Airboard (`FlyMode = $457`): up/down set speed -+2 (4 boosted), no gravity; costume pickup 23 sets `FlyMode := $8AE`
  (no gravity either, board never drawn; HYPOTHESIS: a costume that flies).
- Wind (`InWind`): belts (Modifier $1C, standing), float zones (Modifier $20), tubes (IntelType $25/$26) from the cell
  at the hero's centre: `WindX := Facing`, `WindY := -Par16` if Par17 = 1, else `+Par16`, `WindSnap := Par18` (non-zero:
  speed set outright; else the speed approaches the wind by 1 per pass; with opposing input it instead grows by 1 in the wind's
  direction every 8th pass, uncapped, which the hero's own +1 cancels: he walks against it at 1 px per pass, RUN). Leaving an upward wind sets `HeroSpeedY := WindY * 4`. Vertical tubes with Facing 0 (in no
  level) centre the hero on the 32 px column.
- Hurt (`HurtHero`, ShotFx): ignored while dying, respawning, `InvincibleTime`, `HeroHurt` or ending. Knockback sets
  `HeroSpeedX` +-4 and `PlayerVy` -5 with controls off until `HurtTimer` ($79 passes) < $3C or landing; `InvincibleTime` = 120.
  A hit is absorbed by the bird (it leaves), else by the one-hit shield, else by `ShieldHits`, else costs energy; only
  `ShieldHits` >= 1 prevents the knockback (even when another absorber takes the hit).
- Death: `UpdateHero` re-arms `DeathTimer` to 120 on every dying pass until the HeroDie animation, one frame per 8 passes
  (`GameTick and 7 = 0`), has shown all its frames; so dying lasts about 8 x its `Count` passes (measured: 80 in world 50), counted from the end of a
  knockback. Neither 120 nor the 60 set below y $7E0 is a duration. A dying pass sets both speeds to 0 and `PlayerVy` to 4; the
  hero sinks while `FeetFree`: 1 px per pass (`UpdateHero`), 2 more on gravity passes. y > $7FF ends it at once. Then
  `LivesLeft - 1`; below 0 the game ends, else `LoadLevelMap` reloads the level (items, kills, ammo, weapon, costume, bird, shield, fast fire, boost are
  lost; `JumpPower := SavedJumpPower`), a 31-pass fade (black; red when `DeathFadeKind` = 1), then respawn at the checkpoint
  with 120 passes invincible. RUN (LEVEL1.016, tiles 70-75): movement also runs during the 31 passes, so after a fall out of the map
  (y left at $7FF) in a column whose tile row 0 is free, `DeathTimer` is armed again and a **second life** is lost; where row 0 is solid (tiles 53-58) he stops at y $7E0 and loses one. Probably
  never in HH94: a search over the collision masks found no way out of the map in any of its four levels (STRONG).
- Platforms (Modifier 6): first one under the feet wins; the hero is set to its top and carried by `PlatformDX/DY` one
  px at a time with wall tests; a rising platform against a ceiling pushes the hero down 13 px and sideways.
- Idle: `IdleTimer` counts passes; at `IdleLimit` (375, level header) the bored animation starts for 513 passes, then repeats.
  `IdleTimer` is also used as a temporary in weapon switching (quirk).

## Weapons and pickups (PROVEN)
- Fire key or pad: one shot per press; with `FastFire` repeats every `FireInterval` + 1 passes (15, each fast-fire pickup -1
  to 6). Shot type `Weapon` (4 -> `Weapon4Shot`), ammo -1 except the blaster; slot 5 (TNT) detonates all actors then drops to
  the best other weapon; slot 6 does nothing. Shots leave from the hot spot of the shoot/crouch animation. Number keys 1..5
  select slots 0,1,2,3,5 (kept only if ammo exists), weapon key cycles to the next slot with ammo.
- Pickups: `CollectPickup` by Modifier (kb terms domain `modifier`, IMPL rows list every effect). The bird (Modifier 34,
  `BirdState`) follows the hero's 32-entry position history, is drawn bobbing and fires shot type
  `BirdShotKind` every >16 passes while `EnemyInRange`; a lost bird flying off (`BirdState` < 0) still does.
  The orbiting spheres are the shields (`ShieldHits` 1..4, `ShieldOneHit`).

## Input (PROVEN)
Keyboard `Keys[scan]` every pass (1 from every make code of INT 9, typematic repeats included, 0 from the break code; the
reader clears the one-shot keys weapon, number keys, P, T, Esc, F5, F6, so a held one repeats; fire has `FireHeld`, jump none); defaults up/down/left/right arrows, Space fire, Ctrl weapon, Alt jump (`KeyCfg`). Joystick buttons (port $201 bits 4..6): fire, jump, next weapon; up + fire also selects the weapon unless `GravisPad`.
Demo/record
macro: one byte per 4th pass (14.9 per s, at most 1024 = 69 s): bits 0-1 x+1, 2-3 y+1, 4 fire, 5 weapon, 6 jump, 7 end. During
playback the keyboard is not read: any key ends the demo (`MacroKeyInt`). Keys: Esc menu, P pause + cheat entry (Backspace, then a word), T slow motion, F5/L load,
F6/S save, Backspace+F2 screenshot (Snapshot writes an LBM), F12 clear keys.

## Camera (PROVEN)
Horizontal (not smoothed): target `ScrollX + $92`; request = distance +- shake, capped at `MaxSpeedX` per pass, hero's own speed when
centred. Vertical: dead zone 2 px at `ScrollY + $4E..$50 - LookOffset`, capped at `MaxSpeedY` (7/8/8); **inside
the zone the request is `HeroSpeedY`** (+ shake), not 0; above it with `PlayerY` < 0 it stays what `ScrollBy` left over. Then smoothed:
request := (request div 2 + request + previous smoothed request) div 2, so a constant request settles at 1.5 times
itself. `LookOffset`: after 60 passes of crouching (+) or standing up-pressed (-) it moves 2 px per pass
to +60 / -74. `ShakeFrames` (TNT, boss): every 4th pass a random +-10 px, fading 1 px per pass. `CamMode`: 0 play, 1 glides to a target
(end of level), 2 the results tally runs (enemy shots frozen, `HeroVsActors` not run), 3 the tally is finished (fade-out, `LevelEndTimer` $28). `LevelKind` >= 3 (boss levels, see world.md)
moves the zone down by $1E/$32; value 1 draws the sky orb (`SkyOrbBlock`). `ScrollBy` moves 1 px at a time, bounded to ScrollY <= $759, ScrollCol <= $7AB; the video ring is 179
rows x 84 bytes (`PageBaseOfs` $AD4..$4590, wrap $3ABC); each new column/row calls `OnScroll*` of the level theme.

## Status panel (Panel), random numbers
The panel is the first 33 rows of video memory, shown under the split line; counters are digit glyphs (2 bytes x 7 rows) copied by
latch from a glyph strip, and only digits that changed are redrawn. Clock (tenths `SubSecond div 7`), lives, score (+50 every
2nd pass up, -10 every pass down; 1 when close), ammo (+-2 per pass; the blaster shows the infinity sign), world and level,
energy bar, weapon picture. Spaces print as glyph 0 (leading zeros).
- Energy bar: 64 x 7 pixels, one step per 8 energy units, not proportional: band -> (colour, length). Easy (full $20): $18/63,
  $11/50, $50/37, $20/20, then blinking $20..$2F/10; Normal (full $18): 63, 47, 31, blinking 15; Hard (full $10): 63, 42, blinking 21.
  `EnergyShown` follows the length by 1 pixel per call, every 2nd pass; below 0 the bar is empty. PROVEN. Quirk: the first
  byte of the bar always shows 4 pixels (plane mask starts as $1F).
- Weapon picture (64 x 26, from `WeaponIconBank`, 2 KB per weapon slot): a changed weapon slides the new picture in from the top,
  one row per pass (`WeaponIconRows` 0..26, `LoadWeaponIconRows`). When the weapon key finds no other weapon with ammo
  (`WeaponIconRows` = -1) the picture dissolves into XOR noise for 14 passes (`SparkleFill`) and is redrawn. PROVEN.
- `Random` users: bubbles of the water planet ($21), random start frame of each spawned event, jump spin choice
  (`Random(10) < 3` spin, else tuck at speed >= 4), shake, weapon picture sparkle, cheat HOCUS.

## Messages and results (Game)
- Messages (`QueueOverlayMessages`): 'DEMO' while a demo plays; else `MsgText` at `MsgRow` = y position in pixels: GET READY at the
  start (y 83, timer 30), TIME UP, or the countdown seconds on Hard under 60 s (y 10, timer $FF = stays). A timer counts down by
  `FrameParity` (30 = about 60 passes), then goes negative and the text rises faster and faster out of the window. 'PAUSE' (y 30)
  only when no message is shown. PROVEN.
- Results (`CamMode` 2, `UpdateResultTally`): every 3rd pass time bonus and perfect bonus count down into the score (10 per step above
  50, then 1) and the enemy and item percentages rise by 5; each step plays the tally sound. When nothing changes any more and
  `TallyTicks` > 180 the screen fades out (`CamMode` 3, `LevelEndTimer` $28, `LevelResult` 2, or 9 after a bonus warp). Fire after
  `TallyTicks` > 140 completes the count at once. The labels and, in `CamMode` 3, the final numbers are drawn straight onto the page
  after the frame (`DrawResultsScreen`); the counting numbers are queued text. PROVEN.
- Time bonus: `TimeLeft` is not limited below by the clock; on Easy and Normal after 60 s of overtime `TimeBonus` is negative
  (tally shows it, nothing is paid). Secret exit ($29 pickup): no tally, level result 5. Bonus gem: only `BonusWarp`, the
  tally then ends with result 9.
- After loading a saved game with F5/L the screen is blacked out by `PixelDissolve` (65536 pseudo-random pixels) behind a fade.

## Open (would matter to a reimplementation)
Weapon slot 6; the double death after a fall (above). Settled from the data files: `SlideMode` is only ever 0 or 1 (1 in HH94
and world 10); no shipped level places Modifier $17, so `FlyMode $8AE` is unreachable. Ranked list of open points: exactness.md, section 6.
