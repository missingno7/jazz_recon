# Shots, effects and sprite drawing (ShotFx, Anims, SprComp, U6A)

Evidence labels: PROVEN (read in the code or data), STRONG (code plus context), HYPOTHESIS, NEGATIVE.
Units: X coordinates of sprites, shots, effects and actors are in 4-pixel columns, Y in pixels; the hero's PlayerX is in
pixels (PlayerCol = PlayerX shr 2). The playfield is 80 columns x $A7 (167) rows; DS:ScrollCol/ScrollY are its origin (PROVEN).

## Frame order
`PlayLevel` loop: hero physics, UpdateActors (Actors), UpdateTileWindow, UpdateHero (queues the hero), HeroVsActors,
**UpdateShots, UpdateSparks, UpdateFx**, UpdateStatus, RenderFrame (trail, boss bar, text; draws), then DrawQueueLen := 0 and
the queue is zeroed. The queue order is the draw order (PROVEN). `GravityTick` = 1 on every 4th game tick; `FrameParity`
flips every frame (page flip).

## Shot types (ShotType, the level file's 32 x 20-byte bullet block)
Per entry k = 0..3: Spr (0 = unused), VelX (columns/frame), VelY (pixels/frame), Mode; then HitAnim, HitSfx, Pattern, FireSfx.
The level loader (Loader, asm after LoadLevel) rewrites Mode: a value other than 4 becomes `(g and 3) shl 6`, so Tag class
bits = the file's "gravity" 0..3 (PROVEN). Weapon k (0..3) fires type k, weapon 4 the level-header type Weapon4Shot, the
bird companion `BirdShotKind`; enemies use their event's FireType (PROVEN, Game FireShot calls). The four shipped level files
carry the same 12 non-empty types: 0 two-way straight (Spr 41, Vx +-1), 1 (42/51, +-2), 2 four diagonal shots, 3 bouncer
(Pattern 4, Mode 1, Vy -3), 5 three entries (sprites 66, 67, 68; Mode 2 on the first), 6 arcing four-way (Pattern 1, Mode 1, Vy -8/-7), 7 falling debris
(Pattern 2), 8 (44/45), 29, 30 spread (Mode 1), 31 Mode 3, Vx 20. Designer labels (ORIG, level name block) by index: 0 blaster,
1 flamethrower, 2 green-white shot, 3 bouncybluemon, 5 4 way blues, 6 launchers, 7 one way grav aiming, 8 dino fire,
30 birdyweapon, 31 bombs. How a label fits a weapon slot is HYPOTHESIS.

`ShotRec.Tag` = Mode[k] + (Owner shl 5) + Kind: bits 0..4 type, bit 5 hero shot, bit 6 "falls" (Vy + 1 every second frame, both owners),
bit 7 "timed" (see quirks) (PROVEN). A file Mode of 4 spawns actor template Spr[k] with Facing = `Mask and Dir`: 0, or -128 for
a left shot of patterns 0/4 (bit 7 of -1) - never -1 or +1, so kinds that test `Facing = -1` or `= 1` do not move sideways.

## FireShot (hero Owner = 1, enemies 0)
Direction Dir: -1 left, 1 right, 0 none (Actors intel type $16 shoots down from the top of the view with 0). Shots start at the hotspot (AnimDef.HotX/HotY +
actor/hero position). A shot is centred vertically on the hotspot; a left-going one starts a sprite width to the left.

| Pattern | Entries that fire | Notes |
|---|---|---|
| 0 | k with VelX = 0 or the sign of VelX = Dir (Dir 0: all) | normal; sound FireSfx |
| 1 | all four | arcing launchers |
| 2, 3 | one piece: Spr[random of 4], X - width/2 | Vx = Dir (2) or 0 (3); Vy = -1 - Random(Abs(VelY[0])); Tag + $40; no sound |
| 4 | like 0 but always direction-filtered | State := 1 (bouncing); Vx += HeroSpeedX div 4 (also for enemies) |

