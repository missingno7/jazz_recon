unit U1A;
{ Startup and loader: banner, command line, exit and heap-error handlers, sprite/font/panel loading, the
  mode X screen set-up and the level start (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  B_01B0: Byte = 0;
  DebugCode: string[8] = #12#1#13#5#16#12#1#25; { 'LAMEPLAY' less $40 }
  C_01BC: array[0..245] of Byte = ( { unreferenced DS:01BC-02B1 }
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,
    0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0);

var
  LevelFile: File;
  W_2FE8: Word; { unreferenced DS:2FE8 }
  ExitIdx: Word;
  SaveExit: Pointer;

procedure SetSplitScreen;
procedure InitJazz;
procedure StartLevel;
procedure ResetPlayer;

implementation

uses Crt, Dos, WinAPI, U6A, U6_2CB1, U6_3CD7, U4E, U6B, U7B, MASI, U7_3530, U1C, U7_38A2, U4, U7A, U6_0994, U4A;

const
  LevelCheat = False;

procedure SavePlanes;
var
  Dest: Word;
begin
  Dest := segscr[16];
  asm
    push ds
    mov ds, SegA000
    mov es, Dest
    xor di, di
    cld
    mov dx, $3CE
    mov ax, $0004
    out dx, ax
    mov si, $BB08
    mov cx, 20000
    rep movsb
    mov dx, $3CE
    mov ax, $0104
    out dx, ax
    mov si, $BB08
    mov cx, 20000
    rep movsb
    pop ds
  end;
  Dest := segscr[17];
  asm
    push ds
    mov ds, SegA000
    mov es, Dest
    xor di, di
    cld
    mov dx, $3CE
    mov ax, $0204
    out dx, ax
    mov si, $BB08
    mov cx, 20000
    rep movsb
    mov dx, $3CE
    mov ax, $0304
    out dx, ax
    mov si, $BB08
    mov cx, 20000
    rep movsb
    pop ds
  end;
end;

procedure RestorePlanes;
var
  Src: Word;
begin
  Src := segscr[16];
  asm
    push ds
    mov es, SegA000
    mov ds, Src
    xor si, si
    cld
    mov dx, $3C4
    mov ax, $0102
    out dx, ax
    mov di, $BB08
    mov cx, 20000
    rep movsb
    mov dx, $3C4
    mov ax, $0202
    out dx, ax
    mov di, $BB08
    mov cx, 20000
    rep movsb
    pop ds
  end;
  Src := segscr[17];
  asm
    push ds
    mov es, SegA000
    mov ds, Src
    xor si, si
    cld
    mov dx, $3C4
    mov ax, $0402
    out dx, ax
    mov di, $BB08
    mov cx, 20000
    rep movsb
    mov dx, $3C4
    mov ax, $0802
    out dx, ax
    mov di, $BB08
    mov cx, 20000
    rep movsb
    pop ds
  end;
end;

procedure SetSplitScreen;
var
  LineCmp: Word;
begin
  asm
    mov dx, $3DA
  @1:
    in al, dx
    test al, 8
    jne @1
    mov dx, $3D4
    mov bx, $0AD4
    mov ah, bh
    mov al, $0C
    out dx, ax
    mov ah, bl
    mov al, $0D
    out dx, ax
    mov dx, $3DA
  @2:
    in al, dx
    test al, 8
    je @2
    mov dx, $3C0
    mov al, $33
    out dx, al
    mov al, 0
    out dx, al
  end;
  Mem[Seg0040:$4A] := $2A;
  PortW[$3D4] := $2A13;
  LineCmp := $4D18;
  asm
    mov dx, $3D4
    mov al, 7
    out dx, al
    inc dx
    in al, dx
    or al, $10
    out dx, al
    dec dx
    mov al, 9
    out dx, al
    inc dx
    in al, dx
    and al, $3F
    out dx, al
    dec dx
    mov ax, LineCmp
    out dx, ax
    mov dx, $3DA
    in al, dx
    mov dx, $3C0
    mov al, $30
    out dx, al
    mov al, $61
    out dx, al
  end;
end;

procedure LoadSprites(N: Integer);
var
  I: Integer;
  FontCount: Word;
  Size: Word;
  Last: Word;
  Id: Word;
  Height: Word;
  VOfs: Word;
  PlaneSize: Word;
  W12: Word;
  SegW: Word;
  OfsW: Word;
  Unused18: Word; { keeps frame size }
  F: File;
  Unused118: File; { keeps frame size }
  S: string[3];
  SegM: Word;
  Count: Word;
  VTotal: Longint;
  L: Longint;
  BmpW: Word;
  BmpH: Word;
  Unused130: Pointer; { keeps frame size }
  P: Pointer;
begin
  VOfs := $BB08;
  VTotal := VOfs;
  VideoSpriteBytes := 0;
  W_C53E := 0;
  SpriteBytes := 0;
  LoadSegIdx := 7;
  LoadSegSel := segscr[LoadSegIdx];
  LoadSegOfs := 0;
  FillBytes(FrameInfo, SizeOf(FrameInfo), 0);
  FillBytes(FrameData, SizeOf(FrameData), 0);
  FillBytes(P_8E54, SizeOf(P_8E54), 0);
  FillBytes(FrameCode, SizeOf(FrameCode), 0);
  Str(N, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  OpenFile('SPRITES.' + S, F);
  ReadBlock(F, FrameOffCount, 2);
  ReadBlock(F, FrameOffX, FrameOffCount);
  ReadBlock(F, FrameOffY, FrameOffCount);
  Close(F);
  SegM := segscr[1];
  OpenFile('MAINCHAR.000', F);
  ReadBlock(F, Count, 2);
  for I := 0 to Count - 1 do
  begin
    ReadBlock(F, Id, 2);
    if Id <> $FFFF then
    begin
      FrameWidth[I] := Id;
      ReadBlock(F, Height, 2);
      ReadBlock(F, Size, 2);
      ReadBlock(F, W12, 2);
      ReadBlock(F, PlaneSize, 2);
      FrameHeight[I] := Height;
      if PlaneSize = $FFFF then
      begin
        if (FrameOffX[I] = $FF) and (FrameOffY[I] = $FF) then
        begin
          P_8E54[I] := nil;
          SeekPos(F, FilePos(F) + Size * 4);
          Continue;
        end;
          P_8E54[I] := nil;
          L := LoadSegOfs;
          Inc(L, (Size + 1) * 4);
          if L >= $FA00 then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > 15 then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, (Size + 1) * 4);
          Inc(LoadSegOfs, (Size + 1) * 4);
          SegW := Seg(FrameData[I]^);
          OfsW := Ofs(FrameData[I]^);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          FrameInfo[I] := 1;
      end
      else
      begin
        if (FrameOffX[I] = $FF) and (FrameOffY[I] = $FF) then
        begin
          SeekPos(F, FilePos(F) + W12 + Size + PlaneSize * 4);
          Continue;
        end;
          L := LoadSegOfs;
          Inc(L, W12);
          if L >= $FA00 then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > 15 then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          P_8E54[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, W12);
          Inc(LoadSegOfs, W12);
          ReadBlock(F, P_8E54[I]^, W12);
          L := LoadSegOfs;
          Inc(L, Size);
          if L >= $FA00 then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > 15 then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, Size);
          Inc(LoadSegOfs, Size);
          ReadBlock(F, FrameData[I]^, Size);
          SelectPlane(0);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(1);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(2);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(3);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          FrameInfo[I] := VOfs;
          Inc(VideoSpriteBytes, PlaneSize);
          Inc(VOfs, PlaneSize);
          Inc(VTotal, PlaneSize);
      end;
    end;
  end;
  Close(F);
  if IOResult <> 0 then Fatal(8, 'MAINCHAR.000');
  Str(N, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  OpenFile('SPRITES.' + S, F);
  ReadBlock(F, FrameOffCount, 2);
  ReadBlock(F, FrameOffX, FrameOffCount);
  ReadBlock(F, FrameOffY, FrameOffCount);
  for I := 0 to FrameOffCount - 1 do
  begin
    ReadBlock(F, Id, 2);
    if Id <> $FFFF then
    begin
      FrameWidth[I] := Id;
      ReadBlock(F, Height, 2);
      FrameHeight[I] := Height;
      ReadBlock(F, Size, 2);
      ReadBlock(F, W12, 2);
      ReadBlock(F, PlaneSize, 2);
      if PlaneSize = 0 then
      begin
        P_8E54[I] := nil;
        L := LoadSegOfs;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, Size);
        Inc(LoadSegOfs, Size);
        ReadBlock(F, FrameData[I]^, Size);
        FrameInfo[I] := 0;
      end
      else if PlaneSize = $FFFF then
      begin
        P_8E54[I] := nil;
        L := LoadSegOfs;
        Inc(L, (Size + 1) * 4);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, (Size + 1) * 4);
        Inc(LoadSegOfs, (Size + 1) * 4);
        SegW := Seg(FrameData[I]^);
        OfsW := Ofs(FrameData[I]^);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        FrameInfo[I] := 1;
      end
      else
      begin
        L := LoadSegOfs;
        Inc(L, W12);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        P_8E54[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, W12);
        Inc(LoadSegOfs, W12);
        ReadBlock(F, P_8E54[I]^, W12);
        L := LoadSegOfs;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, Size);
        Inc(LoadSegOfs, Size);
        ReadBlock(F, FrameData[I]^, Size);
        SelectPlane(0);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(1);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(2);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(3);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        FrameInfo[I] := VOfs;
        Inc(VideoSpriteBytes, PlaneSize);
        Inc(VOfs, PlaneSize);
        Inc(VTotal, PlaneSize);
      end;
    end;
  end;
  {$I+}
  Close(F);
  {$I-}
  if IOResult <> 0 then Fatal(8, 'SPRITES.' + S);
  if VTotal > $FCBF then Fatal(7, '');
  if FrameOffCount > $FE then Fatal(0, '');
  CodeBytes := 0;
  for I := 0 to 292 do
    if FrameData[I] <> nil then
    begin
      if FrameInfo[I] >= $BB08 then
      begin
        Size := CompileSpriteA(I, segscr[1], 0);
        L := LoadSegOfs;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
        MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
        Inc(LoadSegOfs, Size);
        Inc(CodeBytes, Size);
      end
      else if FrameInfo[I] in [1, 3] then
      begin
        Size := CompileSpriteB(I, segscr[1], 0);
        L := LoadSegOfs;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > 15 then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
        MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
        Inc(LoadSegOfs, Size);
        Inc(CodeBytes, Size);
      end
      else
        FrameCode[I] := nil;
    end
    else
      FrameCode[I] := nil;
  OpenFile('FONTS.000', F);
  ReadBlock(F, FontCount, 2);
  BonusFontBase := $100;
  SegM := segscr[16];
  Last := FontCount + $100 - 1;
  if Last > 292 then Last := 292;
  for I := $100 to Last do
  begin
    ReadBlock(F, Id, 2);
    FrameWidth[I] := Id;
    ReadBlock(F, Height, 2);
    FrameHeight[I] := Height;
    ReadBlock(F, Size, 2);
    ReadBlock(F, W12, 2);
    P_8E54[I] := nil;
    OfsW := 0;
    ReadBlock(F, Mem[SegM:OfsW], Size);
    Inc(OfsW, Size + 1);
    ReadBlock(F, Mem[SegM:OfsW], Size);
    Inc(OfsW, Size + 1);
    ReadBlock(F, Mem[SegM:OfsW], Size);
    Inc(OfsW, Size + 1);
    ReadBlock(F, Mem[SegM:OfsW], Size);
    FrameInfo[I] := 3;
    FrameData[I] := Ptr(SegM, 0);
    Size := CompileSpriteB(I, segscr[1], 0);
    L := LoadSegOfs;
    Inc(L, Size);
    if L >= $FA00 then
    begin
      Inc(LoadSegIdx);
      if LoadSegIdx > 15 then Fatal(0, '');
      LoadSegSel := segscr[LoadSegIdx];
      LoadSegOfs := 0;
    end;
    FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
    MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
    Inc(LoadSegOfs, Size);
    Inc(CodeBytes, Size);
  end;
  Close(F);
  if IOResult <> 0 then Fatal(8, 'FONTS.000');
  ScratchSeg := segscr[1];
  FontFree := Ptr(segscr[16], $7D00);
  asm
    mov ax, ds
    mov es, ax
    mov di, offset XlatTab
    mov cx, $80
    mov ax, $FFFF
    cld
    rep stosw
    mov di, offset XlatTab
    mov byte ptr es:[di + $F0], $0F
    mov byte ptr es:[di + $F1], $0D
    mov byte ptr es:[di + $F2], $0B
    mov byte ptr es:[di + $F3], $09
    mov byte ptr es:[di + $F4], $06
    mov byte ptr es:[di + $F5], $04
    mov byte ptr es:[di + $F6], $02
    mov byte ptr es:[di + $F7], $00
  end;
  GlyphBytes := 0;
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  GlyphWidth[0] := 8;
  GlyphCode[0] := nil;
  GlyphOfs[0, 0] := $FFFF;
  for I := 1 to 62 do
    if GlyphOfs[0, I] <> $FFFF then
    begin
      P := Ptr(FontDataSeg[0], GlyphOfs[0, I] + 4);
      asm
        les di, P
        sub di, 4
        mov ax, es:[di]
        mov BmpW, ax
        mov ax, es:[di + 2]
        mov BmpH, ax
      end;
      Size := BmpW * BmpH;
      GlyphWidth[I] := BmpW + 1;
      asm
        les di, P
        mov cx, Size
        cld
        mov bx, offset XlatTab
      @1:
        mov al, es:[di]
        xlat
        stosb
        dec cx
        jne @1
      end;
      Size := CompileBitmap(P^, BmpW, BmpH, $FF, $80, segscr[1]);
      L := LoadSegOfs;
      Inc(L, Size);
      if L >= $FA00 then
      begin
        Inc(LoadSegIdx);
        if LoadSegIdx > 15 then Fatal(0, '');
        LoadSegSel := segscr[LoadSegIdx];
        LoadSegOfs := 0;
      end;
      GlyphCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
      Move(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
      Inc(GlyphBytes, Size);
      Inc(LoadSegOfs, Size);
      Inc(CodeBytes, Size);
    end;
end;

procedure LoadLevel(Episode, Level: Integer);
var
  Unused2, Unused4, Unused6: Word; { keep frame size }
  Name: string;
  S1: string;
  S2: string;
  Unused30A: Longint; { keeps frame size }
  Chk: Integer;
  Unused30E: Word; { keeps frame size }
begin
  Str(Episode, S1);
  if Length(S1) = 1 then
    S1 := '00' + S1
  else if Length(S1) = 2 then
    S1 := '0' + S1;
  Str(Level, S2);
  S2[0] := #1;
  Name := 'LEVEL' + S2 + '.' + S1;
  OpenFile(Name, LevelFile);
  SeekPos(LevelFile, $13);
  ReadBlock(LevelFile, LevelSignature[1], 20);
  LevelSignature[0] := #18;
  if Package <> LevelSignature then Fatal(5, Name);
  ReadRleChunk(LevelFile, LevelTiles^, $8000);
  ReadRleChunk(LevelFile, BlockFlags, $100);
  ReadRleChunk(LevelFile, BlockMask, $800);
  FillBytes(BlockMask[254], 8, 0);
  FillBytes(BlockMask[255], 8, $FF);
  ReadRleChunk(LevelFile, Paths, $2000);
  ReadRleChunk(LevelFile, EventDefs, $FE0);
  SkipRleChunk(LevelFile, $7F0);
  ReadRleChunk(LevelFile, AnimDefs^, $2000);
  SkipRleChunk(LevelFile, $800);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $24 + $6C + 9);
  {$I-}
  ReadBlock(LevelFile, SfxRate, $40);
  ReadBlock(LevelFile, SfxName, $120);
  ReadBlock(LevelFile, LevelSongName, 13);
  ReadBlock(LevelFile, LevelScreenName, 13);
  ReadBlock(LevelFile, EndScreenName, 13);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $27);
  {$I-}
  ReadBlock(LevelFile, Mem[ScratchSeg:0], 15);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsw
    shl ax, 3
    mov PlayerStartX, ax
    seges lodsw
    shl ax, 5
    mov PlayerStartY, ax
    seges lodsb
    mov NextLevel, al
    seges lodsb
    mov NextPlanet, al
    seges lodsw
    mov JumpPower, ax
    seges lodsw
    mov TimeLimit, ax
    seges lodsw
    mov WaterLevel, ax
    seges lodsw
    mov IdleLimit, ax
    seges lodsb
    mov ExtraShotKind, al
  end;
  ReadRleChunk(LevelFile, HeroAnimSets, $160);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], 4);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsb
    mov LevelSparkAnim, al
    seges lodsb
    mov BossBarAnim, al
    seges lodsb
    mov B_E411, al
    seges lodsb
    mov B_E412, al
  end;
  SparkFirstFrame := AnimDefs^[LevelSparkAnim].Frames[0];
  ReadRleChunk(LevelFile, ShotTypes, $280);
  SkipRleChunk(LevelFile, $2A0);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], $19);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsb
    mov LevelTheme, al
    seges lodsb
    mov B_E429, al
    seges lodsb
    mov B_E42A, al
    seges lodsb
    mov DeathFadeKind, al
    seges lodsb
    mov SfxJump, al
    seges lodsb
    mov SfxHurt, al
    seges lodsb
    mov SfxBored, al
    seges lodsb
    mov B_E43F, al
    seges lodsb
    mov SfxPush, al
    seges lodsb
    mov SfxTally, al
    seges lodsb
    mov SfxLevelDone, al
    seges lodsb
    mov B_E443, al
    seges lodsb
    mov SfxShieldBreak, al
    seges lodsb
    mov SfxBonusWarp, al
    seges lodsb
    mov B_E446, al
    seges lodsb
    mov B_E447, al
    seges lodsb
    mov Weapon4Shot, al
    seges lodsb
    mov ShieldAnim, al
    seges lodsb
    mov FlyAnimLeft, al
    seges lodsb
    mov FlyAnimRight, al
    seges lodsb
    mov ExtraShotAnimLeft, al
    seges lodsb
    mov ExtraShotAnimRight, al
    seges lodsb
    mov B_E474, al
    seges lodsb
    mov SlideMode, al
    seges lodsb
    mov ShieldOneHitAnim, al
  end;
  if LevelCheat and (B_E429 = 2) then B_E429 := 0;
  ReadRleChunk(LevelFile, B_E47E, $20);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], $13);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    cld
    seges lodsw
    mov W_E5EE, ax
    seges lodsb
    mov B_E5F0, al
    seges lodsw
    mov Chk, ax
    seges lodsw
    and ax, ax
    jns @1
    mov ax, 100
  @1:
    mov EnemiesTotal0, ax
    seges lodsw
    and ax, ax
    jns @2
    mov ax, 100
  @2:
    mov EnemiesTotal1, ax
    seges lodsw
    and ax, ax
    jns @3
    mov ax, 100
  @3:
    mov EnemiesTotal2, ax
    seges lodsw
    mov ItemsTotal, ax
    mov ax, es:[si]
    mov word ptr TileSetNo, ax
    mov ax, es:[si + 2]
    mov word ptr TileSetNo[2], ax
    mov ax, es:[si + 4]
    mov word ptr TileSetNo[4], ax
  end;
  Chk := Chk xor 1234;
  if ((Chk and $FF) <> Level) or (Chk div 256 <> Episode) then Fatal(8, Name);
  if TileSetNo = '9.999' then TileSetNo := '999';
  {$I+}
  Close(LevelFile);
  {$I-}
  if IOResult <> 0 then Fatal(8, Name);
  MoveBytes(HeroAnimSets, HeroAnimTab, $58);
  asm
    mov si, offset ShotTypes
    add si, 12
    mov cx, 32
  @Row:
    mov al, [si]
    cmp al, 4
    je @A
    and al, 3
    shl al, 6
    mov [si], al
  @A:
    inc si
    mov al, [si]
    cmp al, 4
    je @B
    and al, 3
    shl al, 6
    mov [si], al
  @B:
    inc si
    mov al, [si]
    cmp al, 4
    je @C
    and al, 3
    shl al, 6
    mov [si], al
  @C:
    inc si
    mov al, [si]
    cmp al, 4
    je @D
    and al, 3
    shl al, 6
    mov [si], al
  @D:
    add si, 17
    dec cx
    jne @Row
    mov si, offset EventDefs
    add si, 32
    mov cx, 126
    mov dx, 1
    cld
  @Ev:
    mov ah, byte ptr DifficultyLevel
    and ah, ah
    je @E3
    mov al, [si + 10]
    cmp al, 8
    jne @E3
    mov al, [si + 9]
    cmp ah, 1
    jne @E1
    add al, 20
    mov [si + 9], al
    jmp @E3
  @E1:
    cmp ah, 2
    jne @E2
    add al, 30
    mov [si + 9], al
    jmp @E3
  @E2:
    cmp ah, 3
    jne @E3
    add al, 40
    mov [si + 9], al
  @E3:
    mov al, [si + 10]
    cmp al, 32
    je @E4
    mov al, [si + 4]
    cmp al, 37
    je @E4
    cmp al, 38
    je @E4
    mov al, [si + 8]
    and al, al
    jne @E4
    dec al
    mov [si + 8], al
  @E4:
    mov al, byte ptr DifficultyLevel
    cmp al, 3
    jne @E5
    mov al, [si + 10]
    and al, al
    jne @E5
    mov al, [si + 9]
    and al, al
    jle @E5
    inc al
    mov [si + 9], al
  @E5:
    xor al, al
    mov [si + 7], al
    mov [si + 18], al
    mov [si + 16], al
    mov [si + 20], dl
    mov al, [si + 2]
    and al, al
    je @E6
    mov al, $80
    mov [si + 2], al
  @E6:
    mov al, [si + 4]
    cmp al, 21
    jne @E7
    mov ax, $8080
    mov [si + 5], ax
  @E7:
    add si, 32
    inc dl
    dec cx
    je @Done
    jmp @Ev
  @Done:
  end;
