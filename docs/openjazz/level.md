# Level, graphics, sound

Original = `src/*.PAS` (v1.3 HH94). One pass = one display refresh, 59.71 Hz (16.75 ms); one game second = 69 ticks of a 70 Hz timer
(0.986 s). OpenJazz (OJ) files are in `src/src/`; OJ step = 50/3 ms = 60.0 Hz, 1 px = 1024 units. `F16` palette speed = 15.6 colours/s,
`F32` = 31.25/s (`speed/1024*1000/1024`).
Data: the four HH94 levels are all theme 2 (sky gradient), no water, no InFront actors, no X-ray/mirror/tint tiles. Rows marked **[ep]** are
drawn by the same v1.3 code but only occur in the episode 1-6 level files (checked in the v1.1 files). Theme numbers: 0 plain, 2 sky,
3-7 water colours (6 = violet), 8 pattern sky, 9 diagonal sky, 10 cycling sky, 11 deep water; used by files: 0 (0.022), 2, 6, 8, 9, 10.

## 1 End of level: tally and bonuses

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | "Perfect" shows 100 only if enemies and items are both 100 %, and it is never added to the score (jj1level.cpp:874, 918). | PerfectBonus = 1000 for 100 % enemies plus 1000 for 100 % items, each on its own; it counts down into PlayerScore, so each is worth 10 000 displayed points (ACTORS.StartLevelEnd, GAME.UpdateResultTally). |
| 1 | Items = every non-enemy event with points (gems and all pickups), against the file total (jj1levelplayer.cpp:665). HH94 LEVEL0.050 holds about 299 such events and needs 78, so 100 % comes far too early. | ItemsCollected counts only pickups with Modifier 11; the file total is exactly the number of those in the map (78 in LEVEL0.050) (GAME.CollectPickup). |
| 1 | Enemy totals in the file are read as Easy = Normal = word 0, Hard = word 1, Turbo = word 2 (jj1levelload.cpp:571-574). | Word 0 = Easy, word 1 = Normal, word 2 = Hard and Turbo; a negative word means 100 (LOADER.LoadLevel). E.g. LEVEL0.000 = 29, 29, 47: OJ asks 29 kills on Hard, the original 47; LEVEL0.003 Normal: OJ 29, original 47. |
| 1 | Time bonus = whole minutes left x 100, at most 900 in practice (jj1level.cpp:856). | `TimeLeft div 60 * 100`, but 1000 when more than 540 s are left (Easy only) (ACTORS.StartLevelEnd). |
| 1 | Secret exit (modifier 41, commented "Bonus level") ends the level like the sign, with the tally (jj1levelplayer.cpp:453-466). | GetSecretExit leaves at once: no tally, no bonus, no end scene; black fade of 8 passes; next level = Par16, world = Par17; LevelResult 5 suppresses the planet approach (GAME.CollectPickup, MENUS.RunGameSession). |
| 2 | The end scene is skipped when the next level number is 2 (FIXME, jj1level.cpp:782-783). | The answer to the FIXME: there is no such test; only LevelResult 5 (secret exit) skips the scene, results 2 and 9 (bonus gem) always play EndScreenName (MENUS.RunGameSession). |
| 2 | Count-down step is `dt/100`, at least 1, per drawn frame, so its speed depends on the frame rate (jj1level.cpp:851). | Every 3rd pass: time and perfect bonus fall by 10 while above 50, then by 1; each step plays SfxTally. The percentages show their end value from the start in both, but hidden counters climbing by 5 keep the sound going (GAME.UpdateResultTally). |
| 2 | Counting starts at once, needs no minimum time, has no skip key (jj1level.cpp:854-900). | First the camera glides to the goal at 2 px/pass (CamMode 1), then the count (CamMode 2) lasts at least 180 passes (3.0 s); fire after pass 140 adds everything and leaves (GAME.UpdateResultTally, FinishResultTally). |
| 2 | Zero enemies/items: shows 0 %, no perfect (FIXME, jj1level.cpp:873). | Confirms it: 0 enemies killed or a total of 0 gives 0 % and no bonus (ACTORS.StartLevelEnd). |
| 2 | White-out of 1 s at the end (jj1level.cpp:898). | Fade to black in 32 passes (0.54 s), music and effects ramp down meanwhile (music -2, effects -4 of 240 per pass, then faster) (GAME.UpdateResultTally, PlayLevel). |
| 2 | Values right-aligned at x 284, same row as the label (jj1level.cpp:908-922); HUD clock keeps running. | Labels x 10, y 40/60/80/100/140; values 4 rows lower (44/64/84/104/144), right edge 286, percentages 310 including the %; the HUD clock stands still (GAME.DrawResultsScreen, PANEL.UpdateStatus). |
| 3 | Jungrock's invisible items can be collected, so 100 % is possible. | 164 of LEVEL1.011's 291 items and 11 of LEVEL0.011's 66 have no sprite and cannot be touched: 100 % is impossible (original data error). |

