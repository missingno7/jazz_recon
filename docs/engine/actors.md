# Actors (enemies, pickups, platforms, bosses)

Source: Actors (`UpdateActors` and the routines it dispatches to), Game (activation, contact, pickups), ShotFx (shots, sparks),
Loader (`LoadLevel`), types in Globals. PROVEN = read from the matched code; COMM = community name; other labels inline.

## Units

| quantity | unit |
|---|---|
| `ActX`, `OrgX`, `PlayerCol`, `ScrollCol`, `FrameWidth` | column = 4 px (level 2048 wide = 256 tiles of 8) |
| `ActY`, `OrgY`, `PlayerY`, `FrameHeight` | pixel (tile 32 px) |
| `PlayerX` | pixel, = `PlayerCol` * 4 |
| `ActorShift` | pixel inside the column, 0..3 |
| angle | 1024 = full turn; `SinMul(R, A)` = R*sin A. `CosMul` adds $FF instead of $100 (0.35 degrees short) |
| solidity | `CellFree(X, Y)`: one 4x4 px cell |

Dividing a pixel offset into column + rest for negative offsets uses rest `3 - (-DX and 3)` and quotient `(DX - 4) div 4`:
1 px too far left, and -1 px is skipped. Seen as a small hitch of gliders and pendulums when they cross their centre line.

## One frame

`PlayLevel` per frame: hero physics -> **UpdateActors** -> camera/scroll, `GameTick`+1 -> **UpdateTileWindow** (starts
actors) -> hero sprite -> **HeroVsActors** (contact; not while `CamMode` >= 2 or the hero is dying) -> **UpdateShots**
(hits, kills) -> sparks, effects -> draw. So an actor moves before contact is tested and is first drawn one frame after
it starts. `FrameParity` (0/1, also the display page) toggles between, hence `Inc(V, FrameParity)` = every second frame, except
that a wrap of the scroll ring keeps the same value for two frames (exactness.md). Slots are updated 0..47; a new actor
takes the lowest free slot and, started in `UpdateActors` at a higher slot than its maker, is updated in the same frame.

Order of work inside one slot (`UpdateActors`):

1. draw attribute: `InFront` plus the hit flash (`ActorHitTimer` 4..1 added to it: palette colours 1..4);
2. a Devan boss without hit points, or any boss with Hitpoints <= 0: only its death runs (explosions, sinking,
   `ClearActors`, `StartLevelEnd`); nothing else of the slot;
3. `MoveTimer` + 1; the bird's `EnemyInRange` test and the platform snapshot, both on the position **before** this pass's move;
4. firing (`FireTimer`): at `FireSpeed` the shot leaves at once or the actor stands and plays `FireL/R` (this draws it
   and skips 5 and 6);
5. animation timer and step (`AnimTimer` > `AnimSpeed`), `AnimFrame` reduced by `Count`;
6. the kind's movement (jump table); it may queue its own sprites;
7. drop test (below), then the platform's snapshot becomes `PlatformDX/DY`;
8. the sprite is queued unless 4 or 6 did: a slot dropped in 7 is still drawn in this pass.

`RandSeed` := 0 at level start: all randomness is a function of the frame history (and of the starting `FrameParity`), which the
demo macros rely on. Wall clock enters in one place: itRoller slows down on `Ticks and $7F = 0`.
Consumers here: `Random(31)` per started actor (animation step), itStoneRain, itDevonShip debris, boss shakes and
explosions, itDevanBoss, itDevanBird start, itSubmarineBoss bubbles, itSpikeMine bubbles; in ShotFx spark bursts and spread shots.

## Level event and live actor

A level has 127 events of 32 bytes (`EventRec`, `EventDefs[0..126]`; 0 = no event); a tile word holds block (bits 0..7)
and event number (8..14); bit 15 is masked off here ("no sky", a drawing flag: world.md). An actor is `ActRec` (42 bytes), 48
slots (`ActorTab`, `ActorUsed`): a copy of the 32 bytes + start tile, origin, position. Byte offsets (COMM documents
number them from 1):

