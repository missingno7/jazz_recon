unit Bonus;
{ The bonus stage. A 256 x 256 tile map (BONUSMAP.0nn, 32 x 32 texel tiles of the set it names, BONUS.000 sprites) is
  seen from behind the hero in a Mode-7 style projection: the floor is a perspective-resampled 256 x 256 texel window
  (FloorTexSeg) turned by CamAngle, a sky gradient and a 20-line horizon strip are drawn above it and the objects
  (gems, time, bumpers, exit) are projected and drawn as pre-scaled compiled sprites. The hero steers with turn and
  speed, dashes, jumps (the camera height FloorDiv dips and the sprite rises by JumpY) and must collect GemGoal gems
  before the clock (TimeLeft) runs out. The unit reuses the level memory of the main game (see the absolute
  variables below); the next level load rebuilds everything it overwrites. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  { An event cell found around the player this frame: event number, position of the cell in texels in the frame of
    CamX/CamY (X = (cell column - 4) mod 256 * 32, Y likewise: the event map is read 4 cells to the right and below
    where the hero's position CamX/CamY sits, because the hero's own cell is CamTile + 4) and the offset of the cell in
    the event map (to clear it when collected). ProjectSprite then adds 16 for the centre of the cell. }
  BonusHit = record
    Ev, X, Y, Ofs: Word;
  end;

const
  QuitMsg: string[8] = 'QUIT Y/N';
  { Gem counter currently drawn in the HUD; follows BonusGems one step per frame. }
  GemsShown: Word = 1;
  { Set to 1 at the start of the stage and never read (a counterpart of GemsShown that is no longer used). }
  Unread0190: Word = 1;
  Unread0192: Word = 1;
  { Added to the camera position (times 32) to centre the 256-texel floor window: 128 texels = 4 tiles ahead. }
  FloorOrgBias: Longint = $800000;
  { Hero sprite (BONUS.000 entries 19..28 are the hero seen from eight sides) for each 64-unit sector of the heading,
    used while the stage spins at the start and at the end. }
  HeroAnimByAngle: array[0..7] of Byte = ($13, $15, $16, $17, $18, $19, $1A, $1C);

var
  FrameCount: Word;          { compiled frames in FramePtr (plain sprites count ScaleSteps each) }
  DrawMode: Word;            { floor renderer: 0 DrawFloor (80 samples/line), 1 DrawFloorHalf (160), 2 DrawFloorFull (320);
                               F1 cycles it }
  HitIdx: Integer;           { loop counter over Hits }
  TurnSpeed: Integer;        { CamAngle change per frame (1/512 turn); keys change it, turntables and the finish spin set it }
  ForwardSpeed: Integer;     { signed speed along the heading, 1/8 texel per frame }
  JumpY: Integer;            { hero sprite height above the ground in lines, 0 or negative }
  CamTileX: Integer;         { tile column of the camera (CamX shr 16); the hero's cell is 4 tiles further }
  CamTileY: Integer;
  SpriteTop: array[0..1] of Integer; { per page: topmost line a sprite reached, where DrawSky redraws from }
  FloorOrgX, FloorOrgY: Longint;     { texel position (16.16) of the floor point under the hero, with 128 texels bias }
  CamX, CamY: Longint;       { camera position, tile in bits 16..23, texel in bits 11..15, 24 bits wrap }
  JumpPhase: Integer;        { GameTick and 7 at take-off: the tick that advances JumpVel; FloorDivVel uses the low 2 bits }
  JumpVel: Integer;          { vertical speed of JumpY, grows by 1 every 8 ticks }
  FloorDivVel: Integer;      { speed of FloorDiv; negative while rising, 8 or more means on the ground }
  StartTileX: Word;          { start tile from the map file }
  TexX: Word;                { texel column / row of the floor texture window origin last rendered }
  StartTileY: Word;
  TexY: Word;
  CamAngle: Integer;         { heading in 1/512 turn; 0 = map up (-Y), increasing turns to +X }
  RunFrame: Integer;         { run cycle position 0..9 }
  Unread2886: Integer;           { set to CamAngle at the start and on a turntable, never read }
  Unread2888: Byte;              { cleared at the start, never read }
  Unread288A: Word;              { cleared at the start, never read }
  FloorDiv: Integer;         { camera height divisor: 600 on the ground, falls while jumping; floor step = sin / FloorDiv }
  TileSeg: Word;             { segment of the 60 tiles (32 x 32 bytes each) of the tile set }
  MapSeg: Word;              { segment of the 256 x 256 tile map (row = high byte of the offset) }
  FloorTexSeg: Word;         { segment of the 256 x 256 texel floor window (row = high byte) }
  EventSeg: Word;            { segment of the 256 x 256 event map }
  DashTimer: Integer;        { frames of dash left, 60 at the start }
  Braking: Boolean;          { DOWN pressed on the ground while moving forward: braking animation }
  IntroSpin: Word;           { frames of the opening spin left (64) }
  Unread289C: Word;              { both set to $2F06 at the start and never read }
  Unread289E: Word;
  FrameW: array[0..511] of Byte;   { width in pixels of each compiled frame }
  FrameH: array[0..511] of Byte;   { height in lines of each compiled frame }
  Hits: array[0..63] of BonusHit;  { events found in the 8 x 8 cells around the player this frame }
  U_2EA0: array[$2EA0..$2F1F] of Byte;
  TextBuf: string[19];
  NumBuf: string[2];
  TileSetName: string[8];   { tile set named in the map file; <name>.000 is loaded }
  SavedFrame: Word;         { GameTick on entry, restored on exit }
  IdleTicks, IdlePhase, IdleStep, BumpAnim: Word; { frames without input; idle animation phase and step; bump sequence 0..20 }
  Unread2F4C: Word;             { set to $26 on a bump, never read }
  BumpPhase: Word;          { GameTick and 3 at the bump: BumpAnim advances on that tick }
  Unread2F50: Word;             { cleared at the start and while the joystick is centred, never read }
  TapTimer: Word;           { frames since UP / fire was last pressed (double tap = dash) }
  Unread2F54: Byte;             { GameTick shr 1 and 1 each frame, never read }
  GemGoal: Word;            { gems needed, from the map file }
  PauseVel: Integer;        { PAUSE text speed in the pause animation }
  WarpCounter: Integer;     { starts at -180; WarpRows wipes the opening message while it counts 1..40; pause and quit
                              are accepted once it passes 38 }
  PauseY: Integer;
  Unread2F5E: Word;             { GameTick copy kept while paused, never read }
  PausePage: Byte;          { page drawn by the pause loop }
  ProjX, ProjY, ProjDepth: Integer; { screen position and depth of the last sprite ProjectSprite accepted (also scratch) }

procedure BonusLevel;

implementation

uses Crt, MASI, Clock, SprComp, U6A, Audio, Vga, Globals, VMode, Keyboard, MacroJoy;

const
  { Indices of KeyCfg (the configured scan code of each action) and the fixed scan codes this unit reads. }
  KeyUp = 0;     { accelerate }
  KeyDown = 1;   { brake and reverse }
  KeyLeft = 2;
  KeyRight = 3;
  KeyFire = 4;   { dash }
  KeyJump = 6;
  ScanP = $19;
  ScanT = $14;
  ScanF1 = $3B;

  { Collision class of each group of 16 floor tiles (indexed by the floor texel colour shr 4). }
  CellKind: array[0..15] of Byte = (0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 1, 2, 3, 4);

const
  Page2 = $4440;  { start offset of the second screen page (VisPageOfs page flipping) }

  { Screen layout (mode X, 84-byte rows, 336 x 200 visible 320 x 200): sky lines 0..SkyLines-1, a 20-line horizon
    strip, then FloorRows lines of floor down to the last line. }
  FloorRows = 84;
  FloorBottomOfs = 199 * 84;  { video offset of the last floor line (the floor is drawn bottom-up) }
  SkyLines = $60;
  SkyTopMax = 80;

  { Perspective of the floor: line r (0 = bottom) looks RowDistance[r] = (65536 + 1200) div (446 - 5 * r) texels away,
    the player's own ground point is PlayerRow lines above the bottom. }
  DistBase = 446;
  DistStep = 5;
  DistNumLo = $4B0;
  DistNumHi = 1;
  PlayerRow = 30;

  { FloorDiv (camera height divisor): the floor step is sin/cos divided by FloorDiv, sprites use DivBase - FloorDiv. }
  DivBase = $400;
  GroundDiv = $258;   { standing on the floor }
  LowestDiv = $190;   { clamp of a jump (never reached by the jump curve, which bottoms out at 488) }
  NearGroundDiv = $212;  { strictly above this the player counts as being on the floor (pickups, slow tiles) }

  { ProjectSprite: relative positions are in quarter texels, culled beyond +-CullRange. Depth Z (rotated forward
    distance, 1/64 units) maps to screen line HorizonY + ProjFocal / (Z + NearZ) and the lateral offset to column
    ScreenMidX + lateral * LateralScale / (Z / 4 + 20); queued sprites sort by Z + DepthBias (the hero is drawn at 90). }
  CullRange = 450;
  OffScreen = $7FFF;
  RotShift = 64;
  NearZ = 41;
  ProjFocal = 2024;
  HorizonY = 112;
  ScreenMidX = 160;
  LateralScale = 50;
  DepthBias = 100;
  ScaleSteps = 32;  { every plain bonus sprite is compiled in ScaleSteps sizes, size k = k / 10 of the original }

  { Pickup test of UpdateBonus: an event whose projected position falls in this screen box is touched. }
  TouchMaxDepth = 180;
  TouchMinX = 96;
  TouchMaxX = 204;
  TouchMinY = 150;
  TouchMaxY = 190;

  { BonusEvent.Kind }
  EvTime = 1;    { +60 seconds, at most 599 }
  EvGem = 2;     { one gem }
  EvExit = 7;    { ends the stage at once (result BonusExit) }
  EvBounceBack = 8;  { bounces the player back; stays on the map }

  { LevelResult values of the bonus stage }
  BonusWon = 0;      { gem goal reached }
  BonusDemoEnd = 1;  { demo macro finished }
  BonusExit = 2;     { exit event touched }
  BonusTimeUp = 3;
  BonusQuit = 8;     { ESC answered Y }

  { Floor classes returned by CellKind (the colour of the floor texel under the player) }
  FloorWall = 1;     { solid; a fast player is bumped back }
  FloorSoft2 = 2;    { slows the player; solid while jumping high }
  FloorSoft3 = 3;    { slows the player }
  FloorPad = 4;      { launches a jump }
  FloorTurn = 5;     { turntable: turns the player }

  { Speeds in 1/8 texel per frame }
  MaxRunSpeed = 10;
  MaxDashSpeed = 20;
  BumpSpeed = 12;
  DashFrames = 60;

type
  { Scratch tables of the stage laid over BlockMask (2048 bytes) and BlockFlags (256 bytes) of the main game, which
    together are exactly SizeOf(BonusTables). RowOfs (line offsets built by InitTables) is never read afterwards;
    FirstFrame maps a sprite number of BONUS.000 to its first compiled frame in FramePtr. }
  BonusTables = record
    Unused0: array[0..9] of Byte;
    RowOfs: array[0..599] of Word;
    Unused4BA: array[$4BA..$7FF] of Byte;
    FirstFrame: array[0..127] of Word;
  end;
  { Event definition of the map file (16 of them, read raw over the first 256 bytes of EventDefs): Level is the lowest
    difficulty it appears on, Anim an animation of the map (AnimDefs) whose frame is a BONUS.000 sprite, Kind the effect
    when touched (EvTime..EvBounceBack; 5 is defined but never placed and has no effect), Size the number of extra sprites
    stacked above it, Sound the effect number played. Unused8[8] is 1 for time, gem and kind 5 and 0 for exit and bumper,
    Unused8[9] is 3 everywhere; the other unnamed bytes are 0 in all shipped maps and nothing reads any of them. }
  BonusEvent = record
    Unused0: array[0..3] of Byte;
    Level: Byte;
    Anim: Byte;
    Frame: Byte;
    Kind: Byte;
    Unused8: array[8..10] of Byte;
    Size: Byte;
    UnusedC: Byte;
    Sound: Byte;
    UnusedE: array[14..15] of Byte;
  end;
  { Entry of the depth-sorted draw list: screen position, sprite number (or hero animation), copies stacked upward
    minus one (Attr $FF = unscaled planar hero sprite) and depth (larger = farther). }
  BonusDrawRec = record
    PosX, PosY: Integer;
    Sprite, Attr: Byte;
    Depth: Integer;
  end;

{ The stage reuses the main game's level memory instead of owning storage (all five are DS-relative, directly
  addressed variables, so the original declared them at fixed addresses, most plausibly with `absolute`). Everything
  they overlay is reloaded by the next level load (LoadLevel reads BlockFlags, BlockMask, Paths and EventDefs, LoadBlocks
  fills BlockPtrs, StartLevel clears ActorUsed and DrawQueue, the sprite loader rebuilds FrameData and friends). The
  16-byte BonusEvent records cover the first half of the 32-byte EventRec entries; FramePtr (2048 bytes) ends 32 bytes
  into ActorHitTimer, which LoadSprites has cleared. }
var
  Tabs: BonusTables absolute BlockMask;
  FramePtr: array[0..511] of Pointer absolute ActorTab;  { compiled frame code, Seg:Ofs in the code aliases }
  Events: array[0..15] of BonusEvent absolute EventDefs;
  DrawList: array[0..127] of BonusDrawRec absolute DrawQueue;  { QueueDraw stops at 128 entries }
  RowDistance: array[0..83] of Word absolute Paths;

{ Fills the perspective tables once per stage. RowDistance[r] = (65536 + 1200) div (446 - 5 * r) for the 84 floor lines
  (r = 0 is the bottom line, distances 149 .. 2152; the divisor reaches 31 at the horizon side). The rest is dead: a
  ramp 84, 84, 85, 85 .. 254, 254 is stored at BlockPtrs + 5 and RowOfs[i] = (ramp[i] div 8) * 84 at BlockMask + 10;
  the loop reads past the ramp's 342 bytes for the last 258 entries, and nothing ever reads RowOfs. }
procedure InitTables; assembler;
var
  Unused: Word; { keeps frame size }
asm
  mov cx, DistBase
  mov ax, ds
  mov es, ax
  mov di, offset RowDistance
  mov bx, FloorRows
@1:
  mov ax, DistNumLo
  mov dx, DistNumHi
  idiv cx
  stosw
  sub cx, DistStep
  dec bx
  jne @1
  mov di, offset BlockPtrs
  add di, 5
  mov bx, 171
  mov al, 0FFh
  sub al, bl
@2:
  stosb
  stosb
  inc al
  dec bx
  jne @2
  mov di, offset BlockMask
  add di, 10
  mov si, 5
  mov bx, 600
@3:
  xor ah, ah
  mov al, byte ptr BlockPtrs[si]
  shl ax, 5
  shr ax, 8
  mov cx, ax
  mov dx, ax
  shl ax, 6
  shl cx, 4
  shl dx, 2
  add ax, cx
  add ax, dx
  stosw
  inc si
  dec bx
  jne @3
end;

{ Loads BONUSMAP.0nn and the tile set it names. File layout: 90 bytes of editor text, tile set name (Pascal string,
  9 bytes), 22 bytes skipped, music name (13), 32 animation definitions of 64 bytes (AnimDefs), 32 animation names of
  16 bytes (read and ignored), then three RLE chunks: the 256 x 256 tile map, 16 event definitions of 16 bytes
  (BonusEvent) and the 256 x 256 event map, then 16 sound rates, 16 sound names and the trailer: $FFFF, time in seconds,
  gem goal, start tile X and Y and six more words that are read and dropped. A different first word leaves TimeLeft,
  GemGoal and the start at their earlier values. Both maps are expanded to offset $4040 of their segments and, as the
  chunk is $FFFF long, wrap in the 64 KB segment: file byte i lands at offset (i + $4040) mod $10000, that is row
  (i shr 8) + 64, column (i and $FF) + 64, modulo 256 (the map is a torus). The tile set file holds an
  832 x 20 background ($4100 bytes: a 512-pixel panorama whose first 320 columns are repeated after it to allow
  wrap-around scrolling), the 768-byte palette and the tiles (up to 60 of 32 x 32 bytes). The background is copied to
  video memory twice, the second copy starting at plane 2 (shifted by two pixels), for DrawSky. The background chunk
  decodes to $6800 bytes (832 x 32), of which only the first $4100 are used; the tiles then overwrite it. The 16 sound
  rates are words (SfxRate) and the 16 sound names 9-byte Pascal strings (the first $90 bytes of SfxName). The chunk
  that fills the maps is $FFFF bytes long, so the cell that would land at offset $403F keeps stale contents. }
procedure LoadBonusMap;
var
  F: File;
  W: Word;
  S: string;
begin
  Str(BonusMapNo, S);
  if Length(S) = 1 then S := '0' + S;
  S := 'BONUSMAP.0' + S;
  if not FileExist(S) then Fatal(1, S);
  OpenFile(S, F);
  SeekPos(F, FilePos(F) + 90);
  ReadBlock(F, TileSetName, 9);
  SeekPos(F, FilePos(F) + 9 + 13);
  ReadBlock(F, LevelSongName, 13);
  ReadBlock(F, AnimDefs^, $800);
  ReadBlock(F, Mem[MapSeg:0], $200);
  ReadRleChunk(F, Mem[MapSeg:$4040], $FFFF);
  ReadRleChunk(F, EventDefs, $100);
  ReadRleChunk(F, Mem[EventSeg:$4040], $FFFF);
  ReadBlock(F, SfxRate, $20);
  FillBytes(SfxName, $120, 0);
  ReadBlock(F, SfxName, $90);
  ReadBlock(F, W, 2);
  if W = $FFFF then
  begin
    ReadBlock(F, TimeLeft, 2);
    ReadBlock(F, GemGoal, 2);
    ReadBlock(F, StartTileX, 2);
    ReadBlock(F, StartTileY, 2);
    ReadBlock(F, W, 2);
    ReadBlock(F, W, 2);
    ReadBlock(F, W, 2);
    ReadBlock(F, W, 2);
    ReadBlock(F, W, 2);
    ReadBlock(F, W, 2);
  end;
  Close(F);
  OpenFile(TileSetName + '.000', F);
  ReadRleChunk(F, Mem[TileSeg:0], $4100);
  asm
    push ds
    mov ax, TileSeg
    mov es, ax
    mov ds, ax
    mov si, 0
    mov di, 200h
    mov bx, 20
  @1:
    mov cx, 160
    rep movsw
    add di, 200h
    add si, 200h
    dec bx
    jne @1
    pop ds
  end;
  CopyPlanes(TileSeg, 0, $8880, $1040);
  CopyPlanes(TileSeg, 2, $98C0, $1040);
  SelectAllPlanes;
  ReadRleChunk(F, LevelPal, $300);
  ReadRleChunk(F, Mem[TileSeg:0], $FA00);
  Close(F);
end;

{ Map mask bytes per plane (code-resident table, read as cs:PlaneMasks[bx]). }
procedure PlaneMasks; assembler;
asm
  db 11h, 22h, 44h, 88h
end;

{ Loads the bonus sprites from Name. BONUS.000: word entry count, word index of the first font entry, then per entry
  a header of four words (w, h, a, b) followed by its data; the unit of w and the meaning of a, b depend on the kind:
    plain (a = $FFFF): w in pixels, b bytes of 8-bit pixels (w * h, colour 0 transparent);
    masked hero sprite (entries before the font): w in groups of 4 pixels, b = w * h bytes, the plane mask of each group
      (as in LOADER's latch frames, but without a row table), read first, then the four planes of a bytes each: the
      groups that are not empty, which go to video memory;
    font (entries from the font index on): w in pixels, a = bytes of each of the four planes (a plane is w / 4
      rounded up, times h), b unused, then the four planes.
  Three kinds are compiled to code, packed into the 64000-byte buffers segscr[6..15] and
  addressed by FramePtr/FrameW/FrameH; Tabs.FirstFrame[entry] gives the first frame of an entry:
    plain (kind $FFFF, the map objects): scaled to ScaleSteps sizes (size k = k / 10, k = 1..32), one frame each;
    masked hero sprites (entries before the font): planar data goes to off-screen video memory from $A900, the code
      (CompileLatchSprite) draws it with the four planes;
    font entries (from BonusFontBase): CompileStoreSprite.
  Fatal 0 when the buffers or the 512 frame slots run out. }
procedure LoadSprites(Name: string);
var
  DstPos: Word;
  I: Integer;
  Unused106: Word;
  Size: Word;
  W, H: Word;
  VidOfs: Word;
  Kind: Word;
  Unused112: Word;
  SrcSeg, SrcOfs: Word;
  Unused118, Unused11A: Word;
  SegNo, DstSeg, DstOfs: Word;
  CopySeg, CopyOfs: Word;
  Src, Dst: Pointer;
  Scale, SH, SW: Word;
  F: File;
  EndA, EndB: Longint;
  Unused1BC: array[0..13] of Byte; { keeps frame size }
begin
  OpenFile(Name, F);
  VidOfs := $A900;
  VideoSpriteBytes := 0;
  UnusedSpriteCount := 0;
  SpriteBytes := 0;
  SegNo := 6;
  DstSeg := segscr[SegNo];
  DstOfs := 0;
  FillBytes(FramePtr, $800, 0);
  FrameCount := 0;
  CodeBytes := 0;
  ReadBlock(F, FrameOffCount, 2);
  ReadBlock(F, BonusFontBase, 2);
  for I := 0 to FrameOffCount - 1 do
  begin
    ReadBlock(F, Mem[segscr[2]:0], 8);
    asm
      mov es, word ptr segscr+2
      mov ax, es:[0]
      mov W, ax
      mov ax, es:[2]
      mov H, ax
      mov ax, es:[4]
      mov Kind, ax
      mov ax, es:[6]
      mov Size, ax
    end;
    FrameWidth[I] := W;
    FrameHeight[I] := H;
    if Kind = $FFFF then
    begin
      FrameRowTab[I] := nil;
      FrameData[I] := Ptr(segscr[2], 0);
      ReadBlock(F, FrameData[I]^, Size);
      FrameInfo[I] := 1;
      CopySeg := segscr[2];
      CopyOfs := 0;
      sseg := ScratchSeg;
      W := FrameWidth[I];
      H := FrameHeight[I];
      asm
        push ds
        mov ax, sseg
        mov es, ax
        xor di, di
        mov si, CopyOfs
        mov dx, W
        mov ax, CopySeg
        mov ds, ax
        mov bx, H
        cld
      @1:
        mov cx, dx
        rep movsb
        mov cx, 320
        sub cx, dx
        xor ax, ax
        rep stosb
        dec bx
        jne @1
        pop ds
      end;
      Tabs.FirstFrame[I] := FrameCount;
      Src := Ptr(sseg, 0);
      Dst := Ptr(ScratchSeg, $7D00);
      for Scale := 1 to ScaleSteps do
      begin
        SW := Scale * W div 10 + 1;
        SH := Scale * H div 10 + 1;
        DstPos := (SW - 1) shr 4 + SH * 84;
        ScaleBitmap(Src^, Dst^, W, H, SW, SH);
        Size := CompileBitmap(Dst^, $80, SH, 0, DstPos, segscr[3]);
        if Size = 0 then Fatal(4, '');
        EndB := DstOfs;
        Inc(EndB, Size);
        if EndB >= $FA00 then
        begin
          Inc(SegNo);
          if SegNo > 15 then Fatal(0, '');
          DstSeg := segscr[SegNo];
          DstOfs := 0;
          Inc(SpriteBytes, $FA00);
        end;
        FrameW[FrameCount] := SW;
        FrameH[FrameCount] := SH;
        FramePtr[FrameCount] := Ptr(SegCodeAlias[SegNo], DstOfs);
        Inc(FrameCount);
        if FrameCount > $1FF then Fatal(0, '');
        Move(Mem[segscr[3]:0], Mem[DstSeg:DstOfs], Size);
        Inc(DstOfs, Size);
        Inc(CodeBytes, Size);
      end;
    end
    else if I >= BonusFontBase then
    begin
      Scale := Kind;
      Kind := Size;
      Size := Scale;
      FrameData[I] := Ptr(segscr[2], 0);
      SrcSeg := segscr[2];
      SrcOfs := 0;
      ReadBlock(F, Mem[SrcSeg:SrcOfs], Size);
      Inc(SrcOfs, Size + 1);
      ReadBlock(F, Mem[SrcSeg:SrcOfs], Size);
      Inc(SrcOfs, Size + 1);
      ReadBlock(F, Mem[SrcSeg:SrcOfs], Size);
      Inc(SrcOfs, Size + 1);
      ReadBlock(F, Mem[SrcSeg:SrcOfs], Size);
      FrameInfo[I] := 3;
      Scale := FrameWidth[I];
      FrameWidth[I] := Scale shr 2;
      if Scale and 3 <> 0 then Inc(FrameWidth[I]);
      Size := CompileStoreSprite(I, ScratchSeg, 0);
      if Size = 0 then Fatal(4, '');
      FrameWidth[I] := Scale;
      EndA := DstOfs;
      Inc(EndA, Size);
      if EndA >= $FA00 then
      begin
        Inc(SegNo);
        if SegNo > 15 then Fatal(0, '');
        DstSeg := segscr[SegNo];
        DstOfs := 0;
        Inc(SpriteBytes, $FA00);
      end;
      Tabs.FirstFrame[I] := FrameCount;
      FrameW[FrameCount] := FrameWidth[I];
      FrameH[FrameCount] := FrameHeight[I];
      FramePtr[FrameCount] := Ptr(SegCodeAlias[SegNo], DstOfs);
      Inc(FrameCount);
      if FrameCount > $1FF then Fatal(0, '');
      MoveBytes(Mem[ScratchSeg:0], Mem[DstSeg:DstOfs], Size);
      Inc(DstOfs, Size);
      Inc(CodeBytes, Size);
    end
    else
    begin
      FrameData[I] := Ptr(segscr[2], 0);
      ReadBlock(F, FrameData[I]^, Size);
      EndA := VidOfs;
      Inc(EndA, Kind);
      if EndA > $FFFF then Fatal(0, '');
      SelectPlane(0);
      ReadBlock(F, Mem[SegA000:VidOfs], Kind);
      SelectPlane(1);
      ReadBlock(F, Mem[SegA000:VidOfs], Kind);
      SelectPlane(2);
      ReadBlock(F, Mem[SegA000:VidOfs], Kind);
      SelectPlane(3);
      ReadBlock(F, Mem[SegA000:VidOfs], Kind);
      FrameInfo[I] := VidOfs;
      Inc(VideoSpriteBytes, Kind);
      Inc(VidOfs, Kind);
      Size := CompileLatchSprite(I, ScratchSeg, 0);
      if Size = 0 then Fatal(0, '');
      EndA := DstOfs;
      Inc(EndA, Size);
      if EndA >= $FA00 then
      begin
        Inc(SegNo);
        if SegNo > 15 then Fatal(0, '');
        DstSeg := segscr[SegNo];
        DstOfs := 0;
        Inc(SpriteBytes, $FA00);
      end;
      Tabs.FirstFrame[I] := FrameCount;
      FrameW[FrameCount] := FrameWidth[I] shl 2;
      FrameH[FrameCount] := FrameHeight[I];
      FramePtr[FrameCount] := Ptr(SegCodeAlias[SegNo], DstOfs);
      Inc(FrameCount);
      if FrameCount > $1FF then Fatal(0, '');
      Move(Mem[ScratchSeg:0], Mem[DstSeg:DstOfs], Size);
      Inc(DstOfs, Size);
      Inc(CodeBytes, Size);
    end;
  end;
  Close(F);
  Inc(SpriteBytes, DstOfs);
end;

{ Draws compiled frame Frame (FramePtr) at byte column X, row Y of the current page; Plane selects the first plane
  of the 4-pixel group (the frame code steps the map mask itself). }
procedure DrawFrame(X, Y: Integer; Frame, Plane: Word);
var
  Ofs: Word;
  P: Pointer;
begin
  Ofs := VisPageOfs + X + Mul84[Y];
  P := FramePtr[Frame];
  if P <> nil then
  asm
    push ds
    mov ds, SegA000
    mov si, Ofs
    add si, 80h
    mov di, si
    mov dx, 3C5h
    mov cl, byte ptr Plane
    mov ax, 11h
    rol ax, cl
    out dx, al
    call P
    pop ds
  end;
end;

{ Draws S with the bonus font (frames after BonusFontBase: a..z, 0..9, ':', '!', '/', '.'); other characters advance
  X by 12 pixels. }
procedure DrawText(X, Y: Integer; S: string);
var
  Frame: Word;
  C: Integer;
  I: Integer;
begin
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      C := Ord(S[I]) + 26 - $30
    else if S[I] in ['a'..'z'] then
      C := Ord(S[I]) - $61
    else if S[I] in ['A'..'Z'] then
      C := Ord(S[I]) - $41
    else
      case S[I] of
        ':': C := 36;
        '!': C := 37;
        '/': C := 38;
        '.': C := 39;
      else
        Inc(X, 12);
        Continue;
      end;
    Frame := Tabs.FirstFrame[BonusFontBase + C];
    DrawFrame(X shr 2, Y, Frame, X and 3);
    Inc(X, FrameWidth[BonusFontBase + C]);
  end;
end;

{ Appends a sprite to the bonus draw list (at most 128 entries). }
procedure QueueDraw(X, Y, Z: Integer; Spr, A: Byte);
begin
  if DrawQueueLen <= $7F then
    with DrawList[DrawQueueLen] do
    begin
      PosX := X;
      PosY := Y;
      Depth := Z;
      Sprite := Spr;
      Attr := A;
      Inc(DrawQueueLen);
    end;
end;

{ Draws the hero's elliptical shadow on the floor: seven lines of 6, 10, 12, 12, 12, 10 and 6 bytes (up to 48 pixels)
  at a fixed spot (line 164) that does not follow JumpY, so the sprite leaves its shadow when jumping. Colour 3 is
  ORed into the existing pixels through the VGA data-rotate function (read-modify-write of every byte), which moves
  each floor colour to the darker one of its group of four; six single bytes with their own plane masks round the
  corners. }
procedure DrawShadow; assembler;
asm
  push ds
  push ds
  mov ds, word ptr SegA000
  pop es
  mov di, word ptr es:VisPageOfs
  add di, 35F5h
  mov dx, 3CEh
  mov ax, 803h
  out dx, ax
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov al, 3
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 4Ch
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 49h
  mov al, 3
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 48h
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 48h
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 49h
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  add di, 4Ch
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov ah, byte ptr [di]
  mov byte ptr [di], al
  inc di
  mov bl, 3
  mov al, 0Ch
  inc dx
  out dx, al
  mov di, 35F4h
  add di, word ptr es:VisPageOfs
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov al, 3
  out dx, al
  add di, 7
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov al, 8
  out dx, al
  add di, 0F2h
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov al, 1
  out dx, al
  add di, 0Dh
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov al, 0Eh
  out dx, al
  add di, 0F2h
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov al, 7
  out dx, al
  add di, 7
  mov ah, byte ptr [di]
  mov byte ptr [di], bl
  mov dx, 3CEh
  mov ax, 3
  out dx, ax
  pop ds
end;

{ Projects the map position (X, Y) (texels) through the camera (CamX/CamY, CamAngle) and queues sprite Frame with
  stack count Attr when it lands on the screen; result 1 when queued, then ProjX/ProjY/ProjDepth hold its screen
  position and depth. Steps: position relative to the camera in quarter texels (a wrapped map edge is not handled: such
  a cell is simply too far away), rotation by CamAngle with sin and cos divided by (DivBase - FloorDiv), depth Z and
  lateral offset in 1/64 units, then the two perspective divisions of the constants above. While it runs ProjY and ProjX
  also serve as scratch for the relative X and Y. }
function ProjectSprite(X, Y: Integer; Frame, Attr: Word): Integer;
var
  Unused4: array[0..4] of Integer;
  RelY, RelX: Integer;
  Unused12: Integer;
  SX, SY, Z: Integer;
  ZLong, LatLong: Longint; { 32-bit depth and lateral offset before they are narrowed to Z and SX }
  Unused24: array[0..3] of Integer;
  CA, CB: Integer;
  Unused2E: Integer;
begin
  asm
    db 66h; mov ax, word ptr CamX
    db 66h; shr ax, 9
    mov bx, X
    add bx, 10h
    shl bx, 2
    sub bx, ax
    cmp bx, CullRange
    jge @Off
    cmp bx, -CullRange
    jle @Off
    mov RelX, bx
    mov ProjY, bx
    db 66h; mov ax, word ptr CamY
    db 66h; shr ax, 9
    mov bx, Y
    add bx, 10h
    shl bx, 2
    sub bx, ax
    cmp bx, CullRange
    jge @Off
    cmp bx, -CullRange
    jle @Off
    mov RelY, bx
    mov ProjX, bx
    jmp @Done
  @Off:
    mov ax, OffScreen
    mov RelX, ax
    mov RelY, ax
  @Done:
  end;
  if (RelX = OffScreen) and (RelY = OffScreen) then
  begin
    ProjectSprite := 0;
    Exit;
  end;
  asm
    mov cx, DivBase
    sub cx, FloorDiv
    mov bx, CamAngle
    shl bx, 2
    mov ax, word ptr SinTab[bx]
    cwd
    idiv cx
    mov CA, ax
    mov bx, CamAngle
    add bx, 80h
    and bx, 1FFh
    shl bx, 2
    mov ax, word ptr SinTab[bx]
    cwd
    idiv cx
    mov CB, ax
  end;
  ZLong := (RelX * CA - RelY * CB) div RotShift;
  if (ZLong <= -NearZ) or (ZLong > CullRange) then
  begin
    ProjectSprite := 0;
    Exit;
  end;
  Z := ZLong;
  SY := ProjFocal div (Z + NearZ) + HorizonY;
  LatLong := (RelY * CA + RelX * CB) div RotShift;
  LatLong := LatLong * LateralScale div (Z div 4 + 20) + ScreenMidX;
  SX := LatLong;
  if (SY > 0) and (SY < 210) and (SX > -8) and (SX < 320) then
  begin
    ProjY := SY;
    ProjX := SX;
    ProjDepth := Z + DepthBias;
    QueueDraw(SX, SY, ProjDepth, Frame, Attr);
    ProjectSprite := 1;
  end
  else
    ProjectSprite := 0;
end;

{ Sorts the draw list by depth (far first, bubble sort) and draws it. Map objects: the compiled frame First + 31 - Scale,
  Scale = ((GroundDiv - FloorDiv) div 2 + Depth) div 16 clamped to 0..31 (nearer and lower camera = larger), drawn Attr + 1
  times, each copy one frame height higher; lines at or above 60 are skipped. The topmost line reached goes to
  SpriteTop for the next DrawSky. Attr = $FF (the hero): the unscaled planar sprite. The object test indexes FrameInfo
  by the first compiled frame instead of by the sprite number FrameInfo is filled with: that happens to give 1 for
  sprite 46 and 3 (a font entry) for 47, while 48, 49 and 50 land beyond the 91 entries the stage fills (the $30
  clause rescues 48; 49 and 50 read whatever the main game left in FrameInfo[142] and [174]). }
procedure DrawSprites;
var
  Y, X, H: Integer;
  Unused8: Integer;
  FrameNo: Word;
  Ofs: Word;
  First: Word;
  I: Word;
  Unused12: Integer;
  J: Word;
  Scale: Integer;
  N: Integer;
  P: Pointer;
  Unused20: array[0..3] of Integer;
begin
  N := DrawQueueLen - 1;
  if N > 0 then
  asm
    mov dx, 1
  @Outer:
    mov di, N
    mov si, di
    shl si, 3
  @Inner:
    mov ax, word ptr DrawList[si + 6]
    cmp ax, word ptr DrawList[si - 2]
    jbe @Next
    db 66h; mov ax, word ptr DrawList[si - 8]
    db 66h; mov bx, word ptr DrawList[si]
    db 66h; mov word ptr DrawList[si - 8], bx
    db 66h; mov word ptr DrawList[si], ax
    db 66h; mov ax, word ptr DrawList[si - 4]
    db 66h; mov bx, word ptr DrawList[si + 4]
    db 66h; mov word ptr DrawList[si - 4], bx
    db 66h; mov word ptr DrawList[si + 4], ax
  @Next:
    sub si, 8
    dec di
    cmp di, dx
    jge @Inner
    inc dx
    cmp dx, N
    jle @Outer
  end;
  for I := 0 to N do
    with DrawList[I] do
    begin
      First := Tabs.FirstFrame[Sprite];
      if (Sprite = $30) or (FrameInfo[First] <= 3) then
      begin
        if Depth < DepthBias then
          Scale := 0
        else
        begin
          Scale := ((GroundDiv - FloorDiv) div 2 + Depth) div 16;
          if Scale < 0 then
            Scale := 0
          else if Scale > ScaleSteps - 1 then
            Scale := ScaleSteps - 1;
        end;
        FrameNo := First + (ScaleSteps - 1) - Scale;
        if FrameW[FrameNo] + PosX > 336 then Continue;
        P := FramePtr[FrameNo];
        Y := PosY;
        X := PosX;
        H := FrameH[FrameNo];
        if P <> nil then
          for J := 0 to Attr do
          asm
            mov si, Y
            mov ax, si
            cmp ax, 60
            jle @Skip
            mov dx, ax
            shl dx, 2
            shl ax, 4
            shl si, 6
            add si, dx
            add si, ax
            mov ax, X
            sar ax, 2
            add si, ax
            add si, VisPageOfs
            mov dx, 3C4h
            mov al, 2
            out dx, al
            inc dx
            mov bx, X
            and bx, 3
            mov al, byte ptr cs:[bx + offset PlaneMasks]
            out dx, al
            push ds
            mov bx, SegA000
            mov ds, bx
            call P
            pop ds
            mov ax, H
            sub Y, ax
          @Skip:
          end;
        if SpriteTop[FrameParity] > Y then SpriteTop[FrameParity] := Y;
      end
      else if Attr = $FF then
      begin
        Ofs := VisPageOfs + PosX + Mul84[PosY];
        P := FramePtr[First];
        if P <> nil then
        asm
          mov dx, 3CEh
          mov ax, 4105h
          out dx, ax
          mov di, Ofs
          push ds
          mov ax, SegA000
          mov es, ax
          mov ds, ax
          mov cx, 53h
          mov dx, 3C5h
          mov ax, 1
          call P
          pop ds
          mov dx, 3CEh
          mov ax, 4005h
          out dx, ax
        end;
      end;
    end;
end;

{ One frame of the bonus stage. Collects the non-empty event map cells of the 8 x 8 window starting at the camera tile
  (from 4 tiles before to 3 tiles after the hero's cell), projects each visible one and, when its projected spot lies in
  the touch box, applies its Kind (see BonusEvent); the cell is cleared except for bumpers. The animation frame belongs to
  the event number: it advances by FrameParity once for every cell of that event in the window (so faster when several are
  in view). Then it picks the hero sprite by a priority chain (opening/finishing spin, dash, jump phases, braking, run
  cycle, idle animation, turning, standing, then the bump sequence), queues the hero at depth 90, draws shadow and
  sprites, and starts the white fade when the gem goal is met. }
procedure UpdateBonus;
var
  Unused2: array[0..4] of Integer;
  R: Integer;
  Unused0E: array[0..2] of Integer;
  MapX, MapY: Integer;
  Unused18: array[0..1] of Integer;
  N: Integer;
  Unused1E: array[0..2] of Integer;
begin
  DrawQueueLen := 0;
  MapX := (CamTileX - 4) and $FF;
  MapY := (CamTileY - 4) and $FF;
  asm
    mov ax, ds
    mov es, ax
    push ds
    mov si, MapY
    shl si, 8
    mov ax, MapX
    add si, ax
    add si, 404h
    xor bx, bx
    mov ax, EventSeg
    mov ds, ax
    xor ch, ch
    mov di, 8
  @Row:
    mov dx, 8
  @Col:
    mov cl, [si]
    and cl, cl
    je @Empty
    mov word ptr es:Hits[bx], cx
    add bx, 2
    mov ax, 8
    sub ax, dx
    add ax, MapX
    xor ah, ah
    shl ax, 5
    mov word ptr es:Hits[bx], ax
    add bx, 2
    mov ax, 8
    sub ax, di
    add ax, MapY
    xor ah, ah
    shl ax, 5
    mov word ptr es:Hits[bx], ax
    add bx, 2
    mov word ptr es:Hits[bx], si
    add bx, 2
  @Empty:
    inc si
    dec dx
    jne @Col
    add si, 0F8h
    dec di
    jne @Row
    shr bx, 3
    dec bx
    pop ds
    mov N, bx
  end;
  if N >= 0 then
    for HitIdx := 0 to N do
      with Events[Hits[HitIdx].Ev] do
        if Level <= DifficultyLevel then
        begin
          Inc(Frame, FrameParity);
          if AnimDefs^[Anim].Count <= Frame then Frame := 0;
          R := ProjectSprite(Hits[HitIdx].X, Hits[HitIdx].Y, AnimDefs^[Anim].Frames[Frame], Size);
          if (R = 1) and (ProjDepth < TouchMaxDepth) and ((FloorDiv > NearGroundDiv) or (Size > 1)) and
            (ProjX > TouchMinX) and (ProjX < TouchMaxX) and (ProjY > TouchMinY) and (ProjY < TouchMaxY) then
          begin
            if Kind <> EvBounceBack then Mem[EventSeg:Hits[HitIdx].Ofs] := 0;
            if Kind > 0 then
            begin
              if SpeakerOnly then
                PlaySfx(Sound + 32)
              else
                PlaySfx(Sound);
              case Kind of
                EvTime:
                  begin
                    Inc(TimeLeft, 60);
                    if TimeLeft > 599 then TimeLeft := 599;
                  end;
                EvGem: Inc(BonusGems);
                EvExit:
                  begin
                    LevelEndTimer := 1;
                    LevelResult := BonusExit;
                    FillBytes(FadePal, $300, 0);
                    StartFade(@FadePal, @CurPal, $3F);
                  end;
                EvBounceBack:
                  if ForwardSpeed >= 0 then
                  begin
                    ForwardSpeed := -5 - ForwardSpeed;
                    if ForwardSpeed < -30 then ForwardSpeed := -30;
                  end
                  else
                  begin
                    ForwardSpeed := 5 - ForwardSpeed;
                    if ForwardSpeed > 30 then ForwardSpeed := 30;
                  end;
              end;
            end;
          end;
        end;
  if IntroSpin > 0 then
    HeroAnim := HeroAnimByAngle[((640 - CamAngle) and $1FF) div 64]
  else if LevelEndTimer > 0 then
    HeroAnim := HeroAnimByAngle[((512 - CamAngle) and $1FF) div 64]
  else if DashTimer > 0 then
  begin
    if GameTick and 3 = 0 then Inc(RunFrame);
    if RunFrame > 3 then RunFrame := 0;
    HeroAnim := RunFrame + 34;
  end
  else if FloorDiv < 600 then
  begin
    if JumpVel < -3 then
      HeroAnim := 10
    else if JumpVel < 0 then
      HeroAnim := 11
    else if JumpVel < 2 then
      HeroAnim := 12
    else if JumpVel < 4 then
      HeroAnim := 13
    else
      HeroAnim := 19;
  end
  else if ForwardSpeed <> 0 then
  begin
    if ForwardSpeed > 64 then
      ForwardSpeed := 64
    else if ForwardSpeed < -64 then
      ForwardSpeed := -64;
    if Braking then
      case ForwardSpeed of
        10..65: HeroAnim := 15;
        9, 6, 3, 0: HeroAnim := 18;
        8, 5, 2: HeroAnim := 16;
      else
        HeroAnim := 17;
      end
    else
    begin
      if ForwardSpeed < 0 then
      begin
        if ForwardSpeed <= -12 then
        begin
          if GameTick and 1 = 0 then Dec(RunFrame);
        end
        else if ForwardSpeed < -7 then
        begin
          if GameTick mod 3 = 0 then Dec(RunFrame);
        end
        else if ForwardSpeed < 0 then
          if GameTick mod 6 = 0 then Dec(RunFrame);
        if RunFrame < 0 then RunFrame := 9;
      end
      else
      begin
        if ForwardSpeed >= 10 then
        begin
          if GameTick mod 3 = 0 then Inc(RunFrame);
        end
        else if ForwardSpeed > 5 then
        begin
          if GameTick mod 6 = 0 then Inc(RunFrame);
        end
        else if ForwardSpeed > 0 then
          if GameTick and 15 = 0 then Inc(RunFrame);
      end;
      if RunFrame >= 10 then RunFrame := 0;
      HeroAnim := RunFrame;
    end;
  end
  else if IdleTicks > 200 then
  begin
    if IdleTicks = 201 then
    begin
      IdlePhase := GameTick mod 6;
      IdleStep := 0;
    end
    else if GameTick mod 6 = IdlePhase then
      Inc(IdleStep);
    IdleTicks := 400;
    case IdleStep of
      0: HeroAnim := 29;
      1, 5, 9: HeroAnim := 30;
      2, 6, 10: HeroAnim := 31;
      3, 7, 11: HeroAnim := 32;
      4, 8, 12: HeroAnim := 33;
      13: HeroAnim := 29;
    else
      IdleTicks := 0;
    end;
  end
  else if TurnSpeed < -3 then
    HeroAnim := 28
  else if TurnSpeed > 3 then
    HeroAnim := 21
  else
    HeroAnim := 19;
  if BumpAnim > 0 then
  begin
    if GameTick and 3 = BumpPhase then Inc(BumpAnim);
    case BumpAnim of
      0..2: HeroAnim := 38;
      3: HeroAnim := 39;
      4: HeroAnim := 40;
      5: HeroAnim := 41;
      6: HeroAnim := 42;
      7: HeroAnim := 43;
      8: HeroAnim := 44;
      9..20:
        begin
          ForwardSpeed := 0;
          HeroAnim := 45;
        end;
    else
      BumpAnim := 0;
    end;
  end;
  QueueDraw(31, JumpY + 94, 90, HeroAnim, $FF);
  SpriteTop[FrameParity] := JumpY + 94;
  DrawShadow;
  DrawSprites;
  if (LevelEndTimer = 0) and (BonusGems >= GemGoal) then
  begin
    LevelResult := BonusWon;
    LevelEndTimer := 1;
    asm
      les di, FadePalPtr
      mov cx, 180h
      cld
      mov ax, 3F3Fh
      rep stosw
    end;
    StartFade(@FadePal, @CurPal, $3F);
  end;
end;

{ Draws the floor, FloorRows lines from the bottom line of the screen upward. Line r looks at texel distance
  d = RowDistance[r]; SinA = sin(CamAngle) / FloorDiv and CosA likewise (15-bit sine, so the per-texel steps are
  fractions of 1/2). The 80 samples of the line start at
      org + d * SinA * (r - 30) * (1, 0) + d * CosA * (30 - r) * (0, 1)  -  40 steps of  d * (CosA, SinA)
  with org = (FloorOrgX, FloorOrgY): forward is (SinA, -CosA) and the line is perpendicular to it, centred 40 samples
  in; line 30 (PlayerRow) is where the hero's ground point is. Coordinates are 16.16 texels and only the integer byte
  (bits 16..23) addresses the 256 x 256 texture at FloorTexSeg (wrapping, row = high byte). This version writes each
  sample to all four planes: 80 samples of 4 pixels. }
procedure DrawFloor; assembler;
var
  Unused2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  Unused14: Word;
  SampleStepU: Word;
asm
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  { SinA, CosA: sin and cos of the camera angle (512 steps = every second SinTab entry, +$80 is a quarter turn),
    divided by FloorDiv }
  mov bx, CamAngle
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov SinA, ax
  mov bx, CamAngle
  add bx, 80h
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov CosA, ax
  { StepU, StepV: the line step (SinA, -CosA) times PlayerRow, so that line 30 passes through the hero's ground
    point; each line adds one SinA / CosA }
  mov bx, -PlayerRow
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, FloorBottomOfs
  add di, VisPageOfs
  { DI = video offset of the bottom floor line; RowIdx indexes RowDistance (words) }
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, FloorRows
  { one floor line per iteration: d = RowDistance[line]; V, U = texel at the line's centre }
@Row:
  mov bx, RowIdx
  mov ax, word ptr RowDistance[bx]
  mov bx, ax
  imul StepV
  add ax, word ptr FloorOrgY
  adc dx, word ptr FloorOrgY+2
  mov byte ptr V+1, dl
  mov byte ptr V, ah
  mov ax, bx
  imul StepU
  add ax, word ptr FloorOrgX
  adc dx, word ptr FloorOrgX+2
  mov byte ptr U+1, dl
  mov byte ptr U, ah
  mov ax, bx
  imul CosA
  mov ch, dl
  mov cl, ah
  mov SampleStepU, cx
  mov ax, bx
  imul SinA
  mov dh, dl
  mov dl, ah
  mov si, dx
  mov ax, dx
  mov bx, dx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov bx, cx
  mov cx, V
  sub cx, ax
  mov ax, bx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov dx, U
  sub dx, ax
  { CX = V, DX = U at the first sample: the centre minus 40 samples (x40 = x32 + x8);
    SI = V step per sample, SampleStepU = U step }
  push ds
  mov ds, FloorTexSeg
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store (STOSW to all four planes) }
  push bp
  mov bp, SampleStepU
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  stosw
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  stosw
  pop bp
  { next line: one more SinA / CosA on the line origin }
  pop ds
  mov ax, SinA
  add StepU, ax
  mov ax, CosA
  sub StepV, ax
  add RowIdx, 2
  sub di, 0A4h
  dec Rows
  je @Done
  jmp @Row
@Done:
end;

{ DrawFloor at half horizontal resolution (the start-up choice on a 486 or better; a 386, Test8086 = 2, starts with
  DrawFloor): planes 0+1 take one sample per 2 pixels, then planes 2+3 are written with the sample positions shifted
  by half a step: 160 samples per line. }
procedure DrawFloorHalf; assembler;
var
  Unused2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  Unused14: Word;
  SampleStepU: Word;
  Step2: Word;
  SaveU, SaveV: Word;
  SaveStep: Word;
asm
  { SinA, CosA: sin and cos of the camera angle (512 steps = every second SinTab entry, +$80 is a quarter turn),
    divided by FloorDiv }
  mov bx, CamAngle
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov SinA, ax
  mov bx, CamAngle
  add bx, 80h
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov CosA, ax
  { StepU, StepV: the line step (SinA, -CosA) times PlayerRow, so that line 30 passes through the hero's ground
    point; each line adds one SinA / CosA }
  mov bx, -PlayerRow
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, FloorBottomOfs
  add di, VisPageOfs
  { DI = video offset of the bottom floor line; RowIdx indexes RowDistance (words) }
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, FloorRows
  { one floor line per iteration: d = RowDistance[line]; V, U = texel at the line's centre }
@Row:
  mov bx, RowIdx
  mov ax, word ptr RowDistance[bx]
  mov bx, ax
  imul StepV
  add ax, word ptr FloorOrgY
  adc dx, word ptr FloorOrgY+2
  mov byte ptr V+1, dl
  mov byte ptr V, ah
  mov ax, bx
  imul StepU
  add ax, word ptr FloorOrgX
  adc dx, word ptr FloorOrgX+2
  mov byte ptr U+1, dl
  mov byte ptr U, ah
  mov ax, bx
  imul CosA
  mov ch, dl
  mov cl, ah
  mov SampleStepU, cx
  mov ax, bx
  imul SinA
  mov dh, dl
  mov dl, ah
  mov si, dx
  mov ax, dx
  mov bx, dx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov bx, cx
  mov cx, V
  sub cx, ax
  mov ax, bx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov dx, U
  sub dx, ax
  { CX = V, DX = U at the first sample: the centre minus 40 samples (x40 = x32 + x8);
    SI = V step per sample, SampleStepU = U step }
  mov SaveV, cx
  mov SaveU, dx
  mov SaveStep, si
  { pass 1: planes 0+1 (map mask 3), samples at the line positions }
  mov dx, 3C4h
  mov ax, 302h
  out dx, ax
  mov dx, SaveU
  push ds
  mov ds, FloorTexSeg
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store }
  push bp
  mov bp, SampleStepU
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { pass 2: planes 2+3 (map mask 0Ch), positions shifted by half a sample step }
  mov dx, 3C4h
  mov ax, 0C02h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, SampleStepU
  mov Step2, si
  mov si, SaveStep
  sar SaveStep, 1
  sar SampleStepU, 1
  add cx, SaveStep
  add dx, SampleStepU
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store; same 440 lines as pass 1 }
  push bp
  mov bp, Step2
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { next line: one more SinA / CosA on the line origin }
  pop ds
  mov ax, SinA
  add StepU, ax
  mov ax, CosA
  sub StepV, ax
  add RowIdx, 2
  sub di, 54h
  dec Rows
  je @Done
  jmp @Row
@Done:
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
end;

{ DrawFloor at full resolution, one plane per pass (4 passes, each shifted by a quarter step): 320 samples per line. }
procedure DrawFloorFull; assembler;
var
  Unused2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  Unused14: Word;
  SampleStepU: Word;
  Step2: Word;
  SaveU, SaveV: Word;
  SaveStep: Word;
asm
  { SinA, CosA: sin and cos of the camera angle (512 steps = every second SinTab entry, +$80 is a quarter turn),
    divided by FloorDiv }
  mov bx, CamAngle
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov SinA, ax
  mov bx, CamAngle
  add bx, 80h
  and bx, 1FFh
  shl bx, 2
  mov ax, word ptr SinTab[bx]
  cwd
  idiv FloorDiv
  mov CosA, ax
  { StepU, StepV: the line step (SinA, -CosA) times PlayerRow, so that line 30 passes through the hero's ground
    point; each line adds one SinA / CosA }
  mov bx, -PlayerRow
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, FloorBottomOfs
  add di, VisPageOfs
  { DI = video offset of the bottom floor line; RowIdx indexes RowDistance (words) }
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, FloorRows
  { one floor line per iteration: d = RowDistance[line]; V, U = texel at the line's centre }
@Row:
  mov bx, RowIdx
  mov ax, word ptr RowDistance[bx]
  mov bx, ax
  imul StepV
  add ax, word ptr FloorOrgY
  adc dx, word ptr FloorOrgY+2
  mov byte ptr V+1, dl
  mov byte ptr V, ah
  mov ax, bx
  imul StepU
  add ax, word ptr FloorOrgX
  adc dx, word ptr FloorOrgX+2
  mov byte ptr U+1, dl
  mov byte ptr U, ah
  mov ax, bx
  imul CosA
  mov ch, dl
  mov cl, ah
  mov SampleStepU, cx
  mov ax, bx
  imul SinA
  mov dh, dl
  mov dl, ah
  mov si, dx
  mov ax, dx
  mov bx, dx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov bx, cx
  mov cx, V
  sub cx, ax
  mov ax, bx
  shl bx, 5
  shl ax, 3
  add ax, bx
  mov dx, U
  sub dx, ax
  { CX = V, DX = U at the first sample: the centre minus 40 samples (x40 = x32 + x8);
    SI = V step per sample, SampleStepU = U step }
  mov SaveV, cx
  mov SaveU, dx
  mov SaveStep, si
  { pass 1: plane 0 (map mask 1), samples at the line positions }
  mov dx, 3C4h
  mov ax, 102h
  out dx, ax
  mov dx, SaveU
  push ds
  mov ds, FloorTexSeg
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store }
  push bp
  mov bp, SampleStepU
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { pass 2: plane 1 (map mask 2), shifted by a quarter of a sample step }
  mov dx, 3C4h
  mov ax, 202h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, SampleStepU
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  mov ax, SampleStepU
  sar ax, 2
  add dx, ax
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store; same 440 lines as the other passes }
  push bp
  mov bp, Step2
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { pass 3: plane 2 (map mask 4), shifted by two quarters }
  mov dx, 3C4h
  mov ax, 402h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, SampleStepU
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  add cx, ax
  mov ax, SampleStepU
  sar ax, 2
  add dx, ax
  add dx, ax
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store; same 440 lines as the other passes }
  push bp
  mov bp, Step2
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { pass 4: plane 3 (map mask 8), shifted by three quarters }
  mov dx, 3C4h
  mov ax, 802h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, SampleStepU
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  add cx, ax
  add cx, ax
  mov ax, SampleStepU
  sar ax, 2
  add dx, ax
  add dx, ax
  add dx, ax
  { 80 samples, unrolled 40 times: texel (CH = V row, DH = U column), CX += SI, DX += BP, two samples per
    word store; same 440 lines as the other passes }
  push bp
  mov bp, Step2
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 6], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 8], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 0Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 10h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 12h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 14h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 16h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 18h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 1Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 20h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 22h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 24h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 26h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 28h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 2Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 30h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 32h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 34h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 36h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 38h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 3Eh], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 40h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 42h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 44h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 46h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 48h], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ah], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Ch], ax
  mov bh, ch
  mov bl, dh
  add cx, si
  add dx, bp
  mov al, byte ptr [bx]
  mov bh, ch
  mov bl, dh
  mov ah, byte ptr [bx]
  mov word ptr es:[di + 4Eh], ax
  pop bp
  { next line: one more SinA / CosA on the line origin }
  pop ds
  mov ax, SinA
  add StepU, ax
  mov ax, CosA
  sub StepV, ax
  add RowIdx, 2
  sub di, 54h
  dec Rows
  je @Done
  jmp @Row
