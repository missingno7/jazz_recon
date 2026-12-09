unit Game;
{ The level: main loop PlayLevel, hero update, pickups and tile events, frame drawing, results screen and cheats
  (provisional unit name).  Frame drawing (RenderFrame): everything drawn is a DrawQueue entry. The screen is a ring of
  three pages in video memory (see Vga): while one display page is shown the other is drawn. A page is first cleaned
  by restoring the rectangle of every sprite drawn on it two frames ago from the clean background copy (RestoreSpan,
  rectangles in SpanPages), then the rectangles of the new entries are recorded (BuildSpan), the entries are drawn
  (DrawEntry; sprites with Attr bit 7 last), foreground tiles are blitted back over the sprites (DrawForegroundTiles), and
  text entries are drawn on top. Water levels tint the sprites below the surface afterwards (UpdateWaterLine). The
  routines in front of DrawEntry are these drawing helpers. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

type
  TrailRec = record
    TX, TY: Integer;
  end;
  { Sparkle of the invincibility effect: wave table phase, remaining life (counts down from 15) and position. }
  SparkRec = record
    Phase, Life: Byte;
    SpX, SpY: Word;
  end;
const
  { Words that are "on" while an effect is active hold 1111 ($457): FlyMode (airboard), ShieldOneHit and the bird
    companion state (BirdState). FlyMode 2222 ($8AE) is set by the costume pickup 23 and is not cleared by the
    airboard-off pickup. The pickups $16..$19 (costumes) occur in none of the level sets checked (v1.1, HH94,
    HH95), so FlyCostume is not reachable there. }
  FlagOn = $457;
  FlyAirboard = $457;
  FlyCostume = $8AE;
  { Tile map words: high byte = event number in bits 0..6 (bit 7 kept when an event is consumed), low byte = tile. }
  EventOneWayTile = $7A;
  EventFrontFlip = $7B;
  EventFrontOpaque = $7C;
  EventFrontKeyed = $7D;
  EventSpikes = $7E;
  { DifficultyLevel }
  DifficultyEasy = 0;
  DifficultyNormal = 1;
  DifficultyHard = 2;
  DifficultyTurbo = 3;
  { Slots of HeroAnimTab (animation numbers of the hero in the current costume); the pairs are left/right. }
  HeroWalkL = 0;
  HeroWalkR = 1;
  HeroJumpL = 2;
  HeroJumpR = 3;
  HeroSpinL = 4;
  HeroSpinR = 5;
  HeroShootL = 6;
  HeroShootR = 7;
  HeroCrouchL = 8;
  HeroCrouchR = 9;
  HeroFallL = 10;
  HeroFallR = 11;
  HeroHurtL = 12;
  HeroHurtR = 13;
  HeroLeanL = 14;
  HeroLeanR = 15;
  HeroBoardL = 16;
  HeroBoardR = 17;
  HeroStandL = 18;
  HeroStandR = 19;
  HeroBoredL = 20;
  HeroEdgeL = 22;
  HeroEdgeR = 23;
  HeroLookUp = 24;
  HeroLookDown = 25;
  HeroSwimL = 26;
  HeroSwimR = 27;
  HeroRunL = 28;
  HeroRunR = 29;
  HeroDie = 30;
  HeroSkidL = 32;
  HeroSkidR = 33;
  HeroStopL = 34;
  HeroStopR = 35;
  HeroSpringR = 36;
  HeroSpringL = 37;
  { Weapon slots (index of Weapon and WeaponAmmo). Slot 0 is the unlimited blaster. }
  WeaponBlaster = 0;
  WeaponToaster = 1;
  WeaponRocket = 2;
  WeaponLauncher = 3;
  WeaponLevelSpecific = 4;
  WeaponTnt = 5;
  WeaponUnused = 6;
  { Video memory of the level window (layout and the names FirstPage, PageBytes, RingLast, SpriteVideo, RowBytes: Vga,
    BACKGRND.ASM). The window is WindowCols byte columns by WindowRows pixel rows in a ring of three pages of PageBytes
    bytes (RingRows rows): the two display pages and the clean copy of the background RingBack bytes after the first.
    An address past the third page wraps by RingWrap; RingBackLast is RingLast in the clean page. }
  WindowCols = 81;
  WindowRows = 167;
  RingRows = 179;
  RingBack = $7578;
  RingWrap = $B034;
  RingBackLast = $BB08;
  { Bits of a demo macro byte (one per 4th pass; bits 0..1 = x direction + 1, bits 2..3 = y direction + 1). }
  MacroFire = $10;
  MacroNextWeapon = $20;
  MacroJump = $40;
  MacroEnd = $80;
  { Level blocks (SprNo of the block draw modes): 32 x 32 pixels = BlockCols byte columns of 4 pixels. }
  BlockCols = 8;
  BlockRows = 32;
  { Indices of KeyCfg (the scan code assigned to each action; "SPECIAL" in the key dialog = next weapon). }
  KeyLeft = 2;
  KeyRight = 3;
  KeyUp = 0;
  KeyDown = 1;
  KeyFire = 4;
  KeySpecial = 5;
  KeyJump = 6;
  { Keyboard scan codes used as indices of Keys. }
  ScanEsc = $01;
  ScanBackspace = $0E;
  ScanT = $14;
  ScanP = $19;
  ScanL = $26;
  ScanS = $1F;
  ScanF2 = $3C;
  ScanF5 = $3F;
  ScanF6 = $40;
  ScanF12 = $58;
const
  WaveTab: array[0..255] of ShortInt = (15, 17, 18, 19, 21, 22, 22, 23, 23, 23, 22, 22, 21, 19, 18, 17,
   15, 13, 12, 11, 9, 8, 8, 7, 7, 7, 8, 8, 9, 11, 12, 13,
   15, 17, 18, 19, 21, 22, 22, 23, 23, 23, 22, 22, 21, 19, 18, 17,
   15, 13, 12, 11, 9, 8, 8, 7, 7, 7, 8, 8, 9, 11, 12, 13,
   15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3,
   4, 5, 6, 8, 9, 11, 12, 14, 15, 16, 17, 17, 17, 17, 17, 16,
   15, 14, 12, 11, 9, 8, 6, 5, 4, 3, 2, 1, 1, 1, 2, 3,
   4, 5, 6, 8, 9, 11, 12, 14, 15, 16, 17, 17, 17, 17, 17, 16,
   15, 15, 16, 16, 17, 19, 20, 21, 23, 25, 26, 27, 29, 30, 30, 31,
   31, 31, 30, 30, 29, 27, 26, 25, 23, 21, 20, 19, 17, 16, 16, 15,
   15, 15, 16, 16, 17, 19, 20, 21, 23, 25, 26, 27, 29, 30, 30, 31,
   31, 31, 30, 30, 29, 27, 26, 25, 23, 21, 20, 19, 17, 16, 16, 15,
   15, 16, 17, 17, 17, 17, 17, 16, 15, 14, 12, 11, 9, 8, 6, 5,
   4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14,
   15, 16, 17, 17, 17, 17, 17, 16, 15, 14, 12, 11, 9, 8, 6, 5,
   4, 3, 2, 1, 1, 1, 2, 3, 4, 5, 6, 8, 9, 11, 12, 14);
  BobTab: array[0..255] of ShortInt = (7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4,
    3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3,
    3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4,
    3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3,
    3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4,
    3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3,
    3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7,
    7, 7, 7, 7, 7, 7, 7, 6, 6, 6, 6, 5, 5, 5, 4, 4,
    3, 3, 3, 2, 2, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0,
    0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 3, 3,
    3, 4, 4, 5, 5, 5, 6, 6, 6, 6, 7, 7, 7, 7, 7, 7);
  PhaseTab: array[0..255] of Byte = (3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1,
   3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
   3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1,
   3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
   3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1,
   3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
   3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1,
   3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
   3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1,
   3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
   3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1,
   3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3,
   3, 3, 3, 2, 2, 1, 0, 3, 2, 1, 0, 3, 1, 0, 2, 1,
   3, 1, 0, 2, 1, 3, 2, 1, 0, 3, 2, 1, 0, 0, 3, 3,
   3, 3, 3, 0, 0, 1, 2, 3, 0, 1, 2, 3, 1, 2, 0, 1,
   3, 1, 2, 0, 1, 3, 0, 1, 2, 3, 0, 1, 2, 2, 3, 3);
  CircleTab: array[0..127] of ShortInt = (16, 16, 16, 16, 16, 16, 15, 15, 15, 14, 14, 14, 13, 13, 12, 12,
   11, 11, 10, 10, 9, 8, 8, 7, 6, 5, 5, 4, 3, 2, 2, 1,
   0, -1, -2, -2, -3, -4, -5, -5, -6, -7, -8, -8, -9, -10, -10, -11,
   -11, -12, -12, -13, -13, -14, -14, -14, -15, -15, -15, -16, -16, -16, -16, -16,
   -16, -16, -16, -16, -16, -16, -15, -15, -15, -14, -14, -14, -13, -13, -12, -12,
   -11, -11, -10, -10, -9, -8, -8, -7, -6, -5, -5, -4, -3, -2, -2, -1,
   0, 1, 2, 2, 3, 4, 5, 5, 6, 7, 8, 8, 9, 10, 10, 11,
   11, 12, 12, 13, 13, 14, 14, 14, 15, 15, 15, 16, 16, 16, 16, 16);
  EdgeMaskL: array[0..3] of Byte = ($0F, $0E, $0C, $08);
  EdgeMaskR: array[0..3] of Byte = (0, 1, 3, 7);
  { walking frame period by |HeroSpeedX|: 17 entries, but wind with Par18 <> 0 can set HeroSpeedX up to its Facing
    (127) before the speed cap is applied; no shipped level does, so reads beyond the table are assumed not to occur }
  FrameDivTab: array[0..16] of Word = (5, 5, 5, 4, 4, 4, 3, 3, 3, 2, 2, 2, 2, 1, 1, 1, 1);
  CheatKeys: array[0..15] of string[7] = ( { keyboard scan codes: GUNHED, BOUF, SABLE, CSTRIKE, DARCY, DOOM,
    KEN, HOOKER, MARK, BAD, LAMER, HOCUS, CHECK, ARJAN, GREETZ, TIM }
    #34#22#49#35#18#32, #48#24#22#33, #31#30#48#38#18, #46#31#20#19#23#37#18,
    #32#30#19#46#21, #32#24#24#50, #37#18#49, #35#24#24#37#18#19,
    #50#30#19#37, #48#30#32, #38#30#50#18#19, #35#24#46#22#31,
    #46#35#18#46#37, #30#19#36#30#49, #34#19#18#18#20#44, #20#23#50);
var
  { Invincibility sparkles: ring of 256 records, SparkHead = the newest (UpdateSparkles). }
  SparkTab: array[0..255] of SparkRec;
  SparkHead: Byte;
  { Camera: history of the scroll requests, CamHistSlot = the entry written next. Only Y is used, as a recursive filter
    (see PlayLevel). Then the request of this pass in pixels per frame (positive = right / down), cut to the level by
    ScrollBy. }
  CamStepXHist: array[0..1] of Integer;
  CamStepYHist: array[0..1] of Integer;
  CamHistSlot: Integer;
  ScrollReqX: Integer;
  ScrollReqY: Integer;
  Unused3616: array[1..2] of Byte;
  { Probes of CheckPlayerTiles. }
  HeadFree: Boolean;
  FeetFree: Boolean;
  NoFloorFar: Boolean;
  Unused361C: array[1..2] of Byte;
  NoFloorNear: Boolean;
var
  LedgeLeft: Boolean;
  LedgeRight: Boolean;
  { Warp pickup or cheat: tile target (pixels) used when the fade-out ends (CheatFadeTimer). }
  WarpTargetFound: Boolean;
  Unused3624: array[1..2] of Byte;
  WarpTargetX: Integer;
  WarpTargetY: Integer;
  { Vertical camera offset while looking up or down (pixels), the passes spent crouching or looking (LookCounter). }
  LookOffset: Integer;
  { Message over the picture (QueueOverlayMessages): MsgRow = y position, MsgTimer = timer, MsgText = the text. }
  MsgRow: Integer;
  MsgTimer: Integer;
  DeathFrame: Integer;
  { Window of tiles whose events are started (InitTileWindow, UpdateTileWindow): top left in tiles, now and last pass. }
  WinPrevCol: Word;
  WinPrevRow: Word;
  WinCol: Word;
  WinRow: Word;
  CheatFadeTimer: Integer;
  WaterTarget: Integer;
  IdleAnimNo: Word;
  HeroQueueIdx: Byte;
var
  InOneWayTile: Boolean;
  JumpFromPad: Boolean;
  Unread3644: Byte;
  IdleAnimActive: Boolean;
  LastJumpFrame: Word;
  Unused3648: array[1..2] of Byte;
  OrbitPhase: Integer;
  ShotThisFrame: Boolean;
  Swimming: Boolean;
  Unread364E: Byte;
var
  Unread3650: Boolean;
var
  FireHeld: Boolean;
  PauseRequest: Word;
  LookCounter: Integer;
  ScrollWrap: Byte;
  SavedJumpPower: Word;
  OverlayDrawn: Boolean;
  WallPushTicks: Word;
  MoveDir: ShortInt;
  MsgText: string[20];
  PrevWaterLine: Integer;
  HeroTrail: array[0..7] of TrailRec;
  HeroTrailIdx: Word;
procedure PlayLevel;

implementation

uses Vga, Audio, Globals, InGame, Anims, Snapshot, ShotFx, Keyboard, Clock, MacroJoy, MASI, Actors, Crt,
  Panel, Backgrnd, VMode, U6A;

{ Water surface, row helpers. The level window of the water themes shows the upper half of the palette (colour + $80)
  below the surface WaterLevel, so the surface is a switch of bit 7 of the pixels of whole window rows, in all three
  pages of the ring (the two display pages and the clean copy; the third address wraps by RingWrap). Ofs = offset of the
  row in the first page, WindowCols bytes wide, all planes at once through the latches (the function is set here: AND /
  OR with the data byte). ClearWaterRow clears bit 7 (AND $7F): the row is above the water again. }
procedure ClearWaterRow(Ofs: Word); assembler;
asm
  mov dx,VgaGcIndex
  mov ax,GcRotateAnd
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,Ofs
  mov al,7Fh
  mov cx,WindowCols
@Column:
  mov dl,es:[di]
  mov es:[di],al
  mov dl,es:[di+PageBytes]
  mov es:[di+PageBytes],al
  cmp di,RingLast
  jg @Wrapped
  mov dl,es:[di+RingBack]
  mov es:[di+RingBack],al
  jmp @Next
@Wrapped:
  mov dl,es:[di-PageBytes]
  mov es:[di-PageBytes],al
@Next:
  inc di
  dec cx
  jnz @Column
end;

{ Sets bit 7 of every pixel of one window row in the three pages (OR $80): the row is under water. See ClearWaterRow. }
procedure SetWaterRow(Ofs: Word); assembler;
asm
  mov dx,VgaGcIndex
  mov ax,GcRotateOr
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,Ofs
  mov al,80h
  mov cx,WindowCols
@Column:
  mov dl,es:[di]
  mov es:[di],al
  mov dl,es:[di+PageBytes]
  mov es:[di+PageBytes],al
  cmp di,RingLast
  jg @Wrapped
  mov dl,es:[di+RingBack]
  mov es:[di+RingBack],al
  jmp @Next
@Wrapped:
  mov dl,es:[di-PageBytes]
  mov es:[di-PageBytes],al
@Next:
  inc di
  dec cx
  jnz @Column
end;

{ ORs the byte Value (in practice $80, passed as -$80) into every pixel of a rectangle of the display page, all
  planes: each byte is read (latch load) and written back with the graphics controller function set to OR (the caller
  selects it with SetGcRotate($10)). Ofs = video offset of the top-left byte, Count = width in bytes (0..40: an unrolled
  chain of 40 read and write pairs is entered at the right place by a jump table; wider rectangles are not handled),
  Rows = height; rows are RowBytes apart. }
procedure OrLatchRect(Ofs, Count, Rows: Word; Value: Integer); assembler;
asm
  mov es,SegA000
  mov di,Ofs
  mov al,byte ptr Value
  mov cx,Rows
  mov bx,Count
  mov si,RowBytes
  sub si,bx
  shl bx,1
@Row:
  jmp word ptr cs:[bx+offset @Tab]
@Tab:
  dw offset @E40
  dw offset @E1
  dw offset @E2
  dw offset @E3
  dw offset @E4
  dw offset @E5
  dw offset @E6
  dw offset @E7
  dw offset @E8
  dw offset @E9
  dw offset @E10
  dw offset @E11
  dw offset @E12
  dw offset @E13
  dw offset @E14
  dw offset @E15
  dw offset @E16
  dw offset @E17
  dw offset @E18
  dw offset @E19
  dw offset @E20
  dw offset @E21
  dw offset @E22
  dw offset @E23
  dw offset @E24
  dw offset @E25
  dw offset @E26
  dw offset @E27
  dw offset @E28
  dw offset @E29
  dw offset @E30
  dw offset @E31
  dw offset @E32
  dw offset @E33
  dw offset @E34
  dw offset @E35
  dw offset @E36
  dw offset @E37
  dw offset @E38
  dw offset @E39
  dw offset @E40
@E40:
  mov ah,es:[di]
  stosb
@E39:
  mov ah,es:[di]
  stosb
@E38:
  mov ah,es:[di]
  stosb
@E37:
  mov ah,es:[di]
  stosb
@E36:
  mov ah,es:[di]
  stosb
@E35:
  mov ah,es:[di]
  stosb
@E34:
  mov ah,es:[di]
  stosb
@E33:
  mov ah,es:[di]
  stosb
@E32:
  mov ah,es:[di]
  stosb
@E31:
  mov ah,es:[di]
  stosb
@E30:
  mov ah,es:[di]
  stosb
@E29:
  mov ah,es:[di]
  stosb
@E28:
  mov ah,es:[di]
  stosb
@E27:
  mov ah,es:[di]
  stosb
@E26:
  mov ah,es:[di]
  stosb
@E25:
  mov ah,es:[di]
  stosb
@E24:
  mov ah,es:[di]
  stosb
@E23:
  mov ah,es:[di]
  stosb
@E22:
  mov ah,es:[di]
  stosb
@E21:
  mov ah,es:[di]
  stosb
@E20:
  mov ah,es:[di]
  stosb
@E19:
  mov ah,es:[di]
  stosb
@E18:
  mov ah,es:[di]
  stosb
@E17:
  mov ah,es:[di]
  stosb
@E16:
  mov ah,es:[di]
  stosb
@E15:
  mov ah,es:[di]
  stosb
@E14:
  mov ah,es:[di]
  stosb
@E13:
  mov ah,es:[di]
  stosb
@E12:
  mov ah,es:[di]
  stosb
@E11:
  mov ah,es:[di]
  stosb
@E10:
  mov ah,es:[di]
  stosb
@E9:
  mov ah,es:[di]
  stosb
@E8:
  mov ah,es:[di]
  stosb
@E7:
  mov ah,es:[di]
  stosb
@E6:
  mov ah,es:[di]
  stosb
@E5:
  mov ah,es:[di]
  stosb
@E4:
  mov ah,es:[di]
  stosb
@E3:
  mov ah,es:[di]
  stosb
@E2:
  mov ah,es:[di]
  stosb
@E1:
  mov ah,es:[di]
  stosb
  add di,si
  dec cx
  je @Done
  jmp @Row
@Done:
end;

{ Tints one drawn sprite for the water: ORs $80 into the part of its rectangle (SpanPages of the current page, entry
  N, widened by one column and three rows) that lies below the water line, which gives it the under-water colours.
  Skipped when the rectangle is unused, below the window or entirely above the surface. }
procedure MarkSpanUnderwater(N: Integer);
var
  K: Integer;
  Ofs: Word;
  Unused: Integer;
  X, A, B: Integer;
begin
  K := FrameParity * 128 + N;
  with SpanPages[K] do
    begin
      if (BackOfs = 0) or (SpanW <= 0) then Exit;
      X := WorldY;
      A := SpanW;
      B := SpanH;
      Ofs := VisOfs - Mul84[X - ScrollY];
      if (ScrollY + WindowRows < X) or (X + B < WaterLevel) then Exit;
      if (X < WaterLevel) and (X + B >= WaterLevel) then
      begin
        B := X + B - WaterLevel - 1;
        X := WaterLevel + 1;
      end;
      if B <= 0 then Exit;
      Inc(Ofs, Mul84[X - ScrollY]);
      OrLatchRect(Ofs, A + 1, B + 3, -$80);
    end;
end;

{ Moves the water surface of the water themes (LevelTheme 3..7, 11), once per frame after the frame is drawn.
  WaterLevel = WaterBase + $10 + 15 sin(8 GameTick) pixels (SinTab has 1024 steps per turn: period 128 passes). The rows
  the surface has crossed since the last call (PrevWaterLine to WaterLevel) are switched in the ring: SetWaterRow when
  the surface rose, ClearWaterRow when it sank; rows outside the window are left alone. Then, if the window reaches
  below the surface, every sprite queued this frame is tinted (MarkSpanUnderwater) with the graphics controller function
  OR.
  WaterLevel is also the gameplay water line: swimming physics, the idle bubbles, floating and water actors all test
  it. In the water themes it therefore moves by +-15 pixels with the period of 128 passes (the level file value is
  WaterBase, eased towards WaterTarget by 2 per pass); and because this runs after the pass is drawn, the physics of a
  pass sees the value of the previous one. Other themes keep the file value (9999 = no water is stored as $8A6). }
procedure UpdateWaterLine;
var
  Delta: Integer;
  I: Integer;
  Unused1, Unused2, Unused3: Integer; { unreferenced, keeps frame size }
begin
  SelectAllPlanes;
  Delta := SinMul(15, GameTick shl 3) + $10;
  WaterLevel := WaterBase + Delta;
  if WaterLevel < PrevWaterLine then
    repeat
      if (ScrollY <= PrevWaterLine) and (ScrollY + WindowRows >= PrevWaterLine) then
        SetWaterRow(Mul84[PrevWaterLine - ScrollY] + PageBaseOfs);
      Dec(PrevWaterLine);
    until WaterLevel >= PrevWaterLine
  else if WaterLevel > PrevWaterLine then
    repeat
      Inc(PrevWaterLine);
      if (ScrollY < PrevWaterLine) and (ScrollY + WindowRows >= PrevWaterLine) then
        ClearWaterRow(Mul84[PrevWaterLine - 1 - ScrollY] + PageBaseOfs);
    until WaterLevel <= PrevWaterLine;
  PrevWaterLine := WaterLevel;
  if ScrollY + WindowRows > WaterLevel then
  begin
    SetGcRotate($10);
    for I := 0 to DrawQueueLen do
      MarkSpanUnderwater(I);
  end;
  SetGcRotate(0);
end;

{ Erases one sprite drawn two frames ago from the display page Page (0 or 1): the rectangle SpanPages[Page * 128 + N] is
  copied back from the clean background to the page (VisOfs) by latch copies (write mode 1: one MOVSB moves a pixel of
  all four planes). BackOfs is the rectangle's address in the first page; the clean copy lies RingBack bytes after it.
  The rectangle was recorded before later scroll steps, so its rows are cut to the window as it is now; a rectangle
  with nothing left is marked unused (BackOfs 0). Source addresses above RingBackLast have wrapped round the end of the
  ring and are brought back by RingWrap, which is tested per byte only when the rectangle crosses that address. }
procedure RestoreSpan(Page, N: Integer);
var
  Y, Skip, Span: Integer;
  Src, Dst: Word;
  K, Wd, Ht: Integer;
begin
  K := Page * 128 + N;
  with SpanPages[K] do
  begin
    Src := BackOfs;
    if Src = 0 then Exit;
    Wd := SpanW;
    Ht := SpanH;
    Dst := VisOfs;
    Y := WorldY;
    if Y < ScrollY then
    begin
      Skip := ScrollY - Y;
      asm
        mov cx,Skip
        mov bx,cx
        add bx,bx
        sub Ht,cx
        mov ax,word ptr Mul84[bx]
        add Dst,ax
        add Src,ax
      end;
      Y := ScrollY;
    end
    else if ScrollY + WindowRows < Y then
    begin
      BackOfs := 0;
      Exit;
    end
    else if Y + Ht > ScrollY + WindowRows then
      Ht := ScrollY + WindowRows - Y;
    if (Ht <= 0) or (Wd <= 0) then
    begin
      BackOfs := 0;
      Exit;
    end;
    Span := Mul84[Ht];
    asm
      push ds
      mov si,Src
      add si,RingBack
      mov di,Dst
      mov bl,byte ptr Ht
      xor ch,ch
      mov bh,byte ptr Wd
      mov dx,RowBytes
      sub dl,bh
      mov ax,SegA000
      mov es,ax
      mov ds,ax
      mov cl,bh
      cmp si,RingBackLast
      ja @Wrapped
      mov ax,si
      add ax,Span
      cmp ax,RingBackLast
      jbe @Plain
    @CheckedRow:
      mov cl,bh
    @CheckedByte:
      cmp si,RingBackLast
      ja @Wrapped
      movsb
      dec cx
      jne @CheckedByte
      add di,dx
      add si,dx
      dec bl
      jne @CheckedRow
      jmp @Done
    @Wrapped:
      sub si,RingWrap
      jmp @CopyRow
    @Plain:
      mov cl,bh
    @CopyRow:
      rep movsb
      add di,dx
      add si,dx
      dec bl
      jne @Plain
    @Done:
      pop ds
    end;
  end;
end;

{ Records where queue entry N is drawn: SpanPages[FrameParity * 128 + N] gets its rectangle in the display page
  (VisOfs) and in the first page (BackOfs), width in byte columns, height in rows, and world position, clipped to the
  window (ClipRight, ClipRightLast, WindowRows); RestoreSpan erases it two frames later. Size = FrameWidth/FrameHeight
  of the sprite, plus one column when the sprite starts at a pixel shift (Mode > 0) and is drawn by plane (FrameInfo 1
  or 3: its last pixels spill into the next byte); dmSkyOrb is a block of 8 x 32. dmBlockKeyed and dmBlockPacked leave
  no span (BackOfs 0). The other special modes read SprNo as a frame number and get an arbitrary rectangle, which is
  harmless (restoring from the clean copy changes nothing visible). }
procedure BuildSpan(N: Integer);
var
  Unused1, Unused2: Integer;
  W, H, K, X, Y: Integer;
begin
  K := FrameParity * 128 + N;
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    if Mode >= dmBlockKeyed then
    begin
      if Mode = dmSkyOrb then
      begin
        W := BlockCols;
        H := BlockRows;
      end
      else
      begin
        SpanPages[K].BackOfs := 0;
        Exit;
      end;
    end
    else
    begin
      W := FrameWidth[SprNo];
      H := FrameHeight[SprNo];
      if Mode > 0 then
        case Lo(FrameInfo[SprNo]) of
          1, 3: Inc(W);
        end;
    end;
  end;
  if (Y >= WindowRows) or (X > ClipRight) or (X + W < 0) or (Y + H <= 0) then
  begin
    SpanPages[K].BackOfs := 0;
    Exit;
  end;
  if X < 0 then
  begin
    Inc(W, X);
    X := 0;
  end;
  if Y < 0 then
  begin
    Inc(H, Y);
    Y := 0;
  end;
  if X + W > ClipRight then W := ClipRightLast + 1 - X;
  if Y + H >= WindowRows then H := WindowRows - Y;
  with SpanPages[K] do
  begin
    if (W <= 0) or (H <= 0) then
    begin
      BackOfs := 0;
      Exit;
    end;
    VisOfs := VisPageOfs + X + Mul84[Y];
    BackOfs := PageBaseOfs + X + Mul84[Y];
    SpanW := W;
    SpanH := H;
    WorldY := Y + ScrollY;
    WorldX := X + ScrollCol;
  end;
end;

{ The span of the boss energy bar, entry N of this page: a fixed rectangle at window column $46, ending at row $8C,
  BossEnergy rows high; 3 byte columns wide, 4 when the screen is panned by 1..3 pixels. }
procedure BuildFixedElementSpan(N: Integer);
var
  Unused1, Unused2, Unused3, Unused4: Integer;
  K, X, Y: Integer;
begin
  K := FrameParity * 128 + N;
  Y := $8C - BossEnergy;
  X := $46;
  with SpanPages[K] do
  begin
    VisOfs := VisPageOfs + X + Mul84[Y];
    BackOfs := PageBaseOfs + X + Mul84[Y];
    if (ScrollX and 3) = 0 then
      SpanW := 3
    else
      SpanW := 4;
    SpanH := BossEnergy;
    WorldY := Y + ScrollY;
    WorldX := X + ScrollCol;
  end;
end;

{ Draws the boss energy bar (the rectangle of BuildFixedElementSpan, on the display page, by CPU writes): a bar of 12
  pixels and BossEnergy rows, filled with colour $20, or with colour 0 for a few frames after the boss was hit
  (ActorHitTimer > 1). The first and last byte column are written only on the planes of the pixels that belong to the
  bar for the current pan (ScrollX and 3: EdgeMaskL/EdgeMaskR), so the bar stays 12 pixels wide at any pan. Its outline
  is a sprite (BossBarAnim). }
procedure FillFixedElement;
var
  Fill: Word;
  K: Integer;
  Ofs: Word;
begin
  K := FrameParity * 128 + DrawQueueLen;
  Ofs := SpanPages[K].VisOfs;
  if ActorHitTimer[BossActorNo] > 1 then
    Fill := 0
  else
    Fill := $2020;
  asm
    push ds
    push ds
    mov ds,SegA000
    pop es
    mov di,Ofs
    mov si,di
    mov cx,es:[BossEnergy]
    cld
    mov bx,es:[ScrollX]
    and bx,3
    mov dx,VgaSeqIndex
    mov al,2
    mov ah,byte ptr es:[bx+EdgeMaskL]
    out dx,ax
    inc dx
    mov ax,Fill
  @LeftColumn:
    mov [di],al
    add di,RowBytes
    dec cx
    jne @LeftColumn
    mov al,0Fh
    out dx,al
    inc si
    mov di,si
    mov cx,es:[BossEnergy]
    mov ax,Fill
  @MiddleColumn:
    mov [di],ax
    add di,RowBytes
    dec cx
    jne @MiddleColumn
    mov al,byte ptr es:[bx+EdgeMaskR]
    and al,al
    je @Done
    out dx,al
    add si,2
    mov di,si
    mov cx,es:[BossEnergy]
    xor ax,ax
    mov ax,Fill
  @RightColumn:
    mov [di],al
    add di,RowBytes
    dec cx
    jne @RightColumn
    mov dx,VgaSeqIndex
    mov ax,SeqAllPlanes
    out dx,ax
  @Done:
    pop ds
  end;
end;

  { Plane masks of the four passes of a packed block (see DrawTileToPages): all four planes for pixel 0 of each group of
    four, then one plane per pixel. }
  procedure MaskTabA; assembler;
  asm
    db 0Fh,2,4,8
  end;

  { Plane masks of the four passes of a block drawn one plane at a time (BlitTileTinted). }
  procedure MaskTabB; assembler;
  asm
    db 1,2,4,8
  end;

{ Draws a strip entry dmMirrorA ($FA, colours $20..) or dmMirrorB ($F9, colours $30..): 8 byte columns by 16 rows at
  the entry's position on the display page, made from the picture already on that page: strip row k takes the pixels of
  the row 4k rows above it (row 0 reads itself), keeps colour bits 0..3 and adds $20 or $30. The rows above are thus
  shown upside down at a third of their scale below the strip's top edge, recoloured: the reflection of the floor of the
  mirror events (itMirrorA, itMirrorB). Plane by plane (read map select and map mask), two bytes at a time. No span is
  recorded: the strip is never restored. }
procedure DrawMirrorStrip(N: Integer);
var
  Spr: Integer;
  Ofs: Word;
  U: Integer;
  Skip, Wd: Word;
  Ht: Byte;
  X, Y: Integer;
  Fill: Word;
  P, Unused, R: Integer;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
    if Mode = dmMirrorA then
      Fill := $2020
    else
      Fill := $3030;
  end;
  SpanPages[FrameParity * 128 + N].BackOfs := 0;
  Ofs := VisPageOfs + X + Y * RowBytes;
  if (Y >= WindowRows) or (X > ClipRight) or (X + 8 <= 0) or (Y + $10 <= 0) then Exit;
  U := 0;
  Wd := 8;
  Ht := $10;
  if Y < 0 then
  begin
    Inc(Ht, Y);
    Ofs := VisPageOfs + X;
  end;
  if Ht + Y >= WindowRows then Ht := WindowRows - Y;
  if X < 0 then
  begin
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > ClipRight then Wd := ClipRightLast - X;
  Skip := RowBytes - Wd;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    R := 0;
    asm
      mov si,Skip
      mov dx,VgaSeqIndex
      mov bx,P
      mov ah,cs:[bx+offset MaskTabA]
      mov al,2
      out dx,ax
      mov dx,VgaGcIndex
      mov ah,bl
      mov al,4
      out dx,ax
      mov es,SegA000
      mov di,Ofs
      mov dx,Fill
      mov ah,cl
      mov ch,Ht
    @Row:
      mov cl,byte ptr Wd
      mov bx,R
      add bx,bx
      mov bx,word ptr Mul84[bx]
      neg bx
      add R,4
    @Pair:
      cmp cl,1
      je @Single
      mov ax,es:[bx+di]
      and ax,0F0Fh
      add ax,dx
      mov es:[di],ax
      add di,2
      sub cl,2
      jne @Pair
      add di,si
      dec ch
      jne @Row
      jmp @Done
    @Single:
      mov al,es:[bx+di]
      and al,0Fh
      add al,dl
      mov es:[di],al
      inc di
      add di,si
      dec ch
      jne @Row
    @Done:
    end;
  end;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ Block entries of DrawEntry. DrawRec.SprNo is a level block number; the picture is BlockPtrs[SprNo], 32 x 32 pixels, row
  after row (pixel x of a row at byte x of the 32 bytes). The CPU draws it in four passes, one per VGA plane P: pass P
  handles the pixels x = P, P+4, ... of every row, the bytes of one plane. The routines are named after the Mode byte they
  serve (dmXxx in Globals) and differ in the pixel rule and the target:

    DrawSkyOrb  dmSkyOrb       the sky orb, not clipped, 28 rows: a pixel is stored only where the screen shows sky
                                (colour >= $7F) and the block pixel is not $7F. Queued by RenderFrame
                                (LevelKind 1; four blocks hold the orb for the pans 0..3)
    DrawSkyBlock  dmSkyBlock     as DrawSkyOrb, clipped to the window, 32 rows
    DrawBlockKeyed  dmBlockKeyed   clipped; stores every pixel except $7F (raw block, sky transparent)
    DrawBlockPacked  dmBlockPacked  clipped; packed block (BlockFlags 0: $FF = same colour as pixel 0 of its group): pass 0
                                stores pixel 0 of each group in all four planes, passes 1..3 the other pixels; $FF skipped
    DrawTileToPages  dmTile         clipped; packed block like DrawBlockPacked, but into all three pages of the ring at
                                PageBaseOfs, so the tile becomes background: sky $7F becomes black $1F and $80 is added
                                to the colour below the water line. Queued when a tile is replaced (SetTile,
                                destroyed scenery)

  DrawSkyBlock, DrawBlockKeyed and DrawBlockPacked are unused in the shipped game (PROVEN: nothing assigns their modes);
  DrawEntry still dispatches them.
  Clipping: X, Y = position relative to the window; Src (byte offset into the block), Wd (columns), Ht (rows) and Ofs are
  cut to WindowRows and ClipRight/ClipRightLast, SStride skips the block bytes of cut columns. }
procedure DrawSkyOrb(N: Integer);
var
  Spr: Integer;
  Ofs, Src: Word;
  Unused1: Integer;
  X, Y, P: Integer;
  Unused2: Integer;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
  end;
  Ofs := VisPageOfs + X + Mul84[Y];
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  P := 0;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset BlockPtrs
    mov dx,[bx+2]
    mov bx,[bx]
    mov Src,bx
    mov ds,dx
  @Plane:
    mov di,Ofs
    mov bx,Src
    mov dx,VgaSeqData
    mov al,1
    mov cx,P
    shl al,cl
    out dx,al
    mov dx,VgaGcIndex
    mov ah,byte ptr P
    mov al,4
    out dx,ax
    mov cl,1Ch
    mov ah,7Fh
  @Row:

    cmp es:[di],ah
    jb @N0
    mov al,[bx]
    cmp al,ah
    je @N0
    mov es:[di],al
  @N0:
    inc di
    cmp es:[di],ah
    jb @N1
    mov al,[bx+4]
    cmp al,ah
    je @N1
    mov es:[di],al
  @N1:
    inc di
    cmp es:[di],ah
    jb @N2
    mov al,[bx+8]
    cmp al,ah
    je @N2
    mov es:[di],al
  @N2:
    inc di
    cmp es:[di],ah
    jb @N3
    mov al,[bx+12]
    cmp al,ah
    je @N3
    mov es:[di],al
  @N3:
    inc di
    cmp es:[di],ah
    jb @N4
    mov al,[bx+16]
    cmp al,ah
    je @N4
    mov es:[di],al
  @N4:
    inc di
    cmp es:[di],ah
    jb @N5
    mov al,[bx+20]
    cmp al,ah
    je @N5
    mov es:[di],al
  @N5:
    inc di
    cmp es:[di],ah
    jb @N6
    mov al,[bx+24]
    cmp al,ah
    je @N6
    mov es:[di],al
  @N6:
    inc di
    cmp es:[di],ah
    jb @N7
    mov al,[bx+28]
    cmp al,ah
    je @N7
    mov es:[di],al
  @N7:
    add bx,20h
    add di,4Dh
    dec cl
    je @Next
    jmp @Row
  @Next:
    inc Src
    inc P
    cmp P,4
    jge @Done
    jmp @Plane
  @Done:
    pop ds
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ dmSkyBlock: the clipped sky-only block entry (never queued); see DrawSkyOrb. }
procedure DrawSkyBlock(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd, Ht: Word;
  X, Y, P: Integer;
  SStride, Rows: Word;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
  end;
  if (Y >= WindowRows) or (X > ClipRight) or (X + BlockCols <= 0) or (Y + BlockRows <= 0) then Exit;
  Ofs := VisPageOfs + X + Y * RowBytes;
  Src := 0;
  Wd := BlockCols;
  Ht := BlockRows;
  if Y < 0 then
  begin
    Inc(Src, Abs((-Y) shl 5));
    Inc(Ht, Y);
    Ofs := VisPageOfs + X;
  end;
  if Y + Ht >= WindowRows then Ht := WindowRows - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > ClipRight then Wd := ClipRightLast - X;
  Skip := RowBytes - Wd;
  SStride := (BlockCols - Wd) shl 2;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,VgaSeqData
      mov al,1
      mov cx,P
      shl al,cl
      out dx,al
      mov dx,VgaGcIndex
      mov ax,P
      mov ah,al
      mov al,4
      out dx,ax
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ch,cl
      mov ax,Ht
      mov Rows,ax
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset BlockPtrs
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @Row:
      mov cl,ch
    @Pixel:
      cmp byte ptr es:[di],7Fh
      jb @Skip
      mov al,[bx]
      cmp al,7Fh
      je @Skip
      mov es:[di],al
    @Skip:
      inc di
      add bx,4
      dec cl
      jne @Pixel
      add bx,si
      add di,Skip
      dec Rows
      jne @Row
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ dmBlockKeyed: a raw block with $7F transparent, clipped (never queued); see DrawSkyOrb. }
procedure DrawBlockKeyed(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd: Word;
  Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
  end;
  Ofs := VisPageOfs + X + Y * RowBytes;
  if (Y >= WindowRows) or (X > ClipRight) or (X + BlockCols <= 0) or (Y + BlockRows <= 0) then Exit;
  Src := 0;
  Wd := BlockCols;
  Ht := BlockRows;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(Ht, Y);
    Ofs := VisPageOfs + X;
  end
  else if Ht + Y >= WindowRows then
    Ht := WindowRows - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end
  else if X + Wd > ClipRight then
    Wd := ClipRightLast - X;
  Skip := RowBytes - Wd;
  SStride := (BlockCols - Wd) shl 2;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,VgaSeqData
      mov al,1
      mov cx,P
      shl al,cl
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ah,cl
      mov ch,Ht
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset BlockPtrs
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @Row:
      mov cl,ah
    @Pixel:
      mov al,[bx]
      cmp al,7Fh
      je @Skip
      mov es:[di],al
    @Skip:
      inc di
      add bx,4
      dec cl
      jne @Pixel
      add bx,si
      add di,Skip
      dec ch
      jne @Row
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ dmBlockPacked: a packed block, opaque, clipped (never queued); see DrawSkyOrb. }
procedure DrawBlockPacked(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd: Word;
  Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
  end;
  Ofs := VisPageOfs + X + Y * RowBytes;
  if (Y >= WindowRows) or (X > ClipRight) or (X + BlockCols <= 0) or (Y + BlockRows <= 0) then Exit;
  Src := 0;
  Wd := BlockCols;
  Ht := BlockRows;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(Ht, Y);
    Ofs := VisPageOfs + X;
  end;
  if Ht + Y >= WindowRows then
    Ht := WindowRows - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > ClipRight then
    Wd := ClipRightLast - X;
  Skip := RowBytes - Wd;
  SStride := (BlockCols - Wd) shl 2;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,VgaSeqData
      mov bx,P
      mov al,cs:[bx+offset MaskTabA]
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ah,cl
      mov ch,Ht
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset BlockPtrs
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @Row:
      mov cl,ah
    @Pixel:
      mov al,[bx]
      cmp al,0FFh
      je @Skip
      mov es:[di],al
    @Skip:
      inc di
      add bx,4
      dec cl
      jne @Pixel
      add bx,si
      add di,Skip
      dec ch
      jne @Row
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ dmTile: paints a packed block into all three pages of the ring, with the water colours; see DrawSkyOrb. }
procedure DrawTileToPages(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip: Word;
  Wd, Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
  WaterAdd, DryRows: Byte; { colour added below the water line ($80 or 0); rows of the tile still above it }
  Unused: Integer;
begin
  with DrawQueue[N] do
  begin
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
  end;
  Ofs := PageBaseOfs + X + Y * RowBytes;
  if (Y >= WindowRows) or (X > ClipRight) or (X + BlockCols <= 0) or (Y + BlockRows <= 0) then Exit;
  Src := 0;
  Wd := BlockCols;
  Ht := BlockRows;
  if Y < 0 then
  begin
    Inc(Src, Abs((-Y) shl 5));
    Inc(Ht, Y);
    Y := 0;
    Ofs := PageBaseOfs + X;
  end;
  if Ht + Y >= WindowRows then Ht := WindowRows - Y;
  if Y + ScrollY > WaterLevel then
    DryRows := 0
  else if Y + ScrollY + Ht <= WaterLevel then
    DryRows := $7F
  else
    DryRows := WaterLevel - (Y + ScrollY) + 1;
  if DryRows = 0 then
    WaterAdd := $80
  else
    WaterAdd := 0;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if Wd + X > ClipRightLast + 1 then Wd := ClipRightLast + 1 - X;
  Skip := RowBytes - Wd;
  SStride := (BlockCols - Wd) shl 2;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,VgaSeqData
      mov bx,P
      mov al,cs:[bx+offset MaskTabA]
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov ch,Ht
      mov dh,WaterAdd
      mov dl,DryRows
      mov bx,Spr
      shl bx,2
      add bx,offset BlockPtrs
      mov ax,[bx+2]
      mov bx,[bx]
      mov ds,ax
      add bx,Src
    @Row:
      dec dl
      jns @Column
      mov dh,80h
    @Column:
      mov cl,Wd
    @Pixel:
      mov al,[bx]
      cmp al,0FFh
      je @Skip
      cmp al,7Fh
      jne @NotSky
      mov al,1Fh
    @NotSky:
      cmp di,RingLast
      jle @NoWrap
      sub di,PageBytes
    @NoWrap:
      add al,dh
      mov es:[di],al
      mov es:[di+PageBytes],al
      mov es:[di+RingBack],al
    @Skip:
      inc di
      add bx,4
      dec cl
      jne @Pixel
      add bx,SStride
      add di,Skip
      dec ch
      jne @Row
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeLatchCopy
    out dx,ax
  end;
end;

{ Tile blitters of DrawForegroundTiles: redraw the part of one level tile that a sprite covers, on the display page.
  Spr = block number, Ofs = video offset of the rectangle's top-left byte, Src = byte offset of its top-left pixel in the
  block picture ((column and 7) * 4 + (row and $1F) * 32), Wd <= 8 byte columns, Ht <= 32 rows; anything larger is
  ignored. Passes per plane as for the DrawEntry block routines. The four differ in the pixel rule (the tile kind, see
  DrawForegroundTiles):

    BlitTileOpaque       packed block, opaque: pixel 0 of each group in all planes, then planes 1..3, $FF skipped
    BlitTileKeyed       raw block, $7F transparent, any other pixel replaces the screen
    BlitTileTinted  raw block; $7F skipped, colours < $80 replace the screen, colours >= $80 do not: they turn the pixel
                     under the tile into $80 + (its colour and $0F), a translucent tint of what is behind (itMergeTile)
    FillTileXray      no picture (Spr and Src are not used): ANDs every pixel of the rectangle with $8F through the latches,
                     clearing colour bits 4..6 of the sprite (itXray) }
procedure FillTileXray(Spr, Ofs, Src, Wd, Ht: Word);
var
  Unused, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > BlockCols) or (Ht > BlockRows) then Exit;
  Skip := RowBytes - Wd;
  asm
    mov dx,VgaGcIndex
    mov ax,GcRotateAnd
    out dx,ax
    mov dx,VgaSeqIndex
    mov ax,SeqAllPlanes
    out dx,ax
    mov es,SegA000
    mov di,Ofs
    mov ah,8Fh
  @Start:
    mov dx,Ht
  @Row:
    mov cx,Wd
  @Pixel:
    mov al,es:[di]
    mov es:[di],ah
    inc di
    loop @Pixel
    add di,Skip
    dec dx
    jne @Row
    mov dx,VgaGcIndex
    mov ax,3
    out dx,ax
    mov dx,VgaSeqIndex
    mov ax,SeqAllPlanes
    out dx,ax
  end;