| byte | field | file value | at run time |
|---|---|---|---|
| 0 | Difficulty | n: from difficulty n up; 3 easy + turbo, 4 normal, 5 easy + normal | - |
| 1 | Shots | shot limit, 0 = none (0 in every known level) | counts down |
| 2 | InFront | nonzero: drawn after the foreground tiles | 0 / $80, ORed into the draw attribute |
| 3 | FxAnim | animation rising from the collected pickup (0 in every known level) | - |
| 4 | IntelType | kind, table below | - |
| 5 6 | WalkL WalkR | animation for Facing < 0 / >= 0 | kind $15 loads both as $80 |
| 7 | AnimFrame | - | animation step; random at start |
| 8 | Facing | direction; loader turns 0 into -1 except Modifier $20 and kinds $25/$26. **Template value doubles as a signed parameter**: spring speed, wind, rotation (value + 1) | -1 / 0 / 1; kind $22: vertical speed |
| 9 | Hitpoints | hits; 0 = not shootable | <= 0 dead, -99 killed but kept; bosses +20/30/40 by difficulty, turbo enemies +1 |
| 10 | Modifier | effect on the hero, table below | - |
| 11 | Score | tens of points | - |
| 12 13 14 | FireType FireSpeed FireTimer | shot type; frames between shots, 0 = never | timer |
| 15 16 | MoveDelay MoveTimer | a step every MoveDelay + 1 frames | timer |
| 17 18 | AnimSpeed AnimTimer | same for animation | timer |
| 19 | Unk13 | 0 in every known level, never read | - |
| 20 | EventNo | - | own number, set by the loader; see quirks |
| 21 | Sample | sound | - |
| 22..27 | Par16..Par1B | by kind | by kind |
| 28 29 | DeathSparkL/R | death animation; bit 7 = six pieces; 0 = `ShotTypes[IntelType and $1F].HitAnim` (the victim's kind, not the shot's type) | kinds $1D..$20: 28 = last sub-column phase |
| 30 31 | FireL FireR | animation while firing | - |
| 32 33 | StartX StartY | | tile (Byte) |
| 34 36 | OrgX OrgY | | origin (Word); kinds $3A $3D $3E $3F: x in pixels / counters |
| 38 40 | ActX ActY | | position (Integer), sprite top left |

Cheat DOOM: every positive Hitpoints + 10, MoveDelay 0.

## Lifecycle

`EventSpawned[tile]`: 0 = may start, 1 = started, 2 = boss beaten.

1. **Start** (`ActivateTileEvent`): when a tile enters columns -4..+12, rows -2..+8 around the screen's top left tile
   (a full scan at level start, then only the new row/column), if the difficulty admits it, `EventSpawned` = 0 and a slot
   is free. Origin = tile's left edge, feet on the tile's bottom. Events $7A.. and kinds $19 $25 $26 $28 $2D never start.
2. **Fire / animate / move** (`UpdateActors`), by kind.
3. **Drop** (step 7 above): outside the window below the slot is freed, `EventSpawned` of its `StartX/StartY` := 0:
   coming back starts a fresh one at the start tile. For an actor made by `SpawnActor`/`SpawnMinion` `StartX/StartY` is the
   tile it was made on, so the drop clears the `EventSpawned` of **that** cell, possibly one of another, still living event,
   which may then start a second time. Window in columns left/right of `ScrollCol`, pixels above/below `ScrollY`, by the number
   of actors counted in the **previous** pass (`ActorsPrevFrame`; bosses exempt in boss levels, `LevelKind` >= 3):

   | | left | above | right | below |
   |---|---|---|---|---|
   | platforms | 120 | 192 | 200 | 384 |
   | 0..5 actors | 320 | 320 | 400 | 512 |
   | 6..10 | 160 | 192 | 240 | 384 |
   | 11..20 | 80 | 160 | 160 | 320 |
   | 21..30 | 48 | 128 | 128 | 288 |
   | 31.. | 32 | 96 | 104 | 288 |