@Done:
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
end;

{ Sky colour per screen line above the horizon (four pixels per dword, code-resident table read by DrawSky): lines 0..52 use
  colour 0, line 52 + k (k = 1..43) the colour $7F + k, so $80 at line 53 rising by one per line to $AA at line 95; the
  entries after line 95 are never read. The colours $80..$AA are a gradient of the tile set's palette (CDBONUS1: (1, 0, 0) at
  $80 to (55, 42, 53) at $AA, 6-bit values). }
procedure SkyRows; assembler;
asm
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 0, 0, 0
  dd 0, 0, 0, 0, 0, 80808080h, 81818181h, 82828282h
  dd 83838383h, 84848484h, 85858585h, 86868686h, 87878787h, 88888888h, 89898989h, 8A8A8A8Ah
  dd 8B8B8B8Bh, 8C8C8C8Ch, 8D8D8D8Dh, 8E8E8E8Eh, 8F8F8F8Fh, 90909090h, 91919191h, 92929292h
  dd 93939393h, 94949494h, 95959595h, 96969696h, 97979797h, 98989898h, 99999999h, 9A9A9A9Ah
  dd 9B9B9B9Bh, 9C9C9C9Ch, 9D9D9D9Dh, 9E9E9E9Eh, 9F9F9F9Fh, 0A0A0A0A0h, 0A1A1A1A1h, 0A2A2A2A2h
  dd 0A3A3A3A3h, 0A4A4A4A4h, 0A5A5A5A5h, 0A6A6A6A6h, 0A7A7A7A7h, 0A8A8A8A8h, 0A9A9A9A9h, 0AAAAAAAAh
  dd 0ABABABABh, 0ACACACACh, 0ADADADADh, 0AEAEAEAEh, 0AFAFAFAFh, 0, 0, 0
  dd 0, 0