## 2 Death, lives, time

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Game over when lives reach 0 after a death: starting with 3 lives gives 3 tries (player.cpp:90, game.cpp:387). | LivesLeft starts at 3 and the game ends below 0, so there are 4 tries; the panel shows 0 on the last one. Then CONTINUE.0SC asks to go on (restarts the same level with a fresh hero); refusing plays DEAD.0SC (GAME.UpdateHero, MENUS.RunGameSession). OJ has neither scene. |
| 1 | Sand timer adds 120 s (jj1levelplayer.cpp:517). | +60 s, or set to 599 s when 539 s or more are left (GAME.CollectPickup GetTimeBonus). |
| 1 | After a death the level restarts with no protection (jj1levelplayer.cpp:147). | 120 passes (2.0 s) of invincibility, sparkles included (GAME.PlayLevel, step 1). |
| 2 | Last minute on Hard/Turbo: nothing shown (no such text anywhere). | Hard/Turbo: the seconds left as a 2-digit text at y 10 in the last 59 s, "TIME UP" at y 83 at 0, then death. Easy/Normal: nothing happens at 0 (GAME.UpdateHero). |
| 2 | No start text (no such string in OJ). | "GET READY" at y 83 for about 60 passes, then it rises out of the screen, faster every pass (GAME.QueueOverlayMessages: MsgRow $53, MsgTimer $1E). |
| 2 | Death: 2 s fade to black, then loading screen, level loaded again, music from the start (jj1level.cpp:826, jj1levelframe.cpp:196-200, level.cpp:76). | Death animation (8 passes per frame), then 32 passes to black, map reloaded in memory, hero at the checkpoint, 32 passes fade-in. No loading screen; the music plays on (GAME.UpdateHero, PlayLevel). |
| 2 | Always fades to black. | If the level byte DeathFadeKind = 1 the fade is to red (63,0,0): LEVEL0.006, 2.000, 3.020 **[ep]** (GAME.UpdateHero). |
| 3 | 1 s = 1000 ms (jj1levelload.cpp:1084). | 1 s = 69 of 70 ticks: 10 minutes last 591 s; display starts at 9:59 (TimeLeft is clamped to $257) (PANEL.UpdateStatus). |

## 3 Level start and loading

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | The scene before a level is skipped as "usually empty" (jj1levelload.cpp:865). | LevelScreenName is played before every level that names one: nxtlev5/6/8/11/13/16.0sc in LEVEL0.010, .011, .006, .005, .014, .008 **[ep]** (MENUS.RunGameSession). |
| 2 | Starts with a white-in (250 ms white + 500 ms) always, black only after a death (jj1levelload.cpp:1045-1046). | 32-pass fade; from white only right after a planet approach (first level of a new world), from black otherwise (LOADER.StartLevel). |
| 2 | Camera starts on the hero (jj1levelplayerframe.cpp:906). | Camera starts with the hero at the left edge (ScrollX = PlayerX, hero at screen y 78) and slides at 8/10/12 px/pass until he is at x 146 (LOADER.StartLevel, GAME.PlayLevel 12). |