4. **Kill** (`UpdateShots`, TNT, shield): at Hitpoints <= 0
   - Modifier 0 or 6, or kind $15: spark, score, slot freed and the **event number erased from the tile** (never again);
   - Modifier 7 and every pickup modifier: spark, Hitpoints := -99, the tile event erased; the slot stays used, and the
     next `HeroVsActors` frees it (7) or collects it (pickup) at any distance;
   - kind 7 with segments left: loses one segment, gets its hit points back;
   - kind $18 dormant: wakes with 1 hit point;
   - Modifier 8: see bosses.
5. **Touch** (`HeroVsActors`, once per pass, not while `DeathTimer` > 0, so `OnPlatform` and `PlatformDX/DY` keep their last
   values then, and not at `CamMode` >= 2). Contact = the hero's box overlaps the actor's frame box, or Hitpoints < 0
   (any distance). By the actor's state:

   | actor | on contact |
   |---|---|
   | Modifier 0, Hitpoints > 0 (not itScenery) | `HurtHero`; with a shield (`ShieldHits` or one-hit, not invincible) the hero is not hurt and the enemy loses 1 hit point per pass of contact, dying at 0 (score, kill, shield loses one) |
   | Modifier 8, Hitpoints > 0 | `HurtHero`; a shield does not hurt it |
   | Modifier 6 | platform: carry |
   | Hitpoints > 0, any other Modifier (pickups, 7, 0D, 1D, 1F...) | nothing: it must be shot first (Hitpoints := -99, then it is collected at any distance) |
   | Modifier 0, Hitpoints = 0 | taken as a pickup without effect: Score, Sample, slot freed, tile event erased. With a shield 0 becomes -1 (original bug): from then on it touches at any distance and loses 1 per pass, wrapping to +127 after 128 passes |
   | Modifier 7 | nothing; freed if Hitpoints < 0 |
   | Modifier 8, Hitpoints <= 0 | nothing |
   | $0D, $1D / $2B, $1F, pickups with Hitpoints <= 0 | their effect (below); pickups are freed and their tile event erased |

Destructible tiles (kind $15) borrow one of 16 saved blocks and turn the map cell into block $F0 + slot while live.

**Firing.** FireTimer counts to FireSpeed. If FireL/R = WalkL/R the shot leaves at once from the animation's hot spot and
the actor keeps moving; else the actor stops, plays FireL/R, shoots at step Count-2 and resumes. Kind 8 fires by itself;
`EnemyInRange` (lets the bird shoot) is set by any actor with Modifier 0, 8 or $15 beside and in front of it. Modifier $15 is the small-ammo pickup; the
destructible tile (IntelType $15) was probably meant, so scenery counts only when its Modifier is 0.

**Platforms** (Modifier 6): only one actor is the platform (`PlatformActor`); its movement since the frame's start goes to
`PlatformDX/DY` in pixels and is added to the hero.

**Bosses** (Modifier 8). Hit: `BossDeathTimer` := $7E. Dead: explosions while the timer falls every second frame, the body
sinks to the floor; at 0 all actors are cleared, the level ends (`StartLevelEnd`). Kind $3C (Devan) has its own ending: its slot ends the pass's actor loop (`Break`: higher slots are neither updated nor
drawn), the first pass rebuilds the machine's tiles and puts the hero at column $88, row $100, and `BossDeathTimer` falls
every 4th pass (not every 2nd) from $7E: 500 passes (RUN); Devan stands shocked, then runs off to the left. While
`BossHitGuard` is set (owl with eggs left) a hit costs energy without arming the timer.
**Original bug** (RUN, LEVEL0.022): an owl whose hits were all guarded dies with the timer at 0 (or the previous boss's -10), which then
runs through its whole 16-bit range: 131072 frames, 36.6 minutes, in which the level does not end (leave by the menu or by losing a life). Ordinary play
reaches it: kill the owl with single shots before its fifth egg, about 19 s in. Only the first hit of a frame is guarded, so two hits
in one frame arm the timer. TNT does not arm it either, but any earlier shot at a boss has.

## Water line

`WaterLevel` is a moving game value, not only a drawing line: in the water themes (3..7, 11) it is `WaterBase` + 16 +
15 sin(8 `GameTick`) (period 128 passes, world.md); elsewhere it stays the file value (9999 = none is stored as $8A6).
`UpdateWaterLine` computes it **after** the frame is drawn, so the physics, itFloater, itBubble, itWaterWalker, itSwimmer,
itBubbleSource and the submarine boss of a pass test the value of the previous pass. `WaterBase` itself eases by 2 px per pass to
`WaterTarget`, which Modifier $1F (water valve) sets to the actor's Y (only in a level that has water; and only the water
themes copy `WaterBase` into `WaterLevel`, so elsewhere the valve changes nothing that is seen or tested).

