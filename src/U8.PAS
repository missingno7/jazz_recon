unit U8;
{ Level statistics, bridges and the per-actor movement routines (provisional unit name). The unit's data area
  DS:3B8C-3DCB holds the bridge table; the curtain-boss routine reuses the point arrays inside it as scratch. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  BridgePt = record
    Y0, Y1: Integer;
  end;
  BridgeRec = record
    Used: Byte;
    X: Integer;
    Y: Word;
    Cur, Last, Spr, Step, Hgt: Byte;
    Pts: array[0..31] of BridgePt;
  end;

procedure StartLevelEnd(A, B: Integer);
procedure StartBridge(ActorNo: Integer);
procedure ClearActors;
procedure UpdateActors;

var
  B_3B8C, ActorShift, ActorTag: Byte;
  Bridges: array[0..3] of BridgeRec;
  WalkerSpawnsLeft, WalkerX, WalkerY, WalkerDir: Integer;
  A_3DC0: array[0..4] of Integer;
  WalkerTargetX: Integer;

implementation

uses U1C, U4D, U6B, U6_2CB1, U6_3CD7, U9;

procedure StartLevelEnd(A, B: Integer);
begin
  if SoundReady and not SpeakerOnly then SongPlaying := True;
  CamTargetY := A;
  CamTargetX := B;
  if CamTargetY < 0 then CamTargetY := 0;
  if CamTargetX < 0 then CamTargetX := 0;
  CamMode := 1;
  TallyTicks := 0;
  EnemyPctShown := 0;
  ItemPctShown := 0;
  I_E1A0 := 0;
  EnemyPct := 0;
  if EnemiesKilled > 0 then
    case DifficultyLevel of
      0: if EnemiesTotal0 > 0 then EnemyPct := EnemiesKilled * 100 div EnemiesTotal0;
      1: if EnemiesTotal1 > 0 then EnemyPct := EnemiesKilled * 100 div EnemiesTotal1;
    else
      if EnemiesTotal2 > 0 then EnemyPct := EnemiesKilled * 100 div EnemiesTotal2;
    end;
  if ItemsTotal > 0 then
    ItemPct := ItemsCollected * 100 div ItemsTotal
  else
    ItemPct := 0;
  PerfectBonus := 0;
  if EnemyPct >= 100 then
  begin
    Inc(PerfectBonus, 1000);
    EnemyPct := 100;
  end;
  if ItemPct >= 100 then
  begin
    Inc(PerfectBonus, 1000);
    ItemPct := 100;
  end;
  if TimeLeft > 540 then
    TimeBonus := 1000
  else
    TimeBonus := TimeLeft div 60 * 100;
end;

procedure StartBridge(ActorNo: Integer);
var
  Base, Ang, Delta, I: Integer;
begin
  I := 0;
  while (Bridges[I].Used <> 0) and (I < 3) do Inc(I);
  with Bridges[I] do
    with ActorTab[ActorNo] do
    begin
      Modifier := 6;
      Par1B := I;
      Spr := AnimDefs^[WalkL].Frames[0];
      Step := Par18;
      Hgt := FrameHeight[Spr];
      Used := 1;
      X := ActX;
      Y := ActY;
      Cur := 0;
      Last := Par16 - 1;
      if Last > 31 then Last := 31;
      Delta := 512 div Last;
      Ang := 0;
      Base := ActY;
      for I := 0 to Last do
        with Pts[I] do
        begin
          Y0 := Base;
          Y1 := SinMul(Par17, Ang) + Y0;
          Inc(Ang, Delta);
        end;
    end;
end;

procedure ReleaseBridge(ActorNo: Integer);
begin
  Bridges[ActorTab[ActorNo].Par1B].Used := 0;
end;

procedure UpdateBridge(ActorNo: Integer);
var
  Ang, Stp, Px, I, N, D: Integer;
  Hit: Boolean;
begin
  with Bridges[ActorTab[ActorNo].Par1B] do
  begin
    Hit := False;
    Px := X;
    for I := 1 to Last do
      with Pts[I] do
      begin
        if (PlayerCol <= Px) and (PlayerCol + 8 > Px) and (PlayerY + 31 > Y0) and (PlayerY + 31 <= Hgt + Y0) then
        begin
          Cur := I;
          Hit := True;
          HeroSpeedY := 0;
          Inc(Y0);
          if Y0 > Y1 then Y0 := Y1;
          PlayerY := Pts[I].Y0 - 30;
          OnBridge := True;
          Break;
        end;
        Inc(Px, Step);
      end;
    if (FrameParity <> 0) and not Hit then
      with Pts[Cur] do
        if Y0 > Y then
          Dec(Y0)
        else
          Cur := 0;
    if Cur > 0 then
    begin
      N := Cur;
      D := Pts[Cur].Y0 - Y;
      Stp := 256 div N;
      Ang := 0;
      for I := 0 to Cur - 1 do
        with Pts[I] do
        begin
          Y0 := Y + SinMul(D, Ang);
          Inc(Ang, Stp);
        end;
      N := Last - Cur + 1;
      Stp := 256 div N;
      for I := Cur + 1 to Last do
        Pts[I].Y0 := Y - SinMul(D, (I - Last) * Stp);
    end;
    Px := X;
    for I := 0 to Last do
      with Pts[I] do
      begin
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := Spr;
          PosX := Px;
          PosY := Y0;
          Attr := ActorTag;
          Inc(DrawQueueLen);
        end;
        Inc(Px, Step);
      end;
  end;
end;

procedure MoveSwingA(ActorNo: Integer);
var
  S, OldX, DY, DX, Spare, Sx, Sy: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if EventDefs[ActorTab[ActorNo].Idx].Facing < 0 then
    begin
      DX := SinMul(Par16, Par1A * 4 + (-GameTick) * Par18);
      DY := CosMul(Par17, Par1B * 4 + (-GameTick) * Par19);
    end
    else
    begin
      DX := SinMul(Par16, Par18 * GameTick + Par1A * 4);
      DY := CosMul(Par17, Par19 * GameTick + Par1B * 4);
    end;
    Sx := OrgX;
    Sy := OrgY;
    if DX < 0 then
    begin
      AnimFrame := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      AnimFrame := DX and 3;
    PlatformPhaseDX := AnimFrame - DeathSparkL;
    DeathSparkL := AnimFrame;
    OldX := ActX;
    ActX := DX div 4 + Sx;
    ActY := Sy + DY;
    if ActX > OldX then
    begin
      Facing := 1;
      S := WalkR;
    end
    else
    begin
      Facing := -1;
      S := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + ActX;
      PosY := AnimDefs^[S].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
    B_3B8C := 1;
  end;
end;

procedure MoveSwingB(ActorNo: Integer);
var
  S, OldX, V3, DX, Ang, V6, V7, V8, Sx, Sy, V11: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := SinMul(256, Par1A * 4 + GameTick * (EventDefs[ActorTab[ActorNo].Idx].Facing + 1));
    Sx := OrgX;
    Sy := OrgY;
    DX := SinMul(Par16, Ang);
    if DX < 0 then
    begin
      AnimFrame := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      AnimFrame := DX and 3;
    PlatformPhaseDX := AnimFrame - DeathSparkL;
    DeathSparkL := AnimFrame;
    OldX := ActX;
    ActX := DX div 4 + Sx;
    ActY := CosMul(Par17, Ang) + Sy;
    if ActX > OldX then
    begin
      Facing := 1;
      S := WalkR;
    end
    else
    begin
      Facing := -1;
      S := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + ActX;
      PosY := AnimDefs^[S].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
    B_3B8C := 1;
  end;
end;

procedure MoveSwingC(ActorNo: Integer);
var
  S, OldX, V3, DX, Ang, I, Phi: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := Par1A * 4 + GameTick * (EventDefs[ActorTab[ActorNo].Idx].Facing + 1);
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := Par16;
      PosX := OrgX;
      PosY := OrgY;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
    Phi := Par19;
    for I := 1 to Par18 do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Phi, Ang);
        SprNo := Par17;
        Attr := ActorTag;
        if DX < 0 then
        begin
          Mode := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Mode := DX and 3;
        PosX := OrgX + DX div 4;
        PosY := OrgY + CosMul(Phi, Ang);
        Inc(DrawQueueLen);
        Inc(Phi, Par19);
      end;
    DX := SinMul(Phi, Ang);
    if DX < 0 then
    begin
      AnimFrame := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      AnimFrame := DX and 3;
    PlatformPhaseDX := AnimFrame - DeathSparkL;
    DeathSparkL := AnimFrame;
    OldX := ActX;
    ActX := OrgX + DX div 4;
    ActY := OrgY + CosMul(Phi, Ang);
    if ActX > OldX then
    begin
      Facing := 1;
      S := WalkR;
    end
    else
    begin
      Facing := -1;
      S := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + ActX;
      PosY := AnimDefs^[S].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
    B_3B8C := 1;
  end;
end;

procedure MoveSwingD(ActorNo: Integer);
var
  S, OldX, V3, DX, Ang, Cx, Cy, I, Sx, Sy, Phi: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := Par1A * 4 + GameTick * (EventDefs[ActorTab[ActorNo].Idx].Facing + 1);
    Ang := SinMul(256, Ang);
    Sx := OrgX;
    Sy := OrgY;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := Par16;
      PosX := Sx;
      PosY := Sy;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
    Phi := Par19;
    for I := 1 to Par18 do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Phi, Ang);
        SprNo := Par17;
        Attr := ActorTag;
        if DX < 0 then
        begin
          Mode := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Mode := DX and 3;
        PosX := DX div 4 + Sx;
        PosY := CosMul(Phi, Ang) + Sy;
        Inc(DrawQueueLen);
        Inc(Phi, Par19);
      end;
    Cx := ActX;
    Cy := ActY;
    DX := SinMul(Phi, Ang);
    if DX < 0 then
    begin
      AnimFrame := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      AnimFrame := DX and 3;
    PlatformPhaseDX := AnimFrame - DeathSparkL;
    DeathSparkL := AnimFrame;
    OldX := ActX;
    B_3B8C := 1;
    ActX := DX div 4 + Sx;
    ActY := CosMul(Phi, Ang) + Sy;
    if ActX > OldX then
    begin
      Facing := 1;
      S := WalkR;
    end
    else
    begin
      Facing := -1;
      S := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + ActX;
      PosY := AnimDefs^[S].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorTag;
      Inc(DrawQueueLen);
    end;
  end;