end;

procedure LoadPanel;
var
  Unused2: Word; { keeps frame size }
  I, J, Cnt, SegV, OfsV, K: Word; { unused here; keep frame size }
  F: File;
  S: string[3]; { keeps frame size }
begin
  OpenFile('PANEL.000', F);
  ReadRleChunk(F, Mem[segscr[2]:0], $B4C0);
  PortraitBank := Ptr(segscr[2], $44C0);
  Close(F);
  if IOResult <> 0 then Fatal(8, 'PANEL.000');
end;

procedure LoadBlocks(N: Integer);
var
  Unused2: Word; { keeps frame size }
  I, J, Cnt, SegV, OfsV, K: Word;
  F: File;
  S: string[3];
  Name: string[12];
begin
  if TileSetNo <> '999' then
    Name := 'BLOCKS.' + TileSetNo
  else
  begin
    Str(N, S);
    if Length(S) = 1 then
      S := '00' + S
    else if Length(S) = 2 then
      S := '0' + S;
    Name := 'BLOCKS.' + S;
  end;
  OpenFile(Name, F);
  ReadRleChunk(F, LevelPal, $300);
  ReadRleChunk(F, BlockPal[0], $300);
  ReadRleChunk(F, BlockPal[1], $300);
  K := 0;
  for I := 0 to 3 do
  begin
    ReadBlock(F, S[1], 2);
    S[0] := #2;
    if S = 'ok' then
      for J := 0 to 59 do
      begin
        SegV := segscr[I + 3];
        OfsV := J shl 10;
        BlockPtrs[K] := Ptr(SegV, OfsV);
        ReadRleChunk(F, BlockPtrs[K]^, $400);
        if BlockFlags[K] = 0 then
        begin
          asm
            push ds
            mov ax, SegV
            mov ds, ax
            mov di, OfsV
            mov cx, $100
            mov dx, 0
          @1:
            mov ah, [di]
            cmp [di + 1], ah
            jne @2
            mov byte ptr [di + 1], $FF
            inc dx
          @2:
            cmp [di + 2], ah
            jne @3
            mov byte ptr [di + 2], $FF
            inc dx
          @3:
            cmp [di + 3], ah
            jne @4
            mov byte ptr [di + 3], $FF
            inc dx
          @4:
            add di, 4
            dec cx
            jne @1
            mov Cnt, dx
            pop ds
          end;
          if Cnt = 0 then BlockFlags[K] := 1;
        end;
        Inc(K);
      end;
  end;
  Close(F);
  for K := $F0 to $FF do
    BlockPtrs[K] := Ptr(segscr[3], 0);
  if IOResult <> 0 then Fatal(8, Name);
