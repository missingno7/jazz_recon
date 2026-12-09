unit Approach;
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

uses Crt, Globals, Vga, VMode, MASI, Keyboard, Clock, Audio, Scenes;

{ Draws the planet bitmap Src (64 pixels wide, rows 0..50 used; the colour indexes are copied, 0 is not transparent) stretched
  to W x H pixels, centred on the screen (columns 160 - W div 2 on, rows 100 - H div 2 on), with nearest-pixel sampling:
  output pixel (i, j) takes the source pixel (i * 64 div W, j * 51 div H) (16.16 fixed point, the steps are 64 / W and 51 /
  H). Pixels are stored in pairs, so an odd W is drawn one pixel narrower. Nothing is drawn when W or H is below 2. }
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

{ The same stretch for a banner image of SrcW x SrcH pixels (row stride 320, colour 0 and every other value copied), centred
  horizontally at row CenterY, in W x H pixels, and framed above and below by a row of colour $FF (the background colour,
  which erases what the previous, smaller picture left). }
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

{ Star I (0..511) gets a random position in one of the four quadrants (|x| and |y| from 32 to 281; the quadrant x > 0, y < 0
  has 2 chances in 5, the others 1 in 5) and a depth z of 150..399. Every star exists twice: slot I is the one that erases,
  slot I + 512 the one that draws (same position, depth lagging behind). A star at depth z and position (x, y) is shown at the
  screen point (x * 256 div z + 160, y * 256 div z + 100) with the multiplication wrapped to 16 bits (x shl 8 is a 16-bit
  Integer, so |x| >= 128 gives a wrong sign and magnitude, which is part of the look). }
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

{ Draws a star at screen position X, Y by arithmetic on the pixels under it: each pixel that it covers with the value v gets
  (v shr 7) * k added (byte wrap), k being 1 or 2, that is: pixels with bit 7 set (the background $FF and the cyan ramp
  $F0..$FE of the planet palette) are changed, pixels below $80 (the planet and the banners) are not. The pattern depends on
  the depth Z: from 400 up one pixel (k 1), from 300 one pixel (k 2), from 200 a 2 x 2 block, from 100 a plus of 5 pixels
  centred one row above (X, Y - 1), below 100 a diamond of 13 pixels of radius 2 centred two rows above (k = 2 everywhere
  except 1 for the farthest pixel and for the right and lower left pixels of the 2 x 2 block). UnplotStar subtracts the same
  quantities. }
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

{ Undoes PlotStar by the reverse arithmetic (subtracting (v shr 7) * k from the same pixels), which restores the pixels of a
  plotted star only if they still have bit 7 set when the subtraction is made (an updated value with bit 7 clear stays, so the
  trail is part of the effect). }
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

{ Moves the star field one step towards the viewer (depth minus Speed = 2 per call) for stars 0..StarLive: the erase slot is
  unplotted at its old position (if the old depth was positive and the projected point on the screen, columns 3..316 and rows
  2..197), the draw slot follows the erase slot at a lag of 16 depth units (it stays where it is until its depth is at least
  that of the erase slot + 16 and, after that, moves each call) and is drawn at the new point. Stars that leave the screen or
  pass the viewer (depth <= 0) are recycled by parking them at depth 500, where they are neither moved in nor drawn, while
  StarLive <= StarCap; otherwise they are retired (depth -1) and the live count goes down. ShowApproach raises StarCap by 2
  and StarLive by 1 per pass (up to 509), so the field fills over about 480 passes. }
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

{ The "NOW APPROACHING <planet>" screen of planet N (PLANET.nnn: 16-bit count, planet name as a string, a 768 byte palette in
  the 6-bit DAC range, then the 64 x 55 byte planet bitmap, the layout is in docs/engine/ui.md): the stars rush towards the
  viewer, the planet name zooms in from the middle and moves down to row 187, "NOW APPROACHING" zooms in and moves up to row
  11, then the planet grows from the middle and finally rushes towards the viewer; ends when it has grown past 200 pixels,
  after at most 900 steps, or on Esc. The palette of the file is loaded with colour 255 forced to black, and the banner pixels
  (palette $C0 + 2 * value) and the planet use the file's colours.
  Y is the step counter, -140 .. 900, one step per pass of the loop, that selects the phase and which is advanced at most once
  per timer tick (70 Hz; on a slower machine a pass takes longer and the star count StarCap goes down by 3 per pass to 100, on
  a faster one the loop waits for the tick and StarCap goes up by 2): Y < -20 only stars; Y -20..350 stars and the banners
  (Zoom 2 to 64 in steps of 1, so the banners reach full size after 62 passes; the name banner moves down 1 row per pass from
  row 120, the other up with the zoom from row 73); from Y > 0 also the planet, Pos 2..64 pixels wide (+1 per pass; sound
  effect 9 at width 8, with its pitch set to 3000, Pos * 51 div 64 rows); Y > 350 final rush: Y becomes 701 once (sound effect
  1), then each pass Accel += Dt (the ticks elapsed in the pass, at least 1) and Pos += Accel, the planet drawn Pos wide,
  until Pos > 200 (about 17 passes). The loop then waits for a retrace, loads the DAC with white (all 256 colours 63, 63, 63)
  and clears the screen, so that the level starts by a fade in from white. }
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