## 4 Clock and order of a step

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Order: spawn, bullets, controls, events, player move, time-out, water, reactions (jj1levelframe.cpp:122-206). | Respawn/warp, water base, tile probes, input and hero move, actors, hero animation, platform carry, camera, GameTick+1, new tiles and spikes, hero-against-actors, shots, sparks, effects, panel, draw (GAME.PlayLevel 1-18). Anything that must match in step needs this order. |
| 2 | 60.0 Hz with catch-up: several steps per drawn frame if late, gap cut to 100 ms (level.cpp:173-199). | 59.71 Hz, one step per refresh, never caught up: a slow machine slows the whole game, only the level clock keeps real time. OJ runs 0.5 % fast (GAME.PlayLevel 18, VMODE.SetModeX). |
| 3 | Event 127 cells (31 in LEVEL3.020) index past the 127-entry event table (jj1level.h:219, jj1levelframe.cpp:323). | $7A..$7F are map markers and start no actor; $7F has no meaning of its own **[ep]**. |

## 5 Water [ep]

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Surface is a parabola of about +-15 px, 100 steps = 1.67 s, about file + 17 px, in every level (jj1levelframe.cpp:185-190, jj1levelload.cpp:896). | `WaterLevel = WaterBase + 16 + SinMul(15, GameTick*8)`: +-15 px sine, 128 passes = 2.14 s; only in themes 3-7 and 11. 9999 in the file = none (GAME.UpdateWaterLine, LOADER.StartLevel). |
| 1 | A valve in tile row y sets the target surface 32y + 34 px; it accelerates there, up to 1.22 px/step (jj1levelplayer.cpp:595, jj1level.cpp:572). | WaterTarget := ActY of the valve = 32y + 32 - FootOfs, and the mean surface is 16 px below that: 32y + 16 for the 3 registered valves worked by touch (FootOfs 32; 18 px higher than OJ), 32y + 29 for the 18 that must be shot (FootOfs 19; 5 px higher); WaterBase moves 2 px/pass (GAME.HeroVsActors, PlayLevel 2). |
| 2 | Water is four "temporary" lines, no tint (jj1levelframe.cpp:407-411). | Every pixel below the line, background and sprites, gets colour +$80; colours 80h-FFh are 0-7Fh tinted per theme. Theme 6: R = 3R/4+15, G = 2G/3, B = 3B/4+15 (6-bit); rings at F0h-FEh run there too. Other themes: formulas in LOADER.StartLevel (GAME.UpdateWaterLine, MarkSpanUnderwater). |
| 2 | Theme 6 is logged as "Unknown palette effect" and theme 11 uses depth 32 tiles (jj1levelload.cpp:1002-1011). | Themes 3-7 = blue, ..., violet (6), yellow (7) water with the sky gradient above the line; 11 = blue water that darkens by `(255 - depth/2)/256` with the scroll. 6 occurs in LEVEL0.014, 1.014, 2.002 and 11 in LEVEL0.038, 1.038, 0.041 (darkening RUN: colours $80-$EF, depth = ScrollY - WaterLevel) (LOADER.StartLevel, BACKGRND.AnimateLevelPalette). |