end;

procedure MovePathActor(ActorNo: Integer);
var
  Spare, Sx, Sy, Pos, J, OldX, OldY: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if MoveTimer > MoveDelay then
    begin
      MoveTimer := 0;
      Inc(Par1B);
      if Par1B >= Paths[Par16, 0] then Par1B := 2;
    end;
    Sx := OrgX;
    Sy := OrgY;
    Pos := Par1B - (Par17 + 2) * Par1A;
    if Pos < 0 then Pos := Paths[Par16, 0] + Pos;
    if Pos < 2 then Pos := 2;
    QueueAnim(Par18, ShortInt(Paths[Par16, Pos] shr 8) + Sx, ShortInt(Paths[Par16, Pos] and $FF) + Sy,
      AnimFrame, 0, ActorTag);
    for J := Par17 downto 1 do
    begin
      Pos := Par1B - (J + 1) * Par1A;
      if Pos < 0 then Pos := Paths[Par16, 0] + Pos;
      if Pos < 2 then Pos := 2;
      QueueAnim(Par19, ShortInt(Paths[Par16, Pos] shr 8) + Sx, ShortInt(Paths[Par16, Pos] and $FF) + Sy,
        AnimFrame, 0, ActorTag);
    end;
    OldX := ActX;
    OldY := ActY;
    ActX := ShortInt(Paths[Par16, Par1B] shr 8) + Sx;
    ActY := ShortInt(Paths[Par16, Par1B] and $FF) + Sy;
    if ActX > OldX then
      Facing := 1
    else if ActX < OldX then
      Facing := -1;
  end;
end;

procedure MoveDropActor(ActorNo, Spr, Unused: Integer);
var
  Cx, Cy, Off: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if Hitpoints > EventDefs[Idx].Hitpoints div 2 then
    begin
      Cx := CosMul(Par16, Par18 * 4);
      Cy := SinMul(Par17, Par18 * 8);
      Inc(Par18);
      ActX := OrgX + Cx;
      ActY := OrgY + Cy;
      if Par18 < $80 then
        Facing := -1
      else
        Facing := 1;
    end
    else
    begin
      if DeathSparkL and $7F <> WalkL then
      begin
        if Facing < 0 then
          NewFx3(AnimDefs^[WalkL].NextDX + ActX, AnimDefs^[WalkL].NextDY + ActY, -1, 1, AnimDefs^[WalkL].Next)
        else
          NewFx3(AnimDefs^[WalkR].NextDX + ActX, AnimDefs^[WalkR].NextDY + ActY, 1, 1, AnimDefs^[WalkR].Next);
        WalkL := DeathSparkL and $7F;
        FireL := DeathSparkL and $7F;
        WalkR := DeathSparkR and $7F;
        FireR := DeathSparkR and $7F;
      end;
      if Par1B = 0 then
      begin
        if Facing = -1 then
        begin
          Dec(ActX);
          if not CellFree(ActX, ActY + 10) then Facing := 1;
        end
        else
        begin
          Inc(ActX);
          if not CellFree(FrameWidth[Spr] + ActX, ActY + 10) then Facing := -1;
        end;
        FireTimer := 0;
        Inc(ActY, ShortInt(Par1A));
        if (GameTick and 3 = 0) and (ShortInt(Par1A) < 7) then Inc(Par1A);
        if ActY >= $1A2 then
        begin
          if Facing < 0 then
            Off := 7
          else
            Off := $D;
          if Byte(LevelTiles^[(ActX + Off) shr 3, 14]) <> 5 then Par1B := 1;
          Par1A := $F9;
        end;
      end
      else
      begin
        Inc(Par1B);
        FireTimer := 0;
        if Par1B > $14 then
        begin
          if Facing < 0 then
            Off := 7
          else
            Off := $D;
          LevelTiles^[(ActX + Off) shr 3, 14] := 5;
          with DrawQueue[DrawQueueLen] do
          begin
            SprNo := 5;
            PosX := (ActX + Off) shr 3 shl 3;
            PosY := $1C0;
            Mode := $FC;
          end;
          Inc(DrawQueueLen);
          for LoopIdx := 0 to 7 do
            NewFx1(ActX + Off + Random(5), ActY + $1E + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[44].Frames[LoopIdx]);
          Par1B := 0;
          Dec(ActY, 8);
        end
        else
        begin
          LoopIdx := GameTick and 3 shr 1;
          if LoopIdx = 0 then
            Dec(ActY)
          else
            Inc(ActY);
        end;
      end;
    end;
  end;
end;

procedure MoveBoss(ActorNo: Integer);
var
  Ox, Oy, V3, Dx, Dy, Wx: Integer;
begin
  with ActorTab[ActorNo] do
    if Par19 < 3 then
    begin
      FireTimer := 0;
      if CosMul($80, Par18 * 4 + $100) > 0 then
        Facing := 1
      else
        Facing := -1;
      Dx := SinMul($50, Par18 * 4 + $100);
      Dy := $14 - SinMul($28, Par18 * 8 + $300);
      Inc(Par18);
      if Par18 and $7F = 0 then Inc(Par19);
      ActX := OrgX + Dx;
      ActY := OrgY + Dy;
    end
    else
    begin
      if Par19 = 3 then
      begin
        Par18 := 0;
        Par19 := 4;
      end;
      if (Par18 = 0) and ((Par19 = 4) or (Par19 = 5)) then
      begin
        Par18 := 0;
        Par1A := (PlayerX + $10) shr 5;
      end;
      if (Par18 = 0) and (Par19 = $A) then
      begin
        Dx := $50;
        Par1A := (OrgX + Dx) shr 3;
      end;
      if Par19 in [4..5, $A] then
          begin
            FireTimer := 1;
            Ox := ActX;
            Oy := ActY;
            if Par18 < $80 then
            begin
              ActX := ActX - (ActX - Par1A * 8) * Par18 div $80;
              if ActX < Ox then
              begin
                Facing := -1;
                Wx := 0;
              end
              else
              begin
                if ActX > Ox then Facing := 1;
                Wx := $E;
              end;
              if not CellFree(ActX + Wx, ActY + $14) and not CellFree(ActX + Wx, ActY + $28) then
                Par18 := $80
              else
                Inc(Par18);
            end;
            if Par18 > $7F then
            begin
              Par18 := 0;
              Inc(Par19);
              if Par19 > $A then Par19 := 0;
              if Par19 = 6 then FireTimer := FireSpeed - 1;
            end;
          end
      else
        begin
          if PlayerCol < ActX then
            Facing := -1
          else
            Facing := 1;
          if FireTimer = 0 then Inc(Par19);
        end;
    end;
end;

procedure MoveStateActor(ActorNo: Integer; Tag: Integer);
var
  Anim: Integer;
begin
  Anim := 0;
  with ActorTab[ActorNo] do
  begin
    AnimTimer := 0;
    case Par1B of
      0:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            ActX := OrgX;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            Facing := -1;
          end;
          Dec(ActX);
          if GameTick mod 5 = 0 then Inc(AnimFrame);
          Anim := 1;
          if ActX < $28 then
          begin
            Par1A := 0;
            Par1B := 1;
          end;
        end;
      1:
        begin
          if Par1A = 0 then
          begin
            Par19 := $F7;
            Facing := -1;
          end;
          if Facing = -1 then
          begin
            Inc(ActY, ShortInt(Par19));
            if ActX > 0 then Dec(ActX);
            if Par1A and 3 = 0 then Inc(Par19);
            if ShortInt(Par19) < 0 then
            begin
              Anim := $C;
              AnimFrame := 0;
            end
            else
            begin
              Anim := $C;
              AnimFrame := 1;
            end;
          end;
          if (ActX = 0) and not CellFree(ActX, AnimDefs^[12].FootOfs + ActY) then
          begin
            if Facing = -1 then Par18 := 5;
            Facing := 1;
            Anim := 4;
            AnimFrame := 0;
          end
          else
            FireTimer := 0;
          Inc(Par1A);
          if Par1A > $C8 then
          begin
            Par1A := 0;
            Par1B := 2;
          end;
        end;
      2:
        begin
          if Par1A = 0 then Par19 := $FD;
          FireTimer := 0;
          Inc(ActY, ShortInt(Par19));
          if ActX < $50 then Inc(ActX);
          if Par1A and 3 = 0 then Inc(Par19);
          if ShortInt(Par19) < 0 then
          begin
            Anim := $C;
            AnimFrame := 0;
          end
          else
          begin
            Anim := $D;
            AnimFrame := 1;
          end;
          if ActY > OrgY - $64 then
            if not CellFree(ActX, AnimDefs^[13].FootOfs + ActY) then
            begin
              Par1A := $C8;
              Par18 := 4;
            end;
          Inc(Par1A);
          if Par1A > $C8 then
          begin
            Par1A := 0;
            Par1B := 3;
          end;
        end;
      3:
        begin
          if Par1A < 4 then ShakeY := Random($14) + (-10);
          ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
          if ActX + 8 < PlayerCol then
          begin
            Facing := 1;
            Anim := $11;
            AnimFrame := 0;
            if PlayerY > OrgY - $20 then
              if HeroSpeedX < -2 then
                Inc(HeroSpeedX)
              else if HeroSpeedX > -2 then
                Dec(HeroSpeedX);
          end
          else
          begin
            Facing := -1;
            Anim := $10;
            AnimFrame := 0;
            if PlayerY > OrgY - $20 then
              if PlayerCol < ActX then
                if HeroSpeedX < 2 then
                  Inc(HeroSpeedX)
                else if HeroSpeedX > 2 then
                  Dec(HeroSpeedX);
          end;
          Inc(Par1A);
          if Par1A > $C8 then
          begin
            Par1A := 0;
            Par1B := 4;
          end;
        end;
      4:
        begin
          if Par1A = 0 then Facing := 1;
          Inc(ActX);
          if GameTick mod 5 = 0 then Inc(AnimFrame);
          Anim := 2;
          if ActX >= OrgX then
          begin
            Par1A := 0;
            Par1B := 0;
          end;
        end;
    end;
    if Par18 > 0 then
    begin
      Dec(Par18);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, Tag);
    B_3B8C := 1;
  end;