end;

{ Redraws the sky from line FromLine (clamped to 80) down to line 95 with the per-line colours of SkyRows, which also wipes
  sprites that reached above the floor, then the 20-line horizon strip below it (lines 96..115; the panorama copy at
  video offset $8880, or $98C0 for odd CamAngle, advanced by CamAngle div 2 bytes: one heading unit is 2 pixels and the
  strip repeats every 256 units, twice per turn). The floor takes lines 116..199. }
procedure DrawSky(FromLine: Integer); assembler;
asm
  push ds
  mov ax, 0F02h
  mov dx, 3C4h
  out dx, ax
  { SI = panorama source: page at $8880, the second copy ($98C0) for odd CamAngle, plus CamAngle div 2 modulo 128 }
  mov si, 8880h
  mov ax, CamAngle
  shr ax, 1
  jae @Even
  add si, 1040h
@Even:
  and ax, 7Fh
  add si, ax
  cmp FromLine, SkyTopMax
  jle @Clip
  mov FromLine, SkyTopMax
@Clip:
  { DI = start of line FromLine (84 bytes per line); BX indexes SkyRows (4 bytes per line), DX counts lines }
  mov di, VisPageOfs
  mov ax, FromLine
  mov bx, 54h
  mul bx
  add di, ax
  mov bx, FromLine
  shl bx, 2
  mov dx, SkyLines
  sub dx, FromLine
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  cld
@Sky:  { the line's colour dword, 21 times = the 84 bytes of the row }
  db 66h; mov ax, word ptr cs:[bx + offset SkyRows]
  add bx, 4
  mov cx, 15h
  db 66h; rep stosw
  dec dx
  jne @Sky
  { write mode 1 (latch copy): the strip is copied from the panorama page without touching the planes }
  mov dx, 3CEh
  mov ax, 4105h
  out dx, ax
  mov dx, 4
  mov ax, 50h
  mov bx, 80h
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  add di, dx
  add si, bx
  mov cx, ax
  rep movsb
  { back to write mode 0 }
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
end;

{ Keeps the 256 x 256 texel floor window at FloorTexSeg in step with the camera. The window is a torus indexed by
  absolute texel position modulo 256 (one texel = 1/2048 of a CamX unit, CamX shr 11); TexX/TexY are its origin. Each
  texel column or row that scrolled in (the player moves at most a few texels per frame) is rebuilt from the tile map
  (MapSeg, 8 x 8 window of tiles) and the tiles (TileSeg).
  Original bugs: when the camera crosses the seam of the 8192-texel torus the comparison picks the wrong branch and
  rebuilds about 8191 columns (a visible freeze); the left and up loops rebuild the old origin column or row, one step
  late, instead of the one entering. }
procedure UpdateFloorTexture;
var
  CX, CY: Word;
  X, Y: Word;
  I: Word;
  Unused0C, Unused0E: Word;
  T: Word;
  C: Byte;
begin
  CX := (CamX shr 11) and $1FFF;
  CY := (CamY shr 11) and $1FFF;
  X := CX;
  Y := CY;
  { camera moved left (X < TexX): rebuild the texture column that enters at the left, one column per repeat, until the
    window origin TexX has caught up. T = offset of the map cell's 32 x 32 tile bitmap (the map has one byte per tile,
    256 per row), C = the texel }
  if X < TexX then
    repeat
      for I := Y to Y + 255 do
      begin
        T := Mem[MapSeg:TexX shr 5 + ((I and $1FFF) shr 5) shl 8] shl 10;
        C := Mem[TileSeg:(TexX and $1F) + T + (I and $1F) shl 5];
        Mem[FloorTexSeg:(TexX and $FF) + (I and $1FFF) shl 8] := C;
      end;
      Dec(TexX);
      asm and TexX, 1FFFh end;
    until X = TexX
  { camera moved right: the column entering at the right edge (TexX + 255) }
  else if X > TexX then
    repeat
      for I := Y to Y + 255 do
      begin
        T := Mem[MapSeg:(TexX + 255) shr 5 + ((I and $1FFF) shr 5) shl 8] shl 10;
        C := Mem[TileSeg:((TexX + 255) and $1F) + T + (I and $1F) shl 5];
        Mem[FloorTexSeg:((TexX + 255) and $FF) + I shl 8] := C;
      end;
      Inc(TexX);
      asm and TexX, 1FFFh end;
    until X = TexX;
  { the same for rows: window origin TexY, rows entering at the top }
  X := CX;
  Y := CY;
  if Y < TexY then
    repeat
      for I := X to X + 255 do
      begin
        T := Mem[MapSeg:(I and $1FFF) shr 5 + (TexY shr 5) shl 8] shl 10;
        C := Mem[TileSeg:(I and $1F) + T + (TexY and $1F) shl 5];
        Mem[FloorTexSeg:(I and $FF) + TexY shl 8] := C;
      end;
      Dec(TexY);
      asm and TexY, 1FFFh end;
    until Y = TexY
  { rows entering at the bottom edge (TexY + 255) }
  else if Y > TexY then
    repeat
      for I := X to X + 255 do
      begin
        T := Mem[MapSeg:(I and $1FFF) shr 5 + ((TexY + 255) shr 5) shl 8] shl 10;
        C := Mem[TileSeg:(I and $1F) + T + ((TexY + 255) and $1F) shl 5];
        Mem[FloorTexSeg:(I and $FF) + (TexY + 255) shl 8] := C;
      end;
      Inc(TexY);
      asm and TexY, 1FFFh end;
    until Y = TexY;
