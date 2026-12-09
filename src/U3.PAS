unit U3;
{ Bonus level: the rotating 3D bonus stage (BONUSMAP.0xx map, BONUS.000 graphics) (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  BonusHit = record
    Ev, X, Y, Ofs: Word;
  end;

const
  QuitMsg: string[8] = 'QUIT Y/N';
  GemsShown: Word = 1;
  C_0190: Word = 1;
  C_0192: Word = 1;
  FloorOrgBias: Longint = $800000;
  HeroAnimByAngle: array[0..7] of Byte = ($13, $15, $16, $17, $18, $19, $1A, $1C);

var
  FrameCount: Word;
  DrawMode: Word;
  HitIdx: Integer;
  TurnSpeed: Integer;
  ForwardSpeed: Integer;
  JumpY: Integer;
  CamTileX: Integer;
  CamTileY: Integer;
  SpriteTop: array[0..1] of Integer;
  FloorOrgX, FloorOrgY: Longint;
  CamX, CamY: Longint;
  JumpPhase: Integer;
  JumpVel: Integer;
  FloorDivVel: Integer;
  StartTileX: Word;
  TexX: Word;
  StartTileY: Word;
  TexY: Word;
  CamAngle: Integer;
  RunFrame: Integer;
  W_2886: Integer;
  B_2888: Byte;
  U_2889: Byte;
  W_288A: Word;
  FloorDiv: Integer;
  TileSeg: Word;
  MapSeg: Word;
  FloorTexSeg: Word;
  EventSeg: Word;
  DashTimer: Integer;
  Braking: Boolean;
  U_2899: Byte;
  IntroSpin: Word;
  W_289C: Word;
  W_289E: Word;
  FrameW: array[0..511] of Byte;
  FrameH: array[0..511] of Byte;
  Hits: array[0..63] of BonusHit;
  U_2EA0: array[$2EA0..$2F1F] of Byte;
  TextBuf: string[19];
  NumBuf: string[2];
  U_2F37: Byte;
  TileSetName: string[8];
  U_2F41: Byte;
  SavedFrame: Word;
  IdleTicks, IdlePhase, IdleStep, BumpAnim: Word;
  W_2F4C: Word;
  BumpPhase: Word;
  W_2F50: Word;
  TapTimer: Word;
  B_2F54: Byte;
  U_2F55: Byte;
  GemGoal: Word;
  PauseVel: Integer;
  WarpCounter: Integer;
  PauseY: Integer;
  W_2F5E: Word;
  PausePage: Byte;
  U_2F61: Byte;
  ProjX, ProjY, ProjDepth: Integer;

procedure BonusLevel;

implementation

uses Crt, MASI, U1C, U4A, U6A, U6B, U6_2CB1, U6_3CD7, U7B, U7_3530, U7_38A2;

const
  { Collision class of each group of 16 floor tiles (indexed by tile number shr 4). }
  CellKind: array[0..15] of Byte = (0, 0, 0, 0, 0, 0, 0, 5, 0, 0, 0, 0, 1, 2, 3, 4);

const
  Page2 = $4440;  { start offset of the second screen page (VisPageOfs page flipping) }

type
  BonusTables = record
    U0: array[0..9] of Byte;
    RowOfs: array[0..599] of Word;
    U4BA: array[$4BA..$7FF] of Byte;
    FirstFrame: array[0..127] of Word;
  end;
  BonusEvent = record
    U0: array[0..3] of Byte;
    Level: Byte;
    Anim: Byte;
    Frame: Byte;
    Kind: Byte;
    U8: array[8..10] of Byte;
    Size: Byte;
    UC: Byte;
    Sound: Byte;
    UE: array[14..15] of Byte;
  end;
  BonusDrawRec = record
    PosX, PosY: Integer;
    Sprite, Attr: Byte;
    Depth: Integer;
  end;

var
  Tabs: BonusTables absolute BlockMask;
  FramePtr: array[0..511] of Pointer absolute ActorTab;
  Events: array[0..15] of BonusEvent absolute EventDefs;
  DrawList: array[0..255] of BonusDrawRec absolute DrawQueue;
  RowDistance: array[0..83] of Word absolute Paths;

{ Fills the perspective tables: row distances RowDistance, the doubled ramp at DS:89EB and the row offsets
  (multiples of 84) at DS:80F0 derived from it; the game's BlockMask/BlockPtrs memory is reused. }
procedure InitTables; assembler;
var
  Unused: Word; { keeps frame size }
asm
  mov cx, 446
  mov ax, ds
  mov es, ax
  mov di, offset RowDistance
  mov bx, 84
@1:
  mov ax, 04B0h
  mov dx, 1
  idiv cx
  stosw
  sub cx, 5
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

{ Loads BONUSMAP.0nn (header, animations, names, tile map, events, event map, properties) and the
  tile set it names (<name>.000: tiles, palette, background). }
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

{ Loads the bonus sprites from Name (BONUS.000): every sprite is compiled to code, plain sprites in 32 scaled
  sizes; the code is packed into the 64000-byte buffers segscr[6..15] and indexed by FramePtr/FrameW/FrameH. }
procedure LoadSprites(Name: string);
var
  DstPos: Word;
  I: Integer;
  U106: Word;
  Size: Word;
  W, H: Word;
  VidOfs: Word;
  Kind: Word;
  U112: Word;
  SrcSeg, SrcOfs: Word;
  U118, U11A: Word;
  SegNo, DstSeg, DstOfs: Word;
  CopySeg, CopyOfs: Word;
  Src, Dst: Pointer;
  Scale, SH, SW: Word;
  F: File;
  EndA, EndB: Longint;
  U1BC: array[0..13] of Byte; { keeps frame size }
begin
  OpenFile(Name, F);
  VidOfs := $A900;
  VideoSpriteBytes := 0;
  W_C53E := 0;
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
      P_8E54[I] := nil;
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
      for Scale := 1 to 32 do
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
      Size := CompileSpriteB(I, ScratchSeg, 0);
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
      Size := CompileSpriteA(I, ScratchSeg, 0);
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

procedure P3_0DB5; assembler;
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

{ Projects world position (X, Y) through the camera (CamX/CamY, angle CamAngle) to the screen and queues the
  sprite when it is visible; result 1 when queued. }
function ProjectSprite(X, Y: Integer; Frame, Attr: Word): Integer;
var
  U4: array[0..4] of Integer;
  RelY, RelX: Integer;
  U12: Integer;
  SX, SY, Z: Integer;
  L, L2: Longint;
  U24: array[0..3] of Integer;
  CA, CB: Integer;
  U2E: Integer;
begin
  asm
    db 66h; mov ax, word ptr CamX
    db 66h; shr ax, 9
    mov bx, X
    add bx, 10h
    shl bx, 2
    sub bx, ax
    cmp bx, 450
    jge @Off
    cmp bx, -450
    jle @Off
    mov RelX, bx
    mov ProjY, bx
    db 66h; mov ax, word ptr CamY
    db 66h; shr ax, 9
    mov bx, Y
    add bx, 10h
    shl bx, 2
    sub bx, ax
    cmp bx, 450
    jge @Off
    cmp bx, -450
    jle @Off
    mov RelY, bx
    mov ProjX, bx
    jmp @Done
  @Off:
    mov ax, 7FFFh
    mov RelX, ax
    mov RelY, ax
  @Done:
  end;
  if (RelX = $7FFF) and (RelY = $7FFF) then
  begin
    ProjectSprite := 0;
    Exit;
  end;
  asm
    mov cx, 400h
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
  L := (RelX * CA - RelY * CB) div 64;
  if (L <= -41) or (L > 450) then
  begin
    ProjectSprite := 0;
    Exit;
  end;
  Z := L;
  SY := 2024 div (Z + 41) + 112;
  L2 := (RelY * CA + RelX * CB) div 64;
  L2 := L2 * 50 div (Z div 4 + 20) + 160;
  SX := L2;
  if (SY > 0) and (SY < 210) and (SX > -8) and (SX < 320) then
  begin
    ProjY := SY;
    ProjX := SX;
    ProjDepth := Z + 100;
    QueueDraw(SX, SY, ProjDepth, Frame, Attr);
    ProjectSprite := 1;
  end
  else
    ProjectSprite := 0;
end;

{ Sorts the draw list by depth (far first) and draws it: scaled sprites (Attr+1 copies stacked upwards, the
  topmost row per FrameParity kept in SpriteTop) or, for Attr = $FF, unscaled planar sprites. }
procedure DrawSprites;
var
  Y, X, H: Integer;
  U8: Integer;
  FrameNo: Word;
  Ofs: Word;
  First: Word;
  I: Word;
  U12: Integer;
  J: Word;
  Scale: Integer;
  N: Integer;
  P: Pointer;
  U20: array[0..3] of Integer;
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
        if Depth < 100 then
          Scale := 0
        else
        begin
          Scale := ((600 - FloorDiv) div 2 + Depth) div 16;
          if Scale < 0 then
            Scale := 0
          else if Scale > 31 then
            Scale := 31;
        end;
        FrameNo := First + 31 - Scale;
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

{ One frame of the bonus stage: collects the events of the 8x8 map cells around the player, projects and queues
  them (and handles touching one), chooses the player sprite, queues it and draws the scene. }
procedure UpdateBonus;
var
  U2: array[0..4] of Integer;
  R: Integer;
  U0E: array[0..2] of Integer;
  MapX, MapY: Integer;
  U18: array[0..1] of Integer;
  N: Integer;
  U1E: array[0..2] of Integer;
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
          if (R = 1) and (ProjDepth < 180) and ((FloorDiv > 530) or (Size > 1)) and (ProjX > 96) and
            (ProjX < 204) and (ProjY > 150) and (ProjY < 190) then
          begin
            if Kind <> 8 then Mem[EventSeg:Hits[HitIdx].Ofs] := 0;
            if Kind > 0 then
            begin
              if SpeakerOnly then
                PlaySfx(Sound + 32)
              else
                PlaySfx(Sound);
              case Kind of
                1:
                  begin
                    Inc(TimeLeft, 60);
                    if TimeLeft > 599 then TimeLeft := 599;
                  end;
                2: Inc(BonusGems);
                7:
                  begin
                    LevelEndTimer := 1;
                    LevelResult := 2;
                    FillBytes(FadePal, $300, 0);
                    StartFade(@FadePal, @PalA, $3F);
                  end;
                8:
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
  P3_0DB5;
  DrawSprites;
  if (LevelEndTimer = 0) and (BonusGems >= GemGoal) then
  begin
    LevelResult := 0;
    LevelEndTimer := 1;
    asm
      les di, Ptr6304
      mov cx, 180h
      cld
      mov ax, 3F3Fh
      rep stosw
    end;
    StartFade(@FadePal, @PalA, $3F);
  end;
end;

{ Draws the rotated floor: 84 rows (distance RowDistance) sampled from the 256x256 texture at FloorTexSeg around the
  player position FloorOrgX/FloorOrgY, turned by CamAngle. }
procedure DrawFloor; assembler;
var
  U2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  U14: Word;
  W16: Word;
asm
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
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
  mov bx, 0FFE2h
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, 414Ch
  add di, VisPageOfs
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, 54h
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
  mov W16, cx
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
  push ds
  mov ds, FloorTexSeg
  push bp
  mov bp, W16
  mov bh, ch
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

{ DrawFloor at half horizontal resolution: planes 0+1 then planes 2+3 with the sample positions shifted by half
  a step, 80 bytes per row. }
procedure DrawFloorFast; assembler;
var
  U2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  U14: Word;
  W16: Word;
  Step2: Word;
  SaveU, SaveV: Word;
  SaveStep: Word;
asm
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
  mov bx, 0FFE2h
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, 414Ch
  add di, VisPageOfs
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, 54h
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
  mov W16, cx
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
  mov SaveV, cx
  mov SaveU, dx
  mov SaveStep, si
  mov dx, 3C4h
  mov ax, 302h
  out dx, ax
  mov dx, SaveU
  push ds
  mov ds, FloorTexSeg
  push bp
  mov bp, W16
  mov bh, ch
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
  mov dx, 3C4h
  mov ax, 0C02h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, W16
  mov Step2, si
  mov si, SaveStep
  sar SaveStep, 1
  sar W16, 1
  add cx, SaveStep
  add dx, W16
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

{ DrawFloor at full resolution, one plane per pass (4 passes, each shifted by a quarter step). }
procedure DrawFloorFull; assembler;
var
  U2: Word;
  Rows: Word;
  RowIdx: Word;
  SinA, CosA: Integer;
  StepU, StepV: Integer;
  V, U: Word;
  U14: Word;
  W16: Word;
  Step2: Word;
  SaveU, SaveV: Word;
  SaveStep: Word;
asm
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
  mov bx, 0FFE2h
  mov ax, SinA
  imul bx
  mov StepU, ax
  mov ax, CosA
  imul bx
  neg ax
  mov StepV, ax
  mov di, 414Ch
  add di, VisPageOfs
  mov RowIdx, 0
  mov es, SegA000
  mov Rows, 54h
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
  mov W16, cx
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
  mov SaveV, cx
  mov SaveU, dx
  mov SaveStep, si
  mov dx, 3C4h
  mov ax, 102h
  out dx, ax
  mov dx, SaveU
  push ds
  mov ds, FloorTexSeg
  push bp
  mov bp, W16
  mov bh, ch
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
  mov dx, 3C4h
  mov ax, 202h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, W16
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  mov ax, W16
  sar ax, 2
  add dx, ax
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
  mov dx, 3C4h
  mov ax, 402h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, W16
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  add cx, ax
  mov ax, W16
  sar ax, 2
  add dx, ax
  add dx, ax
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
  mov dx, 3C4h
  mov ax, 802h
  out dx, ax
  mov dx, SaveU
  mov cx, SaveV
  mov si, W16
  mov Step2, si
  mov si, SaveStep
  mov ax, SaveStep
  sar ax, 2
  add cx, ax
  add cx, ax
  add cx, ax
  mov ax, W16
  sar ax, 2
  add dx, ax
  add dx, ax
  add dx, ax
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

{ Sky colour per screen row above the horizon (four pixels per dword, code-resident table read by DrawSky). }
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

{ Draws the sky above the horizon row Horizon (at most 80) from SkyRows and the 80-row background strip (offset
  8880h or 98C0h in video memory, scrolled by CamAngle) below it. }
procedure DrawSky(Horizon: Integer); assembler;
asm
  push ds
  mov ax, 0F02h
  mov dx, 3C4h
  out dx, ax
  mov si, 8880h
  mov ax, CamAngle
  shr ax, 1
  jae @Even
  add si, 1040h
@Even:
  and ax, 7Fh
  add si, ax
  cmp Horizon, 50h
  jle @Clip
  mov Horizon, 50h
@Clip:
  mov di, VisPageOfs
  mov ax, Horizon
  mov bx, 54h
  mul bx
  add di, ax
  mov bx, Horizon
  shl bx, 2
  mov dx, 60h
  sub dx, Horizon
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  cld
@Sky:
  db 66h; mov ax, word ptr cs:[bx + offset SkyRows]
  add bx, 4
  mov cx, 15h
  db 66h; rep stosw
  dec dx
  jne @Sky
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
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
end;

{ Keeps the 256x256 floor texture at FloorTexSeg in step with the camera: renders the texture columns/rows that
  scrolled in from the 32x32-pixel tiles (TileSeg) named by the 256x256 tile map (MapSeg). }
procedure UpdateFloorTexture;
var
  CX, CY: Word;
  X, Y: Word;
  I: Word;
  U0C, U0E: Word;
  T: Word;
  C: Byte;
begin
  CX := (CamX shr 11) and $1FFF;
  CY := (CamY shr 11) and $1FFF;
  X := CX;
  Y := CY;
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

{ Puts the camera 256 texels ahead so that UpdateFloorTexture redraws the whole floor texture. }
procedure ResetFloorTexture;
var
  U2: Word;
begin
  U2 := 0;
  TexX := (CamX shr 11) and $1FFF;
  TexY := (CamY shr 11) and $1FFF;
  Inc(CamX, $80000);
  UpdateFloorTexture;
end;

{ Colour cycling: rotates five 16-colour ranges of PalA and sends colours 192..255 and 112..127 to the DAC
  (unless a fade is running). }
procedure CyclePalette;
var
  P: Word;
  U4: array[0..7] of Byte;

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
    mov ax, word ptr PalA[bx + di]
    mov word ptr PalA[bx + si], ax
    mov al, byte ptr PalA[bx + di + 2]
    mov byte ptr PalA[bx + si + 2], al
    add di, 3
    add si, 3
    loop @Next
  end;

begin
  if ColorAnimOn = 0 then Exit;
  P := Ofs(PalA[192]);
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

{ Sets the CRTC line compare to 399 (split screen) during vertical retrace. }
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

{ Switches to the bonus-level video mode: mode X with 84-byte (336-pixel) rows, split screen, black border. }
procedure SetBonusMode;
var
  U2: Word;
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
  U2: Word;
  Rows: Word;
asm
  mov bx, WarpCounter
  cmp bx, 0
  js @Done
  je @Done
  cmp bx, 28h
  ja @Done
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
@Row:
  mov cx, 54h
  sub cx, bx
  mov si, dx
  mov di, dx
  add si, bx
  rep movsb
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
@Restore:
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
@Done:
  inc WarpCounter
end;

{ Moves the player: turns by TurnSpeed, steps along the heading Speed times with collision against the floor tiles
  and reacts to the first special tile touched. }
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
  U26: array[0..2] of Byte;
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
        if (Kind = 1) or (FloorDiv < $212) and (Kind = 2) then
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
        if (Kind = 1) or (FloorDiv < $212) and (Kind = 2) then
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
      1:
        if (ForwardSpeed > 12) and (BumpAnim = 0) then
        begin
          BumpAnim := 1;
          W_2F4C := $26;
          BumpPhase := GameTick and 3;
          ForwardSpeed := -ForwardSpeed;
          DashTimer := 0;
          Keys[KeyCfg[4]] := 0;
        end;
      2, 3:
        if FloorDiv > $212 then
          if DashTimer > 0 then
          begin
            if ForwardSpeed > 10 then ForwardSpeed := 10;
          end
          else if ForwardSpeed > 5 then
            ForwardSpeed := 5;
      4:
        if FloorDiv > $212 then
        begin
          IdleTicks := 0;
          if FloorDivVel >= 8 then
          begin
            FloorDiv := $258;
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
      5:
        if FloorDiv > $212 then
        begin
          Inc(CamAngle);
          W_2886 := CamAngle;
          if TurnSpeed < 8 then Inc(TurnSpeed);
        end;
    end;
  CamX := (CamX + MoveX) and $FFFFFF;
  CamY := (CamY + MoveY) and $FFFFFF;
  CamTileX := CamX shr 16;
  CamTileY := CamY shr 16;
end;

{ The bonus stage: sets up the bonus video mode, sprites, map, music and palette, then runs the frame loop
  (input or demo macro, steering, jumping, pause and quit keys, timer and gem counter, floor/sky/sprite
  rendering with page flipping) until the stage has ended, fades out and restores the game state. }
procedure BonusLevel;
var
  U2: array[0..7] of Byte;   { unused: keeps frame size }
  I: Integer;
  U0C: Word;                 { unused: keeps frame size }
  C: Byte;                   { demo macro byte }
  T: Byte;
  U16: array[0..7] of Byte;  { unused: keeps frame size }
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
    DrvFn28;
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
  CamAngle := 0;
  SlowMotion := False;
  ForwardSpeed := 0;
  TurnSpeed := 0;
  B_2888 := 0;
  FloorDiv := $258;
  W_289C := $2F06;
  W_289E := W_289C;
  CamTileX := StartTileX + $40 - 11;
  CamTileY := StartTileY + $40 - 3;
  CamX := Longint(CamTileX) shl 16 - $8000;
  CamY := Longint(CamTileY) shl 16 - $8000;
  ResetFloorTexture;
  FloorDivVel := 20;
  GameTick := 0;
  JumpY := 0;
  JumpVel := 5;
  DashTimer := 0;
  BumpAnim := 0;
  SubSecond := $45;
  SavedTimeLeft := $C9;
  LevelResult := 0;
  LevelEndTimer := 0;
  BonusGems := 0;
  GemsShown := 1;
  C_0190 := 1;
  C_0192 := 1;
  FillBytes(DrawQueue, SizeOf(DrawQueue), 0);
  W_288A := 0;
  IdleTicks := 0;
  CamAngle := $180;
  IntroSpin := $40;
  asm
    cld
    mov es, SegA000
    xor di, di
    xor ax, ax
    mov cx, 2220h
    rep stosw
    les di, PalPtr
    mov cx, 180h
    xor ax, ax
    rep stosw
  end;
  Move(LevelPal, FadePal, SizeOf(PaletteType));
  StartFade(@FadePal, @PalA, $1F);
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
  DrawFloorFast;
  UpdateBonus;
  Inc(GameTick);
  FrameParity := GameTick and 1;
  Str(GemGoal, TextBuf);
  TextBuf := 'GET ' + TextBuf + ' GEMS';
  VisPageOfs := Page2;
  DrawText($50, $14, TextBuf);
  VisPageOfs := 0;
  DrawText($50, $14, TextBuf);
  WarpCounter := -180;
  if SoundReady then
    for I := 0 to VoiceCount - 1 do
      DrvFn15(Handles[I]);
  W_2886 := CamAngle;
  FillBytes(Keys, SizeOf(Keys), 0);
  W_2F50 := 0;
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
          C := MacroBuf[MacroState];
          Inc(MacroState);
          JoyDirX := C and 3 - 1;
          JoyDirY := C shr 2 and 3 - 1;
          FirePressed := C and $10 = $10;
          JumpPressed := C and $40 = $40;
          if C and $80 = $80 then
          begin
            LevelResult := 1;
            LevelEndTimer := 1;
            MacroNo := 0;
            FillBytes(FadePal, SizeOf(PaletteType), 0);
            StartFade(@FadePal, @PalA, $3F);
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
            if (LevelEndTimer > 0) or (MacroState >= $3FF) then
            begin
              C := C + $80;
              MacroBuf[MacroState] := C;
              Inc(MacroState);
              SaveMacro(-MacroNo);
              MacroNo := 0;
            end
            else
            begin
              MacroBuf[MacroState] := C;
              Inc(MacroState);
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
        B_2F54 := GameTick shr 1 and 1;
        if (JoyOn = True) and (JoyDirX = 0) then W_2F50 := 0;
        Braking := False;
        if ((Keys[KeyCfg[2]] <> 0) or (JoyDirX = -1)) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          if JoyDirX = -1 then
          begin
            if (TurnSpeed > -4) and (GameTick and 3 = 0) then Dec(TurnSpeed);
          end
          else if TurnSpeed > -5 then
            Dec(TurnSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[3]] = 0) and (JoyDirX <> 1) and (TurnSpeed < 0) then
          Inc(TurnSpeed);
        if ((Keys[KeyCfg[3]] <> 0) or (JoyDirX = 1)) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          if JoyDirX = 1 then
          begin
            if (TurnSpeed < 4) and (GameTick and 3 = 0) then Inc(TurnSpeed);
          end
          else if TurnSpeed < 5 then
            Inc(TurnSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[2]] = 0) and (JoyDirX <> -1) and (TurnSpeed > 0) then
          Dec(TurnSpeed, FrameParity);
        if (Keys[KeyCfg[4]] <> 0) and (BumpAnim = 0) then
        begin
          IdleTicks := 0;
          DashTimer := 60;
          Keys[KeyCfg[4]] := 0;
        end;
        Inc(TapTimer);
        if TapTimer > 10000 then TapTimer := 1000;
        if ((Keys[KeyCfg[0]] <> 0) or FirePressed) and (BumpAnim = 0) then
        begin
          case Lo(TapTimer) of
            2..5:
              begin
                DashTimer := 60;
                FirePressed := False;
                Keys[KeyCfg[0]] := 0;
              end;
          end;
          TapTimer := 0;
          IdleTicks := 0;
          if ForwardSpeed < 10 then Inc(ForwardSpeed, FrameParity);
        end
        else if (Keys[KeyCfg[1]] = 0) and (JoyDirY <> 1) and (DashTimer = 0) and (ForwardSpeed > 0) and
          (GameTick and 3 = 1) then
          Dec(ForwardSpeed);
        if (Keys[KeyCfg[1]] <> 0) or (JoyDirY = 1) then
        begin
          IdleTicks := 0;
          if ForwardSpeed > -8 then
          begin
            if FloorDiv = $258 then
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
        else if (Keys[KeyCfg[0]] = 0) and (ForwardSpeed < 0) then
          Inc(ForwardSpeed, FrameParity);
        if (Keys[KeyCfg[6]] <> 0) or JumpPressed then
        begin
          IdleTicks := 0;
          if (BumpAnim = 0) and (FloorDivVel >= 8) then
          begin
            FloorDiv := $258;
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
        if (Keys[$19] <> 0) and (WarpCounter > $26) then  { P: pause }
        begin
          SavedTimeLeft := TimeLeft;
          SavedSubSecond := SubSecond;
          W_2F5E := GameTick;
          PausePage := FrameParity;
          PauseVel := -13;
          PauseY := $BB;
          if SoundReady then
          begin
            if SongLoaded then StopSound;
            DrvFn28;
          end;
          repeat
            if PausePage <> 0 then
              VisPageOfs := Page2
            else
              VisPageOfs := 0;
            if DrawMode = 0 then
              DrawFloor
            else if DrawMode = 1 then
              DrawFloorFast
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
            Inc(W_2F5E);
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
        if Keys[$58] <> 0 then FillBytes(Keys, SizeOf(Keys), 0);  { F12 }
        VolumeKeys;
        if Keys[$3B] <> 0 then  { F1: next floor renderer }
        begin
          Inc(DrawMode);
          if DrawMode > 2 then DrawMode := 0;
          Keys[$3B] := 0;
        end;
        if Keys[$14] <> 0 then  { T: slow motion }
        begin
          Keys[$14] := 0;
          SlowMotion := not SlowMotion;
        end;
        if (Keys[1] <> 0) and (LevelEndTimer = 0) and (WarpCounter > $26) then  { Esc: QUIT Y/N }
        begin
          Keys[1] := 0;
          SavedTimeLeft := TimeLeft;
          SavedSubSecond := SubSecond;
          W_2F5E := GameTick;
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
            if SoundReady then DrvFn04;
          until KeyPressed;
          if (Keys[$15] <> 0) or (Keys[$2C] <> 0) then  { Y, or Z on German keyboards }
          begin
            LevelResult := 8;
            LevelEndTimer := 1;
            FillBytes(FadePal, SizeOf(PaletteType), 0);
            StartFade(@FadePal, @PalA, $3F);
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
      if (DashTimer > 20) and (ForwardSpeed < 20) then Inc(ForwardSpeed);
    end;
    if FloorDivVel < 8 then
    begin
      if GameTick and 7 = JumpPhase then Inc(JumpVel);
      Inc(JumpY, JumpVel);
      if JumpY > 0 then JumpY := 0;
      if GameTick and 3 = JumpPhase and 3 then Inc(FloorDivVel);
      Inc(FloorDiv, FloorDivVel);
      if FloorDiv > $258 then
        FloorDiv := $258
      else if FloorDiv < $190 then
        FloorDiv := $190;
    end
    else
    begin
      FloorDiv := $258;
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
        LevelResult := 3;
      end;
      SavedTimeLeft := TimeLeft;
    end
    else if TimeLeft <= 0 then
    begin
      if LevelEndTimer = 30 then
      begin
        FillBytes(FadePal, SizeOf(PaletteType), 0);
        StartFade(@FadePal, @PalA, $1F);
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
      DrawFloorFast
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
      DrvFn26(SavedMusicVolume);
    end;
    if SoundReady and not SpeakerOnly then DrvFn04;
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
      if SoundReady then DrvFn04;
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
      DrvFn26(SavedMusicVolume);
      DrvFn04;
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
      DrvFn26(SavedMusicVolume);
      DrvFn04;
    until SavedMusicVolume = 1;
  if SoundReady then
  begin
    if SongLoaded then StopSound;
    if SongLoaded then DrvFn08;
    FreeSong;
    FreeSfx;
  end;
  GameTick := SavedFrame;
  ScratchSeg := segscr[1];
  if UseUnchain then UnchainMode13;
end;

end.
