# Enemies, bosses, pickups and other actors

OpenJazz files are under `src/jj1/level/`: **SE** = event/jj1standardevent.cpp, **EV** = event/jj1event.cpp,
**GU** = event/jj1guardians.cpp, **BR** = event/jj1bridge.cpp, **LV** = jj1level.cpp, **LL** = jj1levelload.cpp, **LF** = jj1levelframe.cpp,
**LP** = jj1levelplayer.cpp, **PF** = jj1levelplayerframe.cpp.

Units: an original pass is 1/59.7 s (16.75 ms); an OpenJazz step is 1/60 s, so one pass is taken as one step. `ES_FAST` = 3.75 px/step,
`ES_SLOW` = 1.25 px/step, both divided by `speed` (= MoveDelay + 1). Original columns (4 px) are converted to px. 1024 = a full turn.
Tile counts cover all levels of v1.3: episodes 1-6, A-C (the CD) and Holiday Hare 1994. "Unused" = in none of them.
Grade 1 = changes play, 2 = seen or heard, 3 = data fields, naming, rare.

## 1. Timing that touches every actor

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Fires when `ticks % (bulletPeriod * 32)` is near its end: FireSpeed 100 = 3.2 s. All enemies with the same period fire together (SE:896-909). | Each actor has its own FireTimer, +1 per pass; it fires when it reaches FireSpeed: 100 = 1.68 s. OpenJazz enemies shoot about half as often. (Actors.UpdateActors) |
| 1 | Always enters a shooting state and stands still for animation length * animSpeed * 32 ms, shot at the end (SE:126-133, 914-930). | If FireL/R = WalkL/R (about 152 tiles) the shot leaves at once and the actor keeps moving. Otherwise it stands, plays FireL/R and shoots when step Count-2 is reached, then resumes. (Actors.UpdateActors) |
| 1 | Walkers and seekers move `ES_FAST` = 3.75 px per step (SE:150-188). | One column = 4 px every MoveDelay+1 passes, so 6% faster. (Actors.UpdateActors) |
| 2 | One animation frame lasts (AnimSpeed+1) * 32 ms (SE:1043; GU:409; BR:125). | (AnimSpeed+1) passes = * 16.75 ms: animations run almost twice as fast. (Actors.UpdateActors) |
| 2 | Start frame = gridX + gridY; everything of a kind steps in unison (SE:1043). | Start frame = Random(31) per started actor, own AnimTimer each (AnimFrame is then reduced by Count). RandSeed is 0 at level start. (Game.ActivateTileEvent) |
| 1 | Every actor starts facing left (SE:64-107). | Facing starts as event byte 8; 0 becomes -1, so +1 starts to the right (33 walker tiles of kinds $02/$04). (Loader.LoadLevel) |