end;

{ Initialises the window origin at the camera, then moves the camera by 256 texels (CamX + $80000) and lets
  UpdateFloorTexture scroll the window to it, which renders all 256 columns; the camera stays at the shifted value, which
  is only reset by the next stage start. }
procedure ResetFloorTexture;
var
  Unused2: Word;
begin
  Unused2 := 0;
  TexX := (CamX shr 11) and $1FFF;
  TexY := (CamY shr 11) and $1FFF;
  Inc(CamX, $80000);
  UpdateFloorTexture;
end;

{ Colour cycling once per frame: the five 16-colour ranges $70, $C0, $D0, $E0 and $F0 of CurPal are rotated and colours
  $C0..$FF and $70..$7F are sent to the DAC (unless a fade is running, which loads the DAC itself). A step of Rotate(Base)
  copies colour k + 1 to colour k for k = 0..14 and then colour 0, which is by now the old colour 1, to colour 15: after the
  first step the original colour 0 of the range is gone and the range is a ring of its colours 1..15 (one place per frame, a
  period of 15 frames) with colour 15 repeated as colour 0. In the shipped tile set CDBONUS1 the ranges $70 and $D0 hold one
  colour, so the visible rings are $C0 (yellow ramp), $E0 (green up and down) and $F0 (red to yellow). }
