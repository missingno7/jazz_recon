# Runtime experiments on the original v1.3 HH94 game (2026-12-09)

Tool: `tools/observe.py`. The conclusions are in docs/engine/; this note keeps the recipe and the observations.

Setup: pinned `JAZZ.EXE` (SHA-256 checked by `observe.py`) from a copy of `assets/dos_v1.3_hh94`, DOSBox-X 486, PC-speaker
"card", no joystick. DOSBox-X is an emulator: refresh rates below are its VGA model fed with the registers the game writes.
PROVEN = observed here (and, where said, explained by the source); other labels as usual.

## 1. Recipe
```
python tools/observe.py --world 50 --level 0 --macro ".8 R25 RJ12 R5 E" --ticks 240 --out jump6.csv
python tools/observe.py --bonus 28 --macro ".80 J30 E" --words "FloorDiv JumpY" --out bj.csv
python tools/observe.py --cmd "JAZZ LAMEPLAY B 28 0" --wait none --ticks 400 --dump ds.bin   (no macro)
```
1. Files written into the copy: `SOUNDCRD.INF` = first 24 bytes of `MDRV002D.MUS` (PCSPEAKR) + string `MDRV002D.MUS`;
   `CONFIG.000` = 32 bytes (layout in ui.md; `Test8086` = 3, so the CPU must be a 486; no joystick; without this file the options
   menu waits for a key); `MACRO.1` = words BonusMapNo ($FFFF = level), LevelNo, WorldNo, difficulty, then 1024 samples.
2. `JAZZ LAMEPLAY w l` (debug mode: no STARTUP scene, no planet approach) stops in the main menu. After 700 idle loops the attract
   cycle plays MACRO.1 by itself: no keystrokes needed, level running about 10.5 s after the menu starts. Any key aborts it.
   The difficulty in the file is ignored: the attract code sets 1 (Normal) after loading it. Playing MACRO.n directly from the
   command line is not possible: the third number only starts recording (`MacroNo := -MacroMark`); `0` = start the level at once.
3. DOSBox-X: `-silent -nogui -nomenu -fastlaunch -defaultconf`, `core=normal cputype=486 cycles=fixed 60000`, `xms=true`, `nosound=true`,
   `pcspeaker=false`, `joysticktype=none`, `-c "mount c DIR" -c c: -c "JAZZ ..."`. Keystrokes, if ever needed: DOSBox-X's
   `autotype -w 7 -p 1 down down enter` before JAZZ. The process is in a kill-on-close job object and killed by handle.
4. DGROUP: scan the committed read/write regions for the 16 bytes of the data segment image at DS:01B2 (`DebugCode`); the hit - 1B2h is DS:0000;
   keep the one whose `Ticks` (DS:3E42) advances. Every run (19 of 19) gave exactly one hit. Variables = `000B:offset` of JAZZ.MAP.
5. Poll `GameTick` every 0.5 ms, read the 63 KB of DS 4 ms after it changes (the game is then in its retrace wait). 1700 passes in a
   row without a missed one. The first 1-2 rows (level start) may be torn; ignore them.