## 2. Hits, damage, hit boxes

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | With a shield, a touched modifier 0 or 8 event is hit with 255: it dies at once whatever its hit points. **A shielded touch therefore also kills a boss whose movement is <37 or >44 and ends the level** (LP:725-731, LV:415-448). | Shield contact takes 1 hit point per pass of contact, modifier 0 only; the shield loses one charge only when the enemy dies. A boss (modifier 8) takes nothing and HurtHero runs, which costs a charge. (Game.HeroVsActors, ShotFx.HurtHero) |
| 1 | Hits are kept in the map cell, so a wounded enemy stays wounded when it leaves the screen and comes back (LV:415-446). | Hit points live in the actor slot; a dropped actor restarts with full hit points at its start tile. (Game.ActivateTileEvent) |
| 1 | For 100 ms after a hit the event cannot be hit; the shot flies on through it (EV:148, jj1event.h:50). | No immunity. Each shot that touches takes 1 hit point and is used up, every pass. (ShotFx.UpdateShots) |
| 1 | Modifier 0 always hurts, also with 0 hit points (LP:720-735). | Hurts only with Hitpoints > 0. Modifier 0 with 0 hit points is picked up without effect (score, freed). Case: kind $00 tiles with a blank sprite, LEVEL1.011 event 32 (25 tiles) and LEVEL0.008 event 34 (4 tiles), are invisible 32x32 damage areas in OpenJazz and nothing in the original. (Game.HeroVsActors, Anims.AnimHitsBox) |
| 1 | Kind $2D (45) becomes a 32x32 event that hurts (SE:88-92, LP:720). | $2D is a tile that tints sprites passing behind it; it is never an actor. 16 tiles in LEVEL0.010/1.010 hurt only in OpenJazz. (Game.ActivateTileEvent, Game.DrawForegroundTiles) |
| 1 | Hero box is fixed: x+4..x+28, feet-20..feet px. Enemy box = the sprite of one animation, 2 px smaller per side, at the place last drawn (LP:382, SE:968, EV:229). | Hero box = his current sprite's rectangle, 4 px smaller per side. Enemy box = the sprite of the current step, placed by its offsets, and of every chained part (`Next`, up to 9). A sprite $FF has no box. (Anims.SetAnimBox, Anims.AnimHitsBox) |
| 1 | Shots test the same single rectangle (jj1bullet.cpp:170). | Shots test the current step and all chained parts. (Anims.AnimHitsRectB, ShotFx.UpdateShots) |
| 1 | Platform with hit points cannot be destroyed: takeEvent returns false for modifier 6 (LP:653). | Dies like an enemy, with score and kill count: kind $24 modifier 6, 4 hits, 39 tiles in LEVEL0.009/1.009. (ShotFx.UpdateShots) |
| 1 | No contact test in MedGuardian / DeckGuardian, and movement 37..44 never hurts: bosses $29 and $2C are harmless to touch (GU:72-387, LP:723). | Modifier 8 with Hitpoints > 0 always runs HurtHero. (Game.HeroVsActors) |
| 2 | Hit that does not kill: no spark, no sound (EV:145-162). | SpawnSpark(ShotTypes[IntelType and $1F].HitAnim) at the shot + ShotTypes[IntelType and $1F].HitSfx, panned. The index is the victim's kind, not the shot's. (ShotFx.UpdateShots) |
| 2 | Hit flash: sprite in colour 0, blinking, 100 ms (SE:1079). | Sprite in one solid palette colour, 4 then 3, 2, 1 on 4 successive passes. (Actors.UpdateActors, ActorHitTimer) |
| 1 | An empty sprite gets a 32 x 32 box (EV:207, SE:1084): invisible pickups and enemies can be touched, and an enemy can be shot and hurts in steps where nothing is drawn (the hands of LEVEL0.034, 1.034 and 0.052). | Sprite $FF has no box: nothing can touch or shoot it. Only springs keep one: their empty sprites become sprite $FE, 32 x 32. (Anims.AnimHitsBox, AnimHitsRectB, Loader.LoadWorld) |

