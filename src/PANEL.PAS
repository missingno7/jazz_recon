unit Panel;
{ In-game status panel (mode X): time, ammo, score and lives counters drawn from latched digit glyphs, the energy
  bar with its three difficulty variants, the character portrait and its sparkle effect (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

procedure DrawWord(Pos, Width: Integer; Value: Word);
procedure LoadPortrait(Face: Word);
procedure LoadPortraitRows(Rows: Integer; Face: Word);
procedure UpdateStatus;
procedure InitStatus;

const
  AmmoShown: Word = 213;
  Unused076A: Word = 213;
  Unused076C: Word = 213;

var
  Unread3B86: Word;
  Unread3B88: Word;
  Unused3B8A: Word;

implementation

uses Crt, Clock, Audio, Vga, Globals;

const
  { The status panel is the first 33 rows of video memory (offset = row * RowBytes + byte column), shown under the split
    line. A digit is a glyph of 2 bytes by 7 rows; glyph k is copied from PanelDigits + 16 * k by latch copies. Glyphs 0..9
    are the digits, 10 and 11 the two halves of the infinity sign. }
  PanelDigits = PanelGlyphVideo + 40 * 16;
  GlyphInfinityLeft = 10;
  GlyphInfinityRight = 11;
  PanelScore = $1FD;       { 7 digits }
  PanelMinutes = $213;     { 1 digit, then PanelSeconds 2 digits; the tenth of a second PanelTenths 1 digit }
  PanelSeconds = $216;
  PanelTenths = $21B;
  PanelWorld = $6BA;       { 2 digits, then PanelLevel 1 digit }
  PanelLevel = $6BF;
  PanelLives = $6AB;       { 2 digits }
  PanelAmmo = $6C8;        { 3 digits, the third at $6CC }
  PanelPortrait = $13A;    { the weapon picture: PortraitCols bytes by PortraitRows rows in every plane }
  PanelBar = $695;         { the energy bar: one row of 16 bytes is built here, then copied to the next six rows }
  PanelBlank = $51;        { a byte in the unseen margin column of the panel row 0, latched to blank a digit }
  PortraitCols = 16;
  PortraitRows = 26;
  PortraitFaceSize = $800; { bytes of one picture in PortraitBank: four planes of PortraitCols * PortraitRows, padded }

{ Copies one 2x7 byte digit glyph from video memory to Dst (write mode 1, latches). }
procedure DrawGlyph(Dst, Digit: Word); assembler;
asm
  mov dx, ds
  mov si, Digit
  shl si, 4
  add si, PanelDigits
  mov di, Dst
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  movsb
  movsb
  add di, RowBytes - 2
  mov ds, dx
end;

{ Draws Value right-aligned in Width digit glyphs (2 video bytes = 8 pixels apart) at video offset Pos. Digits come
  from the glyph strip at the end of video memory; a space is drawn like a 0, so counters show leading zeros. }
procedure DrawWord(Pos, Width: Integer; Value: Word);
var
  I: Integer;
  S: string[8];
begin
  Str(Value:Width, S);
  for I := 1 to Width do
  begin
    if S[I] in ['1'..'9'] then
      DrawGlyph(Pos, Ord(S[I]) - 48)
    else
      DrawGlyph(Pos, 0);
    Inc(Pos, 2);
  end;
end;

{ As DrawWord for a Longint (the score, 7 digits). }
procedure DrawLong(Pos, Width: Integer; Value: Longint);
var
  I: Integer;
  S: string[8];
begin
  Str(Value:Width, S);
  for I := 1 to Width do
  begin
    if S[I] in ['1'..'9'] then
      DrawGlyph(Pos, Ord(S[I]) - 48)
    else
      DrawGlyph(Pos, 0);
    Inc(Pos, 2);
  end;
end;

{ Blanks a digit cell (2 bytes x 7 rows) at Dst by latch copies from PanelBlank (write mode 1); used for the third ammo
  digit beside the infinity sign. }
procedure BlankDigit(Dst: Word); assembler;
asm
  mov ax, SegA000
  mov es, ax
  mov di, Dst
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  xor ax, ax
  mov al, es:[PanelBlank]
  mov es:[di], ax
  mov es:[di+RowBytes], ax
  mov es:[di+RowBytes * 2], ax
  mov es:[di+RowBytes * 3], ax
  mov es:[di+RowBytes * 4], ax
  mov es:[di+RowBytes * 5], ax
  mov es:[di+RowBytes * 6], ax
end;

{ Energy bar, one variant per difficulty (BarEasy, BarNormal, BarHard; same code, other table). The bar is 64 pixels
  (16 bytes) wide and 7 rows high at PanelBar. It is not proportional to PlayerEnergy but a step per 8 energy units (a
  full bar is MaxEnergy $20 / $18 / $10): the energy band gives the palette colour and the length in pixels the bar is
  heading for, EnergyShown follows that length by one pixel per call (the caller runs it every second frame) and the bar
  is redrawn whenever EnergyShown changes. Equal lengths redraw only in the last band, whose colour blinks ($20 +
  GameTick and $F). Energy below 0 gives length 0: the bar empties. The row is built in the first line (black $1F, then
  EnergyShown pixels in the colour, written by plane masks, the last byte only on its first planes) and copied by latch
  copies to the six rows below. Quirk: the plane mask starts as $1F, so the first byte shows 4 pixels at once, whatever
  the length. BarEasy: energy >= $20 colour $18 length 63; >= $18 colour $11 length 50; >= $10 colour $50 length 37; >=
  8 colour $20 length 20; >= 0 blinking, length 10. }
procedure BarEasy; assembler;
var
  Unused, Color, Level: Integer; { Unused keeps the frame size; Level is written, never read }
asm
  mov cx, PlayerEnergy
  mov Level, cx
  cmp cx, 20h
  jl @n0
  mov cx, 18h
  mov si, 3Fh
  jmp @go
@n0:
  cmp cx, 18h
  jl @n1
  mov cx, 11h
  mov si, 32h
  jmp @go
@n1:
  cmp cx, 10h
  jl @n2
  mov cx, 50h
  mov si, 25h
  jmp @go
@n2:
  cmp cx, 8
  jl @n3
  mov cx, 20h
  mov si, 14h
  jmp @go
@n3:
  cmp cx, 0
  js @neg
  mov cx, GameTick
  and cx, 0Fh
  add cx, 20h
  mov si, 0Ah
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, EnergyShown
  cmp ax, si
  jle @up
  dec EnergyShown
  mov si, EnergyShown
  jmp @draw
@up:
  jl @inc
  cmp si, 0Ah
  je @draw
  jmp @done
@inc:
  inc EnergyShown
  mov si, EnergyShown
@draw:
  push ds
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov di, PanelBar
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  inc dx
  mov cx, 8
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  mov ax, 1F1Fh
  rep stosw
  sub di, 10h
  mov cx, Color
  and si, si
  jle @fin
  mov bl, 1
  or al, bl
@bit:
  shl bl, 1
  cmp bl, 10h
  jne @nx
  out dx, al
  xor al, al
  mov bl, 1
  mov es:[di], cl
  inc di
@nx:
  or al, bl
  dec si
  jne @bit
  xor al, bl
  out dx, al
  mov es:[di], cl
@fin:
  mov al, 0Fh
  out dx, al
  mov dx, VgaGcIndex
  mov ax, GcModeLatchCopy
  out dx, ax
  mov cx, 10h
  mov si, PanelBar
  mov di, PanelBar + RowBytes * 1
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 2
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 3
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 4
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 5
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 6
  rep movsb
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  pop ds
@done:
end;

{ The energy bar for Normal (full bar MaxEnergy $18), see BarEasy. Energy >= $18 colour $18 length 63; >= $10 colour $11
  length 47; >= 8 colour $50 length 31; >= 0 blinking, length 15. }
procedure BarNormal; assembler;
var
  Unused, Color, Level: Integer; { Unused keeps the frame size; Level is written, never read }
asm
  mov cx, PlayerEnergy
  mov Level, cx
  cmp cx, 18h
  jl @n0
  mov cx, 18h
  mov si, 3Fh
  jmp @go
@n0:
  cmp cx, 10h
  jl @n1
  mov cx, 11h
  mov si, 2Fh
  jmp @go
@n1:
  cmp cx, 8
  jl @n2
  mov cx, 50h
  mov si, 1Fh
  jmp @go
@n2:
  cmp cx, 0
  js @neg
  mov cx, GameTick
  and cx, 0Fh
  add cx, 20h
  mov si, 0Fh
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, EnergyShown
  cmp ax, si
  jle @up
  dec EnergyShown
  mov si, EnergyShown
  jmp @draw
@up:
  jl @inc
  cmp si, 0Fh
  je @draw
  jmp @done
@inc:
  inc EnergyShown
  mov si, EnergyShown
@draw:
  push ds
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov di, PanelBar
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  inc dx
  mov cx, 8
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  mov ax, 1F1Fh
  rep stosw
  sub di, 10h
  mov cx, Color
  and si, si
  jle @fin
  mov bl, 1
  or al, bl
@bit:
  shl bl, 1
  cmp bl, 10h
  jne @nx
  out dx, al
  xor al, al
  mov bl, 1
  mov es:[di], cl
  inc di
@nx:
  or al, bl
  dec si
  jne @bit
  xor al, bl
  out dx, al
  mov es:[di], cl
@fin:
  mov al, 0Fh
  out dx, al
  mov dx, VgaGcIndex
  mov ax, GcModeLatchCopy
  out dx, ax
  mov cx, 10h
  mov si, PanelBar
  mov di, PanelBar + RowBytes * 1
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 2
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 3
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 4
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 5
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 6
  rep movsb
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  pop ds
@done:
end;

{ The energy bar for Hard and Turbo (full bar MaxEnergy $10), see BarEasy. Energy >= $10 colour $18 length 63; >= 8 colour
  $11 length 42; >= 0 blinking, length 21. }
procedure BarHard; assembler;
var
  Unused, Color, Level: Integer; { Unused keeps the frame size; Level is written, never read }
asm
  mov cx, PlayerEnergy
  mov Level, cx
  cmp cx, 10h
  jl @n0
  mov cx, 18h
  mov si, 3Fh
  jmp @go
@n0:
  cmp cx, 8
  jl @n1
  mov cx, 11h
  mov si, 2Ah
  jmp @go
@n1:
  cmp cx, 0
  js @neg
  mov cx, GameTick
  and cx, 0Fh
  add cx, 20h
  mov si, 15h
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, EnergyShown
  cmp ax, si
  jle @up
  dec EnergyShown
  mov si, EnergyShown
  jmp @draw
@up:
  jl @inc
  cmp si, 15h
  je @draw
  jmp @done
@inc:
  inc EnergyShown
  mov si, EnergyShown
@draw:
  push ds
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov di, PanelBar
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  inc dx
  mov cx, 8
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  mov ax, 1F1Fh
  rep stosw
  sub di, 10h
  mov cx, Color
  and si, si
  jle @fin
  mov bl, 1
  or al, bl
@bit:
  shl bl, 1
  cmp bl, 10h
  jne @nx
  out dx, al
  xor al, al
  mov bl, 1
  mov es:[di], cl
  inc di
@nx:
  or al, bl
  dec si
  jne @bit
  xor al, bl
  out dx, al
  mov es:[di], cl
@fin:
  mov al, 0Fh
  out dx, al
  mov dx, VgaGcIndex
  mov ax, GcModeLatchCopy
  out dx, ax
  mov cx, 10h
  mov si, PanelBar
  mov di, PanelBar + RowBytes * 1
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 2
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 3
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 4
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 5
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, PanelBar + RowBytes * 6
  rep movsb
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  pop ds
@done:
end;

{ The sparkle of the weapon icon: with the graphics controller function XOR, the portrait area (PanelPortrait, 26 rows
  of 16 bytes) is overwritten with words of an arithmetic sequence (first word and step SeedA + $100, the step doubling
  by rotation every row): planes 0 and 1 with SeedA, then planes 2 and 3 with SeedB. UpdateStatus calls it with random
  seeds, so the picture dissolves into noise. }
procedure SparkleFill(SeedA, SeedB: Word); assembler;
var
  Unused: Word; { keeps frame size }
asm
  push ds
  mov ds, SegA000
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov ax, GcRotateXor
  out dx, ax
  mov ax, GcSetReset3F
  out dx, ax
  mov ax, GcBitMaskLow
  out dx, ax
  mov di, PanelPortrait
  mov cx, PortraitRows
  mov dx, VgaSeqData
  mov al, ds:[50h]
  mov al, 3
  out dx, al
  mov ax, SeedA
  add ax, 100h
  mov si, ax
@a:
  mov [di], ax
  add ax, si
  mov [di+2], ax
  add ax, si
  mov [di+4], ax
  add ax, si
  mov [di+6], ax
  add ax, si
  mov [di+8], ax
  add ax, si
  mov [di+0Ah], ax
  add ax, si
  mov [di+0Ch], ax
  add ax, si
  mov [di+0Eh], ax
  add di, RowBytes
  rol si, 1
  dec cx
  jne @a
  mov al, 0Ch
  out dx, al
  mov di, PanelPortrait
  mov cx, PortraitRows
  mov ax, SeedB
  add ax, 100h
  mov si, ax
@b:
  mov [di], ax
  add ax, si
  mov [di+2], ax
  add ax, si
  mov [di+4], ax
  add ax, si
  mov [di+6], ax
  add ax, si
  mov [di+8], ax
  add ax, si
  mov [di+0Ah], ax
  add ax, si
  mov [di+0Ch], ax
  add ax, si
  mov [di+0Eh], ax
  add di, RowBytes
  rol si, 1
  dec cx
  jne @b
  mov dx, VgaGcIndex
  mov ax, GcRotateNone
  out dx, ax
  mov ax, GcModeCpuWrite
  out dx, ax
  mov ax, GcBitMaskAll
  out dx, ax
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  pop ds
end;

{ Copies the 64 x 26 picture of Face (the weapon slot, one picture of PortraitFaceSize bytes in PortraitBank) to
  PanelPortrait, four planes of 16 bytes per row, and records Face as the picture shown (WeaponIconId). }
procedure LoadPortrait(Face: Word); assembler;
var
  RowSrc: Word;
asm
  push ds
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  mov ax, SegA000
  mov es, ax
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov ax, Face
  shl ax, 0Bh
  lds si, PortraitBank
  add si, ax
  mov RowSrc, si
  mov bx, PanelPortrait
  mov cx, PortraitRows
  mov dx, VgaSeqData
@row:
  mov si, RowSrc
  mov al, 1
  out dx, al
  mov di, bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  inc al
  out dx, al
  mov di, bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al, 1
  out dx, al
  mov di, bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al, 1
  out dx, al
  mov di, bx
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  add bx, RowBytes
  add RowSrc, PortraitCols * 4
  dec cx
  jne @row
  pop ds
  mov ax, Face
  mov WeaponIconId, al
end;

{ One step of the weapon picture sliding in from the top (UpdateStatus calls it once per frame with Rows = 0, 1, ..
  25): the Rows rows shown so far move down by one row (latch copies, last row first), and image row 25 - Rows of Face
  is written into the top row, so the picture's bottom row comes first and ends on the last row after 26 steps. Rows = 0
  only writes the top row. }
procedure LoadPortraitRows(Rows: Integer; Face: Word); assembler;
var
  Unused: Word; { keeps frame size }
asm
  push ds
  mov dx, VgaSeqIndex
  mov ax, SeqAllPlanes
  out dx, ax
  mov ax, SegA000
  mov es, ax
  cmp Rows, 0
  je @new
  mov ds, ax
  mov dx, VgaGcIndex
  mov ax, GcModeLatchCopyAlt
  out dx, ax
  mov di, PanelPortrait
  mov ax, Rows
  mov cx, RowBytes
  mul cx
  add di, ax
  mov si, di
  sub si, RowBytes
  mov cx, Rows
@mv:
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  sub di, RowBytes + PortraitCols
  sub si, RowBytes + PortraitCols
  dec cx
  jne @mv
  pop ds
  push ds
@new:
  mov dx, VgaGcIndex
  mov ax, GcModeCpuWrite
  out dx, ax
  mov ax, Face
  shl ax, 0Bh
  mov cx, PortraitRows - 1
  sub cx, Rows
  shl cx, 6
  add ax, cx
  lds si, PortraitBank
  add si, ax
  mov dx, VgaSeqData
  mov al, 1
  out dx, al
  mov di, PanelPortrait
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  inc al
  out dx, al
  mov di, PanelPortrait
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al, 1
  out dx, al
  mov di, PanelPortrait
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  shl al, 1
  out dx, al
  mov di, PanelPortrait
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  movsb
  pop ds
end;

{ Per-frame panel refresh (called once per frame by PlayLevel): the tenths digit (SubSecond div 7) and, when TimeLeft changed,
  m:ss (TimeLeft is clamped to $257 = 9:59), skipped in the end-of-level camera and while respawning; lives; the score
  counts down by 10 per frame and up by 50 (1 when close) on every second frame; ammo counts by 2 per frame (the blaster
  shows the infinity sign and a blank); the energy bar every second frame. Only digits that changed are redrawn.
  The weapon picture is driven by WeaponIconId (the weapon whose picture is shown, or $F2..$FF during the sparkle) and
  WeaponIconRows (rows of the picture already slid in, 26 = complete):
    Weapon <> WeaponIconId     the new picture slides in from the top, one row per frame (Rows := 0, LoadPortraitRows)
    WeaponIconRows = -1        set by PlayLevel when the weapon key finds no other weapon with ammo: the picture sparkles
                               (SparkleFill with random seeds) for 14 frames (WeaponIconId counts down from $FF to $F1),
                               then it is redrawn whole (LoadPortrait)
  Weapon 0 shows no ammo count but the infinity sign. }
procedure UpdateStatus;
var
  Unused1, Unused2, Unused3, Unused4: Integer; { keeps frame size }
begin
  SetLatchCopyMode;
  SelectAllPlanes;
  if (CamMode = 0) and (RespawnTimer = 0) then
  begin
    if TimeLeft > 0 then
      DrawWord(PanelTenths, 1, SubSecond div 7);
    if ShownTime <> TimeLeft then
    begin
      if TimeLeft > $257 then
        TimeLeft := $257;
      if TimeLeft < 0 then
      begin
        DrawWord(PanelMinutes, 1, 0);
        DrawWord(PanelSeconds, 2, 0);
      end
      else
      begin
        DrawWord(PanelMinutes, 1, TimeLeft div 60);
        DrawWord(PanelSeconds, 2, TimeLeft mod 60);
      end;
      ShownTime := TimeLeft;
    end;
  end;
  if ShownLives <> LivesLeft then
  begin
    if LivesLeft <= 0 then
      DrawWord(PanelLives, 2, 0)
    else
      DrawWord(PanelLives, 2, LivesLeft);
    ShownLives := LivesLeft;
  end;
  if ShownScore > PlayerScore then
  begin
    { original bug: the test is inverted (ShownScore - 10 < PlayerScore was meant), so the display always steps by 10,
      passes below PlayerScore and then counts up again }
    if ShownScore + 10 > PlayerScore then
      Dec(ShownScore, 10)
    else
      Dec(ShownScore);
    DrawLong(PanelScore, 7, ShownScore);
  end
  else if FrameParity <> 0 then
    if ShownScore < PlayerScore then
    begin
      if ShownScore + 50 < PlayerScore then
        Inc(ShownScore, 50)
      else
        Inc(ShownScore);
      DrawLong(PanelScore, 7, ShownScore);
      if SpeakerOnly then
        if SpeakerSfxOn > 0 then
          Sound(100);
    end;
  if Weapon = 0 then
  begin
    DrawGlyph(PanelAmmo, GlyphInfinityLeft);
    DrawGlyph(PanelAmmo + 2, GlyphInfinityRight);
    BlankDigit(PanelAmmo + 4);
    AmmoShown := 0;
  end
  else if WeaponAmmo[Weapon] <> AmmoShown then
  begin
    if WeaponAmmo[Weapon] > 999 then
      WeaponAmmo[Weapon] := 999;
    if WeaponAmmo[Weapon] > AmmoShown then
    begin
      Inc(AmmoShown);
      if WeaponAmmo[Weapon] > AmmoShown then
        Inc(AmmoShown);
    end
    else if WeaponAmmo[Weapon] < AmmoShown then
    begin
      Dec(AmmoShown);
      if WeaponAmmo[Weapon] < AmmoShown then
        Dec(AmmoShown);
    end;
    DrawWord(PanelAmmo, 3, AmmoShown);
  end;
  if WeaponIconId > $F1 then
  begin
    Dec(WeaponIconId);
    if (WeaponIconRows < 26) or (WeaponIconId <= $F1) then
    begin
      LoadPortrait(Weapon);
      WeaponIconId := Weapon;
      WeaponIconRows := 26;
    end
    else
      SparkleFill(Random($3F80), Random($4E20));
  end
  else if WeaponIconRows = -1 then
  begin
    SparkleFill(Random($3F80), Random($4E20));
    WeaponIconId := $FF;
    WeaponIconRows := 30;
  end
  else if (WeaponIconId = Weapon) and (WeaponIconRows < 26) then
  begin
    LoadPortraitRows(WeaponIconRows, Weapon);
    Inc(WeaponIconRows);
    WeaponIconId := Weapon;
  end
  else if (Weapon <> WeaponIconId) and (WeaponIconId <= $F1) then
  begin
    WeaponIconRows := 0;
    WeaponIconId := Weapon;
  end;
  if FrameParity <> 0 then
    case DifficultyLevel of
      0: BarEasy;
      1: BarNormal;
    else
      BarHard;
    end;
  SetCpuWriteMode;
end;

{ Draws the whole panel at level start: clock, lives, score, ammo, world and level number, weapon icon, energy bar. }
procedure InitStatus;
var
  Unused: Integer; { keeps frame size }
begin
  Unread3B88 := 0;
  Unread3B86 := 0;
  SetLatchCopyMode;
  SelectAllPlanes;
  if TimeLeft > $257 then
    TimeLeft := $257;
  if TimeLeft < 0 then
  begin
    DrawWord(PanelMinutes, 1, 0);
    DrawWord(PanelSeconds, 2, 0);
  end
  else
  begin
    DrawWord(PanelMinutes, 1, TimeLeft div 60);
    DrawWord(PanelSeconds, 2, TimeLeft mod 60);
  end;
  ShownTime := TimeLeft;
  if LivesLeft <= 0 then
    DrawWord(PanelLives, 2, 0)
  else
    DrawWord(PanelLives, 2, LivesLeft);
  ShownLives := LivesLeft;
  DrawLong(PanelScore, 7, PlayerScore);
  ShownScore := PlayerScore;
  if Weapon = 0 then
  begin
    DrawGlyph(PanelAmmo, GlyphInfinityLeft);
    DrawGlyph(PanelAmmo + 2, GlyphInfinityRight);
    BlankDigit(PanelAmmo + 4);
    AmmoShown := 0;
  end
  else
  begin
    DrawWord(PanelAmmo, 3, WeaponAmmo[Weapon]);
    AmmoShown := WeaponAmmo[Weapon];
  end;
  DrawWord(PanelWorld, 2, WorldCount);
  DrawWord(PanelLevel, 1, LevelNo + 1);
  LoadPortraitRows(WeaponIconRows, Weapon);
  Inc(WeaponIconRows);
  EnergyShown := 0;
  case DifficultyLevel of
    0: BarEasy;
    1: BarNormal;
  else
    BarHard;
  end;
  SetCpuWriteMode;
end;

end.