end;

{ Opaque packed-block tile for DrawForegroundTiles; see FillTileXray. }
procedure BlitTileOpaque(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > BlockCols) or (Ht > BlockRows) then Exit;
  Skip := RowBytes - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset BlockPtrs
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,VgaSeqData
    mov P,0
  @Plane:
    mov bx,P
    mov al,cs:[bx+offset MaskTabA]
    out dx,al
    mov bx,Src
    mov si,BlockCols
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @Row:
    mov ch,al
  @Pixel:
    mov ah,[bx]
    cmp ah,0FFh
    je @Skip
    mov es:[di],ah
  @Skip:
    inc di
    add bx,4
    dec ch
    jne @Pixel
    add bx,si
    add di,Skip
    dec cl
    jne @Row
    inc Src
    inc P
    cmp P,3
    jle @Plane
    pop ds
  end;
end;

{ Translucent raw-block tile (itMergeTile) for DrawForegroundTiles; see FillTileXray. }
procedure BlitTileTinted(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > BlockCols) or (Ht > BlockRows) then Exit;
  Skip := RowBytes - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset BlockPtrs
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,VgaSeqData
    mov P,0
  @Plane:
    mov bx,Src
    push bx
    mov dx,VgaSeqIndex
    mov bx,P
    mov ah,cs:[bx+offset MaskTabB]
    mov al,2
    out dx,ax
    mov dx,VgaGcIndex
    mov ah,bl
    mov al,4
    out dx,ax
    pop bx
    mov si,BlockCols
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @Row:
    mov ch,al
  @Pixel:
    mov ah,[bx]
    cmp ah,7Fh
    je @Skip
    cmp ah,80h
    jb @Store
    mov ah,es:[di]
    and ah,0Fh
    add ah,80h
  @Store:
    mov es:[di],ah
  @Skip:
    inc di
    add bx,4
    dec ch
    jne @Pixel
    add bx,si
    add di,Skip
    dec cl
    jne @Row
    inc Src
    inc P
    cmp P,3
    jle @Plane
    pop ds
  end;
end;

{ Raw-block tile with $7F transparent for DrawForegroundTiles; see FillTileXray. }
procedure BlitTileKeyed(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > BlockCols) or (Ht > BlockRows) then Exit;
  Skip := RowBytes - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset BlockPtrs
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,VgaSeqData
    mov P,0
  @Plane:
    mov bx,Src
    mov al,1
    mov cx,P
    shl al,cl
    out dx,al
    mov si,BlockCols
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @Row:
    mov ch,al
  @Pixel:
    mov ah,[bx]
    cmp ah,7Fh
    je @Skip
    mov es:[di],ah
  @Skip:
    inc di
    add bx,4
    dec ch
    jne @Pixel
    add bx,si
    add di,Skip
    dec cl
    jne @Row
    inc Src
    inc P
    cmp P,3
    jle @Plane
    pop ds
  end;
end;