procedure CyclePalette;
var
  P: Word;
  Unused4: array[0..7] of Byte;

  procedure Rotate(Base: Word); assembler;
  asm
    mov bx, Base
    xor si, si
    mov di, 3
    cld
    mov cx, 10h
  @Next:
    cmp di, 2Dh
    jle @SrcOk
    sub di, di
  @SrcOk:
    cmp si, 2Dh
    jle @DstOk
    sub si, si
  @DstOk:
    mov ax, word ptr CurPal[bx + di]
    mov word ptr CurPal[bx + si], ax
    mov al, byte ptr CurPal[bx + di + 2]
    mov byte ptr CurPal[bx + si + 2], al
    add di, 3
    add si, 3
    loop @Next
  end;

begin
  if ColorAnimOn = 0 then Exit;
  P := Ofs(CurPal[192]);
  Rotate(112 * 3);
  Rotate(192 * 3);
  Rotate(208 * 3);
  Rotate(224 * 3);
  Rotate(240 * 3);
  if not FadeOn then
    asm
      mov si, P
      mov cx, 0C0h
      mov dx, 3C8h
      mov al, 0C0h
      out dx, al
      inc dl
      cld
      cmp ColorAnimSlow, 1
      jne @FastA
  @SlowA:
      lodsb
      out dx, al
      loop @SlowA
      jmp @Second
  @FastA:
      outsb
      loop @FastA
  @Second:
      mov si, P
      sub si, 0F0h
      dec dl
      mov al, 70h
      out dx, al
      inc dl
      mov cx, 30h
      cmp ColorAnimSlow, 1
      jne @FastB
  @SlowB:
      lodsb
      out dx, al
      loop @SlowB
      jmp @Done
  @FastB:
      outsb
      loop @FastB
    @Done:
    end;
