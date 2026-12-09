# Player, main loop, timing and camera (U5 PlayLevel, U1C, U4C)

Labels: PROVEN = read from the code/data flow of src/ (bytes match); STRONG = consistent code plus a second source;
HYPOTHESIS = reading not decided by the code. Names in `code font` are identifiers of src/ (a few are renamed by
`renames.csv` of this delivery, old names given in brackets).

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
  `SubSecond div 7` as the tenth digit. Only Hard and Turbo end the game at 0 ("TIME UP", countdown text under 60 s).
- The level loop is locked to the display: after drawing, it waits for the end of vertical retrace, loads the CRTC
  start address (`VisPageOfs`), waits for the next retrace and sets the pixel panning `(ScrollX and 3) * 2`. One pass =
  one refresh (70 Hz in the 320x200 modes; HYPOTHESIS that the mode is 70 Hz, the timer value says so).
  During the level the music driver is stepped once per pass (`DrvFn04`); `SongPlaying` is only True in menus,
  pause and loads, when the interrupt steps it instead.
- `GameTick` counts passes from 0 (Word, wraps); `GravityTick` is 1 when `GameTick and 3 = 0`; `FrameParity` toggles every
  pass (and once more when the page ring wraps) and selects the display page (`VisPageOfs += $3ABC`). Things on a divider:
  every 4th pass `GameTick and 3 = 1`: demo macro byte or joystick sample; every 2nd: animation choice, status bar
  energy/score, gravity step; walking animation advances every `FrameDivTab[|HeroSpeedX|]` = 5..1 ticks.
- `RandSeed := 0` at level start: a demo replays identically (all `Random` calls are deterministic given the inputs).

## Pass order of PlayLevel (PROVEN)
1 respawn / warp timers (`RespawnTimer` 31 passes after death; `CheatFadeTimer` = pending warp after a fade)
2 `WaterBase` eases to `WaterTarget` by 2 px
3 `CheckPlayerTiles` (flags below, wind) 4 input and speed changes (skipped while `KnockedBack` or dying)
5 idle timer 6 wind 7 x move 8 y speed and y move 9 `UpdateActors` (U8; platforms set `PlatformDX/DY`)
10 hero animation (every 2nd pass or after a shot) 11 platform carry 12 shake, camera, `ScrollBy`, `GameTick` +1
13 `UpdateTileWindow` (spikes, new actors at the edge) 14 `UpdateHero` (queues sprites, death logic)
15 `HeroVsActors` 16 `UpdateShots`, `UpdateSparks`, `UpdateFx`, `UpdateStatus` 17 `RenderFrame`, water line,
results screen 18 retrace wait and page flip, palette animation, fades, pause (`CheatInput`), slow motion.
Level ends when `LevelEndTimer` (set to $2D..$46 by the cause; counts once > 0) passes $40.

## Hero physics (PROVEN unless noted; px = pixels, per pass)
- Probe flags (`CheckPlayerTiles`, columns +3/+5 are the feet): `FeetFree` nothing at y+$1F and not on platform/bridge;
  `NoFloorNear` also free at +3 px below, `NoFloorFar` at +9; `HeadFree` at y; `LedgeLeft/Right` (no ground under that foot
  within 9 px: balance animation).
- x acceleration: first step +-1 at once, then +-1 each 8th pass; reversing brakes 1 per 2 passes; no input: speed decays 1 per
  4 passes (`SlideMode` 1: per 8, accel per 8/4); water (y > `WaterLevel`): accel per 16, decay per 2. Speed boost: +-1 each 2nd
  pass. Limits: 6 (2 in water); boost or wind `MaxSpeedX` 8/10/12 (4 in water); on slopes 5.
- x move: probes at column +0/+8, y+6 and y+$12; blocked only when both are solid. After the move a solid foot probe
  (y+$1E) lifts the hero by |speed| (45-degree slopes); when walking down it drops up to |speed| px to keep the floor.
- Jump (key/pad when `HeroSpeedY >= 0`, above water, `HeadFree`, not `NoFloorNear`: the floor may be up to 3 px away):
  `PlayerVy := JumpPower` (-11 in all four level files) `- |HeroSpeedX| div 2` (`- 2` boosted); `PlayerVy` +1 every 2nd pass
  (every 4th in water); rising speed is capped at -5 in a jump; the loops move |speed|+1 px per pass and stop at the
  first blocked pixel. Releasing the key early adds +1 per pass. Hand simulation (not measured): about 100 px rise
  standing, about 136 px at speed 6. Fall: speed +1 every 2nd pass, cap 5 (8 boosted/wind), |speed|+1 px per pass. Water: no
  gravity, sinks 1 px per 2 passes (+1 holding down); a stroke below 10 px depth gives `JumpPower div 3`.
- Airboard (`FlyMode = $457`): up/down set speed -+2 (4 boosted), no gravity; costume pickup 23 sets `FlyMode := $8AE`
  (no gravity either, board never drawn; HYPOTHESIS: a costume that flies).
