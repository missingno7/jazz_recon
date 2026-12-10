# The hero

Paths are below `src/`, `jj1/level/` is left out: **frame** = jj1levelplayerframe.cpp,
**player** = jj1levelplayer.cpp, **player.h** = jj1levelplayer.h, **level** = jj1level.cpp, **lframe** = jj1levelframe.cpp,
**load** = jj1levelload.cpp, **bullet** = jj1bullet.cpp, **bird** = jj1bird.cpp.
All numbers were worked out from the code; nothing was run.

Units. Original: one pass = 1/59.7 s. OpenJazz: one step = 16.67 ms (level/level.cpp:197), so **1 step = 1 pass** within 1 %.
An OpenJazz speed `ITOF(v)` moves v/64 px per step (`dx >> 6`): PXS_RUN 325 = 5.08 px, PYS_FALL 350 = 5.47 px.
Position: OpenJazz `y` is the hero's feet; the original's PlayerX/PlayerY is the top left of a 32 x 32 box, feet at PlayerY + 32.
Event fields: OpenJazz magnitude/strength/points/multiA/multiB/pieceSize/pieces/angle = original Facing / Hitpoints / Score /
Par16 / Par17 / Par18 / Par19 / Par1A; byte 27 (Par1B) is not loaded by OpenJazz.

## 1. Running

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Speed grows 0.25 px/step every step; the top speed 5.08 is reached after 21 steps (0.35 s) (frame:249-275, player.h:81-91). | Whole numbers. From rest 1 at once, then +1 only when GameTick and 7 = 0; the top speed is **6 px per pass**, after about 40 passes (0.67 s). Speed is capped at 5 while walking uphill. Game.PlayLevel steps 4 and 7. |
| 1 | Letting go stops in 21 steps (49 px); pressing the other way brakes 0.44 px per step: 12 steps (27 px) (frame:255, 269, 277-291). Holding left and right runs right. | Letting go: -1 per 4 passes, 21-24 passes from 6 (60-78 px). Pressing the other way: 3 per 4 passes, 7-8 passes (16-26 px). Holding both slows down like letting go. Same in the air. Table: [issues.md](issues.md). |
| 1 | The "icy" byte is loaded as levelAnims[LA_ICY] and never used (grep of all src). | It is SlideMode. 1 = ice: letting go costs 1 per 8 passes, reversing 3 per 8. It is 1 in **all four HH94 levels** and in world 10. Jazz also trembles by 1 px when standing (Game.UpdateHero). |
| 1 | Fast feet always last 25 s, and multiply **both** x and y movement by 1.5 (frame:611-614, player.h:66), so jumps and falls are also faster. | SpeedBoostTime = Par16 * 60 passes (Par16 is 20 in every level, so 20 s). +-1 every second pass; top speed 8 / 10 / 12 px (Easy / Normal / Hard and Turbo), 4 in water; jump 2 stronger; falling cap 8 instead of 5; airboard up/down 4 instead of 2. Nothing else vertical changes. |
| 2 | The music returns to normal tempo 6.25 s before the boost ends (frame:618). | Tempo returns when the boost ends (or at death). |

## 2. Jumping and falling

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Falling starts at once at the full 5.47 px per step (`dy = PYS_FALL`, frame:449-451). | Falling speeds up: HeroSpeedY +1 every second pass, cap 5 (8 with fast feet or wind), and the move is **speed + 1** px: 2,2,3,3,4,4,5,5,6,6... px per pass. |
| 1 | Holding Down in the air does nothing (only C_DOWN in water, airboard, floats). | Holding Down in the air adds 1 to HeroSpeedY every pass: the same cap (6 px, 9 with fast feet) reached in 2-3 passes instead of 10; nothing while a jump still rises. |
| 1 | Rise is a target height (84 px + dx/8) at a constant 5.47 px per step (frame:390-399, 421-429). About 98 px standing, 140 at full speed. | PlayerVy := JumpPower - abs(speed) div 2 (JumpPower = -11 in every level). +1 every second pass; rising at most 6 px per pass. About 100 px standing, 136 px at speed 6, so the heights nearly agree, the curve does not. |
| 1 | Releasing the key: gravity 36/64 px per step (frame:405-411). | Releasing the key: PlayerVy +1 more on every pass. Shortest hop about 37 px (OpenJazz about 29). |
| 1 | High-jump feet add 16 px (player:505). | JumpPower - 1 each, worth about 12 px (100, 112, 124 px). Lost at death (JumpPower := SavedJumpPower). |
| 1 | A jump needs a free point 36 px above the feet in the middle only (frame:391). | HeadFree: 4 px cells at columns +3 and +5 of the hero's top row both free, and a floor within about 3 px (NoFloorNear). Game.CheckPlayerTiles. |
| 3 | The level's jump power is read (load:888) but never used. | JumpPower, -11 in all known levels. |
| 1 | Jump held while rising through a one-way tile jumps again in mid-air: the jump only asks for something solid 4 px below the feet (frame:390, 298). | A jump needs HeroSpeedY >= 0, so never while rising. A held key does jump again on landing, in both. Game.PlayLevel step 4. |