end;

procedure MoveFlyActor(Dy, ActorNo: Integer);
var
  Ang, I: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    case Par1B of
      0:
        begin
          Modifier := 0;
          if GameTick and 3 = 0 then Inc(Par17);
          Inc(ActY, Par17);
          AnimFrame := 0;
          if not CellFree(ActX + 3, ActY + Dy) then
          begin
            Par1B := 1;
            Par1A := 0;
            Par18 := 4;
          end;
        end;
      1:
        begin
          Modifier := 7;
          Inc(Par1A);
          if Par1A < $3C then
            AnimFrame := 0
          else if Par1A < $78 then
            AnimFrame := 1
          else if Par1A < $B4 then
            AnimFrame := 2
          else
          begin
            Par1B := 2;
            Par1A := 0;
          end;
        end;
      2:
        begin
          Modifier := 7;
          Par1A := 1;
          for I := 0 to 5 do
            NewFx1(ActX + Random(5), ActY + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[Par16].Frames[I]);
          Par1B := 3;
        end;
      3:
        begin
          Modifier := 0;
          if ActY < WalkerY then
            Inc(ActY)
          else if ActY > WalkerY then
            Dec(ActY);
          if ActX < WalkerX then
            Facing := 1
          else if ActX > WalkerX then
            Facing := -1
          else
            Facing := 0;
          if WalkerY + $40 > ActY then Inc(ActX, Facing);
          if Facing < 0 then
            QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorTag)
          else
            QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorTag);
          B_3B8C := 1;
          Inc(Par1A);
          if Par1A > $80 then
          begin
            Par1A := 0;
            Par1B := 4;
          end;
        end;
      4:
        begin
          Ang := GameTick * -8 + ActorNo mod 5 * $CD;
          ActX := WalkerX + 4 + SinMul($10, Ang);
          ActY := WalkerY + $18 + CosMul($2D, Ang);
          if WalkerDir = 0 then
            if WalkerY + $18 > ActY then
              QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorTag)
            else
              QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorTag)
          else if WalkerDir < 0 then
            QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorTag)
          else
            QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorTag);
          B_3B8C := 1;
        end;
    end;
    if Par18 > 0 then
    begin
      Dec(Par18);
      ShakeY := Random(10) + (-5);
    end;
  end;
end;

procedure MoveWalkActor(ActorNo: Integer);
var
  V1, Cnt, Anim: Integer;
  Pad: array[0..4] of Integer;
begin
  Anim := 0;
  Cnt := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    case Par1B of
      0:
        begin
          WalkerSpawnsLeft := 5;
          Par1B := 1;
        end;
      1:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            WalkerTargetX := PlayerCol;
            if (WalkerTargetX > OrgX - $10) and (WalkerTargetX < OrgX) then
              WalkerTargetX := OrgX - $10
            else if (WalkerTargetX < OrgX + $20) and (WalkerTargetX >= OrgX) then
              WalkerTargetX := OrgX + $20;
            ActX := OrgX;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            Facing := -1;
          end;
          Cnt := 0;
          if ActX > WalkerTargetX then
          begin
            Dec(ActX);
            Facing := -1;
            Anim := WalkL;
            Cnt := FireL;
          end
          else if ActX < WalkerTargetX then
          begin
            Inc(ActX);
            Facing := 1;
            Anim := WalkR;
            Cnt := FireR;
          end;
          if (Cnt <> 0) and (Par16 < 5) then
            QueueAnim(Cnt, AnimDefs^[Anim].HotX + ActX, AnimDefs^[Anim].HotY + ActY, Par19, 0, Tint);
          if ActX = WalkerTargetX then
          begin
            Par1B := 2;
            Par1A := 0;
          end;
          if GameTick mod 5 = 0 then Inc(AnimFrame);
        end;
      2:
        if Par16 < 5 then
        begin
          Dec(WalkerSpawnsLeft);
          Inc(Par16);
          SpawnActor(4, AnimDefs^[Anim].HotX + ActX, ActY + $14 + AnimDefs^[Anim].HotY, Tint);
          Par1B := 3;
          Facing := 0;
        end
        else
          Par1B := 5;
      3:
        begin
          if ActX > OrgX then
          begin
            Facing := -1;
            Dec(ActX);
            Anim := WalkL;
          end
          else if ActX < OrgX then
          begin
            Facing := 1;
            Inc(ActX);
            Anim := WalkR;
          end;
          if GameTick mod 5 = 0 then Inc(AnimFrame);
          if ActX = OrgX then
          begin
            Par1A := 0;
            Par1B := 4;
          end;
        end;
      4:
        begin
          AnimFrame := 1;
          Anim := WalkL;
          Inc(Par1A);
          if Par1A > $C8 then
          begin
            Par1A := 0;
            Par1B := 1;
          end;
        end;
      5:
        begin
          if Facing < 0 then
          begin
            Facing := -1;
            Dec(ActX);
            Anim := WalkL;
            if ActX < $18 then Facing := 1;
          end
          else if Facing = 1 then
          begin
            Facing := 1;
            Inc(ActX);
            Anim := WalkR;
            if ActX > OrgX + $10 then Facing := -1;
          end;
          if GameTick mod 5 = 0 then Inc(AnimFrame);
        end;
    end;
    if WalkerSpawnsLeft > 0 then BossHitGuard := 1;
    if Par18 > 0 then
    begin
      Dec(Par18);
      ShakeY := Random($14) + (-10);
    end;
    WalkerX := ActX;
    WalkerY := ActY;
    WalkerDir := Facing;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, ActorTag);
    B_3B8C := 1;
  end;
end;

procedure StepSideways(Frame, Half, ActorNo: Integer);
begin
  with ActorTab[ActorNo] do
  begin
    if FireTimer = 0 then
      if FireType = 4 then
      begin
        FireType := 9;
        FireL := EventDefs[Idx].FireL;
        FireR := EventDefs[Idx].FireR;
      end
      else
      begin
        FireType := 4;
        FireL := EventDefs[Idx].Par18;
        FireR := EventDefs[Idx].Par19;
      end;
    if MoveTimer > MoveDelay then
    begin
      MoveTimer := 0;
      if Facing = -1 then
      begin
        if CellFree(ActX - 1, ActY + 2 + Half shr 1) and (ActX > 1) then
          Dec(ActX)
        else
          Facing := 1;
      end
      else if CellFree(FrameWidth[Frame] + ActX, ActY + 2 + Half shr 1) then
        Inc(ActX)
      else
        Facing := -1;
    end;
  end;
end;

procedure MoveShuttleActor(ActorNo, Unused: Integer);
var
  Anim, Pad: Integer;
begin
  Anim := 0;
  with ActorTab[ActorNo] do
  begin
    AnimTimer := 0;
    case Par1B of
      0:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            ActX := OrgX;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            if PlayerCol < ActX then
              Facing := -1
            else
              Facing := 1;
          end;
          if Facing < 0 then
          begin
            Dec(ActX);
            Anim := WalkL;
            if ActX < $18 then
            begin
              Par1A := 0;
              Par1B := 1;
            end;
          end
          else
          begin
            Inc(ActX);
            Anim := WalkR;
            if not CellFree(ActX + $14, OrgY) then
            begin
              Par1A := 0;
              Par1B := 1;
            end;
          end;
          if GameTick and 3 = 0 then Inc(AnimFrame);
        end;
      1:
        begin
          Par19 := PlayerCol shr 3;
          if Par19 < ActX shr 3 then
            Facing := -1
          else
            Facing := 1;
          Par1B := 3;
        end;
      2:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            if OrgX < ActX then
              Facing := -1
            else
              Facing := 1;
          end;
          if OrgX < ActX then
          begin
            Facing := -1;
            Dec(ActX);
            Anim := WalkL;
          end
          else if OrgX > ActX then
          begin
            Facing := 1;
            Inc(ActX);
            Anim := WalkR;
          end
          else
          begin
            Par1A := 0;
            Par1B := 0;
          end;
          if GameTick and 3 = 0 then Inc(AnimFrame);
        end;
      3:
        begin
          FireTimer := 0;
          if Facing < 0 then
          begin
            if ActX > $18 then Dec(ActX);
            Anim := WalkL;
          end
          else if Facing > 0 then
          begin
            if ActX < $80 then Inc(ActX);
            Anim := WalkR;
          end;
          Inc(Par1A);
          ActY := OrgY + $20 - AnimDefs^[1].FootOfs - SinMul($78, Par1A shl 3);
          if Par1A = $3E then Par18 := 5;
          if Par1A > $3F then
          begin
            Par1A := 0;
            Par1B := 2;
          end;
          if GameTick and $F = 0 then Inc(AnimFrame);
        end;
    end;
    if Par18 > 0 then
    begin
      Dec(Par18);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, ActorTag);
    B_3B8C := 1;
  end;
end;

procedure MoveGunner(ActorNo: Integer);
var
  Cnt, Spr, Pad: Integer;