## 2. Results
| Question | Observation | Conclusion |
|---|---|---|
| Runs, DGROUP? | above | PROVEN, reliable |
| One pass = one 70 Hz refresh? | 372 passes in 436 Ticks (69.9996 Ticks/s wall): **59.72 passes/s**. `JAZZ VGA ...`: 1693 passes in 1693 Ticks. Turbo: 894 in 893 | One pass = one refresh, but the refresh is **59.7 Hz**: `SetModeX` programs 527 lines (CRTC 06 = 0Dh, 07 = 3Eh; 25.175 MHz / 800 / 527 = 59.71). 70 Hz only where mode 13h timing is kept: switch `/VGA`, and Turbo via `UnchainMode13`. PROVEN in the emulator; same by register arithmetic on hardware (STRONG) |
| Bonus stage rate | 393 passes in 461 Ticks | 59.7 Hz (PROVEN, normal difficulty) |
| Level clock | `TimeLeft` steps every 69 Ticks (+-1 sampling) | PROVEN: 0.986 s, independent of the pass rate = 58.9 passes |
| Determinism | 70-word pseudo-random macro twice, 1699 passes incl. hits, one death + respawn, shots, up to 20 actors, 82 RandSeed values: player, scroll, RandSeed, **all** live actors identical at every GameTick. Only `Ticks`, `SubSecond`, `TimeLeft` differ, by 1 | PROVEN: deterministic per pass. No divergence |
| ... on a slow CPU / other refresh | 12000 cycles and `/VGA` (70 Hz): also identical after the first (torn) row | PROVEN: game state depends on passes only, the clock on the timer (so only time-up and the time bonus can differ) |
| Standing jump | y 577 -> 477: **100 px**; 20 passes up, 2 at the top, 20 down, on the ground 41 passes after the first rising pass | prediction exact |
| Jump at speed 6 | y 577 -> 441: **136 px**; 26 passes up (first 18 at 6 px/pass), 156 px forward meanwhile | prediction exact |
| Jump key held | new jump on the landing pass | PROVEN (auto-repeat), on both jumps |
| Bonus: exit sign | `FrameInfo[49]` = 1, but the test reads `FrameInfo[142]`/`[174]`: 0/0 in the bonus stage from a fresh start; 1/1 left by worlds 50, 51, 52 | values PROVEN; both pass `<= 3`, so sprites 49, 50 are drawn in every v1.3 HH94 case (STRONG: code; the picture itself was not looked at) |
| Bonus jump | key: peak JumpY -48, FloorDiv 488 (as predicted). Pad tile: **-76 and 464, 64 passes** | PROVEN: a pad launches in MovePlayer, after the integration step, so speeds start at -4/-8 for a whole period; a key launch is incremented in its own pass (effectively -3/-7) |
| Bonus opening spin | heading falls 4 per pass to $80, done at GameTick 66; macro samples are not consumed meanwhile | PROVEN |
| Death | controls stop 80 passes; `DeathTimer` shows 119 all that time, then 0; reload, then 31 passes to the respawn | PROVEN: `UpdateHero` re-arms `DeathTimer` to $78 each pass until the die animation ends (`Count` frames x 8 passes), then sets 1. The 120 and 60 are never counted down; only leaving the map (y > $7FF) is quicker |
| Macro during hits | `MacroPos` stands still while `KnockedBack` or dying | PROVEN: a demo pauses, its samples are not skipped |
| Demo without joystick | hero walks 8 px left and faces left at the start | PROVEN: the attract code sets `JoyOn`, `PollJoystick` times out (JoyX = 8000h = -32768 < JoyMinX, JoyDirX -1) and the stale -1 acts in the first pass, before sample 0. A replay tool must reproduce it (start one pass with "left"), or recordings shift by 8 px |
| Attract delay | level starts <= 10.5 s after DGROUP appears, loading included | 700 idle loops = about 10 s, one per timer tick (STRONG) |
| Slope speed limit 5 | uphill 5; downhill stays 6 | PROVEN: the limit is for uphill only |

NEGATIVE / not done: FlyMode $8AE (screenshots, sprite-to-floor registration and world.md quirk 2 were done later: section 4), `SOUNDS.009`, MASI driver questions.

## 2b. Follow-up questions (menu start, Turbo, bird)
Keys through `autotype` before a plain `JAZZ`: `autotype -w 25 -p 1 enter , , , down , down , enter , , , , enter , , , enter` (25 s lets STARTUP.0SC
end by itself; difficulty; episode 9 is preselected). `--trace "MacroNo ModeKind StarCap ..."` prints state changes while `GameTick` = 0.