## 3. Start, removal, order

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Every step, any event tile within 5 tiles of the view that has no live event gets one; no limit (LF:69-125). | Start window around the screen's top-left tile: columns -4..+12, rows -2..+8. Full scan at level start, respawn and warp; afterwards only the row/column scrolled in. `EventSpawned[tile]` stops a second start; lowest free of 48 slots; none free = no start until it is scrolled in again. (Game.UpdateTileWindow, Game.ActivateTileEvent) |
| 1 | Removed when its position is >192 px sideways or >160 px vertically outside the view **and** its start tile is >1 tile outside (EV:293-299). | Removed by position only; px left/above/right/below of the screen's top-left corner, by last pass's actor count: 0-5 actors 1280/320/1600/512; 6-10 640/192/960/384; 11-20 320/160/640/320; 21-30 192/128/512/288; 31+ 128/96/416/288; platforms 480/192/800/384. Bosses stay when LevelKind >= 3. (Actors.UpdateActors) |
| 1 | An event whose tile is in range and which has no live event is created at once, e.g. at its tile again after it was removed. | Removal only clears EventSpawned; it restarts when its tile is scrolled in again. (Actors.UpdateActors) |
| 1 | A child made by a shot (type 4) has the shooter's grid cell, hence the shooter's hits and event time: shooting it wounds the boss in LEVEL0.023 (jj1bullet.cpp, SE:54, EV:150). | SpawnActor copies a fresh event into its own slot; Facing is 0 or -128, EventNo = the slot number (original quirk). (ShotFx.SpawnActor) |
| 2 | Step order: shots, hero control, events, hero movement (LF:128-139). | Hero physics, actors in slot order 0..47, camera, start window, contact (slots 0..47), then shots, sparks, effects. (Game.PlayLevel) |
| 1 | Each animation is placed by its own FootOfs, except kinds $02, $04 (left one for both) and $1A (**right** one for both) (SE:70, 99, 1094-1098). Springs stand 3 px too low and need feet at tile top + 27, so those with the floor at + 24 (1 in LEVEL1.037, 6 in LEVEL2.037) never work; invisible springs are 15 px too high. | Placed once, at its start: ActY = tile bottom - FootOfs of **WalkL**, for every kind; all its animations are drawn from there. A spring covers tile top + 20..32. (Game.ActivateTileEvent, Actors.UpdateActors DoSpring) |
| 2 | + 1 px in x and y on every event (SE:1112-1118); the y pixel is usually lost in rounding. | No such offset. |

## 4. Movement kinds (IntelType)