end;

function IsVGA: Boolean;
var
  Regs: Registers;
  Ok: Boolean;
begin
  Regs.AH := $1A;
  Regs.AL := 0;
  Intr($10, Regs);
  Ok := False;
  if (Regs.AL = $1A) and (Regs.BL in [7..8]) then Ok := True;
  IsVGA := Ok;
end;

procedure JazzExit; far;
begin
  NoSound;
  StopTimer;
  RemoveKeys;
  if SoundReady then ShutdownSound;
  SetTextMode;
  for ExitIdx := 1 to 17 do
  begin
    if ExitIdx <= 2 then
      GlobalDosFree(Word(Screens[ExitIdx]))
    else
      GlobalFreePtr(Screens[ExitIdx]);
    FreeSelector(SegCodeAlias[ExitIdx]);
  end;
  if (ExitCode <> 0) and (ErrorAddr <> nil) then
  begin
    ExitProc := SaveExit;
    Fatal(13, '');
  end;
  if FatalHalt then
  begin
    {$I+}
    Writeln;
    Writeln('Press any key to exit.');
    {$I-}
    ReadKey;
  end;
  ExitProc := SaveExit;
end;

function HeapFunc(Size: Word): Integer; far;
begin
  if Size <> 0 then Fatal(6, '');
end;