| Question | Observation | Conclusion |
|---|---|---|
| Pass 0 of a level from the menus | last sample before `GameTick` 1: GameTick 0, **FrameParity 1, RandSeed 0** (both menu runs). Parity at GameTick 1, 2, 3: 1, 1, 0, not 0, 1, 0 | PROVEN. Two extra flips in passes 0 and 1: the ring starts at its low end $AD4 and the opening camera steps up/left, then down (STRONG, agrees with exactness.md; `PageBaseOfs` not recorded in that run) |
| ... in the next level (51/0) | GameTick 1: FrameParity 0, RandSeed 0; `PageBaseOfs` $458D, so it wrapped in pass 0 | PROVEN: parity is carried over, ring wraps at once |
| Turbo, level after a planet approach | 50/0: 699 passes in 820 Ticks; 51/0: 2107 in 2470 (59.7 Hz), ModeKind 2. Level without approach (debug start): 70.08, ModeKind 1 | PROVEN for both modes |
| Turbo, second level of a planet | **not testable in HH94's normal route**: 50/0, 51/0, 52/0 are three planets, and `LevelScreenName`/`EndScreenName` of 50/0 and 51/0 are empty strings, so no scene runs between levels | Turbo in HH94 is 59.7 Hz throughout; 70 Hz only after CONTINUE.0SC, or when the idle time-out suppresses the approach (STRONG, code). "After a scene" stays unmeasured |
| Bird carried into 51/0 (hero at column 384, y 1954-1985) | BirdX 1, then 0, until pass 31; 192 at pass 32; 384 from pass 33. BirdY 540, 999, 1463..1485, then 1944 at 33 | PROVEN: the trail ring is not reset, so for 32 passes the bird is at the far left of the map (invisible) on stale positions and then jumps to the hero. It also fires from there if an enemy is in range. Why the old x values are near 0 was not looked at |
| Idle time-out, then New Game | `MacroNo` 0 -> -1 at the time-out and stays -1; `ModeKind` stays 2, `StarCap` stays 0, level starts at once. Control run without time-out: `StarCap` rises to 509, ModeKind 1, level 7 s later | PROVEN: the approach is skipped |
| Warp while the hero stays in it (51/0 with event 26 moved, in the game copy, to the tile he stands on) | in contact `CheatFadeTimer` stays 15 and nothing happens (seen for 240 passes; 12 of every 40 passes miss, when the sparkle's small frames do not reach him); after he steps out it counts down and he jumps 15 passes after the last contact | PROVEN: each pass of contact re-arms the timer, so standing in a warp never warps unless its empty phase lasts 15 passes |

Moving an event: decode the first chunk of the level file in the copy, change the event bits (8..14) of a map word, encode it again
with literals and runs (`UnpackRle`, visual.md section 4); the original file in `assets/` stays untouched. Useful for any object that no
macro reaches.

## 3. The registered and CD levels (2026-12-10)
With the owner's CD files (`--data registered`) every level of v1.3 runs; `observe.py` can also move the start, change an event and hold variables
(`--start`, `--event`, `--poke`). The findings are in the engine notes, marked RUN. In short:

| Question | Observation |
|---|---|
| Owl boss (LEVEL0.022) | the hang is real and ordinary play reaches it: dead after 10.5 s with 3 eggs left, the level then goes on for 36.6 min (the start, the wrap and the end were run) |
| Other bosses | all can be finished, worlds 39-41 and v1.0's LEVEL0.019, 0.020 included; none crashes (most fights with `InvincibleTime` held, some hit points poked down) |
| `DrawQueue`, scenery slots, actor slots | at most 113 of 128, 15 of 16, and 46 of 48 in play: no overflow in the shipped levels |
| Bridges | entries are never released at a level's end; with all four taken the hero falls through a bridge (forced; it needs about three playings of LEVEL0.000 in one program run) |
| Fall out of the map | two lives where tile row 0 of the column is free, one where it is solid (LEVEL1.016) |
| Springs, wind, water, ice, jumps, platforms, protection, weapons, tally | as the notes say, with the corrections now made in player.md |
| Not reached | path flyers with `MoveDelay` 0, the throw out of a vertical tube in free air, Turbo after a scene page, the end scenes ENDE7-9 |

## 4. Looking at the screen (2026-12-10)
DOSBox-X's video memory can be read like the game's: it is the committed region of $201000 bytes, starting 64 bytes into it. Unchained pixels lie in order
(pixel = video address * 4 + plane), chained ones (menus, scenes, approach) at `(n and not 3) * 4 + (n and 3)`; the palette is `CurPal`. Level: 336 bytes
per row from `VisPageOfs * 4 + (ScrollX and 3)`, 320 x 167, status panel at 0; bonus stage: 336 per row from 0 or `$4440 * 4`. Results: visual.md section 8,
world.md (mirrors, X-ray, bit 15), bonus.md (objects against the floor). Pictures show the game's art and are not kept here.