A kind not in this table is the same apart from sections 1-2, or is unused and has no code (noted at the end).

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | **$06** path flyer (416 tiles): one path entry per step, MoveDelay ignored (SE:196-210). | One entry every MoveDelay+1 passes; 49 tiles have MoveDelay 0, 140 have 1, 227 have 2, so most fly too fast. The path index starts at entry 2 and wraps to 2, so OpenJazz's first entry is never played. (Actors.UpdateActors DoPathFlyer) |
| 1 | **$07** snake (79 tiles): head only, dies at the first kill (SE:196-210). | Head + Par17 segments (animation Par19) + tail (Par18), Par1A path entries apart. Each lethal hit removes a segment and restores the hit points, so 10, 4 or 2 extra lives. (Actors.MoveSnake, ShotFx.UpdateShots) |
| 1 | **$22** launcher (162 tiles, 13 levels): rises Par16*12 px with eased speed, divided by MoveDelay+1, then waits Par17*50 ms (SE:404-426, 800-815). | Jumps at Par16 px/pass, every 4th pass +1 (down to +5 at most), so the height is 2v^2+v px: v=10 -> 210 (OpenJazz 120), 5 -> 55 (60), 3 -> 21 (36), 2 -> 10 (24). Rests Par17 passes (60 = 1 s, OpenJazz 3 s), Sample at each take-off, the base is OrgY, the tile's top. (Actors.UpdateActors DoJumper) |
| 1 | **$1F** (62 tiles, 47 of them platforms): walks horizontally from wall to wall at 3.75 px (SE:366-373, 755-765). | Lissajous round its tile: x = Par16*sin(Par18*t + 4*Par1A), y = Par17*cos(Par19*t + 4*Par1B) px, t = GameTick; negative Facing reverses. Typical: Par16 114 or 132, Par18 6, Par17 0 = a smooth ride of +-114 px in 171 passes. (Actors.MoveGlider) |
| 1 | **$1E** (21 tiles): the same turning as $1D with abs(cos): it bounces at the horizontal (SE:349-364). | A real pendulum: angle = 256*sin(phase), phase = 4*Par1A + t*(template Facing+1); swings a quarter turn to each side. Hub and chain drawn. (Actors.MoveChainPendulum) |
| 1 | **$1D** (29 tiles): angle = 4*angle + magnitude*ms/13 (= 1.28*Facing per step), centre pushed down by the radius, only the ball drawn (SE:332-347). | Angle = 4*Par1A + GameTick*(template Facing+1): Facing -13 turns 12 per pass (OpenJazz 16.7). Radius = Par19*(Par18+1) (OpenJazz one spacing short); centre = the tile's top left. Hub sprite Par16 and Par18 chain links (sprite Par17) are drawn. (Actors.MoveChainSpinner) |
| 1 | **$27** (37 tiles, LEVEL0.009/1.009): todo, never falls (SE:475-479). | When ridden, or the hero is in its columns at any height, counts Par16 (60) passes, then plays Sample and falls: speed +1 px every 2nd pass, up to 6. When the hero leaves, it stops and the count starts again, but the speed is kept: after the next 60 passes it falls on at that speed. (Actors.UpdateActors DoDropPlatform) |
| 1 | **$0C** (232 tiles) and **$10** (228, 33 of them shootable platforms in LEVEL1.031): 1.25 px per MoveDelay step (SE:238-245, 268-274). | 4 px per MoveDelay step, 3.2 times as fast. $10 keeps its starting Facing, passes through everything and is freed one screen off the screen. (Actors.UpdateActors) |
| 1 | **$35** (75 tiles): 1.25 px, under water only, turns at walls (SE:523-535, 844-860). | Ledge walker ($02) at 4 px per step while ActY+FootOfs-3 > WaterLevel, so it also turns at ledges. Above water it stands and shows animations Par16/Par17. (Actors.UpdateActors DoWaterWalker) |
| 1 | **$1B** (36 tiles, incl. platforms): static (SE:538-547). | While the water line is on the screen, moves 1 px per pass until its feet are on the line; faces the hero. While the line is off the screen it stands at its start height. (Actors.UpdateActors DoFloater) |
| 1 | **$03**: walks to the hero through walls and over edges (SE:159-166). | Moves 4 px per step towards the hero, stops at a wall or ledge and when within 10 columns. Includes the boss of LEVEL2.000. (Actors.UpdateActors DoLedgeChaser) |
| 1 | **$04**, **$24**: fall at 3.75/(MoveDelay+1) px per step (SE:168-188, 454-473). | Falls 1, 2, 2, 3, 3, 3... px per **pass**, independent of MoveDelay. (Actors.UpdateActors DoWalker) |
| 1 | **$24** (68 tiles): turns at the edges of the screen (SE:819-840). | Turns at walls, and when it is more than 30 columns (120 px) past the hero. (Actors.UpdateActors DoHeroWalker) |
| 1 | **$0B** (403 tiles, all modifier 7): sinks 3.75/(MoveDelay+1) px per step (SE:230-236). | Sinks 1 and 2 px on alternate passes (1.5 on average), MoveDelay ignored. (Actors.UpdateActors DoSinker) |
| 2 | **$0D** (139 tiles): 1.25 px per step (SE:247-254). | 1 px per step. (Actors.UpdateActors DoUpDownMover) |
| 1 | **$08** (2 tiles, LEVEL3.020): todo (SE:212). | Flies to where its shot would meet the hero (ShotAim) and fires there by itself. (Actors.UpdateActors DoAimFlyer) |
| 2 | **$1A** spring: shows WalkL only while the hero overlaps it, else WalkR (SE:742-749). | Rests in WalkR; when used it plays animation Par16 once to its end. (Actors.UpdateActors DoSpring, Game.HeroVsActors) |
| 2 | **$28** (42 tiles, LEVEL0.003): an empty event, no drawing (SE:86). | Tile whose foreground shows sprites as through an X-ray (detail level >= 1). (Game.DrawForegroundTiles, Game.FillTileXray) |
| 2 | **$2A** (52 tiles, LEVEL0.004/1.004), $2B: empty event (SE:87). | Strip 8 columns x 16 rows that shows the picture above it upside down in palette row $20 ($2B: $30). (Game.DrawMirrorStrip) |
| 2 | **$2D** (16 tiles): see section 2. | Tile that tints the sprites behind it (detail >= 1). (Game.BlitTileTinted) |
| 3 | **$16** todo (unused). | Falls 4 px per pass; below the screen it restarts above it at a random column of 64; shoots from the screen top every MoveDelay+1 passes. (Actors.UpdateActors DoStoneRain) |
| 3 | **$18** todo (unused). | Rolls between walls; MoveDelay +1 at every 128th PIT tick; with Par1B = 1 it rests until shot. (Actors.UpdateActors DoRoller) |
| 3 | **$0E** todo (unused). | Walks +-Par16 columns round its origin, 4 px per step. (Actors.UpdateActors DoPacer) |
| 1 | **$0F** (85 tiles, LEVEL0.038 and 1.038: a squid, 3 HP): todo, does not move. | 1 px per MoveDelay + 1 = 2 passes up or down to the hero's height, stops at walls. (Actors.UpdateActors DoVertChaser) |
| 3 | **$20**: horizontal, +-pieceSize tiles (SE:771-778; unused). | Pendulum without chain, radii Par16/Par17, start angle 4*Par1A. (Actors.MovePendulum) |
| 3 | **$01**: 3.75 px per step (SE:143; unused). | 1 px per step through everything; Par16 = 1 wraps it to the top of the screen. (Actors.UpdateActors DoFaller) |
| 1 | **$2F**: no case (only made by the boss shots of LEVEL0.023). | Shot that runs along the floor (shot type mode 4). (Actors.UpdateActors DoCrawlShot) |
| 1 | **$32**: no case (made by boss $31). | Ball that rebounds lower each time and dies at a wall. (Actors.UpdateActors DoBouncer) |
| 1 | **$33**: no case (made by boss $30). | Owl egg: falls, cracks, 180 passes harmless, bursts, the bird flies to the owl and circles it. (Actors.MoveOwlEgg) |
| 1 | **$3D**, **$3F** (minions of the bosses of worlds 40 and 41): no case. | $3D a bird circling in on the hero (1 HP, hurts); $3F a spiked mine round boss $3E (hurts, 100 HP). (Actors.MoveDevanBird, MoveSpikeMine) |
| 2 | **$39** (17 tiles, LEVEL0.038, 1.038), **$3A**: no case. | An invisible source of harmless bubbles that rise 1 px per pass to the water line. (Actors: DoBubbleSource, DoBubble) |
| 3 | **$36-$38**: no case (in no level). | $36 path flyer under water; $37 turns to the hero every Par16 passes; $38 catches the hero and throws him up at -15. (Actors: DoSwimmer, DoTurner, DoLauncher) |
| 3 | $05 $09 $0A $11 $12 $13 $14 $17: todo or guessed behaviour (SE:190, 218, 224, 230, 256, 276). | No code: such an actor stands still. $17 only names the event of a flip tile. (Actors.UpdateActors) |
| 3 | Any kind without its own case turns to the hero (SE:864-869). | Only $00, $0B (on the floor), $1B and $37 turn to the hero. (Actors.UpdateActors) |

