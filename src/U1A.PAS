unit U1A;
{ Startup and loader: banner, command line, exit and heap-error handlers, sprite/font/panel loading, the
  mode X screen set-up and the level start (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  B_01B0: Byte = 0;
  DebugCode: string[8] = #12#1#13#5#16#12#1#25; { 'LAMEPLAY' less $40 }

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

uses Crt, Dos, WinAPI, U6A, U6_2CB1, U6_3CD7, U4A, U4E, U7A, U6_0994, U1C, U7_3530, U7_38A2, U6B, U7B, U4, MASI;

const
  LevelCheat = False;

var
  LevelPal: PaletteType absolute Pal427C; { DS:427C-457B, split by U6_2CB1 }
  BlockPal: array[0..2] of PaletteType absolute Pal487C;
  FadePal: PaletteType absolute Buf6308;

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
  W_C540 := 0;
  W_C53E := 0;
  L_E1B2 := 0;
  W_E24C := 7;
  W_E250 := segscr[W_E24C];
  W_E24E := 0;
  FillBytes(W_9E54, SizeOf(W_9E54), 0);
  FillBytes(P_92E8, SizeOf(P_92E8), 0);
  FillBytes(P_8E54, SizeOf(P_8E54), 0);
  FillBytes(P_977C, SizeOf(P_977C), 0);
  Str(N, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  OpenFile('SPRITES.' + S, F);
  ReadBlock(F, W_E174, 2);
  ReadBlock(F, B_A2EA, W_E174);
  ReadBlock(F, B_A410, W_E174);
  Close(F);
  SegM := segscr[1];
  OpenFile('MAINCHAR.000', F);
  ReadBlock(F, Count, 2);
  for I := 0 to Count - 1 do
  begin
    ReadBlock(F, Id, 2);
    if Id <> $FFFF then
    begin
      B_A09E[I] := Id;
      ReadBlock(F, Height, 2);
      ReadBlock(F, Size, 2);
      ReadBlock(F, W12, 2);
      ReadBlock(F, PlaneSize, 2);
      B_A1C4[I] := Height;
      if PlaneSize = $FFFF then
      begin
        if (B_A2EA[I] = $FF) and (B_A410[I] = $FF) then
        begin
          P_8E54[I] := nil;
          SeekPos(F, FilePos(F) + Size * 4);
          Continue;
        end;
          P_8E54[I] := nil;
          L := W_E24E;
          Inc(L, (Size + 1) * 4);
          if L >= $FA00 then
          begin
            Inc(W_E24C);
            if W_E24C > 15 then Fatal(0, '');
            W_E250 := segscr[W_E24C];
            W_E24E := 0;
          end;
          P_92E8[I] := Ptr(W_E250, W_E24E);
          Inc(L_E1B2, (Size + 1) * 4);
          Inc(W_E24E, (Size + 1) * 4);
          SegW := Seg(P_92E8[I]^);
          OfsW := Ofs(P_92E8[I]^);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          Inc(OfsW, Size + 1);
          ReadBlock(F, Mem[SegW:OfsW], Size);
          W_9E54[I] := 1;
      end
      else
      begin
        if (B_A2EA[I] = $FF) and (B_A410[I] = $FF) then
        begin
          SeekPos(F, FilePos(F) + W12 + Size + PlaneSize * 4);
          Continue;
        end;
          L := W_E24E;
          Inc(L, W12);
          if L >= $FA00 then
          begin
            Inc(W_E24C);
            if W_E24C > 15 then Fatal(0, '');
            W_E250 := segscr[W_E24C];
            W_E24E := 0;
          end;
          P_8E54[I] := Ptr(W_E250, W_E24E);
          Inc(L_E1B2, W12);
          Inc(W_E24E, W12);
          ReadBlock(F, P_8E54[I]^, W12);
          L := W_E24E;
          Inc(L, Size);
          if L >= $FA00 then
          begin
            Inc(W_E24C);
            if W_E24C > 15 then Fatal(0, '');
            W_E250 := segscr[W_E24C];
            W_E24E := 0;
          end;
          P_92E8[I] := Ptr(W_E250, W_E24E);
          Inc(L_E1B2, Size);
          Inc(W_E24E, Size);
          ReadBlock(F, P_92E8[I]^, Size);
          SelectPlane(0);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(1);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(2);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(3);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          W_9E54[I] := VOfs;
          Inc(W_C540, PlaneSize);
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
  ReadBlock(F, W_E174, 2);
  ReadBlock(F, B_A2EA, W_E174);
  ReadBlock(F, B_A410, W_E174);
  for I := 0 to W_E174 - 1 do
  begin
    ReadBlock(F, Id, 2);
    if Id <> $FFFF then
    begin
      B_A09E[I] := Id;
      ReadBlock(F, Height, 2);
      B_A1C4[I] := Height;
      ReadBlock(F, Size, 2);
      ReadBlock(F, W12, 2);
      ReadBlock(F, PlaneSize, 2);
      if PlaneSize = 0 then
      begin
        P_8E54[I] := nil;
        L := W_E24E;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_92E8[I] := Ptr(W_E250, W_E24E);
        Inc(L_E1B2, Size);
        Inc(W_E24E, Size);
        ReadBlock(F, P_92E8[I]^, Size);
        W_9E54[I] := 0;
      end
      else if PlaneSize = $FFFF then
      begin
        P_8E54[I] := nil;
        L := W_E24E;
        Inc(L, (Size + 1) * 4);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_92E8[I] := Ptr(W_E250, W_E24E);
        Inc(L_E1B2, (Size + 1) * 4);
        Inc(W_E24E, (Size + 1) * 4);
        SegW := Seg(P_92E8[I]^);
        OfsW := Ofs(P_92E8[I]^);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        Inc(OfsW, Size + 1);
        ReadBlock(F, Mem[SegW:OfsW], Size);
        W_9E54[I] := 1;
      end
      else
      begin
        L := W_E24E;
        Inc(L, W12);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_8E54[I] := Ptr(W_E250, W_E24E);
        Inc(L_E1B2, W12);
        Inc(W_E24E, W12);
        ReadBlock(F, P_8E54[I]^, W12);
        L := W_E24E;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_92E8[I] := Ptr(W_E250, W_E24E);
        Inc(L_E1B2, Size);
        Inc(W_E24E, Size);
        ReadBlock(F, P_92E8[I]^, Size);
        SelectPlane(0);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(1);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(2);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(3);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        W_9E54[I] := VOfs;
        Inc(W_C540, PlaneSize);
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
  if W_E174 > $FE then Fatal(0, '');
  L_E1AE := 0;
  for I := 0 to 292 do
    if P_92E8[I] <> nil then
    begin
      if W_9E54[I] >= $BB08 then
      begin
        Size := CompileSpriteA(I, segscr[1], 0);
        L := W_E24E;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_977C[I] := Ptr(W_E60A[W_E24C], W_E24E);
        MoveBytes(Mem[segscr[1]:0], Mem[W_E250:W_E24E], Size);
        Inc(W_E24E, Size);
        Inc(L_E1AE, Size);
      end
      else if W_9E54[I] in [1, 3] then
      begin
        Size := CompileSpriteB(I, segscr[1], 0);
        L := W_E24E;
        Inc(L, Size);
        if L >= $FA00 then
        begin
          Inc(W_E24C);
          if W_E24C > 15 then Fatal(0, '');
          W_E250 := segscr[W_E24C];
          W_E24E := 0;
        end;
        P_977C[I] := Ptr(W_E60A[W_E24C], W_E24E);
        MoveBytes(Mem[segscr[1]:0], Mem[W_E250:W_E24E], Size);
        Inc(W_E24E, Size);
        Inc(L_E1AE, Size);
      end
      else
        P_977C[I] := nil;
    end
    else
      P_977C[I] := nil;
  OpenFile('FONTS.000', F);
  ReadBlock(F, FontCount, 2);
  W_E176 := $100;
  SegM := segscr[16];
  Last := FontCount + $100 - 1;
  if Last > 292 then Last := 292;
  for I := $100 to Last do
  begin
    ReadBlock(F, Id, 2);
    B_A09E[I] := Id;
    ReadBlock(F, Height, 2);
    B_A1C4[I] := Height;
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
    W_9E54[I] := 3;
    P_92E8[I] := Ptr(SegM, 0);
    Size := CompileSpriteB(I, segscr[1], 0);
    L := W_E24E;
    Inc(L, Size);
    if L >= $FA00 then
    begin
      Inc(W_E24C);
      if W_E24C > 15 then Fatal(0, '');
      W_E250 := segscr[W_E24C];
      W_E24E := 0;
    end;
    P_977C[I] := Ptr(W_E60A[W_E24C], W_E24E);
    MoveBytes(Mem[segscr[1]:0], Mem[W_E250:W_E24E], Size);
    Inc(W_E24E, Size);
    Inc(L_E1AE, Size);
  end;
  Close(F);
  if IOResult <> 0 then Fatal(8, 'FONTS.000');
  W_78D4 := segscr[1];
  P_39CC := Ptr(segscr[16], $7D00);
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
  L_E21E := 0;
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  B_9E10[0] := 8;
  P_9C10[0] := nil;
  W_36B2[0, 0] := $FFFF;
  for I := 1 to 62 do
    if W_36B2[0, I] <> $FFFF then
    begin
      P := Ptr(W_39C6[0], W_36B2[0, I] + 4);
      asm
        les di, P
        sub di, 4
        mov ax, es:[di]
        mov BmpW, ax
        mov ax, es:[di + 2]
        mov BmpH, ax
      end;
      Size := BmpW * BmpH;
      B_9E10[I] := BmpW + 1;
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
      L := W_E24E;
      Inc(L, Size);
      if L >= $FA00 then
      begin
        Inc(W_E24C);
        if W_E24C > 15 then Fatal(0, '');
        W_E250 := segscr[W_E24C];
        W_E24E := 0;
      end;
      P_9C10[I] := Ptr(W_E60A[W_E24C], W_E24E);
      Move(Mem[segscr[1]:0], Mem[W_E250:W_E24E], Size);
      Inc(L_E21E, Size);
      Inc(W_E24E, Size);
      Inc(L_E1AE, Size);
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
  ReadBlock(LevelFile, S_E64C[1], 20);
  S_E64C[0] := #18;
  if Package <> S_E64C then Fatal(5, Name);
  ReadRleChunk(LevelFile, P_78D8^, $8000);
  ReadRleChunk(LevelFile, B_88E6, $100);
  ReadRleChunk(LevelFile, A_80E6, $800);
  FillBytes(A_80E6[254], 8, 0);
  FillBytes(A_80E6[255], 8, $FF);
  ReadRleChunk(LevelFile, Paths, $2000);
  ReadRleChunk(LevelFile, A_C54C, $FE0);
  SkipRleChunk(LevelFile, $7F0);
  ReadRleChunk(LevelFile, P_78DC^, $2000);
  SkipRleChunk(LevelFile, $800);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $24 + $6C + 9);
  {$I-}
  ReadBlock(LevelFile, SfxRate, $40);
  ReadBlock(LevelFile, SfxName, $120);
  ReadBlock(LevelFile, S_E5D2, 13);
  ReadBlock(LevelFile, S_E5E0, 13);
  ReadBlock(LevelFile, S_E5FC, 13);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $27);
  {$I-}
  ReadBlock(LevelFile, Mem[W_78D4:0], 15);
  asm
    mov ax, W_78D4
    mov es, ax
    xor si, si
    seges lodsw
    shl ax, 3
    mov W_E22A, ax
    seges lodsw
    shl ax, 5
    mov W_E22C, ax
    seges lodsb
    mov B_E244, al
    seges lodsb
    mov B_E245, al
    seges lodsw
    mov W_E22E, ax
    seges lodsw
    mov W_E17A, ax
    seges lodsw
    mov W_E180, ax
    seges lodsw
    mov W_E40C, ax
    seges lodsb
    mov B_E252, al
  end;
  ReadRleChunk(LevelFile, B_E2AC, $160);
  ReadBlock(LevelFile, Mem[W_78D4:0], 4);
  asm
    mov ax, W_78D4
    mov es, ax
    xor si, si
    seges lodsb
    mov B_E40E, al
    seges lodsb
    mov B_E410, al
    seges lodsb
    mov B_E411, al
    seges lodsb
    mov B_E412, al
  end;
  B_E662 := P_78DC^[B_E40E].Frames[0];
  ReadRleChunk(LevelFile, A_DE4C, $280);
  SkipRleChunk(LevelFile, $2A0);
  ReadBlock(LevelFile, Mem[W_78D4:0], $19);
  asm
    mov ax, W_78D4
    mov es, ax
    xor si, si
    seges lodsb
    mov B_E428, al
    seges lodsb
    mov B_E429, al
    seges lodsb
    mov B_E42A, al
    seges lodsb
    mov B_E42E, al
    seges lodsb
    mov B_E43C, al
    seges lodsb
    mov B_E43D, al
    seges lodsb
    mov B_E43E, al
    seges lodsb
    mov B_E43F, al
    seges lodsb
    mov B_E440, al
    seges lodsb
    mov B_E441, al
    seges lodsb
    mov B_E442, al
    seges lodsb
    mov B_E443, al
    seges lodsb
    mov B_E444, al
    seges lodsb
    mov B_E445, al
    seges lodsb
    mov B_E446, al
    seges lodsb
    mov B_E447, al
    seges lodsb
    mov B_E476, al
    seges lodsb
    mov B_E454, al
    seges lodsb
    mov B_E470, al
    seges lodsb
    mov B_E471, al
    seges lodsb
    mov B_E472, al
    seges lodsb
    mov B_E473, al
    seges lodsb
    mov B_E474, al
    seges lodsb
    mov B_E478, al
    seges lodsb
    mov B_E20E, al
  end;
  if LevelCheat and (B_E429 = 2) then B_E429 := 0;
  ReadRleChunk(LevelFile, B_E47E, $20);
  ReadBlock(LevelFile, Mem[W_78D4:0], $13);
  asm
    mov ax, W_78D4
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
    mov I_E1CE, ax
    seges lodsw
    and ax, ax
    jns @2
    mov ax, 100
  @2:
    mov I_E1D0, ax
    seges lodsw
    and ax, ax
    jns @3
    mov ax, 100
  @3:
    mov I_E1D2, ax
    seges lodsw
    mov I_E1CC, ax
    mov ax, es:[si]
    mov word ptr S_E646, ax
    mov ax, es:[si + 2]
    mov word ptr S_E646[2], ax
    mov ax, es:[si + 4]
    mov word ptr S_E646[4], ax
  end;
  Chk := Chk xor 1234;
  if ((Chk and $FF) <> Level) or (Chk div 256 <> Episode) then Fatal(8, Name);
  if S_E646 = '9.999' then S_E646 := '999';
  {$I+}
  Close(LevelFile);
  {$I-}
  if IOResult <> 0 then Fatal(8, Name);
  MoveBytes(B_E2AC, B_E254, $58);
  asm
    mov si, offset A_DE4C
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
    mov si, offset A_C54C
    add si, 32
    mov cx, 126
    mov dx, 1
    cld
  @Ev:
    mov ah, byte ptr W_E41C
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
    mov al, byte ptr W_E41C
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
  P_8DF8 := Ptr(segscr[2], $44C0);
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
  if S_E646 <> '999' then
    Name := 'BLOCKS.' + S_E646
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
  ReadRleChunk(F, Pal427C, $300);
  ReadRleChunk(F, Pal487C, $300);
  ReadRleChunk(F, Pal487C[256], $300);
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
        A_89E6[K] := Longint(Ptr(SegV, OfsV));
        ReadRleChunk(F, Pointer(A_89E6[K])^, $400);
        if B_88E6[K] = 0 then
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
          if Cnt = 0 then B_88E6[K] := 1;
        end;
        Inc(K);
      end;
  end;
  Close(F);
  for K := $F0 to $FF do
    A_89E6[K] := Longint(Ptr(segscr[3], 0));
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
  if B_0A54 then ShutdownSound;
  SetTextMode;
  for ExitIdx := 1 to 17 do
  begin
    if ExitIdx <= 2 then
      GlobalDosFree(Word(Screens[ExitIdx]))
    else
      GlobalFreePtr(Screens[ExitIdx]);
    FreeSelector(W_E60A[ExitIdx]);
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
  I_E1D4 := Episode;
  if (I_E1D4 < 0) or (I_E1D4 > 99) then Fatal(10, 'World');
  W_E1D6 := Level;
  LoadLevel(I_E1D4, W_E1D6);
  LoadPanel;
  LoadBlocks(I_E1D4);
  FillBytes(B_A09E, SizeOf(B_A09E), 0);
  FillBytes(B_A1C4, SizeOf(B_A1C4), 0);
  LoadSprites(I_E1D4);
  B_A09E[254] := 8;
  B_A1C4[254] := 32;
  with P_78DC^[128] do
  begin
    Count := 1;
    Frames[0] := $FE;
    Frames[2] := $FE;
    OffX[0] := 0;
    OffY[0] := 0;
    Next := 0;
  end;
  for I := 0 to 127 do
    with P_78DC^[I] do
    begin
      if Unk5 = 0 then Unk5 := 31;
      if Count > 19 then Count := 19;
      if Next > 127 then Next := 0;
      for J := 0 to 18 do
        if Frames[J] > W_E174 then
          Frames[J] := $FF
        else
        begin
          Inc(OffX[J], B_A2EA[Frames[J]]);
          Inc(OffY[J], B_A410[Frames[J]]);
        end;
    end;
  for I := 1 to 126 do
    with EventRec(A_C54C[I]) do
      if (Kind = $1A) and (Code = $1D) then
      begin
        for J := 0 to 18 do
          with P_78DC^[EventRec(A_C54C[I]).Anim1] do
            if Frames[J] = $FF then Frames[J] := $FE;
        for J := 0 to 18 do
          with P_78DC^[EventRec(A_C54C[I]).Anim2] do
            if Frames[J] = $FF then Frames[J] := $FE;
      end;
end;

procedure ResetPlayer;
begin
  B_E216 := 0;
  FillBytes(A_E234, $10, 0);
  B_E414 := 0;
  I_E416 := 10;
  B_E42C := 0;
  L_E18C := 0;
  I_E1C6 := 3;
  B_E1C2 := 32;
  I_E1C8 := 32;
  I_E1C4 := 0;
  W_E418 := 0;
  W_E20C := 0;
  I_E456 := 0;
  I_E208 := 0;
  W_E20A := 0;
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
  B_E246 := False;
  for J := 1 to EnvCount do
    if Copy(EnvStr(J), 1, 6) = 'windir' then
    begin
      B_E246 := True;
      Break;
    end;
  if not B_E246 and (GetWinFlags and $80000000 = 0) then B_E246 := True;
  if B_E246 then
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
    if GetWinFlags and wf_80x87 <> 0 then S_8DE6 := '486DX' else S_8DE6 := '486SX';
  end
  else S_8DE6 := '386';
  Writeln(S_8DE6 + ' processor found');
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
  if (Month >= 11) or (Month = 1) and (Day < 15) then B_E668 := True else B_E668 := False;
  B_E248 := 0;
  B_E214 := 0;
  I_E1D4 := 0;
  W_E1D6 := 0;
  B_E44C := 0;
  B_C53C := False;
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
        B_C53C := True
      else
      begin
        for J := 1 to 8 do S[J] := Chr(Ord(S[J]) - $60 + $20);
        if S = DebugCode then
        begin
          B_E214 := 2;
          B_E248 := 1;
          Writeln('Debug mode on');
          S := ParamStr(I + 1);
          if S[1] in ['B', 'b'] then
          begin
            Val(ParamStr(I + 2), W_E44A, J);
            B_E44C := 1;
          end
          else
          begin
            Val(ParamStr(I + 1), I_E1D4, J);
            Val(ParamStr(I + 2), W_E1D6, J);
            W_E44A := 0;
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
      Inc(L_E1B6, $10000);
    end
    else if J <= 5 then
    begin
      Screens[J] := GlobalAllocPtr(0, $10000);
      Inc(L_E1B6, $10000);
    end
    else
    begin
      Screens[J] := GlobalAllocPtr(0, $FA00);
      Inc(L_E1B6, $FA00);
    end;
    segscr[J] := Seg(Screens[J]^);
    W_E60A[J] := AllocDStoCSAlias(segscr[J]);
  end;
  P_78E0 := Ptr(segscr[2], $BA00);
  W_78D4 := segscr[1];
  W_8DFE := segscr[3];
  Writeln(L_E1B6 div 1024, ' Kb memory alloc= OK');
  Writeln;
  {$I-}
  InstallKeys;
  SaveExit := ExitProc;
  ExitProc := @JazzExit;
  ResetPlayer;
  B_E41A := 0;
  StartTimer($46);
end;

{ Level start: loads the world, derives the theme palettes (B_E428) and the colour-cycling tables, reloads the
  level music and sounds, clears the actor/shot/effect lists, shows the planet approach on a new episode and sets
  up the split screen with the status panel before fading in. }
procedure StartLevel;
var
  Unused2, Unused4, Unused6: Word; { keep frame size }
  J, I: Integer;
begin
  LoadWorld(I_E1D4, W_E1D6);
  if (B_427A = 0) and (B_E428 = 2) then
    for I := 0 to 50 do
    begin
      LevelPal[I + $9C] := BlockPal[0][I * 2];
      LevelPal[$FF - I] := BlockPal[0][I * 2 + 1];
    end;
  BlockPal[0][255] := BlockPal[1][0];
  BlockPal[1][255] := BlockPal[0][0];
  BlockPal[2] := BlockPal[0];
  if W_E180 > $7FF then W_E180 := $8A6;
  if W_E180 > $A7 then W_E17C := W_E180 - $A7 else W_E17C := 0;
  W_E182 := W_E180;
  I_E17E := W_E180;
  Pal517C := LevelPal;
  FillBytes(B_78E6, $7FF, $7F);
  if B_E428 = 0 then
    asm { clear bit 15 of the $4000 words at P_8DF0^ }
      les di, P_8DF0
      mov cx, $4000
    @1:
      mov ax, es:[di]
      and ah, $7F
      mov es:[di], ax
      add di, 2
      dec cx
      jne @1
    end
  else if B_E428 = 2 then
    for I := 0 to $7FF do B_78E6[I] := I shr 1 mod 100 + $9C
  else if B_E428 in [3..7, 11] then
  begin
    for I := 0 to W_E17C do B_78E6[I] := I shr 1 mod 100 + $9C;
    for I := W_E17C to $7FF do B_78E6[I] := $7F;
    if W_E17C div 3 > $1FF then
    begin
      LevelPal[127] := BlockPal[2][W_E17C div 3 - $1FF];
      for I := W_E17C div 3 - $1FF to $FF do BlockPal[2][I] := LevelPal[127];
    end
    else if W_E17C div 3 > $FF then
    begin
      LevelPal[127] := BlockPal[1][W_E17C div 3 - $FF];
      for I := W_E17C div 3 - $FF to $FF do BlockPal[1][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[1][I] := LevelPal[127]; { BlockPal[1] again, as in the original }
    end
    else
    begin
      LevelPal[127] := BlockPal[0][W_E17C div 3 and $FF];
      for I := W_E17C div 3 to $FF do BlockPal[0][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[1][I] := LevelPal[127];
      for I := 0 to $FF do BlockPal[2][I] := LevelPal[127];
    end;
    if B_E428 = 3 then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := Pal517C[I].R shr 1;
          G := Pal517C[I].G shr 1 + 8;
          B := Pal517C[I].B - Pal517C[I].B shr 2;
          if B > $3F then B := $3F;
        end
    else if B_E428 = 11 then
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
    else if B_E428 = 4 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := Pal517C[I].R shr 2 + 0;
        LevelPal[I + $80].G := Pal517C[I].G * 2 shr 2 + 30;
        LevelPal[I + $80].B := Pal517C[I].B * 2 shr 2 + 10;
      end
    else if B_E428 = 5 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := $17 - Pal517C[I].R shr 2;
        LevelPal[I + $80].G := $2B - Pal517C[I].G shr 1;
        LevelPal[I + $80].B := $21 - Pal517C[I].B shr 1;
      end
    else if B_E428 = 6 then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := Pal517C[I].R * 3 shr 2 + $0F;
        LevelPal[I + $80].G := Pal517C[I].G * 2 div 3;
        LevelPal[I + $80].B := Pal517C[I].B * 3 shr 2 + $0F;
      end
    else if B_E428 = 7 then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := Pal517C[I].R + Pal517C[I].R shr 2;
          if R > $3F then R := $3F;
          G := Pal517C[I].G + Pal517C[I].G shr 2;
          if G > $3F then G := $3F;
          B := Pal517C[I].B shr 2;
        end
    else if B_E428 = 8 then
      asm
        les di, P_8DF0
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
  if B_E428 in [3..7, 11] then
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
  if B_0A54 then
  begin
    if B_E1FE <> 0 then
    begin
      StopSound;
      B_E1FE := 0;
    end;
    FreeSfx;
    FreeSong;
    if P9_3380 = 2 then
    begin
      LoadSong(S_E5D2);
      LoadSfx;
    end
    else
    begin
      LoadSfx;
      LoadSong(S_E5D2);
    end;
  end;
  FillBytes(B_D52C, SizeOf(B_D52C), 0);
  I_EA6A := -1;
  I_EA6C := -1;
  FillBytes(A_E66A, $400, 0);
  FillBytes(P_78E0^, $4000, 0);
  FillBytes(A_DDAC, SizeOf(A_DDAC), 0);
  FillBytes(B_E154, SizeOf(B_E154), 0);
  FillBytes(B_E164, SizeOf(B_E164), 0);
  FillBytes(B_8E00, SizeOf(B_8E00), 0);
  FillBytes(A_E0CC, SizeOf(A_E0CC), 0);
  W_E21C := 0;
  B_E202 := 0;
  I_E1C8 := 32;
  I_E1C4 := 0;
  W_E204 := 0;
  W_E418 := 0;
  W_E20A := 0;
  if (C_148E <> I_E1D4) and (B_E248 = 0) and (MacroNo = 0) then
  begin
    Inc(W_E1DA);
    SavePlanes;
    ShowApproach(I_E1D4);
    SetModeX;
    FillBytes(Buf6308, $300, $3F);
    RestorePlanes;
  end
  else
  begin
    if C_148E <> I_E1D4 then Inc(W_E1DA);
    WaitRetrace;
    FillBytes(Buf6308, $300, 0);
    Palette(FadePal);
  end;
  MoveBytes(LevelPal, PalA, $300);
  StartFade(@PalA, @Buf6308, $3F);
  SetSplitScreen;
  W_8E50 := $AD4;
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
  W_E20C := 0;
  W_C546 := W_E22A;
  W_C544 := W_E22A * 4;
  if W_E22C < $4E then I_C548 := 0 else I_C548 := W_E22C - $4E;
  I_E186 := W_E22A;
  I_E184 := I_E186 * 4;
  I_E188 := W_E22C;
  W_E226 := W_C544;
  I_E228 := I_C548;
  I_E222 := I_E184;
  I_E224 := I_E188;
  I_3E4A := W_E17A;
  P6_0974(True);
  B_C538 := 1;
  P6_0002;
  StartFade(@PalA, @Buf6308, $1F);
end;

end.