procedure LoadWorld(Episode, Level: Integer);
var
  Unused2: Word; { keeps frame size }
  I, J: Integer;
  Unused106: string; { keeps frame size }
begin
  WorldNo := Episode;
  if (WorldNo < 0) or (WorldNo > 99) then Fatal(10, 'World');
  LevelNo := Level;
  LoadLevel(WorldNo, LevelNo);
  LoadPanel;
  LoadBlocks(WorldNo);
  FillBytes(FrameWidth, SizeOf(FrameWidth), 0);
  FillBytes(FrameHeight, SizeOf(FrameHeight), 0);
  LoadSprites(WorldNo);
  FrameWidth[254] := 8;
  FrameHeight[254] := 32;
  with AnimDefs^[128] do
  begin
    Count := 1;
    Frames[0] := $FE;
    Frames[2] := $FE;
    OffX[0] := 0;
    OffY[0] := 0;
    Next := 0;
  end;
  for I := 0 to 127 do
    with AnimDefs^[I] do
    begin
      if FootOfs = 0 then FootOfs := 31;
      if Count > 19 then Count := 19;
      if Next > 127 then Next := 0;
      for J := 0 to 18 do
        if Frames[J] > FrameOffCount then
          Frames[J] := $FF
        else
        begin
          Inc(OffX[J], FrameOffX[Frames[J]]);
          Inc(OffY[J], FrameOffY[Frames[J]]);
        end;
    end;
  for I := 1 to 126 do
    with EventDefs[I] do
      if (IntelType = $1A) and (Modifier = $1D) then
      begin
        for J := 0 to 18 do
          with AnimDefs^[EventDefs[I].WalkL] do
            if Frames[J] = $FF then Frames[J] := $FE;
        for J := 0 to 18 do
          with AnimDefs^[EventDefs[I].WalkR] do
            if Frames[J] = $FF then Frames[J] := $FE;
      end;
