# Exactness: time, arithmetic, randomness, state, replay

What a reimplementation must reproduce to stay in step with the DOS game. Labels: PROVEN (code, or a probe compiled with the pinned
BPC), RUN (also seen in the running original: traces, and a model that follows them over 23 000 passes), STRONG, HYPOTHESIS. Unlabelled = PROVEN.
"Pass" = one turn of the PlayLevel loop. Routines are named, see `src/`; what the source states plainly is not repeated.

## 1 Time

| Clock | Rate | Counted by | Drives |
|---|---|---|---|
| display refresh | **59.7 Hz**, not 70 (RUN: 59.64 passes per 70 timer ticks) | nothing | one pass = the next whole refresh after the work is done |
| pass | one per refresh | `GameTick` (from 0), `FrameParity`, all `...Timer` variables | everything in play, animations, fades, refilling of the sound buffer (`PollMusic`; it does not set the music's speed) |
| PIT interrupt | 1193180 / 17045 = 70.0 Hz | `Ticks`, `SubSecond` | `TimeLeft`: one "second" = **69 ticks** (0.986 s, about 58.8 passes); menus, planet approach |
| BIOS 18.2 Hz | every 3.844 ticks | `ChainCount` | scene page time-outs |

Why 59.7: `SetModeX` (VMode) programs 527 lines (CRTC 6 = $0D, 7 = $3E) and keeps mode 13h's 25.175 MHz / 800 dots. The switch `/VGA`
(`ProgramModeXAlt`) keeps 449 lines: 70.09 Hz (RUN: 70.0). On Turbo `UnchainMode13` also gives 70 Hz, but only when the mode is set
by `SetUpVideoMode`; the planet approach always ends in `SetModeX`. So Turbo starts a planet at 59.7 Hz and goes to 70 Hz after the
next scene screen (RUN: 59.7 in 50/0 and 51/0 and in both levels of world 0, which have no scene between; 70.1 in a level without approach). A loaded save does not set it, and a Hard game after a Turbo one resets it. **For game logic only passes matter; 59.7 Hz is the authentic speed.**

- A pass that misses a refresh costs a whole refresh: nothing is skipped or caught up. Play slows down; `TimeLeft` and the music do not (the music only if the gap exceeds the sound buffer, 23 to 100 ms).
  If drawing ends inside the retrace the rest of that retrace plus a full refresh is waited. SlowMotion (T) adds one refresh.
- Real time enters play only through `TimeLeft` (Hard and Turbo end at 0; time bonus) and `itRoller` (`Ticks and $7F = 0` slows it down; no
  level file we hold contains one). Pause, menus and cheat entry put `TimeLeft` / `SubSecond` back.
- Menus run on `SubSecond` changes: the 701 idle loops before the attract cycle last **10.0 s** (more if a loop draws for over a tick).

**Two halves of a pass.** With `GameTick` = n, parity p:

| Half | Sees | Work |
|---|---|---|
| 1 | n, p, `GravityTick` = (n and 3 = 0) | respawn timers, water, tile probes, input, hero physics, `UpdateActors`, hero animation, platform carry, shake, camera request |
| switch | | p := 1 - p; `ScrollBy` (may flip p again); n := n + 1; `GravityTick`; `LevelEndTimer` + 1 if > 0 |
| 2 | n + 1, new p | `UpdateTileWindow`, `UpdateHero`, `HeroVsActors`, `UpdateShots`, `UpdateSparks`, `UpdateFx`, `UpdateStatus`, `RenderFrame` |

So a shot's `FrameParity` test is the opposite of an actor's in the same pass.

| Sampled / stepped | When |
|---|---|
| keyboard | every pass, half 1 |
| macro byte or joystick | half 1 when n and 3 = 1 (first in pass 1), only if not `KnockedBack` and `DeathTimer` = 0 - **no macro byte is used up meanwhile** |
| jump gravity (`PlayerVy` + 1) | n and 1 = `LastJumpFrame` and 1 (under water: and 3): its phase is set by the last jump, not by n |
| `GravityTick` users (speed decay, effects' gravity) | half 1: n and 3 = 0; half 2: (n + 1) and 3 = 0 |
| walking animation | n mod `FrameDivTab[speed]` = 0 |
| bonus stage | `GameTick` starts at 2; sample at n and 3 = 0; none during the opening spin; `FrameParity` = n and 1 always |

**`FrameParity` is not `GameTick and 1`.** It flips a second time (two passes in a row with equal parity) whenever the video ring wraps,
and that changes play. The ring state P (`PageBaseOfs`) must therefore be simulated even by a renderer that has no ring (RUN: predicts
all 508 extra flips of nine traces of the four HH94 levels, deaths included):
- `StartLevel`: P = $AD4. Respawn and warp move the scroll position without touching P.
- `ScrollBy`, pixel by pixel, rows first: row down P + 84, above $4590 P - $3ABC and wrap = 1; row up P - 84, below $AD4
  P + $3ABC and wrap = 2. Then each step of `ScrollX shr 2`: P +- 1 with the same limits; a wrap here sets wrap if it was 0, **clears it
  if it was set**. Both limits are inside the range (hysteresis), so P cannot be computed from the scroll position.
- wrap <> 0 at the end: parity flips again. About one flip per 179 rows of vertical travel; at a ring end a small bob repeats it.
- Parity is not reset per level (1 at program start; the bonus stage overwrites it): its relation to `GameTick` in a new level is history.

Play that reads it: speed-boost acceleration; sinking under water; hero animation choice (hence hit box, muzzle position); bridge planks
rising; falling of `itWalker`, `itHeroWalker`, `itSinker`, `itDropPlatform`, `itSpikeMine`; `itBouncer` (vertical speed and x step 1 or 2);
`itBubbleSource` firing; boss death; shots of class bit 6 (Vy + 1). Presentation: effects, sparks, score and energy display, palette.

## 2 Arithmetic

All units are `{$Q-,R-}`: no overflow or range checks.

| Rule (probe) | Not like C |
|---|---|
| `and shl shr div mod` bind tighter than `+ -` and all comparisons; unary minus tightest | `X + Foot shr 1` = X + (Foot >> 1); `GameTick and 3 = 0` is a test; `13 and 3 - 1` = 0; `-DX and 3` = (-DX) & 3 |
| `div` / `mod` truncate toward 0, sign of the dividend | as C99: -7 div 4 = -1, -7 mod 4 = -3 |
| `shr` on a negative Integer or Longint is **logical** in 16 / 32 bits | -7 shr 2 = 16382; `asm sar` is arithmetic (-2) |
| Integer op Integer is **16-bit** even when stored in a Longint | 300 * 300 = 24464; cast one side to `int16_t` results |
| Word op constant, Word op Word: unsigned 16-bit; `Abs` of it does nothing | 100 - $78 = 65516, never < 0 |
| Word mixed with Integer (op or comparison) | computed as Longint, so -1 < 5 holds (C would convert to unsigned) |
| ShortInt / Byte fields wrap in 8 bits on store, widen before arithmetic | 120 + 20 = -116; a Byte at 0 steps to 255 |
| `Boolean` `and` / `or` short-circuit; actual parameters left to right | matters for `Random` order |
| division by zero | run-time error 200, the game ends |

`SinTab[i]` = Round(32767 * sin(2 pi i / 1024)), all 1024 entries (checked). `SinMul(R, A)` = (int16(2R) * SinTab[A and $3FF]) asr 16: rounds
**down**, so the result never reaches +R (R - 1 at best) but does reach -R. `CosMul` uses A + $FF, not + $100. No Real arithmetic
in play; the only use is the title-screen plasma (`DrawTitleFx`).

| Place | What a plain port gets wrong |
|---|---|
| ShotFx `CellFree` (all probes) | x and y are taken `and $7FF`: a probe above row 0 or left of column 0 reads the opposite edge (`PlayerY` may be -1) |
| ShotFx `FireShot`, pattern 4 | `Dir := $80 and Dir`: a spawned actor's `Facing` is 0 or -128, so later tests `Facing = -1` fail; `Dir >= 0` always holds (pan) |
| ShotFx `ShotAim`, `FireShot` | 16-bit products `HeroDy * VelX`; an aimed entry with VelY 0 divides by zero |
| Actors `MoveGlider`, `MovePendulum`, chains | rest `3 - (-DX and 3)` and quotient `(DX - 4) div 4` do not match: 1 px hitch at the centre |
| Actors `MoveDashBoss`, `MoveDevanBird` | 16-bit products before `div`; `OrgX` / `OrgY` are Word: `OrgY shr 2`, `OrgY div 3` unsigned |
| Actors `MoveOwlBoss`, `MoveBigBoss` | `OrgY - $64`, `OrgX - $10` are unsigned: a boss placed in the first 3 rows / columns would misbehave |
| Actors `StartLevelEnd` | `EnemiesKilled * 100` wraps from 656 kills, `ItemsCollected * 100` from 328 items (largest level: 291, so never seen) |
| Actors, ShotFx hit points | ShortInt; boss bonus + 40 on a template above 87 would become negative = dead |
| Actors, ShotFx animation frames | `AnimFrame mod Count`: an animation without frames is a division by zero; `AnimFrame` starts at 0..30, not below Count |
| Game `PlayLevel` camera | `ScrollReqY div 2` averaging truncates toward 0: up and down differ from a floor |
| Game `PlayLevel` jump | `Abs(HeroSpeedX) shr 1`, but `PlayerVy div 3` (swimming stroke: -11 div 3 = -3) |
| Game `CheckPlayerTiles` | event $7F reads `EventDefs[127]` = the first bytes of `ActorUsed`: no effect (31 such tiles in LEVEL3.020) |
| Bonus `MovePlayer` | TX / TY are Word, no wrap to 256: one step over the map seam reads the cell of the neighbouring row |
| Bonus `ProjectSprite` | `RelX * CA - RelY * CB` is 16-bit: objects over about 425 quarter texels away wrap and may flash at the screen edge |
| Bonus floor, Menus plasma | `idiv` / `div` of sine values truncate toward 0: symmetric about 0, unlike `SinMul` |

## 3 Randomness

Borland System unit (bytes at 10:1941 and 10:199E, and probe): `RandSeed := RandSeed * $08088405 + 1` (mod 2^32), then
`Random(n)` = (RandSeed * n) shr 32 (unsigned, 64-bit product). `Random(0)` = 0 and still steps. From seed 0:

| step | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
|---|---|---|---|---|---|---|---|---|
| RandSeed | 00000001 | 08088406 | DC6DAC1F | 33DC589C | 45DE2B0D | ABF18B42 | 5195C04B | 296B6D78 |
| Random(31) | 0 | 0 | 26 | 6 | 8 | 20 | 9 | 5 |

**Set** to 0 by `PlayLevel`, *after* the first `InitTileWindow`: the starting animation steps of the actors near the start come from the stream
before the level, i.e. from the menu. **They matter**: the step decides the size of an actor's contact box (RUN: a model of
50/0 needs the menu's seed; with seed 0 its first hit, pass 68, comes out differently). Not reset by death or the bonus stage.
`WriteSaveFile` calls `Randomize`: **saving in a level (F6) reseeds play from the clock**.
`ReadSaveFile` loads the file's seed (the level ends anyway).

Consumers in one pass, in order (W, H = size of the actor's sprite):

| # | Where | Calls |
|---|---|---|
| 1 | respawn / warp: `InitTileWindow` | Random(31) per actor started, columns left to right, rows top to bottom; none for kinds $15, $1C |
| 2 | ground jump | Random(10) if not speed-boosted and abs(`HeroSpeedX`) >= 4 |
| 3 | bird's, then hero's `FireShot` | patterns 2 and 3: per shot Random(4), Random(abs VelY[0]). TNT: see 9 for every actor it kills |
| 4 | `UpdateActors`, slots 0..47 | in slot order: enemy `FireShot` as 3; `MoveDevonShip` per broken tile and `MoveOwlEgg` 6 times: (5), ($14), (4), ($10); `MoveBigBoss` ($14) while shaking; `MoveOwlEgg` (10), `MoveOwlBoss` / `MoveSlamBoss` ($14) while shaking; `MoveDevanBoss` (4) if `Par18` = 0 and n and $3F = 0; `MoveDevanBird` start ($64), ($40); `MoveSubmarineBoss` start 32 x ($50), ($C); `MoveSpikeMine` ($A) per pass while falling; `itStoneRain` ($40) per shot and per restart; `itBouncer` ($11) per x / y shake |
| 4b | dying boss in its slot (`CamMode` 0) | final blast ($10), ($20) twice; every other 4 passes: (8), (8), (3) then result 0 or 2: (W), (H); 1: (W), (H), (5), (10) |
| 5 | `ShakeFrames` > 0 and n and 3 = 0 | ($14), ($14) |
| 6 | `UpdateTileWindow` | Random(31) per actor started: new column, then new row |
| 7 | `UpdateHero`, world $21 only (it has no water: never) | idle bubbles: (10), then 16 x (2), (10) on 0 |
| 8 | `HeroVsActors` | spark bursts as 9 |
| 9 | any `SpawnSpark` with animation bit 7 | 6 x Random(6), also when no effect slot is free |
| 10 | `UpdateShots` | 9 for kills and hits, slot order |
| 11 | `UpdateStatus` | ($3F80), ($4E20) per pass of the icon sparkle: 14 passes when the weapon key finds only the blaster; pressing again within them stops it (RUN). **The status panel is part of the stream** |

Cheat HOCUS draws ($FF), ($3C) pairs until it finds a free place. The bonus stage draws nothing. Outside play (they only shift 1 before the reset): plasma
picture (128); snow from 1 November to 14 January (DOS date): 3 x 512, then 3 per flake restarted; difficulty menu effect; planet-approach stars.

## 4 State at level start and after death

`StartLevel` + `PlayLevel` reset what their text shows. What needs care:

| Variable | Next level | Death (same level) | Remark |
|---|---|---|---|
| score, `LivesLeft`, `CheatUsed` | keep | keep (-1 life) | reset by `ResetPlayer` (new game, continue, demo); loading a save: 3 lives, score 0 |
| `WeaponAmmo`, `Weapon`, `FastFire` | keep | lost (`FireInterval` 15) | |
| `ShieldHits`, `BirdState` | keep | lost | |
| `ShieldOneHit` | lost | **keep** | |
| `PlayerEnergy` | full | full | `MaxEnergy` by difficulty |
| `FlyMode` | 0 | airboard lost, costume $8AE kept | |
| tile map, `EventSpawned` | loaded | reloaded (`LoadLevelMap`; the theme-0 clearing of bit 15 is not repeated) | all items and enemies return |
| `EventDefs` | loaded | **keep changes** (Zoonik boss template, cheats) | |
| actors | none | slots 0..46 cleared, slot 47 lives on | bug in `ClearActors` |
| shots, effects, sparks | none | keep | |
| `GameTick`, `RandSeed` | 0 | keep | |
| `EnemiesKilled`, `ItemsCollected`, `TimeLeft` | 0, 0, full | same | |
| checkpoint | level start | keep | 31 passes of `RespawnTimer`: input and `HeroVsActors` already run at the place of death. RUN: after a fall out of the map (y = $7FF) in a column whose tile row 0 is free they arm `DeathTimer` again: a second life is lost at the checkpoint |

Carried over by accident (neither reset nor meant; a fresh start of the program gives the first-level value):

| Variable | Start value | Effect on play |
|---|---|---|
| `FrameParity` | 1 | section 1; the main cause of a level not repeating exactly |
| `LastJumpFrame` | 0 | gravity phase until the first jump |
| `JoyDirX`, `JoyDirY` | 0 | applied in pass 0, before the first sample; see section 5 |
| `Bridges[].Used` | 0 | bridges alive at level end are never released; with all 4 entries taken every bridge shares entry 3 (v1.0 levels have bridges, HH94 none) |
| bird trail (`segscr[1]:$F000`) | - | overwritten by loading: a carried bird has garbage positions for 32 passes, which decide `EnemyInRange` and its shots (RUN: far left of the map until pass 31, on the hero from pass 33) |
| `LookOffset`, `ShakeFrames` | 0 | camera only, but `ShakeFrames` draws random numbers |
| `HurtTimer`, `ActorHitTimer`, `BossDeathTimer`, `PlatformActor`, `ActorsPrevFrame` | 0 | a few passes at most |

A save holds level, world, difficulty, level start position, episode, world count, bonus map and the cheat flag; all else is a new game.

## 5 Replay (MACRO.n)

**File**: 4 words `BonusMapNo` ($FFFF = play a level), `LevelNo`, `WorldNo`, difficulty; 1024 bytes: bits 0-1 x + 1, 2-3 y + 1, $10 fire, $20 next
weapon, $40 jump, $80 last byte. The reader has no length check: without an $80 it runs into the variables behind the buffer. File name
= `MACRO.` + first digit, current directory.

| | |
|---|---|
| Play | only from the attract cycle: wait 10 s in the main menu. It forces `JoyOn`, difficulty 1 (the header's is ignored), `ResetPlayer`, `MacroKeyInt`. Quick way to a chosen level: header $FFFF, level, world; `JAZZ LAMEPLAY 50 0`, wait (LAMEPLAY skips STARTUP.0SC and planet approaches) |
| Start a level | `JAZZ LAMEPLAY <world> <level> 0`: at once, difficulty 1. `JAZZ LAMEPLAY B <map>`: bonus stage, then exit. Without the last number: normal menu |
| Record | `JAZZ LAMEPLAY <world> <level> <n>`: asks the difficulty, plays, writes MACRO.n. **Only joystick input is recorded** and only if the joystick is on; ends with the level or after 1024 samples (about 69 s) |
| End | $80: `LevelEndTimer` $32, fade, `LivesLeft` 0. Any key, press or release: the level ends after that pass |
| Cannot express | keys (not read during playback: INT 9 only aborts), pause, menus, weapon numbers, input finer than 4 passes |
| Differs from keys | macro / joystick jump works in `FlyMode`; held jump flag stays set between samples; direction value 3 acts as +2 (neither left nor right) |
| Bonus stage | sample at n and 3 = 0, next-weapon bit ignored, `LevelEndTimer` 1 |

**Determinism**: two runs of one macro, and a run with `/VGA`, agree in all play variables over 1 699 passes (RUN); only `Ticks`, `SubSecond`, `TimeLeft`
differ. Conditions for agreement: same `FrameParity`, `LastJumpFrame`, `RandSeed` before the level (start the program afresh; DOS date
outside November 1 - January 14), Easy or Normal if the run is near the time limit, same joystick. The last: forcing `JoyOn` makes `PlayLevel` poll the port
once; with no joystick fitted (port reads $FF) the poll times out with x = -32768, so **pass 0 runs with "left" held** (x only; RUN: `HeroSpeedX` = -1
after pass 0). The time-out also clears `JoyOn`: after the macro's $80 byte nothing is polled any more and no direction is held (RUN).

**Reference runs**: [research/reference_runs](../../research/reference_runs/README.md) holds recorded state, pass by pass, for every level and a few bonus maps under such
inputs; `python tools/refrun.py compare` finds the first pass in which another engine differs.

**Shipped macros** (none in HH94; the v1.3 CD has the four of v1.1). All have the v1.3 format (1032 bytes, one $80, no stray bits): format-compatible.

| File (v0.9 / v1.0 and v1.1) | Header | Bytes | Content |
|---|---|---|---|
| .1 / .2 (same file) | level, world 0, level 0, difficulty 0 | 1024 | runs right, jumps, fires |
| .2 / - | bonus map 0, difficulty 0 | 724 | |
| - / .1 | bonus map 0, difficulty 1 | 775 | |
| .3 / .3 (re-recorded for v1.0) | world 1, level 0, difficulty 0 / 1 | 1024 | |
| .4 / .4 (same file) | world 0, level 1, difficulty 0 | 1024 | |

They name worlds and maps HH94 does not ship (it would stop with "file not found"; on the CD they exist). v1.3 plays every demo at difficulty 1, whatever the
header says. The four of the CD play **in sync** in v1.3 (RUN, all recorded as reference runs `..._demo1` to `_demo4`): .1 collects all 30 gems of bonus map 0 and
wins at its very end; .2 and .3 go through their levels without losing a life. .4 was recorded on Easy; on Normal it drifts off (the random numbers differ from pass 686,
the hero's place from 1993), so the game itself shows it wrong: an original quirk. With difficulty set to 0 it goes on to the far end of the level
(`w00l1_demo4easy`). The v0.9 files .2 and .3 do not play in sync: that version's game was different.

**v1.3 bug** (Holiday Hare only, the CD has the files): the missing MACRO file leaves `MacroNo` = -1. After one idle time-out in the menu, games skip the planet approaches (RUN), and with the joystick on
the next game records MACRO.1 (beep after about 69 s) and sets `BonusMapNo` to $FFFF, so the next bonus warp fails.

## 6 Original bugs that show, and what is open

**Original bugs.** The source reproduces them, so a difference from what one would expect is usually one of these. They are the game's own, not doubts about
the reconstruction; whether to fix them is for a fork to decide. In the source they are marked "original bug" (search `src/` for it).

| Seen in play | Where |
|---|---|
| an owl boss killed with guarded hits: the level does not end for 36.6 minutes | actors.md, Bosses (RUN) |
| a fall out of the map costs two lives where tile row 0 of the column is free | section 4 (RUN) |
| a carried bird flies at the far left of the map for 32 passes at level start | section 4 (RUN) |
| bridges of earlier levels are never released; with four taken a bridge does not carry | section 4 (RUN, forced) |
| a level does not repeat exactly, because `FrameParity` and others are carried over | section 4 |
| standing in a warp never warps | actors.md, quirks (RUN) |
| a harmless pickup actor touched with a shield: touches at any distance from then on | actors.md, Touch |
| the bonus stage freezes for a moment when the camera crosses the map's seam | BONUS `UpdateFloorTexture` |
| bonus objects do not stand on their floor tiles | bonus.md |
| `TimeLeft` runs in real time, not in passes: 69 ticks of 70 Hz | section 1 (RUN) |
| refresh 59.7 Hz instead of 70, except on Turbo after a scene page | section 1 (RUN except that last case) |
| HH94 without its MACRO files: planet approaches skipped after the menu's idle time-out | section 5 (RUN) |

**Limits that no shipped level reaches** (an engine needs none of them): 128 `DrawQueue` entries (at most 113 seen; 142 crash the game), 16 scenery blocks (15),
48 actors (46 in play).

**Open**, all small:

| Point | Known | Best settled |
|---|---|---|
| Turbo after a scene page | 70 Hz by the code (PROVEN), only the measured run is missing | not needed: pass logic does not change |
| thrown out of a vertical tube in free air; path flyers with `MoveDelay` 0 | code only | when the engine's own code is compared |
| the end scenes ENDE7-9 | the same scene player as the others | when scenes are implemented |