## 3. Walls, slopes, ceilings, hit box

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | A wall is one point 10 px above the feet, at the edges of a 24 px wide hero (frame:730, 770). A step higher than about 10 px stops him. | A wall only when **both** rows PlayerY+6 and +18 (26 and 14 px above the feet) are solid at column +0 (left) or +8 (right) of the 32 px box. Otherwise he moves the full speed, and if cell row PlayerY+$1E is solid he is lifted by the same number of px. So steps and kerbs OpenJazz stops at are walked up. Game.PlayLevel step 7. |
| 1 | The head is 24 px above the feet; three points are tested while rising (frame:474, 638). | The head is the top of the 32 px box. At the start of a rising pass columns +3 and +5 must be free (HeadFree); inside the pass only both +3 and +6 solid stops him. Low ceilings OpenJazz lets him into are closed. |
| 1 | Touch box for enemies, shots and pickups is fixed: 24 x 20 px (player.h:71-76). | The sprite of the current animation frame (Anims.AnimHitsBox, AnimHitsRectA), so crouching, jumping and running change what hits him. |
| 1 | Spikes: hurt when one of 4 points 4 px outside the body is **solid** in a $7E tile (frame:822-825, jj1level.cpp:215), so every solid side hurts, the top too. | Hurt when one of 4 points **inside** him (x+10 or x+20, y or y+27) is in a $7E tile, whatever the mask. He cannot get those points into solid cells, so a spike tile hurts only through its open cells: the top of a solid one is a floor, a blunt side is a wall. 521 of 1648 spike tiles have a solid top. Game.UpdateTileWindow. |
| 1 | One-way tiles (event 122) are open sideways too, because the side test uses checkMaskUp (frame:730, 770). | Only rising through them is free. For walking they are as solid as their mask (CellFree does not know them). |
| 1 | Downhill: 4 px corrections while the horizontal move is made in 4 px parts (frame:83-91). | After the move, if not rising: down by up to abs(speed) px while the cell below the middle is free, but only when there is floor within abs(speed) px (PlayLevel step 7, the `for I` loops). |
| 1 | At a wall only dx becomes 0; udx, which moves and animates him, keeps growing (frame:730-753, 770-793). He flies off at full speed where the wall ends, and shows the run animation while pushing. | HeroSpeedX := 0 in every blocked pass; the walk animation. Game.PlayLevel steps 7 and 10. |