begin
  Spr := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    Cnt := EventDefs[Idx].AnimFrame;
    case Par1B of
      0:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            ActX := OrgX;
            ActY := OrgY + $20 - $2C;
            Cnt := 0;
            Facing := -1;
          end;
          if Par19 > 0 then
          begin
            if (DifficultyLevel > 1) and (PlayerCol > ActX) and (not Crouching) then
            begin
              Spr := $7F;
              Dec(Par19);
              if Par19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(ActX + 6, ActY + $10, 0, 0, $7C);
                FireShot(ActX + 6, ActY + $16, 1, FireType, 0);
              end;
            end
            else
            begin
              Spr := $7E;
              Dec(Par19);
              if Par19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(ActX + 2, ActY + $10, 0, 0, $7D);
                FireShot(ActX, ActY + $16, -1, FireType, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Cnt);
            if (Par19 = 0) and (Cnt = 3) then
            begin
              Par19 := $20;
              Spr := $7E;
              Cnt := 0;
            end
            else
              Spr := 5;
            if Cnt = 6 then
            begin
              if EventDefs[Idx].Par17 = 1 then
              begin
                Par1B := 1;
                EventDefs[Idx].Par17 := 0;
              end
              else
              begin
                Par1B := 3;
                EventDefs[Idx].Par17 := 1;
              end;
              Par1A := 0;
              Cnt := 5;
            end;
          end;
        end;
      1:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Cnt := 0;
          end;
          Spr := 3;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            Par1A := 0;
            Par1B := 2;
            Dec(Cnt);
          end;
        end;
      2:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Cnt := 0;
            ActX := $10;
          end;
          Spr := 4;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            Par1A := 0;
            Par1B := 4;
            Dec(Cnt);
          end;
        end;
      3:
        begin
          Spr := 1;
          Dec(ActX);
          if GameTick and 3 = 0 then Inc(Cnt);
          if ActX = $10 then
          begin
            Par1A := 0;
            Par1B := 4;
          end;
        end;
      4:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Cnt := 0;
            Facing := 1;
          end;
          if Par19 > 0 then
          begin
            if (DifficultyLevel > 1) and (PlayerCol < ActX) and (not Crouching) then
            begin
              Spr := $7E;
              Dec(Par19);
              if Par19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(ActX + 2, ActY + $10, 0, 0, $7D);
                FireShot(ActX, ActY + $16, -1, FireType, 0);
              end;
            end
            else
            begin
              Spr := $7F;
              Dec(Par19);
              if Par19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(ActX + 6, ActY + $10, 0, 0, $7C);
                FireShot(ActX + 6, ActY + $16, 1, FireType, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Cnt);
            if (Par19 = 0) and (Cnt = 3) then
            begin
              Par19 := $20;
              Spr := $7F;
              Cnt := 0;
            end
            else
              Spr := 6;
            if Cnt = 6 then
            begin
              if EventDefs[Idx].Par16 = 0 then
              begin
                Par1B := 5;
                EventDefs[Idx].Par16 := 1;
              end
              else
              begin
                Par1B := 7;
                EventDefs[Idx].Par16 := 0;
              end;
              Par1A := 0;
              Cnt := 5;
            end;
          end;
        end;
      5:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Cnt := 0;
          end;
          Spr := 3;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            Par1A := 0;
            Par1B := 6;
            Dec(Cnt);
          end;
        end;
      6:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Cnt := 0;
            ActX := OrgX;
          end;
          Spr := 4;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            Par1A := 0;
            Par1B := 0;
            Dec(Cnt);
          end;
        end;
      7:
        begin
          Spr := 2;
          Inc(ActX);
          if GameTick and 3 = 0 then Inc(Cnt);
          if ActX = OrgX then
          begin
            Par1A := 0;
            Par1B := 0;
          end;
        end;
    end;
    QueueAnim(Spr, ActX, ActY, Cnt, 0, ActorTag);
    EventDefs[Idx].AnimFrame := Cnt;
    B_3B8C := 1;
  end;
end;

procedure SetTile(Col, Row, Tile: Integer);
begin
  with DrawQueue[DrawQueueLen] do
  begin
    SprNo := Tile;
    PosX := Col shl 3;
    PosY := Row shl 5;
    Mode := $FC;
  end;
  Inc(DrawQueueLen);
  LevelTiles^[Col][Row] := Tile;
end;

procedure SpawnTemplate(Kind, X, Y, P17, P16: Integer);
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
        AnimFrame := 0;
        Par16 := P16;
        Par17 := P17;
        Facing := 0;
        OrgX := X;
        OrgY := Y;
        ActX := OrgX;
        ActY := OrgY + $20 - AnimDefs^[WalkL].FootOfs;
        StartX := X shr 3;
        StartY := Y shr 5;
      end;
    end;
  end;
end;

procedure MoveSpawner(ActorNo: Integer);
var
  Unused, I, Spr, Frame, J, Cnt: Integer;
begin
  Unused := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    if Par19 < Hitpoints then
    begin
      Par19 := Hitpoints;
      WalkerSpawnsLeft := 0;
      for I := 0 to 2 do A_3DC0[I] := 0;
    end;
    if Hitpoints > Par19 * 2 div 3 then
    begin
      Spr := 3;
      ActX := $80;
      ActY := $E0;
      Facing := -1;
      WalkL := $1D;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorTag);
    end
    else if Hitpoints > Par19 div 3 then
    begin
      if LevelTiles^[$10][7] = $A3 then
      begin
        NewFx1($80, $E0, 1, -3, AnimDefs^[$1D].Frames[0]);
        SetTile($10, 7, $A0);
      end;
      Spr := 2;
      ActX := $95;
      ActY := $E0;
      Facing := -1;
      WalkL := $1E;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorTag);
    end
    else
    begin
      if LevelTiles^[$12][7] = $A5 then
      begin
        NewFx1($95, $E0, -1, -3, AnimDefs^[$1E].Frames[0]);
        SetTile($12, 7, $A2);
      end;
      Spr := 1;
      ActX := $82;
      ActY := $E0;
      Facing := -1;
      WalkL := $1F;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorTag);
    end;
    Frame := (GameTick and $3F) shr 3;
    QueueAnim(3, $A4, $B0, Frame, 0, 0);
    if Frame = 4 then
    begin
      Cnt := 0;
      for J := 0 to $2F do
        if (ActorUsed[J] <> 0) and (ActorTab[J].IntelType = $3D) then
        begin
          Inc(Cnt);
          Break;
        end;
      if Cnt = 0 then
      begin
        SpawnTemplate($74, $A8, $BE, ActorNo, 0);
        SpawnTemplate($74, $A8, $BE, ActorNo, 0);
        SpawnTemplate($74, $A8, $BE, ActorNo, 0);
      end;
    end;
    if Par18 = 0 then
    begin
      if (GameTick and $3F = 0) and (Random(4) = 0) then Par18 := 1;
      QueueAnim(1, $88, $83, 0, 0, 0);
    end
    else
    begin
      Frame := (Par18 - 1) shr 3;
      QueueAnim(2, $88, $83, Frame, 0, 0);
      Inc(Par18);
      if Par18 > $60 then Par18 := 0;
    end;
    if Par17 = 0 then
    begin
      if ActorHitTimer[ActorNo] > 0 then Par17 := 1;
      QueueAnim(4, $98, $8C, GameTick shr 3, 0, 0);
    end
    else
    begin
      with DrawQueue[DrawQueueLen] do
      begin
        SprNo := $F0;
        PosX := AnimDefs^[4].OffX[0] + $98;
        PosY := AnimDefs^[4].OffY[0] + $8C;
        Mode := 0;
        Attr := 0;
      end;
      Inc(DrawQueueLen);
      Inc(Par17);
      if Par17 > $F then Par17 := 0;
    end;
    B_3B8C := 1;
  end;
end;

procedure MoveHomingActor(ActorNo: Integer);
var
  Pad: array[0..3] of Integer;
  Dx, Dy, Tx, Ty: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if Par1B = 0 then
    begin
      if Hitpoints > 1 then Hitpoints := 1;
      OrgX := ActX shl 2;
      Dx := PlayerX - OrgX;
      Dy := PlayerY - ActY;
      if Dx > Dy then
        OrgY := Abs(Dx) + Abs(Dy) div 2
      else
        OrgY := Abs(Dy) + Abs(Dx) div 2;
      Inc(OrgY, Random($64));
      Par19 := Random($40) + $C0;
      Par1B := 1;
    end;
    if ActorTab[Par17].Hitpoints <= 0 then Hitpoints := 0;
    Tx := PlayerX - SinMul(OrgY shr 2, Par19 shl 3);
    Ty := PlayerY + 10 - CosMul(OrgY div 3, Par19 shl 2);
    Dx := Tx - OrgX;
    if Dx < 0 then
    begin
      Facing := -1;
      if DifficultyLevel <= 1 then
        Dec(OrgX)
      else
      begin
        if Dx < -2 then Dx := -2;
        if CellFree((OrgX - 2) shr 2, ActY) then
          Inc(OrgX, Dx)
        else
          Dec(OrgX);
      end;
    end
    else if Dx > 0 then
    begin
      Facing := 1;
      if DifficultyLevel <= 1 then
        Inc(OrgX)
      else
      begin
        if Dx > 2 then Dx := 2;
        if CellFree((OrgX + 2) shr 2, ActY) then
          Inc(OrgX, Dx)
        else
          Inc(OrgX);
      end;
    end;
    Dy := Ty - ActY;
    if Dy < 0 then
      Dec(ActY)
    else if Dy > 0 then
      Inc(ActY);
    Inc(Par19);
    if OrgY > $A0 then Dec(OrgY);
    ActX := OrgX shr 2;
    if Facing < 0 then
      QueueAnim(WalkL, ActX, ActY, AnimFrame, OrgX and 3, 0)
    else
      QueueAnim(WalkR, ActX, ActY, AnimFrame, OrgX and 3, 0);
    B_3B8C := 1;
  end;
end;

{ Uses Bridges[0].Pts as the 32 drop positions (Y0, Y1 = x, y), Bridges[1].Pts[].Y0 as their phases and
  Bridges[0].Y as the base row; the bridge table is idle while this actor lives. }
