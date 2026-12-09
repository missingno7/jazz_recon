unit U9;
{ Actor and sprite helpers used by the game logic units (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

function CellFree(X, Y: Integer): Boolean;
procedure Proc9_0056;
procedure SpawnActor(Kind: Integer; PX, PY: Word; Dir: Integer);
procedure NewFx2(PX, PY, Life: Integer);
procedure NewFx1(PX, PY, P4: Integer; P5: ShortInt; P6: Integer);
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
  les si, TileMapRaw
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
  mov si, BlockMaskOfs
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
  if (DeathTimer > 0) or (I_E1DC > 0) or (InvincibleTime <> 0) or (HeroHurt <> 0) or (LevelEndTimer <> 0) then Exit;
  if I_E456 < 1 then
  begin
    HeroHurt := 1;
    W_E1EE := 10;
    IdleTimer := 0;
    B_E1F2 := 1;
    HitFacing := FacingRight;
    if FacingRight <> 0 then HeroSpeedX := -4 else HeroSpeedX := 4;
    PlayerVy := -5;
    B_E1F0 := 0;
  end;
  InvincibleTime := $78;
  HurtTimer := $79;
  if OrbitShield <> 0 then
  begin
    if FacingRight <> 0 then PlaySfxPan(SfxShieldBreak, $14) else PlaySfxPan(SfxShieldBreak, $3C);
    OrbitShield := -1;
    X := MemW[segscr[1]: TrailPos shl 2 + $F000];
    Y := MemW[segscr[1]: TrailPos shl 2 + $F002];
    for I := 0 to $1F do
    begin
      TrailPos := (TrailPos + 1) and $1F;
      MemW[segscr[1]: TrailPos shl 2 + $F000] := X;
      MemW[segscr[1]: TrailPos shl 2 + $F002] := Y;
      Dec(X, 4);
      Dec(Y, 2);
    end;
  end
  else if ShieldOneHit <> 0 then
    ShieldOneHit := 0
  else if I_E456 > 0 then
    Dec(I_E456)
  else
  begin
    Dec(PlayerEnergy, 8);
    if FacingRight <> 0 then PlaySfxPan(SfxHurt, $14) else PlaySfxPan(SfxHurt, $3C);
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
    until ActorUsed[I] = 0;
    if I <= $2F then
    begin
      ActorUsed[I] := 1;
      MoveBytes(EventDefs[Kind], ActorTab[I], 32);
      with ActorTab[I] do
      begin
        Idx := I;
        PlatformActor := I;
        B7 := 0;
        B8 := Dir;
        W22 := PX;
        W24 := PY;
        W26 := W22;
        W28 := W24 + $20 - AnimDefs^[B5].Unk5;
        B20 := PX shr 3;
        B21 := PY shr 5;
      end;
    end;
  end;
end;

procedure NewFx2(PX, PY, Life: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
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
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

procedure NewFx1(PX, PY, P4: Integer; P5: ShortInt; P6: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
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
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

procedure NewFx4(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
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
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

procedure NewFx0(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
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
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

procedure NewFx3(PX, PY: Integer; P4, P5: ShortInt; P6: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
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
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Moves the 8 effect slots and queues their animations or draw records. }
procedure UpdateFx;
var
  J, I: Integer; { J unused: keeps frame size }
begin
  if FrameParity <> 0 then
  begin
    for I := 0 to 7 do
      with FxSlots[I] do
        if B6 <> 0 then
          case B8 of
            0:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5, GravityTick);
                if ScrollY + $A7 < Y then
                  B6 := 0
                else
                begin
                  QueueAnim(B6, X, Y, B7, 0, $80);
                  Inc(B7);
                  if AnimDefs^[B6].Count <= B7 then B6 := 0;
                end;
              end;
            1:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5);
                if ScrollY + $A7 < Y then
                  B6 := 0
                else
                begin
                  with DrawQueue[DrawQueueLen] do
                  begin
                    SprNo := B6;
                    PosX := X;
                    PosY := Y;
                  end;
                  Inc(DrawQueueLen);
                end;
              end;
            2:
              begin
                Dec(Y, B5);
                if B5 < 6 then Inc(B5, GravityTick);
                if Y + $A < ScrollY then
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
                if B5 < 4 then Inc(B5, GravityTick);
                if ScrollY + $A7 < Y then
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
                if ScrollY + $A7 < Y then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
          end;
  end
  else
    for I := 0 to 7 do
      with FxSlots[I] do
        if B6 <> 0 then
          case B8 of
            0:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5, GravityTick);
                if ScrollY + $A7 < Y then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
            1:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if B5 < 6 then Inc(B5);
                if ScrollY + $A7 < Y then
                  B6 := 0
                else
                begin
                  with DrawQueue[DrawQueueLen] do
                  begin
                    SprNo := B6;
                    PosX := X;
                    PosY := Y;
                    Tag2 := $80;
                  end;
                  Inc(DrawQueueLen);
                end;
              end;
            2:
              begin
                Dec(Y, B5);
                if B5 < 6 then Inc(B5, GravityTick);
                if Y + $A < ScrollY then
                  B6 := 0
                else
                  QueueAnim(B6, X, Y, B7, 0, $80);
              end;
            3:
              begin
                Inc(X, B4);
                Inc(Y, B5);
                if ScrollY + $A7 < Y then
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
      if SparkAnim[I] = 0 then
      begin
        SparkFrame[I] := 0;
        SparkAnim[I] := (P4 and $80) + P3;
        SparkX[I] := P1;
        SparkY[I] := P2;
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
  if FrameParity <> 0 then
    for I := 0 to 15 do
    begin
      if SparkAnim[I] > 0 then
      begin
        QueueAnim(SparkAnim[I] and $7F, SparkX[I], SparkY[I], SparkFrame[I], 0, SparkAnim[I] and $80);
        Inc(SparkFrame[I]);
        if AnimDefs^[SparkAnim[I] and $7F].Count <= SparkFrame[I] then SparkAnim[I] := 0;
      end;
    end
  else
    for I := 0 to 15 do
      if (SparkAnim[I] > 0) and (SparkAnim[I] < $80) then
        QueueAnim(SparkAnim[I] and $7F, SparkX[I], SparkY[I], SparkFrame[I], 0, SparkAnim[I] and $80);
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
      if ShotTab[Slot].Kind = 0 then Exit;
      Inc(Slot);
    until Slot > 15;
    Slot := $FF;
  end;

begin
  Dy := PlayerY - B;
  Dy2 := PlayerY + $1F - B;
  Dx := PlayerCol - A;
  if B > PlayerY then
  begin
    if A - PlayerCol < -40 then
      C := 1
    else if A - PlayerCol > 40 then
      C := -1;
    ShotAim := C;
  end
  else
  begin
    if (ShotTypes[D].B12 <> 0) or (C = 0) then Flag := 0 else Flag := $80;
    C := Flag and C;
    Mul := ShotTypes[D].S4;
    Divr := ShotTypes[D].S8;
    Off1 := Dy * Mul div Divr;
    if not E then
      if ShotTypes[D].B0 <> 0 then
        if ShotTypes[D].S4 and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off1 > PlayerCol) and (A + Off1 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B0;
              Vx := Mul;
              Vy := Divr;
              Tag := ShotTypes[D].BC + D;
            end;
        end;
    Mul := ShotTypes[D].S5;
    Divr := ShotTypes[D].S9;
    Off2 := Dy * Mul div Divr;
    if not E then
      if ShotTypes[D].B1 <> 0 then
        if ShotTypes[D].S5 and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off2 > PlayerCol) and (A + Off2 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B1;
              Vx := ShotTypes[D].S5;
              Vy := ShotTypes[D].S9;
              Tag := ShotTypes[D].BD + D;
            end;
        end;
    Off1 := (A + Off1 - (PlayerCol + 4)) div 2;
    Off2 := (A + Off2 - (PlayerCol + 4)) div 2;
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
      if ShotTab[Slot].Kind = 0 then Exit;
      Inc(Slot);
    until Slot > 15;
    Slot := $FF;
  end;

begin
  Code := (E shl 5) + D;
  if (ShotTypes[D].B12 <> 0) or (C = 0) then Flag := 0 else Flag := $80;
  case ShotTypes[D].B12 of
  2..3:
  begin
    FindFreeShot;
    if Slot <> $FF then
      with ShotTab[Slot] do
      begin
        SX := A;
        SY := B;
        case Random(4) of
          0: Kind := ShotTypes[D].B1;
          1: Kind := ShotTypes[D].B2;
          2: Kind := ShotTypes[D].B3;
        else
          Kind := ShotTypes[D].B0;
        end;
        Dec(SX, FrameWidth[Kind] shr 1);
        if ShotTypes[D].B12 = 3 then Vx := 0 else Vx := C;
        Vy := -1 - Random(Abs(ShotTypes[D].S8));
        Tag := Code + $40;
        Timer := 0;
        State := 0;
      end;
  end
  else
  begin
    if ShotTypes[D].B12 = 4 then
    begin
      Flag := $80;
      Moving := 1;
    end
    else
      Moving := 0;
    C := Flag and C;
    if ShotTypes[D].B0 <> 0 then
      if (ShotTypes[D].S4 = 0) or (ShotTypes[D].S4 and Flag = C) then
        if ShotTypes[D].BC = 4 then
          SpawnActor(ShotTypes[D].B0, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B0;
              Dec(SY, FrameHeight[Kind] shr 1);
              Vx := ShotTypes[D].S4;
              if Vx < 0 then Dec(SX, FrameWidth[Kind]);
              Tag := ShotTypes[D].BC + Code;
              Vy := ShotTypes[D].S8;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].B1 <> 0 then
      if (ShotTypes[D].S5 = 0) or (ShotTypes[D].S5 and Flag = C) then
        if ShotTypes[D].BD = 4 then
          SpawnActor(ShotTypes[D].B1, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B1;
              Dec(SY, FrameHeight[Kind] shr 1);
              Vx := ShotTypes[D].S5;
              if Vx < 0 then Dec(SX, FrameWidth[Kind]);
              Vy := ShotTypes[D].S9;
              Tag := ShotTypes[D].BD + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].B2 <> 0 then
      if (ShotTypes[D].S6 = 0) or (ShotTypes[D].S6 and Flag = C) then
        if ShotTypes[D].BE = 4 then
          SpawnActor(ShotTypes[D].B2, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B2;
              Dec(SY, FrameHeight[Kind] shr 1);
              Vx := ShotTypes[D].S6;
              if Vx < 0 then Dec(SX, FrameWidth[Kind]);
              Vy := ShotTypes[D].SA;
              Tag := ShotTypes[D].BE + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].B3 <> 0 then
      if (ShotTypes[D].S7 = 0) or (ShotTypes[D].S7 and Flag = C) then
        if ShotTypes[D].BF = 4 then
          SpawnActor(ShotTypes[D].B3, A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Kind := ShotTypes[D].B3;
              Dec(SY, FrameHeight[Kind] shr 1);
              Vx := ShotTypes[D].S7;
              if Vx < 0 then Dec(SX, FrameWidth[Kind]);
              Vy := ShotTypes[D].SB;
              Tag := ShotTypes[D].BF + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if C >= 0 then
      PlaySfxPan(ShotTypes[D].B13, $14)
    else
      PlaySfxPan(ShotTypes[D].B13, $14);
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
    mov di, offset ActorHitTimer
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
    with ShotTab[I] do
      if Kind > 0 then
      begin
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := Kind;
          PosX := SX;
          PosY := SY;
        end;
        Inc(DrawQueueLen);
        V := 0;
        if Tag and $C0 > $40 then
        begin
          if Timer <= 0 then
          begin
            V := AnimDefs^[ShotTypes[Tag and $1F].B10].Frames[0];
            if V > 0 then
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, V, SX, SY) then Proc9_0056;
            SpawnSpark(SX + FrameWidth[Kind] shr 1, SY + FrameHeight[Kind] shr 1, ShotTypes[Tag and $1F].B10, 0);
            PlaySfxPan(ShotTypes[Tag and $1F].B11, SX - ScrollCol);
          end
          else
          begin
            if GameTick and 3 = 0 then
            begin
              Dec(Timer);
              if (Vy > 0) and (Vy < 7) and (Tag and $40 = $40) then Inc(Vy);
            end;
            if not CellFree(SX + FrameWidth[Kind] shr 1, SY + FrameHeight[Kind] shr 1) then Vy := 0;
            if Vy > 3 then
              if not CellFree(SX + FrameWidth[Kind] shr 1, SY + 4 + FrameHeight[Kind] shr 1) then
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
          if (SY + $20 < ScrollY) or (ScrollY + $A7 < SY) or (SX + 0 < ScrollCol) { literal 0 kept }
            or (SX > ScrollCol + $50 - FrameWidth[Kind]) then
            Kind := 0;
          repeat
            if (ActorUsed[J] <> 0) and (ActorTab[J].B9 > 0) then
              with ActorTab[J] do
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
                  ActorHitTimer[J] := 4;
                  if V = 0 then Kind := 0;
                  Dec(B9);
                  if BA = 8 then
                  begin
                    if B_E198 <> 0 then B_E198 := 0 else BossDeathTimer := $7E;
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
                      ActorUsed[J] := 1;
                      B9 := EventDefs[Idx][9];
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
                          SpawnSpark(FrameWidth[Kind] + SX, SY, ShotTypes[B4 and $1F].B10, 0);
                        if B4 <> $15 then Inc(EnemiesKilled);
                        Inc(PlayerScore, BB);
                        ActorUsed[J] := 0;
                      end
                      else
                        SpawnSpark(FrameWidth[Kind] + SX, SY, ShotTypes[B4 and $1F].B10, 0);
                      PlaySfxPan(B15, SX - ScrollCol);
                      B9 := -99;
                      B7 := 0;
                      B12 := 0;
                      LevelTiles^[B20, B21] := LevelTiles^[B20, B21] and $80FF;
                      if B4 = $15 then
                      begin
                        SavedBlockUsed[B1B] := 0;
                        LevelTiles^[B20, B21] := B16 + (LevelTiles^[B20, B21] and $FF00);
                        BlockPtrs[B1A] := SavedBlockPtr[B1B];
                        with DrawQueue[DrawQueueLen] do
                        begin
                          SprNo := B16;
                          PosX := W22;
                          PosY := W24;
                          Tag1 := $FC;
                        end;
                        Inc(DrawQueueLen);
                      end
                      else if (B4 = $18) and (B1B = 1) then
                      begin
                        B1B := 0;
                        ActorUsed[J] := 1;
                        B9 := 1;
                      end;
                    end;
                  end
                  else
                  begin
                    if (B4 = $15) and (B17 <> 0) then
                    begin
                      BlockPtrs[B1B + $F0] := BlockPtrs[B17];
                      Move(BlockMask[B17], BlockMask[B1B + $F0], 8);
                      with DrawQueue[DrawQueueLen] do
                      begin
                        SprNo := B17;
                        PosX := W22;
                        PosY := W24;
                        Tag1 := $FC;
                      end;
                      Inc(DrawQueueLen);
                    end
                    else
                    begin
                      SpawnSpark(FrameWidth[Kind] + SX, SY, ShotTypes[B4 and $1F].B10, 0);
                      PlaySfxPan(ShotTypes[B4 and $1F].B11, SX - ScrollCol);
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
            Right := CellFree(SX + FrameWidth[Kind], SY);
            Left := CellFree(SX, SY);
            Top := CellFree(SX + FrameWidth[Kind] shr 1, SY);
            Bottom := CellFree(SX + FrameWidth[Kind] shr 1, SY + FrameHeight[Kind]);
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
            if Saved <> State then PlaySfxPan(ShotTypes[Tag and $1F].B11, SX - ScrollCol);
            if State > $10 then
            begin
              if Vx > 0 then X := SX + FrameWidth[Kind] else X := SX;
              if Vy > 0 then Y := SY + FrameHeight[Kind] else Y := SY;
              SpawnSpark(X, Y, ShotTypes[Tag and $1F].B10, 0);
              Kind := 0;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end
          else
          begin
            if Kind <> 0 then
            begin
              if Vx > 0 then X := SX - 1 + FrameWidth[Kind] else X := SX + 1;
              if Vy > 0 then Y := SY - 1 + FrameHeight[Kind] else Y := SY + 1;
              if not CellFree(X, Y) then
              begin
                if V = 0 then
                begin
                  SpawnSpark(X, Y, ShotTypes[Tag and $1F].B10, 0);
                  PlaySfxPan(ShotTypes[Tag and $1F].B11, X - ScrollCol);
                  Kind := 0;
                end
                else
                  Vy := 0;
              end;
            end;
            if V = 0 then
              Inc(SX, Vx + ScrollDX div 4)
            else if Timer <= 0 then
              Kind := 0;
            Inc(SY, Vy);
          end;
        end
        else
        begin
          if CamMode <> 2 then
          begin
            if (SY < 0) or (SY + $3C < ScrollY) or (ScrollY + $A7 + $3C < SY) or (SX + $14 < ScrollCol)
              or (SX > ScrollCol + $63) then
              Kind := 0;
            if Kind > 0 then
            begin
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, Kind, SX, SY) then
              begin
                Proc9_0056;
                SpawnSpark(FrameWidth[Kind] shr 1 + SX, FrameHeight[Kind] shr 1 + SY, ShotTypes[Tag and $1F].B10, 0);
                PlaySfx(ShotTypes[Tag and $1F].B11);
                Kind := 0;
              end
              else
              begin
                if Vx > 0 then X := SX + FrameWidth[Kind] else X := SX;
                if Vy > 0 then Y := SY + FrameHeight[Kind] else Y := SY;
                if not CellFree(X, Y) then
                begin
                  SpawnSpark(X, Y, ShotTypes[Tag and $1F].B10, 0);
                  PlaySfxPan(ShotTypes[Tag and $1F].B11, X - ScrollCol);
                  Kind := 0;
                end;
              end;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end;
        end;
        if FrameParity <> 0 then
          if Tag and $40 = $40 then Inc(Vy);
      end;
end;

end.
