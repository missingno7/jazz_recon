unit U9;
{ Actor and sprite helpers used by the game logic units (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

function CellFree(X, Y: Integer): Boolean;
procedure HurtHero;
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
procedure HurtHero;
var
  Y, X, I: Integer;
begin
  if (DeathTimer > 0) or (RespawnTimer > 0) or (InvincibleTime <> 0) or HeroHurt or (LevelEndTimer <> 0) then Exit;
  if ShieldHits < 1 then
  begin
    HeroHurt := True;
    JumpAnimPhase := 10;
    IdleTimer := 0;
    KnockedBack := True;
    HitFacing := FacingRight;
    if FacingRight then HeroSpeedX := -4 else HeroSpeedX := 4;
    PlayerVy := -5;
    JumpActive := False;
  end;
  InvincibleTime := $78;
  HurtTimer := $79;
  if OrbitShield <> 0 then
  begin
    if FacingRight then PlaySfxPan(SfxShieldBreak, $14) else PlaySfxPan(SfxShieldBreak, $3C);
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
  else if ShieldHits > 0 then
    Dec(ShieldHits)
  else
  begin
    Dec(PlayerEnergy, 8);
    if FacingRight then PlaySfxPan(SfxHurt, $14) else PlaySfxPan(SfxHurt, $3C);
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
        EventNo := I;
        PlatformActor := I;
        AnimFrame := 0;
        Facing := Dir;
        OrgX := PX;
        OrgY := PY;
        ActX := OrgX;
        ActY := OrgY + $20 - AnimDefs^[WalkL].FootOfs;
        StartX := PX shr 3;
        StartY := PY shr 5;
      end;
    end;
  end;
end;

procedure NewFx2(PX, PY, Life: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PX;
        Y := PY;
        Vy := 0;
        Anim := Life;
        Motion := 2;
        Frame := 0;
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
      if Anim = 0 then
      begin
        X := PX;
        Y := PY;
        Vx := P4;
        Vy := P5;
        Anim := P6;
        Motion := 1;
        Frame := 0;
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
      if Anim = 0 then
      begin
        X := PX;
        Y := PY;
        Vx := P4;
        Vy := P5;
        Anim := P6 and $7F;
        Motion := 4;
        Frame := 0;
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
      if Anim = 0 then
      begin
        X := PX;
        Y := PY;
        Vx := P4;
        Vy := P5;
        Anim := P6 and $7F;
        Motion := 0;
        Frame := 0;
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
      if Anim = 0 then
      begin
        X := PX;
        Y := PY;
        Vx := P4;
        Vy := P5;
        Anim := P6 and $7F;
        Motion := 3;
        Frame := 0;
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
        if Anim <> 0 then
          case Motion of
            0:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
                  Inc(Frame);
                  if AnimDefs^[Anim].Count <= Frame then Anim := 0;
                end;
              end;
            1:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                begin
                  with DrawQueue[DrawQueueLen] do
                  begin
                    SprNo := Anim;
                    PosX := X;
                    PosY := Y;
                  end;
                  Inc(DrawQueueLen);
                end;
              end;
            2:
              begin
                Dec(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if Y + $A < ScrollY then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
                  Inc(Frame);
                end;
              end;
            3:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 4 then Inc(Vy, GravityTick);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
                  Inc(Frame);
                end;
              end;
            4:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
              end;
          end;
  end
  else
    for I := 0 to 7 do
      with FxSlots[I] do
        if Anim <> 0 then
          case Motion of
            0:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
              end;
            1:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                begin
                  with DrawQueue[DrawQueueLen] do
                  begin
                    SprNo := Anim;
                    PosX := X;
                    PosY := Y;
                    Attr := $80;
                  end;
                  Inc(DrawQueueLen);
                end;
              end;
            2:
              begin
                Dec(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if Y + $A < ScrollY then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
              end;
            3:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if ScrollY + $A7 < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, $80);
                  Inc(Frame);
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
      if ShotTab[Slot].Spr = 0 then Exit;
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
    if (ShotTypes[D].Pattern <> 0) or (C = 0) then Flag := 0 else Flag := $80;
    C := Flag and C;
    Mul := ShotTypes[D].VelX[0];
    Divr := ShotTypes[D].VelY[0];
    Off1 := Dy * Mul div Divr;
    if not E then
      if ShotTypes[D].Spr[0] <> 0 then
        if ShotTypes[D].VelX[0] and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off1 > PlayerCol) and (A + Off1 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[0];
              Vx := Mul;
              Vy := Divr;
              Tag := ShotTypes[D].Mode[0] + D;
            end;
        end;
    Mul := ShotTypes[D].VelX[1];
    Divr := ShotTypes[D].VelY[1];
    Off2 := Dy * Mul div Divr;
    if not E then
      if ShotTypes[D].Spr[1] <> 0 then
        if ShotTypes[D].VelX[1] and Flag = C then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (A + Off2 > PlayerCol) and (A + Off2 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[1];
              Vx := ShotTypes[D].VelX[1];
              Vy := ShotTypes[D].VelY[1];
              Tag := ShotTypes[D].Mode[1] + D;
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
      if ShotTab[Slot].Spr = 0 then Exit;
      Inc(Slot);
    until Slot > 15;
    Slot := $FF;
  end;

begin
  Code := (E shl 5) + D;
  if (ShotTypes[D].Pattern <> 0) or (C = 0) then Flag := 0 else Flag := $80;
  case ShotTypes[D].Pattern of
  2..3:
  begin
    FindFreeShot;
    if Slot <> $FF then
      with ShotTab[Slot] do
      begin
        SX := A;
        SY := B;
        case Random(4) of
          0: Spr := ShotTypes[D].Spr[1];
          1: Spr := ShotTypes[D].Spr[2];
          2: Spr := ShotTypes[D].Spr[3];
        else
          Spr := ShotTypes[D].Spr[0];
        end;
        Dec(SX, FrameWidth[Spr] shr 1);
        if ShotTypes[D].Pattern = 3 then Vx := 0 else Vx := C;
        Vy := -1 - Random(Abs(ShotTypes[D].VelY[0]));
        Tag := Code + $40;
        Timer := 0;
        State := 0;
      end;
  end
  else
  begin
    if ShotTypes[D].Pattern = 4 then
    begin
      Flag := $80;
      Moving := 1;
    end
    else
      Moving := 0;
    C := Flag and C;
    if ShotTypes[D].Spr[0] <> 0 then
      if (ShotTypes[D].VelX[0] = 0) or (ShotTypes[D].VelX[0] and Flag = C) then
        if ShotTypes[D].Mode[0] = 4 then
          SpawnActor(ShotTypes[D].Spr[0], A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[0];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[D].VelX[0];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Tag := ShotTypes[D].Mode[0] + Code;
              Vy := ShotTypes[D].VelY[0];
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].Spr[1] <> 0 then
      if (ShotTypes[D].VelX[1] = 0) or (ShotTypes[D].VelX[1] and Flag = C) then
        if ShotTypes[D].Mode[1] = 4 then
          SpawnActor(ShotTypes[D].Spr[1], A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[1];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[D].VelX[1];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[D].VelY[1];
              Tag := ShotTypes[D].Mode[1] + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].Spr[2] <> 0 then
      if (ShotTypes[D].VelX[2] = 0) or (ShotTypes[D].VelX[2] and Flag = C) then
        if ShotTypes[D].Mode[2] = 4 then
          SpawnActor(ShotTypes[D].Spr[2], A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[2];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[D].VelX[2];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[D].VelY[2];
              Tag := ShotTypes[D].Mode[2] + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[D].Spr[3] <> 0 then
      if (ShotTypes[D].VelX[3] = 0) or (ShotTypes[D].VelX[3] and Flag = C) then
        if ShotTypes[D].Mode[3] = 4 then
          SpawnActor(ShotTypes[D].Spr[3], A, B, C)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := A;
              SY := B;
              Spr := ShotTypes[D].Spr[3];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[D].VelX[3];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[D].VelY[3];
              Tag := ShotTypes[D].Mode[3] + Code;
              Timer := 0;
              State := Moving;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if C >= 0 then
      PlaySfxPan(ShotTypes[D].FireSfx, $14)
    else
      PlaySfxPan(ShotTypes[D].FireSfx, $14);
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
      if Spr > 0 then
      begin
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := Spr;
          PosX := SX;
          PosY := SY;
        end;
        Inc(DrawQueueLen);
        V := 0;
        if Tag and $C0 > $40 then
        begin
          if Timer <= 0 then
          begin
            V := AnimDefs^[ShotTypes[Tag and $1F].HitAnim].Frames[0];
            if V > 0 then
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, V, SX, SY) then HurtHero;
            SpawnSpark(SX + FrameWidth[Spr] shr 1, SY + FrameHeight[Spr] shr 1, ShotTypes[Tag and $1F].HitAnim, 0);
            PlaySfxPan(ShotTypes[Tag and $1F].HitSfx, SX - ScrollCol);
          end
          else
          begin
            if GameTick and 3 = 0 then
            begin
              Dec(Timer);
              if (Vy > 0) and (Vy < 7) and (Tag and $40 = $40) then Inc(Vy);
            end;
            if not CellFree(SX + FrameWidth[Spr] shr 1, SY + FrameHeight[Spr] shr 1) then Vy := 0;
            if Vy > 3 then
              if not CellFree(SX + FrameWidth[Spr] shr 1, SY + 4 + FrameHeight[Spr] shr 1) then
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
            or (SX > ScrollCol + $50 - FrameWidth[Spr]) then
            Spr := 0;
          repeat
            if (ActorUsed[J] <> 0) and (ActorTab[J].Hitpoints > 0) then
              with ActorTab[J] do
              begin
                if V > 0 then
                begin
                  if Facing < 0 then
                    Hit := AnimHitsRectB(WalkL, ActX, ActY, AnimFrame, V, SX, SY)
                  else
                    Hit := AnimHitsRectB(WalkR, ActX, ActY, AnimFrame, V, SX, SY);
                end
                else if Facing < 0 then
                  Hit := AnimHitsRectB(WalkL, ActX, ActY, AnimFrame, Spr, SX, SY)
                else
                  Hit := AnimHitsRectB(WalkR, ActX, ActY, AnimFrame, Spr, SX, SY);
                if Hit then
                begin
                  ActorHitTimer[J] := 4;
                  if V = 0 then Spr := 0;
                  Dec(Hitpoints);
                  if Modifier = 8 then
                  begin
                    if BossHitGuard <> 0 then BossHitGuard := 0 else BossDeathTimer := $7E;
                  end
                  else if Hitpoints = 0 then
                  begin
                    if (IntelType = 7) and (Par17 > 0) then
                    begin
                      if Vx > 0 then
                        NewFx0(ActX, ActY, 1, 0, Par19)
                      else
                        NewFx0(ActX, ActY, -1, 0, Par19);
                      Dec(Par17);
                      ActorUsed[J] := 1;
                      Hitpoints := EventDefs[EventNo].Hitpoints;
                    end
                    else
                    begin
                      if (Modifier = 0) or (IntelType = $15) or (Modifier = 6) then
                      begin
                        if (Facing < 0) and (DeathSparkL <> 0) then
                          SpawnSpark(ActX, ActY, DeathSparkL, 0)
                        else if (Facing >= 0) and (DeathSparkR <> 0) then
                          SpawnSpark(ActX, ActY, DeathSparkR, 0)
                        else
                          SpawnSpark(FrameWidth[Spr] + SX, SY, ShotTypes[IntelType and $1F].HitAnim, 0);
                        if IntelType <> $15 then Inc(EnemiesKilled);
                        Inc(PlayerScore, Score);
                        ActorUsed[J] := 0;
                      end
                      else
                        SpawnSpark(FrameWidth[Spr] + SX, SY, ShotTypes[IntelType and $1F].HitAnim, 0);
                      PlaySfxPan(Sample, SX - ScrollCol);
                      Hitpoints := -99;
                      AnimFrame := 0;
                      AnimTimer := 0;
                      LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                      if IntelType = $15 then
                      begin
                        SavedBlockUsed[Par1B] := 0;
                        LevelTiles^[StartX, StartY] := Par16 + (LevelTiles^[StartX, StartY] and $FF00);
                        BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                        with DrawQueue[DrawQueueLen] do
                        begin
                          SprNo := Par16;
                          PosX := OrgX;
                          PosY := OrgY;
                          Mode := $FC;
                        end;
                        Inc(DrawQueueLen);
                      end
                      else if (IntelType = $18) and (Par1B = 1) then
                      begin
                        Par1B := 0;
                        ActorUsed[J] := 1;
                        Hitpoints := 1;
                      end;
                    end;
                  end
                  else
                  begin
                    if (IntelType = $15) and (Par17 <> 0) then
                    begin
                      BlockPtrs[Par1B + $F0] := BlockPtrs[Par17];
                      Move(BlockMask[Par17], BlockMask[Par1B + $F0], 8);
                      with DrawQueue[DrawQueueLen] do
                      begin
                        SprNo := Par17;
                        PosX := OrgX;
                        PosY := OrgY;
                        Mode := $FC;
                      end;
                      Inc(DrawQueueLen);
                    end
                    else
                    begin
                      SpawnSpark(FrameWidth[Spr] + SX, SY, ShotTypes[IntelType and $1F].HitAnim, 0);
                      PlaySfxPan(ShotTypes[IntelType and $1F].HitSfx, SX - ScrollCol);
                    end;
                  end;
                  J := $2F;
                  Break;
                end;
              end;
            Inc(J);
          until (Spr = 0) or (J > $2F);
          if State > 0 then
          begin
            Right := CellFree(SX + FrameWidth[Spr], SY);
            Left := CellFree(SX, SY);
            Top := CellFree(SX + FrameWidth[Spr] shr 1, SY);
            Bottom := CellFree(SX + FrameWidth[Spr] shr 1, SY + FrameHeight[Spr]);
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
            if Saved <> State then PlaySfxPan(ShotTypes[Tag and $1F].HitSfx, SX - ScrollCol);
            if State > $10 then
            begin
              if Vx > 0 then X := SX + FrameWidth[Spr] else X := SX;
              if Vy > 0 then Y := SY + FrameHeight[Spr] else Y := SY;
              SpawnSpark(X, Y, ShotTypes[Tag and $1F].HitAnim, 0);
              Spr := 0;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end
          else
          begin
            if Spr <> 0 then
            begin
              if Vx > 0 then X := SX - 1 + FrameWidth[Spr] else X := SX + 1;
              if Vy > 0 then Y := SY - 1 + FrameHeight[Spr] else Y := SY + 1;
              if not CellFree(X, Y) then
              begin
                if V = 0 then
                begin
                  SpawnSpark(X, Y, ShotTypes[Tag and $1F].HitAnim, 0);
                  PlaySfxPan(ShotTypes[Tag and $1F].HitSfx, X - ScrollCol);
                  Spr := 0;
                end
                else
                  Vy := 0;
              end;
            end;
            if V = 0 then
              Inc(SX, Vx + ScrollDX div 4)
            else if Timer <= 0 then
              Spr := 0;
            Inc(SY, Vy);
          end;
        end
        else
        begin
          if CamMode <> 2 then
          begin
            if (SY < 0) or (SY + $3C < ScrollY) or (ScrollY + $A7 + $3C < SY) or (SX + $14 < ScrollCol)
              or (SX > ScrollCol + $63) then
              Spr := 0;
            if Spr > 0 then
            begin
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, Spr, SX, SY) then
              begin
                HurtHero;
                SpawnSpark(FrameWidth[Spr] shr 1 + SX, FrameHeight[Spr] shr 1 + SY, ShotTypes[Tag and $1F].HitAnim, 0);
                PlaySfx(ShotTypes[Tag and $1F].HitSfx);
                Spr := 0;
              end
              else
              begin
                if Vx > 0 then X := SX + FrameWidth[Spr] else X := SX;
                if Vy > 0 then Y := SY + FrameHeight[Spr] else Y := SY;
                if not CellFree(X, Y) then
                begin
                  SpawnSpark(X, Y, ShotTypes[Tag and $1F].HitAnim, 0);
                  PlaySfxPan(ShotTypes[Tag and $1F].HitSfx, X - ScrollCol);
                  Spr := 0;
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