end;

procedure ResetPlayer;
begin
  CheatUsed := 0;
  FillBytes(WeaponAmmo, $10, 0);
  FastFire := False;
  FireInterval := 10;
  Weapon := 0;
  PlayerScore := 0;
  LivesLeft := 3;
  MaxEnergy := 32;
  PlayerEnergy := 32;
  EnergyShown := 0;
  SpeedBoostTime := 0;
  ShieldOneHit := 0;
  ShieldHits := 0;
  OrbitShield := 0;
  FlyMode := 0;
end;

procedure InitJazz;
var
  Unused2: array[1..$AC] of Byte; { keeps frame size }
  I, J: Integer;
  Unused3: array[1..3] of Word; { keeps frame size }
  Year, Month, Day, DayOfWeek: Word;
  L: Longint;
  S: string[80];
  Unused4: Registers; { keeps frame size }
begin
  DirectVideo := True;
  TextAttr := 7;
  {$I+}
  Writeln('Welcome to Jazz Jackrabbit. version 1.3');
  Writeln;
  Writeln('If you have any problems, please run HELPME.EXE for more information.');
  Writeln;
  Writeln('Type JAZZ /? for commandline options.');
  Writeln;
  if not IsVGA or (Test8086 <= 1) then
  begin
    Writeln('To gain the highest speeds possible on the current generation of PC''s');
    Writeln('a standard, register compatible VGA graphics card and at least a 80386');
    Writeln('processor is needed. Sorry');
    Halt(1);
  end;
  UnderWindows := False;
  for J := 1 to EnvCount do
    if Copy(EnvStr(J), 1, 6) = 'windir' then
    begin
      UnderWindows := True;
      Break;
    end;
  if not UnderWindows and (GetWinFlags and $80000000 = 0) then UnderWindows := True;
  if UnderWindows then
  begin
    Writeln('Running under Windows.');
    Writeln('You might experience problems when running Jazz Jackrabbit under Windows');
    Writeln('including slow movement, lower sound or music quality or lockups.');
    Writeln('We strongly recommend loading the game directly from DOS!');
    Writeln;
    Writeln(#7'Press any key to continue');
    ReadKey;
  end
  else if GetWinFlags and $80000000 <> 0 then
    Writeln('Running under DOS protected mode. windows not detected.');
  if GetWinFlags and wf_CPU486 <> 0 then
  begin
    Test8086 := 3;
    if GetWinFlags and wf_80x87 <> 0 then CpuName := '486DX' else CpuName := '486SX';
  end
  else CpuName := '386';
  Writeln(CpuName + ' processor found');
  if not (FileExist('ORDER.0SC') and FileExist('CONTINUE.0SC') and FileExist('STARTUP.0SC') and
    FileExist('INSTRUCT.0SC') and FileExist('MENU.000') and FileExist('ENDING.000') and
    FileExist('MAINCHAR.000') and FileExist('FONTS.000') and FileExist('PANEL.000') and
    FileExist('END.0SC')) then
  begin
    Writeln;
    Writeln('Error! Essential files missing. Please re-install Jazz');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1);
  end;
  GetDate(Year, Month, Day, DayOfWeek);
  if (Month >= 11) or (Month = 1) and (Day < 15) then HolidaySeason := True else HolidaySeason := False;
  DebugMode := False;
  B_E214 := 0;
  WorldNo := 0;
  LevelNo := 0;
  BonusStart := False;
  SetupRequested := False;
  if ParamCount > 0 then
  begin
    I := 1;
    repeat
      S := ParamStr(I);
      if S[1] in ['-', '/', ':', '\'] then Delete(S, 1, 1);
      for J := 1 to Length(S) do S[J] := UpCase(S[J]);
      if Copy(S, 1, 5) = 'PATH=' then
      begin
        SoundDir := Copy(S, 6, Length(S));
        if SoundDir[Length(SoundDir)] <> '\' then SoundDir := SoundDir + '\';
        Writeln('Configuration loaded from : ', SoundDir);
      end
      else if S = 'VGA' then
      begin
        Writeln('Compatible VGA mode init.');
        UseAltRegs := True;
      end
      else if (S = 'CONFIG') or (S = 'SETUP') or (S = 'C') then
        SetupRequested := True
      else
      begin
        for J := 1 to 8 do S[J] := Chr(Ord(S[J]) - $60 + $20);
        if S = DebugCode then
        begin
          B_E214 := 2;
          DebugMode := True;
          Writeln('Debug mode on');
          S := ParamStr(I + 1);
          if S[1] in ['B', 'b'] then
          begin
            Val(ParamStr(I + 2), BonusMapNo, J);
            BonusStart := True;
          end
          else
          begin
            Val(ParamStr(I + 1), WorldNo, J);
            Val(ParamStr(I + 2), LevelNo, J);
            BonusMapNo := 0;
          end;
          MacroMark := -1;
          if I + 3 <= ParamCount then Val(ParamStr(I + 3), MacroMark, J);
          I := ParamCount + 1;
        end
        else
        begin
          Writeln('Commandline options:');
          Writeln('/VGA      use different VGA mode');
          Writeln('/PATH=    sets configuration path for CD-rom drives');
          Writeln('/CONFIG   overrides configuration files');
          Writeln('Press any key to return to dos');
          ReadKey;
          Halt(0);
        end;
      end;
      Inc(I);
    until I > ParamCount;
  end;
  Writeln;
  Writeln('Memory available: ', MaxAvail);
  if MaxAvail < 2200000 then
  begin
    Writeln('This program needs at least 2.5 Megabytes of total free memory.');
    Writeln('Please run HELPME.EXE for more information.');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1);
  end;
  DirectVideo := True;
  B_01B0 := 0;
  HeapError := @HeapFunc;
  for J := 1 to 17 do
  begin
    if J <= 2 then
    begin
      L := GlobalDosAlloc($10000);
      Screens[J] := Ptr(Word(L), 0);
      Inc(MemAllocated, $10000);
    end
    else if J <= 5 then
    begin
      Screens[J] := GlobalAllocPtr(0, $10000);
      Inc(MemAllocated, $10000);
    end
    else
    begin
      Screens[J] := GlobalAllocPtr(0, $FA00);
      Inc(MemAllocated, $FA00);
    end;
    segscr[J] := Seg(Screens[J]^);
    SegCodeAlias[J] := AllocDStoCSAlias(segscr[J]);
  end;
  EventSpawned := Ptr(segscr[2], $BA00);
  ScratchSeg := segscr[1];
  W_8DFE := segscr[3];
  Writeln(MemAllocated div 1024, ' Kb memory alloc= OK');
  Writeln;
  {$I-}
  InstallKeys;
  SaveExit := ExitProc;
  ExitProc := @JazzExit;
  ResetPlayer;
  LevelResult := 0;
  StartTimer($46);
