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
  C_0768: Word = 213;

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

procedure BarEasy; assembler;
var
  Spare, Color, Level: Integer; { Spare keeps frame size }
asm
  mov cx, I_E1C8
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
  mov cx, W_E18A
  and cx, 0Fh
  add cx, 20h
  mov si, 0Ah
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, I_E1C4
  cmp ax, si
  jle @up
  dec I_E1C4
  mov si, I_E1C4
  jmp @draw
@up:
  jl @inc
  cmp si, 0Ah
  je @draw
  jmp @done
@inc:
  inc I_E1C4
  mov si, I_E1C4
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
  mov cx, I_E1C8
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
  mov cx, W_E18A
  and cx, 0Fh
  add cx, 20h
  mov si, 0Fh
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, I_E1C4
  cmp ax, si
  jle @up
  dec I_E1C4
  mov si, I_E1C4
  jmp @draw
@up:
  jl @inc
  cmp si, 0Fh
  je @draw
  jmp @done
@inc:
  inc I_E1C4
  mov si, I_E1C4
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
  mov cx, I_E1C8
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
  mov cx, W_E18A
  and cx, 0Fh
  add cx, 20h
  mov si, 15h
  jmp @go
@neg:
  xor si, si
  mov cx, 0
@go:
  mov Color, cx
  mov ax, I_E1C4
  cmp ax, si
  jle @up
  dec I_E1C4
  mov si, I_E1C4
  jmp @draw
@up:
  jl @inc
  cmp si, 15h
  je @draw
  jmp @done
@inc:
  inc I_E1C4
  mov si, I_E1C4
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

{ Copies a 64x26 portrait from the image bank at P_8DF8 into video memory, plane by plane. }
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
  lds si, P_8DF8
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
  mov B_E450, al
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
  lds si, P_8DF8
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

procedure UpdateStatus;
var
  J1, J2, J3, J4: Integer; { keeps frame size }
begin
  SetWriteMode0;
  SelectAllPlanes;
  if (W_E212 = 0) and (W_E1DC = 0) then
  begin
    if I_3E4A > 0 then
      DrawWord($21B, 1, I_3E48 div 7);
    if W_E460 <> I_3E4A then
    begin
      if I_3E4A > $257 then
        I_3E4A := $257;
      if I_3E4A < 0 then
      begin
        DrawWord($213, 1, 0);
        DrawWord($216, 2, 0);
      end
      else
      begin
        DrawWord($213, 1, I_3E4A div 60);
        DrawWord($216, 2, I_3E4A mod 60);
      end;
      W_E460 := I_3E4A;
    end;
  end;
  if W_E45A <> I_E1C6 then
  begin
    if I_E1C6 <= 0 then
      DrawWord($6AB, 2, 0)
    else
      DrawWord($6AB, 2, I_E1C6);
    W_E45A := I_E1C6;
  end;
  if L_E45C > L_E18C then
  begin
    if L_E45C + 10 > L_E18C then
      Dec(L_E45C, 10)
    else
      Dec(L_E45C);
    DrawLong($1FD, 7, L_E45C);
  end
  else if B_E200 <> 0 then
    if L_E45C < L_E18C then
    begin
      if L_E45C + 50 < L_E18C then
        Inc(L_E45C, 50)
      else
        Inc(L_E45C);
      DrawLong($1FD, 7, L_E45C);
      if B_0A52 then
        if W_789A > 0 then
          Sound(100);
    end;
  if B_E42C = 0 then
  begin
    DrawGlyph($6C8, 10);
    DrawGlyph($6CA, 11);
    BlankIcon($6CC);
    C_0768 := 0;
  end
  else if A_E234[B_E42C] <> C_0768 then
  begin
    if A_E234[B_E42C] > 999 then
      A_E234[B_E42C] := 999;
    if A_E234[B_E42C] > C_0768 then
    begin
      Inc(C_0768);
      if A_E234[B_E42C] > C_0768 then
        Inc(C_0768);
    end
    else if A_E234[B_E42C] < C_0768 then
    begin
      Dec(C_0768);
      if A_E234[B_E42C] < C_0768 then
        Dec(C_0768);
    end;
    DrawWord($6C8, 3, C_0768);
  end;
  if B_E450 > $F1 then
  begin
    Dec(B_E450);
    if (I_E452 < 26) or (B_E450 <= $F1) then
    begin
      LoadPortrait(B_E42C);
      B_E450 := B_E42C;
      I_E452 := 26;
    end
    else
      SparkleFill(Random($3F80), Random($4E20));
  end
  else if I_E452 = -1 then
  begin
    SparkleFill(Random($3F80), Random($4E20));
    B_E450 := $FF;
    I_E452 := 30;
  end
  else if (B_E450 = B_E42C) and (I_E452 < 26) then
  begin
    LoadPortraitRows(I_E452, B_E42C);
    Inc(I_E452);
    B_E450 := B_E42C;
  end
  else if (B_E42C <> B_E450) and (B_E450 <= $F1) then
  begin
    I_E452 := 0;
    B_E450 := B_E42C;
  end;
  if B_E200 <> 0 then
    case Byte(W_E41C) of
      0: BarEasy;
      1: BarNormal;
    else
      BarHard;
    end;
  SetWriteMode1;
end;

procedure InitStatus;
var
  J1: Integer; { keeps frame size }
begin
  W_3B88 := 0;
  W_3B86 := 0;
  SetWriteMode0;
  SelectAllPlanes;
  if I_3E4A > $257 then
    I_3E4A := $257;
  if I_3E4A < 0 then
  begin
    DrawWord($213, 1, 0);
    DrawWord($216, 2, 0);
  end
  else
  begin
    DrawWord($213, 1, I_3E4A div 60);
    DrawWord($216, 2, I_3E4A mod 60);
  end;
  W_E460 := I_3E4A;
  if I_E1C6 <= 0 then
    DrawWord($6AB, 2, 0)
  else
    DrawWord($6AB, 2, I_E1C6);
  W_E45A := I_E1C6;
  DrawLong($1FD, 7, L_E18C);
  L_E45C := L_E18C;
  if B_E42C = 0 then
  begin
    DrawGlyph($6C8, 10);
    DrawGlyph($6CA, 11);
    BlankIcon($6CC);
    C_0768 := 0;
  end
  else
  begin
    DrawWord($6C8, 3, A_E234[B_E42C]);
    C_0768 := A_E234[B_E42C];
  end;
  DrawWord($6BA, 2, W_E1DA);
  DrawWord($6BF, 1, W_E1D6 + 1);
  LoadPortraitRows(I_E452, B_E42C);
  Inc(I_E452);
  I_E1C4 := 0;
  case Byte(W_E41C) of
    0: BarEasy;
    1: BarNormal;
  else
    BarHard;
  end;
  SetWriteMode1;
end;

end.