end;

{ Sets the CRTC line compare to 399 during vertical retrace. With SetModeX timing the display ends after 398 lines
  (display end $18D), so the compare is never reached: the split is off and all 199 doubled rows show. }
procedure SetSplitLine; assembler;
asm
  mov bx, 18Fh
  mov dx, 3DAh
@InRetrace:
  in al, dx
  test al, 8
  jne @InRetrace
@WaitRetrace:
  in al, dx
  test al, 8
  je @WaitRetrace
  cli
  mov dx, 3D4h
  mov ah, bl
  mov al, 18h
  out dx, ax
  mov ah, bh
  and ah, 1
  shl ah, 4
  mov al, 7
  out dx, al
  inc dx
  in al, dx
  and al, 0EFh
  or al, ah
  out dx, al
  dec dx
  mov ah, bh
  and ah, 2
  ror ah, 3
  mov al, 9
  out dx, al
  inc dx
  in al, dx
  and al, 0BFh
  or al, ah
  out dx, al
  sti
end;

{ Switches to the bonus-level video mode: mode X with 84-byte (336-pixel) rows, line compare past the
  last displayed line (SetSplitLine), black border. }
procedure SetBonusMode;
var
  Unused2: Word;
begin
  if UseAltRegs then
    ProgramModeXAlt
  else if UseUnchain then
    SetModeX;
  Mem[Seg0040:$4A] := 42;
  PortW[$3D4] := $2A13;
  SetSplitLine;
  SetBorderColor(0);
end;

{ Warp effect: shifts 8 pairs of screen rows left/right by WarpCounter..1 bytes, then advances WarpCounter. }
procedure WarpRows; assembler;
var
  Unused2: Word;
  Rows: Word;
asm
  mov bx, WarpCounter
  cmp bx, 0
  js @Done
  je @Done
  cmp bx, 28h
  ja @Done
  { GC mode register = $59 (write mode 1: latch copy), all planes; DX = video offset of row 19 of the page (84 bytes
    per row), the first row of the first pair }
  mov dx, 3CEh
  mov ax, 5905h
  out dx, ax
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov dx, 63Ch
  add dx, VisPageOfs
  push ds
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  mov Rows, 8
@Row:  { first row of the pair: copied forward from BX bytes to the right, i.e. shifted left by BX }
  mov cx, 54h
  sub cx, bx
  mov si, dx
  mov di, dx
  add si, bx
  rep movsb
  { second row of the pair: copied backwards, shifted right by BX }
  add dx, 54h
  mov cx, 54h
  sub cx, bx
  add dx, 54h
  mov si, dx
  mov di, dx
  add di, bx
  std
  rep movsb
  cld
  sub dx, 54h
  dec bx
  je @Restore
  add dx, 54h
  dec Rows
  jne @Row
@Restore:  { the shift BX falls by one per pair; the loop ends after 8 pairs or when it reaches 0 }
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
@Done:
  inc WarpCounter
end;

{ Moves the camera (the hero stands 4 tiles ahead of CamX/CamY). The heading changes by TurnSpeed. The step vector is
  (sin, -cos) of CamAngle divided by 128 (a 15-bit sine gives at most 255 units of 1/2048 texel, about 1/8 texel).
  Speed = ForwardSpeed - JumpY div 16 sub-steps are taken, each axis separately so that the player slides along walls; a
  negative Speed walks backward. The floor class under the hero is the colour group (pixel shr 4) of the floor texel at
  the new position, mapped by CellKind: walls (and, while jumping high, class-2 tiles) refuse the step; the first
  non-zero class met during the frame selects the reaction (bump back when faster than BumpSpeed, speed limit on soft
  floor, launch on a pad, turn on a turntable). The position wraps at 24 bits (the 256-tile torus). }
procedure MovePlayer;
var
  StepX, StepY: Integer;
  I: Integer;
  Speed: Integer;
  MoveX, MoveY: Longint;
  PX, PY: Longint;
  TX: Word;
  SubX: Integer;
  TY: Word;
  SubY: Integer;
  Tile: Word;
  Cell: Byte;
  Kind: Byte;
  Hit: Byte;
  Unused26: array[0..2] of Byte;