{ Puts the foreground back over sprite N: after the sprites are drawn, every level tile that overlaps the sprite's rectangle
  (SpanPages of this page) and is a foreground kind is blitted again over it, clipped to the rectangle and the window.
  Sprites with Attr bit 7 (in front), the special entries ($FD..) and font glyphs (FrameInfo 3) are skipped. A tile is 8
  columns by 32 rows (LevelTiles[column div 8, row div 32]); it counts when its event number is
    $7B   two blocks that alternate with FrameParity (EventDefs[$7B].Par16 and Par17), detail level >= 1
    $7C   block drawn opaque (BlitTileOpaque)                   $7D   block with $7F transparent (BlitTileKeyed)
  or its event's IntelType is
    itTubeOpen    like $7D          itTubeClosed  like $7C
    itXray        FillTileXray, detail >= 1                itMergeTile  BlitTileTinted, detail >= 1.
  Nothing else redraws foreground: sprites are otherwise drawn over everything. RenderFrame calls this for every sprite
  except those with Attr bit 7, and not at all on a 386 (Test8086 = 2) at DetailLevel 0. }
procedure DrawForegroundTiles(N: Integer);
var
  Tile: Word;
  Idx, Unused: Integer;
  TileIdx, Attr: Word;
  X0, Y0: Integer;
  Xr, Yr: Word;
  Wm1, Hm1: Integer;
  Tx, Ty, PX1, PX2, PY1, PY2: Word;