## 5. Modifiers (what touching or shooting does)

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | **$1F** water valve works by touch, whatever its hit points, and stays (LP:785). | Works only with Hitpoints <= 0: 18 of the 40 valves (LEVEL0.014/1.014) have 1 hit point and must be shot. It then vanishes with spark and Sample. (Game.HeroVsActors) |
| 2 | Water target = the bottom edge of the valve's tile (+2 px) (LP:787). | WaterTarget := ActY (the sprite's top); the surface is then that + 16 + 15*sin(8*GameTick). (Game.HeroVsActors, Game.UpdateWaterLine) |
| 1 | **6** platform: catches when the feet are -4..+9.5 px round its top, and the head is free (SE:952-963). | Catches when PlayerY is between top-30 and top+5 (feet at PlayerY+29 snap to the top), hero column +6 > left and hero column < right-2 columns; the hero's vertical speed is not tested; one platform at a time, lowest slot first. He is carried by the px it moved in this pass, stopped by walls; a ceiling throws him off. (Game.HeroVsActors, Game.PlayLevel step 11) |
| 2 | **$26** board off: only clears the flag (LP:810). | The board flies off as an effect. (Game.HeroVsActors, Game.PlayLevel) |
| 2 | **$07** shot to pieces adds its points as score (LP:511, 661). | Score only for enemies, platforms and kind $15; a shot pickup scores when it is collected. (ShotFx.UpdateShots) |
| 3 | **$2B**: not handled (unused). | As $1D without the spring's animation. (Game.HeroVsActors) |
| 3 | **$16-$19**: cannot be collected (unused). | Give the hero another animation set. (Game.CollectPickup) |
| 3 | **$0E**, **$15**: cannot be collected (unused). | Large / small pack of ammo type 6. (Game.CollectPickup) |
| 3 | **$1D** once-only spring (Par1B = 1) not read (unused). | The spring is freed and its tile event erased after one use. (Game.HeroVsActors) |