## 4. Springs, wind, tubes, belts, warps

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Spring: rises to 21 px * magnitude above the spring's tile, at multiA * 20/64 px per step (player:778; frame:434-440). multiA is really the number of the spring's *animation*, so speeds run from 2 to 39 px per step by accident. | PlayerVy := Facing, PlayerY - 4, no early release. +1 every second pass, at most **13 px per pass**. Height above the last contact: -9: 92-102 px, **-15: 236-249, -20: 366-379**, -30: 626-639, -40: 886-899. OpenJazz gives about 237, **362, 467**, 677, 888 px (from feet at the bottom of the tile). Facing -15 is by far the commonest spring. Game.HeroVsActors. |
| 1 | Tube or wind upward: rises to a target 3 px (tube) or 17 px (float) * multiA above the tile (player:685-695, 791-798). | Every pass in the tile: WindY = -Par16 when Par17 = 1, else +Par16 (pushes **down**). Par18 <> 0: the speed is set at once; else +-1 per pass towards it; a key held against a sideways wind or belt stops the push: he walks against it at 1 px per pass, however strong it is. Caps: 8/10/12 px sideways, 9 px down, 13 px up (6 px while JumpActive, which landing does **not** clear: after any earlier jump, until a spring, an upward wind's end or a hit). Every zone in the levels has Par17 = 1. Game.CheckPlayerTiles, PlayLevel step 6. |
| 1 | Sideways tube = magnitude * 40/64 px per step, sideways wind = magnitude * 10/64 (frame:212). Wind 5 is 0.8 px, wind 10 is 1.6 px. | The speed goes to Facing px per pass (cap 8/10/12): wind 5 pulls up to 5 px, wind 10 up to the cap; tubes jump to it at once. |
| 1 | Leaving the top of an upward tube: no extra push. | Leaving an upward wind or tube gives HeroSpeedY := WindY * 4 (thrown out), JumpActive off. (A vertical tube with Facing 0 would also centre Jazz on the 32 px column; no level has one.) |
| 1 | A belt (modifier 28) moves the hero magnitude/16 px per step, on contact and without changing his speed (player:752-768). | It is wind that works only with feet on the floor: speed +-1 per pass up to Facing (1, 2 or 30 in the level data; cap 8/10/12). It is found by the tile at his centre. |
| 1 | Warp: 1 second after the first touch, white flash, no protection after it (player:745-756). | **15 passes** (0.25 s) after the last pass of contact, cyan fade (0,63,63), then 120 passes invincible. |
| 1 | Byte 27 is not loaded, so one-shot springs stay. Modifier 43 is not handled. | Par1B = 1: the spring vanishes after use. Modifier 43 = spring without animation. Neither occurs in the levels we have (v1.1 and HH94/HH95). |
| 1 | The airboard, carrots, shields and gem stay lying when not needed, by default (leaveUnneeded, setup.cpp:56). | Always taken, always score. |
| 2 | Tubes, winds and belts are silent (player:684-708, 752-768, 791-798). | The tile event's Sample on entering, and every 32 passes inside; pan $14 facing right, $3C left. Not silent in world 1 (ELECTR11), 5 and 30 (SPRING1). Game.CheckPlayerTiles. |

## 5. Water

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Water does not slow him sideways: up to 5.08 px per step (frame:249-293 never tests water). | At most **2 px per pass** (4 with fast feet), +1 per 16 passes, -1 per 2 passes. |
| 1 | Up and down reach 5.08 px, sinking 2.34 px per step (frame:345-386). | Sinking 1 px per pass (2 px every second one), Down key 2-3 px, held jump about 3 px up (4 with fast feet). |
| 1 | Leaving the water: a jump if the head is free (frame:357-366). | Full jump only within 10 px below the surface and with headroom; deeper, the jump key is a stroke of JumpPower div 3. |
| 1 | In water when the feet are 18 px under (frame:345). | In water when the **top** of the 32 px box is under WaterLevel. |
| 2 | The surface accelerates towards its target and never comes to rest (lframe:185-190). | The base moves 2 px per pass and stops; the surface is base + 16 + SinMul(15, GameTick * 8). Game.UpdateWaterLine. |

## 6. Airboard and bird

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | The board speeds up and slows down vertically like running, to 5.08 px (frame:303-343). | Up/Down give a fixed 3 px per pass (5 with fast feet) and it stops at once on release. Up needs HeadFree. |
| 1 | The bird chases with its own acceleration (bird:179-231). | It follows Jazz's recorded path: a trail of 32 positions, one per pass. Game.QueueBird. |
| 1 | It fires every 500 ms at enemies in a box 160 x 100 px ahead of and below it (bird:234-277). | Every **17 passes** (0.28 s), shot type BirdShotKind (30; 3 in LEVEL3.020), when a live enemy or boss is on the side Jazz faces, at any distance among the running actors, with BirdY-16 < actor Y < BirdY+48. Actors.UpdateActors. |
| 1 | The bird comes back after death (player/player.cpp:178 counts the old birds). | Lost at death, kept to the next level. |
| 1 | A second bird is refused, no score (player, case 34). | Taken, with score; still one bird. |
| 2 | A lost bird flies off up and to the right, until out of view (bird:166-173). | Up-left, 4 px and 2 px per pass, blinking. ShotFx.HurtHero, Game.QueueBird. |

## 7. Being hurt, shields, invincibility

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | **Touching a boss with a shield ends the level at once**: the touch calls hitEvent(255), which counts as killing it and runs the level end (player:725-731, level:431-435, player:462-472). Not for movement 37-44 bosses. | A boss touch is a normal hit: one shield charge or energy. It happens in LEVEL0.017 and 1.017, which have shields and a boss. Game.HeroVsActors. |
| 1 | 1.0 s without damage after a hit (PRT_HURT, player.h:59). | **120 passes = 2.0 s** (InvincibleTime $78), after every hit, also one taken by the shield or bird. |
| 1 | No real push: it sets dx, but the move uses udx; keys keep working (player:328-331, frame:719). | Thrown back 4 px per pass, away from where he faces, PlayerVy -5; **no control** until he lands or 62 passes. No push if the 4-hit shield is on. |
| 1 | Shield first, then bird, then energy. After a shield hit only 0.1 s of protection (player.h:63). | **Bird first**, then one-hit shield, then the 4-hit shield, then 8 energy. ShotFx.HurtHero. |
| 1 | Invincibility is always 10 s (player.h:62). | Par16 * 60 passes: 15 s or 20 s by level (0 in LEVEL3.020). |
| 1 | While invincible or just hurt, nothing kills: also not the pit or the clock (one `reaction` slot; hit/kill test it). | InvincibleTime only stops hurts. The pit and TIME UP still kill. |
| 1 | The shield is dropped at each new level (new JJ1LevelPlayer). | The 4-hit shield and bird go on to the next level; the one-hit shield does not (but it survives a death). |
| 2 | The hurt sound also plays when the bird is lost (player:321). | Only the bird sound then; a shield hit is silent. |
| 2 | Red flash for hurt; it always replays SE::INVULN in the last 2.2 s (frame:581, "FIXME hardcoded"; frame:970). | Blinks 3 of 6 passes, only when energy is below maximum. The pickup's own sound plays with 120 and 60 passes left. |
| 2 | Invincible: four stars circle him (frame:1022-1043). | One star left behind per pass, life 15 passes, wobbling; none while HurtTimer > 0. Game.UpdateSparkles. |
| 2 | Shield gems turn once per 1.02 s (frame:1049-1099). | OrbitPhase (128 a turn): +-2 per pass standing, by facing; + HeroSpeedX when moving, so 21 passes a turn at speed 6. Game.UpdateSparkles. |

## 8. Death

Lives, time and messages: [level.md](level.md) section 2; score and tally: section 1.

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | The dying Jazz drops at 5.47 px per step (frame:172-183). | He sinks slowly, about 2 px per pass, and only while his feet are free. UpdateHero + PlayLevel step 8. |
| 2 | The wait is 2 s (player.h:61). | About 8 passes per frame of the die animation (80 to 96 passes), then a 31-pass fade. The fade is red when DeathFadeKind = 1 (LEVEL0.006, 2.000, 3.020). |

## 9. Weapons and ammo

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Rapid fire: one shot per 1000/n ms: **1 s, 0.5 s, 0.33 s** (frame:532). With one pickup it is slower than tapping. | First pickup a shot every **16 passes** (0.27 s), each further one 1 pass faster, down to 7 passes (0.12 s). Lost at death, kept between levels. |
| 1 | TNT hits for 2 only events within 160 x 100 px of him (frame:495-508). | 2 HP from **every started actor** (started when its tile came within 4 columns and 2 rows of the view, up to 48), not only the near ones. Plus 6 explosions, 10 units of ShakeFrames, reddish fade for 15 passes. Game.DetonateAllActors. |
| 1 | "Type 3 is unknown, skip it and use TNT" (frame:142). | Slot 4 is the level-specific weapon. Pickups 39 (+15) and 40 (+2) fill it; it fires shot type Weapon4Shot from the level file (OpenJazz's levelAnims[LA_NOTHING3]; 0 in all known levels, so a plain blaster shot). No number key, but the weapon-change key reaches it. |
| 1 | When ammo runs out it goes down the list from the old weapon (frame:547). | It takes the **highest** of slots 4..1 that has ammo, else the blaster; the same after TNT. |
| 1 | A pickup selects its weapon whenever that type was at 0 (player/player.cpp:376). | Only when the blaster is in hand and slots 1-4 are empty. |
| 3 | Modifiers 14, 21 and 22-25 are not taken. | Any pickup is taken. 14/21 = +10/+1 to unused slot 6, 22-25 = costumes. None occur in the levels we have. |

## 10. Shots

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | After a hit an enemy ignores shots for 100 ms (T_FLASH, event/jj1event.cpp:148). | Every shot counts. ActorHitTimer (4) is only the flash. |
| 1 | A shot lives 1 second (T_BULLET, bullet:79). | No timer. It ends when it leaves the view (more than 32 px above, or below or beside the window), hits, or bursts on a wall. At most 16 shots exist; with none free the shot is lost but the ammo is still spent. |
| 1 | Bouncer loses energy: on a wall dy = 0, on a ceiling dy = 0; gets Jazz's full speed (bullet:73, 197-216). | Loses nothing: each blocked edge mirrors the speed, with gravity +1 every second pass, and it bursts after 16 bounces. Start speed gets HeroSpeedX div 4 **columns** (4 px each). Like any hero shot it ends off screen. ShotFx.UpdateShots. |
| 1 | Fires table entry "dir", and entry "dir + 2" if its x speed is not 0 (level:623-647). The sign is forced to the facing side. | Pattern byte: 0 and 4 = each of the 4 entries with VelX 0 or pointing the firing way; 1 = all entries; 2, 3 = one random falling piece. Hero's sets are the same either way; enemy sets with pattern 1 and 2 (worlds' shot types 4, 6, 7) are not. ShotFx.FireShot. |
| 1 | Gravity is only entry 0's number (set[12]), 0.5 px per step² each (bullet:219, 225). | Gravity is per entry, value 1: +1 px every second pass (0.5 per pass²). 2 and 3 = blast at once. 4 = start an actor instead (OpenJazz has this one). |
| 2 | No spark where a shot hits (B_FINISHANIM is not used). | Spark animation HitAnim at the hit (ShotFx.SpawnSpark). |
| 2 | Starts at the shoot animation's x and 10 px (5 when crouching or looking) above the feet (frame:521). | Hot spot of the shoot (or crouch) animation: standing (x-1 or +8 columns, y+23), crouching y+28; the sprite is centred on y, a left shot starts one sprite width left. |
| 2 | A shot gets Jazz's speed only when both go the same way (bullet:227). | A hero shot moves Vx + ScrollDX div 4 columns: it follows the camera in both directions. |

## 11. Camera, look, animation

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | Look: after 1 s the view slides 64 px in 1 s, up and down alike (frame:909-921). | After 60 passes, 2 px per pass, to **60 px down, 74 px up**. Up only when he stands still. |
| 2 | The camera lags by speed and frame rate (frame:924-932). | Jazz is at x 146, y 78 of the 320 x 167 window; the camera moves at most 8/10/12 px sideways and 7/8/8 px vertically per pass (Easy/Normal/Hard+Turbo). |
| 2 | No screen shake for the player's TNT (no shake code outside a guardian). | ShakeFrames 10 after TNT: 40 passes of up to 10 px. |
| 2 | The run animation only at full speed (frame:852). | From speed 4 up. |
| 2 | Every frame lasts 75 ms (frame:952). | FrameDivTab[speed] passes: 5, 5, 5, 4, 4, 4, 3 for speeds 0-6. |
| 2 | Missing: spinning jump. | JumpAnimPhase < 3: at speed 4 or more, 3 of 10 jumps; always with fast feet. |
| 2 | Missing: bored animation. | After IdleLimit (375) passes without input, with sound, for 513 passes. |
| 2 | Missing: pushing a wall. | After about 106 passes (1.8 s) against a wall the lean animation; SfxPush (OpenJazz's LSND_UNKNOWN6) then and every 128 passes (the counter runs every second pass). The count starts again when no direction is held or he shoots. |
| 2 | Stop animation when still moving against his facing (frame:854-855). | Key pressed against the motion = skid slots 32/33 (OpenJazz's "SUCK"); no key but still moving = stop slots 34/35; both are slots 16/17 when SlideMode = 1. |
| 3 | Uses die slot 31 when facing right (frame:833). | Only slot 30. Both hold the same animation in the data, so nothing is seen. |
| 2 | One afterimage with fast feet (frame:982). | Two from the last 4 and 2 passes (one at detail level 2). |

## Confirmed equal

- Hits to die: 5 on Easy, 4 on Normal, 3 on Hard and Turbo; a carrot gives back one hit.
- Level time 10 / 8 / 6 / 4 minutes, and only Hard and Turbo kill when it runs out.
- Ammo: +15 and +2 per pickup, TNT +1.
- Shot speeds: 4 px * x entry, 1 px * y entry per step; the gravity step 0.5 px.
- Score: all values times 10 on screen.
- Turbo: normal enemies take one more hit.
- Without rapid fire: one shot per press of the key.
- Jump height (within about 4 px), hop height after a hit (about 28 px).
- The bottom of the map kills; the hero returns to the checkpoint and the level is loaded anew.
- Warp target: the top of the 32 px box at the top of the target tile.

## Unsure

- The shield-ends-level bug: it was followed for a boss that is an ordinary OpenJazz event (movement 0, LEVEL0.017 and 1.017). For the special class with movement 60 it was not followed.
- Enemy touch differs in shape, but the size of the difference depends on each sprite; only the rule is given.

## Extras

Several birds at once, "leave unneeded" option, slow motion option, wide screens and scaling, multiplayer: OpenJazz additions.