A full list (16) drops the shot silently. Random consumers in ShotFx: the debris sprite (Random 4) and speed, the six spark-burst
particles (Random 6 each). Both fire branches pass pan $14 (a left/right pair was probably meant; PROVEN as coded).
Order of one pass: the sprite is queued at the position before the move, then the hit test, then the move; a freed shot is
still drawn that pass. A hero shot freed for leaving the view is still tested against slot 0 once, as sprite 0.

## UpdateShots (per live shot, after queueing its sprite)
| | hero shot (Tag bit 5) | enemy shot |
|---|---|---|
| freed when | outside the view (tight: SY + 32 < ScrollY, SY > ScrollY + $A7, SX < ScrollCol, SX > ScrollCol + 80 - width) | a margin beyond it (SX + $14 < ScrollCol, SX > ScrollCol + $63, $3C rows vertically) or SY < 0; while CamMode = 2 enemy shots are frozen: no check, hit or move |
| hits | the first actor in slot order with Hitpoints > 0 (AnimHitsRectB), 1 damage, ActorHitTimer := 4 | the hero (AnimHitsRectA vs HeroAnim at PlayerFrame): HurtHero, spark at the shot centre, PlaySfx |
| scenery | CellFree at the leading corner (inset by 1 to the inside); the shot bursts (spark, HitSfx panned) | CellFree at the leading corner (outer edge); same burst |
| movement | Vx + ScrollDX div 4 (constant speed relative to the screen), Vy | Vx, Vy (world-fixed) |
| bouncing (State > 0) | four edge probes; each blocked edge reflects Vx/Vy and counts; sound per bounce; State > 16 bursts | none (enemy pattern 4 just flies) |

Actor kill (Hitpoints 0): intel types and modifiers decide: enemy (Modifier 0), destructible scenery (IntelType $15) and platform (6)
score, count a kill (not $15), spawn the death spark (DeathSparkL/R) and free the slot; Modifier 8 (boss) only re-arms BossDeathTimer
to $7E and also takes the hit point (BossHitGuard, set by the owl boss while eggs remain, suppresses the re-arming once, not
the damage); IntelType 7 revives Par17 times with the
template's Hitpoints; the tile's event number is cleared from LevelTiles so the actor is not restarted (PROVEN, ShotFx). The spark of a
hit that does not kill uses `ShotTypes[IntelType and $1F]` of the actor, not the shot's own type (PROVEN: byte 4 of the actor).

## Effects (FxRec x8) and sparks (SparkAnim x16)
New effects claim the first slot with Anim = 0 (silently none when full). Motions 0..3 move every frame, 4 only when
FrameParity <> 0; frame advance differs by parity. Motion 3 gets gravity only when GravityTick and FrameParity coincide.
| Motion (spawn) | Vy rule | Animation | Freed |
|---|---|---|---|
| 0 (SpawnFxOnce) | + GravityTick, max 6 | advances on FrameParity <> 0, plays once | end of animation, or below view |
| 1 (SpawnFxSprite) | + 1, max 6 | Anim is a sprite number; draw attr $80 only on even frames | below view |
| 2 (SpawnFxRise) | Y -= Vy, Vy + GravityTick to 6 (accelerating up) | advances on odd frames | above view |
| 3 (SpawnFxLoop) | + GravityTick to 4 on odd frames only | advances every frame, loops | below view |
| 4 (SpawnFxHold) | + 1, max 6 | frame 0 only; moves and draws on FrameParity <> 0 only | below view |
Sparks (SpawnSpark): fixed world position, 16 entries, one animation each, advance on FrameParity <> 0; with bit 7 of the
animation (death sparks from events) it is instead a burst of six Motion-0 particles. Foreground-flagged sparks are queued only on odd frames.

## Animation chains and boxes (Anims)
`AnimDef` = up to 19 frames with OffX/OffY and an optional chained animation Next (NextDX/NextDY); QueueAnim and the hit tests follow
at most 9 links (PROVEN). Tests divide by Count (frames must exist); frame `$FF` is skipped. With L/T = position + OffX/OffY,
W/H = the frame's size, all in columns x pixels:

| test | used for | hit when |
|---|---|---|
| `AnimHitsRectA` | enemy shot (RX, RY, RW, RH) vs each hero sprite | RX+RW > L+1, L+W > RX, RY+RH > T, T+H > RY |
| `AnimHitsRectB` | hero shot vs each actor sprite | RX+RW >= L, L+W > RX, RY+RH > T, T+H > RY |
| `AnimHitsBox` | hero's first sprite vs each actor sprite | BoxR > L, L+W > BoxL, BoxB > T, T+H > BoxT |

Box = first sprite of HeroAnim at PlayerCol/PlayerY: BoxL = L+1, BoxR = L+W-1, BoxT = T, BoxB = T+H (no shrink vertically).
The links add NextDX/NextDY cumulatively. Actors use WalkL for Facing < 0, else WalkR, with AnimFrame.

## Sprite drawing (Game RenderFrame/DrawEntry with SprComp, U6A)
FrameInfo: 0 plain data of Size bytes (not compiled); 1 four lane copies (one per plane, lane = Rows x Cols + 1 bytes); 3 font glyphs; >= $BB08 the sprite is in off-screen
video memory at that address with a 4-pixel-group plane-mask bitmap in FrameData (PROVEN, Loader). At level load each such frame is compiled
to a 286 routine: type >= $BB08 by CompileLatchSprite (a table of MOVSB latch copies grouped by plane mask; needs write mode 1), types 1 and 3
by CompileStoreSprite (immediate `mov [si+d], pixel` stores per plane, rotating the map mask and carrying into DI), glyphs and bonus
bitmaps by CompileBitmap (same output form from a chunky bitmap, Key = transparent). Code size and structure PROVEN from the emitted
opcodes; the latch-copy intent is STRONG (GC register values). Compiled code cannot clip: DrawEntry calls it only when X >= -2, Wd + X < ClipRight + 2, Y >= 0 and Ht + Y < $B3,
else Pascal/asm loops with clipping. Per frame (PROVEN): restore last frame's span rectangles of this page,
build spans (clipped sprite boxes), draw entries with Attr bit 7 clear in queue order, then those with bit 7 set, DrawForegroundTiles redraws
foreground tiles over the bit-7-clear sprites, overlay entries (text) last. Attr bits 0..6 <> 0 draw a silhouette in that colour
(hit flash); $35 is special for sprites with FrameInfo 1 or 3: colour $20 + (pixel and $0F), a recolouring of every opaque
pixel into palette bank $20 (GC XOR through a latch byte of $20 at video offset 52h, set by `StartLevel`).
Vga switches the write mode: `SetLatchCopyMode` = GC register 5 := $59 (mode 1), `SetCpuWriteMode` = $40 (mode 0).
ScaleBitmap: nearest neighbour with 16.16 steps, source rows 320 bytes, destination rows 128 bytes zero-padded. BlitToPlanes: plane p gets
pixels X1+p, X1+p+4, ... with a packed pitch equal to the plane width. RLE chunks: word stored size, then codes 1..127 literal run,
128..255 repeat next byte (n - 128) times, 0 end after one literal byte; the data passes through ScratchSeg:0.

## Quirks and open points
- **Timed shots** (Tag bit 7, file gravity 2/3: types 5 entry 1 and 31): FireShot always sets Timer := 0 and nothing else writes it, so the
  Timer > 0 path (falling bomb) never runs; the shot blasts at once (hero: damage rectangle = first sprite of HitAnim; enemy: it flies on and
  repeats the blast each frame, Vx 20 for type 31). Seen as a short trail of explosions
  (RUN, forced); no level we hold, CD included, ever fires one.
- SpawnSpark scans index 16 when all 16 entries are busy (SparkAnim[16] is SparkFrame[0]; a write reaches the low byte of FrameOffCount):
  one TNT among 11 or more actors of 1-2 hit points does it (RUN, LEVEL1.013); one spark is lost, nothing else.
- ShotAim divides by VelY[k] (a zero VelY with a sprite is a runtime error 200); QueueAnim has no DrawQueue bound check.
- SpawnFxRise leaves Vx untouched; FxSprite alternates its draw attribute with FrameParity (see table).