## 6. Counts, scores, difficulty

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Bosses have the file's hit points at every difficulty (SE:883-888). | +20 on Normal, +30 on Hard, +40 on Turbo for modifier 8 (so a 20-point boss has 40/50/60). (Loader.LoadLevel) |
| 2 | Kills are counted for modifier 0 only (LP:664). | Every actor that dies by a shot except kind $15 counts, including platforms and the boss. (ShotFx.UpdateShots) |
| 3 | Difficulty byte is only a minimum (LF:75). | Also 3 = Easy and Turbo, 4 = Normal only, 5 = Easy and Normal. 3 is used: 25 pickups in LEVEL0.038/1.038, which OpenJazz shows on Turbo only; 4 and 5 nowhere. (Game.ActivateTileEvent) |

## 7. Bosses

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | The last hit ends the level at once (LP:459-466). | BossDeathTimer $7E falls every 2nd pass (4.2 s): explosions, shaking, the body sinks to the floor; then all actors are cleared and the level ends. (Actors.UpdateActors, Actors.StartLevelEnd) |
| 2 | Bar = percent of the file's hit points, 100 px high (EV:326-342). | Bar height in px = hit points left; bottom at row 140 of the view. (Game.RenderFrame, Game.DrawBossBar) |
| 1 | **$2C** (44, LEVEL0.019, 60 HP): stands, faces the hero, shoots, harmless. | Dash boss: 3 arches of 128 passes -> dashes to the hero's tile column -> four shots -> dashes home. (Actors.MoveDashBoss) |
| 1 | **$2E** (46, LEVEL0.023, 80 HP): stands and shoots (todo, SE:517). | Walks to column 40 -> leaps at the wall -> hops back -> evil eye drags the hero for 200 passes -> walks home. (Actors.MoveBigBoss) |
| 1 | **$30** (48, LEVEL0.022, 45 HP): stands. | Owl: flies over the hero -> drops an egg (event 4, kind $33) -> home -> waits 200 passes; after five eggs it patrols. (Actors.MoveOwlBoss) |
| 1 | **$31** (49, LEVEL0.020, 40 HP): stands and shoots. | Tank: paces; its volleys alternate shot types 4 and 9 (9 starts the bouncing ball $32). (Actors.MoveTankBoss) |
| 1 | **$34** (52, LEVEL0.021, 20 HP): stands. | Walks to the wall -> turns -> leaps at the hero, the screen shakes -> walks home. (Actors.MoveSlamBoss) |
| 1 | **$29** MedGuardian (LEVEL0.018, 25 HP), first half: eight of +-192 x +-64 px, 4.1 s, a shot every FireSpeed*25 ms = 1.9 s (GU:186-279). | +-160 x +-60 px, 256 passes (4.3 s), a shot every FireSpeed (75) passes = 1.26 s. (Actors.MoveDevonShip) |
| 1 | **$29**, second half: hops along a sine; the block it breaks becomes tile `magnitude` (GU:285-371). | Throws off its upper part; hops 4 px per pass with gravity; on landing trembles 20 passes, then the tile under it in row 14 becomes tile 5 and it hops on. It does not shoot. (Actors.MoveDevonShip) |
| 1 | **$03 modifier 8** (LEVEL2.000, 20 HP): walks through walls. | Ledge chaser, stops at walls and ledges (section 4). (Actors.UpdateActors DoLedgeChaser) |
| 1 | **$3C** (LEVEL0.040) DeckGuardian: parts after 8, 16, 24 hits; no helpers, harmless (GU:72-160). | 24 HP + 20 on Normal, parts by thirds of it (44, 29, 14); starts three birds (event $74, kind $3D) whenever none is left; own ending that rebuilds the machine's tiles, timer every 4th pass. (Actors.MoveDevanBoss) |
| 1 | **$3B** (LEVEL0.039), **$3E** (LEVEL0.041), 20 HP + 20: stand still. | $3B runs or vanishes between two places and fires bursts (Hard and Turbo turn on a hero behind it); $3E floats with 3 + difficulty spiked mines, 256 passes calm, then a 1024-pass whirlpool that drags a hero under water. (Actors.MoveGunnerBoss, Actors.MoveWhirlBoss) |

