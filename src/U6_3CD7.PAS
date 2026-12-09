unit U6_3CD7;
{ Global game state, the sine table, checked file helpers (open, read, write, seek) and the fatal error exit
  (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

type
  { Animation: up to 19 frames (sprite number, $FF = none) with per-frame offsets (OffX in columns, OffY in pixels), and
    an optional chained animation Next drawn at (NextDX, NextDY) from this one (QueueAnim and the hit tests follow at
    most 9 links); HotX/HotY is the point where shots and spawned objects leave the sprite, FootOfs the distance from
    the animation origin to the actor's base (0 is loaded as 31). }
  AnimDef = record
    HotX, HotY: ShortInt;
    Next: Byte;
    NextDX, NextDY: ShortInt;
    FootOfs: ShortInt;
    Count: Byte;
    Frames: array[0..18] of Byte;
    OffX: array[0..18] of ShortInt;
    OffY: array[0..18] of ShortInt;
  end;
  AnimArr = array[0..128] of AnimDef;
  { One queued sprite of DrawQueue (128 entries, cleared every frame; the order of the queue is the drawing order):
    PosX in columns, PosY in pixels, SprNo; Mode: the pixel within the column 0..3 where the sprite starts (the VGA
    plane of its first pixel), or an entry type $F0..$FF drawn by its own routine; Attr: bit 7 = in front of the
    foreground tiles (drawn after the other sprites and not overdrawn by them), bits 0..6 <> 0 draw the sprite as a
    silhouette in that palette colour (UpdateActors adds ActorHitTimer to an actor's InFront for its hit flash). }
  DrawRec = record
    PosX, PosY, SprNo: Integer;
    Mode, Attr: Byte;
  end;
  { Screen area covered by one drawn sprite, kept per page to restore the background (0 BackOfs = unused). }
  SpanRec = record
    SpanW, SpanH: Byte;
    WorldX, WorldY: Integer;
    BackOfs, VisOfs: Word;
  end;
  SinArr = array[0..1023] of Integer;
  { Level event (32 bytes), one per event number 1..126 of the level file: the template a tile's event number starts
    an actor from, or the parameters of a tile that acts by itself (wind, tubes, translucent tiles).
      Difficulty   spawns from this DifficultyLevel up; 3 = easy and turbo, 4 = normal only, 5 = easy and normal
      Shots        shots until the actor stops firing, 0 = no limit (0 in all known levels)
      InFront         loaded as 0 or $80: draw in the second sprite pass, in front of the foreground tiles
      FxAnim       animation that rises from a collected pickup, 0 = none
      IntelType    movement kind (itXxx), Modifier: effect on the hero (mdXxx or a pickup number, CollectPickup)
      WalkL/WalkR  animations shown for Facing < 0 / >= 0; FireL/FireR: while firing (the same animation as
                   WalkL/WalkR = fire without stopping)
      AnimFrame    animation step, taken modulo the frame count
      Facing       start direction (file 0 becomes -1). The template value is also a signed parameter: hero launch
                   speed of springs (negative = up), angular speed + 1 of rotating kinds, x push of wind and tubes
      Hitpoints    hits to kill; 0 = cannot be shot (a pickup is taken by touch). Bosses get +20/+30/+40 on
                   normal/hard/turbo, enemies +1 on turbo. Runtime: <= 0 dead, -99 killed this frame
      Score        tens of points for killing or collecting
      FireType     ShotTypes index; FireTimer counts frames up to FireSpeed (0 = never fires)
      MoveDelay    MoveTimer > MoveDelay allows the next step: one step per MoveDelay + 1 frames
      AnimSpeed    the same for AnimTimer and the animation step
      EventNo      the event's own number (set by LoadLevel); actors started by SpawnActor or SpawnMinion hold
                   their slot number here instead, so their EventDefs[EventNo] look-ups read an unrelated event
      Sample       sound when killed, collected or triggered
      Par16..Par1B parameters of the kind (the variant names of ActRec)
      DeathSparkL/R spark animation at death by Facing; bit 7 = six flying pieces instead; 0 = a default }
  EventRec = record
    Difficulty, Shots, InFront, FxAnim: Byte;
    IntelType: Byte;
    WalkL, WalkR: Byte;
    AnimFrame: Byte;
    Facing, Hitpoints: ShortInt;
    Modifier, Score: Byte;
    FireType, FireSpeed, FireTimer: Byte;
    MoveDelay, MoveTimer: Byte;
    AnimSpeed, AnimTimer: Byte;
    Unk13, EventNo: Byte;
    Sample: Byte;
    Par16, Par17, Par18, Par19, Par1A, Par1B: Byte;
    DeathSparkL, DeathSparkR: Byte;
    FireL, FireR: Byte;
  end;
  Buf32K = array[0..$7FFF] of Byte;
  { Short-lived effect (spark, debris, bubble) in one of 8 slots: position (X column, Y pixel), velocity, animation
    (Anim 0 = slot free; for Motion 1 the sprite number itself), current frame and the motion rule used by UpdateFx:
    0 plays its animation once, 1 single sprite, 2 rises, 3 drifts and loops, 4 first frame only (SpawnFxOnce..SpawnFxHold). }
  FxRec = record
    X, Y: Integer;
    Vx, Vy: ShortInt;
    Anim, Frame, Motion: Byte;
  end;
  { Live actor (enemy, pickup, platform, boss): a working copy of its EventRec, then the tile it came from
    (StartX, StartY), its origin (OrgX, OrgY) and position (ActX, ActY). X is in columns of 4 pixels (8 per tile),
    y in pixels (32 per tile); some kinds keep other values in OrgX/OrgY. Platforms that move by single pixels
    reuse DeathSparkL as the last sub-column phase. The variants name Par16..Par1B for single kinds; ParentNo is
    the slot of the actor this one belongs to. }
  ActRec = record
    Difficulty, Shots, InFront, FxAnim: Byte;
    IntelType: Byte;
    WalkL, WalkR: Byte;
    AnimFrame: Byte;
    Facing, Hitpoints: ShortInt;
    Modifier, Score: Byte;
    FireType, FireSpeed, FireTimer: Byte;
    MoveDelay, MoveTimer: Byte;
    AnimSpeed, AnimTimer: Byte;
    Unk13, EventNo: Byte;
    Sample: Byte;
    case Byte of
      0: (Par16, Par17, Par18, Par19, Par1A, Par1B: Byte;
          DeathSparkL, DeathSparkR: Byte;
          FireL, FireR: Byte;
          StartX, StartY: Byte;
          OrgX, OrgY: Word;
          ActX, ActY: Integer);
      { path followers and snakes }
      1: (PathNo, SegCount, TailAnim, SegAnim, SegGap, PathPos: Byte);
      { destructible scenery: tile after the last hit / after earlier hits (0 = same), own tile, saved-tile slot }
      2: (DeadTile, HitTile: Byte; Fill2: Word; OwnTile, BlockSlot: Byte);
      { bridges: planks, sag in pixels, plank distance in columns, Bridges index }
      3: (PlankCount, SagDepth, PlankStep: Byte; Fill3: Word; BridgeNo: Byte);
      { gliders and pendulums: radii in pixels, angular speeds, start angles / 4 }
      4: (RadiusX, RadiusY, SpeedX, SpeedY, PhaseX, PhaseY: Byte);
      { chains: sprites of hub and links, number of links, pixels between links, start angle / 4 }
      5: (HubSpr, LinkSpr, LinkCount, LinkGap, ChainPhase: Byte);
      { state machines: frames of screen shake left, vertical speed, frames in this state, state }
      6: (Fill6: Word; ShakeTime: Byte; VSpeed: ShortInt; StateTime, State: Byte);
      { springs: animation after a bounce, 1 = bouncing, 1 = vanishes after use }
      7: (BounceAnim, Bouncing: Byte; Fill7: array[0..2] of Byte; OneShot: Byte);
      { walkers that fall off ledges: fall speed 1..3, 0 = on the ground }
      8: (FallSpeed: Byte);
      { jumpers: start speed, frames between jumps, frame counter, 1 = may jump }
      9: (JumpSpeed, JumpWait, Fill9, JumpTime, JumpReady: Byte);
      { drop platforms: frames until the drop, frame counter, fall speed }
      10: (DropDelay, DropTimer, DropSpeed: Byte);
      { launchers: frames of holding, countdown ($FF = recovering), catch depth, recovery countdown }
      11: (HoldTime, HoldTimer, CatchDepth: Byte; Fill11: Word; RearmTimer: Byte);
      { water kinds: animations out of the water, path number }
      12: (DryAnimL, DryAnimR, SwimPath: Byte);
      { bouncing ball: vertical speed, shake countdowns, rebound speed, 1 = started }
      13: (BallVY: ShortInt; Fill13, BallShakeX, BallShakeY: Byte; Rebound: ShortInt; Started: Byte);
      { minions: start angle / 4, slot of the boss, fall speed }
      14: (OrbitPhase, ParentNo, MinionFall: Byte);
      { pacers: steps per leg, steps made }
      15: (PaceLen: Byte; Fill15: array[0..3] of Byte; PaceStep: Byte);
      { Devon's ship: radii and angle of the flight, vertical speed of the hops, frames stuck in the floor }
      16: (FlyRadiusX, FlyRadiusY, FlyPhase, Fill16: Byte; HopSpeed: ShortInt; StuckTime: Byte);
      { dashing boss: step counter, phase, target tile column }
      17: (Fill17: Word; DashStep, DashPhase, DashTile: Byte);
      { turning kinds and burst firing: period or length, counters }
      18: (TurnDelay, TurnTimer: Byte);
      19: (BurstLen: Byte; Fill19: array[0..3] of Byte; BurstTimer: Byte);
  end;
  { Shot in flight (16 slots; Spr = 0 is a free slot): position (SX column, SY pixel), velocity in columns and pixels
    per frame, Timer (counts down every 4th tick; FireShot always starts it at 0), State (bounce count, 0 = ordinary
    shot, > 16 ends it) and Tag: shot type in bits 0..4, bit 5 = fired by the hero, bits 6..7 = class from
    ShotType.Mode (bit 6 falls, bit 7 timed). }
  ShotRec = record
    SX, SY: Integer;
    Vx, Vy: ShortInt;
    Timer, State, Spr, Tag: Byte;
  end;
  { Weapon / enemy fire definition, 32 types (the bullet block of the level file): up to four shots per firing, each
    with sprite Spr[k] (0 = unused), velocity VelX[k], VelY[k] (columns and pixels per frame) and Mode[k] (the file's
    gravity value 0..3 turned into the class bits 0, $40, $80 or $C0; 4 = start an actor instead); HitAnim/HitSfx are
    the animation and sound on impact, Pattern selects how the entries are used (0 by direction, 1 all, 2..3 falling
    debris, 4 bouncing and carried by the shooter) and FireSfx is played when firing. }
  ShotType = record
    Spr: array[0..3] of Byte;
    VelX: array[0..3] of ShortInt;
    VelY: array[0..3] of ShortInt;
    Mode: array[0..3] of Byte;
    HitAnim, HitSfx, Pattern, FireSfx: Byte;
  end;
  { The level: 256 columns of 64 map words.  Bits 0..7 = block, bits 8..14 = event number, bit 15 = draw the sky
    pixels of the block black.  Event numbers above $79 have no actor: $7A = the hero can jump through it, $7B = foreground,
    two blocks alternating, $7C and $7D = foreground, $7E = hurts the hero. }
  TileMap = array[0..255] of array[0..63] of Word;
  { For each map word: whether its event has been started. }
  TileFlags = array[0..255] of array[0..63] of Byte;

const
  { VGA ports and graphics controller register values: an OUT of the word writes index = low byte, value = high byte.
    Write mode 0 stores a CPU byte into the planes of the map mask; write mode 1 stores the four latched bytes. }
  VgaAttrIndex = $3C0;
  VgaSeqIndex = $3C4;
  VgaSeqData = $3C5;
  VgaGcIndex = $3CE;
  VgaCrtcIndex = $3D4;
  VgaStatus = $3DA;
  SeqAllPlanes = $0F02;
  GcModeCpuWrite = $4005;
  GcModeLatchCopy = $4105;
  GcRotateAnd = $0803;
  GcRotateOr = $1003;
  GcRotateXor = $1803;
  GcRotateNone = $0003;
  GcModeLatchCopyAlt = $5905;
  GcSetReset3F = $3F00;
  GcBitMaskLow = $0F08;
  GcBitMaskAll = $FF08;
  { DrawRec.Mode values >= $80: queue entries that are not sprites; DrawEntry hands them to their own routine. Only
    dmSkyOrb, dmTile, dmMirrorA and dmMirrorB are queued by the shipped code; the others have a drawing routine but no
    user in the program (PROVEN: no assignment in src). Modes 0..3 are the pixel shift of an ordinary sprite. }
  dmSkyOrb      = $FF;  { block SprNo over sky pixels only (the sky orb of LevelKind 1), 8 x 28, not clipped }
  dmBlockPacked = $FE;  { block SprNo in packed form ($FF = same as pixel 0 of its group), opaque; unused }
  dmBlockKeyed  = $FD;  { block SprNo, $7F transparent; unused }
  dmTile        = $FC;  { block SprNo painted into all three pages of the ring: a tile replaced in the level }
  dmSkyBlock    = $FB;  { as dmSkyOrb, clipped; unused }
  dmMirrorA     = $FA;  { mirrored copy of the screen above, recoloured to palette $20.. }
  dmMirrorB     = $F9;  { the same, palette $30.. }
  dmNoSpan      = $F0;  { sprite drawn without a restore span: stays in the page; unused }
  dmSkip        = $80;  { entry ignored; unused }
  { EventRec.IntelType: movement kind, the index of the jump table in UpdateActors. Kinds marked "tile" never become
    actors: the tile itself acts. Names are descriptive; the editor's kinds 5, 9, 10 and 17..20 do nothing here. }
  itStill          = $00;  { stands, faces the hero }
  itFaller         = $01;  { falls through everything }
  itLedgeWalker    = $02;  { walks, turns at walls and ledges }
  itLedgeChaser    = $03;  { the same, towards the hero }
  itWalker         = $04;  { walks, falls off ledges, turns at walls }
  itPathFlyer      = $06;  { repeats a level path }
  itSnake          = $07;  { path flyer with a tail; a lethal hit first costs tail segments }
  itAimFlyer       = $08;  { flies to where its shot would hit the hero }
  itSinker         = $0B;  { falls to the floor, then faces the hero }
  itSideMover      = $0C;  { left and right between walls }
  itUpDownMover    = $0D;  { up and down between walls }
  itPacer          = $0E;  { left and right around its origin }
  itVertChaser     = $0F;  { rises and sinks to the hero's height }
  itFlyAcross      = $10;  { flies straight, rearms its tile when off screen }
  itSlimeDrop      = $14;  { name from the editor; does nothing here }
  itScenery        = $15;  { destructible tile }
  itStoneRain      = $16;  { falls again and again from a random column, fires downwards }
  itFlipTiles      = $17;  { no code; used for the animated foreground tile (event 123) }
  itRoller         = $18;  { rests until shot, then rolls }
  itWindZone       = $19;  { tile: wind or belt, see Modifier }
  itSpring         = $1A;  { launches the hero }
  itFloater        = $1B;  { floats on the water line }
  itBridge         = $1C;
  itChainSpinner   = $1D;  { ball on a chain, full circles }
  itChainPendulum  = $1E;  { ball on a chain, swinging }
  itGlider         = $1F;  { sine in x and y }
  itPendulum       = $20;  { swinging without a chain }
  itShyFlyer       = $21;  { approaches while the hero looks away }
  itJumper         = $22;  { jumps up from its origin }
  itShyWalker      = $23;  { like itShyFlyer on the ground }
  itHeroWalker     = $24;  { itWalker that stays near the hero }
  itTubeOpen       = $25;  { tile: push tube, drawn over the sprites with transparent pixels }
  itTubeClosed     = $26;  { tile: push tube, opaque }
  itDropPlatform   = $27;  { falls while the hero rides it or is in its columns, at any height }
  itXray           = $28;  { tile: recolours the sprites on it }
  itDevonShip      = $29;  { boss }
  itMirrorA        = $2A;  { reflecting floor, palette $20 }
  itMirrorB        = $2B;  { reflecting floor, palette $30 }
  itDashBoss       = $2C;  { boss }
  itMergeTile      = $2D;  { tile: over the sprites, its colours $80.. translucent }
  itBigBoss        = $2E;  { boss }
  itCrawlShot      = $2F;  { shot that runs along the floor }
  itOwlBoss        = $30;  { boss }
  itTankBoss       = $31;  { boss }
  itBouncer        = $32;  { bouncing ball, dies at a wall }
  itOwlEgg         = $33;  { egg of the owl boss }
  itSlamBoss       = $34;  { boss }
  itWaterWalker    = $35;  { itLedgeWalker while under water }
  itSwimmer        = $36;  { path flyer while under water }
  itTurner         = $37;  { turns to the hero at intervals }
  itLauncher       = $38;  { catches the hero and throws him up }
  itWaterTurret    = $39;  { under water: shoots in bursts; out of it: invisible }
  itBubble         = $3A;  { rises to the water line }
  itGunnerBoss     = $3B;  { boss }
  itDevanBoss      = $3C;  { final boss }
  itHomer          = $3D;  { minion of the final boss }
  itWhirlBoss      = $3E;  { boss }
  itOrbiter        = $3F;  { minion of the whirlpool boss }
  { EventRec.Modifier outside CollectPickup's list: what touching the actor (or standing in the tile) does. }
  mdEnemy          = 0;    { hurts while Hitpoints > 0 }
  mdPlatform       = 6;    { carries the hero }
  mdNothing        = 7;    { no effect; removed when shot }
  mdBoss           = 8;    { hurts; energy bar; its death ends the level }
  mdWarp           = $0D;  { moves the hero to tile (Par16, Par17) }
  mdWindFloor      = $1C;  { wind for a hero standing in the tile }
  mdSpring         = $1D;  { launches the hero with the template's Facing as speed }
  mdWaterValve     = $1F;  { the water line moves to the actor }
  mdWind           = $20;  { wind for a hero in the tile }
  mdBounce         = $2B;  { like mdSpring, without animation }
  MaxActor         = 47;   { last slot of ActorTab }
  ViewRows         = $A7;  { height of the playfield in pixels (the status panel is below) }
  ViewCols         = $50;  { width of the playfield in columns }
  MapCells         = 256 * 64; { cells of the level map (TileMap, TileFlags) }
  BlockBytes       = 32 * 32;  { picture of one 32 x 32 pixel block }

const
  SinTab: SinArr = (
    0, 201, 402, 603, 804, 1005, 1206, 1407, 1608, 1809, 2009, 2210,
    2410, 2611, 2811, 3012, 3212, 3412, 3612, 3811, 4011, 4210, 4410, 4609,
    4808, 5007, 5205, 5404, 5602, 5800, 5998, 6195, 6393, 6590, 6786, 6983,
    7179, 7375, 7571, 7767, 7962, 8157, 8351, 8545, 8739, 8933, 9126, 9319,
    9512, 9704, 9896, 10087, 10278, 10469, 10659, 10849, 11039, 11228, 11417, 11605,
    11793, 11980, 12167, 12353, 12539, 12725, 12910, 13094, 13279, 13462, 13645, 13828,
    14010, 14191, 14372, 14553, 14732, 14912, 15090, 15269, 15446, 15623, 15800, 15976,
    16151, 16325, 16499, 16673, 16846, 17018, 17189, 17360, 17530, 17700, 17869, 18037,
    18204, 18371, 18537, 18703, 18868, 19032, 19195, 19357, 19519, 19680, 19841, 20000,
    20159, 20317, 20475, 20631, 20787, 20942, 21096, 21250, 21403, 21554, 21705, 21856,
    22005, 22154, 22301, 22448, 22594, 22739, 22884, 23027, 23170, 23311, 23452, 23592,
    23731, 23870, 24007, 24143, 24279, 24413, 24547, 24680, 24811, 24942, 25072, 25201,
    25329, 25456, 25582, 25708, 25832, 25955, 26077, 26198, 26319, 26438, 26556, 26674,
    26790, 26905, 27019, 27133, 27245, 27356, 27466, 27575, 27683, 27790, 27896, 28001,
    28105, 28208, 28310, 28411, 28510, 28609, 28706, 28803, 28898, 28992, 29085, 29177,
    29268, 29358, 29447, 29534, 29621, 29706, 29791, 29874, 29956, 30037, 30117, 30195,
    30273, 30349, 30424, 30498, 30571, 30643, 30714, 30783, 30852, 30919, 30985, 31050,
    31113, 31176, 31237, 31297, 31356, 31414, 31470, 31526, 31580, 31633, 31685, 31736,
    31785, 31833, 31880, 31926, 31971, 32014, 32057, 32098, 32137, 32176, 32213, 32250,
    32285, 32318, 32351, 32382, 32412, 32441, 32469, 32495, 32521, 32545, 32567, 32589,
    32609, 32628, 32646, 32663, 32678, 32692, 32705, 32717, 32728, 32737, 32745, 32752,
    32757, 32761, 32765, 32766, 32767, 32766, 32765, 32761, 32757, 32752, 32745, 32737,
    32728, 32717, 32705, 32692, 32678, 32663, 32646, 32628, 32609, 32589, 32567, 32545,
    32521, 32495, 32469, 32441, 32412, 32382, 32351, 32318, 32285, 32250, 32213, 32176,
    32137, 32098, 32057, 32014, 31971, 31926, 31880, 31833, 31785, 31736, 31685, 31633,
    31580, 31526, 31470, 31414, 31356, 31297, 31237, 31176, 31113, 31050, 30985, 30919,
    30852, 30783, 30714, 30643, 30571, 30498, 30424, 30349, 30273, 30195, 30117, 30037,
    29956, 29874, 29791, 29706, 29621, 29534, 29447, 29358, 29268, 29177, 29085, 28992,
    28898, 28803, 28706, 28609, 28510, 28411, 28310, 28208, 28105, 28001, 27896, 27790,
    27683, 27575, 27466, 27356, 27245, 27133, 27019, 26905, 26790, 26674, 26556, 26438,
    26319, 26198, 26077, 25955, 25832, 25708, 25582, 25456, 25329, 25201, 25072, 24942,
    24811, 24680, 24547, 24413, 24279, 24143, 24007, 23870, 23731, 23592, 23452, 23311,
    23170, 23027, 22884, 22739, 22594, 22448, 22301, 22154, 22005, 21856, 21705, 21554,
    21403, 21250, 21096, 20942, 20787, 20631, 20475, 20317, 20159, 20000, 19841, 19680,
    19519, 19357, 19195, 19032, 18868, 18703, 18537, 18371, 18204, 18037, 17869, 17700,
    17530, 17360, 17189, 17018, 16846, 16673, 16499, 16325, 16151, 15976, 15800, 15623,
    15446, 15269, 15090, 14912, 14732, 14553, 14372, 14191, 14010, 13828, 13645, 13462,
    13279, 13094, 12910, 12725, 12539, 12353, 12167, 11980, 11793, 11605, 11417, 11228,
    11039, 10849, 10659, 10469, 10278, 10087, 9896, 9704, 9512, 9319, 9126, 8933,
    8739, 8545, 8351, 8157, 7962, 7767, 7571, 7375, 7179, 6983, 6786, 6590,
    6393, 6195, 5998, 5800, 5602, 5404, 5205, 5007, 4808, 4609, 4410, 4210,
    4011, 3811, 3612, 3412, 3212, 3012, 2811, 2611, 2410, 2210, 2009, 1809,
    1608, 1407, 1206, 1005, 804, 603, 402, 201, 0, -201, -402, -603,
    -804, -1005, -1206, -1407, -1608, -1809, -2009, -2210, -2410, -2611, -2811, -3012,
    -3212, -3412, -3612, -3811, -4011, -4210, -4410, -4609, -4808, -5007, -5205, -5404,
    -5602, -5800, -5998, -6195, -6393, -6590, -6786, -6983, -7179, -7375, -7571, -7767,
    -7962, -8157, -8351, -8545, -8739, -8933, -9126, -9319, -9512, -9704, -9896, -10087,
    -10278, -10469, -10659, -10849, -11039, -11228, -11417, -11605, -11793, -11980, -12167, -12353,
    -12539, -12725, -12910, -13094, -13279, -13462, -13645, -13828, -14010, -14191, -14372, -14553,
    -14732, -14912, -15090, -15269, -15446, -15623, -15800, -15976, -16151, -16325, -16499, -16673,
    -16846, -17018, -17189, -17360, -17530, -17700, -17869, -18037, -18204, -18371, -18537, -18703,
    -18868, -19032, -19195, -19357, -19519, -19680, -19841, -20000, -20159, -20317, -20475, -20631,
    -20787, -20942, -21096, -21250, -21403, -21554, -21705, -21856, -22005, -22154, -22301, -22448,
    -22594, -22739, -22884, -23027, -23170, -23311, -23452, -23592, -23731, -23870, -24007, -24143,
    -24279, -24413, -24547, -24680, -24811, -24942, -25072, -25201, -25329, -25456, -25582, -25708,
    -25832, -25955, -26077, -26198, -26319, -26438, -26556, -26674, -26790, -26905, -27019, -27133,
    -27245, -27356, -27466, -27575, -27683, -27790, -27896, -28001, -28105, -28208, -28310, -28411,
    -28510, -28609, -28706, -28803, -28898, -28992, -29085, -29177, -29268, -29358, -29447, -29534,
    -29621, -29706, -29791, -29874, -29956, -30037, -30117, -30195, -30273, -30349, -30424, -30498,
    -30571, -30643, -30714, -30783, -30852, -30919, -30985, -31050, -31113, -31176, -31237, -31297,
    -31356, -31414, -31470, -31526, -31580, -31633, -31685, -31736, -31785, -31833, -31880, -31926,
    -31971, -32014, -32057, -32098, -32137, -32176, -32213, -32250, -32285, -32318, -32351, -32382,
    -32412, -32441, -32469, -32495, -32521, -32545, -32567, -32589, -32609, -32628, -32646, -32663,
    -32678, -32692, -32705, -32717, -32728, -32737, -32745, -32752, -32757, -32761, -32765, -32766,
    -32767, -32766, -32765, -32761, -32757, -32752, -32745, -32737, -32728, -32717, -32705, -32692,
    -32678, -32663, -32646, -32628, -32609, -32589, -32567, -32545, -32521, -32495, -32469, -32441,
    -32412, -32382, -32351, -32318, -32285, -32250, -32213, -32176, -32137, -32098, -32057, -32014,
    -31971, -31926, -31880, -31833, -31785, -31736, -31685, -31633, -31580, -31526, -31470, -31414,
    -31356, -31297, -31237, -31176, -31113, -31050, -30985, -30919, -30852, -30783, -30714, -30643,
    -30571, -30498, -30424, -30349, -30273, -30195, -30117, -30037, -29956, -29874, -29791, -29706,
    -29621, -29534, -29447, -29358, -29268, -29177, -29085, -28992, -28898, -28803, -28706, -28609,
    -28510, -28411, -28310, -28208, -28105, -28001, -27896, -27790, -27683, -27575, -27466, -27356,
    -27245, -27133, -27019, -26905, -26790, -26674, -26556, -26438, -26319, -26198, -26077, -25955,
    -25832, -25708, -25582, -25456, -25329, -25201, -25072, -24942, -24811, -24680, -24547, -24413,
    -24279, -24143, -24007, -23870, -23731, -23592, -23452, -23311, -23170, -23027, -22884, -22739,
    -22594, -22448, -22301, -22154, -22005, -21856, -21705, -21554, -21403, -21250, -21096, -20942,
    -20787, -20631, -20475, -20317, -20159, -20000, -19841, -19680, -19519, -19357, -19195, -19032,
    -18868, -18703, -18537, -18371, -18204, -18037, -17869, -17700, -17530, -17360, -17189, -17018,
    -16846, -16673, -16499, -16325, -16151, -15976, -15800, -15623, -15446, -15269, -15090, -14912,
    -14732, -14553, -14372, -14191, -14010, -13828, -13645, -13462, -13279, -13094, -12910, -12725,
    -12539, -12353, -12167, -11980, -11793, -11605, -11417, -11228, -11039, -10849, -10659, -10469,
    -10278, -10087, -9896, -9704, -9512, -9319, -9126, -8933, -8739, -8545, -8351, -8157,
    -7962, -7767, -7571, -7375, -7179, -6983, -6786, -6590, -6393, -6195, -5998, -5800,
    -5602, -5404, -5205, -5007, -4808, -4609, -4410, -4210, -4011, -3811, -3612, -3412,
    -3212, -3012, -2811, -2611, -2410, -2210, -2009, -1809, -1608, -1407, -1206, -1005,
    -804, -603, -402, -201);
  SinPtr: ^SinArr = @SinTab;
  Mul84: array[0..199] of Word = (
    0, 84, 168, 252, 336, 420, 504, 588, 672, 756, 840, 924, 1008, 1092, 1176, 1260,
    1344, 1428, 1512, 1596, 1680, 1764, 1848, 1932, 2016, 2100, 2184, 2268, 2352, 2436, 2520, 2604,
    2688, 2772, 2856, 2940, 3024, 3108, 3192, 3276, 3360, 3444, 3528, 3612, 3696, 3780, 3864, 3948,
    4032, 4116, 4200, 4284, 4368, 4452, 4536, 4620, 4704, 4788, 4872, 4956, 5040, 5124, 5208, 5292,
    5376, 5460, 5544, 5628, 5712, 5796, 5880, 5964, 6048, 6132, 6216, 6300, 6384, 6468, 6552, 6636,
    6720, 6804, 6888, 6972, 7056, 7140, 7224, 7308, 7392, 7476, 7560, 7644, 7728, 7812, 7896, 7980,
    8064, 8148, 8232, 8316, 8400, 8484, 8568, 8652, 8736, 8820, 8904, 8988, 9072, 9156, 9240, 9324,
    9408, 9492, 9576, 9660, 9744, 9828, 9912, 9996, 10080, 10164, 10248, 10332, 10416, 10500, 10584, 10668,
    10752, 10836, 10920, 11004, 11088, 11172, 11256, 11340, 11424, 11508, 11592, 11676, 11760, 11844, 11928, 12012,
    12096, 12180, 12264, 12348, 12432, 12516, 12600, 12684, 12768, 12852, 12936, 13020, 13104, 13188, 13272, 13356,
    13440, 13524, 13608, 13692, 13776, 13860, 13944, 14028, 14112, 14196, 14280, 14364, 14448, 14532, 14616, 14700,
    14784, 14868, 14952, 15036, 15120, 15204, 15288, 15372, 15456, 15540, 15624, 15708, 15792, 15876, 15960, 16044,
    16128, 16212, 16296, 16380, 16464, 16548, 16632, 16716);
  DeathSparkAnim: Word = $79;
  C_1486: Word = 0;
  FatalHalt: Boolean = False;
  DetailLevel: Word = 2;
const
  LastLevel: Byte = 80;
const
  LastWorld: Byte = 80;
const
  ScreenName: string[12] = 'SCREEN-0.LBM';
  Company: string[19] = 'Digital Dimensions'#26;
  Package: string[18] = 'gamepackage v 3.00';
  U_14C6: Word = 0;
  MaxSpeedX: Integer = 12;
  MaxSpeedY: Integer = 8;
  ErrorMsgs: array[0..12] of string[25] = (
    'Too much sprite mem alloc',
    'File not found:',
    'Error in script',
    'Error in font',
    'Error in sprite',
    'Wrong file format',
    'Out of memory heap',
    'Too much video mem alloc',
    'read error',
    'writing error',
    'gamelogic',
    'PSM load error',
    '');

var
  ScratchSeg: Word;
  LoopIdx: Integer;
  LevelTiles: ^TileMap;
  AnimDefs: ^AnimArr;
  EventSpawned: ^TileFlags;
  BonusGems: Word;
  RowShade: array[0..2047] of Byte;                { sky colour of each pixel row of the level }
  BlockMask: array[0..255] of array[0..7] of Byte; { solid cells of 4 x 4 pixels: a byte per row, bit 0 = left }
  BlockFlags: array[0..255] of Byte;               { 1 = picture kept complete, see LoadBlocks }
  BlockPtrs: array[0..255] of Pointer;             { block pictures, 32 x 32 bytes }
  CpuName: string[9];
  TileMapRaw: Pointer;
  U_8DF4: array[$8DF4..$8DF7] of Byte;
  PortraitBank: Pointer;
  BlockMaskOfs: Word;
  FirstBlockSeg: Word;
  SavedBlockUsed: array[0..15] of Byte;
  SavedBlockPtr: array[0..15] of Pointer;
  PageBaseOfs: Word;
  VisPageOfs: Word;
  FrameRowTab: array[0..292] of Pointer;
  FrameData: array[0..292] of Pointer;
  FrameCode: array[0..292] of Pointer;
  GlyphCode: array[0..63] of Pointer;
  U_9D10: array[$9D10..$9E0F] of Byte;
  GlyphWidth: array[0..63] of Byte;
  U_9E50: array[$9E50..$9E53] of Byte;
  FrameInfo: array[0..292] of Word;
  FrameWidth: array[0..292] of Byte;
  FrameHeight: array[0..292] of Byte;
  FrameOffX: array[0..292] of Byte;
  FrameOffY: array[0..292] of Byte;
  Paths: array[0..15, 0..255] of Word;
  PlayerFrame: Word;
  ScrollDirty: Boolean;
  U_C539: Byte;
  GravisPad: Byte;
  B_C53B: Byte;
  SetupRequested: Boolean;
  W_C53E: Word;
  VideoSpriteBytes: Word;
  B_C542: Byte;
  ScrollX: Word;
  ScrollCol: Word;
  ScrollY: Integer;
  StripPlaneNo: Word;
  EventDefs: array[0..126] of EventRec;
  ActorUsed: array[0..47] of Byte;
  ActorTab: array[0..47] of ActRec;
  ActorHitTimer: array[0..47] of Byte;
  SfxRate: array[1..32] of Word;
  ShotTab: array[0..15] of ShotRec;
  ShotTypes: array[0..31] of ShotType;
  FxSlots: array[0..7] of FxRec;
  SparkX: array[0..15] of Integer;
  SparkY: array[0..15] of Integer;
  SparkAnim: array[0..15] of Byte;
  SparkFrame: array[0..15] of Byte;
  FrameOffCount: Word;
  BonusFontBase: Word;
  EnemiesKilled: Word;
  TimeLimit: Word;
  WaterShadeRow: Integer;
  WaterBaseInit: Integer;
  WaterLevel: Integer;
  WaterBase: Integer;
  PlayerX: Integer;
  PlayerCol: Integer;
  PlayerY: Integer;
  GameTick: Word;
  PlayerScore: Longint;
  BossDeathTimer: Integer;
  BossEnergy: Integer;
  BossActorNo: Word;
  BossBarFrame: Byte;
  U_E197: Byte;
  BossHitGuard: Byte;
  LastShotTick: Word;
  EnemyPctShown: Integer;
  ItemPctShown: Integer;
  I_E1A0: Integer;
  EnemyPct: Integer;
  ItemPct: Integer;
  PerfectBonus: Integer;
  TallyTicks: Integer;
  TallyPhase: Word;
  TimeBonus: Integer;
  CodeBytes: Longint;
  SpriteBytes: Longint;
  MemAllocated: Longint;
  ScrollDX: Integer;
  ScrollDY: Integer;
  ClipRight: Integer;
  ClipRightLast: Integer;
  MaxEnergy: Byte;
  EnergyShown: Integer;
  LivesLeft: Integer;
  PlayerEnergy: Integer;
  ItemsCollected: Integer;
  ItemsTotal: Integer;
  EnemiesTotal0: Integer;
  EnemiesTotal1: Integer;
  EnemiesTotal2: Integer;
  WorldNo: Integer;
  LevelNo: Integer;
  EpisodeNo: Integer;
  WorldCount: Integer;
  RespawnTimer: Integer;
  OnPlatform: Boolean;
  PlatformSide: Integer;
  PlatformActor: Integer;
  PlatformPhaseDX: Integer;
  PlatformDX: Integer;
  PlatformDY: Integer;
  GravityTick: Byte;
  IdleTimer: Word;
  JumpAnimPhase: Word;
  JumpActive: Boolean;
  FacingRight: Boolean;
  KnockedBack: Boolean;
  HitFacing: Boolean;
  HurtTimer: Integer;
  BirdTrailPos: Word;
  BirdX: Integer;
  BirdY: Integer;
  PlayerVy: Integer;
  SongPlaying: Boolean;
  B_E1FF: Byte;
  FrameParity: Byte;
  U_E201: Byte;
  DeathTimer: Byte;
  InvincibleTime: Word;
  InvincibleWarnSfx: Word;
  BirdState: Integer;
  FlyMode: Word;
  ShieldOneHit: Word;
  ShieldOneHitAnim: Byte;
  U_E20F: Byte;
  SlowMotion: Boolean;
  CamMode: Integer;
  DebugLevel: Byte;
  U_E215: Byte;
  CheatUsed: Byte;
  U_E217: Byte;
  KeysInstalled: Boolean;
  B_E219: Byte;
  SavedSfxVolume: Byte;
  SavedMusicVolume: Byte;
  DrawQueueLen: Word;
  GlyphBytes: Longint;
  CheckpointX: Integer;
  CheckpointY: Integer;
  CheckpointCamX: Word;
  CheckpointCamY: Integer;
  PlayerStartX: Word;
  PlayerStartY: Word;
  JumpPower: Word;
  FirePressed: Boolean;
  JumpPressed: Boolean;
  NextWeaponPressed: Boolean;
  WeaponAmmo: array[0..7] of Word;
  NextLevel: Byte;
  NextPlanet: Byte;
  UnderWindows: Boolean;
  U_E247: Byte;
  DebugMode: Boolean;
  SpritePassLast: Word;
  LoadSegIdx: Word;
  LoadSegOfs: Word;
  LoadSegSel: Word;
  BirdShotKind: Byte;
  HeroAnim: Byte;
  HeroAnimTab: array[0..43] of Word;
  HeroAnimSets: array[0..3, 0..43] of Word;
  IdleLimit: Word;
  LevelSparkAnim: Byte;
  U_E40F: Byte;
  BossBarAnim: Byte;
  B_E411: Byte;
  B_E412: Byte;
  U_E413: Byte;
  FastFire: Boolean;
  FireInterval: Integer;
  SpeedBoostTime: Word;
  LevelResult: Byte;
  U_E41B: Byte;
  DifficultyLevel: Byte;
  U_E41D: Byte;
  Crouching: Boolean;
  U_E420: array[$E420..$E421] of Byte;
  EnemyInRange: Boolean;
  BirdShotTick: Word;
  HeroHurt: Boolean;
  U_E427: Byte;
  LevelTheme: Byte;
  LevelKind: Byte;
  SkyOrbBlock: Byte;
  U_E42B: Byte;
  Weapon: Byte;
  U_E42D: Byte;
  DeathFadeKind: Byte;
  U_E42F: Byte;
  OnBridge: Boolean;
  InWind: Boolean;
  HeroEvent: Word;
  WindX: Integer;
  WindY: Integer;
  WindSfxFrame: Word;
  WindSnap: Word;
  SfxJump: Byte;
  SfxHurt: Byte;
  SfxBored: Byte;
  B_E43F: Byte;
  SfxPush: Byte;
  SfxTally: Byte;
  SfxLevelDone: Byte;
  B_E443: Byte;
  SfxShieldBreak: Byte;
  SfxBonusWarp: Byte;
  B_E446: Byte;
  B_E447: Byte;
  BonusWarp: Boolean;
  BonusMapNo: Word;
  BonusStart: Boolean;
  U_E44D: Byte;
  LastWeapon: Byte;
  U_E44F: Byte;
  WeaponIconId: Byte;
  WeaponIconRows: Integer;
  ShieldAnim: Byte;
  ShieldHits: Integer;
  U_E458: array[$E458..$E459] of Byte;
  ShownLives: Word;
  ShownScore: Longint;
  ShownTime: Word;
  CamTargetX: Integer;
  CamTargetY: Integer;
  ShakeFrames: Integer;
  ShakeX: Integer;
  ShakeY: Integer;
  HeroSpeedX: Integer;
  HeroSpeedY: Integer;
  FlyAnimLeft: Byte;
  FlyAnimRight: Byte;
  BirdAnimLeft: Byte;
  BirdAnimRight: Byte;
  B_E474: Byte;
  U_E475: Byte;
  Weapon4Shot: Byte;
  U_E477: Byte;
  SlideMode: Byte;
  SongSpeed: array[0..2] of Byte;
  B_E47E: array[0..$1F] of Byte;
  OnScrollLeft: procedure;
  OnScrollRight: procedure;
  OnScrollUp: procedure;
  OnScrollDown: procedure;
  ActorsPrevFrame: Integer;
  ActorsThisFrame: Integer;
  SfxName: array[1..32] of string[8];
  LevelSongName: string[12];
  LevelScreenName: string[12];
  W_E5EE: Word;
  B_E5F0: Byte;
  U_E5F2: array[$E5F2..$E5FB] of Byte;
  EndScreenName: string[12];
  SegCodeAlias: array[0..20] of Word; { code selectors of segscr }
  PlanetName: string[17];
  TileSetNo: string[5];
  LevelSignature: string[21];
  SparkFirstFrame: Byte;
  U_E664: array[$E664..$E665] of Byte;
  LevelEndTimer: Byte;
  B_E667: Byte;
  HolidaySeason: Boolean;
  DrawQueue: array[0..127] of DrawRec;
  SpanLast0: Integer;
  SpanLast1: Integer;
  SpanPages: array[0..255] of SpanRec;

function SinMul(R, Angle: Integer): Integer;
function CosMul(R, Angle: Integer): Integer;
procedure Fatal(Code: Word; Msg: string);
procedure WriteBlock(var F: File; var Buf; Count: Word);
procedure ReadBlock(var F: File; var Buf; Count: Word);
procedure SeekPos(var F: File; Pos: Longint);
procedure OpenFile(Name: string; var F: File);
function FileExist(const Name: string): Boolean;

implementation

uses Dos, U7B;

function SinMul(R, Angle: Integer): Integer; assembler;
asm
  mov ax, R
  add ax, ax
  les di, SinPtr
  mov bx, Angle
  and bx, 3FFh
  add bx, bx
  mov bx, es:[bx+di]
  imul bx
  mov ax, dx
end;

function CosMul(R, Angle: Integer): Integer; assembler;
asm
  mov ax, R
  add ax, ax
  les di, SinPtr
  mov bx, Angle
  add bx, 0FFh
  and bx, 3FFh
  add bx, bx
  mov bx, es:[bx+di]
  imul bx
  mov ax, dx
end;

procedure Fatal(Code: Word; Msg: string);
begin
  SetTextMode;
  Writeln('Fatal error. Game halted.');
  if Code <= 12 then
    Writeln(ErrorMsgs[Code] + ' ' + Msg)
  else
    Writeln(Msg);
  Writeln('Please run HELPME.EXE for more information.');
  if ExitCode = 0 then
  begin
    FatalHalt := True;
    Halt(1);
  end;
end;

procedure WriteBlock(var F: File; var Buf; Count: Word);
var
  Written: Word;
begin
  BlockWrite(F, Buf, Count, Written);
  if (Count <> Written) or (IOResult <> 0) then Fatal(9, '');
end;

procedure ReadBlock(var F: File; var Buf; Count: Word);
var
  Got: Word;
begin
  BlockRead(F, Buf, Count, Got);
  if (Count <> Got) or (IOResult <> 0) then Fatal(8, Copy(FileRec(F).Name, 1, 12));
end;

procedure SeekPos(var F: File; Pos: Longint);
begin
  Seek(F, Pos);
  if IOResult <> 0 then Fatal(8, Copy(FileRec(F).Name, 1, 12));
end;

procedure OpenFile(Name: string; var F: File);
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  if (IOResult <> 0) or (FileSize(F) = 0) then Fatal(1, Name);
end;

function FileExist(const Name: string): Boolean;
var
  F: File;
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  Close(F);
  FileExist := (IOResult = 0) and (Name <> '');
end;

begin
  New(LevelTiles);
  TileMapRaw := @LevelTiles^;
  New(AnimDefs);
  BlockMaskOfs := Ofs(BlockMask);
  MemAllocated := $A000;
  FillChar(HeroAnimSets, SizeOf(HeroAnimSets), 0);
  B_C542 := 0;
end.