begin
  Inc(CamAngle, TurnSpeed);
  asm and CamAngle, 1FFh end;
  StepX := SinTab[CamAngle * 2] div 128;
  StepY := (-SinTab[((CamAngle + 128) and $1FF) * 2]) div 128;
  Speed := ForwardSpeed - JumpY div 16;
  if Speed < 0 then
  begin
    StepX := -StepX;
    StepY := -StepY;
    Speed := -Speed;
  end;
  Hit := 0;
  MoveX := 0;
  MoveY := 0;
  PX := (CamX + $40000) and $FFFFFF + StepX;
  PY := (CamY + $40000) and $FFFFFF + StepY;
  TX := PX shr 16;
  SubX := (PX shr 11) and $1F;
  TY := PY shr 16;
  SubY := (PY shr 11) and $1F;
  if Speed > 0 then
  begin
    for I := 0 to Speed - 1 do
    begin
      if StepX <> 0 then
      begin
        Inc(PX, StepX);
        TX := PX shr 16;
        SubX := (PX shr 11) and $1F;
        Tile := Mem[MapSeg:TY shl 8 + TX];
        Cell := Mem[TileSeg:SubY shl 5 + (Tile shl 10 + SubX)];
        Kind := CellKind[Cell shr 4];
        if (Kind = FloorWall) or (FloorDiv < NearGroundDiv) and (Kind = FloorSoft2) then
        begin
          Dec(PX, StepX);
          TX := PX shr 16;
          SubX := (PX shr 11) and $1F;
          StepX := 0;
          if Hit = 0 then Hit := Kind;
        end
        else
        begin
          Inc(MoveX, StepX);
          if Hit = 0 then Hit := Kind;
        end;
      end
      else
      begin
        TX := PX shr 16;
        SubX := (PX shr 11) and $1F;
      end;
      if StepY <> 0 then
      begin
        Inc(PY, StepY);
        TY := PY shr 16;
        SubY := (PY shr 11) and $1F;
        Tile := Mem[MapSeg:TY shl 8 + TX];
        Cell := Mem[TileSeg:SubY shl 5 + (Tile shl 10 + SubX)];
        Kind := CellKind[Cell shr 4];
        if (Kind = FloorWall) or (FloorDiv < NearGroundDiv) and (Kind = FloorSoft2) then
        begin
          Dec(PY, StepY);
          TY := PY shr 16;
          SubY := (PY shr 11) and $1F;
          StepY := 0;
          if Hit = 0 then Hit := Kind;
        end
        else
        begin
          Inc(MoveY, StepY);
          if Hit = 0 then Hit := Kind;
        end;
      end
      else
      begin
        TY := PY shr 16;
        SubY := (PY shr 11) and $1F;
      end;
    end;
  end
  else
  begin
    Tile := Mem[MapSeg:TY shl 8 + TX];
    Cell := Mem[TileSeg:SubY shl 5 + (Tile shl 10 + SubX)];
    Hit := CellKind[Cell shr 4];
  end;
  if Hit <> 0 then
    case Hit of
      FloorWall:
        if (ForwardSpeed > BumpSpeed) and (BumpAnim = 0) then
        begin
          BumpAnim := 1;
          Unread2F4C := $26;
          BumpPhase := GameTick and 3;
          ForwardSpeed := -ForwardSpeed;
          DashTimer := 0;
          Keys[KeyCfg[KeyFire]] := 0;
        end;
      FloorSoft2, FloorSoft3:
        if FloorDiv > NearGroundDiv then
          if DashTimer > 0 then
          begin
            if ForwardSpeed > MaxRunSpeed then ForwardSpeed := MaxRunSpeed;
          end
          else if ForwardSpeed > 5 then
            ForwardSpeed := 5;
      FloorPad:
        if FloorDiv > NearGroundDiv then
        begin
          IdleTicks := 0;
          if FloorDivVel >= 8 then
          begin
            FloorDiv := GroundDiv;
            JumpY := 0;
            FloorDivVel := -8;
            JumpVel := -4;
            JumpPhase := GameTick and 7;
            if SpeakerOnly then
              PlaySfx($21)
            else
              PlaySfx(1);
          end;
        end;
      FloorTurn:
        if FloorDiv > NearGroundDiv then
        begin
          Inc(CamAngle);
          Unread2886 := CamAngle;
          if TurnSpeed < 8 then Inc(TurnSpeed);
        end;
    end;
  CamX := (CamX + MoveX) and $FFFFFF;
  CamY := (CamY + MoveY) and $FFFFFF;
  CamTileX := CamX shr 16;
  CamTileY := CamY shr 16;
end;

{ The bonus stage, run from RunGameSession (after a bonus warp or from the debug start), from the stats screen and as an
  attract demo. Sets up the video mode, drops the main game's sound, loads sprites, map and music, builds the tables
  and the first two pages, shows "GET n GEMS", then loops once per video frame (59.7 Hz, page flip on the vertical
  retrace) until LevelEndTimer passes 60:
    1. input every 4th tick (demo macro byte, joystick) and keys every tick; the opening spin (IntroSpin) and the
       finish (LevelEndTimer > 0) bypass input;
    2. dash and jump counters, FloorDiv / JumpY integration, MovePlayer;
    3. HUD: clock, gem counter (both pages when they change), TIME UP;
    4. UpdateFloorTexture, floor (FloorOrg = camera * 32 + bias), sky, warp wipe, UpdateBonus (events, hero, shadow,
       sprites), demo label, PC speaker, music fade at the end;
    5. page flip, palette cycling, fade step, tick counters.
  The result is left in LevelResult (BonusWon .. BonusQuit). Afterwards the screen fades, the music fades out and
  GameTick is restored. }
procedure BonusLevel;
var
  Unused2: array[0..7] of Byte;   { unused: keeps frame size }
  I: Integer;
  Unused0C: Word;                 { unused: keeps frame size }
  C: Byte;                   { demo macro byte }
  T: Byte;
  Unused16: array[0..7] of Byte;  { unused: keeps frame size }