## 8. Bridges ($1C, 32 tiles)

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 1 | Sag under the hero = distance to the nearer end / 8 (at most length/16), at once; Par17 is not used for it (BR:81-96). | The plank under the hero sinks 1 px per pass down to Par17 * sin (half wave over the length) and rises 1 px per 2 passes; the other planks follow in quarter sines to both ends. Par17 30: 30 px deep, OpenJazz 12. (Actors.UpdateBridge) |
| 1 | Par17 is used as a y offset: top = tile top + Par17 - 10 (BR:42, 131). | Height does not depend on Par17: tile top + 32 - FootOfs (normally +1). Data Par17 7/10/30: OpenJazz is 4 px too high / about right / about 20 px too low. (Actors.StartBridge) |
| 3 | No limit. | At most 32 planks and 4 bridges at once; with the 4 entries taken, the hero falls through the bridge that has none of its own. Planks sink 1 px per pass and rise 1 px per 2. (Actors.StartBridge) |

## 9. Pictures and sounds of dying

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | The event stays and plays its finish animation; MA_EXPLOSION1 is always drawn over it (SE:1033, 1125-1129). | The slot is freed at once; one spark DeathSparkL/R at the actor's place (0 = ShotTypes[IntelType and $1F].HitAnim at the hit). No extra explosion. (ShotFx.UpdateShots, ShotFx.SpawnSpark) |
| 2 | Finish animation bit 7: six copies at fixed places on a half circle (SE:1055-1071). | Bit 7: six separate pieces thrown out with speed and gravity. (ShotFx.SpawnSpark, ShotFx.UpdateSparks) |
| 2 | Finish animation: animSpeed * 8 ms per frame (SE:604, 1035). | One frame every 2nd pass (33 ms), whatever the event's AnimSpeed. (ShotFx.UpdateSparks) |
| 2 | Shield kill: the enemy falls straight off at high speed (SE:583-590). | Its current frame flies off as an effect: sideways with the hero's speed/4 +-1, first upwards. (Game.HeroVsActors, ShotFx.SpawnFxSprite) |
| 2 | Sound without position (EV:131). | Panned by its column on the screen. (Audio.PlaySfxPan) |
| 2 | Byte 2 ignored: sprites never pass in front of the foreground tiles by it (LL:713). | Nonzero = drawn in front of foreground tiles (1343 tiles in the levels). (Game.DrawForegroundTiles) |

## 10. Destructible tiles ($15, 409 tiles)

| Grade | OpenJazz does (file:line) | The original does (UNIT.Routine) |
|---|---|---|
| 2 | The finish animation delays nothing but stays on the spot (SE:300-306). | On the last hit the tile becomes block Par16 at once, with the spark, Sample and Score. (ShotFx.UpdateShots) |
| 3 | Par17 unused. | After a hit that does not kill, block Par17 is shown (0 = none; 0 in every known level). (ShotFx.UpdateShots) |