## 6 Palette animation and sky

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Sky uses only the first sky palette, one entry per 4 px of scroll: entry = (viewY+79.5)/4 + row/2, mod 255 (paletteeffects.cpp:476-478). Parallax 1/2. | Entry = max(ScrollY-10, 0) div 3 + row/2 + 5 (the 5 only from ScrollY 10 on), parallax 2/3, in a 768-entry table = sky palette 1, 2, 1, where entry 255 of each is the first colour of the next (BACKGRND.AnimateLevelPalette, LOADER.StartLevel). Affects every HH94 level. |
| 2 | The second sky palette is skipped, "alternating, needs rewrite" (jj1levelload.cpp:344-346). | They do not alternate in time: they follow each other down the level, entries 0-255, 256-511, 512-767 as above. |
| 2 | Rings 112/4, 116/8, 124/3 run at 31.25, 15.6 and 15.6 colours/s (jj1levelload.cpp:1022-1029). | All themes: 70h/4, 74h/8, 7Ch/3 step together every 2nd pass = 29.9/s, to higher indices. The 4- and 3-rings also show their colours reversed: shown[J] = file[(I-J) mod n]; the 8-ring in file order: file[(J-I-1) mod 8]; I = 0..7 (so the 3-ring jumps once per 8) (LOADER.StartLevel CyclePal). |
| 2 | Rotates 132/8 in all themes but 8 and 9, and 224/16 in all but 2 (jj1levelload.cpp:1031-1040). | No such rings. Remove both. 84h-8Bh are ordinary colours in theme 2; in theme 10 they belong to the 32-ring below. |
| 2 | Rotates 160/32 at 15.6/s in all themes but 2 and 8, and 192/32 at 31.25/s in all but 2 (jj1levelload.cpp:1034-1039). | A0h/32: only themes 9, 10. C0h/32: only themes 8, 9, 10. 80h/32: only theme 10 (LEVEL0.003). All one colour per pass = 59.7/s, shown[J] = file[(GameTick+J) mod 32] (same direction as OJ) (BACKGRND.AnimateLevelPalette). |
| 2 | Theme 9 diagonal moves by (viewX+viewY)/2 (paletteeffects.cpp:605-612). | 80h-9Fh: shown[(ScrollX/2 + M + ScrollY) mod 32] = file[M]: vertically a full step per pixel, twice OJ's (BACKGRND.AnimateLevelPalette). |
| 2 | Sky orb drawn whenever the kind byte is not 0 (jj1levelload.cpp:1050). | Only when LevelKind = 1 (and full detail), top 28 rows of the block, only over sky pixels. LEVEL0.021 has kind 3 and block 96: no orb there **[ep]** (GAME.RenderFrame, DrawSkyOrb). |

## 7 Tiles, draw order

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Spikes hurt on their solid sides. | Only through their open cells: [player.md](player.md) 3. (Game.UpdateTileWindow) |
| 2 | Draw order: events, player, bullets, then foreground tiles over all (jj1levelframe.cpp:345-400). EventRec byte 2 is stored as "reflection" and never used (jj1level.h:162). | Byte 2 = InFront: if not 0 the actor is drawn after all other sprites and in front of the foreground tiles. Order otherwise actors, hero, shots, sparks, effects, orb, sparkles/shield, bird, boss bar (always in front). Set in about 25 episode levels, e.g. LEVEL1.000, 0.007, 0.008 **[ep]** (GAME.RenderFrame). |
| 2 | Event 123: the tile is replaced everywhere by multiA/multiB, changing every 64 ms, the map's own tile is never shown (jj1levelframe.cpp:322, 369-376). | The background shows the map's tile; only where a sprite overlaps the cell, Par16/Par17 (7Fh transparent) are drawn over it, alternating every pass, so the sprite shimmers through (LEVEL0.000, 1.000: map tile 59, pair 56/57) **[ep]** (GAME.DrawForegroundTiles). |
| 2 | Movement 40 ("Monochrome") does nothing (jj1standardevent.cpp:85, 481). | itXray ($28): inside the sprite's rectangle every pixel of that tile is ANDed with 8Fh (colours 0-15 and 80h-8Fh only). LEVEL0.003 **[ep]** (GAME.FillTileXray). |
| 2 | Movement 42 ("Reflection") does nothing (jj1standardevent.cpp:87). | itMirrorA ($2A): a strip of 8 columns (32 px) x 16 rows; row k repeats the screen row 4k rows above it, as (colour and 0Fh) + 20h. itMirrorB ($2B, OJ "find out what 43 is") the same with 30h, unused. LEVEL0.004, 1.004 **[ep]** (GAME.DrawMirrorStrip). |
| 2 | Movement 45 ("Semitransparency") does nothing (jj1standardevent.cpp:88). | itMergeTile ($2D): tile over sprites; 7Fh transparent, colours < 80h opaque, colours >= 80h turn what is behind into 80h + (its colour and 0Fh). LEVEL0.010, 1.010 **[ep]** (GAME.BlitTileTinted). |
| 2 | The black-background bit (bit 15) is always honoured (jj1levelframe.cpp:317). | Theme 0 clears it at load (no black, LEVEL0.022); themes 8-10 ignore it in tiles scrolled in, only a full redraw honours it **[ep]** (LOADER.StartLevel, BACKGRND). |
| 3 | Outside the map is solid (jj1level.cpp:168-203). | Column and row are taken `and 7FFh`, so the map repeats: left of column 0 is the right edge of the map (SHOTFX.CellFree). |
| 3 | The 16 extra masks: "find out how used" (jj1levelload.cpp:652). | Run-time slots F0h-FFh: a destructible block (itScenery) that comes into the window gets block number F0h+slot with a copy of its tile's mask and picture, so it can be changed alone (16 at most). 254 is always forced empty, 255 solid (GAME.ActivateTileEvent, LOADER.LoadLevel). |
| 3 | Skips the 256 tile flags as "transparency settings" (jj1levelload.cpp:645). | BlockFlags: 0 = packed block (no 7Fh pixels), else raw; a drawing speed-up only. |

