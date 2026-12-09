unit U4C;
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
  C_076A: Word = 213;
  C_076C: Word = 213;

var
  W_3B86: Word;
  W_3B88: Word;
  W_3B8A: Word;

implementation

uses Crt, U1C, U6B, U6_2CB1, U6_3CD7;

{ Copies one 2x7 byte digit glyph from video memory to Dst (write mode 1, latches). }
procedure DrawGlyph(Dst, Digit: Word); assembler;
asm
  mov dx, ds
  mov si, Digit
  shl si, 4
  add si, 0FF3Fh
  mov di, Dst
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  movsb
  movsb
  add di, 52h
  mov ds, dx
end;

{ Draws Value right-aligned in Width digit glyphs (2 video bytes = 8 pixels apart) at video offset Pos. Digits come from the
  glyph strip at the end of video memory; a space is drawn like a 0, so counters show leading zeros. }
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

{ Latches one video byte and copies it into 7 rows (write mode 1). }
procedure BlankIcon(Dst: Word); assembler;
asm
  mov ax, SegA000
  mov es, ax
  mov di, Dst
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  xor ax, ax
  mov al, es:[51h]
  mov es:[di], ax
  mov es:[di+54h], ax
  mov es:[di+0A8h], ax
  mov es:[di+0FCh], ax
  mov es:[di+150h], ax
  mov es:[di+1A4h], ax
  mov es:[di+1F8h], ax
end;

{ Energy bar for the three difficulties (BarEasy, BarNormal, BarHard): not proportional but one step per 8 energy units
  (MaxEnergy $20, $18, $10), the target length in pixels (max 63) and colour taken from PlayerEnergy; EnergyShown
  follows it by one pixel per call. Below 8 the short bar blinks colour with GameTick; energy < 0 draws nothing. The bar
  is drawn into a 16-byte strip and copied into 6 rows. Easy lengths 63/50/37/20/10, Normal 63/47/31/15, Hard 63/42/21. }
procedure BarEasy; assembler;
var
  Spare, Color, Level: Integer; { Spare keeps frame size }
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
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov di, 695h
  mov dx, 3C4h
  mov ax, 0F02h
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
  mov dx, 3CEh
  mov ax, 4105h
  out dx, ax
  mov cx, 10h
  mov si, 695h
  mov di, 6E9h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 73Dh
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 791h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 7E5h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 839h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 88Dh
  rep movsb
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
@done:
end;

procedure BarNormal; assembler;
var
  Spare, Color, Level: Integer; { Spare keeps frame size }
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
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov di, 695h
  mov dx, 3C4h
  mov ax, 0F02h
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
  mov dx, 3CEh
  mov ax, 4105h
  out dx, ax
  mov cx, 10h
  mov si, 695h
  mov di, 6E9h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 73Dh
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 791h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 7E5h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 839h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 88Dh
  rep movsb
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
@done:
end;

procedure BarHard; assembler;
var
  Spare, Color, Level: Integer; { Spare keeps frame size }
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
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov di, 695h
  mov dx, 3C4h
  mov ax, 0F02h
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
  mov dx, 3CEh
  mov ax, 4105h
  out dx, ax
  mov cx, 10h
  mov si, 695h
  mov di, 6E9h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 73Dh
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 791h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 7E5h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 839h
  rep movsb
  mov cx, 10h
  sub si, cx
  mov di, 88Dh
  rep movsb
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
@done:
end;

{ Writes two arithmetic sequences of words into 26 rows of video memory (planes 0-1, then 2-3) with XOR
  function: the sparkle effect. }
procedure SparkleFill(SeedA, SeedB: Word); assembler;
var
  Spare: Word; { keeps frame size }
asm
  push ds
  mov ds, SegA000
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov ax, 1803h
  out dx, ax
  mov ax, 3F00h
  out dx, ax
  mov ax, 0F08h
  out dx, ax
  mov di, 13Ah
  mov cx, 1Ah
  mov dx, 3C5h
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
  add di, 54h
  rol si, 1
  dec cx
  jne @a
  mov al, 0Ch
  out dx, al
  mov di, 13Ah
  mov cx, 1Ah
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
  add di, 54h
  rol si, 1
  dec cx
  jne @b
  mov dx, 3CEh
  mov ax, 3
  out dx, ax
  mov ax, 4005h
  out dx, ax
  mov ax, 0FF08h
  out dx, ax
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  pop ds
end;

{ Copies a 64x26 portrait from the image bank at PortraitBank into video memory, plane by plane. }
procedure LoadPortrait(Face: Word); assembler;
var
  Spare: Word;
asm
  push ds
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov ax, SegA000
  mov es, ax
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov ax, Face
  shl ax, 0Bh
  lds si, PortraitBank
  add si, ax
  mov Spare, si
  mov bx, 13Ah
  mov cx, 1Ah
  mov dx, 3C5h