procedure MoveCurtainBoss(ActorNo: Integer);
var
  Step, I: Integer;
  Pad: array[0..4] of Integer;
  Px, Ph: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if Par19 = 0 then
    begin
      for I := 0 to DifficultyLevel + 2 do
        SpawnTemplate($74, ActX, ActY, ActorNo, Longint(I shl 8) div (DifficultyLevel + 3));
      FillChar(Bridges[0].Pts, $80, 0);
      OrgX := ActX shl 2;
      OrgY := 0;
      Par19 := 1;
    end;
    case Par1B of
      0:
        begin
          OrgX := StartX shl 5 + SinMul($A0, GameTick);
          Par18 := SinMul($14, GameTick) + $3C;
          if ActY + $22 > WaterLevel then
            Dec(ActY)
          else if ActY + $24 < WaterLevel then
            Inc(ActY);
          QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div $C, (OrgX + $B) and 3, ActorTag);
          Inc(OrgY);
          if OrgY >= $100 then
          begin
            Par1B := 1;
            Par1A := 0;
            OrgY := 0;
          end;
        end;
      1:
        begin
          if Par1A = 0 then
          begin
            Par1A := 1;
            Par17 := $C0;
            for I := 0 to $1F do
              with Bridges[0].Pts[I] do
              begin
                Y0 := I shl 7 + Random($50);
                Y1 := Random($C) + $E;
              end;
            for I := 0 to $1F do
              with Bridges[1].Pts[I] do
                Y0 := I shl 1 + (-100);
          end;
          if OrgY < $384 then
          begin
            if Par17 > $10 then Dec(Par17);
            Par18 := SinMul($14, GameTick) + $3C;
            if ActY + $22 > WaterLevel then
              Dec(ActY)
            else if ActY + $24 < WaterLevel then
              Inc(ActY);
            Step := Par17 shr 4;
            QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div Step, (OrgX + $B) and 3, ActorTag);
            Step := $E - Step;
            if (Step > 8) and (PlayerX > OrgX - $78) and (PlayerX < OrgX + $78) and (PlayerY > WaterLevel) then
              if PlayerX < OrgX then
                Inc(PlayerX)
              else if PlayerX > OrgX then
                Dec(PlayerX);
            Bridges[0].Y := ActorTab[ActorNo].ActY + $2E + 6 + $40;
            for I := 0 to $1F do
              with Bridges[0].Pts[I] do
              begin
                Dec(Y0, Step);
                with Bridges[1].Pts[I] do
                begin
                  Inc(Y0);
                  if Y0 > $3F then Y0 := 0;
                  Ph := Y0;
                end;
                Px := OrgX + $13 + SinMul(Y1 - Ph shr 3, Y0 shl 1);
                QueueAnim(2, Px shr 2, Integer(Bridges[0].Y) - Ph, 0, Px and 3, 0);
              end;
          end
          else
          begin
            if Par17 < $C0 then Inc(Par17);
            Par18 := SinMul($14, GameTick) + $3C;
            if ActY + $22 > WaterLevel then
              Dec(ActY)
            else if ActY + $24 < WaterLevel then
              Inc(ActY);
            Step := Par17 shr 4;
            QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div Step, (OrgX + $B) and 3, ActorTag);
            Step := $E - Step;
            Bridges[0].Y := ActorTab[ActorNo].ActY + $2E + 6 + $40;
            for I := 0 to $1F do
              if Bridges[1].Pts[I].Y0 < $3F then
                with Bridges[0].Pts[I] do
                begin
                  Dec(Y0, Step);
                  Bridges[1].Pts[I].Y0 := (Bridges[1].Pts[I].Y0 + 1) and $3F;
                  Ph := Bridges[1].Pts[I].Y0;
                  Px := OrgX + $13 + SinMul(Y1 - Ph shr 3, Y0 shl 1);
                  QueueAnim(2, Px shr 2, Bridges[0].Y - Ph, 0, Px and 3, 0);
                end;
          end;
          Inc(OrgY);
          if OrgY >= $400 then
          begin
            Par1B := 0;
            Par1A := 0;
            Par17 := 8;
            OrgY := 0;
          end;
        end;
    end;
    ActX := OrgX shr 2;
    QueueAnim(WalkL, ActX, ActY, GameTick shr 3, OrgX and 3, ActorTag);
    B_3B8C := 1;
  end;
end;

procedure MoveFallActor(ActorNo: Integer);
var
  Px, I, Ang: Integer;
begin
  with ActorTab[ActorNo] do
    if Par19 = 1 then
    begin
      Inc(Par18, FrameParity);
      if Par18 > 0 then
        for I := 0 to Par18 - 1 do
          if CellFree(ActX, ActY + $A) then
            Inc(ActY)
          else
            Break;
      if Random($A) < 3 then SpawnActor($12, ActX + 2, ActY - $14, 0);
      QueueAnim(WalkL, ActX, ActY, 0, OrgX and 3, 0);
      B_3B8C := 1;
    end
    else
    begin
      if (ActorTab[Par17].Hitpoints <= 0) and (Hitpoints > 0) then
      begin
        Hitpoints := 0;
        Modifier := 7;
        Par18 := 0;
        Par19 := 1;
      end;
      Facing := ActorTab[Par17].Facing;
      Ang := Par16 * 4 + (DifficultyLevel + 2) * (GameTick * Facing);
      Px := ActorTab[Par17].OrgX + $E + SinMul(ActorTab[Par17].Par18, Ang);
      ActY := ActorTab[Par17].ActY + $E + CosMul(ActorTab[Par17].Par18, Ang);
      ActX := Px shr 2;
      QueueAnim(WalkL, ActX, ActY, 0, Px and 3, 0);
      OrgX := Px;
      B_3B8C := 1;
    end;
end;

procedure ClearActors;
var
  I: Integer;
begin
  for I := 0 to $2F do
    if ActorUsed[I] <> 0 then
      with ActorTab[I] do
        if IntelType = $15 then
        begin
          SavedBlockUsed[Par1B] := 0;
          BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
          LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
        end
        else if IntelType = $1C then
          ReleaseBridge(I);
  FillBytes(EventSpawned^, $4000, 0);
  FillBytes(ActorUsed, $2F, 0);
end;


procedure UpdateActors;
label
  Animate, Drawn,
  Kind00, Kind01, Kind02, Kind03, Kind04, Kind06, Kind07, Kind08, Kind0B, Kind0C,
  Kind0D, Kind0E, Kind0F, Kind10, Kind14, Kind15, Kind16, Kind18, Kind1A, Kind1B,
  Kind1C, Kind1D, Kind1E, Kind1F, Kind20, Kind21, Kind22, Kind23, Kind24, Kind27,
  Kind29, Kind2A, Kind2B, Kind2C, Kind2E, Kind2F, Kind30, Kind31, Kind32, Kind33,
  Kind34, Kind35, Kind36, Kind37, Kind38, Kind39, Kind3A, Kind3B, Kind3C, Kind3D,
  Kind3E, Kind3F;
var
  I: Word;
  FireAt, Roll: Integer;
  Spare1: Integer;  { unreferenced; keeps the frame layout }
  Px, Py: Integer;
  Spare2: array[1..6] of Integer;  { unreferenced; keeps the frame layout }
  Ammo, Hgt, Spr: Integer;
  Kind: Word;