## 8 Camera

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Hero held at screen x 152, following almost rigidly: the lag is at most some 20-40 ms (jj1levelplayerframe.cpp:906-933). | Horizontal: request = hero x - (ScrollX + 146), no smoothing, capped at 8 (Easy), 10 (Normal), 12 (Hard, Turbo) px/pass (GAME.PlayLevel 12). |
| 2 | Vertical: follows every step and jump the same way, no dead zone. | Dead zone: hero top between ScrollY+78 and +80 (minus LookOffset). Request capped at 7 (Easy) or 8 px/pass, then smoothed: new = (req div 2 + req + previous new) div 2. LevelKind 3 shows the hero 30 rows lower, 4 (LEVEL0.040) 50 **[ep]**. |
| 2 | Look up/down starts after 1000 ms, 64 px/s, up to 64 px both ways (jj1levelplayerframe.cpp:909-921). | Starts after 60 passes (1.0 s), 2 px/pass = 119 px/s, up to 74 px up and 60 px down; springs back at once on release (limited by the cap above) (GAME.PlayLevel 4). |
| 2 | No screen shake (no code for it). | TNT: 10 steps, one every 4 passes; each sets a random offset -10..+9 px in X and Y that decays by 1 per pass and is added to the scroll request (GAME.DetonateAllActors, PlayLevel 12). |
| 3 | End-of-level glide about 156 px/s to the goal's centre (jj1levelframe.cpp:233). | 2 px/pass = 119 px/s to the sign's (x - 148, y - 100) (GAME.CollectPickup GetLevelEnd, PlayLevel 12). |
| 3 | Rightmost view x = 7872 (jj1levelframe.cpp:246). | About 7852-7855 (ScrollCol <= $7AB); lowest y 1881 in both (GAME.ScrollBy). |

## 9 HUD

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Score and ammo change at once (jj1levelframe.cpp:495, 550). | Shown score runs up every 2nd pass: by 500 displayed points while more than that behind, else by 10; ammo by 2 per pass (PANEL.UpdateStatus). |
| 2 | World number = worldNum mod 3 + 1 (episodes), worldNum - 49 (HH94) (jj1levelframe.cpp:514-518). | WorldCount = number of worlds entered in this game, 2 digits: the boss world of an episode shows 4, not 1-3; it is saved with the game. HH94 from the start: the same (LOADER.StartLevel, PANEL.InitStatus). |
| 2 | Energy bar lengths Easy 63/50/37/24/11, Normal 63/47/31/15, Hard 63/41/19; moves 39 px/s (jj1levelframe.cpp:558-600). | Easy 63/50/37/20/10, Normal 63/47/31/15, Hard 63/42/21; moves 1 px per 2 passes = 29.9 px/s; last-hit blink is colour 20h + (GameTick and 15) each pass, OJ 4 colours at 75 ms (PANEL.BarEasy/BarNormal/BarHard). |
| 2 | Nothing when there is no other weapon to change to. | The weapon picture sparkles with random pixels for 14 passes (PANEL.UpdateStatus, SparkleFill; started by GAME.PlayLevel with WeaponIconRows := -1). |
| 2 | Boss bar: height = percent of the hits left, at most 100 px, head at x 276 (jj1event.cpp:326-342) **[ep]**. | Height = the boss's hit points in pixels (file value + 20/30/40 by difficulty), bottom at y 140, x 280, 12 px wide, colour 20h, black while hit; head queued at x 280 at the top of the bar and plays its other frames once per hit; drawn in front of everything (GAME.RenderFrame, DrawBossBar). |
| 2 | The classic bar on a wide screen is drawn over the level, whose lowest 33 rows are hidden (jj1levelframe.cpp:56, 238); the "FPS" bar is not. | The view ends above the panel. |