## Kinds (IntelType)

Hero-facing = Facing follows the hero each frame. Par column: file parameters, then working bytes after `;`.

| | constant | behaviour | Par16.. |
|---|---|---|---|
| 00 | itStill | hero-facing, else nothing | |
| 01 | itFaller | 1 px down per step through everything | 16: 1 = wraps to the top of the screen |
| 02 | itLedgeWalker | a step of 1 column if, in the column just outside its frame, y+2+Foot div 2 is free and y+2+Foot solid; else the step is spent turning | |
| 03 | itLedgeChaser | walks towards the hero, stops at wall or ledge | |
| 04 | itWalker | walks, falls off ledges, turns at walls | ;16 fall speed 0..3 |
| 06 | itPathFlyer | loops path Par16 (dx columns, dy px per entry) | 16 path; 1B index 2.. |
| 07 | itSnake | path, with tail | 16 path, 17 segments, 18 tail anim, 19 segment anim, 1A spacing; 1B index |
| 08 | itAimFlyer | moves and fires where its shot would meet the hero | |
| 0B | itSinker | drops 1 and 2 px alternately (1 + `FrameParity`: the speed restarts at 1 every pass, its cap 3 is never reached); on the floor hero-facing | ;16 fall speed |
| 0C 0D | itSideMover itUpDownMover | between walls | |
| 0E | itPacer | +-Par16 columns around the origin | 16 range; 1B steps |
| 0F | itVertChaser | follows the hero's height | |
| 10 | itFlyAcross | straight on; dropped a screen width off screen | |
| 15 | itScenery | destructible tile | 16 block when destroyed, 17 when damaged; 1A own block, 1B slot |
| 16 | itStoneRain | falls 4 px/frame, again from a random column of 8 tiles; a shot from the screen top every MoveDelay + 1 | |
| 18 | itRoller | rolls between walls, MoveDelay grows every 128 ticks | 1B 1 = rests until shot |
| 1A | itSpring | bounce animation when used (Facing = launch speed) | 16 anim, 1B 1 = one use; 17 bouncing |
| 1B | itFloater | on the water line while that is on screen, hero-facing | |
| 1C | itBridge | see `UpdateBridge`; 4 bridges | 16 planks, 17 sag, 18 spacing; 1B slot |
| 1D 1E | itChainSpinner itChainPendulum | hub, links, ball: full turns / 1/4 turn each side | 16 hub, 17 link sprite, 18 links, 19 spacing, 1A start angle/4 |
| 1F | itGlider | x = Par16 sin, y = Par17 cos | 16/17 radii, 18/19 speeds, 1A/1B start angles/4 |
| 20 | itPendulum | pendulum without chain | 16/17 radii, 1A start angle/4 |
| 21 23 | itShyFlyer itShyWalker | approach only while the hero looks away | |
| 22 | itJumper | jumps from its origin | 16 speed, 17 pause; 19, 1A |
| 24 | itHeroWalker | itWalker, turns back 30 columns past the hero | ;16 fall speed |
| 27 | itDropPlatform | falls while ridden or the hero is in its columns | 16 delay; 17, 18 speed |
| 2A 2B | itMirrorA itMirrorB | 8x16 px strip reflecting the picture above, palette $20 / $30 | |
| 2F | itCrawlShot | shot that runs along the floor (ShotType mode 4) | |
| 32 | itBouncer | bouncing ball, each rebound lower, dies at a wall | ;16, 18..1B |
| 35 36 | itWaterWalker itSwimmer | itLedgeWalker / itPathFlyer under water; idle animations above | 16/17 dry anims, 18 path; 1B |
| 37 | itTurner | hero-facing every Par16 frames | 16 |
| 38 | itLauncher | holds a hero above it, throws him up (-15), rests 200 frames; its sideways pull sets only `PlayerCol`, which is recomputed from `PlayerX`: no lasting effect | 16 hold, 18 catch depth; 17, 1B |
| 39 | itBubbleSource | under water: every FireSpeed + Par16 + 1 passes a burst, one shot per 2 passes; in both files that use it the shot is a bubble and it has no picture: decoration | 16 burst, FireSpeed pause; 1B |
| 3A | itBubble | wobbles up to the water line | ;16 |

