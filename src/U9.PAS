unit U9;
{ Actor and sprite helpers used by the game logic units (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

function CellFree(X, Y: Integer): Boolean;
procedure Proc9_0056;
procedure SpawnActor(Kind: Integer; PX, PY: Word; Dir: Integer);
procedure NewFx2(PX, PY: Integer; Life: Byte);
procedure NewFx1(PX, PY: Integer; P4, P5: ShortInt; P6: Byte);
procedure NewFx4(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
procedure NewFx0(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
procedure NewFx3(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
procedure UpdateFx;
procedure SpawnSpark(P1, P2, P3, P4: Integer);
procedure UpdateSparks;
function ShotAim(A, B, C: Integer; D: Byte; E: Boolean): Integer;
procedure FireShot(A, B, C: Integer; D, E: Byte);
procedure UpdateShots;

implementation

uses U4D, U6B, U6_2CB1, U6_3CD7;

{ Mask bit test of the tile map at pixel (X, Y): True when free. }
function CellFree(X, Y: Integer): Boolean; assembler;
asm
  les si, P_8DF0
  mov ax, X
  and ax, 7FFh
  shr ax, 3
  shl ax, 7
  add si, ax
  mov ax, Y
  and ax, 7FFh
  shr ax, 5
  shl ax, 1
  add si, ax
  mov bx, es:[si]
  xor bh, bh
  shl bx, 3
  mov si, W_8DFC
  add si, bx
  mov bx, Y
  and bx, 1Fh
  shr bx, 2
  add si, bx
  mov cx, X
  and cl, 7
  mov al, 1
  shl al, cl
  mov bl, [si]
  and bl, al
  mov al, 1
  je @@1
  xor al, al
@@1:
end;

{ Hero action step with a 32-entry position trail. }
procedure Proc9_0056;
var
  Y, X, I: Integer;
begin
  if (B_E202 > 0) or (I_E1DC > 0) or (W_E204 <> 0) or (B_E426 <> 0) or (B_E666 <> 0) then Exit;
  if I_E456 < 1 then
  begin
    B_E426 := 1;
    W_E1EE := 10;
    W_E1EC := 0;
    B_E1F2 := 1;
    B_E1F3 := B_E1F1;
    if B_E1F1 <> 0 then I_E46C := -4 else I_E46C := 4;
    I_E1FC := -5;
    B_E1F0 := 0;
  end;
  W_E204 := $78;
  W_E1F4 := $79;
  if I_E208 <> 0 then
  begin
    if B_E1F1 <> 0 then P6_33CF(B_E444, $14) else P6_33CF(B_E444, $3C);
    I_E208 := -1;
    X := MemW[segscr[1]: W_E1F6 shl 2 + $F000];
    Y := MemW[segscr[1]: W_E1F6 shl 2 + $F002];
    for I := 0 to $1F do
    begin
      W_E1F6 := (W_E1F6 + 1) and $1F;
      MemW[segscr[1]: W_E1F6 shl 2 + $F000] := X;
      MemW[segscr[1]: W_E1F6 shl 2 + $F002] := Y;
      Dec(X, 4);
      Dec(Y, 2);
    end;
  end
  else if W_E20C <> 0 then
    W_E20C := 0
  else if I_E456 > 0 then
    Dec(I_E456)
  else
  begin
    Dec(I_E1C8, 8);
    if B_E1F1 <> 0 then P6_33CF(B_E43D, $14) else P6_33CF(B_E43D, $3C);
  end;
end;

{ Copies actor template Kind into the first free of the 48 actor slots. }
procedure SpawnActor(Kind: Integer; PX, PY: Word; Dir: Integer);
var
  I: Integer;
begin
  if (Kind > 0) and (Kind < $7A) then
  begin
    I := -1;
    repeat
      Inc(I);
      if I > $2F then Break;
    until B_D52C[I] = 0;
    if I <= $2F then
    begin
      B_D52C[I] := 1;
      MoveBytes(A_C54C[Kind], A_D55C[I], 32);
      with A_D55C[I] do
      begin
        Idx := I;
        W_E1E2 := I;
        B7 := 0;
        B8 := Dir;
        W22 := PX;
        W24 := PY;
        W26 := W22;
        W28 := W24 + $20 - P_78DC^[B5].Unk5;
        B20 := PX shr 3;
        B21 := PY shr 5;
      end;
    end;
  end;
end;

procedure NewFx2(PX, PY: Integer; Life: Byte);
begin
  I_78D6 := 0;
  repeat
    with A_E0CC[I_78D6] do
      if B6 = 0 then
      begin
        X := PX;
        Y := PY;
        B5 := 0;
        B6 := Life;
        B8 := 2;
        B7 := 0;
        Exit;
      end;
    Inc(I_78D6);
  until I_78D6 > 7;
end;

procedure NewFx1(PX, PY: Integer; P4, P5: ShortInt; P6: Byte);
begin
  I_78D6 := 0;
  repeat
    with A_E0CC[I_78D6] do
      if B6 = 0 then
      begin
        X := PX;
        Y := PY;
        B4 := P4;
        B5 := P5;
        B6 := P6;
        B8 := 1;
        B7 := 0;
        Exit;
      end;
    Inc(I_78D6);
  until I_78D6 > 7;
end;

procedure NewFx4(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  I_78D6 := 0;
  repeat
    with A_E0CC[I_78D6] do
      if B6 = 0 then
      begin
        X := PX;
        Y := PY;
        B4 := P4;
        B5 := P5;
        B6 := P6 and $7F;
        B8 := 4;
        B7 := 0;
        Exit;
      end;
    Inc(I_78D6);
  until I_78D6 > 7;
end;

procedure NewFx0(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  I_78D6 := 0;
  repeat
    with A_E0CC[I_78D6] do
      if B6 = 0 then
      begin
        X := PX;
        Y := PY;
        B4 := P4;
        B5 := P5;
        B6 := P6 and $7F;
        B8 := 0;
        B7 := 0;
        Exit;
      end;
    Inc(I_78D6);
  until I_78D6 > 7;
end;

procedure NewFx3(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  I_78D6 := 0;
  repeat
    with A_E0CC[I_78D6] do
      if B6 = 0 then
      begin
        X := PX;
        Y := PY;
        B4 := P4;
        B5 := P5;
        B6 := P6 and $7F;
        B8 := 3;
        B7 := 0;
        Exit;
      end;
    Inc(I_78D6);
  until I_78D6 > 7;
end;

{ Moves the 8 effect slots and queues their animations or draw records. }
procedure UpdateFx;
var
  J, I: Integer; { J unused: keeps frame size }
begin
  if B_E200 <> 0 then
  begin
    for I := 0 to 7 do
      with A_E0CC[I] do
        if B6 <> 0 then
          case B8 of
            0:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5, B_E1EA);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                begin
                  QueueAnim(B6, X, Y, B7, 0, $80);
                  Inc(B7);
                  if P_78DC^[B6].Count <= B7 then B6 := 0;
                end;
              end;
            1:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                begin
                  with A_E66A[W_E21C] do
                  begin
                    SprNo := B6;
                    PosX := X;
                    PosY := Y;
                  end;
                  Inc(W_E21C);
                end;
              end;
            2:
              begin
                Dec(Y, B5);
                if B5 < 6 then Inc(B5, B_E1EA);
                if Y + $A < I_C548 then
                  B6 := 0
                else
                begin
                  QueueAnim(B6, X, Y, B7, 0, $80);
                  Inc(B7);
                end;
              end;
            3:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 4 then Inc(B5, B_E1EA);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                begin
                  QueueAnim(B6, X, Y, B7, 0, $80);
                  Inc(B7);
                end;
              end;
            4:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
          end;
  end
  else
    for I := 0 to 7 do
      with A_E0CC[I] do
        if B6 <> 0 then
          case B8 of
            0:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5, B_E1EA);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
            1:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                begin
                  with A_E66A[W_E21C] do
                  begin
                    SprNo := B6;
                    PosX := X;
                    PosY := Y;
                    Tag2 := $80;
                  end;
                  Inc(W_E21C);
                end;
              end;
            2:
              begin
                Dec(Y, B5);
                if B5 < 6 then Inc(B5, B_E1EA);
                if Y + $A < I_C548 then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
            3:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if I_C548 + $A7 < Y then
                  B6 := 0
                else
                begin
                  QueueAnim(B6, X, Y, B7, 0, $80);
                  Inc(B7);
                end;
              end;
          end;
end;

{ Burst of effects (P3 bit 7) or a claim on the 16-entry animation list. }
procedure SpawnSpark(P1, P2, P3, P4: Integer);
var
  I: Integer;
begin
  if P3 and $80 = $80 then
    for I := 0 to 5 do
      NewFx0(P1, P2, 1 - I mod 3, 3 - Random(6), P3)
  else
  begin
    I := -1;
    repeat
      Inc(I);
      if B_E154[I] = 0 then
      begin
        B_E164[I] := 0;
        B_E154[I] := (P4 and $80) + P3;
        A_E114[I] := P1;
        A_E134[I] := P2;
        Break;
      end;
    until I > 15;
  end;
end;

{ Plays the 16-entry animation list and frees finished entries. }
procedure UpdateSparks;
var
  J, I: Integer; { J unused: keeps frame size }
begin
  if B_E200 <> 0 then
    for I := 0 to 15 do
    begin
      if B_E154[I] > 0 then
      begin
        QueueAnim(B_E154[I] and $7F, A_E114[I], A_E134[I], B_E164[I], 0, B_E154[I] and $80);
        Inc(B_E164[I]);
        if P_78DC^[B_E154[I] and $7F].Count <= B_E164[I] then B_E154[I] := 0;
      end;
    end
  else
    for I := 0 to 15 do
      if (B_E154[I] > 0) and (B_E154[I] < $80) then
        QueueAnim(B_E154[I] and $7F, A_E114[I], A_E134[I], B_E164[I], 0, B_E154[I] and $80);
end;

{ Enemy fire decision for shot type D; returns -1..1, the direction towards the hero. }
function ShotAim(A, B, C: Integer; D: Byte; E: Boolean): Integer;
var
  Mul, Divr, Dx, Dy, Unused1, Dy2, Off1, Off2, Dir, Unused2, Unused3, Slot: Integer; { Dx, Dy2, Unused*: keep frame layout }
  Flag: Byte;

  procedure FindFreeShot;
  begin
    Slot := 0;
    repeat
      if A_DDAC[Slot].Kind = 0 then Exit;
      Inc(Slot);
    until Slot > 15;
    Slot := $FF;
  end;

begin
  Dy := I_E188 - B;
  Dy2 := I_E188 + $1F - B;
  Dx := I_E186 - A;
  if B > I_E188 then
  begin
    if A - I_E186 < -40 then
      C := 1
    else if A - I_E186 > 40 then
      C := -1;
    ShotAim := C;
  end
  else
  begin
    if (A_DE4C[D].B12 <> 0) or (C = 0) then Flag := 0 else Flag := $80;
    C := Flag and C;
    Mul := A_DE4C[D].S4;
    Divr := A_DE4C[D].S8;
    Off1 := Dy * Mul div Divr;
    if not E then
      if A_DE4C[D].B0 <> 0 then
        if A_DE4C[D].S4 and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off1 > I_E186) and (A + Off1 < I_E186 + 10) then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B0;
              Vx := Mul;
              Vy := Divr;
              Tag := A_DE4C[D].BC + D;
            end;
        end;
    Mul := A_DE4C[D].S5;
    Divr := A_DE4C[D].S9;
    Off2 := Dy * Mul div Divr;
    if not E then
      if A_DE4C[D].B1 <> 0 then
        if A_DE4C[D].S5 and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off2 > I_E186) and (A + Off2 < I_E186 + 10) then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B1;
              Vx := A_DE4C[D].S5;
              Vy := A_DE4C[D].S9;
              Tag := A_DE4C[D].BD + D;
            end;
        end;
    Off1 := (A + Off1 - (I_E186 + 4)) div 2;
    Off2 := (A + Off2 - (I_E186 + 4)) div 2;
    if Abs(Off1) > Abs(Off2) then Dir := -Off2 else Dir := -Off1;
    if Dir < -1 then Dir := -1 else if Dir > 1 then Dir := 1;
    ShotAim := Dir;
  end;
end;

{ Spawns the shots of shot type D at (A, B) and plays a sound. }
procedure FireShot(A, B, C: Integer; D, E: Byte);
var
  J, Slot: Integer; { J unused: keeps frame size }
  Moving, Flag, Code: Byte;

  procedure FindFreeShot;
  begin
    Slot := 0;
    repeat
      if A_DDAC[Slot].Kind = 0 then Exit;
      Inc(Slot);
    until Slot > 15;
    Slot := $FF;
  end;

begin
  Code := (E shl 5) + D;
  if (A_DE4C[D].B12 <> 0) or (C = 0) then Flag := 0 else Flag := $80;
  case A_DE4C[D].B12 of
  2..3:
  begin
    FindFreeShot;
    if Slot <> $FF then
      with A_DDAC[Slot] do
      begin
        SX := A;
        SY := B;
        case Random(4) of
          0: Kind := A_DE4C[D].B1;
          1: Kind := A_DE4C[D].B2;
          2: Kind := A_DE4C[D].B3;
        else
          Kind := A_DE4C[D].B0;
        end;
        Dec(SX, B_A09E[Kind] shr 1);
        if A_DE4C[D].B12 = 3 then Vx := 0 else Vx := C;
        Vy := -1 - Random(Abs(A_DE4C[D].S8));
        Tag := Code + $40;
        Timer := 0;
        State := 0;
      end;
  end
  else
  begin
    if A_DE4C[D].B12 = 4 then
    begin
      Flag := $80;
      Moving := 1;
    end
    else
      Moving := 0;
    C := Flag and C;
    if A_DE4C[D].B0 <> 0 then
      if (A_DE4C[D].S4 = 0) or (A_DE4C[D].S4 and Flag = C) then
        if A_DE4C[D].BC = 4 then
          SpawnActor(A_DE4C[D].B0, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B0;
              Dec(SY, B_A1C4[Kind] shr 1);
              Vx := A_DE4C[D].S4;
              if Vx < 0 then Dec(SX, B_A09E[Kind]);
              Tag := A_DE4C[D].BC + Code;
              Vy := A_DE4C[D].S8;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, I_E46C div 4);
            end;
        end;
    if A_DE4C[D].B1 <> 0 then
      if (A_DE4C[D].S5 = 0) or (A_DE4C[D].S5 and Flag = C) then
        if A_DE4C[D].BD = 4 then
          SpawnActor(A_DE4C[D].B1, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B1;
              Dec(SY, B_A1C4[Kind] shr 1);
              Vx := A_DE4C[D].S5;
              if Vx < 0 then Dec(SX, B_A09E[Kind]);
              Vy := A_DE4C[D].S9;
              Tag := A_DE4C[D].BD + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, I_E46C div 4);
            end;
        end;
    if A_DE4C[D].B2 <> 0 then
      if (A_DE4C[D].S6 = 0) or (A_DE4C[D].S6 and Flag = C) then
        if A_DE4C[D].BE = 4 then
          SpawnActor(A_DE4C[D].B2, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B2;
              Dec(SY, B_A1C4[Kind] shr 1);
              Vx := A_DE4C[D].S6;
              if Vx < 0 then Dec(SX, B_A09E[Kind]);
              Vy := A_DE4C[D].SA;
              Tag := A_DE4C[D].BE + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, I_E46C div 4);
            end;
        end;
    if A_DE4C[D].B3 <> 0 then
      if (A_DE4C[D].S7 = 0) or (A_DE4C[D].S7 and Flag = C) then
        if A_DE4C[D].BF = 4 then
          SpawnActor(A_DE4C[D].B3, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with A_DDAC[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := A_DE4C[D].B3;
              Dec(SY, B_A1C4[Kind] shr 1);
              Vx := A_DE4C[D].S7;
              if Vx < 0 then Dec(SX, B_A09E[Kind]);
              Vy := A_DE4C[D].SB;
              Tag := A_DE4C[D].BF + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, I_E46C div 4);
            end;
        end;
    if C >= 0 then
      P6_33CF(A_DE4C[D].B13, $14)
    else
      P6_33CF(A_DE4C[D].B13, $14);
  end;
  end;
end;

{ Per-frame update of the 16 shots: countdown table, collisions with the hero and the actors, bounces. }
procedure UpdateShots;
var
  U1, J, I, U2, X, Y: Integer; { U1, U2 unused: keep frame layout }
  Hit: Boolean;
  V: Word;
  Left, Right, Top, Bottom: Boolean;
  Saved: Byte;
begin
  asm
    mov di, offset B_DD3C
    xor ch, ch
    cld
    mov dx, 30h
  @1:
    mov cl, [di]
    and cl, cl
    je @2
    dec cl
    mov [di], cl
  @2:
    inc di
    dec dx
    jne @1
  end;
  for I := 0 to 15 do
    with A_DDAC[I] do
      if Kind > 0 then
      begin
        with A_E66A[W_E21C] do
        begin
          SprNo := Kind;
          PosX := SX;
          PosY := SY;
        end;
        Inc(W_E21C);
        V := 0;
        if Tag and $C0 > $40 then
        begin
          if Timer <= 0 then
          begin
            V := P_78DC^[A_DE4C[Tag and $1F].B10].Frames[0];
            if V > 0 then
              if AnimHitsRectA(B_E253, I_E186, I_E188, W_C536, V, SX, SY) then Proc9_0056;
            SpawnSpark(SX + B_A09E[Kind] shr 1, SY + B_A1C4[Kind] shr 1, A_DE4C[Tag and $1F].B10, 0);
            P6_33CF(A_DE4C[Tag and $1F].B11, SX - W_C546);
          end
          else
          begin
            if W_E18A and 3 = 0 then
            begin
              Dec(Timer);
              if (Vy > 0) and (Vy < 7) and (Tag and $40 = $40) then Inc(Vy);
            end;
            if not CellFree(SX + B_A09E[Kind] shr 1, SY + B_A1C4[Kind] shr 1) then Vy := 0;
            if Vy > 3 then
              if not CellFree(SX + B_A09E[Kind] shr 1, SY + 4 + B_A1C4[Kind] shr 1) then
              begin
                Vy := 0;
                Inc(SY, 4);
              end;
            Inc(SY, Vy);
            Continue;
          end;
        end;
        if Tag and $20 = $20 then
        begin
          J := 0;
          if (SY + $20 < I_C548) or (I_C548 + $A7 < SY) or (SX + 0 < W_C546) { literal 0 kept }
            or (SX > W_C546 + $50 - B_A09E[Kind]) then
            Kind := 0;
          repeat
            if (B_D52C[J] <> 0) and (A_D55C[J].B9 > 0) then
              with A_D55C[J] do
              begin
                if V > 0 then
                begin
                  if B8 < 0 then
                    Hit := AnimHitsRectB(B5, W26, W28, B7, V, SX, SY)
                  else
                    Hit := AnimHitsRectB(B6, W26, W28, B7, V, SX, SY);
                end
                else if B8 < 0 then
                  Hit := AnimHitsRectB(B5, W26, W28, B7, Kind, SX, SY)
                else
                  Hit := AnimHitsRectB(B6, W26, W28, B7, Kind, SX, SY);
                if Hit then
                begin
                  B_DD3C[J] := 4;
                  if V = 0 then Kind := 0;
                  Dec(B9);
                  if BA = 8 then
                  begin
                    if B_E198 <> 0 then B_E198 := 0 else W_E190 := $7E;
                  end
                  else if B9 = 0 then
                  begin
                    if (B4 = 7) and (B17 > 0) then
                    begin
                      if Vx > 0 then
                        NewFx0(W26, W28, 1, 0, B19)
                      else
                        NewFx0(W26, W28, -1, 0, B19);
                      Dec(B17);
                      B_D52C[J] := 1;
                      B9 := A_C54C[Idx][9];
                    end
                    else
                    begin
                      if (BA = 0) or (B4 = $15) or (BA = 6) then
                      begin
                        if (B8 < 0) and (B1C <> 0) then
                          SpawnSpark(W26, W28, B1C, 0)
                        else if (B8 >= 0) and (B1D <> 0) then
                          SpawnSpark(W26, W28, B1D, 0)
                        else
                          SpawnSpark(B_A09E[Kind] + SX, SY, A_DE4C[B4 and $1F].B10, 0);
                        if B4 <> $15 then Inc(W_E178);
                        Inc(L_E18C, BB);
                        B_D52C[J] := 0;
                      end
                      else
                        SpawnSpark(B_A09E[Kind] + SX, SY, A_DE4C[B4 and $1F].B10, 0);
                      P6_33CF(B15, SX - W_C546);
                      B9 := -99;
                      B7 := 0;
                      B12 := 0;
                      P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                      if B4 = $15 then
                      begin
                        B_8E00[B1B] := 0;
                        P_78D8^[B20, B21] := B16 + (P_78D8^[B20, B21] and $FF00);
                        A_89E6[B1A] := A_8E10[B1B];
                        with A_E66A[W_E21C] do
                        begin
                          SprNo := B16;
                          PosX := W22;
                          PosY := W24;
                          Tag1 := $FC;
                        end;
                        Inc(W_E21C);
                      end
                      else if (B4 = $18) and (B1B = 1) then
                      begin
                        B1B := 0;
                        B_D52C[J] := 1;
                        B9 := 1;
                      end;
                    end;
                  end
                  else
                  begin
                    if (B4 = $15) and (B17 <> 0) then
                    begin
                      A_89E6[B1B + $F0] := A_89E6[B17];
                      Move(A_80E6[B17], A_80E6[B1B + $F0], 8);
                      with A_E66A[W_E21C] do
                      begin
                        SprNo := B17;
                        PosX := W22;
                        PosY := W24;
                        Tag1 := $FC;
                      end;
                      Inc(W_E21C);
                    end
                    else
                    begin
                      SpawnSpark(B_A09E[Kind] + SX, SY, A_DE4C[B4 and $1F].B10, 0);
                      P6_33CF(A_DE4C[B4 and $1F].B11, SX - W_C546);
                    end;
                  end;
                  J := $2F;
                  Break;
                end;
              end;
            Inc(J);
          until (Kind = 0) or (J > $2F);
          if State > 0 then
          begin
            Right := CellFree(SX + B_A09E[Kind], SY);
            Left := CellFree(SX, SY);
            Top := CellFree(SX + B_A09E[Kind] shr 1, SY);
            Bottom := CellFree(SX + B_A09E[Kind] shr 1, SY + B_A1C4[Kind]);
            Saved := State;
            if (Vy < 0) and not Top then
            begin
              Inc(State);
              Vy := -Vy;
            end
            else if (Vy > 0) and not Bottom then
            begin
              Inc(State);
              Vy := -Vy;
            end;
            if (Vx < 0) and not Left then
            begin
              Inc(State);
              Vx := -Vx;
            end
            else if (Vx > 0) and not Right then
            begin
              Inc(State);
              Vx := -Vx;
            end;
            if Saved <> State then P6_33CF(A_DE4C[Tag and $1F].B11, SX - W_C546);
            if State > $10 then
            begin
              if Vx > 0 then X := SX + B_A09E[Kind] else X := SX;
              if Vy > 0 then Y := SY + B_A1C4[Kind] else Y := SY;
              SpawnSpark(X, Y, A_DE4C[Tag and $1F].B10, 0);
              Kind := 0;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end
          else
          begin
            if Kind <> 0 then
            begin
              if Vx > 0 then X := SX - 1 + B_A09E[Kind] else X := SX + 1;
              if Vy > 0 then Y := SY - 1 + B_A1C4[Kind] else Y := SY + 1;
              if not CellFree(X, Y) then
              begin
                if V = 0 then
                begin
                  SpawnSpark(X, Y, A_DE4C[Tag and $1F].B10, 0);
                  P6_33CF(A_DE4C[Tag and $1F].B11, X - W_C546);
                  Kind := 0;
                end
                else
                  Vy := 0;
              end;
            end;
            if V = 0 then
              Inc(SX, Vx + I_E1BA div 4)
            else if Timer <= 0 then
              Kind := 0;
            Inc(SY, Vy);
          end;
        end
        else
        begin
          if W_E212 <> 2 then
          begin
            if (SY < 0) or (SY + $3C < I_C548) or (I_C548 + $A7 + $3C < SY) or (SX + $14 < W_C546)
              or (SX > W_C546 + $63) then
              Kind := 0;
            if Kind > 0 then
            begin
              if AnimHitsRectA(B_E253, I_E186, I_E188, W_C536, Kind, SX, SY) then
              begin
                Proc9_0056;
                SpawnSpark(B_A09E[Kind] shr 1 + SX, B_A1C4[Kind] shr 1 + SY, A_DE4C[Tag and $1F].B10, 0);
                P6_3364(A_DE4C[Tag and $1F].B11);
                Kind := 0;
              end
              else
              begin
                if Vx > 0 then X := SX + B_A09E[Kind] else X := SX;
                if Vy > 0 then Y := SY + B_A1C4[Kind] else Y := SY;
                if not CellFree(X, Y) then
                begin
                  SpawnSpark(X, Y, A_DE4C[Tag and $1F].B10, 0);
                  P6_33CF(A_DE4C[Tag and $1F].B11, X - W_C546);
                  Kind := 0;
                end;
              end;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end;
        end;
        if B_E200 <> 0 then
          if Tag and $40 = $40 then Inc(Vy);
      end;
end;

end.