begin
  BossHitGuard := 0;
  BossEnergy := 0;
  EnemyInRange := False;
  OnBridge := False;
  ActorsThisFrame := 0;
  PlatformDX := 0;
  PlatformDY := 0;
  for I := 0 to $2F do
    if ActorUsed[I] <> 0 then
      with ActorTab[I] do
      begin
        PlatformPhaseDX := 0;
        Inc(ActorsThisFrame);
        B_3B8C := 0;
        ActorShift := 0;
        ActorTag := Tint;
        if ActorHitTimer[I] > 0 then Inc(ActorTag, ActorHitTimer[I]);
        if IntelType = $3C then
        begin
          if Hitpoints > 0 then
          begin
            BossActorNo := I;
            BossEnergy := Hitpoints;
            goto Kind3C;
          end;
          if LevelTiles^[19][6] = $9C then
          begin
            SetTile($14, 5, $6E);
            SetTile($15, 5, $36);
            SetTile($13, 6, $AA);
            SetTile($14, 6, $AB);
            SetTile($15, 6, $AC);
            SetTile($11, 7, $A1);
            PlayerCol := $88;
            PlayerX := PlayerCol shl 2;
            PlayerY := $100;
          end;
          if BossDeathTimer > $50 then
          begin
            with DrawQueue[DrawQueueLen] do
            begin
              SprNo := $F0;
              PosX := AnimDefs^[4].OffX[0] + $98;
              PosY := AnimDefs^[4].OffY[0] + $8C;
              Mode := 0;
              Attr := 0;
            end;
            Inc(DrawQueueLen);
            ActX := $98;
          end
          else
          begin
            Dec(ActX);
            if ActX >= -10 then QueueAnim(6, ActX, $8C, GameTick shr 2, 0, 0);
          end;
          if ActX <= $7C then
          begin
            if ActX > -20 then QueueAnim(5, ActX + $C, $83, GameTick shr 2, 0, 0);
          end
          else
            QueueAnim(1, $88, $83, 0, 0, 0);
          if BossDeathTimer > $5A then
          begin
            SpawnSpark(Random($10) + $98, Random($20) + $C0, 8, 0);
            SpawnSpark(Random($10) + $98, Random($20) + $C0, $79, 0);
          end;
          if GameTick and 3 = 0 then
          begin
            Dec(BossDeathTimer);
            if BossDeathTimer = 0 then
            begin
              ClearActors;
              BossDeathTimer := -10;
              Inc(EnemiesKilled);
              Inc(PlayerScore, Score);
              PlaySfxPan(Sample, ActX - ScrollCol);
              StartLevelEnd(ScrollY, ScrollX);
              ActorUsed[I] := 0;
              EventSpawned^[StartX][StartY] := 2;
            end;
          end;
          Break;
        end;
        if Modifier = 8 then
        begin
          if Hitpoints <= 0 then
          begin
            if Facing < 0 then
              with AnimDefs^[WalkL] do
              begin
                AnimFrame := AnimFrame mod Count;
                Spr := Frames[AnimFrame];
                Hgt := FootOfs;
              end
            else
              with AnimDefs^[WalkR] do
              begin
                AnimFrame := AnimFrame mod Count;
                Spr := Frames[AnimFrame];
                Hgt := FootOfs;
              end;
            IdleTimer := 0;
            if FrameParity <> 0 then
            begin
              Dec(BossDeathTimer);
              if BossDeathTimer = 0 then
              begin
                if Facing < 0 then AnimTimer := WalkL else AnimTimer := WalkR;
                FxSlots[0].Anim := 0;
                FxSlots[1].Anim := 0;
                NewFx4(ActX, ActY, 0, -10, AnimTimer);
                ClearActors;
                BossDeathTimer := -10;
                Inc(EnemiesKilled);
                Inc(PlayerScore, Score);
                PlaySfxPan(Sample, ActX - ScrollCol);
                StartLevelEnd(ActY - $64, ActX shl 2 - $94);
                ActorUsed[I] := 0;
                EventSpawned^[StartX][StartY] := 2;
              end;
            end;
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + Hgt) then Inc(ActY, FrameParity);
            if (CamMode = 0) and Odd(GameTick shr 2) then
            begin
              if Facing < 0 then
                QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, 0)
              else
                QueueAnim(WalkR, ActX, ActY, AnimFrame, 0, 0);
              if Spr <> 0 then
              begin
                ShakeX := Random(8) + (-4);
                ShakeY := Random(8) + (-4);
                Roll := Random(3);
                case Roll of
                  0: SpawnSpark(ActX - 3 + Random(FrameWidth[Spr]), ActY - 8 + Random(FrameHeight[Spr]), DeathSparkAnim, $80);
                  1: NewFx0(ActX - 3 + Random(FrameWidth[Spr]), ActY - 8 + Random(FrameHeight[Spr]), 2 - Random(5),
                       3 - Random(10), LevelSparkAnim);
                  2: SpawnSpark(ActX + Random(FrameWidth[Spr]), ActY + Random(FrameHeight[Spr]), $7A, $80);
                end;
              end;
            end;
            Continue;
          end;
          BossActorNo := I;
          BossEnergy := Hitpoints;
        end;
        Inc(MoveTimer);
        if (ExtraShotY - $10 < ActY) and (ExtraShotY + $20 + $10 > ActY) and
          ((FacingRight and (ExtraShotX < ActX)) or ((not FacingRight) and (ExtraShotX > ActX))) and
          (Modifier in [0, 8, $15]) then
          EnemyInRange := True;
        if (Modifier = 6) and (PlatformActor = I) then
        begin
          PlatformDX := ActX;
          PlatformDY := ActY;
        end;
        if (FireSpeed > 0) and (ActorTab[I].IntelType <> 8) then
        begin
          Inc(FireTimer);
          Ammo := EventDefs[ActorTab[I].Idx].Shots;
          if FireTimer >= FireSpeed then
            if (Ammo = 0) or ((Ammo <> 0) and (ActorTab[I].Shots > 0)) then
            begin
              Dec(ActorTab[I].Shots);
              if FireTimer = FireSpeed then AnimFrame := 0;
              if Facing < 0 then
              begin
                if WalkL <> FireL then
                begin
                  if (IntelType <> $15) and (IntelType <> $1C) then
                  begin
                    Inc(AnimTimer);
                    if AnimTimer > AnimSpeed then
                    begin
                      Inc(AnimFrame);
                      AnimTimer := 0;
                    end;
                    if AnimDefs^[FireL].Count <= AnimFrame then
                    begin
                      AnimFrame := 0;
                      FireTimer := 0;
                      goto Animate;
                    end;
                    FireAt := AnimDefs^[FireL].Count - 2;
                    if FireAt < 0 then FireAt := 0;
                    if AnimFrame = FireAt then
                    begin
                      FireShot(AnimDefs^[FireL].HotX + ActX, AnimDefs^[FireL].HotY + ActY, Facing, FireType, 0);
                      Inc(AnimFrame);
                    end;
                    QueueAnim(FireL, ActX, ActY, AnimFrame, 0, ActorTag);
                    B_3B8C := 1;
                    goto Drawn;
                  end;
                end
                else
                begin
                  FireShot(AnimDefs^[WalkL].HotX + ActX, AnimDefs^[WalkL].HotY + ActY, Facing, FireType, 0);
                  FireTimer := 0;
                end;
              end
              else
              begin
                if WalkR <> FireR then
                begin
                  if (IntelType <> $15) and (IntelType <> $1C) then
                  begin
                    Inc(AnimTimer);
                    if AnimTimer > AnimSpeed then
                    begin
                      Inc(AnimFrame);
                      AnimTimer := 0;
                    end;
                    if AnimDefs^[FireR].Count <= AnimFrame then
                    begin
                      AnimFrame := 0;
                      FireTimer := 0;
                      goto Animate;
                    end;
                    FireAt := AnimDefs^[FireR].Count - 2;
                    if FireAt < 0 then FireAt := 0;
                    if AnimFrame = FireAt then
                    begin
                      FireShot(AnimDefs^[FireR].HotX + ActX, AnimDefs^[FireR].HotY + ActY, Facing, FireType, 0);
                      Inc(AnimFrame);
                    end;
                    QueueAnim(FireR, ActX, ActY, AnimFrame, 0, ActorTag);
                    B_3B8C := 1;
                    goto Drawn;
                  end;
                end
                else
                begin
                  FireShot(AnimDefs^[WalkR].HotX + ActX, AnimDefs^[WalkR].HotY + ActY, Facing, FireType, 0);
                  FireTimer := 0;
                end;
              end;
            end;
        end;
      Animate:
        Inc(AnimTimer);
        if AnimTimer > AnimSpeed then
        begin
          AnimTimer := 0;
          Inc(AnimFrame);
        end;
        if (IntelType = $1A) and (AnimDefs^[Par16].Count <= AnimFrame) then
        begin
          WalkL := WalkR;
          AnimFrame := 1;
          Par17 := 0;
        end;
        if Facing < 0 then
          with AnimDefs^[WalkL] do
          begin
            AnimFrame := AnimFrame mod Count;
            Spr := Frames[AnimFrame];
            Hgt := FootOfs;
          end
        else
          with AnimDefs^[WalkR] do
          begin
            AnimFrame := AnimFrame mod Count;
            Spr := Frames[AnimFrame];
            Hgt := FootOfs;
          end;
        Kind := IntelType;
        asm  { jump table on the actor kind; the arms below end with goto Drawn }
          mov bx, Kind
          cmp bx, 3Fh
          jbe @Dispatch
          jmp Drawn
        @Dispatch:
          mov bx, Kind
          add bx, bx
          jmp word ptr cs:@Table[bx]
        @Table:
          dw Kind00, Kind01, Kind02, Kind03, Kind04, Drawn, Kind06, Kind07
          dw Kind08, Drawn, Drawn, Kind0B, Kind0C, Kind0D, Kind0E, Kind0F
          dw Kind10, Drawn, Drawn, Drawn, Kind14, Kind15, Kind16, Drawn
          dw Kind18, Kind15, Kind1A, Kind1B, Kind1C, Kind1D, Kind1E, Kind1F
          dw Kind20, Kind21, Kind22, Kind23, Kind24, Drawn, Drawn, Kind27
          dw Drawn, Kind29, Kind2A, Kind2B, Kind2C, Drawn, Kind2E, Kind2F
          dw Kind30, Kind31, Kind32, Kind33, Kind34, Kind35, Kind36, Kind37
          dw Kind38, Kind39, Kind3A, Kind3B, Kind3C, Kind3D, Kind3E, Kind3F
        end;
      Kind00:
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        goto Drawn;
      Kind01:
        if MoveTimer > MoveDelay then
        begin
          Inc(ActY);
          if (Par16 > 0) and (ScrollY + $A7 < ActY) then ActY := ScrollY;
          MoveTimer := 0;
        end;
        goto Drawn;
      Kind02:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(ActX - 1, ActY + 2 + Hgt shr 1) and not CellFree(ActX - 1, ActY + 2 + Hgt) and (ActX > 1) then
              Dec(ActX)
            else
              Facing := 1;
          end
          else if CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt shr 1) and
            not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt) and
            (ActX < $FA6) then
            Inc(ActX)
          else
            Facing := -1;
        end;
        goto Drawn;
      Kind03:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if PlayerCol + $A < ActX then
          begin
            if CellFree(ActX - 1, ActY + Hgt shr 1) and not CellFree(ActX - 1, ActY + Hgt + 2) and (ActX > 1) then
            begin
              Dec(ActX);
              Facing := -1;
            end;
          end
          else if ActX + $A < PlayerCol then
            if CellFree(FrameWidth[Spr] + ActX, ActY + Hgt shr 1) and not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt) and
              (ActX < $FA6) then
            begin
              Inc(ActX);
              Facing := 1;
            end;
        end;
        goto Drawn;
      Kind04:
        if Par16 > 0 then
        begin
          if Par16 = 1 then Inc(ActX, Facing);
          Inc(Par16, FrameParity);
          if Par16 > 3 then Par16 := 3;
          Inc(ActY, Par16);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then Par16 := 0;
        end;
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then
            begin
              if Par16 = 0 then Par16 := 1;
            end
            else
            begin
              Par16 := 0;
              if CellFree(ActX, ActY + Hgt shr 1) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then
          begin
            if Par16 = 0 then Par16 := 1;
          end
          else
          begin
            Par16 := 0;
            if CellFree(FrameWidth[Spr] + ActX, ActY + Hgt shr 1) and (ActX < $FA6) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end;
        goto Drawn;
      Kind06:
        if (MoveTimer > MoveDelay) or (Par1B < 2) or (Par1B > Paths[Par16][0]) then
        begin
          MoveTimer := 0;
          Px := ActX;
          Py := ActY;
          if Par1B >= Paths[Par16][0] then
            Par1B := 2
          else if Par1B < 2 then
            Par1B := 2
          else
            Inc(Par1B);
          ActX := ActorTab[I].OrgX + ShortInt(Paths[Par16][Par1B] shr 8);
          ActY := ActorTab[I].OrgY + ShortInt(Paths[Par16][Par1B] and $FF);
          if ActX > Px then
            Facing := 1
          else if ActX < Px then
            Facing := -1;
        end;
        goto Drawn;
      Kind07:
        MovePathActor(I);
        goto Drawn;
      Kind08:
        Inc(FireTimer);
        if FireTimer > FireSpeed then FireTimer := 0;
        if Facing < 0 then
          Facing := ShotAim(AnimDefs^[WalkL].HotX + ActX, AnimDefs^[WalkL].HotY + ActY, Facing, FireType, Boolean(FireTimer))
        else
          Facing := ShotAim(AnimDefs^[WalkR].HotX + ActX, AnimDefs^[WalkR].HotY + ActY, Facing, FireType, Boolean(FireTimer));
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          ActX := ActX + Facing;
        end;
        goto Drawn;
      Kind0B:
        if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then
          Par16 := 1
        else
          Par16 := 0;
        if Par16 > 0 then
        begin
          Inc(Par16, FrameParity);
          if Par16 > 3 then Par16 := 3;
          Inc(ActY, Par16);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then Par16 := 0;
        end
        else if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        goto Drawn;
      Kind0C:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(ActX - 1, ActY + Hgt shr 1) then
            begin
              if ActX > 1 then Dec(ActX);
            end
            else
              Facing := 1;
          end
          else if CellFree(FrameWidth[Spr] + ActX + 1, ActY + Hgt shr 1) then
          begin
            if FrameWidth[Spr] + ActX < $7AF then Inc(ActX);
          end
          else
            Facing := -1;
        end;
        goto Drawn;
      Kind0D:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(ActX + 4, ActY - 1) and (ActY > 1) then
              Dec(ActY)
            else
              Facing := 1;
          end
          else if CellFree(ActX + 4, ActY + Hgt + 1) and (ActY + Hgt < $7FF) then
            Inc(ActY)
          else
            Facing := -1;
        end;
        goto Drawn;
      Kind0E:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            Dec(ActX);
            Inc(Par1B);
            if Par1B > Par16 then
            begin
              ActX := ActorTab[I].OrgX - EventDefs[ActorTab[I].Idx].Par16;
              Par16 := EventDefs[ActorTab[I].Idx].Par16 shl 1;
              Par1B := 0;
              Facing := 1;
            end;
          end
          else
          begin
            Inc(ActX);
            Inc(Par1B);
            if Par1B > Par16 then
            begin
              ActX := ActorTab[I].OrgX + EventDefs[ActorTab[I].Idx].Par16;
              Par16 := EventDefs[ActorTab[I].Idx].Par16 shl 1;
              Par1B := 0;
              Facing := -1;
            end;
          end;
        end;
        goto Drawn;
      Kind0F:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if ActY > PlayerY then
          begin
            if CellFree(ActX + 3, ActY - 1) and (ActY > 1) then Dec(ActY);
          end
          else if ActY < PlayerY then
            if CellFree(ActX + 3, ActY + Hgt + 1) and (ActY + Hgt < $7FF) then Inc(ActY);
        end;
        if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 1;
        goto Drawn;
      Kind10:
        if MoveTimer > MoveDelay then
        begin
          Inc(ActX, Facing);
          if (ActX > ScrollCol + $9F) or (ActX + $50 < ScrollCol) then
          begin
            ActorUsed[I] := 0;
            EventSpawned^[StartX][StartY] := 0;
          end;
          MoveTimer := 0;
        end;
        goto Drawn;
      Kind14:
        if MoveTimer > MoveDelay then MoveTimer := 0;
        goto Drawn;
      Kind15:
        B_3B8C := 1;
        goto Drawn;
      Kind16:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          FireShot(ActX - 8 + Random($40), ScrollY + 4, 0, FireType, 0);
        end;
        Inc(ActY, 4);
        if ScrollY + $A7 < ActY then
        begin
          ActX := Random($40) + OrgX;
          ActY := OrgY;
        end;
        goto Drawn;
      Kind18:
        if (MoveTimer > MoveDelay) and (Par1B = 0) then
        begin
          MoveTimer := 0;
          if CellFree(ActX + 1, ActY + Hgt) then Inc(ActY, 2);
          if Ticks and $7F = 0 then Inc(MoveDelay);
          if Facing = -1 then
          begin
            if CellFree(ActX, ActY + 6) then
              Dec(ActX)
            else
            begin
              Dec(ActY, 4);
              Facing := 1;
            end;
          end
          else if Facing = 1 then
            if CellFree(ActX + 2, ActY + 6) then
              Inc(ActX)
            else
            begin
              Dec(ActY, 4);
              Facing := -1;
            end;
        end;
        goto Drawn;
      Kind1A:
        if Par17 = 1 then
          WalkL := Par16
        else
          WalkL := WalkR;
        goto Drawn;
      Kind1B:
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        Py := ActY;
        if (WaterLevel > ScrollY) and (ScrollY + $A7 > WaterLevel) then
        begin
          ActY := WaterLevel - Hgt;
          if ActY > Py then
            ActY := Py + 1
          else if ActY < Py then
            ActY := Py - 1;
          if not CellFree(ActX, ActY + Hgt) then ActY := Py;
        end
        else
          ActY := OrgY + $20 - Hgt;
        goto Drawn;
      Kind1C:
        UpdateBridge(I);
        B_3B8C := 1;
        goto Drawn;
      Kind1D:
        MoveSwingC(I);
        goto Drawn;
      Kind1E:
        MoveSwingD(I);
        goto Drawn;
      Kind1F:
        MoveSwingA(I);
        goto Drawn;
      Kind20:
        MoveSwingB(I);
        goto Drawn;
      Kind21:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if (PlayerCol - $B > ActX) and FacingRight then
          begin
            Inc(ActX);
            Facing := 1;
            if PlayerY - $20 > ActY then
              Inc(ActY)
            else if PlayerY + $20 < ActY then
              Dec(ActY);
          end
          else if (PlayerCol + $A < ActX) and (not FacingRight) then
          begin
            Dec(ActX);
            Facing := -1;
            if PlayerY - $20 > ActY then
              Inc(ActY)
            else if PlayerY + $20 < ActY then
              Dec(ActY);
          end;
        end;
        goto Drawn;
      Kind22:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Par1A = 1 then
          begin
            PlaySfxPan(Sample, ActX - ScrollCol);
            Par1A := 0;
            Facing := -Par16;
            Par19 := 0;
          end;
        end;
        Inc(Par19);
        if Par19 and 3 = 0 then Inc(Facing);
        if Facing > 5 then Facing := 5;
        Inc(ActY, Facing);
        if ActY >= OrgY then
        begin
          ActY := OrgY;
          if Par17 > 0 then
            Dec(Par17)
          else
          begin
            Par17 := EventDefs[Idx].Par17;
            Par1A := 1;
          end;
        end;
        goto Drawn;
      Kind23:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if (PlayerCol + $A < ActX) and (not FacingRight) then
          begin
            if CellFree(ActX - 1, ActY + Hgt shr 1) and not CellFree(ActX - 1, ActY + Hgt + 2) and (ActX > 1) then
            begin
              Dec(ActX);
              Facing := -1;
            end;
          end
          else if (ActX + $A < PlayerCol) and FacingRight then
            if CellFree(FrameWidth[Spr] + ActX, ActY + Hgt shr 1) and not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt) and
              (ActX < $FA6) then
            begin
              Inc(ActX);
              Facing := 1;
            end;
        end;
        goto Drawn;
      Kind24:
        if Par16 > 0 then
        begin
          if Par16 = 1 then Inc(ActX, Facing);
          Inc(Par16, FrameParity);
          if Par16 > 3 then Par16 := 3;
          Inc(ActY, Par16);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then Par16 := 0;
        end;
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then
            begin
              if Par16 = 0 then Par16 := 1;
            end
            else
            begin
              if PlayerCol - $1E > ActX then Facing := 1;
              Par16 := 0;
              if CellFree(ActX, ActY + Hgt shr 1) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then
          begin
            if Par16 = 0 then Par16 := 1;
          end
          else
          begin
            if PlayerCol + $1E < ActX then Facing := -1;
            Par16 := 0;
            if CellFree(FrameWidth[Spr] + ActX, ActY + Hgt shr 1) and (ActX < $FA6) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end;
        goto Drawn;
      Kind27:
        if ((Modifier = 6) and OnPlatform and (PlatformActor = I)) or ((PlayerCol - 4 < ActX) and (PlayerCol + 8 > ActX)) then
        begin
          if Par17 >= Par16 then
          begin
            if Par17 = Par16 then PlaySfxPan(Sample, ActX - ScrollCol);
            if FrameParity <> 0 then
            begin
              Inc(Par18);
              if Par18 > 6 then Par18 := 6;
            end;
            Inc(ActY, Par18);
          end
          else
            Inc(Par17);
        end
        else
          Par17 := 0;
        goto Drawn;
      Kind29:
        MoveDropActor(I, Spr, Hgt);
        goto Drawn;
      Kind2A:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := B_E42A + ScrollX and 3;
          PosX := ActX;
          PosY := ActY - 2;
          Mode := $FA;
          Attr := ActorTag;
        end;
        Inc(DrawQueueLen);
        B_3B8C := 1;
        goto Drawn;
      Kind2B:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := B_E42A + ScrollX and 3;
          PosX := ActX;
          PosY := ActY - 2;
          Mode := $F9;
          Attr := ActorTag;
        end;
        Inc(DrawQueueLen);
        B_3B8C := 1;
        goto Drawn;
      Kind2C:
        MoveBoss(I);
        goto Drawn;
      Kind2E:
        MoveStateActor(I, ActorTag);
        goto Drawn;
      Kind2F:
        if Facing < 0 then
        begin
          if CellFree(ActX - AnimDefs^[WalkL].OffX[Spr] - 1, ActY) then
            Dec(ActX)
          else
            ActorUsed[I] := 0;
        end
        else if CellFree(FrameWidth[Spr] + ActX + 1, ActY) then
          Inc(ActX)
        else
          ActorUsed[I] := 0;
        if CellFree(ActX, ActY + Hgt + 4) then
        begin
          Inc(ActY, 4);
          if Facing < 0 then
            QueueAnim(FireL and $7F, ActX, ActY, AnimFrame, ActorShift, ActorTag)
          else
            QueueAnim(FireR and $7F, ActX, ActY, AnimFrame, ActorShift, ActorTag);
          B_3B8C := 1;
        end;
        goto Drawn;
      Kind30:
        MoveWalkActor(I);
        goto Drawn;
      Kind31:
        StepSideways(Spr, Hgt, I);
        goto Drawn;
      Kind32:
        if Par1B = 0 then
        begin
          Par1B := 1;
          Par1A := $F8;
          Par16 := $F8;
        end;
        if (FrameParity <> 0) and (ShortInt(Par16) < 8) then Inc(Par16);
        Inc(ActY, ShortInt(Par16));
        if not CellFree(ActX + 4, ActY) then
        begin
          Inc(Par1A);
          Par16 := Par1A;
          Par19 := 2;
        end;
        if Facing < 0 then
        begin
          Dec(ActX, FrameParity + 1);
          if not CellFree(ActX, ActY - $14) then
          begin
            Par18 := 2;
            ActorUsed[I] := 0;
            SpawnSpark(ActX, ActY, DeathSparkL, 0);
          end;
        end
        else
        begin
          Inc(ActX, FrameParity + 1);
          if not CellFree(ActX + 6, ActY - $14) then
          begin
            Par18 := 2;
            ActorUsed[I] := 0;
            SpawnSpark(ActX, ActY, DeathSparkL, 0);
          end;
        end;
        if Par18 > 0 then
        begin
          Dec(Par18);
          ShakeX := Random($11) + (-8);
        end;
        if Par19 > 0 then
        begin
          Dec(Par19);
          ShakeY := Random($11) + (-8);
        end;
        goto Drawn;
      Kind33:
        MoveFlyActor(Hgt, I);
        goto Drawn;
      Kind34:
        MoveShuttleActor(I, Hgt);
        goto Drawn;
      Kind35:
        if ActY + Hgt - 3 > WaterLevel then
        begin
          if MoveTimer > MoveDelay then
          begin
            MoveTimer := 0;
            if Facing = -1 then
            begin
              if CellFree(ActX - 1, ActY + 2 + Hgt shr 1) and not CellFree(ActX - 1, ActY + 2 + Hgt) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end
            else if CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt shr 1) and
              not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Hgt) and
              (ActX < $FA6) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end
        else
        begin
          if Facing < 0 then
            QueueAnim(Par16, ActX, ActY, AnimFrame, ActorShift, ActorTag)
          else
            QueueAnim(Par17, ActX, ActY, AnimFrame, ActorShift, ActorTag);
          B_3B8C := 1;
        end;
        goto Drawn;
      Kind36:
        if ActY + Hgt - 3 > WaterLevel then
        begin
          if (MoveTimer > MoveDelay) or (Par1B < 2) or (Par1B > Paths[Par18][0]) then
          begin
            MoveTimer := 0;
            Px := ActX;
            Py := ActY;
            if Par1B >= Paths[Par18][0] then
              Par1B := 2
            else if Par1B < 2 then
              Par1B := 2
            else
              Inc(Par1B);
            ActX := ActorTab[I].OrgX + ShortInt(Paths[Par18][Par1B] shr 8);
            ActY := ActorTab[I].OrgY + ShortInt(Paths[Par18][Par1B] and $FF);
            if ActY < WaterLevel then ActY := WaterLevel;
            if ActX > Px then
              Facing := 1
            else if ActX < Px then
              Facing := -1;
          end;
        end
        else
        begin
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Hgt) then Inc(ActY);
          if Facing < 0 then
            QueueAnim(Par16, ActX, ActY, AnimFrame, ActorShift, ActorTag)
          else
            QueueAnim(Par17, ActX, ActY, AnimFrame, ActorShift, ActorTag);
          B_3B8C := 1;
        end;
        goto Drawn;
      Kind37:
        if Par17 < Par16 then
          Inc(Par17)
        else
        begin
          Par17 := 0;
          if ActX < PlayerCol then
            Facing := 1
          else if ActX > PlayerCol then
            Facing := -1
          else
            Facing := 0;
        end;
        goto Drawn;
      Kind38:
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        if Par17 = $FF then
        begin
          Dec(Par1B);
          if Par1B = 0 then Par17 := 0;
        end
        else if Par17 = 0 then
        begin
          if ((PlayerCol + 3) shr 2 = (FrameWidth[Spr] shr 1 + ActX) shr 2) and (ActY - $40 < PlayerY) and
            (PlayerY < ActY) then
          begin
            if PlayerCol > ActX then
              Dec(PlayerCol)
            else if PlayerCol < ActX then
              Inc(PlayerCol);
            HeroSpeedX := 0;
            if PlayerY < ActY then
              if PlayerY + Par18 > ActY then
              begin
                Par17 := Par16;
                PlayerY := ActY;
              end
              else
              begin
                Inc(PlayerY, 3);
                HeroSpeedY := 2;
              end;
          end;
        end
        else
        begin
          PlayerY := ActY;
          PlayerCol := ActX;
          HeroSpeedX := 0;
          HeroSpeedY := 0;
          Dec(Par17);
          if Par17 = 0 then
          begin
            Par17 := $FF;
            Par1B := $C8;
            PlayerY := ActY - 6;
            PlayerVy := -15;
            JumpActive := False;
            KnockedBack := False;
            IdleTimer := 0;
            PlaySfx(Sample);
          end;
        end;
        goto Drawn;
      Kind39:
        if ActY + Hgt < WaterLevel then
        begin
          FireTimer := 0;
          B_3B8C := 1;
        end
        else
        begin
          if ActX < PlayerCol then
            Facing := 1
          else if ActX > PlayerCol then
            Facing := -1
          else
            Facing := 0;
          Inc(Par1B);
          if EventDefs[Idx].FireSpeed < Par1B then
          begin
            if FrameParity <> 0 then
              FireTimer := FireSpeed + 2
            else
              FireTimer := 0;
            if Par1B > EventDefs[Idx].FireSpeed + Par16 then Par1B := 0;
          end
          else
            FireTimer := 0;
        end;
        goto Drawn;
      Kind3A:
        if Par16 = 0 then
        begin
          OrgX := ActX shl 2;
          Par16 := 1;
        end;
        if (ActY > 0) and CellFree(OrgX shr 2, ActY - 1) then
          Dec(ActY)
        else if CellFree((OrgX - 1) shr 2, ActY - 1) then
        begin
          Facing := -1;
          Dec(OrgX);
          Dec(ActY);
        end
        else if CellFree((OrgX + 1) shr 2, ActY - 1) then
        begin
          Facing := 1;
          Inc(OrgX);
          Dec(ActY);
        end
        else
          ActorUsed[I] := 0;
        Px := OrgX + SinMul(8, GameTick shl 4 + I shl 7 + ActY);
        ActX := Px shr 2;
        ActorShift := Px and 3;
        if ActY < WaterLevel then ActorUsed[I] := 0;
        goto Drawn;
      Kind3B:
        MoveGunner(I);
        goto Drawn;
      Kind3C:
        MoveSpawner(I);
        goto Drawn;
      Kind3D:
        MoveHomingActor(I);
        goto Drawn;
      Kind3E:
        MoveCurtainBoss(I);
        goto Drawn;
      Kind3F:
        MoveFallActor(I);
      Drawn:
        if (B_E429 < 3) or (Modifier <> 8) then
        begin
          if Modifier = 6 then
          begin
            if PlatformActor = I then
            begin
              PlatformDX := (ActX - PlatformDX) shl 2 + PlatformPhaseDX;
              PlatformDY := ActY - PlatformDY;
            end;
            with ActorTab[I] do
              if (ActX + $78 < ScrollCol) or (ActY + $C0 < ScrollY) or (ActX > ScrollCol + $C8) or (ScrollY + $180 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $1E then
          begin
            with ActorTab[I] do
              if (ActX + $20 < ScrollCol) or (ActY + $60 < ScrollY) or (ActX > ScrollCol + $68) or (ScrollY + $120 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $14 then
          begin
            with ActorTab[I] do
              if (ActX + $30 < ScrollCol) or (ActY + $80 < ScrollY) or (ActX > ScrollCol + $80) or (ScrollY + $120 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $A then
          begin
            with ActorTab[I] do
              if (ActX + $50 < ScrollCol) or (ActY + $A0 < ScrollY) or (ActX > ScrollCol + $A0) or (ScrollY + $140 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > 5 then
          begin
            with ActorTab[I] do
              if (ActX + $A0 < ScrollCol) or (ActY + $C0 < ScrollY) or (ActX > ScrollCol + $F0) or (ScrollY + $180 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end
          else
          begin
            with ActorTab[I] do
              if (ActX + $140 < ScrollCol) or (ActY + $140 < ScrollY) or (ActX > ScrollCol + $190) or
                (ScrollY + $200 < ActY) or
                (ActY > $7FF) or (ActX > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = $15 then
                  begin
                    SavedBlockUsed[Par1B] := 0;
                    BlockPtrs[Par1A] := SavedBlockPtr[Par1B];
                    LevelTiles^[StartX][StartY] := Par1A + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = $1C then
                    ReleaseBridge(I);
                end;
          end;
        end;
        if B_3B8C = 0 then
          if Facing < 0 then
            QueueAnim(WalkL, ActX, ActY, AnimFrame, ActorShift, ActorTag)
          else
            QueueAnim(WalkR, ActX, ActY, AnimFrame, ActorShift, ActorTag);
      end;
  ActorsPrevFrame := ActorsThisFrame;
end;

end.
