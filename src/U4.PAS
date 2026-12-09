unit U4;
{ Planet approach screen: scaled planet picture, zooming title banner and a star field (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  StarArr = array[0..1023] of Integer;

const
  Speed: Integer = 2;

var
  StarX, StarY, StarZ: ^StarArr;
  StarCap, StarLive: Integer;

procedure ShowApproach(N: Integer);

implementation

uses Crt, U6_3CD7, U6_2CB1, U7B, MASI, U7_3530, U1C, U6B, U7A;

{ Draws the planet bitmap Src (64 pixels wide) stretched to W x H pixels, centred on the screen. Fixed point 16.16 steps,
  two pixels per store; the source height is 51 rows. }
procedure ScalePlanet(var Src; W, H: Word);
var
  Skip: Integer;
  StepX, StepY, Acc: Longint;
begin
  if (W < 2) or (H < 2) then Exit;
  StepX := $400000 div W;
  StepY := $330000 div H;
  W := W shr 1;
  Skip := 320 - W * 2;
  Acc := 0;
  asm
    push ds
    mov es, SegA000
    mov ds, word ptr Src+2
    mov ax, H
    shr ax, 1
    mov di, 100
    sub di, ax
    mov ax, di
    shl ax, 8
    shl di, 6
    add di, ax
    add di, 160
    sub di, W
    cld
  @Row:
    mov bx, word ptr Acc+2
    shl bx, 6
    add bx, word ptr Src
    mov cx, W
    xor si, si
    mov dx, word ptr StepX
    mov ax, word ptr StepX+2
    push bp
    mov bp, ax
  @Pix:
    mov al, [bx]
    add si, dx
    adc bx, bp
    add si, dx
    mov ah, [bx]
    adc bx, bp
    stosw
    dec cx
    jne @Pix
    pop bp
    add di, Skip
    mov ax, word ptr StepY
    mov bx, word ptr StepY+2
    add word ptr Acc, ax
    adc word ptr Acc+2, bx
    dec H
    jne @Row
    pop ds
  end;
end;

{ The same stretch for a banner image of SrcW x SrcH pixels (row stride 320), centred horizontally at row CenterY and
  framed above and below by a row of colour $FF. }
procedure ScaleBanner(var Src; CenterY, SrcW, SrcH, W, H: Word);
var
  Skip: Integer;
  StepX, StepY, Acc: Longint;
begin
  if (W < 2) or (H < 2) then Exit;
  StepX := Longint(SrcW) * 65536 div W;
  StepY := Longint(SrcH) * 65536 div H;
  W := W shr 1;
  Skip := 320 - W * 2;
  Acc := 0;
  asm
    push ds
    mov es, SegA000
    mov ds, word ptr Src+2
    mov ax, H
    shr ax, 1
    mov di, CenterY
    sub di, ax
    mov ax, di
    shl ax, 8
    shl di, 6
    add di, ax
    add di, 160
    sub di, W
    mov bx, di
    mov cx, W
    mov ax, $FFFF
    inc cx
    rep stosw
    mov di, bx
    add di, 320
    cld
  @Row:
    mov bx, word ptr Acc+2
    mov cx, bx
    shl cx, 8
    shl bx, 6
    add bx, cx
    add bx, word ptr Src
    mov cx, W
    xor si, si
    mov dx, word ptr StepX
    mov ax, word ptr StepX+2
    push bp
    mov bp, ax
  @Pix:
    mov al, [bx]
    add si, dx
    adc bx, bp
    add si, dx
    mov ah, [bx]
    adc bx, bp
    stosw
    dec cx
    jne @Pix
    pop bp
    add di, Skip
    mov ax, word ptr StepY
    mov bx, word ptr StepY+2
    add word ptr Acc, ax
    adc word ptr Acc+2, bx
    dec H
    jne @Row
    mov cx, W
    mov ax, $FFFF
    rep stosw
    pop ds
  end;
end;

{ Star I (0..511) gets a random position in one of the four quadrants (|x| and |y| from 32 up) and depth 150..399.
  Every star exists twice: slot I is the one being erased, slot I + 512 the one being drawn (same position, depth
  lagging behind). }
procedure InitStar(I: Integer);
var
  Spare: Integer; { unused, keeps the frame layout }
begin
  case Random(5) of
    0:
      begin
        StarX^[I] := -32 - Random(250);
        StarY^[I] := Random(250) + 32;
      end;
    1:
      begin
        StarX^[I] := Random(250) + 32;
        StarY^[I] := Random(250) + 32;
      end;
    2:
      begin
        StarX^[I] := -32 - Random(250);
        StarY^[I] := -32 - Random(250);
      end;
  else
    StarX^[I] := Random(250) + 32;
    StarY^[I] := -32 - Random(250);
  end;
  StarZ^[I] := Random(250) + 150;
  StarX^[I + 1 + $1FF] := StarX^[I];
  StarY^[I + 1 + $1FF] := StarY^[I];
  StarZ^[I + 1 + $1FF] := StarZ^[I];
end;

{ Puts star I at depth 500, where it is neither moved in nor drawn. }
procedure ParkStar(I: Integer);
begin
  StarZ^[I] := 500;
  StarZ^[I + 1 + $1FF] := 500;
end;

{ Draws a star at screen position X, Y; the depth Z selects its size and brightness. }
procedure PlotStar(X, Y, Z: Integer); assembler;
asm
  mov es, SegA000
  mov ax, Y
  mov di, ax
  shl di, 8
  shl ax, 6
  add di, ax
  add di, X
  mov ax, Z
  cmp ax, 400
  jb @1
  mov al, es:[di]
  shr al, 7
  add es:[di], al
  jmp @End
@1:
  cmp ax, 300
  jb @2
  mov al, es:[di]
  shr al, 7
  add al, al
  add es:[di], al
  jmp @End
@2:
  cmp ax, 200
  jb @3
  mov al, es:[di]
  shr al, 7
  add al, al
  add es:[di], al
  mov al, es:[di+1]
  shr al, 7
  add es:[di+1], al
  mov al, es:[di+320]
  shr al, 7
  add es:[di+320], al
  mov al, es:[di+321]
  shr al, 7
  add al, al
  add es:[di+321], al
  jmp @End
@3:
  cmp ax, 100
  jb @4
  sub di, 320
  mov al, es:[di]
  shr al, 7
  add al, al
  add es:[di], al
  mov al, es:[di-1]
  shr al, 7
  add al, al
  add es:[di-1], al
  mov al, es:[di+1]
  shr al, 7
  add al, al
  add es:[di+1], al
  mov al, es:[di-320]
  shr al, 7
  add al, al
  add es:[di-320], al
  mov al, es:[di+320]
  shr al, 7
  add al, al
  add es:[di+320], al
  jmp @End
@4:
  sub di, 640
  mov al, es:[di]
  shr al, 7
  add al, al
  add es:[di], al
  mov al, es:[di-2]
  shr al, 7
  add al, al
  add es:[di-2], al
  mov al, es:[di+2]
  shr al, 7
  add al, al
  add es:[di+2], al
  mov al, es:[di-1]
  shr al, 7
  add al, al
  add es:[di-1], al
  mov al, es:[di+1]
  shr al, 7
  add al, al
  add es:[di+1], al
  mov al, es:[di-320]
  shr al, 7
  add al, al
  add es:[di-320], al
  mov al, es:[di-640]
  shr al, 7
  add al, al
  add es:[di-640], al
  mov al, es:[di+320]
  shr al, 7
  add al, al
  add es:[di+320], al
  mov al, es:[di+640]
  shr al, 7
  add al, al
  add es:[di+640], al
  mov al, es:[di-321]
  shr al, 7
  add al, al
  add es:[di-321], al
  mov al, es:[di-319]
  shr al, 7
  add al, al
  add es:[di-319], al
  mov al, es:[di+319]
  shr al, 7
  add al, al
  add es:[di+319], al
  mov al, es:[di+321]
  shr al, 7
  add al, al
  add es:[di+321], al
@End:
end;

{ Undoes PlotStar by the reverse arithmetic on the pixels it changed, so the picture below survives. }
procedure UnplotStar(X, Y, Z: Integer); assembler;
asm
  mov es, SegA000
  mov ax, Y
  mov di, ax
  shl di, 8
  shl ax, 6
  add di, ax
  add di, X
  mov ax, Z
  cmp ax, 400
  jb @1
  mov al, es:[di]
  shr al, 7
  sub es:[di], al
  jmp @End
@1:
  cmp ax, 300
  jb @2
  mov al, es:[di]
  shr al, 7
  add al, al
  sub es:[di], al
  jmp @End
@2:
  cmp ax, 200
  jb @3
  mov al, es:[di]
  shr al, 7
  add al, al
  sub es:[di], al
  mov al, es:[di+1]
  shr al, 7
  sub es:[di+1], al
  mov al, es:[di+320]
  shr al, 7
  sub es:[di+320], al
  mov al, es:[di+321]
  shr al, 7
  add al, al
  sub es:[di+321], al
  jmp @End
@3:
  cmp ax, 100
  jb @4
  sub di, 320
  mov al, es:[di]
  shr al, 7
  add al, al
  sub es:[di], al
  mov al, es:[di-1]
  shr al, 7
  add al, al
  sub es:[di-1], al
  mov al, es:[di+1]
  shr al, 7
  add al, al
  sub es:[di+1], al
  mov al, es:[di-320]
  shr al, 7
  add al, al
  sub es:[di-320], al
  mov al, es:[di+320]
  shr al, 7
  add al, al
  sub es:[di+320], al
  jmp @End
@4:
  sub di, 640
  mov al, es:[di]
  shr al, 7
  add al, al
  sub es:[di], al
  mov al, es:[di-2]
  shr al, 7
  add al, al
  sub es:[di-2], al
  mov al, es:[di+2]
  shr al, 7
  add al, al
  sub es:[di+2], al
  mov al, es:[di-1]
  shr al, 7
  add al, al
  sub es:[di-1], al
  mov al, es:[di+1]
  shr al, 7
  add al, al
  sub es:[di+1], al
  mov al, es:[di-320]
  shr al, 7
  add al, al
  sub es:[di-320], al
  mov al, es:[di-640]
  shr al, 7
  add al, al
  sub es:[di-640], al
  mov al, es:[di+320]
  shr al, 7
  add al, al
  sub es:[di+320], al
  mov al, es:[di+640]
  shr al, 7
  add al, al
  sub es:[di+640], al
  mov al, es:[di-321]
  shr al, 7
  add al, al
  sub es:[di-321], al
  mov al, es:[di-319]
  shr al, 7
  add al, al
  sub es:[di-319], al
  mov al, es:[di+319]
  shr al, 7
  add al, al
  sub es:[di+319], al
  mov al, es:[di+321]
  shr al, 7
  add al, al
  sub es:[di+321], al
@End:
end;

{ Moves the star field one step towards the viewer (depth minus Speed), projected as x * 256 div z + 160. Stars that
  leave the screen or pass the viewer are recycled while StarLive <= StarCap, otherwise retired (depth -1). }
procedure UpdateStars;
var
  Z, Spare, SX, SY, I, J, Left: Integer;
begin
  Left := StarLive;
  for I := 0 to StarLive do
  begin
    Dec(StarZ^[I], Speed);
    Z := StarZ^[I];
    if Z > 0 then
    begin
      SX := StarX^[I] shl 8 div Z + 160;
      SY := StarY^[I] shl 8 div Z + 100;
      if (SX >= 3) and (SX <= 316) and (SY >= 2) and (SY <= 197) then
        UnplotStar(SX, SY, Z);
    end;
    J := I + 1 + $1FF;
    if (StarZ^[J] > -1) and (StarZ^[J] < Z + 16) then Continue;
    Dec(StarZ^[J], Speed);
    Z := StarZ^[J];
    if Z <= 0 then
    begin
      if Left <= StarCap then
        ParkStar(I)
      else
      begin
        if Left > 0 then Dec(Left);
        StarZ^[I] := -1;
        StarZ^[J] := -1;
      end;
    end
    else if Z < 500 then
    begin
      SX := StarX^[J] shl 8 div Z + 160;
      SY := StarY^[J] shl 8 div Z + 100;
      if (SX < 3) or (SX > 316) or (SY < 2) or (SY > 197) then
      begin
        if Left <= StarCap then
          ParkStar(I)
        else
        begin
          if Left > 0 then Dec(Left);
          StarZ^[I] := -1;
          StarZ^[J] := -1;
        end;
      end
      else
        PlotStar(SX, SY, Z);
    end;
  end;
end;

{ Maps the pixel values of the two banner text bitmaps to palette indices $C0 + 2 * value. }
procedure FixBannerPalette;
begin
  asm
    mov ax, DrawSeg
    mov es, ax
    mov di, $1040
    mov dx, $1D60
    cld
    xor cx, cx
  @1:
    mov cx, es:[di]
    and cx, cx
    je @4
    and cl, cl
    je @2
    add cl, cl
    add cl, $C0
    mov es:[di], cl
    and ch, ch
    je @3
  @2:
    add ch, ch
    add ch, $C0
  @3:
    mov es:[di], cx
  @4:
    add di, 2
    dec dx
    jne @1
  end;
end;

{ "NOW APPROACHING <planet>" screen of planet N (PLANET.nnn, layout in the engine notes): a star field, the two banner
  lines zooming in, then the planet growing to 200 pixels width with a sound effect; ends at the end of the animation or
  on Esc. Y is the frame counter (-140..900) that selects the phase: stars only, stars and banner zoom, planet grows
  (Y > 0), final planet zoom (Y > 350). }
procedure ShowApproach(N: Integer);
var
  Cnt, Pos: Integer;
  Spare: array[0..7] of Byte; { unused, keeps the frame layout }
  Dt: Integer;
  S: string[3];
  Pic: Pointer;
  Pal: PaletteType;
  Name: string[40];
  Zoom, Y, Accel: Integer;
  F: File;
  BannerA, BannerB: Pointer;
  BannerY, BannerX: Integer;
  BannerWA, BannerWB: Integer;
  Saved: Word;
begin
  SetMode13;
  FontFree := Ptr(ScratchSeg, $7D00);
  ClearFont(1);
  LoadFont('FONTMN1', 1);
  FontIdx := 1;
  Str(N, S);
  if Length(S) = 1 then
    S := '00' + S
  else if Length(S) = 2 then
    S := '0' + S;
  OpenFile('PLANET.' + S, F);
  ReadBlock(F, Cnt, 2);
  ReadBlock(F, Name[0], 1);
  ReadBlock(F, Name[1], Ord(Name[0]));
  ReadBlock(F, Pal, 768);
  ReadBlock(F, Mem[ScratchSeg:$6F40], $DC0);
  Close(F);
  DrawSeg := ScratchSeg;
  BannerWA := TextWidth(Name);
  FillBytes(Mem[DrawSeg:$1040], $4B00, 0);
  DrawTextKey(0, 13, Name);
  BannerA := Ptr(DrawSeg, $1040);
  Name := 'NOW APPROACHING';
  DrawTextKey(0, 35, Name);
  BannerB := Ptr(DrawSeg, $2BC0);
  BannerWB := TextWidth(Name);
  FixBannerPalette;
  for Cnt := 0 to $1FF do
    InitStar(Cnt);
  FillChar(Pal[255], 3, 0);
  SetPaletteBios(Pal);
  Pic := Ptr(ScratchSeg, $6F40);
  StarLive := $1F;
  Ticks := 0;
  Pos := 2;
  Y := -140;
  StarCap := StarLive;
  Zoom := 2;
  Accel := 0;
  BannerY := $78;
  BannerX := 4;
  if KeysInstalled then
  begin
    FillChar(Keys, SizeOf(Keys), 0);
    KeyPressed := False;
  end;
  if SoundReady and not SpeakerOnly then
  begin
    SetVoicesGame;
    if SfxVolume <= 0 then
      SetSfxVolume(1)
    else
      SetSfxVolume(SfxVolume);
    NextVoice := 0;
    SongPlaying := True;
    Saved := Longint(Sfx[9].PlayRate);
    Longint(Sfx[9].PlayRate) := 3000;
  end;
  asm
    mov es, SegA000
    xor di, di
    mov cx, $7D00
    mov ax, $FFFF
    cld
    rep stosw
  end;
  Ticks := 0;
  repeat
    if Ticks = 0 then
    begin
      repeat until Ticks <> 0;
      if StarLive <= StarCap then
        if StarCap < $1FD then Inc(StarCap, 2);
      if StarLive < StarCap then Inc(StarLive);
    end
    else if StarCap > 100 then
      Dec(StarCap, 3);
    Dt := Ticks + 1;
    Ticks := 0;
    if Y > 350 then
    begin
      if Y <> 701 then
      begin
        Y := 701;
        if not SpeakerOnly then PlaySfx(1);
      end;
      Inc(Accel, Dt);
      Inc(Pos, Accel);
      if Pos > 200 then
      begin
        Y := 900;
        Break;
      end;
      ScalePlanet(Pic^, Pos, Pos * 51 shr 6);
    end
    else if Y > -20 then
    begin
      UpdateStars;
      if Zoom < 64 then Inc(Zoom);
      Inc(BannerY);
      if BannerY > 187 then BannerY := 187;
      ScaleBanner(BannerA^, BannerY, BannerWA, 22, BannerWA * Zoom shr 6, 22 * Zoom shr 6);
      ScaleBanner(BannerB^, 75 - Zoom, BannerWB, 22, BannerWB * Zoom shr 6, 22 * Zoom shr 6);
      if Y > 0 then
      begin
        if (Pos = 8) and not SpeakerOnly then PlaySfx(9);
        if Pos < 64 then Inc(Pos);
        ScalePlanet(Pic^, Pos, Pos * 51 shr 6);
      end;
    end
    else
      UpdateStars;
    Inc(Y);
  until (Keys[ScanEsc] <> 0) or (Y > 900);
  asm
    mov dx, $3DA
  @1:
    in al, dx
    test al, 8
    je @1
  @2:
    in al, dx
    test al, 8
    jne @2
    mov dx, $3C8
    xor al, al
    out dx, al
    inc dx
    cld
    mov cx, $100
  @3:
    mov al, $3F
    out dx, al
    mov al, $3F
    out dx, al
    mov al, $3F
    out dx, al
    loop @3
    mov es, SegA000
    xor di, di
    db 66h
    xor ax, ax
    mov cx, $3E80
    db 66h
    rep stosw
  end;
  Keys[ScanEsc] := 0;
  if SoundReady and not SpeakerOnly then
    Longint(Sfx[9].PlayRate) := Saved;
  NoSound;
end;

begin
  GetMem(StarX, $800);
  GetMem(StarY, $800);
  GetMem(StarZ, $800);
end.