## 11. The event record, byte by byte

| Byte | OpenJazz's name | Original name and use (Globals.EventRec) |
|---|---|---|
| 0 | difficulty (minimum) | Difficulty; also codes 3, 4, 5 (section 6) |
| 1 | not loaded | Shots: number of shots it may fire, 0 = no limit (0 in every level) |
| 2 | reflection (loaded, never used) | **InFront**: drawn in front of foreground tiles. Not a reflection |
| 3 | not loaded | FxAnim: animation that rises from a collected pickup (0 in every level) |
| 4 | movement | IntelType |
| 5, 6 | anims left / right | WalkL, WalkR |
| 7 | not loaded | AnimFrame: working byte |
| 8 | magnitude | Facing: start direction; also spring speed, belt push, turning speed - 1 |
| 9 | strength | Hitpoints |
| 10 | modifier | Modifier |
| 11 | points | Score, x10 |
| 12 | bullet | FireType |
| 13 | bulletPeriod (x32 ms) | FireSpeed, in **passes** (16.75 ms) |
| 14 | not loaded | FireTimer: working byte |
| 15 | speed - 1 | MoveDelay |
| 16 | not loaded | MoveTimer: working byte |
| 17 | animSpeed - 1 (x32 ms) | AnimSpeed, in **passes** |
| 18 | not loaded | AnimTimer: working byte |
| 19 | not loaded | never read; 0 in every level |
| 20 | not loaded | EventNo: set by the loader to the event's own number |
| 21 | sound | Sample |
| 22 | multiA | Par16, by kind: path, jump speed, range, radius, hub sprite, planks, seconds, target column |
| 23 | multiB | Par17, by kind: pause, sag, y radius, link sprite, segments, target row |
| 24 | pieceSize | Par18, by kind; **for $1D/$1E the number of links**, for $1F the x speed, for $07 the tail animation |
| 25 | pieces | Par19, by kind; **for $1D/$1E the link spacing** (the product is the same), for $1F the y speed |
| 26 | angle (signed) | Par1A, unsigned byte: start angle / 4, segment spacing |
| 27 | not loaded | Par1B, by kind: start angle 2, one-use spring, sleeping roller; also working byte |
| 28, 29 | finish anims | DeathSparkL, DeathSparkR; bit 7 = six pieces; 0 = the kind's hit spark |
| 30, 31 | shoot anims (0 = walk anim) | FireL, FireR. 0 is **not** special: animation 0 is shown. Equal to WalkL/R = shoot while moving |

Bytes 22-27 hold radii up to 132: read them unsigned for $1F.

## Confirmed equal

- Byte offsets of every field OpenJazz loads.
- Pickups with hit points must be shot first and are then collected at any distance.
- Turbo: +1 hit point for modifier 0 enemies.
- Score of an enemy or pickup = byte 11 x 10.
- Path records: signed offsets from the start tile, shared by $06 and $07.
- $00 turns to the hero; $21/$23 approach only while he looks away.
- $02 turns at walls and ledges, $04 walks off ledges.
- $29 changes its behaviour at half its hit points.
- Boss bar's place (x 280-292, bottom y 140); bridge length = planks x spacing.
- Events from 122 up and the kinds $25/$26 are tile properties, not actors.

## Unsure

- Event number 121: OpenJazz starts < 121 (LF:74), the original < 122. Only use found: 5 belt tiles ($1C) in LEVEL3.020, which the original reads from the tile; there OpenJazz has no belt. Other effects not checked.
- Whether the OpenJazz-only damage tiles (section 2) can be reached by the hero.
- Jumping off a moving platform (interplay of the jump code with the catch test) was not compared.

## Extras

No slot limit, wider activation for larger views, birds as a flock, optional "leave unneeded" pickups, multiplayer event state.