- Wind (`InWind`): belts (Modifier $1C, standing), float zones (Modifier $20), tubes (IntelType $25/$26) from the cell
  at the hero's centre: `WindX := Facing`, `WindY := +-Par16`, `WindSnap := Par18` (non-zero: speed set outright, else the
  speed approaches the wind by 1; opposing input slows it). Vertical tubes centre the hero on the 32 px column.
- Hurt (`HurtHero`, U9): ignored while dying, respawning, `InvincibleTime`, `HeroHurt` or ending. Knockback sets
  `HeroSpeedX` +-4 and `PlayerVy` -5 with controls off until `HurtTimer` ($79 passes) < $3C or landing; `InvincibleTime` = 120.
  A bird (below), one-hit shield or `ShieldHits` absorb it before energy.
- Death: `DeathTimer` 120 passes (the hero falls; below y $7E0 it starts at 60); then `LivesLeft - 1`; below 0 the game
  ends, else `LoadLevelMap` reloads the level (items, kills, ammo, weapon, costume, bird, shield, fast fire, boost are
  lost; `JumpPower := SavedJumpPower`), 31 black passes, then respawn at the checkpoint with 120 passes invincible.
- Platforms (Modifier 6): first one under the feet wins; the hero is set to its top and carried by `PlatformDX/DY` one
  px at a time with wall tests; a rising platform against a ceiling pushes the hero down 13 px and sideways.
- Idle: `IdleTimer` counts passes; at `IdleLimit` (375, level header) the bored animation starts for 512 passes, then repeats.
  `IdleTimer` is also used as a temporary in weapon switching (quirk).

## Weapons and pickups (PROVEN)
- Fire key or pad: one shot per press; with `FastFire` repeats every `FireInterval` passes (15, each fast-fire pickup -1
  to 6). Shot type `Weapon` (4 -> `Weapon4Shot`), ammo -1 except the blaster; slot 5 (TNT) detonates all actors then drops to
  the best other weapon; slot 6 does nothing. Shots leave from the hot spot of the shoot/crouch animation. Number keys 1..5
  select slots 0,1,2,3,5 (kept only if ammo exists), weapon key cycles to the next slot with ammo.
- Pickups: `CollectPickup` by Modifier (kb terms domain `modifier`, IMPL rows list every effect). The bird (Modifier 34,
  `OrbitShield` [`BirdState`]) follows the hero's 32-entry position history, is drawn bobbing and fires shot type
  `ExtraShotKind` every >16 passes while `EnemyInRange`. The orbiting spheres are the shields (`ShieldHits` 1..4, `ShieldOneHit`).

## Input (PROVEN)
Keyboard `Keys[scan]` every pass; defaults up/down/left/right arrows, Space fire, Ctrl weapon, Alt jump (`KeyCfg`). Demo/record
macro: one byte per 4th pass (17.5 per s, max $3FF = 58 s): bits 0-1 x+1, 2-3 y+1, 4 fire, 5 weapon, 6 jump, 7 end. The
keyboard stays active during playback. Keys: Esc menu, P pause + cheat entry (Backspace, then a word), T slow motion, F5/L load,
F6/S save, Backspace+F2 screenshot (U1B writes an LBM), F12 clear keys.

## Camera (PROVEN)
Horizontal: target `ScrollX + $92`; request = distance +- shake, capped at `MaxSpeedX` per pass, hero's own speed when
centred. Vertical: dead zone 2 px at `ScrollY + $4E..$50 - LookOffset`, capped at `MaxSpeedY` (7/8/8), then averaged with the
last two requests. `LookOffset`: after 60 passes of crouching (+) or standing up-pressed (-) it moves 2 px per pass
to +60 / -74. `ShakeFrames` (TNT, boss): every 4th pass a random +-10 px, fading 1 px per pass. `CamMode` 1 glides to a target
(end of level), 2 shows the results. Level `B_E429` [`SkyOrbFlag`] >= 3 moves the zone down by $1E/$32 (HYPOTHESIS: boss levels); value 1 draws the
sky orb sprite `B_E42A` (PROVEN: only LEVEL0.052 has 1, with sprite 126). `ScrollBy` moves 1 px at a time, bounded to ScrollY <= $759, ScrollCol <= $7AB; the video ring is 179
rows x 84 bytes (`PageBaseOfs` $AD4..$4590, wrap $3ABC); each new column/row calls `OnScroll*` of the level theme.

## Status panel (U4C), random numbers
Clock, lives, score (+50 or -10 per pass), ammo (+-2 per pass), icon sparkle, energy bar in steps (Easy lengths
63/50/37/20/10 px, Normal 63/47/31/15, Hard 63/42/21; blinks under 8). Spaces print as glyph 0 (leading zeros).
`Random` users: bubbles of the water planet ($21), random start frame of each spawned event, jump spin choice
(`Random(10) < 3` spin, else tuck at speed >= 4), shake, portrait sparkle, cheat HOCUS.

## Open (would matter to a reimplementation)
Meaning of `B_E429` values >= 3, `SlideMode` values other than 1, `FlyMode $8AE`, weapon slot 6, the 4th-pass sampling
against 70 Hz timing and whether the screen mode is 70 Hz (needs one run; see notes.md experiments).