@row:
  mov si, Spare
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
  add bx, 54h
  add Spare, 40h
  dec cx
  jne @row
  pop ds
  mov ax, Face
  mov WeaponIconId, al
end;

{ Copies the portrait rows scrolled in so far: the old rows are moved down by one row, the new row comes from the image. }
procedure LoadPortraitRows(Rows: Integer; Face: Word); assembler;
var
  Spare: Word; { keeps frame size }
asm
  push ds
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov ax, SegA000
  mov es, ax
  cmp Rows, 0
  je @new
  mov ds, ax
  mov dx, 3CEh
  mov ax, 5905h
  out dx, ax
  mov di, 13Ah
  mov ax, Rows
  mov cx, 54h
  mul cx
  add di, ax
  mov si, di
  sub si, 54h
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
  sub di, 64h
  sub si, 64h
  dec cx
  jne @mv
  pop ds
  push ds
@new:
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  mov ax, Face
  shl ax, 0Bh
  mov cx, 19h
  sub cx, Rows
  shl cx, 6
  add ax, cx
  lds si, PortraitBank
  add si, ax
  mov dx, 3C5h
  mov al, 1
  out dx, al
  mov di, 13Ah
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
  mov di, 13Ah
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
  mov di, 13Ah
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
  mov di, 13Ah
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

{ Per-frame panel refresh (called once per frame by PlayLevel): seconds tenths digit (SubSecond div 7) and, when TimeLeft
  changed, m:ss (TimeLeft is clamped to $257 = 9:59), skipped in the end-of-level camera and while respawning; lives; the
  score counts down by 10 per frame and up by 50 (1 when close) on every second frame; ammo counts by 2 per frame
  (the blaster shows two infinity glyphs); the weapon icon sparkles away and back when the weapon changes
  (WeaponIconRows/WeaponIconId drive it); the energy bar every second frame. }
procedure UpdateStatus;
var
  J1, J2, J3, J4: Integer; { keeps frame size }
begin
  SetLatchCopyMode;
  SelectAllPlanes;
  if (CamMode = 0) and (RespawnTimer = 0) then
  begin
    if TimeLeft > 0 then
      DrawWord($21B, 1, SubSecond div 7);
    if ShownTime <> TimeLeft then
    begin
      if TimeLeft > $257 then
        TimeLeft := $257;
      if TimeLeft < 0 then
      begin
        DrawWord($213, 1, 0);
        DrawWord($216, 2, 0);
      end
      else
      begin
        DrawWord($213, 1, TimeLeft div 60);
        DrawWord($216, 2, TimeLeft mod 60);
      end;
      ShownTime := TimeLeft;
    end;
  end;
  if ShownLives <> LivesLeft then
  begin
    if LivesLeft <= 0 then
      DrawWord($6AB, 2, 0)
    else
      DrawWord($6AB, 2, LivesLeft);
    ShownLives := LivesLeft;
  end;
  if ShownScore > PlayerScore then
  begin
    if ShownScore + 10 > PlayerScore then
      Dec(ShownScore, 10)
    else
      Dec(ShownScore);
    DrawLong($1FD, 7, ShownScore);
  end
  else if FrameParity <> 0 then
    if ShownScore < PlayerScore then
    begin
      if ShownScore + 50 < PlayerScore then
        Inc(ShownScore, 50)
      else
        Inc(ShownScore);
      DrawLong($1FD, 7, ShownScore);
      if SpeakerOnly then
        if SpeakerSfxOn > 0 then
          Sound(100);
    end;
  if Weapon = 0 then
  begin
    DrawGlyph($6C8, 10);
    DrawGlyph($6CA, 11);
    BlankIcon($6CC);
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
    DrawWord($6C8, 3, AmmoShown);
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
  J1: Integer; { keeps frame size }
begin
  W_3B88 := 0;
  W_3B86 := 0;
  SetLatchCopyMode;
  SelectAllPlanes;
  if TimeLeft > $257 then
    TimeLeft := $257;
  if TimeLeft < 0 then
  begin
    DrawWord($213, 1, 0);
    DrawWord($216, 2, 0);
  end
  else
  begin
    DrawWord($213, 1, TimeLeft div 60);
    DrawWord($216, 2, TimeLeft mod 60);
  end;
  ShownTime := TimeLeft;
  if LivesLeft <= 0 then
    DrawWord($6AB, 2, 0)
  else
    DrawWord($6AB, 2, LivesLeft);
  ShownLives := LivesLeft;
  DrawLong($1FD, 7, PlayerScore);
  ShownScore := PlayerScore;
  if Weapon = 0 then
  begin
    DrawGlyph($6C8, 10);
    DrawGlyph($6CA, 11);
    BlankIcon($6CC);
    AmmoShown := 0;
  end
  else
  begin
    DrawWord($6C8, 3, WeaponAmmo[Weapon]);
    AmmoShown := WeaponAmmo[Weapon];
  end;
  DrawWord($6BA, 2, WorldCount);
  DrawWord($6BF, 1, LevelNo + 1);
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