begin
  with DrawQueue[N] do
    if (Mode >= dmBlockKeyed) or (FrameInfo[SprNo] = 3) then Exit;
  Idx := FrameParity shl 7 + N;
  with SpanPages[Idx] do
  begin
    if BackOfs = 0 then Exit;
    X0 := WorldX;
    Wm1 := SpanW - 1;
    Hm1 := SpanH - 1;
    Xr := (X0 + Wm1 + 7) shr 3;
    if Xr > $FF then Xr := $FF;
    Y0 := WorldY;
    Yr := (Y0 + Hm1 + $1F) shr 5;
    if Yr > $3F then Yr := $3F;
  end;
  for Tx := X0 shr 3 to Xr do
    for Ty := Y0 shr 5 to Yr do
    begin
      Tile := LevelTiles^[Tx][Ty];
      TileIdx := Hi(Tile) and $7F;
      Attr := EventDefs[TileIdx].IntelType;
      if (Byte(TileIdx) in [EventFrontFlip..EventFrontKeyed]) or
        (Byte(Attr) in [itTubeOpen..itTubeClosed, itXray, itMergeTile]) then
      begin
      asm
        mov ax,Tx
        shl ax,3
        cmp ax,ScrollCol
        jge @WinL
        mov ax,ScrollCol
      @WinL:
        cmp ax,X0
        jge @SprL
        mov ax,X0
      @SprL:
        mov PX1,ax
        mov ax,Tx
        shl ax,3
        add ax,7
        mov bx,ScrollCol
        add bx,ClipRightLast
        cmp ax,bx
        jle @WinR
        mov ax,ScrollCol
        add ax,ClipRight
      @WinR:
        mov bx,X0
        add bx,Wm1
        cmp ax,bx
        jle @SprR
        mov ax,bx
      @SprR:
        mov PX2,ax
        mov ax,Ty
        shl ax,5
        cmp ax,ScrollY
        jge @WinT
        mov ax,ScrollY
      @WinT:
        cmp ax,Y0
        jge @SprT
        mov ax,Y0
      @SprT:
        mov PY1,ax
        mov ax,Ty
        shl ax,5
        add ax,1Fh
        mov bx,ScrollY
        add bx,WindowRows
        cmp ax,bx
        jle @WinB
        mov ax,bx
        dec ax
      @WinB:
        mov bx,Y0
        add bx,Hm1
        cmp ax,bx
        jle @SprB
        mov ax,bx
      @SprB:
        mov PY2,ax
      end;
      if (TileIdx = EventFrontKeyed) or (Attr = itTubeOpen) then
        BlitTileKeyed(Lo(Tile), VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
          (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
      else if (TileIdx = EventFrontOpaque) or (Attr = itTubeClosed) then
        BlitTileOpaque(Lo(Tile), VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
          (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
      else if DetailLevel >= 1 then
      begin
        if TileIdx = EventFrontFlip then
        begin
          if FrameParity <> 0 then
            BlitTileKeyed(EventDefs[EventFrontFlip].Par16, VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
              (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
          else
            BlitTileKeyed(EventDefs[EventFrontFlip].Par17, VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
              (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1);
        end
        else if Attr = itXray then
          FillTileXray(Lo(Tile), VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
            (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
        else if Attr = itMergeTile then
          BlitTileTinted(Lo(Tile), VisPageOfs + PX1 - ScrollCol + Mul84[PY1 - ScrollY],
            (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1);
      end;
      end;
    end;
end;

{ Draws queue entry N on the display page, clipped to the window (RenderFrame has selected write mode 1 and all planes).
  PosX is in byte columns and PosY in pixel rows (made relative to the window here), SprNo the frame, Mode the pixel
  shift 0..3 of the sprite's first pixel or a special entry type (dmXxx: the DrawSkyOrb family, DrawMirrorStrip);
  Attr and $7F <> 0 draws the sprite as a silhouette in that colour; the colour $35 is the XOR effect described below.
  The way a sprite is drawn depends on its FrameInfo (docs/engine/shots.md):
    FrameInfo >= SpriteVideo  latch sprite: the picture is in video memory at that address. With colour 0 and wholly inside
      the window (rows below RingRows, X >= -2, right edge below ClipRight + 2) the compiled code of the frame (FrameCode,
      MOVSB latch copies by plane mask) is called with DS = ES = the video segment, DI = destination, CX = $53, AX = 1.
      Otherwise the group list is walked here: FrameData holds one plane mask byte per group of four pixels (0 = empty),
      FrameRowTab the index of the first non-empty group of each row in the picture; per group the mask is set and one
      latched byte copied. With a colour, every group is written in that colour instead (silhouette).
    FrameInfo 1 or 3  CPU sprite: four planes of Wd * Ht pixels plus one spare byte, $FE transparent (3, the font glyphs,
      are drawn as 1). With colour 0 or $35 inside the window the compiled code runs (AX = $11 rotated by Mode: the map
      mask of the first plane);
      otherwise four passes start at plane Mode (the plane of the first pixel) and carry into the next byte column after
      plane 3, storing pixels with the plane mask, or the silhouette colour.
  Clipping on the left or right uses the counter pair CH:CL = Swap(columns to cut) + Wd: a pixel is written once CH has
  counted below zero (left cut) or while it has not (right cut). The rows are cut at the top by skipping Y * Wd source bytes
  and at the bottom by Ht. Colour $35 (the hero's hurt blink and speed boost, QueueBird) selects the graphics controller
  function XOR with set/reset $3F and bit mask $0F and loads the latches from video byte $52 for the entry, and afterwards
  restores function 0 and bit mask $FF. LoadLevel stores $20 at video byte $52, so each pixel is XORed with that
  latch in its low four bits and takes its high four bits from it: the colour becomes $20 + (pixel and $0F), a
  recolouring into the $20 range that keeps the sprite's shading, not a flat silhouette. Frames from
  BonusFontBase up are glyphs that only DrawFontGlyph draws. }
procedure DrawEntry(N: Integer);
label
  Done;
var
  Spr: Word;
  Src: Word;
  Dst: Word;
  Info: Word;
  SrcSeg: Word;
  MSeg, MOfs: Word;
  Skip: Word;
  Count: Word;
  X, Y: Integer;
  P, Wd, Ht: Byte;
  Rows: Word;
  Plane0: Word;
  Color, Tag: Byte;
  Stride: Word;
  Unused: Integer;  { keeps frame size }
  Code: Pointer;
begin
  with DrawQueue[N] do
  begin
    if Mode >= dmSkip then
      case Mode of
        dmSkyOrb:
          begin
            DrawSkyOrb(N);
            Exit;
          end;
        dmBlockPacked:
          begin
            DrawBlockPacked(N);
            Exit;
          end;
        dmBlockKeyed:
          begin
            DrawBlockKeyed(N);
            Exit;
          end;
        dmTile:
          begin
            DrawTileToPages(N);
            Exit;
          end;
        dmSkyBlock:
          begin
            DrawSkyBlock(N);
            Exit;
          end;
        dmMirrorA, dmMirrorB:
          begin
            DrawMirrorStrip(N);
            Exit;
          end;
        dmNoSpan: SpanPages[FrameParity * 128 + N].BackOfs := 0;
        dmSkip: Exit;
      end;
    X := PosX - ScrollCol;
    Y := PosY - ScrollY;
    Spr := SprNo;
    Tag := Mode;
    Color := Attr and $7F;
  end;
  if Spr > $124 then Exit;
  Wd := FrameWidth[Spr];
  Ht := FrameHeight[Spr];
  if (Wd + X <= 0) or ((FrameData[Spr] = nil) and (FrameRowTab[Spr] = nil)) or (Y >= WindowRows) or (X > ClipRight) or
    (Ht + Y <= 0) or (Wd = 0) or (Ht = 0) then Exit;
  Dst := VisPageOfs + X + Mul84[Y];
  Info := FrameInfo[Spr];
  if (Info >= SpriteVideo) and (Color = 0) and (Y >= 0) and (Ht + Y < RingRows) and (X >= -2) and
    (Wd + X < ClipRight + 2) then
  begin
    Code := FrameCode[Spr];
    if Code <> nil then
    begin
      asm
        push ds
        mov ax,SegA000
        mov es,ax
        mov ds,ax
        mov cx,53h
        mov di,Dst
        mov dx,VgaSeqIndex
        mov al,2
        out dx,al
        inc dx
        mov ax,1
        call Code
        pop ds
      end;
      Exit;
    end;
  end;
  if Info = 3 then Info := 1;
  if (Info = 1) and ((Color = 0) or (Color = $35)) then
  begin
    if Color = $35 then
      asm
        mov dx,VgaGcIndex
        mov ax,GcRotateXor
        out dx,ax
        mov ax,GcSetReset3F
        out dx,ax
        mov ax,GcBitMaskLow
        out dx,ax
        mov es,SegA000
        mov al,es:[52h]
      end;
    if (Y >= 0) and (Ht + Y < RingRows) and (X >= -2) and (Wd + X < ClipRight + 2) then
    begin
      Code := FrameCode[Spr];
      if Code <> nil then
      begin
        asm
          mov dx,VgaGcIndex
          mov ax,GcModeCpuWrite
          out dx,ax
          push ds
          mov ax,SegA000
          mov ds,ax
          mov di,Dst
          add di,80h
          mov si,di
          mov dx,VgaSeqIndex
          mov al,2
          out dx,al
          inc dx
          mov cl,Tag
          mov ax,11h
          rol ax,cl
          out dx,al
          cld
          call Code
          pop ds
          mov dx,VgaGcIndex
          mov ax,GcModeLatchCopy
          out dx,ax
        end;
        goto Done;
      end;
    end;
  end;
  if Spr >= BonusFontBase then Exit;
  SrcSeg := Seg(FrameData[Spr]^);
  Src := Ofs(FrameData[Spr]^);
  Skip := RowBytes - Wd;
  if (Color > 0) and (Info > 3) then
  begin
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeCpuWrite
      out dx,ax
    end;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := VisPageOfs + X;
    end;
    if Ht + Y >= WindowRows then Ht := WindowRows - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @Row:
        mov cx,Count
      @Pixel:
        lodsb
        and al,al
        je @Skip
        out dx,al
        and ch,ch
        jns @Skip
        mov es:[di],bl
      @Skip:
        dec ch
        inc di
        dec cl
        jne @Pixel
        add di,Skip
        dec ah
        jne @Row
        pop ds
      end;
    end
    else if Wd + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + Wd;
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @Row:
        mov cx,Count
      @Pixel:
        lodsb
        and al,al
        je @Skip
        out dx,al
        and ch,ch
        js @Skip
        mov es:[di],bl
      @Skip:
        dec ch
        inc di
        dec cl
        jne @Pixel
        add di,Skip
        dec ah
        jne @Row
        pop ds
      end;
    end
    else
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @Row:
        mov cl,Wd
      @Pixel:
        lodsb
        and al,al
        je @Skip
        out dx,al
        mov es:[di],bl
      @Skip:
        inc di
        dec cl
        jne @Pixel
        add di,Skip
        dec ah
        jne @Row
        pop ds
      end;
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeLatchCopy
      out dx,ax
    end;
  end
  else if (Color > 0) and (Color <> $35) and (Info = 1) and (Tag < 4) then
  begin
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeCpuWrite
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := VisPageOfs + X;
    end;
    if Ht + Y >= WindowRows then Ht := WindowRows - Y;
    Rows := Ht;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          jns @Skip
          mov es:[di],ah
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec bp
          jne @Row
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          js @Skip
          mov es:[di],ah
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec bp
          jne @Row
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,Wd
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @Row:
          mov cl,dl
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          mov es:[di],ah
        @Skip:
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec bp
          jne @Row
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeLatchCopy
      out dx,ax
    end;
  end
  else if (Info = 1) and (Tag < 4) then
  begin
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeCpuWrite
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := VisPageOfs + X;
    end;
    if Ht + Y >= WindowRows then Ht := WindowRows - Y;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          jns @Skip
          mov es:[di],al
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec ah
          jne @Row
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          js @Skip
          mov es:[di],al
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec ah
          jne @Row
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,Wd
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @Row:
          mov cl,dl
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          mov es:[di],al
        @Skip:
          inc di
          dec cl
          jne @Pixel
          add di,bx
          dec ah
          jne @Row
          pop ds
        end;
        Inc(Src, Stride);
      end;
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeLatchCopy
      out dx,ax
    end;
  end
  else if Info = 1 then
  begin
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeCpuWrite
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := VisPageOfs + X;
    end;
    if Ht + Y >= WindowRows then Ht := WindowRows - Y;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          jns @Skip
          mov es:[di],al
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,Skip
          dec ah
          jne @Row
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,VgaSeqData
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
        @Row:
          mov cx,dx
        @Pixel:
          lodsb
          cmp al,0FEh
          je @Skip
          and ch,ch
          js @Skip
          mov es:[di],al
        @Skip:
          dec ch
          inc di
          dec cl
          jne @Pixel
          add di,Skip
          dec ah
          jne @Row
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end;
    asm
      mov dx,VgaGcIndex
      mov ax,GcModeLatchCopy
      out dx,ax
    end;
  end
  else
  begin
    if FrameRowTab[Spr] = nil then Exit;
    MSeg := Seg(FrameRowTab[Spr]^);
    MOfs := Ofs(FrameRowTab[Spr]^);
    if Y < 0 then
    begin
      Inc(Info, MemW[MSeg:MOfs + (-Y) shl 1]);
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := VisPageOfs + X;
    end;
    if Ht + Y >= WindowRows then Ht := WindowRows - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bx,Src
        mov si,Info
        mov es,SrcSeg
        mov ah,Ht
      @Row:
        mov cx,Count
      @Clipped:
        and ch,ch
        js @Visible
        cmp byte ptr es:[bx],0
        je @SkipClipped
        inc si
      @SkipClipped:
        dec ch
        inc di
        inc bx
        dec cl
        jne @Clipped
        add di,Skip
        dec ah
        jne @Row
        jmp @Out
      @Visible:
        mov al,es:[bx]
        and al,al
        je @SkipVisible
        out dx,al
        lodsb
        mov [di],al
      @SkipVisible:
        inc di
        inc bx
        dec cl
        jne @Visible
        add di,Skip
        dec ah
        jne @Row
      @Out:
        pop ds
      end;
    end
    else if Wd + X > ClipRight then
    begin
      Count := Swap(Lo(ClipRight - X)) + Wd;
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bx,Src
        mov si,Info
        mov ax,SrcSeg
        mov es,ax
      @Row:
        mov cx,Count
      @Pixel:
        mov al,es:[bx]
        and al,al
        je @Skip
        mov ah,[si]
        inc si
        and ch,ch
        js @Skip
        out dx,al
        mov [di],ah
      @Skip:
        dec ch
        inc di
        inc bx
        dec cl
        jne @Pixel
        add di,Skip
        dec Ht
        jne @Row
        pop ds
      end;
    end
    else
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,VgaSeqData
        mov bx,Src
        mov si,Info
        mov es,SrcSeg
        mov ah,Ht
      @Row:
        mov cl,Wd
      @Pixel:
        mov al,es:[bx]
        and al,al
        je @Skip
        out dx,al
        lodsb
        mov [di],al
      @Skip:
        inc di
        inc bx
        dec cl
        jne @Pixel
        add di,Skip
        dec ah
        jne @Row
        pop ds
      end;
  end;
Done:
  if Color = $35 then
    asm
      mov dx,VgaGcIndex
      mov ax,GcRotateNone
      out dx,ax
      mov ax,GcBitMaskAll
      out dx,ax
    end;
end;

{ Queues the text S of the bonus font (BonusFontBase + glyph: letters 0..25, digits $1A.., '%' $24) centred on the
  screen, y = Y pixels below the top of the window, as overlay entries (drawn after the foreground tiles). Characters
  without a glyph leave a gap of 4 byte columns. The glyph widths are summed first, then the entries are queued left to
  right, pan-corrected with Mode := ScrollX and 3. }
procedure QueueCenteredText(Y: Integer; S: string);
var
  Idx, I, Unused: Integer;
  X: Word;
  Row: Integer;
begin
  X := 0;
  Row := ScrollY + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      S[I] := #$64;
      Inc(X, 4);
      Continue;
    end;
    S[I] := Chr(Idx);
    Inc(X, FrameWidth[BonusFontBase + Idx]);
  end;
  X := (ScrollX shr 2) + ($28 - X shr 1);
  for I := 1 to Length(S) do
  begin
    if S[I] = #$64 then
      Inc(X, 4)
    else
      with DrawQueue[DrawQueueLen] do
      begin
        Idx := Ord(S[I]) + BonusFontBase;
        SprNo := Idx;
        PosX := X;
        Inc(X, FrameWidth[Idx]);
        PosY := Row;
        Mode := ScrollX and 3;
        Inc(DrawQueueLen);
      end;
  end;
end;

{ Queues S in the bonus font right-aligned: X = screen pixel column of the right edge, Y = pixel row, both from the
  window's top left corner; glyphs are placed right to left. As QueueCenteredText for the glyph set; used by the results
  tally. }
procedure QueueValueRight(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (ScrollX + X) shr 2;
  Row := ScrollY + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Dec(Col, 4);
      Continue;
    end;
    Idx := BonusFontBase + Idx;
    Dec(Col, FrameWidth[Idx]);
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := Idx;
      PosX := Col;
      PosY := Row;
      Mode := ScrollX and 3;
    end;
    Inc(DrawQueueLen);
  end;
end;

{ Draws one bonus-font glyph immediately (not queued) with its compiled code: X in byte columns and Y in pixel rows of
  the level, Plane = first plane (pixel pan 0..3), on the display page. Frames outside BonusFontBase..$124 or without
  code are ignored. }
procedure DrawFontGlyph(X, Y: Integer; Idx: Integer; Plane: Word);
var
  Ofs: Word;
  Draw: Pointer;
begin
  if (Idx > $124) or (Idx < BonusFontBase) then Exit;
  Draw := FrameCode[Idx];
  if Draw = nil then Exit;
  X := X - ScrollCol;
  Y := Y - ScrollY;
  Ofs := VisPageOfs + X + Mul84[Y];
  asm
    mov dx,VgaGcIndex
    mov ax,GcModeCpuWrite
    out dx,ax
    push ds
    mov es,SegA000
    mov ds,SegA000
    mov di,Ofs
    add di,80h
    mov si,di
    mov dx,VgaSeqData
    mov cl,byte ptr Plane
    and cl,3
    mov ax,11h
    rol ax,cl
    out dx,al
    call dword ptr Draw
    pop ds
  end;
end;

{ Draws the left-aligned text S of the results screen with DrawFontGlyph at X, Y (pixels from the window's top left);
  digits appear as glyph $23, characters without a glyph as a 4-column gap. Called every frame by DrawResultsScreen. }
procedure DrawResultLabel(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (ScrollX + X) shr 2;
  Row := ScrollY + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      Idx := $23
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Inc(Col, 4);
      Continue;
    end;
    Idx := BonusFontBase + Idx;
    DrawFontGlyph(Col, Row, Idx, ScrollX and 3);
    Inc(Col, FrameWidth[Idx]);
  end;
end;

{ Draws S right-aligned (right edge X, row Y, pixels) with DrawFontGlyph, glyphs right to left: the numbers of the results
  screen. See QueueValueRight for the queued variant used while the numbers count up. }
procedure DrawResultValue(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (ScrollX + X) shr 2;
  Row := ScrollY + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Dec(Col, 4);
      Continue;
    end;
    Idx := BonusFontBase + Idx;
    Dec(Col, FrameWidth[Idx]);
    DrawFontGlyph(Col, Row, Idx, ScrollX and 3);
  end;
end;

{ Blacks out the screen after a saved game was loaded: 65536 steps of a multiplicative sequence (ax := (ax + $2B0F) *
  $35C5) choose pseudo-random pixels (offset = ax shr 2, plane = ax and 3, at most $3ABC) and set them to colour $1F
  (black) in the panel and in the three pages of the ring. Not every pixel is hit (the sequence repeats). }
procedure PixelDissolve; assembler;
asm
  mov al,2
  mov dx,VgaSeqIndex
  out dx,al
  mov es,SegA000
  xor cx,cx
  mov bl,1Fh
  cld
@Pixel:
  add ax,2B0Fh
  mov dx,35C5h
  mul dx
  push ax
  push cx
  mov si,ax
  shr si,2
  cmp si,PageBytes
  jl @InRange
  mov si,PageBytes
@InRange:
  mov cx,ax
  and cl,3
  mov al,1
  shl al,cl
  mov dx,VgaSeqData
  out dx,al
  mov es:[si],bl
  mov es:[si+FirstPage],bl
  mov es:[si+RingLast],bl
  mov es:[si-7FB4h],bl
  pop cx
  pop ax
  loop @Pixel
end;

{$I-}

procedure LoadLevelMap(Ext, Num: Integer);
var
  Unused: Longint;
  Name, S1, S2: string;
  F: File;
begin
  Str(Ext, S1);
  if Length(S1) = 1 then
    S1 := '00' + S1
  else if Length(S1) = 2 then
    S1 := '0' + S1;
  Str(Num, S2);
  S2[0] := #1;
  Name := 'LEVEL' + S2 + '.' + S1;
  OpenFile(Name, F);
  SeekPos(F, $27);
  ReadRleChunk(F, LevelTiles^, $8000);
  Close(F);
end;

{ Starts a fade of the palette CurPal to the flat colour R, G, B (6-bit DAC values) in Steps + 1 steps (StartFade,
  advanced by StepFade each frame); the target FadePal is filled with 256 copies of the colour. Used for the flashes of
  pickups and warps (cyan, yellow) and the red fade of a death. }
procedure FadeToColor(Steps, R, G, B: Byte); assembler;
asm
  les di,FadePalPtr
  mov cx,100h
  cld
  mov al,R
  mov ah,G
  mov bl,B
@Fill:
  stosw
  mov es:[di],bl
  inc di
  dec cx
  jne @Fill
  mov di,offset FadePal
  push ds
  push di
  mov di,offset CurPal
  push ds
  push di
  mov al,Steps
  xor ah,ah
  push ax
  call StartFade
end;

{ TNT: six debris sparks around the hero, a screen shake (ShakeFrames = 10) and a bright palette flash. Every used
  actor with positive Hitpoints takes 2 hits (1 when it has only 1 left) and flashes (ActorHitTimer = 4). Actors that
  reach 0 die like shot ones (score, kill count, death spark, tile event cleared); IntelType 7 with Par17 > 0 restarts
  instead. }
procedure DetonateAllActors;
var
  I: Integer;
begin
  SpawnSpark(PlayerCol, PlayerY - $1E, DeathSparkAnim, $80);
  SpawnSpark(PlayerCol - 6, PlayerY - $A, DeathSparkAnim, $80);
  SpawnSpark(PlayerCol + 6, PlayerY - $A, DeathSparkAnim, $80);
  SpawnSpark(PlayerCol - 6, PlayerY + $A, DeathSparkAnim, $80);
  SpawnSpark(PlayerCol + 6, PlayerY + $A, DeathSparkAnim, $80);
  SpawnSpark(PlayerCol, PlayerY + $1E, DeathSparkAnim, $80);
  ShakeFrames := $A;
  I := 0;
  repeat
    if ActorUsed[I] and (ActorTab[I].Hitpoints > 0) then
      with ActorTab[I] do
      begin
        ActorHitTimer[I] := 4;
        Dec(Hitpoints);
        if Hitpoints > 0 then Dec(Hitpoints);
        if Hitpoints = 0 then
        begin
          if (IntelType = itSnake) and (Par17 > 0) then
          begin
            SpawnFxOnce(ActX, ActY, 1, 0, Par19);
            Dec(Par17);
            ActorUsed[I] := True;
            Hitpoints := EventDefs[EventNo].Hitpoints;
          end
          else
          begin
            if (Modifier = mdEnemy) or (IntelType = itScenery) or (Modifier = mdPlatform) then
            begin
              if (Facing < 0) and (DeathSparkL <> 0) then
                SpawnSpark(ActX, ActY, DeathSparkL, 0)
              else if (Facing >= 0) and (DeathSparkR <> 0) then
                SpawnSpark(ActX, ActY, DeathSparkR, 0)
              else
                SpawnSpark(ActX, ActY, DeathSparkAnim, 0);
              if IntelType <> itScenery then Inc(EnemiesKilled);
              Inc(PlayerScore, Score);
              ActorUsed[I] := False;
            end
            else
              SpawnSpark(ActX, ActY, DeathSparkAnim, 0);
            PlaySfxPan(Sample, ActX - ScrollCol);
            Hitpoints := -99;
            AnimFrame := 0;
            AnimTimer := 0;
            LevelTiles^[StartX][StartY] := LevelTiles^[StartX][StartY] and $80FF;
            if IntelType = itScenery then
            begin
              SavedBlockUsed[Par1B] := False;
              LevelTiles^[StartX][StartY] := Par16 + (LevelTiles^[StartX][StartY] and $FF00);
              BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
              with DrawQueue[DrawQueueLen] do
              begin
                SprNo := Par16;
                PosX := OrgX;
                PosY := OrgY;
                Mode := dmTile;
              end;
              Inc(DrawQueueLen);
            end
            else if (IntelType = itRoller) and (Par1B = 1) then
            begin
              Par1B := 0;
              ActorUsed[I] := True;
              Hitpoints := 1;
            end;
          end;
        end
        else if (IntelType = itScenery) and (Par17 <> 0) then
        begin
          BlockPtrs[Par1B + $F0] := BlockPtrs[Par17];
          Move(BlockMask[Par17], BlockMask[Par1B + $F0], 8);
          with DrawQueue[DrawQueueLen] do
          begin
            SprNo := Par17;
            PosX := OrgX;
            PosY := OrgY;
            Mode := dmTile;
          end;
          Inc(DrawQueueLen);
        end
        else
          SpawnSpark(ActX, ActY, DeathSparkAnim, 0);
      end;
    Inc(I);
  until I > $2F;
  MoveBytes(CurPal, FadePal, $300);
  asm
    les di,FadePalPtr
    mov cx,100h
    cld
  @1:
    mov al,es:[di]
    add al,0Fh
    shl al,1
    cmp al,3Fh
    jbe @2
    mov al,3Fh
  @2:
    stosb
    shr byte ptr es:[di],1
    inc di
    shr byte ptr es:[di],1
    inc di
    dec cx
    jne @1
    mov ax,3F3Fh
    mov cx,0C0h
  end;
  StartFade(@FadePal, @CurPal, $F);
  CheatFadeTimer := $E;
end;

{ Applies the pickup effect of actor A (event Modifier 1..$29) after adding its Score and playing its sample panned by
  the distance to the screen. The case is a BASM jump table (Modifier -> label); Modifiers 0, 6..8, $1C, $1D, $1F and $20
  do nothing here (Dflt). Par16/Par17 carry the pickup's parameter (seconds, warp tile, level numbers).
  A new ammo type becomes the current weapon only while the hero holds nothing but the blaster. }
procedure CollectPickup(var A: ActRec);
label
  GetInvincibility, GetCarrot, GetFullEnergy, GetExtraLife, GetHighJump, GetTimeBonus, GetCheckpoint, GetItem,
  GetFastFire, GetWarp, GetUnusedAmmo10, GetToaster15, GetRocket15, GetLauncher15, GetToaster2, GetRocket2,
  GetLauncher2, GetUnusedAmmo1, SetCostume0, SetCostume1, SetCostume2, SetCostume3, GetSpeedBoost, GetLevelEnd,
  GetTnt, GetShield1, GetBird, GetAirboard, GetShield4, GetBonusGem, DropAirboard, GetSpecial15, GetSpecial2,
  GetSecretExit, Dflt, Done;
var
  AccX, AccY, StepX, StepY, Unused: Integer;
  I, Cmd: Integer;
  Flag: Boolean;
begin
  with A do
  begin
    Inc(PlayerScore, Score);
    PlaySfxPan(Sample, ActX - ScrollCol);
    if Modifier <= $29 then
    begin
      Flag := False;
      if (Weapon = WeaponBlaster) and (WeaponAmmo[WeaponToaster] = 0) and (WeaponAmmo[WeaponRocket] = 0) and
        (WeaponAmmo[WeaponLauncher] = 0) and (WeaponAmmo[WeaponLevelSpecific] = 0) then
        Flag := True;
      Cmd := Modifier;
      asm
        mov bx,Cmd
        add bx,bx
        jmp word ptr cs:[bx+offset @Tab]
      @Tab:
        dw offset Dflt
        dw offset GetInvincibility
        dw offset GetCarrot
        dw offset GetFullEnergy
        dw offset GetExtraLife
        dw offset GetHighJump
        dw offset Dflt
        dw offset Dflt
        dw offset Dflt
        dw offset GetTimeBonus
        dw offset GetCheckpoint
        dw offset GetItem
        dw offset GetFastFire
        dw offset GetWarp
        dw offset GetUnusedAmmo10
        dw offset GetToaster15
        dw offset GetRocket15
        dw offset GetLauncher15
        dw offset GetToaster2
        dw offset GetRocket2
        dw offset GetLauncher2
        dw offset GetUnusedAmmo1
        dw offset SetCostume0
        dw offset SetCostume1
        dw offset SetCostume2
        dw offset SetCostume3
        dw offset GetSpeedBoost
        dw offset GetLevelEnd
        dw offset Dflt
        dw offset Dflt
        dw offset GetTnt
        dw offset Dflt
        dw offset Dflt
        dw offset GetShield1
        dw offset GetBird
        dw offset GetAirboard
        dw offset GetShield4
        dw offset GetBonusGem
        dw offset DropAirboard
        dw offset GetSpecial15
        dw offset GetSpecial2
        dw offset GetSecretExit
      end;
      GetInvincibility:
        begin
          InvincibleTime := Par16 * 60;
          InvincibleWarnSfx := Sample;
        end;
        goto Done;
      GetCarrot:
        begin
          Inc(PlayerEnergy, 8);
          if MaxEnergy < PlayerEnergy then PlayerEnergy := MaxEnergy;
        end;
        goto Done;
      GetFullEnergy:
        PlayerEnergy := MaxEnergy;
        goto Done;
      GetExtraLife:
        Inc(LivesLeft);
        goto Done;
      GetHighJump:
        Dec(JumpPower);
        goto Done;
      GetTimeBonus:
        begin
          if TimeLeft < $21B then
            Inc(TimeLeft, $3C)
          else
            TimeLeft := $257;
          MsgRow := -$14;
        end;
        goto Done;
      GetCheckpoint:
        begin
          CheckpointCamX := ScrollX;
          CheckpointCamY := ScrollY;
          CheckpointX := ActX shl 2;
          CheckpointY := ActY - $28;
        end;
        goto Done;
      GetItem:
        Inc(ItemsCollected);
        goto Done;
      GetFastFire:
        if FastFire then
        begin
          if FireInterval > 6 then Dec(FireInterval);
        end
        else
        begin
          FireInterval := $F;
          FastFire := True;
        end;
        goto Done;
      GetWarp:  { not reached: HeroVsActors handles Modifier $0D itself before CollectPickup is called }
        begin
          CheatFadeTimer := $F;
          FadeToColor($F, 0, $3F, $3F);
          WarpTargetFound := True;
          WarpTargetX := Par16 shl 5;
          WarpTargetY := Par17 shl 5;
        end;
        goto Done;
      GetUnusedAmmo10:
        Inc(WeaponAmmo[WeaponUnused], $A);
        goto Done;
      GetToaster15:
        begin
          if Flag then Weapon := WeaponToaster;
          Inc(WeaponAmmo[WeaponToaster], $F);
        end;
        goto Done;
      GetRocket15:
        begin
          if Flag then Weapon := WeaponRocket;
          Inc(WeaponAmmo[WeaponRocket], $F);
        end;
        goto Done;
      GetLauncher15:
        begin
          if Flag then Weapon := WeaponLauncher;
          Inc(WeaponAmmo[WeaponLauncher], $F);
        end;
        goto Done;
      GetToaster2:
        begin
          if Flag then Weapon := WeaponToaster;
          Inc(WeaponAmmo[WeaponToaster], 2);
        end;
        goto Done;
      GetRocket2:
        begin
          if Flag then Weapon := WeaponRocket;
          Inc(WeaponAmmo[WeaponRocket], 2);
        end;
        goto Done;
      GetLauncher2:
        begin
          if Flag then Weapon := WeaponLauncher;
          Inc(WeaponAmmo[WeaponLauncher], 2);
        end;
        goto Done;
      GetUnusedAmmo1:
        Inc(WeaponAmmo[WeaponUnused]);
        goto Done;
      SetCostume0:
        begin
          MoveBytes(HeroAnimSets[0], HeroAnimTab, $58);
          if FlyMode = FlyAirboard then FlyMode := 0;
        end;
        goto Done;
      SetCostume1:
        begin
          MoveBytes(HeroAnimSets[1], HeroAnimTab, $58);
          FlyMode := FlyCostume;
        end;
        goto Done;
      SetCostume2:
        begin
          MoveBytes(HeroAnimSets[2], HeroAnimTab, $58);
          if FlyMode = FlyAirboard then FlyMode := 0;
        end;
        goto Done;
      SetCostume3:
        begin
          MoveBytes(HeroAnimSets[3], HeroAnimTab, $58);
          if FlyMode = FlyAirboard then FlyMode := 0;
        end;
        goto Done;
      GetSpeedBoost:
        begin
          if SpeedBoostTime = 0 then
          begin
            if SongLoaded then SetTempo(SongSpeed[2]);
            FadeToColor($F, 0, $3F, $3F);
            CheatFadeTimer := $A;
          end;
          if SpeedBoostTime <> $FA00 then SpeedBoostTime := Par16 * 60;
        end;
        goto Done;
      GetLevelEnd:
        StartLevelEnd(ActY - $64, ActX shl 2 - $94);
        goto Done;
      GetTnt:
        begin
          Inc(WeaponAmmo[WeaponTnt]);
          DeathSparkAnim := Par16;
        end;
        goto Done;
      GetShield1:
        ShieldOneHit := FlagOn;
        goto Done;
      GetBird:  { the bird's trail is laid from the pickup towards the hero; original bug: the 32 steps are divided by
                  64, so the trail ends about half way to the hero }
        if BirdState = 0 then
        begin
          BirdState := FlagOn;
          BirdTrailPos := $1F;
          ActX := ActX shl 2;
          StepX := PlayerX - ActX;
          AccX := 0;
          StepY := PlayerY - ActY;
          AccY := 0;
          for I := 0 to $1F do
          begin
            MemW[segscr[1]:$F000 + I * 4] := AccX div 64 + ActX;
            MemW[segscr[1]:$F002 + I * 4] := AccY div 64 + ActY;
            Inc(AccX, StepX);
            Inc(AccY, StepY);
          end;
        end;
        goto Done;
      GetAirboard:
        if FlyMode <> FlyCostume then FlyMode := FlyAirboard;
        goto Done;
      GetShield4:
        ShieldHits := 4;
        goto Done;
      GetBonusGem:  { only arms BonusWarp: the level goes on and ends as usual, but its tally ends with LevelResult 9 }
        begin
          PlaySfx(SfxBonusWarp);
          BonusWarp := True;
          FadeToColor($F, $3F, $3F, 0);
          CheatFadeTimer := $A;
        end;
        goto Done;
      DropAirboard:
        if (FlyMode <> 0) and (FlyMode <> FlyCostume) then
        begin
          FlyMode := 0;
          if FacingRight then
            SpawnFxLoop(PlayerCol, PlayerY + $1D, 1, 1, FlyAnimRight)
          else
            SpawnFxLoop(PlayerCol, PlayerY + $1D, -1, 1, FlyAnimLeft);
        end;
        goto Done;
      GetSpecial15:
        Inc(WeaponAmmo[WeaponLevelSpecific], $F);
        goto Done;
      GetSpecial2:
        Inc(WeaponAmmo[WeaponLevelSpecific], 2);
        goto Done;
      GetSecretExit:  { leaves at once, without the tally: next level Par16 of world Par17, LevelResult 5 }
        begin
          NextLevel := Par16;
          NextPlanet := Par17;
          LevelResult := 5;
          LevelEndTimer := $3C;
          FillBytes(FadePal, $300, 0);
          StartFade(@FadePal, @CurPal, 7);
          CheatFadeTimer := 6;
        end;
        goto Done;
      Dflt:
        goto Done;
    end;
  end;
Done:
end;

{ Hero against every used actor, once per frame (not while dying or during the end-of-level camera). Platforms
  (Modifier 6): the first one under the feet makes OnPlatform, snaps PlayerY to its top and sets PlatformSide
  (-1/0/1 = hero overhangs its left end / neither / right end). Other actors collide when the hero's animation box
  overlaps the actor's current frame box (AnimHitsBox) or when Hitpoints < 0 (a pickup that was shot, Hitpoints = -99:
  it is collected at any distance).
  With a shield (and no invincibility) a touched enemy (Modifier 0, not IntelType $15) loses one hitpoint per frame;
  at 0 it dies and the shield loses one hit; the hero is not hurt. Without a shield an enemy with Hitpoints > 0
  (Modifier 0 or 8) calls HurtHero. Otherwise Modifier decides: $0D warp, $1D and $2B springs (PlayerVy := the
  event's Facing), 7 no effect on touch (removed once shot), $1F water level trigger; any other value is a pickup
  (CollectPickup, then the actor is removed). Effects other than HurtHero need Hitpoints <= 0, so a pickup with
  Hitpoints > 0 must be shot first; a Modifier 0 actor with Hitpoints = 0 (unshootable) is taken as a pickup
  without effect (its Score and Sample apply, the slot is freed and the tile event cleared). Original bug: with a
  shield such an actor goes from 0 to -1; it then touches the hero at any distance and loses a hit point every frame
  until it wraps to +127. }
procedure HeroVsActors;
var
  Unused1, Unused2: Integer;  { keep frame size }
  I: Integer;
  V: Integer;
  X, Y, W: Integer;
  Unused3: Integer;  { keeps frame size }
  Unused4: Byte;  { keeps frame size }
  Hit: Boolean;
begin
  OnPlatform := False;
  SetAnimBox;
  for I := 0 to 47 do
    if ActorUsed[I] then
      with ActorTab[I] do
        if Modifier = mdPlatform then
        begin
          if OnPlatform then Continue;
          PlatformActor := I;
            with AnimDefs^[WalkL] do  { original bug: on the pass that starts the actor AnimFrame (0..30) is not yet
              reduced by Count, and Frames/OffX/OffY have 19 entries: this reads past them (HH94 has no platform) }
            begin
              X := OffX[AnimFrame] + ActX;
              Y := OffY[AnimFrame] + ActY;
              W := FrameWidth[Frames[AnimFrame]] - 2;
            end;
            if (PlayerCol + 6 > X) and (X + W > PlayerCol) and (Y + 5 > PlayerY) and (PlayerY + $1E > Y) then
              OnPlatform := True
            else
              OnPlatform := False;
            if OnPlatform then
            begin
              PlayerY := Y - $1D;
              if PlayerCol < X then
                PlatformSide := -1
              else if PlayerCol + 5 > X + W then
                PlatformSide := 1
              else
                PlatformSide := 0;
            end;
        end
        else
        begin
          if Hitpoints < 0 then
            Hit := True
          else if Facing < 0 then
            Hit := AnimHitsBox(WalkL, ActX, ActY, AnimFrame)
          else
            Hit := AnimHitsBox(WalkR, ActX, ActY, AnimFrame);
          if Hit then
          begin
            if (InvincibleTime = 0) and ((ShieldHits > 0) or (ShieldOneHit = FlagOn)) and
              (IntelType <> itScenery) and (Modifier = mdEnemy) then
            begin
              Dec(Hitpoints);
              if (Hitpoints = 0) and (Modifier <> mdBoss) then
              begin
                ActorHitTimer[I] := 4;
                Inc(PlayerScore, Score);
                ActorUsed[I] := False;
                Inc(EnemiesKilled);
                Hitpoints := -99;
                AnimTimer := 0;
                LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                if Facing < 0 then
                  AnimTimer := WalkL
                else
                  AnimTimer := WalkR;
                AnimTimer := AnimDefs^[AnimTimer].Frames[AnimFrame];
                if HeroSpeedX = 0 then
                  V := -Facing
                else if HeroSpeedX > 0 then
                  V := HeroSpeedX div 4 + 1
                else
                  V := HeroSpeedX div 4 + (-1);
                SpawnFxSprite(ActX, ActY, V, -1, AnimTimer);
                if ShieldHits > 0 then
                  Dec(ShieldHits)
                else if ShieldOneHit = FlagOn then
                  ShieldOneHit := 0;
                AnimTimer := 0;
                AnimFrame := 0;
                PlaySfxPan(Sample, ActX - ScrollCol);
              end;
            end
            else if (Hitpoints > 0) and ((Modifier = mdEnemy) or (Modifier = mdBoss)) then
              HurtHero
            else if Hitpoints <= 0 then
              case Modifier of
                mdWarp:  { the actor is not freed, plays no sound and keeps its tile event, so it acts again on every pass
                  of contact (Score is added each time) and each pass re-arms CheatFadeTimer: the jump to tile (Par16, Par17)
                  comes 15 passes after the last pass of contact. CollectPickup's GetWarp is not reached from here. }
                  begin
                    Inc(PlayerScore, Score);
                    CheatFadeTimer := $0F;
                    FadeToColor($0F, 0, $3F, $3F);
                    WarpTargetFound := True;
                    WarpTargetX := Par16 shl 5;
                    WarpTargetY := Par17 shl 5;
                  end;
                mdSpring:
                  begin
                    LookCounter := 0;
                    LookOffset := 0;
                    Par17 := 1;
                    PlayerVy := EventDefs[EventNo].Facing;
                    Dec(PlayerY, 4);
                    JumpActive := False;
                    KnockedBack := False;
                    IdleTimer := 0;
                    PlaySfx(Sample);
                    if Par1B = 1 then
                    begin
                      LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                      Hitpoints := -99;
                      ActorUsed[I] := False;
                    end;
                  end;
                mdBounce:
                  begin
                    LookCounter := 0;
                    LookOffset := 0;
                    PlayerVy := EventDefs[EventNo].Facing;
                    Dec(PlayerY, 4);
                    JumpActive := False;
                    KnockedBack := False;
                    IdleTimer := 0;
                    PlaySfx(Sample);
                  end;
                mdNothing:
                  if Hitpoints < 0 then
                  begin
                    LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                    ActorUsed[I] := False;
                  end;
                mdWaterValve:  { WaterBase is $8A6 in a level without water: then nothing happens. Otherwise it eases
                  to the actor's ActY (the surface WaterLevel = WaterBase + 16 + wave); only the water themes follow it }
                  if WaterBase < $7FF then
                  begin
                    LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                    Hitpoints := -99;
                    ActorUsed[I] := False;
                    if (Facing < 0) and (DeathSparkL <> 0) then
                      SpawnSpark(ActX, ActY, DeathSparkL, 0)
                    else if (Facing >= 0) and (DeathSparkR <> 0) then
                      SpawnSpark(ActX, ActY, DeathSparkR, 0);
                    PlaySfxPan(Sample, ActX - ScrollCol);
                    if FxAnim <> 0 then SpawnFxRise(ActX, ActY, FxAnim);
                    WaterTarget := ActY;
                  end;
              else
                if Modifier <> mdBoss then
                begin
                  LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                  Hitpoints := -99;
                  ActorUsed[I] := False;
                  if (Facing < 0) and (DeathSparkL <> 0) then
                    SpawnSpark(ActX, ActY, DeathSparkL, 0)
                  else if (Facing >= 0) and (DeathSparkR <> 0) then
                    SpawnSpark(ActX, ActY, DeathSparkR, 0);
                  if FxAnim <> 0 then SpawnFxRise(ActX, ActY, FxAnim);
                  CollectPickup(ActorTab[I]);
                end;
              end;
          end;
        end;
end;

{ Queues the hero's sprites for this frame and runs the death / respawn bookkeeping (movement and animation choice are in
  PlayLevel). Order: walking frame advance (every FrameDivTab[|HeroSpeedX|] passes), airboard sprite and its bobbing,
  trail record (8 positions, used by the speed-boost afterimages), then exactly one of: end-of-level or respawn pose,
  dying (DeathTimer, DeathFrame animation), blinking when hurt (every 3 passes of 6), speed-boost afterimages (1 trail
  copy at DetailLevel 2, 2 below it), ice sliding jitter, normal. Then the HurtTimer, SpeedBoostTime countdowns, energy <
  0 starts the death (DeathTimer := $78), the time-up message and, on Hard and Turbo only, a death at TimeLeft = 0
  (CamMode 0; it costs one life and does not end the game), and when DeathTimer expires: Game over (LivesLeft < 0) or
  reload of the level state with the loss of ammo, costume, bird, shield, fast fire; RespawnTimer = 31 passes. Dying:
  every pass re-arms DeathTimer to $78 until DeathFrame (one step per 8 ticks) has reached the animation's Count, then
  sets it to 1, so the death lasts about 8 * Count passes and a knockback restarts it. Wind, movement and physics keep
  running while dying and during the 31 respawn passes (PlayLevel forces the speeds to 0 while DeathTimer > 0).
  HeroVsActors is not run while DeathTimer > 0, so OnPlatform and PlatformDX/DY keep their last values. Original bug: a
  fall below the map (PlayerY > $7FF) sets DeathTimer to 0 and PlayerY to $7FF; when tile row 0 of that column is free
  (CellFree wraps y), the falling loop in PlayLevel arms DeathTimer := $3C again, so a second life may be lost after the
  respawn (STRONG from the code, not run). }
procedure UpdateHero;
var
  Unused1, Unused2: Integer;  { keep frame size }
  PY: Integer;
  J: Integer;
  K: Integer;
  Attr: Integer;
  Over: Integer;
begin
  if GameTick mod FrameDivTab[Abs(HeroSpeedX)] = 0 then Inc(PlayerFrame);
  if SpeedBoostTime = $FA00 then
    Attr := $35
  else
    Attr := 0;
  HeroQueueIdx := DrawQueueLen;
  Over := 0;
  if (FlyMode = FlyAirboard) and (PlayerY < WaterLevel) then
  begin
    PY := PlayerY - BobTab[GameTick and $FF];
    if PY < 0 then PY := 0;
    if FacingRight then
      Over := FlyAnimRight
    else
      Over := FlyAnimLeft;
    QueueAnim(Over, PlayerCol, PY + $1D, GameTick and $FF, PlayerX and 3, Attr);
  end
  else
    PY := PlayerY;
  Inc(HeroTrailIdx);
  HeroTrailIdx := HeroTrailIdx and 7;
  with HeroTrail[HeroTrailIdx] do
  begin
    TX := PlayerX;
    TY := PY;
  end;
  if ((LevelEndTimer > 0) and (LevelResult = 0)) or (RespawnTimer > 0) then
  begin
    QueueAnim(HeroAnimTab[HeroDie], PlayerCol, PY, AnimDefs^[HeroAnimTab[HeroDie]].Count - 1, PlayerX and 3, 0);
    Exit;
  end;
  { World $21 only (hard-coded): under water, every 64th pass one bubble (actor from event $12) leaves the hero's mouth
    side; once IdleTimer is above IdleLimit it is reset and one time in ten a burst of 16 bubbles comes instead. }
  if (WorldNo = $21) and (PlayerY > WaterLevel) and (GameTick and $3F = 0) then
  begin
    K := -1;
    repeat
      Inc(K);
      if K > 47 then Break;
    until not ActorUsed[K];
    if K <= 47 then
    begin
      K := PlayerCol - SinMul(8, GameTick shl 4 + K shl 7 + PlayerY - $1E) div 4;
      if IdleTimer > IdleLimit then
      begin
        IdleTimer := 0;
        if Random(10) = 0 then
          for J := 0 to 15 do
            if FacingRight then
              SpawnActor($12, K + 2 + Random(2), PlayerY - $14 + Random(10), HeroSpeedX)
            else
              SpawnActor($12, K + 2 + Random(2), PlayerY - $14 + Random(10), HeroSpeedX);
      end
      else if FacingRight then
        SpawnActor($12, K + 8, PlayerY - $1E, HeroSpeedX)
      else
        SpawnActor($12, K, PlayerY - $1E, HeroSpeedX);
    end;
  end;
  if (DeathTimer > 0) or (RespawnTimer > 0) then
  begin
    if KnockedBack then
    begin
      QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, Attr);
      DeathTimer := $78;
      DeathFrame := 0;
    end
    else
    begin
      QueueAnim(HeroAnimTab[HeroDie], PlayerCol, PY, DeathFrame, PlayerX and 3, Attr);
      if GameTick and 7 = 0 then Inc(DeathFrame);
      if AnimDefs^[HeroAnimTab[HeroDie]].Count <= DeathFrame then
      begin
        if DeathTimer = 0 then
          DeathFrame := AnimDefs^[HeroAnimTab[HeroDie]].Count
        else
          DeathTimer := 1;
      end
      else
        DeathTimer := $78;
    end;
  end
  else if (HeroHurt or ((HurtTimer > 0) and (not KnockedBack))) and (MaxEnergy > PlayerEnergy) then
  begin
    if GameTick mod 6 < 3 then
      QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, Attr)
    else
      QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, $35);
  end
  else if SpeedBoostTime > 0 then
  begin
    if DetailLevel = 2 then
    begin
      with HeroTrail[(HeroTrailIdx - 2) and 7] do
      begin
        QueueAnim(HeroAnim, (PlayerX + TX) shr 3, (PY + TY) shr 1, PlayerFrame, (PlayerX + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (PlayerX + TX) shr 3, (PY + TY) shr 1 + $1D, GameTick and $FF, (PlayerX + TX) and 3,
            Attr);
      end;
      QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, Attr);
    end
    else
    begin
      with HeroTrail[(HeroTrailIdx - 4) and 7] do
      begin
        QueueAnim(HeroAnim, (PlayerX + TX) shr 3, (PY + TY) shr 1, PlayerFrame, (PlayerX + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (PlayerX + TX) shr 3, (PY + TY) shr 1 + $1D, GameTick and $FF, (PlayerX + TX) and 3,
            Attr);
      end;
      with HeroTrail[(HeroTrailIdx - 2) and 7] do
      begin
        QueueAnim(HeroAnim, (PlayerX + TX) shr 3, (PY + TY) shr 1, PlayerFrame, (PlayerX + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (PlayerX + TX) shr 3, (PY + TY) shr 1 + $1D, GameTick and $FF, (PlayerX + TX) and 3,
            Attr);
      end;
      QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, Attr);
    end;
  end
  else if (SlideMode <> 0) and not IdleAnimActive and (HeroSpeedX = 0) and (HeroSpeedY = 0) then
  begin
    LoopIdx := PlayerX + GameTick shr 1 and 1;
    QueueAnim(HeroAnim, LoopIdx shr 2, PY, PlayerFrame, LoopIdx and 3, Attr);
  end
  else
    QueueAnim(HeroAnim, PlayerCol, PY, PlayerFrame, PlayerX and 3, Attr);
  if HurtTimer > 0 then
  begin
    Dec(HurtTimer);
    if HurtTimer < $3C then KnockedBack := False;
  end;
  if (SpeedBoostTime > 0) and (SpeedBoostTime < $FA00) then
  begin
    Dec(SpeedBoostTime);
    if (SpeedBoostTime = 0) and SongLoaded then SetTempo(SongSpeed[0]);
  end;
  HeroHurt := False;
  if PlayerEnergy < 0 then
  begin
    PlayerEnergy := 0;
    if DeathTimer = 0 then DeathTimer := $78;
  end;
  if (DifficultyLevel >= DifficultyHard) and (CamMode = 0) and (TimeLeft < $3C) then
  begin
    if TimeLeft = 0 then
    begin
      if DeathTimer = 0 then
      begin
        DeathTimer := $78;
        DeathFrame := 0;
      end;
      MsgRow := $53;
      MsgTimer := $1E;
      MsgText := 'TIME UP';
    end
    else if TimeLeft > 0 then
    begin
      Str(TimeLeft, MsgText);
      if Length(MsgText) = 1 then MsgText := '0' + MsgText;
      MsgRow := 10;
      MsgTimer := $FF;
    end;
  end;
  if DeathTimer > 0 then
  begin
    Dec(DeathTimer);
    if FeetFree then Inc(PlayerY);
    if PlayerY > $7FF then
    begin
      DeathTimer := 0;
      PlayerY := $7FF;
    end;
    if DeathTimer = 0 then
    begin
      Dec(LivesLeft);
      if LivesLeft < 0 then
      begin
        LevelResult := 0;
        LevelEndTimer := $2D;
        FlyMode := 0;
        FillBytes(FadePal, $300, 0);
        StartFade(@FadePal, @CurPal, $1F);
      end
      else
      begin
        if SoundReady and not SpeakerOnly then SongPlaying := True;
        if (SpeedBoostTime > 0) and SongLoaded then SetTempo(SongSpeed[0]);
        ClearActors;
        LoadLevelMap(WorldNo, LevelNo);
        MoveBytes(HeroAnimSets, HeroAnimTab, $58);
        BossEnergy := 0;
        InvincibleTime := 0;
        FillBytes(SparkTab, $600, 0);
        FastFire := False;
        FireInterval := $0F;
        WaterBase := WaterBaseInit;
        WaterTarget := WaterBase;
        PlayerEnergy := MaxEnergy;
        SpeedBoostTime := 0;
        BirdState := 0;
        if FlyMode = FlyAirboard then FlyMode := 0;
        ShieldHits := 0;
        EnemiesKilled := 0;
        ItemsCollected := 0;
        LookOffset := 0;
        FacingRight := True;
        JumpPower := SavedJumpPower;
        MsgRow := -$1E;
        MsgText := '';
        BonusWarp := False;
        IdleTimer := 0;
        FillChar(WeaponAmmo, $10, 0);
        Weapon := WeaponBlaster;
        LoadPortrait(0);
        if DeathFadeKind = 1 then
          FadeToColor($1F, $3F, 0, 0)
        else
        begin
          FillBytes(FadePal, $300, 0);
          StartFade(@FadePal, @CurPal, $1F);
        end;
        RespawnTimer := $1F;
        TimeLeft := TimeLimit;
      end;
    end;
  end;
end;

{ Starts the actor for the event number in tile (X, Y) when that cell enters the window around the screen
  (columns -4..+12, rows -2..+8 of the scroll position), at most once per cell (EventSpawned). Event numbers 0 and
  $7A..$7F are map markers, not actors. Difficulty codes: 0..2 = from that level upwards; 3 = Easy and Turbo,
  4 = Normal only, 5 = Easy and Normal (the odd Easy+Turbo reading of 3 follows from the tests below). IntelType
  $15 = destructible tile (the tile is swapped for a private block copy), $1C = bridge, $19, $25, $26, $28 and
  $2D never start here ($25/$26 are the tube effect read by CheckPlayerTiles). Others start on a random frame. }
procedure ActivateTileEvent(X, Y: Integer);
label
  Spawn;
var
  Ev: Byte;
  I: Integer;
  Unused1, Unused2, Unused3, Unused4: Integer;
begin
  if (X < 0) or (X > $FF) or (Y < 0) or (Y > $3F) then Exit;
  Ev := Hi(LevelTiles^[X][Y]) and $7F;
  if (Ev = 0) or (Ev >= EventOneWayTile) then Exit;
  with EventDefs[Ev] do
  begin
    if (EventDefs[Ev].Difficulty = 3) and (DifficultyLevel = DifficultyEasy) then
      goto Spawn
    else if (EventDefs[Ev].Difficulty = 4) and (DifficultyLevel = DifficultyNormal) then
      goto Spawn
    else if (DifficultyLevel < DifficultyHard) and (EventDefs[Ev].Difficulty = 5) then
      goto Spawn
    else if EventDefs[Ev].Difficulty > DifficultyLevel then Exit;
  Spawn:
    if EventDefs[Ev].IntelType in [itWindZone, itTubeOpen..itTubeClosed, itXray, itMergeTile] then Exit;
  end;
  if EventSpawned^[X][Y] <> 0 then Exit;
  I := -1;
  repeat
    Inc(I);
    if I > $2F then Break;
  until not ActorUsed[I];
  if I > $2F then Exit;
  EventSpawned^[X][Y] := 1;
  ActorUsed[I] := True;
  MoveBytes(EventDefs[Ev], ActorTab[I], 32);
  with ActorTab[I] do
    if IntelType = itScenery then
    begin
      I := -1;
      repeat
        Inc(I);
      until not SavedBlockUsed[I] or (I > $F);
      if I > $F then
      begin
        { original bug: I is now the block index 16, not the new actor's slot: slot 16 is freed (possibly a live actor),
          the new actor stays used with the template's position and EventSpawned returns to 0 (leaks again on re-entry) }
        EventSpawned^[X][Y] := 0;
        ActorUsed[I] := False;
        Exit;
      end;
      SavedBlockUsed[I] := True;
      Par1A := LevelTiles^[X][Y] and $FF;
      SavedBlockPtr[I] := BlockPtrs[Par1A];
      BlockPtrs[I + $F0] := BlockPtrs[Par1A];
      LevelTiles^[X][Y] := (I + $F0) + (LevelTiles^[X][Y] and $FF00);
      MoveBytes(BlockMask[Par1A], BlockMask[I + $F0], 8);
      OrgX := X shl 3;
      OrgY := Y shl 5;
      ActX := OrgX;
      ActY := OrgY;
      StartX := X;
      StartY := Y;
      Par1B := I;
    end
    else if IntelType = itBridge then
    begin
      ActX := X shl 3;
      ActY := Y shl 5 + $20 - AnimDefs^[WalkL].FootOfs;
      StartX := X;
      StartY := Y;
      OrgX := X shl 3;
      OrgY := Y shl 5;
      StartBridge(I);
    end
    else
    begin
      PlatformActor := I;
      AnimFrame := Random(31);  { the animation step starts anywhere in 0..30, even past the animation's Count }
      I := AnimDefs^[WalkL].Frames[AnimFrame mod AnimDefs^[WalkL].Count];
      OrgX := X shl 3;
      OrgY := Y shl 5;
      ActX := OrgX;
      ActY := OrgY + $20 - AnimDefs^[WalkL].FootOfs;
      StartX := X;
      StartY := Y;
    end;
end;

{ Starts the actors of every tile in the activation window around the current scroll position. }
procedure InitTileWindow;
var
  X, Y: Integer;
begin
  WinCol := ScrollCol shr 3;
  WinRow := ScrollY shr 5;
  for X := WinCol - 4 to WinCol + $C do
    for Y := WinRow - 2 to WinRow + 8 do
      ActivateTileEvent(X, Y);
  WinPrevCol := WinCol;
  WinPrevRow := WinRow;
end;

{ Spike tiles under the hero hurt him (unless invincible); when the scroll position crosses a tile boundary the
  new column or row at the edge of the activation window is run through ActivateTileEvent. }
procedure UpdateTileWindow;
var
  V, Col, Row, Unused: Integer;
begin
  if (InvincibleTime = 0) and (PlayerY > 0) then
    if (Hi(LevelTiles^[(PlayerX + $A) shr 5][PlayerY shr 5]) and $7F = EventSpikes) or
       (Hi(LevelTiles^[(PlayerX + $14) shr 5][PlayerY shr 5]) and $7F = EventSpikes) or
       (Hi(LevelTiles^[(PlayerX + $14) shr 5][(PlayerY + $1B) shr 5]) and $7F = EventSpikes) or
       (Hi(LevelTiles^[(PlayerX + $A) shr 5][(PlayerY + $1B) shr 5]) and $7F = EventSpikes) then
      HurtHero;
  if WinPrevCol <> WinCol then
  begin
    if ScrollDX < 0 then
    begin
      V := WinCol - 4;
      for Row := WinRow - 2 to WinRow + 8 do
        ActivateTileEvent(V, Row);
    end
    else if ScrollDX > 0 then
    begin
      V := WinCol + $C;
      for Row := WinRow - 2 to WinRow + 8 do
        ActivateTileEvent(V, Row);
    end;
    WinPrevCol := WinCol;
  end;
  if WinPrevRow <> WinRow then
  begin
    if ScrollDY < 0 then
    begin
      V := WinRow - 2;
      for Col := WinCol - 4 to WinCol + $C do
        ActivateTileEvent(Col, V);
    end
    else if ScrollDY > 0 then
    begin
      V := WinRow + 8;
      for Col := WinCol - 4 to WinCol + $C do
        ActivateTileEvent(Col, V);
    end;
    WinPrevRow := WinRow;
  end;
end;

{ Invincibility sparkles (ring of 256, one new at the hero per frame while not hurt, life 15 frames, positions wobble by
  BobTab/WaveTab) while InvincibleTime > 0; otherwise the shield spheres: ShieldHits 1..4 place that many spheres on a
  circle (CircleTab, OrbitPhase advancing with the hero's speed), the one-hit shield places two. }
procedure UpdateSparkles;
var
  X, Y, Unused, I, N, Anim: Integer;
begin
  if InvincibleTime > 0 then
  begin
    SparkHead := (SparkHead + 1) and $FF;
    Dec(InvincibleTime);
    if SoundReady and ((InvincibleTime = $78) or (InvincibleTime = $3C)) and (InvincibleWarnSfx > 0) and (HurtTimer = 0) then
      PlaySfx(InvincibleWarnSfx);
    if HurtTimer = 0 then
      with SparkTab[SparkHead] do
      begin
        Life := $F;
        SpX := PlayerCol;
        SpY := PlayerY;
        Phase := SparkHead * $43;
      end;
    N := $FF;
    for I := 0 to N do
      with SparkTab[I] do
        if Life > 0 then
        begin
          Dec(Life);
          Phase := (Phase + 1) and $FF;
          if DrawQueueLen < $7F then
            with DrawQueue[DrawQueueLen] do
            begin
              SprNo := SparkFirstFrame + Life shr 2;
              PosX := FrameOffX[SprNo] + (SpX + BobTab[Phase]);
              PosY := FrameOffY[SprNo] + (SpY + WaveTab[Phase]);
              Mode := (PhaseTab[Phase] + PlayerX) and 3;
              Inc(DrawQueueLen);
            end
          else
            Break;
        end;
  end
  else
  begin
    FillBytes(SparkTab, $600, 0);
    if not ((ShieldOneHit > 0) or (ShieldHits > 0)) then Exit;
    if ShieldHits > 0 then
    begin
      Anim := ShieldAnim;
      ShieldOneHit := 0;
    end
    else
      Anim := ShieldOneHitAnim;
    if HeroSpeedX = 0 then
      if FacingRight then
        Inc(OrbitPhase, 2)
      else
        Dec(OrbitPhase, 2)
    else
      Inc(OrbitPhase, HeroSpeedX);
    if ShieldHits >= 4 then
    begin
      ShieldHits := 4;
      X := CircleTab[(OrbitPhase + $20) and $7F] + PlayerX;
      Y := CircleTab[OrbitPhase and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $60) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $40) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $20 + $20) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $20) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $20 + $60) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $20 + $40) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
    end
    else if ShieldHits = 3 then
    begin
      X := CircleTab[(OrbitPhase + $20) and $7F] + PlayerX;
      Y := CircleTab[OrbitPhase and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $20 + $2A) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $2A) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $20 + $55) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $55) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
    end
    else if (ShieldHits = 2) or (ShieldOneHit > 0) then
    begin
      X := CircleTab[(OrbitPhase + $20) and $7F] + PlayerX;
      Y := CircleTab[OrbitPhase and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
      X := CircleTab[(OrbitPhase + $60) and $7F] + PlayerX;
      Y := CircleTab[(OrbitPhase + $40) and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
    end
    else
    begin
      X := CircleTab[(OrbitPhase + $20) and $7F] + PlayerX;
      Y := CircleTab[OrbitPhase and $7F] + PlayerY;
      QueueAnim(Anim, X shr 2, Y, GameTick shr 2, X and 3, 0);
    end;
  end;
end;

{ Draws the bird companion (BirdState <> 0): it follows the hero's position history (32-entry ring at
  segscr[1]:$F000, BirdTrailPos), averaged and bobbing; a negative BirdState counts the lost bird flying off (60 frames,
  flashing). Leaves its position in BirdX/BirdY, where it fires from. }
procedure QueueBird;
var
  Spr, Xm, X1, Y1, X2, Y2, Unused1, Y3, Unused2: Integer;
  Ofs: Word;
begin
  if BirdState < 0 then
  begin
    Dec(BirdState);
    if BirdState < -$3C then BirdState := 0;
  end;
  BirdTrailPos := (BirdTrailPos + 1) and $1F;
  Ofs := ((BirdTrailPos and $1F) shl 2) + $F000;
  X1 := MemW[segscr[1]: Ofs];
  Y1 := MemW[segscr[1]: Ofs + 2] - $1E;
  Ofs := (((BirdTrailPos + 1) and $1F) shl 2) + $F000;
  X2 := MemW[segscr[1]: Ofs];
  Ofs := (((BirdTrailPos - 8) and $1F) shl 2) + $F002;
  Y2 := MemW[segscr[1]: Ofs] - $1E;
  Ofs := (((BirdTrailPos - 4) and $1F) shl 2) + $F000;
  Y3 := MemW[segscr[1]: Ofs + 2] - $1E;
  BirdY := (Y1 + Y2 + Y3) div 3;
  X1 := (X1 + X2) div 2;
  Dec(BirdY, BobTab[GameTick and $FF]);
  Xm := BobTab[(GameTick + $40) and $FF] + X1;
  BirdX := Xm shr 2;
  if SpeedBoostTime = $FA00 then
    Spr := $35
  else
    Spr := 0;
  if BirdY + $14 > WaterLevel then BirdY := WaterLevel - $14;
  if BirdState < 0 then
    if GameTick and 3 < 2 then
      QueueAnim(BirdAnimLeft, BirdX, BirdY, PlayerFrame, Xm and 3, $35)
    else
      QueueAnim(BirdAnimLeft, BirdX, BirdY, PlayerFrame, Xm and 3, Spr)
  else if FacingRight then
    QueueAnim(BirdAnimRight, BirdX, BirdY, PlayerFrame, Xm and 3, Spr)
  else
    QueueAnim(BirdAnimLeft, BirdX, BirdY, PlayerFrame, Xm and 3, Spr);
  Ofs := (BirdTrailPos shl 2) + $F000;
  MemW[segscr[1]: Ofs] := PlayerX;
  Inc(Ofs, 2);
  if Crouching then
    MemW[segscr[1]: Ofs] := PlayerY + $A
  else
    MemW[segscr[1]: Ofs] := PlayerY;
end;

{ The results screen while CamMode = 2 (once per frame, called by RenderFrame instead of the messages): every third
  frame the remaining time bonus and perfect bonus count down into PlayerScore (10 per step while above $32, then 1) and
  the shown enemy and item percentages (EnemyPctShown, ItemPctShown) climb to EnemyPct and ItemPct in steps of 5; each
  step plays SfxTally. The numbers are queued as overlay text with QueueValueRight. When nothing changes any more and
  TallyTicks > $B4 the final state starts: CamMode 3, the screen fades out (LevelEndTimer := $28), LevelResult 2, or 9
  after a bonus warp (BonusWarp). Fire after TallyTicks > $8C ends the count at once (FinishResultTally). }
procedure UpdateResultTally;
var
  Unused1: Longint;
  Unused2: Byte;
  S: string[10];
  Changed: Boolean;
begin
  OverlayDrawn := True;
  Changed := False;
  SpritePassLast := DrawQueueLen - 1;
  Inc(TallyTicks);
  Inc(TallyPhase);
  if TallyPhase > 2 then
  begin
    TallyPhase := 0;
    if TimeBonus > 0 then
    begin
      if TimeBonus > $32 then
      begin
        Dec(TimeBonus, 10);
        Inc(PlayerScore, 10);
      end
      else
      begin
        Dec(TimeBonus);
        Inc(PlayerScore);
      end;
      Changed := True;
    end;
    if EnemyPctShown < EnemyPct then
    begin
      if EnemyPct - 5 > EnemyPctShown then
        Inc(EnemyPctShown, 5)
      else
        Inc(EnemyPctShown);
      Changed := True;
    end;
    if ItemPctShown < ItemPct then
    begin
      if ItemPct - 5 > ItemPctShown then
        Inc(ItemPctShown, 5)
      else
        Inc(ItemPctShown);
      Changed := True;
    end;
    if PerfectBonus > 0 then
    begin
      if PerfectBonus > $32 then
      begin
        Dec(PerfectBonus, 10);
        Inc(PlayerScore, 10);
      end
      else
      begin
        Dec(PerfectBonus);
        Inc(PlayerScore);
      end;
      Changed := True;
    end;
    if not Changed and (TallyTicks > $B4) then
    begin
      CamMode := 3;
      LevelEndTimer := $28;
      if BonusWarp then
      begin
        LevelResult := 9;
        PlaySfx(SfxBonusWarp);
        FillBytes(FadePal, $300, 0);
      end
      else
      begin
        PlaySfx(SfxLevelDone);
        FillBytes(FadePal, $300, 0);
        LevelResult := 2;
      end;
      StartFade(@FadePal, @CurPal, $1F);
      Exit;
    end;
  end;
  if Changed then PlaySfx(SfxTally);
  Str(TimeBonus:0, S);
  QueueValueRight($11E, $2C, S);
  Str(EnemyPct:0, S);
  QueueValueRight($136, $40, S + '%');
  Str(ItemPct:0, S);
  QueueValueRight($136, $54, S + '%');
  Str(PerfectBonus:0, S);
  QueueValueRight($11E, $68, S);
  if PlayerScore = 0 then
    QueueValueRight($11E, $90, '0')
  else
  begin
    Str(PlayerScore:6, S);
    QueueValueRight($11E, $90, S + '0');
  end;
  SelectAllPlanes;
end;

{ Queues the text that lies over the picture, after the sprites (SpritePassLast ends the sprite entries; OverlayDrawn
  says there are entries after it): 'DEMO' while a demo plays, else the message MsgText (GET READY, TIME UP, the
  countdown of the last minute on Hard) and, when paused, 'PAUSE'. MsgRow is the text's y position in pixels and MsgTimer its
  timer: $FF = stays; else it counts down by FrameParity per frame (30 = about 60 frames), then goes negative and the
  text rises faster and faster (MsgRow grows by the negative MsgTimer) until it is out of the window (MsgRow <= -$14 = no
  message). }
procedure QueueOverlayMessages;
begin
  OverlayDrawn := False;
  SpritePassLast := DrawQueueLen - 1;
  if MacroNo > 0 then
  begin
    QueueCenteredText(10, 'DEMO');
    OverlayDrawn := True;
  end
  else if MsgRow > -$14 then
    if MsgTimer = $FF then
    begin
      QueueCenteredText(MsgRow, MsgText);
      OverlayDrawn := True;
    end
    else
    begin
      OverlayDrawn := True;
      Dec(MsgTimer, FrameParity);
      if MsgTimer < 0 then Inc(MsgRow, MsgTimer);
      QueueCenteredText(MsgRow, MsgText);
      if MsgRow < -$13 then MsgRow := -$14;
    end
  else if PauseRequest = 1 then
  begin
    QueueCenteredText($1E, 'PAUSE');
    OverlayDrawn := True;
  end;
  if not OverlayDrawn then SpritePassLast := DrawQueueLen - 1;
  SelectAllPlanes;
end;

{ Ends the results count at once (fire pressed after TallyTicks > $8C): the whole time and perfect bonus is added to
  the score, the percentages jump to their end values, and the same exit as the end of UpdateResultTally is taken. }
procedure FinishResultTally;
begin
  if TimeBonus > 0 then
  begin
    Inc(PlayerScore, TimeBonus);
    TimeBonus := 0;
  end;
  if EnemyPctShown < EnemyPct then EnemyPctShown := EnemyPct;
  if ItemPctShown < ItemPct then ItemPctShown := ItemPct;
  if PerfectBonus > 0 then
  begin
    Inc(PlayerScore, PerfectBonus);
    PerfectBonus := 0;
  end;
  CamMode := 3;
  LevelEndTimer := $28;
  if BonusWarp then
  begin
    LevelResult := 9;
    PlaySfx(SfxBonusWarp);
  end
  else
    LevelResult := 2;
  FillBytes(FadePal, $300, 0);
  StartFade(@FadePal, @CurPal, $1F);
  PlaySfx(SfxLevelDone);
end;

{ The static part of the results screen, drawn straight onto the display page each frame after RenderFrame once
  CamMode >= 2: the labels Time, enemies, items, perfect and score, and, when the count is over (CamMode 3), the final
  values (time and perfect bonus read 0 by then, the percentages and the score are final). During the count the values
  are queued by UpdateResultTally. }
procedure DrawResultsScreen;
var
  Unused: Integer;
  S: string[10];
begin
  DrawResultLabel(10, $28, 'Time ');
  DrawResultLabel(10, $3C, 'enemies');
  DrawResultLabel(10, $50, 'items');
  DrawResultLabel(10, $64, 'perfect');
  DrawResultLabel(10, $8C, 'score');
  if CamMode = 3 then
  begin
    DrawResultValue($11E, $2C, '0');
    Str(EnemyPct:0, S);
    DrawResultValue($136, $40, S + '%');
    Str(ItemPct:0, S);
    DrawResultValue($136, $54, S + '%');
    DrawResultValue($11E, $68, '0');
    if PlayerScore = 0 then
      DrawResultValue($11E, $90, '0')
    else
    begin
      Str(PlayerScore:6, S);
      DrawResultValue($11E, $90, S + '0');
    end;
  end;
  SelectAllPlanes;
end;

{ Builds and draws the frame: queues the sky orb, sparkles, bird, boss bar and the messages after the sprites that
  the actor/hero code queued in DrawQueue, restores the background under last frame's sprites of this page,
  draws all queued entries, then re-copies the tiles that must lie in front of them. }
procedure RenderFrame;
var
  I: Word;
  Unused1, Unused2, Unused3: Integer; { unreferenced, keeps frame size }
  N: Integer;
  List: array[0..63] of Integer;
begin
  if (DetailLevel = 2) and (LevelKind = 1) then
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := SkyOrbBlock + (ScrollX and 3);
      PosX := ScrollCol + $40;
      PosY := ScrollY + $14;
      Mode := dmSkyOrb;
      Inc(DrawQueueLen);
    end;
  UpdateSparkles;
  if BirdState <> 0 then QueueBird;
  if BossEnergy > 0 then
  begin
    if (BossBarFrame = 0) and (ActorHitTimer[BossActorNo] > 1) then BossBarFrame := 1;
    if BossBarFrame > 0 then
    begin
      QueueAnim(BossBarAnim, ScrollCol + $46, ScrollY + $8C - BossEnergy, BossBarFrame, ScrollX and 3, $80);
      Inc(BossBarFrame);
      if AnimDefs^[BossBarAnim].Count < BossBarFrame then BossBarFrame := 0;
    end
    else
      QueueAnim(BossBarAnim, ScrollCol + $46, ScrollY + $8C - BossEnergy, 0, ScrollX and 3, $80);
  end;
  OverlayDrawn := False;
  if CamMode = 2 then
    UpdateResultTally
  else
  begin
    SpritePassLast := DrawQueueLen - 1;
    QueueOverlayMessages;
  end;
  ClipRight := $50 - Byte(ScrollX and 3 = 0);
  ClipRightLast := $51 - Byte(ScrollX and 3 = 0);
  Dec(DrawQueueLen);
  SetLatchCopyMode;
  SelectAllPlanes;
  if FrameParity = 0 then
  begin
    if ScrollWrap <> 0 then
    begin
      if SpanLast1 <> -1 then
        for I := 0 to SpanLast1 do RestoreSpan(1, I);
      SpanLast1 := -1;
    end;
    if SpanLast0 <> -1 then
      for I := 0 to SpanLast0 do RestoreSpan(0, I);
    SpanLast0 := DrawQueueLen;
  end
  else
  begin
    if ScrollWrap <> 0 then
    begin
      if SpanLast0 <> -1 then
        for I := 0 to SpanLast0 do RestoreSpan(0, I);
      SpanLast0 := -1;
    end;
    if SpanLast1 <> -1 then
      for I := 0 to SpanLast1 do RestoreSpan(1, I);
    SpanLast1 := DrawQueueLen;
  end;
  if DrawQueueLen <> $FFFF then
  begin
    for I := 0 to DrawQueueLen do BuildSpan(I);
    if BossEnergy > 0 then BuildFixedElementSpan(DrawQueueLen + 1);
    N := 0;
    for I := 0 to SpritePassLast do
      if DrawQueue[I].Attr and $80 = 0 then
        DrawEntry(I)
      else
      begin
        List[N] := I;
        Inc(N);
      end;
    if N > 0 then
      for I := 0 to N - 1 do DrawEntry(List[I]);
    SetCpuWriteMode;
    if (Test8086 <> 2) or (DetailLevel <> 0) then
      for I := 0 to SpritePassLast do
        if DrawQueue[I].Attr and $80 = 0 then DrawForegroundTiles(I);
    if OverlayDrawn then
    begin
      SetLatchCopyMode;
      for I := SpritePassLast + 1 to DrawQueueLen do DrawEntry(I);
      SetCpuWriteMode;
    end;
    if BossEnergy > 0 then
    begin
      Inc(DrawQueueLen);
      FillFixedElement;
      if FrameParity = 0 then Inc(SpanLast0) else Inc(SpanLast1);
    end;
  end
  else
    SetCpuWriteMode;
end;

{ Samples the tile masks around the hero (CellFree takes columns of 4 pixels and rows of pixels; the hero is 8 columns
  by 32 rows) and sets the flags the movement code uses: LedgeLeft/LedgeRight (no ground under that foot,
  9 pixels below), FeetFree (nothing under the feet, not on a platform or bridge), NoFloorNear/NoFloorFar (also
  nothing 3 / 9 pixels lower), HeadFree. Event $7A marks a one-way tile (the hero may jump up through it).
  Then the event under the hero: belts (Modifier $1C while standing), float zones (Modifier $20) and the push tubes
  (IntelType $25/$26) set InWind with WindX/WindY from the event's Facing and Par16/Par17 and WindSnap from Par18.
  The event is the one in the map cell at the hero's centre, ((PlayerCol + 3) shr 3, (PlayerY + $13) shr 5); such tiles
  never become actors. A belt (mdWindFloor) acts only while the hero stands (not FeetFree), mdWind and tubes also in the
  air. LoadLevel keeps a Facing of 0 only for mdWind and the tubes (else it becomes -1), so a belt always pushes
  sideways. A tube with WindX = 0 snaps the hero to the nearest 32-pixel tile column. }
procedure CheckPlayerTiles;
var
  Unused: array[1..22] of Integer; { unreferenced, keeps frame size }
begin
  LedgeLeft := CellFree(PlayerCol + 3, PlayerY + $1F) and CellFree(PlayerCol + 3, PlayerY + $28);
  LedgeRight := CellFree(PlayerCol + 5, PlayerY + $1F) and CellFree(PlayerCol + 5, PlayerY + $28);
  FeetFree := CellFree(PlayerCol + 3, PlayerY + $1F) and (not OnPlatform) and (not OnBridge) and
    CellFree(PlayerCol + 5, PlayerY + $1F);
  NoFloorNear := FeetFree and CellFree(PlayerCol + 3, PlayerY + $22) and CellFree(PlayerCol + 5, PlayerY + $22);
  NoFloorFar := FeetFree and CellFree(PlayerCol + 3, PlayerY + $28) and CellFree(PlayerCol + 5, PlayerY + $28);
  HeadFree := CellFree(PlayerCol + 5, PlayerY) and CellFree(PlayerCol + 3, PlayerY);
  InOneWayTile := False;
  if PlayerY > 0 then
    if ((Hi(LevelTiles^[PlayerCol shr 3, PlayerY shr 5]) and $7F) = EventOneWayTile) or
       ((Hi(LevelTiles^[(PlayerCol + 7) shr 3, PlayerY shr 5]) and $7F) = EventOneWayTile) or
       ((Hi(LevelTiles^[PlayerCol shr 3, (PlayerY + $1E) shr 5]) and $7F) = EventOneWayTile) or
       ((Hi(LevelTiles^[(PlayerCol + 7) shr 3, (PlayerY + $1E) shr 5]) and $7F) = EventOneWayTile) then
    begin
      HeadFree := True;
      InOneWayTile := True;
    end;
  HeroEvent := Hi(LevelTiles^[(PlayerCol + 3) shr 3, (PlayerY + $13) shr 5]) and $7F;
  with EventDefs[HeroEvent] do
    if (not FeetFree and (Modifier = mdWindFloor)) or (Modifier = mdWind) or (IntelType = itTubeOpen) or
      (IntelType = itTubeClosed) then
    begin
      IdleTimer := 0;
      if not InWind then
      begin
        WindSfxFrame := GameTick;
        if FacingRight then
          PlaySfxPan(EventDefs[HeroEvent].Sample, $14)
        else
          PlaySfxPan(EventDefs[HeroEvent].Sample, $3C);
        InWind := True;
      end
      else if (GameTick and $1F) = (WindSfxFrame and $1F) then
      begin
        if FacingRight then
          PlaySfxPan(EventDefs[HeroEvent].Sample, $14)
        else
          PlaySfxPan(EventDefs[HeroEvent].Sample, $3C);
      end;
      WindX := Facing;
      if Par17 = 1 then
        WindY := -Par16
      else
        WindY := Par16;
      if ((IntelType = itTubeOpen) or (IntelType = itTubeClosed)) and (WindX = 0) then
      begin
        PlayerX := (PlayerX + $10) and $FFE0;
        PlayerCol := PlayerX shr 2;
      end;
      WindSnap := Par18;
    end
    else
    begin
      if InWind and (WindY < 0) then
      begin
        HeadFree := True;
        JumpActive := False;
        HeroSpeedY := WindY shl 2;
      end;
      InWind := False;
    end;
end;

{ Scrolls the display by ScrollReqX/ScrollReqY pixels, one pixel at a time, within the level (ScrollY 0..$759,
  ScrollCol up to $7AB). The visible page is a ring of 179 rows in video memory: PageBaseOfs moves by one row (84 bytes)
  per pixel row and by one byte per 4 pixels of horizontal scroll, and wraps by $3ABC. Every step into a new 4-pixel
  column or row calls the OnScroll* strip routine of the level theme, which draws the new edge. ScrollDX/ScrollDY
  leave the distance actually scrolled (the request is cut at the level edge); a wrap of the ring (ScrollWrap
  1 = down/right, 2 = up/left; a horizontal wrap in a pass that already wrapped resets it to 0) toggles FrameParity once more
  after the per-pass toggle: FrameParity is game state (speed boost, sinking, falling shots, effects, many actors),
  so the game depends on PageBaseOfs. }
procedure ScrollBy;
begin
  ScrollDX := ScrollReqX;
  ScrollDY := ScrollReqY;
  ScrollWrap := 0;
  ScrollDirty := False;
  Unread3644 := 0;
  if ScrollReqY > 0 then
  begin
    while (ScrollReqY > 0) and (ScrollY <= $758) do
    begin
      Inc(ScrollY);
      Inc(PageBaseOfs, RowBytes);
      if PageBaseOfs > RingLast then
      begin
        ScrollWrap := 1;
        Dec(PageBaseOfs, PageBytes);
      end;
      OnScrollDown;
      Dec(ScrollReqY);
    end;
    ScrollDirty := True;
  end
  else if ScrollReqY < 0 then
  begin
    while (ScrollReqY < 0) and (ScrollY > 0) do
    begin
      Dec(ScrollY);
      Dec(PageBaseOfs, RowBytes);
      if PageBaseOfs < FirstPage then
      begin
        ScrollWrap := 2;
        Inc(PageBaseOfs, PageBytes);
      end;
      OnScrollUp;
      Inc(ScrollReqY);
    end;
    ScrollDirty := True;
  end;
  if ScrollReqX < 0 then
  begin
    while (ScrollReqX < 0) and (ScrollX > 0) do
    begin
      if ScrollX and 3 = 0 then
      begin
        Dec(PageBaseOfs);
        if PageBaseOfs < FirstPage then
        begin
          if ScrollWrap = 0 then ScrollWrap := 2 else ScrollWrap := 0;
          Inc(PageBaseOfs, PageBytes);
        end;
        Dec(ScrollCol);
        OnScrollLeft;
      end;
      Dec(ScrollX);
      Inc(ScrollReqX);
    end;
  end
  else if ScrollReqX > 0 then
  begin
    while (ScrollReqX > 0) and (ScrollCol < $7AB) do
    begin
      if ScrollX and 3 = 3 then
      begin
        Inc(PageBaseOfs);
        if PageBaseOfs > RingLast then
        begin
          if ScrollWrap = 0 then ScrollWrap := 1 else ScrollWrap := 0;
          Dec(PageBaseOfs, PageBytes);
        end;
        OnScrollRight;
        Inc(ScrollCol);
      end;
      Inc(ScrollX);
      Dec(ScrollReqX);
    end;
  end;
  Dec(ScrollDX, ScrollReqX);
  Dec(ScrollDY, ScrollReqY);
  if ScrollWrap <> 0 then FrameParity := Byte(FrameParity = 0);
end;

{ Pause (P) comes here: the player presses Backspace and types scan codes; a match with CheatKeys[0..15] (words in the
  comment at CheatKeys) runs that cheat and sets CheatUsed. Esc, Enter, Space or any key before Backspace leaves.
  The clock (SubSecond, TimeLeft) is restored on exit, so pausing costs no time. }
procedure CheatInput;
var
  Count: Integer;
  I: Word;
  Found: Integer;
  S: string[20];
  Armed: Boolean;
begin
  asm
    jmp @1
    db 'Hiya cheatfinders! have fun with this'
  @1:
  end;
  FillChar(Keys, SizeOf(Keys), 0);
  if LastKey <> $E then LastKey := 0;
  SavedSubSecond := SubSecond;
  SavedTimeLeft := TimeLeft;
  Found := -1;
  S := '';
  Armed := False;
  repeat
    if not Armed then
    begin
      if LastKey = $E then
      begin
        Armed := True;
        LastKey := 0;
      end
      else if LastKey <> 0 then
        Break;
    end
    else
    begin
      if Length(S) > 10 then Break;
      if (LastKey > 1) and (LastKey <> $1C) and (LastKey <> $39) then
      begin
        S := S + Chr(LastKey);
        for I := 0 to 15 do
          if S = CheatKeys[I] then Found := I;
        LastKey := 0;
      end
      else
        case LastKey of
          1, $1C, $39: Break;
        end;
    end;
  until ButtonsChanged or (Found <> -1);
  if Found <> -1 then
  begin
  CheatUsed := 1;
  case Found of
    0: { GUNHED }
      begin
        FireInterval := 6;
        FastFire := True;
        WeaponAmmo[WeaponToaster] := $64;
        WeaponAmmo[WeaponRocket] := $64;
        WeaponAmmo[WeaponLauncher] := $64;
        WeaponAmmo[WeaponTnt] := 5;
        Weapon := WeaponToaster;
        MsgRow := $53;
        MsgTimer := $1E;
        MsgText := 'BIG GUN';
        FadeToColor($F, 0, $3F, 0);
        CheatFadeTimer := $F;
      end;
    4: { DARCY }
      case ShieldOneHit of
        0:
          if ShieldHits > 0 then
            ShieldHits := 0
          else
            ShieldOneHit := FlagOn;
        FlagOn:
          begin
            ShieldHits := 4;
            ShieldOneHit := 0;
          end;
      else
        ShieldOneHit := 0;
      end;
    5: { DOOM }
      begin
        FadeToColor($1F, $3F, 0, 0);
        CheatFadeTimer := $1F;
        asm
          mov si, offset EventDefs
          add si, 20h
          mov cx, 7Eh
          cld
        @2:
          mov byte ptr [si].EventRec.MoveDelay, 0
          mov al, [si].EventRec.Hitpoints
          and al, al
          jle @3
          add al, 0Ah
          mov [si].EventRec.Hitpoints, al
        @3:
          add si, 20h
          dec cx
          jne @2
        end;
      end;
    6: Halt; { KEN }
    7: { HOOKER }
      begin
        PlaySfx(SfxBonusWarp);
        BonusWarp := True;
        FadeToColor($F, $3F, $3F, 0);
        CheatFadeTimer := $A;
      end;
    8: { MARK }
      begin
        Inc(LivesLeft);
        DeathTimer := $78;
        DeathFrame := 0;
      end;
    9: { BAD }
      if BirdState = 0 then
      begin
        BirdState := FlagOn;
        BirdTrailPos := 0;
        for I := 0 to $1F do
        begin
          MemW[segscr[1]: I * 4 + $F000] := PlayerX;
          MemW[segscr[1]: I * 4 + $F002] := PlayerY + ($1F - I) * 2;
        end;
      end
      else
        BirdState := 0;
    $A: { LAMER }
      if LevelEndTimer = 0 then
      begin
        LevelResult := 6;
        LevelEndTimer := $32;
        FillBytes(FadePal, $300, 0);
        StartFade(@FadePal, @CurPal, $F);
      end;
    $B: { HOCUS }
      begin
        I := 0;
        repeat
          WarpTargetX := Random($FF);
          WarpTargetY := Random($3C);
          Inc(I);
        until (I > $3E8) or ((Hi(LevelTiles^[WarpTargetX, WarpTargetY]) and $7F) = 1);
        if I < $3E8 then
        begin
          MsgRow := $53;
          MsgTimer := $1E;
          MsgText := 'ABRACADABRA';
          CheatFadeTimer := $F;
          FadeToColor($F, 0, $3F, $3F);
          WarpTargetFound := True;
          WarpTargetX := WarpTargetX shl 5;
          WarpTargetY := WarpTargetY shl 5;
        end;
      end;
    3: { CSTRIKE }
      if FlyMode = FlyAirboard then
      begin
        FlyMode := 0;
        if FacingRight then
          SpawnFxLoop(PlayerCol, PlayerY + $1D, 1, 1, FlyAnimRight)
        else
          SpawnFxLoop(PlayerCol, PlayerY + $1D, -1, 1, FlyAnimLeft);
      end
      else
      begin
        FadeToColor($F, 0, $3F, 0);
        CheatFadeTimer := $F;
        if FlyMode = 0 then FlyMode := FlyAirboard;
      end;
    1: { BOUF }
      begin
        PlayerEnergy := MaxEnergy;
        HurtTimer := 0;
        if InvincibleTime = 0 then
        begin
          InvincibleTime := $1770;
          FadeToColor($F, 0, $3F, 0);
          CheatFadeTimer := $F;
        end
        else
          InvincibleTime := 0;
      end;
    2: { SABLE }
      if SpeedBoostTime = 0 then
      begin
        FadeToColor($F, 0, $3F, $3F);
        CheatFadeTimer := $F;
        SpeedBoostTime := $FA00;
        if SongLoaded then SetTempo(SongSpeed[2]);
      end
      else
      begin
        SpeedBoostTime := 0;
        if SongLoaded then SetTempo(SongSpeed[0]);
      end;
    $C: { CHECK }
      begin
        SetLatchCopyMode;
        SelectAllPlanes;
        DrawWord(0, 5, MaxAvail div $400);
        DrawWord($3F0, 5, PlayerX);
        DrawWord($3FA, 5, PlayerY);
        DrawWord($404, 5, ActorsPrevFrame);
        Count := 0;
        for I := 0 to 15 do
          if SavedBlockUsed[I] then Inc(Count);
        DrawWord($7E0, 5, Count);
        SetCpuWriteMode;
      end;
    $D: { ARJAN }
      begin
        MsgRow := $53;
        MsgTimer := $1E;
        MsgText := 'HAHAHA';
        ShakeFrames := $3E8;
        Inc(PlayerScore, $2710);
      end;
    $E: ShowGreetings; { GREETZ }
    $F: { TIM }
      begin
        MsgRow := $53;
        MsgTimer := $1E;
        MsgText := 'AWESOME';
        Dec(JumpPower);
      end;
  end;
  end;
  FillChar(Keys, SizeOf(Keys), 0);
  SubSecond := SavedSubSecond;
  TimeLeft := SavedTimeLeft;
end;

procedure PlayLevel;
{ The in-level main loop. Setup (theme strip routines, difficulty limits, RandSeed := 0; FrameParity is not reset, a level
  inherits it), then one pass per display frame, in this order: respawn and warp timers; water level easing;
  CheckPlayerTiles; input (every 4th frame demo macro or joystick; the keyboard every frame, but not in attract demos,
  where INT 9 is replaced) and the hero's speed changes, weapon and fire logic; idle timer; wind; horizontal move with
  slope following; vertical speed and move; UpdateActors; hero animation choice (every second frame); platform carrying;
  camera; ScrollBy; frame counters; UpdateTileWindow, UpdateHero, HeroVsActors, UpdateShots, UpdateSparks, UpdateFx,
  UpdateStatus; RenderFrame; the page flip at the vertical retrace; palette animation and fades. Ends when LevelEndTimer
  passes $40, then fades the sound out. }
var
  Shot, I: Integer;
  Unused: array[1..8] of Byte; { keeps frame layout: bp-5..bp-0C never referenced }
  JoyB, Code: Byte;
begin
  StartSong;
  if SoundReady and not SpeakerOnly then SongPlaying := True;
  SetBorderColor($1F);
  InitStatus;
  FillBytes(RowShade, $7FF, $7F);
  OnScrollLeft := LeftStripPlain;
  OnScrollRight := RightStripPlain;
  OnScrollUp := TopStripPlain;
  OnScrollDown := BottomStripPlain;
  if LevelTheme = 1 then
  begin
    FillBytes(RowShade, $7FF, $7F);
    OnScrollLeft := LeftStripDark;
    OnScrollRight := RightStripDark;
    OnScrollUp := TopStripDark;
    OnScrollDown := BottomStripDark;
  end
  else if LevelTheme = 2 then
  begin
    for I := 0 to $7FF do
      RowShade[I] := (I shr 1) mod 100 + $9C;
    OnScrollLeft := LeftStripGradient;
    OnScrollRight := RightStripGradient;
    OnScrollUp := TopStripGradient;
    OnScrollDown := BottomStripGradient;
  end
  else if LevelTheme in [3..7, 11] then
  begin
    for I := 0 to WaterShadeRow do
      RowShade[I] := (I shr 1) mod 100 + $9C;
    for I := WaterShadeRow to $7FF do
      RowShade[I] := $7F;
    OnScrollLeft := LeftStripWater;
    OnScrollRight := RightStripWater;
    OnScrollUp := TopStripWater;
    OnScrollDown := BottomStripWater;
  end;
  if SoundReady and not SpeakerOnly then
  begin
    SavedMusicVolume := MusicVolume;
    SavedSfxVolume := SfxVolume;
    if SongLoaded then SetTempo(SongSpeed[0]);
  end
  else
    SongLoaded := False;
  BonusWarp := False;
  ItemsCollected := 0;
  SpeedBoostTime := 0;
  SavedJumpPower := JumpPower;
  IdleTimer := 0;
  LevelEndTimer := 0;
  HeroHurt := False;
  OnBridge := False;
  HeroSpeedY := 0;
  HeroSpeedX := 0;
  CamMode := 0;
  Button1 := False;
  Button2 := False;
  Button3 := False;
  Button4 := False;
  LoadPortrait(Weapon);
  InitTileWindow;
  FillChar(Keys, $60, 0);
  LookCounter := 0;
  WaterTarget := WaterBase;
  WeaponIconRows := $21;
  FillBytes(CamStepXHist, 4, 0);
  FillBytes(CamStepYHist, 4, 0);
  RandSeed := 0;
  CamHistSlot := 0;
  PauseRequest := 0;
  TimeBonus := 0;
  GameTick := 0;
  RespawnTimer := 0;
  CheatFadeTimer := 0;
  EnemiesKilled := 0;
  ShakeX := 0;
  ShakeY := 0;
  PlayerVy := 0;
  JumpPressed := False;
  LastShotTick := 0;
  FacingRight := True;
  SlowMotion := False;
  WarpTargetFound := False;
  BirdShotTick := 0;
  EnemyInRange := False;
  case DifficultyLevel of
    DifficultyEasy:
      begin
        MaxSpeedX := 8;
        MaxSpeedY := 7;
        UseUnchain := False;
        MaxEnergy := $20;
        TimeLimit := $258;
      end;
    DifficultyNormal:
      begin
        MaxSpeedX := $A;
        MaxSpeedY := 8;
        UseUnchain := False;
        MaxEnergy := $18;
        TimeLimit := $1E0;
      end;
  else
    MaxSpeedX := $C;
    MaxSpeedY := 8;
    MaxEnergy := $10;
    if DifficultyLevel = DifficultyHard then TimeLimit := $168 else TimeLimit := $F0;
  end;
  TimeLeft := TimeLimit;
  if MaxEnergy < PlayerEnergy then PlayerEnergy := MaxEnergy;
  if JoyOn = True then PollJoystick;
  FirePressed := False;
  JumpPressed := False;
  NextWeaponPressed := False;
  if MacroNo <= 0 then
  begin
    MsgRow := $53;
    MsgTimer := $1E;
    MsgText := 'GET READY';
  end;
  LastWeapon := Weapon;
  KnockedBack := False;
  SongPlaying := False;
  repeat
    { 1. Respawn after a death and the pending warp of a cheat or warp pickup, both after a fade-out. }
    if RespawnTimer > 0 then
    begin
      Dec(RespawnTimer);
      if RespawnTimer = 0 then
      begin
        PlayerX := CheckpointX;
        PlayerCol := PlayerX shr 2;
        PlayerY := CheckpointY;
        ScrollX := CheckpointCamX;
        ScrollCol := ScrollX shr 2;
        ScrollY := CheckpointCamY;
        ShakeX := 0;
        ShakeY := 0;
        RedrawBackground(False);
        InitTileWindow;
        FadeOn := True;
        ScrollDirty := True;
        AnimateLevelPalette;
        FillBytes(FadePal, $300, 0);
        StartFade(@CurPal, @FadePal, $1F);
        TimeLeft := TimeLimit;
        InvincibleTime := $78;
        HurtTimer := $79;
        SongPlaying := False;
      end;
    end
    else if CheatFadeTimer > 0 then
    begin
      Dec(CheatFadeTimer);
      if CheatFadeTimer = 0 then
      begin
        if WarpTargetFound then
        begin
          { the new scroll position is not limited to the level here }
          PlayerX := WarpTargetX;
          PlayerCol := PlayerX shr 2;
          PlayerY := WarpTargetY;
          ScrollX := PlayerX - $92;
          ScrollCol := ScrollX shr 2;
          ScrollY := PlayerY - $4E;
          FadeOn := True;
          RedrawBackground(False);
          InitTileWindow;
          WarpTargetFound := False;
          InvincibleTime := $78;
          HurtTimer := $79;
        end;
        ScrollDirty := True;
        AnimateLevelPalette;
        StartFade(@CurPal, @FadePal, $1F);
        SongPlaying := False;
      end;
    end;
    { 2. The water level base eases towards WaterTarget by 2 pixels per pass. }
    if WaterTarget > WaterBase then
    begin
      Inc(WaterBase);
      if WaterTarget > WaterBase then Inc(WaterBase);
    end
    else if WaterTarget < WaterBase then
    begin
      Dec(WaterBase);
      if WaterTarget < WaterBase then Dec(WaterBase);
    end;
    { 3. Tile probes around the hero (ground, ceiling, one-way tiles, wind). }
    CheckPlayerTiles;
    IdleAnimActive := False;
    Crouching := False;
    ShotThisFrame := False;
    if KnockedBack and (FlyMode > 0) and (HurtTimer < $3C) then KnockedBack := False;
    { 4. Input and speed changes (skipped while knocked back or dying). }
    if (not KnockedBack) and (DeathTimer <= 0) then
    begin
      { A demo macro entry or the joystick is sampled every 4th frame; the keyboard (Keys) is read every frame, except in
        attract demos (INT 9 is replaced by MacroKeyInt).
        Macro byte: bits 0..1 = x direction + 1, bits 2..3 = y direction + 1, bit 4 fire, bit 5 next weapon,
        bit 6 jump, bit 7 end of demo. MacroNo < 0 records the joystick input in the same format.
        Keys[scan] is set to 1 by every make code of INT 9, the keyboard's typematic repeats included, and to 0 by the
        break code. One-shot keys (weapon, number keys, P, T, Esc, F5, F6) are cleared by the code that reads them, so a
        held one acts again at the typematic rate; fire (FireHeld) and jump are held-key tests instead. }
      if (GameTick and 3) = 1 then
      begin
        if MacroNo > 0 then
        begin
          Code := MacroBuf[MacroState];
          Inc(MacroState);
          JoyDirX := (Code and 3) - 1;
          JoyDirY := ((Code shr 2) and 3) - 1;
          FirePressed := (Code and MacroFire) = MacroFire;
          NextWeaponPressed := (Code and MacroNextWeapon) = MacroNextWeapon;
          JumpPressed := (Code and MacroJump) = MacroJump;
          if (Code and MacroEnd) = MacroEnd then
          begin
            LevelEndTimer := $32;
            MacroNo := 0;
            FillBytes(FadePal, $300, 0);
            StartFade(@FadePal, @CurPal, $F);
            LivesLeft := 0;
          end;
        end
        else if JoyOn = True then
        begin
          PollJoystick;
          { Buttons are bits of port $201: $10 fire, $20 jump, $40 next weapon; up + fire also means next weapon (not on a
            Gravis pad). A press sets the Pressed flag, which stays until a later sample finds the button released. }
          if ButtonDown($10) then
          begin
            if not Button1 then
            begin
              FirePressed := True;
              Button1 := True;
            end;
          end
          else
          begin
            FirePressed := False;
            Button1 := False;
          end;
          if ButtonDown($20) then
          begin
            if not Button2 then
            begin
              JumpPressed := True;
              Button2 := True;
            end;
          end
          else
          begin
            Button2 := False;
            JumpPressed := False;
          end;
          if (not GravisPad and FirePressed and (JoyDirY = -1)) or ButtonDown($40) then
          begin
            LookCounter := 0;
            LookOffset := 0;
            if not Button3 then
            begin
              FirePressed := False;
              NextWeaponPressed := True;
              Button3 := True;
            end;
          end
          else
          begin
            Button3 := False;
            NextWeaponPressed := False;
          end;
          if MacroNo <= -1 then
          begin
            JoyB := JoyDirX + 1;
            Code := JoyB;
            JoyB := JoyDirY + 1;
            Code := Code + JoyB shl 2;
            if FirePressed then Code := Code + MacroFire;
            if NextWeaponPressed then Code := Code + MacroNextWeapon;
            if JumpPressed then Code := Code + MacroJump;
            if (LevelEndTimer > 0) or (MacroState >= $3FF) then
            begin
              Code := Code + MacroEnd;
              MacroBuf[MacroState] := Code;
              Inc(MacroState);
              BonusMapNo := $FFFF;
              SaveMacro(-MacroNo);
              Write(#7);
              NoSound;
              MacroNo := 0;
            end
            else
            begin
              MacroBuf[MacroState] := Code;
              Inc(MacroState);
            end;
          end;
        end
        else
        begin
          JoyDirX := 0;
          JoyDirY := 0;
          FirePressed := False;
          JumpPressed := False;
          NextWeaponPressed := False;
        end;
      end;
      { Down: airboard descends (2, or 4 with speed boost); on the ground crouches and, after LookCounter > 60 frames,
        scrolls the view down; in the air HeroSpeedY grows by 1 per frame. Pixel/frame units: HeroSpeedX/Y move the
        hero (PlayerX in pixels, PlayerY in pixels); PlayerCol = PlayerX shr 2 is the same position in 4-pixel columns. }
      if (Keys[KeyCfg[KeyDown]] <> 0) or (JoyDirY = 1) then
      begin
        IdleTimer := 0;
        if FlyMode = FlyAirboard then
        begin
          if SpeedBoostTime > 0 then HeroSpeedY := 4 else HeroSpeedY := 2;
          LookCounter := 0;
        end
        else if not FeetFree then
        begin
          HeroSpeedY := 0;
          Crouching := True;
          Inc(LookCounter);
        end
        else
          Inc(HeroSpeedY);
      end
      else if (FlyMode = FlyAirboard) and (Keys[KeyCfg[KeyUp]] = 0) and (JoyDirY <> -1) then
        HeroSpeedY := 0;
      if (Keys[KeyCfg[KeyRight]] = 0) and (Keys[KeyCfg[KeyLeft]] = 0) and (JoyDirX = 0) then WallPushTicks := 0;
      { Horizontal acceleration. From standstill the first step is +-1 at once; then +-1 every 8th frame
        (every 16th under water, every frame with speed boost on alternate frames via FrameParity); reversing brakes
        1 every 2nd frame (4th on SlideMode 1) and, because the other direction's no-input decay also runs, 1 more
        per 4 frames: 3 per 4 frames (3 per 8 on SlideMode 1). Without input the speed decays by GravityTick (1 per
        4 frames, 1 per 8 on SlideMode 1, 1 per 2 under water). The speed limits are applied where the hero moves,
        below. }
      if ((Keys[KeyCfg[KeyRight]] = 0) and (Keys[KeyCfg[KeyLeft]] <> 0)) or (JoyDirX = -1) then
      begin
        IdleTimer := 0;
        if PlayerY > WaterLevel then
        begin
          if HeroSpeedX = 0 then HeroSpeedX := -1
          else if SpeedBoostTime > 0 then Dec(HeroSpeedX, FrameParity)
          else if (GameTick and $F) = 0 then Dec(HeroSpeedX);
        end
        else if SpeedBoostTime > 0 then Dec(HeroSpeedX, FrameParity)
        else if SlideMode = 1 then
        begin
          if HeroSpeedX > 0 then
          begin
            if (GameTick and 3) = 0 then Dec(HeroSpeedX);
          end
          else if HeroSpeedX = 0 then HeroSpeedX := -1
          else if (GameTick and 7) = 0 then Dec(HeroSpeedX);
        end
        else
        begin
          if HeroSpeedX > 0 then
          begin
            if (GameTick and 1) = 0 then Dec(HeroSpeedX);
          end
          else if HeroSpeedX = 0 then HeroSpeedX := -1
          else if (GameTick and 7) = 0 then Dec(HeroSpeedX);
        end;
        FacingRight := False;
      end
      else if HeroSpeedX < 0 then
      begin
        if PlayerY > WaterLevel then
        begin
          if (GameTick and 1) = 0 then Inc(HeroSpeedX);
        end
        else if SlideMode = 1 then
        begin
          if (GameTick and 7) = 0 then Inc(HeroSpeedX);
        end
        else
          Inc(HeroSpeedX, GravityTick);
      end;
      if ((Keys[KeyCfg[KeyRight]] <> 0) and (Keys[KeyCfg[KeyLeft]] = 0)) or (JoyDirX = 1) then
      begin
        IdleTimer := 0;
        if PlayerY > WaterLevel then
        begin
          if HeroSpeedX = 0 then HeroSpeedX := 1
          else if SpeedBoostTime > 0 then Inc(HeroSpeedX, FrameParity)
          else if (GameTick and $F) = 0 then Inc(HeroSpeedX);
        end
        else if SpeedBoostTime > 0 then Inc(HeroSpeedX, FrameParity)
        else if SlideMode = 1 then
        begin
          if HeroSpeedX < 0 then
          begin
            if (GameTick and 3) = 0 then Inc(HeroSpeedX);
          end
          else if HeroSpeedX = 0 then HeroSpeedX := 1
          else if (GameTick and 7) = 0 then Inc(HeroSpeedX);
        end
        else
        begin
          if HeroSpeedX < 0 then
          begin
            if (GameTick and 1) = 0 then Inc(HeroSpeedX);
          end
          else if HeroSpeedX = 0 then HeroSpeedX := 1
          else if (GameTick and 7) = 0 then Inc(HeroSpeedX);
        end;
        FacingRight := True;
      end
      else if HeroSpeedX > 0 then
      begin
        if PlayerY > WaterLevel then
        begin
          if (GameTick and 1) = 0 then Dec(HeroSpeedX);
        end
        else if SlideMode = 1 then
        begin
          if (GameTick and 7) = 0 then Dec(HeroSpeedX);
        end
        else
          Dec(HeroSpeedX, GravityTick);
      end;
      if Keys[ScanF12] <> 0 then FillChar(Keys, $60, 0);
      if FrameParity = 0 then VolumeKeys;
      if Keys[ScanT] <> 0 then
      begin
        Keys[ScanT] := 0;
        SlowMotion := not SlowMotion;
      end
      else if Keys[ScanP] <> 0 then
      begin
        Keys[ScanP] := 0;
        PauseRequest := 1;
      end
      else if Keys[ScanEsc] <> 0 then
      begin
        if SoundReady and not SpeakerOnly then SongPlaying := True;
        Keys[ScanEsc] := 0;
        RetraceBlip;
        if (LevelEndTimer = 0) and not FadeOn then
        begin
          I := GameMenu;
          case I of
            7:
              begin
                LevelResult := 1;
                LevelEndTimer := $40;
                FillBytes(FadePal, $300, 0);
                StartFade(@FadePal, @CurPal, $F);
                Break;
              end;
            1: Keys[ScanF6] := 1;
            2: Keys[ScanF5] := 1;
          end;
        end;
        SongPlaying := False;
      end;
      if not FadeOn and ((Keys[ScanF5] <> 0) or (Keys[ScanL] <> 0)) then
      begin
        if SoundReady and not SpeakerOnly then SongPlaying := True;
        Keys[ScanF5] := 0;
        Keys[ScanL] := 0;
        if LevelEndTimer = 0 then
        begin
          if SoundReady and not SpeakerOnly then SongPlaying := True;
          I := SlotMenu(0);
          if I >= 0 then
          begin
            I := ReadSaveFile(I);
            if I = 0 then
            begin
              LevelResult := 0;
              LevelEndTimer := $46;
              FillBytes(FadePal, $300, 0);
              StartFade(@FadePal, @CurPal, 7);
              PixelDissolve;
              Break;
            end;
          end;
        end;
        SongPlaying := False;
      end
      else if not FadeOn and ((Keys[ScanF6] <> 0) or (Keys[ScanS] <> 0)) then
      begin
        Keys[ScanF6] := 0;
        Keys[ScanS] := 0;
        if LevelEndTimer = 0 then
        begin
          if SoundReady and not SpeakerOnly then SongPlaying := True;
          I := SlotMenu(1);
          SongPlaying := False;
        end;
      end;
      if (Keys[ScanBackspace] <> 0) and (Keys[ScanF2] <> 0) then
      begin
        SaveScreenshot;
        Keys[ScanF2] := 0;
      end;
      { Number keys 1..5 (scan codes 2..6): blaster (reset to 999 rounds), toaster, rocket, launcher, TNT. The level-
        specific slot 4 has no key. A slot without ammo is replaced again further down in the same pass. }
      if Keys[2] <> 0 then
      begin
        Weapon := WeaponBlaster;
        WeaponAmmo[WeaponBlaster] := $3E7;
        Keys[2] := 0;
      end
      else if Keys[3] <> 0 then
      begin
        Weapon := WeaponToaster;
        Keys[3] := 0;
      end
      else if Keys[4] <> 0 then
      begin
        Weapon := WeaponRocket;
        Keys[4] := 0;
      end
      else if Keys[5] <> 0 then
      begin
        Weapon := WeaponLauncher;
        Keys[5] := 0;
      end
      else if Keys[6] <> 0 then
      begin
        Weapon := WeaponTnt;
        Keys[6] := 0;
      end;
      if (Keys[KeyCfg[KeyUp]] <> 0) or (JoyDirY = -1) then
      begin
        IdleTimer := 0;
        if FlyMode = FlyAirboard then
        begin
          if HeadFree then
            if SpeedBoostTime > 0 then HeroSpeedY := -4 else HeroSpeedY := -2;
          LookCounter := 0;
        end
        else if HeroSpeedX = 0 then
          Dec(LookCounter);
      end
      else if (Keys[KeyCfg[KeyDown]] = 0) and (JoyDirY <> 1) and (FlyMode = FlyAirboard) then
        HeroSpeedY := 0;
      if LookCounter <> 0 then
      begin
        if (Keys[KeyCfg[KeyDown]] = 0) and (JoyDirY <> 1) and (Keys[KeyCfg[KeyUp]] = 0) and (JoyDirY <> -1) then
        begin
          LookOffset := 0;
          LookCounter := 0;
        end;
        if LookCounter < -$3C then Dec(LookOffset, 2)
        else if LookCounter > $3C then Inc(LookOffset, 2);
        if LookOffset <> 0 then
          if LookOffset < -$4A then LookOffset := -$4A
          else if LookOffset > $3C then LookOffset := $3C;
      end;
      { Jump: PlayerVy := JumpPower (a negative level constant) minus half the horizontal speed, minus 2 with speed
        boost; PlayerVy rises by 1 every second frame (gravity) and HeroSpeedY follows it. Releasing the jump key
        while rising adds 1 per frame, so a short press gives a short hop. Three variants: ground (needs headroom
        and a floor), swimming stroke below the surface (PlayerVy div 3) and under water with headroom. They test the
        hero's top PlayerY against WaterLevel: above, deeper than 10 pixels, deeper than 0; at exactly WaterLevel none
        applies. The water test inside the first variant (Inc(PlayerVy)) can never be true. }
      Swimming := False;
      if (((Keys[KeyCfg[KeyJump]] <> 0) and (FlyMode = 0)) or JumpPressed) and (HeroSpeedY >= 0) and
        (PlayerY < WaterLevel) and HeadFree and (not NoFloorNear) then
      begin
        if JumpPressed then JumpFromPad := True else JumpFromPad := False;
        LookCounter := 0;
        LookOffset := 0;
        PlayerVy := JumpPower;
        JumpActive := True;
        if SpeedBoostTime > 0 then Dec(PlayerVy, 2);
        IdleTimer := 0;
        Dec(PlayerVy, Abs(HeroSpeedX) shr 1);
        if PlayerY > WaterLevel then Inc(PlayerVy);
        if SpeedBoostTime > 0 then JumpAnimPhase := 1
        else if Abs(HeroSpeedX) < 4 then JumpAnimPhase := 8
        else JumpAnimPhase := Random(10);
        if Abs(GameTick - LastJumpFrame) > 7 then PlaySfx(SfxJump);
        LastJumpFrame := GameTick;
      end
      else if (PlayerY - $A > WaterLevel) and ((Keys[KeyCfg[KeyJump]] <> 0) or JumpPressed) then
      begin
        LookCounter := 0;
        LookOffset := 0;
        if JumpPressed then JumpFromPad := True else JumpFromPad := False;
        PlayerVy := JumpPower;
        JumpActive := True;
        if SpeedBoostTime > 0 then Dec(PlayerVy, 2);
        PlayerVy := PlayerVy div 3;
        IdleTimer := 0;
        JumpAnimPhase := 8;
        Swimming := True;
        LastJumpFrame := GameTick;
      end
      else if (PlayerY > WaterLevel) and HeadFree and ((Keys[KeyCfg[KeyJump]] <> 0) or JumpPressed) then
      begin
        LookCounter := 0;
        LookOffset := 0;
        if JumpPressed then JumpFromPad := True else JumpFromPad := False;
        PlayerVy := JumpPower;
        JumpActive := True;
        if SpeedBoostTime > 0 then Dec(PlayerVy, 2);
        IdleTimer := 0;
        JumpAnimPhase := 8;
        LastJumpFrame := GameTick;
      end;
      if JumpFromPad then
      begin
        if JumpActive and (PlayerVy < 0) and not JumpPressed then
          if PlayerY > WaterLevel then Inc(PlayerVy, GravityTick) else Inc(PlayerVy);
      end
      else if JumpActive and (PlayerVy < 0) and (Keys[KeyCfg[KeyJump]] = 0) then
        if PlayerY > WaterLevel then Inc(PlayerVy, GravityTick) else Inc(PlayerVy);
      if (Keys[KeyCfg[KeySpecial]] <> 0) or NextWeaponPressed then
      begin
        NextWeaponPressed := False;
        IdleTimer := Weapon;
        WeaponAmmo[WeaponBlaster] := 1;
        repeat
          Inc(Weapon);
          asm and Weapon,7 end;
        until WeaponAmmo[Weapon] > 0;
        Keys[KeyCfg[KeySpecial]] := 0;
        if Weapon = IdleTimer then WeaponIconRows := -1;
        IdleTimer := 0;
      end
      else if WeaponAmmo[Weapon] = 0 then
      begin
        for I := WeaponLevelSpecific downto WeaponBlaster do
          if I = WeaponBlaster then
          begin
            Weapon := WeaponBlaster;
            Break;
          end
          else if WeaponAmmo[I] > 0 then
          begin
            Weapon := I;
            Break;
          end;
        if LastWeapon <> Weapon then LastWeapon := Weapon;
      end;
      if (BirdState <> 0) and EnemyInRange and (Abs(GameTick - BirdShotTick) > $10) then
      begin
        BirdShotTick := GameTick;
        if FacingRight then
          with AnimDefs^[BirdAnimRight] do FireShot(HotX + BirdX, HotY + BirdY, 1, BirdShotKind, 1)
        else
          with AnimDefs^[BirdAnimLeft] do FireShot(HotX + BirdX, HotY + BirdY, -1, BirdShotKind, 1);
      end;
      if ((Keys[KeyCfg[KeyFire]] <> 0) or FirePressed) and (DeathTimer = 0) then
      begin
        WallPushTicks := 0;
        { with fast fire a new shot may come FireInterval + 1 passes after the last one }
        if FastFire then
          if (GameTick > LastShotTick + FireInterval) or (GameTick < LastShotTick - FireInterval) then FireHeld := False;
        if not FireHeld then
        begin
          FireHeld := True;
          if (CamMode = 2) and (TallyTicks > $8C) then FinishResultTally;
          IdleTimer := 0;
          LastShotTick := GameTick;
          ShotThisFrame := True;
          PlayerFrame := 0;
          if Weapon > WeaponBlaster then Dec(WeaponAmmo[Weapon]);
          Shot := Weapon;
          if Shot = WeaponLevelSpecific then Shot := Weapon4Shot;
          if Weapon > WeaponLevelSpecific then
          begin
            if Weapon = WeaponUnused then
              { nothing }
            else
              DetonateAllActors;
            for I := WeaponLevelSpecific downto WeaponBlaster do
              if I = WeaponBlaster then
              begin
                Weapon := WeaponBlaster;
                Break;
              end
              else if WeaponAmmo[I] > 0 then
              begin
                Weapon := I;
                Break;
              end;
          end
          else if Crouching and (HeroSpeedX = 0) then
          begin
            if FacingRight then
              with AnimDefs^[HeroAnimTab[HeroCrouchR]] do FireShot(HotX + PlayerCol, HotY + PlayerY, 1, Shot, 1)
            else
              with AnimDefs^[HeroAnimTab[HeroCrouchL]] do FireShot(HotX + PlayerCol, HotY + PlayerY, -1, Shot, 1);
          end
          else if FacingRight then
            with AnimDefs^[HeroAnimTab[HeroShootR]] do FireShot(HotX + PlayerCol, HotY + PlayerY, 1, Shot, 1)
          else
            with AnimDefs^[HeroAnimTab[HeroShootL]] do FireShot(HotX + PlayerCol, HotY + PlayerY, -1, Shot, 1);
        end;
      end
      else
        FireHeld := False;
    end;
    { 5. Idle timer: after IdleLimit passes without input the bored animation runs for 512 passes. }
    if (FlyMode = 0) and not Swimming and (IdleTimer >= IdleLimit) then
    begin
      if IdleTimer < $7FFF then
      begin
        IdleTimer := $7FFF;
        PlayerFrame := 0;
        IdleAnimNo := HeroBoredL;
        PlaySfx(SfxBored);
      end
      else
      begin
        Inc(IdleTimer);
        if IdleTimer > $81FF then
        begin
          PlayerFrame := 0;
          IdleTimer := 0;
        end;
      end;
      IdleAnimActive := True;
    end
    else
      Inc(IdleTimer);
    { 6. Wind and tubes set or push the speed. WindSnap (Par18) <> 0 sets the speed to (WindX, WindY) at once, where
      WindX is the event's Facing, up to 127 before the speed limits of step 7. Otherwise the speed moves towards the
      wind's by 1 per pass up to it; a key held against the wind does not brake: it adds 1 per 8 passes in the wind's
      direction with no WindX cap. WindY is -Par16 when Par17 = 1 (upwards), else +Par16; leaving an upward wind gives
      HeroSpeedY := WindY * 4 (CheckPlayerTiles). }
    MoveDir := 0;
    if InWind then
      if WindSnap <> 0 then
      begin
        HeroSpeedX := WindX;
        HeroSpeedY := WindY;
      end
      else
      begin
        if WindX > 0 then
        begin
          if (Keys[KeyCfg[KeyLeft]] <> 0) or (JoyDirX = -1) then
          begin
            if (GameTick and 7) = 0 then Inc(HeroSpeedX);
          end
          else if HeroSpeedX < WindX then Inc(HeroSpeedX);
        end
        else if WindX < 0 then
        begin
          if (Keys[KeyCfg[KeyRight]] <> 0) or (JoyDirX = 1) then
          begin
            if (GameTick and 7) = 0 then Dec(HeroSpeedX);
          end
          else if HeroSpeedX > WindX then Dec(HeroSpeedX);
        end;
        if WindY > 0 then
        begin
          if (Keys[KeyCfg[KeyUp]] <> 0) or (JoyDirY = -1) then
          begin
            if (GameTick and 7) = 0 then Inc(HeroSpeedY);
          end
          else if HeroSpeedY < WindY then Inc(HeroSpeedY);
        end
        else if WindY < 0 then
        begin
          if (Keys[KeyCfg[KeyDown]] <> 0) or (JoyDirY = 1) then
          begin
            if (GameTick and 7) = 0 then Dec(HeroSpeedY);
          end
          else if HeroSpeedY > WindY then Dec(HeroSpeedY);
        end;
      end;
    { 7. Horizontal move: the probe columns are +0 (left) and +8 (right) at y +6 and +$12; the move happens when either
      probe is free, else the speed is zeroed. Speed limits per frame: 6 (2 under water); with speed boost or wind
      MaxSpeedX (8/10/12 by difficulty; 4 under water). After the move a blocked foot probe means a slope: the hero is
      lifted by the speed (45 degree slopes, speed capped at 5) and, when walking down, dropped back onto the floor. }
    Unread3650 := True;
    if HeroSpeedX < 0 then
    begin
      if PlayerX <= 0 then HeroSpeedX := 0;
      MoveDir := -1;
      if CellFree((PlayerX shr 2) + 0, PlayerY + 6) or CellFree((PlayerX shr 2) + 0, PlayerY + $12) then
      begin
        if (SpeedBoostTime > 0) or InWind then
        begin
          if PlayerY > WaterLevel then
          begin
            if HeroSpeedX < -4 then HeroSpeedX := -4;
          end
          else if -MaxSpeedX > HeroSpeedX then HeroSpeedX := -MaxSpeedX;
        end
        else if PlayerY > WaterLevel then
        begin
          if HeroSpeedX < -2 then HeroSpeedX := -2;
        end
        else if HeroSpeedX < -6 then HeroSpeedX := -6;
        PlayerX := PlayerX + HeroSpeedX;
        if not CellFree(PlayerX shr 2, PlayerY + $1E) then
        begin
          if FlyMode = FlyAirboard then
          begin
            if CellFree(PlayerX shr 2, PlayerY + HeroSpeedX - 1) or InOneWayTile then
              PlayerY := PlayerY + HeroSpeedX;
          end
          else
            PlayerY := PlayerY + HeroSpeedX;
          if PlayerY < 0 then PlayerY := 0;
          if (SpeedBoostTime = 0) and (HeroSpeedX < -5) then HeroSpeedX := -5;
        end
        else if (PlayerVy >= 0) and (FlyMode = 0) and not CellFree((PlayerX shr 2) + 4, PlayerY + $20 - HeroSpeedX) then
          for I := 0 to -HeroSpeedX - 1 do
            if CellFree((PlayerX shr 2) + 3, PlayerY + $20) then
              Inc(PlayerY)
            else
              Break;
        if PlayerX < 0 then PlayerX := 0;
      end
      else
        HeroSpeedX := 0;
    end
    else if HeroSpeedX > 0 then
    begin
      MoveDir := 1;
      if CellFree((PlayerX shr 2) + 8, PlayerY + 6) or CellFree((PlayerX shr 2) + 8, PlayerY + $12) then
      begin
        if (SpeedBoostTime > 0) or InWind then
        begin
          if PlayerY > WaterLevel then
          begin
            if HeroSpeedX > 4 then HeroSpeedX := 4;
          end
          else if HeroSpeedX > MaxSpeedX then HeroSpeedX := MaxSpeedX;
        end
        else if PlayerY > WaterLevel then
        begin
          if HeroSpeedX > 2 then HeroSpeedX := 2;
        end
        else if HeroSpeedX > 6 then HeroSpeedX := 6;
        PlayerX := PlayerX + HeroSpeedX;
        if not CellFree((PlayerX shr 2) + 7, PlayerY + $1E) then
        begin
          if FlyMode = FlyAirboard then
          begin
            if CellFree((PlayerX shr 2) + 7, PlayerY - HeroSpeedX - 1) or InOneWayTile then
              PlayerY := PlayerY - HeroSpeedX;
          end
          else
            PlayerY := PlayerY - HeroSpeedX;
          if PlayerY < 0 then PlayerY := 0;
          if (SpeedBoostTime = 0) and (HeroSpeedX > 5) then HeroSpeedX := 5;
        end
        else if (PlayerVy >= 0) and (FlyMode = 0) and not CellFree((PlayerX shr 2) + 3, PlayerY + $20 + HeroSpeedX) then
          for I := 0 to HeroSpeedX - 1 do
            if CellFree((PlayerX shr 2) + 4, PlayerY + $20) then
              Inc(PlayerY)
            else
              Break;
        if PlayerX > $1FE0 then PlayerX := $1FE0;
      end
      else
        HeroSpeedX := 0;
    end;
    { 8. Vertical speed and move: the loops run 0..|HeroSpeedY|, so the hero moves |speed|+1 pixels per frame and stops at
      the first blocked pixel. Falling speed is capped at 5 (8 with speed boost or wind); rising at 5 in a jump
      (12 otherwise). }
    if DeathTimer > 0 then
    begin
      HeroSpeedX := 0;
      HeroSpeedY := 0;
      PlayerVy := 4;
    end;
    if PlayerVy < 0 then
    begin
      if PlayerY > WaterLevel then
      begin
        if (GameTick and 3) = (LastJumpFrame and 3) then Inc(PlayerVy);
        HeroSpeedY := PlayerVy;
        if HeroSpeedY < -3 then HeroSpeedY := -3;
      end
      else
      begin
        if (GameTick and 1) = (LastJumpFrame and 1) then Inc(PlayerVy);
        HeroSpeedY := PlayerVy;
      end;
    end
    else if PlayerY > WaterLevel then
    begin
      HeroSpeedY := 0;
      if (Keys[KeyCfg[KeyDown]] <> 0) or (JoyDirY = 1) then HeroSpeedY := 1;
      if SpeedBoostTime > 0 then Inc(HeroSpeedY, FrameParity shl 1)
      else Inc(HeroSpeedY, FrameParity);
    end
    else if FlyMode = 0 then
      if (GameTick and 1) = (LastJumpFrame and 1) then Inc(HeroSpeedY);
    if HeroSpeedY < 0 then
    begin
      if HeadFree then
      begin
        if JumpActive then
        begin
          if HeroSpeedY < -5 then HeroSpeedY := -5;
        end
        else if HeroSpeedY < -$C then HeroSpeedY := -$C;
        if InOneWayTile then
          Inc(PlayerY, HeroSpeedY)
        else
          for I := 0 to -HeroSpeedY do
          begin
            Dec(PlayerY);
            if (PlayerY <= 0) or
              (not CellFree((PlayerX shr 2) + 3, PlayerY - 1) and not CellFree((PlayerX shr 2) + 6, PlayerY - 1)) then
            begin
              HeroSpeedY := 0;
              Break;
            end;
          end;
        if PlayerY < -1 then
        begin
          PlayerY := -1;
          PlayerVy := 0;
          HeroSpeedY := 0;
        end;
      end
      else
      begin
        PlayerVy := 0;
        HeroSpeedY := 0;
      end;
    end
    else if HeroSpeedY > 0 then
    begin
      if FeetFree then
      begin
        if (SpeedBoostTime > 0) or InWind then
        begin
          if HeroSpeedY > 8 then HeroSpeedY := 8;
        end
        else if HeroSpeedY > 5 then HeroSpeedY := 5;
        for I := 0 to HeroSpeedY do
        begin
          Inc(PlayerY);
          if not CellFree((PlayerX shr 2) + 3, PlayerY + $20) and not CellFree((PlayerX shr 2) + 6, PlayerY + $20) then
          begin
            HeroSpeedY := 0;
            Break;
          end;
        end;
        if (PlayerY >= $7E0) and (DeathTimer = 0) then
        begin
          DeathTimer := $3C;
          DeathFrame := 0;
        end;
      end
      else
      begin
        KnockedBack := False;
        HeroSpeedY := 0;
      end;
    end;
    PlayerCol := PlayerX shr 2;
    { 9. Actors move and fight (Actors); platforms set PlatformDX/DY. }
    UpdateActors;
    { 10. Hero animation choice, every second frame or when a shot was fired: HeroAnim first holds a HeroAnimTab slot
      (HeroWalkL..), and is replaced by that slot's animation number at the end. }
    if (FrameParity <> 0) or ShotThisFrame then
    begin
      if KnockedBack and (FlyMode = 0) then
      begin
        if HitFacing then HeroAnim := HeroHurtR else HeroAnim := HeroHurtL;
      end
      else if PlayerY > WaterLevel then
      begin
        if FacingRight then HeroAnim := HeroSwimR else HeroAnim := HeroSwimL;
      end
      else if FlyMode = FlyAirboard then
      begin
        if KnockedBack then
        begin
          if HitFacing then HeroAnim := HeroBoardR else HeroAnim := HeroBoardL;
        end
        else if FacingRight then HeroAnim := HeroBoardR else HeroAnim := HeroBoardL;
      end
      else if (((Keys[KeyCfg[KeyRight]] <> 0) and (Keys[KeyCfg[KeyLeft]] = 0)) or (JoyDirX = 1)) and (not NoFloorFar) then
      begin
        if HeroSpeedX = 0 then
        begin
          HeroAnim := HeroWalkR;
          if not CellFree(PlayerCol + 8, PlayerY + 8) and not CellFree(PlayerCol + 8, PlayerY + $12) then
          begin
            if WallPushTicks > $34 then HeroAnim := HeroLeanR;
            Inc(WallPushTicks);
            if (WallPushTicks and $3F) = $34 then
              if FacingRight then PlaySfxPan(SfxPush, $14) else PlaySfxPan(SfxPush, $3C);
          end;
        end
        else if HeroSpeedX < 0 then
        begin
          if SlideMode = 1 then HeroAnim := HeroBoardL else HeroAnim := HeroSkidL;
        end
        else if HeroSpeedX >= 4 then HeroAnim := HeroRunR
        else HeroAnim := HeroWalkR;
      end
      else if (((Keys[KeyCfg[KeyLeft]] <> 0) and (Keys[KeyCfg[KeyRight]] = 0)) or (JoyDirX = -1)) and (not NoFloorFar) then
      begin
        if HeroSpeedX = 0 then
        begin
          HeroAnim := HeroWalkL;
          if not CellFree(PlayerCol, PlayerY + 8) and not CellFree(PlayerCol, PlayerY + $12) then
          begin
            if WallPushTicks > $34 then HeroAnim := HeroLeanL;
            Inc(WallPushTicks);
            if (WallPushTicks and $3F) = $34 then
              if FacingRight then PlaySfxPan(SfxPush, $14) else PlaySfxPan(SfxPush, $3C);
          end;
        end
        else if HeroSpeedX > 0 then
        begin
          if SlideMode = 1 then HeroAnim := HeroBoardR else HeroAnim := HeroSkidR;
        end
        else if HeroSpeedX <= -4 then HeroAnim := HeroRunL
        else HeroAnim := HeroWalkL;
      end
      else if Swimming then
      begin
        if FacingRight then HeroAnim := HeroSwimR else HeroAnim := HeroSwimL;
      end
      else if (HeroSpeedX = 0) and (LookOffset <> 0) then
      begin
        if LookOffset < 0 then HeroAnim := HeroLookUp
        else if LastShotTick + 8 > GameTick then
        begin
          if FacingRight then HeroAnim := HeroCrouchR else HeroAnim := HeroCrouchL;
        end
        else HeroAnim := HeroLookDown;
      end
      else if (HeroSpeedY < 0) and FeetFree then
      begin
        if not JumpActive then
        begin
          if FacingRight then HeroAnim := HeroSpringR else HeroAnim := HeroSpringL;
        end
        else if JumpAnimPhase < 3 then
        begin
          if FacingRight then HeroAnim := HeroSpinR else HeroAnim := HeroSpinL;
        end
        else if SpeedBoostTime > 0 then
        begin
          if FacingRight then HeroAnim := HeroRunR else HeroAnim := HeroRunL;
        end
        else if FacingRight then HeroAnim := HeroJumpR
        else HeroAnim := HeroJumpL;
      end
      else if Crouching then
      begin
        if FacingRight then HeroAnim := HeroCrouchR else HeroAnim := HeroCrouchL;
      end
      else if FeetFree and NoFloorFar then
      begin
        if Abs(HeroSpeedX) > 5 then
        begin
          if FacingRight then HeroAnim := HeroRunR else HeroAnim := HeroRunL;
        end
        else if FacingRight then HeroAnim := HeroFallR
        else HeroAnim := HeroFallL;
      end
      else if IdleAnimActive then
        HeroAnim := IdleAnimNo
      else
      begin
        if HeroSpeedX < 0 then
        begin
          if SlideMode = 1 then HeroAnim := HeroBoardL else HeroAnim := HeroStopL;
        end
        else if HeroSpeedX > 0 then
        begin
          if SlideMode = 1 then HeroAnim := HeroBoardR else HeroAnim := HeroStopR;
        end
        else if OnBridge then
        begin
          if FacingRight then HeroAnim := HeroStandR else HeroAnim := HeroStandL;
        end
        else if OnPlatform then
        begin
          if FacingRight then
          begin
            if PlatformSide > 0 then HeroAnim := HeroEdgeR else HeroAnim := HeroStandR;
          end
          else if PlatformSide < 0 then HeroAnim := HeroEdgeL
          else HeroAnim := HeroStandL;
        end
        else if FacingRight and LedgeRight then HeroAnim := HeroEdgeR
        else if (not FacingRight) and LedgeLeft then HeroAnim := HeroEdgeL
        else if FacingRight then HeroAnim := HeroStandR
        else HeroAnim := HeroStandL;
        if (LastShotTick + 8 > GameTick) and (GameTick > LastShotTick) then
          if FacingRight then HeroAnim := HeroShootR else HeroAnim := HeroShootL;
      end;
      HeroAnim := HeroAnimTab[HeroAnim];
    end;
    { 11. Carried by a platform (set by HeroVsActors, PlatformDX/DY by the platform's actor in UpdateActors): one pixel
      at a time, blocked by walls; a ceiling above a rising platform pushes the hero down 13 pixels and sideways with
      the hurt sound (no energy lost). }
    if OnPlatform then
    begin
      if PlatformDX > 0 then
      begin
        for I := 0 to PlatformDX - 1 do
          if CellFree(PlayerCol + 8, PlayerY + 8) and CellFree(PlayerCol + 8, PlayerY + $12) then
          begin
            Inc(PlayerX);
            PlayerCol := PlayerX shr 2;
          end;
      end
      else if PlatformDX < 0 then
        for I := 0 downto PlatformDX + 1 do
          if CellFree(PlayerCol + 1, PlayerY + 8) and CellFree(PlayerCol + 1, PlayerY + $12) then
          begin
            Dec(PlayerX);
            PlayerCol := PlayerX shr 2;
          end;
      if PlatformDY > 0 then
      begin
        for I := 0 to PlatformDY - 1 do
          if CellFree(PlayerCol + 2, PlayerY + $1F) and CellFree(PlayerCol + 6, PlayerY + $1F) and
            (PlayerY < $7FF) then
            Inc(PlayerY);
      end
      else if (PlatformDY < 0) and (PlayerY > 0) then
      begin
        Inc(PlayerY, PlatformDY);
        if not CellFree(PlayerCol + 2, PlayerY + 3) or not CellFree(PlayerCol + 6, PlayerY + 3) then
        begin
          JumpAnimPhase := $A;
          if FacingRight then HeroSpeedX := -4 else HeroSpeedX := 4;
          PlayerVy := -1;
          JumpActive := False;
          Inc(PlayerY, $D);
          PlaySfx(SfxHurt);
        end;
      end;
    end;
    { 12. Screen shake, camera and scrolling, then the frame counters. }
    if (ShakeFrames > 0) and ((GameTick and 3) = 0) then
    begin
      Dec(ShakeFrames);
      ShakeX := -10 + Random($14);
      ShakeY := -10 + Random($14);
    end;
    { Camera. The hero is kept at ScrollX + $92; the request is the distance, limited to MaxSpeedX pixels per frame, and
      the hero's own speed when centred. Vertically a 2-pixel dead zone at ScrollY + $4E..$50 (shifted by LookOffset) with
      MaxSpeedY; the Y request is then smoothed as (Req div 2 + Req + previous smoothed value) div 2: the history slot of
      this pass already holds the raw request and is overwritten by the result (a recursive filter). X is not smoothed
      (CamStepXHist is written and never read). LevelKind >= 3 moves the zone down (rows $1E / $32 above). CamMode: 0 play
      (camera follows the hero), 1 end of level: glides to CamTargetX/Y at up to 2 pixels per frame, 2 the tally runs
      (results screen, frozen enemy shots, HeroVsActors off), 3 the tally is finished. }
    if CamMode = 0 then
    begin
      if PlayerX < ScrollX + $92 then
      begin
        ScrollReqX := PlayerX - (ScrollX + $92) + ShakeX;
        if -MaxSpeedX > ScrollReqX then ScrollReqX := -MaxSpeedX;
      end
      else if PlayerX > ScrollX + $92 then
      begin
        ScrollReqX := PlayerX - (ScrollX + $92) + ShakeX;
        if ScrollReqX > MaxSpeedX then ScrollReqX := MaxSpeedX;
      end
      else
        ScrollReqX := HeroSpeedX + ShakeX;
      if LevelKind >= 3 then
      begin
        if LevelKind = 3 then I := ScrollY + $1E - LookOffset
        else I := ScrollY + $32 - LookOffset;
        if I + $4E > PlayerY then
        begin
          if PlayerY >= 0 then ScrollReqY := PlayerY - (I + $4E) + ShakeY;
          if -MaxSpeedY > ScrollReqY then ScrollReqY := -MaxSpeedY;
        end
        else if I + $50 < PlayerY then
        begin
          ScrollReqY := PlayerY - (I + $50) + ShakeY;
          if ScrollReqY > MaxSpeedY then ScrollReqY := MaxSpeedY;
        end
        else
          ScrollReqY := HeroSpeedY + ShakeY;
      end
      else if ScrollY + $4E - LookOffset > PlayerY then
      begin
        if PlayerY >= 0 then ScrollReqY := PlayerY - (ScrollY + $4E - LookOffset) + ShakeY;
        if -MaxSpeedY > ScrollReqY then ScrollReqY := -MaxSpeedY;
      end
      else if ScrollY + $50 - LookOffset < PlayerY then
      begin
        ScrollReqY := PlayerY - (ScrollY + $50 - LookOffset) + ShakeY;
        if ScrollReqY > MaxSpeedY then ScrollReqY := MaxSpeedY;
      end
      else
        ScrollReqY := HeroSpeedY + ShakeY;
      if ShakeY > 0 then Dec(ShakeY)
      else if ShakeY < 0 then Inc(ShakeY);
      if ShakeX > 0 then Dec(ShakeX)
      else if ShakeX < 0 then Inc(ShakeX);
      CamStepXHist[CamHistSlot] := ScrollReqX;
      CamStepYHist[CamHistSlot] := ScrollReqY;
      ScrollReqY := ScrollReqY div 2;
      for I := 0 to 1 do
        Inc(ScrollReqY, CamStepYHist[I]);
      ScrollReqY := ScrollReqY div 2;
      CamStepYHist[CamHistSlot] := ScrollReqY;
      Inc(CamHistSlot);
      if CamHistSlot > 1 then CamHistSlot := 0;
    end
    else
    begin
      LookOffset := 0;
      LookCounter := 0;
      ScrollReqX := 0;
      ScrollReqY := 0;
      if CamMode = 1 then
      begin
        if Abs(CamTargetY - ScrollY) > 1 then
        begin
          ScrollReqY := CamTargetY - ScrollY;
          if ScrollReqY > 2 then ScrollReqY := 2
          else if ScrollReqY < -2 then ScrollReqY := -2;
        end;
        if Abs(CamTargetX - ScrollX) > 1 then
        begin
          ScrollReqX := CamTargetX - ScrollX;
          if ScrollReqX > 2 then ScrollReqX := 2
          else if ScrollReqX < -2 then ScrollReqX := -2;
        end;
        if (Abs(CamTargetY - ScrollY) <= 1) and (Abs(CamTargetX - ScrollX) <= 1) then CamMode := 2;
      end;
    end;
    { Display pages alternate every frame: VisPageOfs is the page just drawn, shown after the frame. FrameParity
      is not reset by PlayLevel: a level inherits it from the previous level or bonus stage. }
    FrameParity := Byte(FrameParity = 0);
    ScrollBy;
    PlayerCol := PlayerX shr 2;
    WinCol := ScrollCol shr 3;
    WinRow := ScrollY shr 5;
    VisPageOfs := PageBaseOfs;
    if FrameParity <> 0 then Inc(VisPageOfs, PageBytes);
    Inc(GameTick);
    GravityTick := Byte((GameTick and 3) = 0);
    if LevelEndTimer > 0 then Inc(LevelEndTimer);
    { 13. Tiles entering the window start actors, spikes act. 14. The hero is queued for drawing and dies or lives. }
    UpdateTileWindow;
    UpdateHero;
    { 15. Hero against actors (not while the results are shown or the hero is dying). }
    if (CamMode < 2) and (DeathTimer = 0) then HeroVsActors;
    { 16. Shots, sparks and effects move and are queued; the status panel is refreshed. }
    UpdateShots;
    UpdateSparks;
    UpdateFx;
    UpdateStatus;
    if SpeakerOnly and (SpeakerSfxOn > 0) and (SpkTicks > 0) then Sound(SpkFreq) else NoSound;
    { 17. Draw the frame; water line and results screen are drawn on top. }
    RenderFrame;
    if ((LevelTheme >= 3) and (LevelTheme < 8)) or (LevelTheme = $B) then UpdateWaterLine;
    if CamMode >= 2 then DrawResultsScreen;
    DrawQueueLen := 0;
    FillBytes(DrawQueue, $400, 0);
    if SoundReady then PollMusic;
    { 18. Page flip: wait until the retrace has ended, load the CRTC start address, wait for the next retrace start, then set
      the pixel panning (ScrollX and 3, in units of 2) of the attribute controller. This locks the loop to the display
      refresh; the timer interrupt (70 Hz, Clock) runs independently. }
    asm
      mov dx,VgaStatus
@1:   in al,dx
      test al,8
      jnz @1
      mov dx,VgaCrtcIndex
      mov bx,VisPageOfs
      mov ah,bh
      mov al,0Ch
      out dx,ax
      mov ah,bl
      mov al,0Dh
      out dx,ax
      mov dx,VgaStatus
@2:   in al,dx
      test al,8
      jz @2
      mov dx,VgaAttrIndex
      mov al,33h
      out dx,al
      mov ax,ScrollX
      and ax,3
      shl ax,1
      out dx,al
      sti
    end;
    AnimateLevelPalette;
    StepFade;
    if (LevelEndTimer > 0) and SoundReady then
    begin
      if SavedMusicVolume > 2 then Dec(SavedMusicVolume, 2) else SavedMusicVolume := 1;
      if SavedSfxVolume > 4 then Dec(SavedSfxVolume, 4) else SavedSfxVolume := 1;
      SetMusicVolume(SavedMusicVolume);
      SetSfxVolume(SavedSfxVolume);
    end;
    if PauseRequest = 1 then
    begin
      if SoundReady then
      begin
        StopSound;
        for I := 0 to 9 do
          WaitRetrace;
      end;
      CheatInput;
      if SoundReady and SongLoaded then StartSong;
      PauseRequest := 0;
    end;
    if SlowMotion then
    begin
      WaitRetrace;
      if SoundReady then PollMusic;
    end;
    StepSpeakerSfx;
  until LevelEndTimer > $40;
  NoSound;
  if SoundReady and not SpeakerOnly then SongPlaying := True;
  SetBorderColor($1F);
  while FadeOn do
  begin
    WaitRetrace;
    StepFadeSync;
    if SoundReady then
    begin
      if SavedMusicVolume > 4 then Dec(SavedMusicVolume, 4) else SavedMusicVolume := 1;
      if SavedSfxVolume > 4 then Dec(SavedSfxVolume, 4) else SavedSfxVolume := 1;
      SetMusicVolume(SavedMusicVolume);
      SetSfxVolume(SavedSfxVolume);
      PollMusic;
    end;
  end;
  if SoundReady and (SavedMusicVolume > 1) then
    repeat
      WaitRetrace;
      if SavedMusicVolume > 4 then Dec(SavedMusicVolume, 4) else SavedMusicVolume := 1;
      if SavedSfxVolume > 8 then Dec(SavedSfxVolume, 8) else SavedSfxVolume := 1;
      SetMusicVolume(SavedMusicVolume);
      SetSfxVolume(SavedSfxVolume);
      PollMusic;
    until SavedMusicVolume = 1;
  if SoundReady then DrvFn28;
end;

begin
  PageBaseOfs := FirstPage;
  VisPageOfs := PageBaseOfs;
  HeroAnim := HeroWalkR;
  FrameParity := 1;
  FacingRight := True;
  PlayerFrame := 0;
  ScrollWrap := 0;
  Weapon := WeaponBlaster;
  WinPrevCol := 0;
  WinPrevRow := 0;
  GameTick := 0;
  OnPlatform := False;
  PlatformDX := 0;
  PlatformDY := 0;
  Crouching := False;
  MoveDir := 0;
  Unread364E := 0;
  HurtTimer := 0;
  InvincibleWarnSfx := 0;
end.