end;

{ Level start: loads the world, derives the theme palettes (LevelTheme) and the colour-cycling tables, reloads the
  level music and sounds, clears the actor/shot/effect lists, shows the planet approach on a new episode and sets
  up the split screen with the status panel before fading in. }
procedure StartLevel;
var
  Unused2, Unused4, Unused6: Word; { keep frame size }
  J, I: Integer;
begin
  LoadWorld(WorldNo, LevelNo);
  if (ColorAnimOn = 0) and (LevelTheme = 2) then
    for I := 0 to 50 do
    begin
      LevelPal[I + $9C] := BlockPal[0][I * 2];
      LevelPal[$FF - I] := BlockPal[0][I * 2 + 1];
    end;
  BlockPal[0][255] := BlockPal[1][0];
  BlockPal[1][255] := BlockPal[0][0];
  BlockPal[2] := BlockPal[0];
  if WaterLevel > $7FF then WaterLevel := $8A6;
  if WaterLevel > $A7 then WaterShadeRow := WaterLevel - $A7 else WaterShadeRow := 0;
  WaterBase := WaterLevel;
  WaterBaseInit := WaterLevel;
  Pal517C := LevelPal;
  FillBytes(RowShade, $7FF, $7F);
  if LevelTheme = 0 then
    asm { clear bit 15 of the $4000 words at TileMapRaw^ }
      les di, TileMapRaw
      mov cx, $4000
    @1:
      mov ax, es:[di]
      and ah, $7F
      mov es:[di], ax
      add di, 2
      dec cx
      jne @1
    end
  else if LevelTheme = 2 then
    for I := 0 to $7FF do RowShade[I] := I shr 1 mod 100 + $9C
  else if LevelTheme in [3..7, 11] then
  begin
    for I := 0 to WaterShadeRow do RowShade[I] := I shr 1 mod 100 + $9C;
    for I := WaterShadeRow to $7FF do RowShade[I] := $7F;
    if WaterShadeRow div 3 > $1FF then
    begin
      LevelPal[127] := BlockPal[2][WaterShadeRow div 3 - $1FF];
      for I := WaterShadeRow div 3 - $1FF to $FF do BlockPal[2][I] := LevelPal[127];
    end
    else if WaterShadeRow div 3 > $FF then
    begin
      LevelPal[127] := BlockPal[1][WaterShadeRow div 3 - $FF];
      for I := WaterShadeRow div 3 - $FF to $FF do BlockPal[1][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[1][I] := LevelPal[127]; { BlockPal[1] again, as in the original }
    end
    else
    begin
      LevelPal[127] := BlockPal[0][WaterShadeRow div 3 and $FF];
      for I := WaterShadeRow div 3 to $FF do BlockPal[0][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[1][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[2][I] := LevelPal[127];
    end;
    if LevelTheme = 3 then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := Pal517C[I].R shr 1;
          G := Pal517C[I].G shr 1 + 8;
          B := Pal517C[I].B - Pal517C[I].B shr 2;
          if B > $3F then B := $3F;
        end
    else if LevelTheme = 11 then
    begin
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := Pal517C[I].R shr 1;
          G := Pal517C[I].G shr 1 + 8;
          B := Pal517C[I].B - Pal517C[I].B shr 2;
          if B > $3F then B := $3F;
        end;
      LevelPal[255].R := 0;
      LevelPal[255].G := 0;
      LevelPal[255].B := $3F;
    end
    else if LevelTheme = 4 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := Pal517C[I].R shr 2 + 0;
        LevelPal[I + $80].G := Pal517C[I].G * 2 shr 2 + 30;
        LevelPal[I + $80].B := Pal517C[I].B * 2 shr 2 + 10;
      end
    else if LevelTheme = 5 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := $17 - Pal517C[I].R shr 2;
        LevelPal[I + $80].G := $2B - Pal517C[I].G shr 1;
        LevelPal[I + $80].B := $21 - Pal517C[I].B shr 1;
      end
    else if LevelTheme = 6 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := Pal517C[I].R * 3 shr 2 + $0F;
        LevelPal[I + $80].G := Pal517C[I].G * 2 div 3;
        LevelPal[I + $80].B := Pal517C[I].B * 3 shr 2 + $0F;
      end
    else if LevelTheme = 7 then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := Pal517C[I].R + Pal517C[I].R shr 2;
          if R > $3F then R := $3F;
          G := Pal517C[I].G + Pal517C[I].G shr 2;
          if G > $3F then G := $3F;
          B := Pal517C[I].B shr 2;
        end
    else if LevelTheme = 8 then
      asm
        les di, TileMapRaw
        mov cx, $4000
      @1:
        mov ax, es:[di]
        and ah, $7F
        mov es:[di], ax
        add di, 2
        dec cx
        jne @1
      end;
  end;
  for I := 0 to 7 do
    for J := 0 to 3 do
      Pal547C[I * 16 + J] := LevelPal[(I + 4 - J) and 3 + $70];
  for I := 0 to 7 do
    for J := 0 to 7 do
      Pal547C[I * 16 + 4 + J] := LevelPal[$7B - (I + 8 - J) and 7];
  for I := 0 to 7 do
    for J := 0 to 2 do
      Pal547C[I * 16 + $0C + J] := LevelPal[(I + 3 - J) mod 3 + $7C];
  if LevelTheme in [3..7, 11] then
  begin
    for I := 0 to 7 do
      for J := 0 to 3 do
        Pal547C[I * 16 + $80 + J] := LevelPal[(I + 4 - J) and 3 + $F0];
    for I := 0 to 7 do
      for J := 0 to 7 do
        Pal547C[I * 16 + $80 + 4 + J] := LevelPal[$FB - (I + 8 - J) and 7];
    for I := 0 to 7 do
      for J := 0 to 2 do
        Pal547C[I * 16 + $80 + $0C + J] := LevelPal[(I + 3 - J) mod 3 + $FC];
  end;
  if SoundReady then
  begin
    if SongPlaying then
    begin
      StopSound;
      SongPlaying := False;
    end;
    FreeSfx;
    FreeSong;
    if GetDriverMode = 2 then
    begin
      LoadSong(LevelSongName);
      LoadSfx;
    end
    else
    begin
      LoadSfx;
      LoadSong(LevelSongName);
    end;
  end;
  FillBytes(ActorUsed, SizeOf(ActorUsed), 0);
  SpanLast0 := -1;
  SpanLast1 := -1;
  FillBytes(DrawQueue, $400, 0);
  FillBytes(EventSpawned^, $4000, 0);
  FillBytes(ShotTab, SizeOf(ShotTab), 0);
  FillBytes(SparkAnim, SizeOf(SparkAnim), 0);
  FillBytes(SparkFrame, SizeOf(SparkFrame), 0);
  FillBytes(SavedBlockUsed, SizeOf(SavedBlockUsed), 0);
  FillBytes(FxSlots, SizeOf(FxSlots), 0);
  DrawQueueLen := 0;
  DeathTimer := 0;
  PlayerEnergy := 32;
  EnergyShown := 0;
  InvincibleTime := 0;
  SpeedBoostTime := 0;
  FlyMode := 0;
  if (LastWorld <> WorldNo) and (not DebugMode) and (MacroNo = 0) then
  begin
    Inc(WorldCount);
    SavePlanes;
    ShowApproach(WorldNo);
    SetModeX;
    FillBytes(FadePal, $300, $3F);
    RestorePlanes;
  end
  else
  begin
    if LastWorld <> WorldNo then Inc(WorldCount);
    WaitRetrace;
    FillBytes(FadePal, $300, 0);
    Palette(FadePal[0]);
  end;
  MoveBytes(LevelPal, PalA, $300);
  StartFade(@PalA, @FadePal, $3F);
  SetSplitScreen;
  PageBaseOfs := $AD4;
  SetPage(2);
  SelectAllPlanes;
  I := BlitToPlanes(sseg, 0, 0, $150, $1F, 0);
  SelectAllPlanes;
  Mem[SegA000:$50] := 2;
  Mem[SegA000:$51] := $1F;
  Mem[SegA000:$52] := $20;
  Mem[SegA000:$53] := $30;
  Mem[SegA000:$A4] := $80;
  FillBytes(Mem[SegA000:$A80], $54, $1F1F);
  for J := 0 to $27 do
    I := BlitToPlanes(sseg, J * 8, $28, J * 8 + 8, $2F, J * 16 + $FCBF);
  for J := 0 to 11 do
    I := BlitToPlanes(sseg, J * 8 + 8, $30, J * 8 + $10, $36, J * 16 + $FF3F);
  C_1486 := 0;
  ShieldOneHit := 0;
  ScrollCol := PlayerStartX;
  ScrollX := PlayerStartX * 4;
  if PlayerStartY < $4E then ScrollY := 0 else ScrollY := PlayerStartY - $4E;
  PlayerCol := PlayerStartX;
  PlayerX := PlayerCol * 4;
  PlayerY := PlayerStartY;
  CheckpointCamX := ScrollX;
  CheckpointCamY := ScrollY;
  CheckpointX := PlayerX;
  CheckpointY := PlayerY;
  TimeLeft := TimeLimit;
  RedrawBackground(True);
  ScrollDirty := True;
  AnimateLevelPalette;
  StartFade(@PalA, @FadePal, $1F);
end;

end.