Tile-only: 19 itWindZone, 25/26 itTubeOpen/Closed, 28 itXray, 2D itMergeTile (and 17, the flip tile's event).
No code here: 05 09 0A 11 12 13 (named in the publisher's editor), 14 itSlimeDrop, and anything above 3F (COMM lists 64, 65).

Bosses (positions, tiles and animation numbers are fixed, so each works only in its level):

| | constant | states |
|---|---|---|
| 29 | itDevonShip | figure of eight until half energy; then hops, breaking the floor (row 14) where it lands |
| 2C | itDashBoss | `DashPhase` 0-2 arches of 128 frames -> 4,5 dash to the hero's tile column -> 6-9 four shots -> 10 dash home |
| 2E | itBigBoss | 0 walk to column 40 -> 1 leap at the wall -> 2 hop back -> 3 evil eye: pulls the hero, 200 frames plus those spent in firing animations (263 seen) -> 4 walk home |
| 30 | itOwlBoss | 1 fly over the hero -> 2 lay egg (event 4) -> 3 home -> 4 wait 200; after five eggs 5 patrol |
| 33 | itOwlEgg | 0 fall -> 1 crack, 180 frames harmless -> 2 burst -> 3 fly to the owl -> 4 circle it |
| 31 | itTankBoss | paces; volleys alternate shot type 4 / 9 (9 starts itBouncer) |
| 34 | itSlamBoss | 0 walk to the wall -> 1 turn -> 3 leap at the hero, shake -> 2 walk home |
| 3B | itZoonikBoss | 0/4 burst of 4 shots at the right/left place (52 passes); then by turns vanishing (1-2 / 5-6, 24 + 24) or running across (3/7, 112); a cycle is 528 passes |
| 3C | itDevanBoss | three parts of a machine at > 2/3, > 1/3, rest of energy: left dome (hit only from the left), right dome, middle; three itDevanBird (event $74) whenever none is left |
| 3D | itDevanBird | one hit; Lissajous around the hero with radii OrgY/4 and OrgY/3 px. OrgY above 160 shrinks to 160, but in its only level it starts at about 77..170 (original bug: signed compare) and mostly stays; dies with the boss |
| 3E | itSubmarineBoss | floats, ring of 3 + difficulty itSpikeMine (event $74); 256 frames calm, then 1024 of whirlpool dragging a submerged hero |
| 3F | itSpikeMine | circles the boss, hurts, 100 hit points; falls when the boss dies |

Kinds 36, 37 and 38 (and 01, 0E, 16, 18, 20, 2B) occur in no level file of any version, the CD included: read from code only. 0F and 39 (with 3A)
occur in world 38; 3B-3F are the bosses of worlds 39-41 and their minions (all run). Of the rest,
the HH94 maps start only kinds 0, 2, 6, 0B and 1A (and use 26).

## Modifiers

0 enemy, 6 platform, 7 nothing, 8 boss, $0D warp to tile (Par16, Par17), $1D/$2B spring with/without animation,
$1F moves the water line to the actor, $1C/$20 wind in a tile ($1C belt: only for a standing hero; $20 also in the air;
Facing = x push, Par16 = y push downwards, upwards when Par17 = 1, Par18 <> 0 = set the speed outright; the tile at the
hero's centre is read, these never become actors),
$1B level end. Pickups: 1 invincible Par16 s, 2 energy, 3 full energy, 4 life, 5 jump power, 9 +60 s, $0A checkpoint,
$0B item, $0C rapid fire, $0E/$27/$0F/$10/$11 ammo 6/4/1/2/3 large, $15/$28/$12/$13/$14 the same small, $16..$19 hero
animation set, $1A speed Par16 s, $1E TNT, $21/$24 shield of 1/4 hits, $22 bird, $23/$26 airboard on/off, $25 bonus
warp, $29 secret level (Par16, world Par17). No code: $2A.

## Quirks a reimplementation must keep (all PROVEN)

- A warp ($0D) is not used up: no sound, not freed, tile event kept. Every pass of contact adds `Score` again and re-arms
  `FlashTimer` (15), so the jump comes 15 passes after the hero last touched it (a hero standing in it never goes: RUN).
  The new scroll position `ScrollX` = target x - $92, `ScrollY` = target y - $4E is not limited to the level.
  `CollectPickup`'s warp arm is unreachable. Secret exit ($29): no tally. Bonus gem ($25): only flags `BonusWarp`.

- `SpawnActor` (shots of mode 4) gives Facing 0 or -128 only (shots.md); `SpawnActor`, `SpawnMinion` and `ActivateTileEvent`
  overwrite `PlatformActor` (`HeroVsActors` sets it again): a hero riding a platform loses the carry (`PlatformDX/DY`) in a
  frame in which an actor of a lower slot than the platform starts one. `SpawnActor`'s Y is the top of the tile: feet at Y + $20.
- `AnimFrame` starts at `Random(31)` and the platform contact test indexes the animation with it unreduced.
- Actors started by `SpawnActor`/`SpawnMinion` carry their **slot** in `EventNo`; everything that looks the template up
  again (rotation speed, spring speed, jump pause, shot limit, snake segments, tank weapons) then reads event [slot].
- `ClearActors` clears 47 of 48 slots. When no saved block is free for kind $15, slot 16 is freed instead of its own, and
  the new actor, dropped on the next frame, "restores" block slot 0 into tile 0. No known level gets there (at most 15 in the window).
- itSwimmer out of the water moves down only while *inside* a wall (inverted test).
- itDevanBoss's two figures, itMirror and the bosses queue sprites themselves; the DevonShip tile redraw leaves the
  attribute of its queue entry unset.
- itZoonikBoss keeps its animation step and alternation flags in its event template, so they survive its restart.
- itSubmarineBoss stores bubbles in the bridge table.

## Difficulty (all places; 0 Easy, 1 Normal, 2 Hard, 3 Turbo)

| Where | Rule |
|---|---|
| `PlayLevel` | `MaxSpeedX` 8/10/12/12, `MaxSpeedY` 7/8/8/8 (camera), `MaxEnergy` $20/$18/$10/$10, `TimeLimit` $258/$1E0/$168/$F0 s |
| `UpdateHero` | Hard and Turbo only: countdown text under 60 s, death at `TimeLeft` = 0; Easy and Normal let the clock run below 0 |
| `ActivateTileEvent` | event field Difficulty: 0 all, 1 Normal up, 2 Hard up, 3 Easy and Turbo, 4 Normal only, 5 Easy and Normal |
| `LoadLevel` | bosses +20/30/40 hit points on Normal/Hard/Turbo; Turbo enemies (Modifier 0, hit points > 0) +1 |
| `StartLevelEnd` | enemy percentage against `EnemiesTotal0/1/2` (Hard and Turbo share the third) |
| `MoveZoonikBoss` | Hard and Turbo turn round and shoot a standing hero behind them |
| `MoveDevanBird` | Easy and Normal 1 px per pass; Hard and Turbo up to 2 where no wall is in the way |
| submarine boss | 3 + difficulty spike mines; orbit speed (difficulty + 2) times the base |
| `UseUnchain` | Turbo: the 70 Hz mode (exactness.md section 1) |

## Open

- None for actors.