## 10 Flashes and pause

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Fast feet: flash (135,206,235), 320 ms each way (jj1levelplayer.cpp:579). | Cyan (0,63,63 of 63); 10 passes into a 16-step fade towards it, then 32 passes back (GAME.CollectPickup, FadeToColor). |
| 2 | Warp: white, 1000 ms each way (jj1levelplayer.cpp:752). | Cyan (0,63,63) in 16 passes, warp, 32 passes back; 120 passes of invincibility after it (GAME.HeroVsActors, PlayLevel 1). |
| 2 | Bonus gem: yellow 320 ms each way (jj1levelplayer.cpp:637). | Yellow (63,63,0), 10 passes in, 32 passes back; plays SfxBonusWarp (level byte, OJ LSND_UPLOOP, read but not used in OJ code). |
| 2 | TNT: red (255,0,0) over 300 ms (jj1levelplayerframe.cpp:511). | Not one colour: each palette entry goes to R = min(63, 2(R+15)), G/2, B/2 over 16 passes, back over 32 (GAME.DetonateAllActors). |
| 2 | Pause keeps the song's place; "pause" at y 32 (jj1level.cpp:838-841). | 'PAUSE' at y 30; all sound stops and the song starts again from the beginning on leaving (GAME.PlayLevel). The Esc menu lets the music play on in both. |

## 11 Sound and music

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | No stereo position (sound.cpp:165-203). | Effects of actors and shots are panned: driver pan = (column - ScrollCol - 41) * 3, -127..127, columns of 4 px, 41 = screen centre. Some hero sounds use fixed pan $14/$3C by facing; PlaySfx without pan is central (AUDIO.PlaySfxPan). |
| 2 | One voice per effect number; a repeat restarts it; any number of different effects together (sound.cpp:682). | Four voices in strict rotation, no priorities: the 5th effect stops the oldest, even a longer one, and the same effect can overlap itself (AUDIO.PlaySfx). |
| 2 | Fast feet: tempo factor 0.66 = 1.5 x faster; back to normal 6.25 s before the end (sound.cpp:466, jj1levelplayerframe.cpp:618). | Tempo 125 to 160, 50 to 64 ticks per second = 1.28 x, until the effect really ends (AUDIO.StartSong SongSpeed, GAME.UpdateHero). |
| 2 | Invincibility end: effect 1 (INVULN) repeated over the last 2.2 s (jj1levelplayerframe.cpp:583). | The pickup's own Sample, twice: 120 and 60 passes before the end, not while hurt (GAME.UpdateSparkles). |
| 2 | Tally sound only when the last has finished (jj1level.cpp:885). | SfxTally on every counting step, i.e. every 3rd pass (20/s), in the rotating voices (GAME.UpdateResultTally). |
| 2 | Default volume music 50 %, effects 25 % (sound.cpp:86-87). | Music $A0 of $F0 (67 %), effects $F0 (100 %) (AUDIO.MusicVolume, SfxVolume). |
| 3 | Sounds by exact name from SOUNDS.000 (sound.cpp:278, 568). | Name upper-cased, first 8 characters, first in SOUNDS.00n (n = first digit of the episode number), whose entries point into SOUNDS.000 (AUDIO.LoadSfxFile); in every episode but the first they are wrong for 8 sounds, e.g. BIRDY1 and SPRING1 start 346 bytes late and BLOCK1 is a piece of BIRDY1 (docs/engine/sound.md section 6). The HH94 level names are all upper case already. |

## 12 Level file: fields OpenJazz skips, misnames or does not know