begin
  SavedFrame := GameTick;
  ScratchSeg := segscr[1];
  FloorTexSeg := segscr[3];
  TileSeg := segscr[5];
  MapSeg := segscr[2];
  EventSeg := segscr[4];
  if SoundReady then
  begin
    FreeSfx;
    FreeSong;
    StopAllVoices;
  end;
  SetBonusMode;
  FillBytes(Sfx[1], 32 * SizeOf(TMasiSample), 0);
  asm
    mov es, SegA000
    xor di, di
    mov cx, 0AD4h
    mov dx, 3C4h
    mov ax, 0F02h
    out dx, ax
    cld
    xor ax, ax
    rep stosw
    mov di, 4440h
    mov cx, 0AD4h
    rep stosw
  end;
  LoadSprites('BONUS.000');
  LoadBonusMap;
  if SoundReady then
  begin
    LoadSong(LevelSongName);
    LoadSfx;
    SavedMusicVolume := MusicVolume;
    SavedSfxVolume := SfxVolume;
    StartSong;
  end
  else
    SongLoaded := False;
  InitTables;
  CamAngle := 0;  { overwritten below by the opening spin }
  SlowMotion := False;
  ForwardSpeed := 0;
  TurnSpeed := 0;
  Unread2888 := 0;
  FloorDiv := GroundDiv;
  Unread289C := $2F06;
  Unread289E := Unread289C;
  { map cell = file cell + 64. The camera starts 11 / 3 tiles before the start cell; ResetFloorTexture moves it on by
    8 tiles and the hero stands 4 tiles ahead of it, so the hero starts in the map cell (StartTileX + 64, StartTileY + 64),
    which is the file cell (StartTileX, StartTileY) itself }
  CamTileX := StartTileX + $40 - 11;
  CamTileY := StartTileY + $40 - 3;
  CamX := Longint(CamTileX) shl 16 - $8000;
  CamY := Longint(CamTileY) shl 16 - $8000;
  ResetFloorTexture;
  FloorDivVel := 20;  { 8 or more: on the ground }
  GameTick := 0;
  JumpY := 0;
  JumpVel := 5;
  DashTimer := 0;
  BumpAnim := 0;
  SubSecond := $45;      { a full second of 70 Hz ticks (TimerInt counts it down) }
  SavedTimeLeft := $C9;  { last time shown in the HUD; anything but the real time makes the first frame redraw it }
  LevelResult := 0;
  LevelEndTimer := 0;
  BonusGems := 0;
  GemsShown := 1;
  Unread0190 := 1;
  Unread0192 := 1;
  FillBytes(DrawQueue, SizeOf(DrawQueue), 0);
  Unread288A := 0;
  IdleTicks := 0;
  CamAngle := $180;
  IntroSpin := $40;  { 64 frames of CamAngle - 4: a half turn that ends at heading $80 }
  asm
    cld
    mov es, SegA000
    xor di, di
    xor ax, ax
    mov cx, 2220h
    rep stosw
    les di, CurPalPtr
    mov cx, 180h
    xor ax, ax
    rep stosw
  end;
  Move(LevelPal, FadePal, SizeOf(PaletteType));
  StartFade(@FadePal, @CurPal, $1F);
  SpriteTop[0] := $2B;
  SpriteTop[1] := $2B;
  GameTick := 1;
  FrameParity := 1;
  TextBuf := Chr(TimeLeft div 60 + 48) + ':' + Chr(TimeLeft mod 60 div 10 + 48) + Chr(TimeLeft mod 10 + 48);
  VisPageOfs := Page2;
  DrawText($E6, 0, TextBuf);
  DrawSky($2B);
  VisPageOfs := 0;
  DrawText($E6, 0, TextBuf);
  DrawSky($2B);
  if MacroNo > 0 then DrawText($82, $B4, 'demo');
  FloorOrgX := CamX * 32 + FloorOrgBias;
  FloorOrgY := CamY * 32 + FloorOrgBias;
  DrawFloorHalf;
  UpdateBonus;
  Inc(GameTick);
  FrameParity := GameTick and 1;
  Str(GemGoal, TextBuf);
  TextBuf := 'GET ' + TextBuf + ' GEMS';
  VisPageOfs := Page2;
  DrawText($50, $14, TextBuf);
  VisPageOfs := 0;
  DrawText($50, $14, TextBuf);
  WarpCounter := -180;  { 180 frames before the opening message is wiped away }
  if SoundReady then
    for I := 0 to VoiceCount - 1 do
      StopVoice(Handles[I]);
  Unread2886 := CamAngle;
  FillBytes(Keys, SizeOf(Keys), 0);
  Unread2F50 := 0;
  TapTimer := 0;
  if Test8086 = 2 then
    DrawMode := 0
  else
    DrawMode := 1;
  repeat
    if IntroSpin > 0 then
    begin
      Dec(IntroSpin);
      Dec(CamAngle, 4);
    end
    else
    begin
      if GameTick and 3 = 0 then
      begin
        if MacroNo > 0 then  { demo playback }
        begin
          C := MacroBuf[MacroPos];
          Inc(MacroPos);
          JoyDirX := C and 3 - 1;
          JoyDirY := C shr 2 and 3 - 1;
          FirePressed := C and $10 = $10;
          JumpPressed := C and $40 = $40;
          if C and $80 = $80 then
          begin
            LevelResult := BonusDemoEnd;
            LevelEndTimer := 1;
            MacroNo := 0;
            FillBytes(FadePal, SizeOf(PaletteType), 0);
            StartFade(@FadePal, @CurPal, $3F);
            LivesLeft := 0;
          end;
        end
        else if JoyOn = True then
        begin
          PollJoystick;
          if ButtonDown($10) then
          begin
            if not Button1 then FirePressed := True;
            Button1 := True;
          end
          else
          begin
            FirePressed := False;
            Button1 := False;
          end;
          if ButtonDown($20) then
          begin
            if not Button2 then JumpPressed := True;
            Button2 := True;
          end
          else
          begin
            Button2 := False;
            JumpPressed := False;
          end;
          if ButtonDown($80) then
          begin
            if not Button4 then
            begin
              FirePressed := True;
              TapTimer := 2;
            end;
            Button4 := True;
          end
          else
            Button4 := False;
          if MacroNo < 0 then  { demo recording }
          begin
            T := JoyDirX + 1;
            C := T;
            T := JoyDirY + 1;
            C := C + T shl 2;
            if FirePressed then C := C + $10;
            if JumpPressed then C := C + $40;
            if (LevelEndTimer > 0) or (MacroPos >= $3FF) then
            begin
              C := C + $80;
              MacroBuf[MacroPos] := C;
              Inc(MacroPos);
              SaveMacro(-MacroNo);
              MacroNo := 0;
            end
            else
            begin
              MacroBuf[MacroPos] := C;
              Inc(MacroPos);
            end;
          end;
        end
        else
          asm
            xor ax, ax
            mov JoyDirX, ax
            mov JoyDirY, ax
            mov FirePressed, al
            mov JumpPressed, al
            mov NextWeaponPressed, al
          end;
      end;
      if LevelEndTimer > 0 then
        asm
          xor ax, ax
          mov JoyDirX, ax
          mov DashTimer, ax
          mov JoyDirY, ax
          mov FirePressed, al
          mov JumpPressed, al
          mov NextWeaponPressed, al
        end
      else
      begin
        Unread2F54 := GameTick shr 1 and 1;
        if (JoyOn = True) and (JoyDirX = 0) then Unread2F50 := 0;
        Braking := False;
        if ((Keys[KeyCfg[KeyLeft]] <> 0) or (JoyDirX = -1)) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          if JoyDirX = -1 then
          begin
            if (TurnSpeed > -4) and (GameTick and 3 = 0) then Dec(TurnSpeed);
          end
          else if TurnSpeed > -5 then
            Dec(TurnSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[KeyRight]] = 0) and (JoyDirX <> 1) and (TurnSpeed < 0) then
          Inc(TurnSpeed);
        if ((Keys[KeyCfg[KeyRight]] <> 0) or (JoyDirX = 1)) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          if JoyDirX = 1 then
          begin
            if (TurnSpeed < 4) and (GameTick and 3 = 0) then Inc(TurnSpeed);
          end
          else if TurnSpeed < 5 then
            Inc(TurnSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[KeyLeft]] = 0) and (JoyDirX <> -1) and (TurnSpeed > 0) then
          Dec(TurnSpeed, FrameParity);
        if (Keys[KeyCfg[KeyFire]] <> 0) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          DashTimer := DashFrames;
          Keys[KeyCfg[KeyFire]] := 0;
        end;
        Inc(TapTimer);
        if TapTimer > 10000 then TapTimer := 1000;
        if ((Keys[KeyCfg[KeyUp]] <> 0) or FirePressed) and (BumpAnim = 0) then
        begin
          case Lo(TapTimer) of  { original bug: only the low byte, so 258..261 etc. also count as a double tap }
            2..5:
              begin
                DashTimer := DashFrames;
                FirePressed := False;
                Keys[KeyCfg[KeyUp]] := 0;
              end;
          end;
          TapTimer := 0;
          IdleTicks := 0;
          if ForwardSpeed < MaxRunSpeed then Inc(ForwardSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[KeyDown]] = 0) and (JoyDirY <> 1) and (DashTimer = 0) and (ForwardSpeed > 0) and
          (GameTick and 3 = 1) then
          Dec(ForwardSpeed);
        if (Keys[KeyCfg[KeyDown]] <> 0) or (JoyDirY = 1) then
        begin
          IdleTicks := 0;
          if ForwardSpeed > -8 then
          begin
            if FloorDiv = GroundDiv then
            begin
              if (ForwardSpeed > 7) and not Braking then
              begin
                if SpeakerOnly then
                  PlaySfx($22)
                else
                  PlaySfx(2);
                ForwardSpeed := 7;
              end;
              if ForwardSpeed > -2 then Braking := True;
              if FirePressed then Braking := False;
            end;
            Dec(ForwardSpeed, FrameParity);
          end;
        end
        else if (Keys[KeyCfg[KeyUp]] = 0) and (ForwardSpeed < 0) then
          Inc(ForwardSpeed, FrameParity);
        if (Keys[KeyCfg[KeyJump]] <> 0) or JumpPressed then
        begin
          IdleTicks := 0;
          if (BumpAnim = 0) and (FloorDivVel >= 8) then
          begin
            FloorDiv := GroundDiv;
            JumpY := 0;
            FloorDivVel := -8;
            JumpVel := -4;
            JumpPhase := GameTick and 7;
            if SpeakerOnly then
              PlaySfx($21)
            else
              PlaySfx(1);
          end;
        end;
        if (Keys[ScanP] <> 0) and (WarpCounter > $26) then  { P: pause }
        begin
          SavedTimeLeft := TimeLeft;
          SavedSubSecond := SubSecond;
          Unread2F5E := GameTick;
          PausePage := FrameParity;
          PauseVel := -13;
          PauseY := $BB;
          if SoundReady then
          begin
            if SongLoaded then StopSound;
            StopAllVoices;
          end;
          repeat
            if PausePage <> 0 then
              VisPageOfs := Page2
            else
              VisPageOfs := 0;
            if DrawMode = 0 then
              DrawFloor
            else if DrawMode = 1 then
              DrawFloorHalf
            else
              DrawFloorFull;
            DrawSky(SpriteTop[PausePage]);
            UpdateBonus;
            DrawText($7C, PauseY, 'PAUSE');
            if PausePage <> 0 then
              SpriteTop[0] := $21
            else
              SpriteTop[1] := $21;
            Inc(PauseY, PauseVel);
            if PausePage = FrameParity then Inc(PauseVel);
            Inc(Unread2F5E);
            asm xor PausePage, 1 end;
            WaitRetrace;
          until PauseVel = 0;
          WaitKey;
          if SoundReady and SongLoaded then StartSong;
          WarpCounter := -1;
          SpriteTop[0] := $21;
          SpriteTop[1] := $21;
          TimeLeft := SavedTimeLeft;
          SubSecond := SavedSubSecond;
        end;
        if Keys[ScanF12] <> 0 then FillBytes(Keys, SizeOf(Keys), 0);  { F12 }
        VolumeKeys;
        if Keys[ScanF1] <> 0 then  { F1: next floor renderer }
        begin
          Inc(DrawMode);
          if DrawMode > 2 then DrawMode := 0;
          Keys[ScanF1] := 0;
        end;
        if Keys[ScanT] <> 0 then  { T: slow motion }
        begin
          Keys[ScanT] := 0;
          SlowMotion := not SlowMotion;
        end;
        if (Keys[ScanEsc] <> 0) and (LevelEndTimer = 0) and (WarpCounter > $26) then  { Esc: QUIT Y/N }
        begin
          Keys[ScanEsc] := 0;
          SavedTimeLeft := TimeLeft;
          SavedSubSecond := SubSecond;
          Unread2F5E := GameTick;
          PausePage := FrameParity;
          if FrameParity = 0 then
          begin
            VisPageOfs := 0;
            DrawText($68, $14, QuitMsg);
            VisPageOfs := Page2;
            DrawText($68, $14, QuitMsg);
          end
          else
          begin
            VisPageOfs := Page2;
            DrawText($68, $14, QuitMsg);
            VisPageOfs := 0;
            DrawText($68, $14, QuitMsg);
          end;
          FillBytes(Keys, SizeOf(Keys), 0);
          KeyPressed := False;
          NoSound;
          repeat
            if SoundReady then PollMusic;
          until KeyPressed;
          if (Keys[ScanY] <> 0) or (Keys[ScanZ] <> 0) then  { Y, or Z on German keyboards }
          begin
            LevelResult := BonusQuit;
            LevelEndTimer := 1;
            FillBytes(FadePal, SizeOf(PaletteType), 0);
            StartFade(@FadePal, @CurPal, $3F);
          end;
          if FrameParity <> 0 then
            VisPageOfs := Page2
          else
            VisPageOfs := 0;
          WarpCounter := -1;
          SpriteTop[0] := $21;
          SpriteTop[1] := $21;
          TimeLeft := SavedTimeLeft;
          SubSecond := SavedSubSecond;
        end;
      end;
    end;
    if DashTimer > 0 then
    begin
      Dec(DashTimer);
      if (DashTimer > 20) and (ForwardSpeed < MaxDashSpeed) then Inc(ForwardSpeed);
    end;
    if FloorDivVel < 8 then
    begin
      if GameTick and 7 = JumpPhase then Inc(JumpVel);
      Inc(JumpY, JumpVel);
      if JumpY > 0 then JumpY := 0;
      if GameTick and 3 = JumpPhase and 3 then Inc(FloorDivVel);
      Inc(FloorDiv, FloorDivVel);
      if FloorDiv > GroundDiv then
        FloorDiv := GroundDiv
      else if FloorDiv < LowestDiv then
        FloorDiv := LowestDiv;
    end
    else
    begin
      FloorDiv := GroundDiv;
      JumpY := 0;
    end;
    if LevelEndTimer > 0 then
    begin
      Inc(LevelEndTimer);
      ForwardSpeed := 0;
      if TurnSpeed < 30 then Inc(TurnSpeed);
    end;
    Inc(IdleTicks);
    MovePlayer;
    if (TimeLeft <> SavedTimeLeft) and (LevelEndTimer = 0) then
    begin
      TextBuf := Chr(TimeLeft div 60 + 48) + ':' + Chr(TimeLeft mod 60 div 10 + 48) + Chr(TimeLeft mod 10 + 48);
      VisPageOfs := Page2;
      DrawText($E6, 0, TextBuf);
      VisPageOfs := 0;
      DrawText($E6, 0, TextBuf);
      if (TimeLeft <= 0) and (LevelEndTimer = 0) then
      begin
        LevelEndTimer := 1;
        LevelResult := BonusTimeUp;
      end;
      SavedTimeLeft := TimeLeft;
    end
    else if TimeLeft <= 0 then
    begin
      if LevelEndTimer = 30 then
      begin
        FillBytes(FadePal, SizeOf(PaletteType), 0);
        StartFade(@FadePal, @CurPal, $1F);
        if SpeakerOnly then
          PlaySfx($24)
        else
          PlaySfx(4);
      end;
      DrawText($78, $28, 'TIME UP');
    end;
    if GemsShown <> BonusGems then
    begin
      if BonusGems > 999 then BonusGems := 999;
      if BonusGems > GemsShown then
        Inc(GemsShown)
      else if BonusGems < GemsShown then
        Dec(GemsShown);
      Str(GemsShown:2, TextBuf);
      Str(GemGoal:2, NumBuf);
      if TextBuf[1] = ' ' then TextBuf[1] := '0';
      if NumBuf[1] = ' ' then NumBuf[1] := '0';
      TextBuf := '!' + TextBuf + '/' + NumBuf;
      VisPageOfs := Page2;
      DrawText(0, 0, TextBuf);
      VisPageOfs := 0;
      DrawText(0, 0, TextBuf);
    end;
    if FrameParity <> 0 then
      VisPageOfs := Page2
    else
      VisPageOfs := 0;
    UpdateFloorTexture;
    FloorOrgX := CamX * 32 + FloorOrgBias;
    FloorOrgY := CamY * 32 + FloorOrgBias;
    if DrawMode = 0 then
      DrawFloor
    else if DrawMode = 1 then
      DrawFloorHalf
    else
      DrawFloorFull;
    DrawSky(SpriteTop[FrameParity]);
    if WarpCounter < 40 then WarpRows;
    UpdateBonus;
    if MacroNo > 0 then DrawText($82, $B4, 'demo');
    if SpeakerOnly and (SpkTicks > 0) then
      Sound(SpkFreq)
    else
      NoSound;
    if SoundReady and (LevelEndTimer > 0) then
    begin
      if SavedMusicVolume > 3 then
        Dec(SavedMusicVolume, 4)
      else
        SavedMusicVolume := 0;
      SetMusicVolume(SavedMusicVolume);
    end;
    if SoundReady and not SpeakerOnly then PollMusic;
    asm
      mov dx, 3DAh
    @InRetrace:
      in al, dx
      test al, 8
      jne @InRetrace
      mov dx, 3D4h
      mov bx, VisPageOfs
      mov ah, bh
      mov al, 0Ch
      out dx, ax
      mov ah, bl
      mov al, 0Dh
      out dx, ax
      mov dx, 3DAh
    @WaitRetrace:
      in al, dx
      test al, 8
      je @WaitRetrace
    end;
    CyclePalette;
    StepFade;
    if SlowMotion then
    begin
      asm
        mov dx, 3DAh
      @InRetrace:
        in al, dx
        test al, 8
        jne @InRetrace
      @WaitRetrace:
        in al, dx
        test al, 8
        je @WaitRetrace
      end;
      StepFade;
      if SoundReady then PollMusic;
    end;
    StepSpeakerSfx;
    Inc(GameTick);
    FrameParity := GameTick and 1;
  until LevelEndTimer > 60;
  NoSound;
  SavedTimeLeft := TimeLeft;
  while FadeOn do
  begin
    asm
      mov dx, 3DAh
    @InRetrace:
      in al, dx
      test al, 8
      jne @InRetrace
    @WaitRetrace:
      in al, dx
      test al, 8
      je @WaitRetrace
    end;
    StepFadeSync;
    if SoundReady then
    begin
      if SavedMusicVolume > 3 then
        Dec(SavedMusicVolume, 4)
      else
        SavedMusicVolume := 0;
      SetMusicVolume(SavedMusicVolume);
      PollMusic;
    end;
  end;
  if SoundReady and (SavedMusicVolume > 1) then
    repeat
      asm
        mov dx, 3DAh
      @InRetrace:
        in al, dx
        test al, 8
        jne @InRetrace
      @WaitRetrace:
        in al, dx
        test al, 8
        je @WaitRetrace
      end;
      if SavedMusicVolume > 8 then
        Dec(SavedMusicVolume, 8)
      else
        SavedMusicVolume := 1;
      SetMusicVolume(SavedMusicVolume);
      PollMusic;
    until SavedMusicVolume = 1;
  if SoundReady then
  begin
    if SongLoaded then StopSound;
    if SongLoaded then StopSong;
    FreeSong;
    FreeSfx;
  end;
  GameTick := SavedFrame;
  ScratchSeg := segscr[1];
  if UseUnchain then UnchainMode13;
end;

end.