Offsets follow LOADER.LoadLevel (its header comment is the full layout).

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Jump power read as `(word - 0xFFFF)/2` into a field nothing uses (jj1levelload.cpp:888). | Int16 JumpPower = start speed of a jump in px/pass, -11 in every file checked; the jump height follows from it (GAME.PlayLevel 4). |
| 2 | IdleLimit's low byte (119) is "Jazz animation speed" (jj1levelload.cpp:900). | Word IdleLimit = 375 passes (6.3 s) without input before the bored animation; not an animation speed. |
| 2 | The next byte is an "unknown value (end marker?)" (jj1levelload.cpp:905). | BirdShotKind: index into the shot types for the bird's shots (30; 3 in LEVEL3.020). |
| 2 | The byte after the theme is "sky orb present" (jj1levelload.cpp:1050). | LevelKind: 0 ordinary, 1 sky orb, 3 (and up) = low camera for a boss level. |
| 2 | Level sound 0 "NOTHING1" (jj1level.h). | DeathFadeKind (1 = red death fade), not a sound. |
| 2 | Level anim 2 "NOTHING3" (jj1level.h). | Weapon4Shot: shot type of the level-specific 4th weapon. |
| 3 | Hero anims 36/37 "surely the wrong way round?" (jj1level.h). | They are right: 36 = spring right, 37 = spring left. The chunk is 4 costumes x 44 words; OJ reads 38 of the first (LOADER.LoadLevel, HeroAnimSets). |
| 3 | Misc anims DEVHEAD, EXPLOSION1, 2 (jj1level.h). | Four bytes: invincibility spark, boss bar head, two that are never used by the game. |
| 3 | Sounds UNKNOWN6, UNKNOWN9; anims NOTHING1, 2; UNKNOWN9 (jj1levelload.cpp:1060-1078). | SfxPush (0 in all files); the other three sounds and UnusedLevelAnim are loaded and never used. BORED2 also unused. |
| 3 | Two bytes before the water level are "unknown" (jj1levelload.cpp:892). | TimeLimit; overwritten from the difficulty (600/480/360/240 s), so unused. |
| 3 | Slide byte ICY: "0 normal, 1 shiver and slide, >1 only shiver" (jj1level.h). | Confirmed: SlideMode 1 changes the hero's friction, any value but 0 shakes a standing hero. |
| 3 | Header test "DD 1Ah" at offset 0 (jj1levelload.cpp:534). | 'gamepackage v 3.00' at 13h; the check word before the totals (xor 1234) must equal world*256+level. |
| 3 | Animation lengths taken as they are. | At load Count > 19 is cut to 19 and Next > 127 becomes 0 (no file needs it); FootOfs 0 becomes 31, OJ does the same when drawing (jj1standardevent.cpp:1108) (LOADER.LoadWorld). |

## Confirmed equal

- Map word (block 0-7, event 8-14, bit 15 black), stored by columns; block mask 8 x 8 cells of 4 px, bit 0 left.
- Time limits 10/8/6/4 minutes; out of time kills on Hard and Turbo only.
- View 320 x 167 over a 33-row panel; positions of score, time, lives, world, level, ammo, icon and energy bar.
- Weapon picture slides in over 26 steps; energy bar colours 24/17/80/32.
- Theme 8 pattern sky (80h-BFh, one cell per 4 px of scroll).
- Sky: 100 colours from 9Ch, 2 rows each; orb at x 256 - (ScrollX and 3), y 20, 4 pre-shifted blocks.
- Sound numbers 1-32 with their rates from the level file; level sounds jump/hurt/tally/done/bird lost.
- Tally label rows (y 40, 60, 80, 100, 140); time bonus per whole minute, 1000 displayed points a minute.
- Animation frame offsets: X signed, in units of 4 px, Y signed px.
- Level-file chunk order, checkpoint and next level/world fields; 99 = end of the episode.

## Unsure

- Boss bar head: the vertical offset in OJ depends on its animation's FootOfs, not worked out; use the rule in section 9.

## Extras

Widescreen view, FPS-style HUD, scaling, frame-rate display, player list, multiplayer scores, level title on the loading screen.
