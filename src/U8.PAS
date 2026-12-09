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

procedure CalcLevelStats(A, B: Integer);
procedure StartBridge(ActorNo: Integer);
procedure ClearActors;
procedure UpdateActors;

var
  B_3B8C, B_3B8D, B_3B8E: Byte;
  Bridges: array[0..3] of BridgeRec;
  W_3DB8, W_3DBA, W_3DBC, W_3DBE: Integer;
  A_3DC0: array[0..4] of Integer;
  W_3DCA: Integer;

implementation

uses U1C, U4D, U6B, U6_2CB1, U6_3CD7, U9;

procedure CalcLevelStats(A, B: Integer);
begin
  if SoundReady and not SpeakerOnly then SongPlaying := 1;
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
    case Byte(DifficultyLevel) of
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
  if I_3E4A > 540 then
    TimeBonus := 1000
  else
    TimeBonus := I_3E4A div 60 * 100;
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
      BA := 6;
      B1B := I;
      Spr := AnimDefs^[B5].Frames[0];
      Step := B18;
      Hgt := FrameHeight[Spr];
      Used := 1;
      X := W26;
      Y := W28;
      Cur := 0;
      Last := B16 - 1;
      if Last > 31 then Last := 31;
      Delta := 512 div Last;
      Ang := 0;
      Base := W28;
      for I := 0 to Last do
        with Pts[I] do
        begin
          Y0 := Base;
          Y1 := SinMul(B17, Ang) + Y0;
          Inc(Ang, Delta);
        end;
    end;
end;

procedure ReleaseBridge(ActorNo: Integer);
begin
  Bridges[ActorTab[ActorNo].B1B].Used := 0;
end;

procedure UpdateBridge(ActorNo: Integer);
var
  Ang, Stp, Px, I, N, D: Integer;
  Hit: Boolean;
begin
  with Bridges[ActorTab[ActorNo].B1B] do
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
          OnBridge := 1;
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
          Tag2 := B_3B8E;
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
    if ShortInt(EventDefs[ActorTab[ActorNo].Idx][8]) < 0 then
    begin
      DX := SinMul(B16, B1A * 4 + (-GameTick) * B18);
      DY := CosMul(B17, B1B * 4 + (-GameTick) * B19);
    end
    else
    begin
      DX := SinMul(B16, B18 * GameTick + B1A * 4);
      DY := CosMul(B17, B19 * GameTick + B1B * 4);
    end;
    Sx := W22;
    Sy := W24;
    if DX < 0 then
    begin
      B7 := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      B7 := DX and 3;
    I_E1E4 := B7 - B1C;
    B1C := B7;
    OldX := W26;
    W26 := DX div 4 + Sx;
    W28 := Sy + DY;
    if W26 > OldX then
    begin
      B8 := 1;
      S := B6;
    end
    else
    begin
      B8 := -1;
      S := B5;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + W26;
      PosY := AnimDefs^[S].OffY[0] + W28;
      Tag1 := B7;
      Tag2 := B_3B8E;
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
    Ang := SinMul(256, B1A * 4 + GameTick * (ShortInt(EventDefs[ActorTab[ActorNo].Idx][8]) + 1));
    Sx := W22;
    Sy := W24;
    DX := SinMul(B16, Ang);
    if DX < 0 then
    begin
      B7 := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      B7 := DX and 3;
    I_E1E4 := B7 - B1C;
    B1C := B7;
    OldX := W26;
    W26 := DX div 4 + Sx;
    W28 := CosMul(B17, Ang) + Sy;
    if W26 > OldX then
    begin
      B8 := 1;
      S := B6;
    end
    else
    begin
      B8 := -1;
      S := B5;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + W26;
      PosY := AnimDefs^[S].OffY[0] + W28;
      Tag1 := B7;
      Tag2 := B_3B8E;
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
    Ang := B1A * 4 + GameTick * (ShortInt(EventDefs[ActorTab[ActorNo].Idx][8]) + 1);
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := B16;
      PosX := W22;
      PosY := W24;
      Tag2 := B_3B8E;
      Inc(DrawQueueLen);
    end;
    Phi := B19;
    for I := 1 to B18 do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Phi, Ang);
        SprNo := B17;
        Tag2 := B_3B8E;
        if DX < 0 then
        begin
          Tag1 := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Tag1 := DX and 3;
        PosX := W22 + DX div 4;
        PosY := W24 + CosMul(Phi, Ang);
        Inc(DrawQueueLen);
        Inc(Phi, B19);
      end;
    DX := SinMul(Phi, Ang);
    if DX < 0 then
    begin
      B7 := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      B7 := DX and 3;
    I_E1E4 := B7 - B1C;
    B1C := B7;
    OldX := W26;
    W26 := W22 + DX div 4;
    W28 := W24 + CosMul(Phi, Ang);
    if W26 > OldX then
    begin
      B8 := 1;
      S := B6;
    end
    else
    begin
      B8 := -1;
      S := B5;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + W26;
      PosY := AnimDefs^[S].OffY[0] + W28;
      Tag1 := B7;
      Tag2 := B_3B8E;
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
    Ang := B1A * 4 + GameTick * (ShortInt(EventDefs[ActorTab[ActorNo].Idx][8]) + 1);
    Ang := SinMul(256, Ang);
    Sx := W22;
    Sy := W24;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := B16;
      PosX := Sx;
      PosY := Sy;
      Tag2 := B_3B8E;
      Inc(DrawQueueLen);
    end;
    Phi := B19;
    for I := 1 to B18 do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Phi, Ang);
        SprNo := B17;
        Tag2 := B_3B8E;
        if DX < 0 then
        begin
          Tag1 := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Tag1 := DX and 3;
        PosX := DX div 4 + Sx;
        PosY := CosMul(Phi, Ang) + Sy;
        Inc(DrawQueueLen);
        Inc(Phi, B19);
      end;
    Cx := W26;
    Cy := W28;
    DX := SinMul(Phi, Ang);
    if DX < 0 then
    begin
      B7 := 3 - (-DX and 3);
      Dec(DX, 4);
    end
    else
      B7 := DX and 3;
    I_E1E4 := B7 - B1C;
    B1C := B7;
    OldX := W26;
    B_3B8C := 1;
    W26 := DX div 4 + Sx;
    W28 := CosMul(Phi, Ang) + Sy;
    if W26 > OldX then
    begin
      B8 := 1;
      S := B6;
    end
    else
    begin
      B8 := -1;
      S := B5;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[S].Frames[0];
      PosX := AnimDefs^[S].OffX[0] + W26;
      PosY := AnimDefs^[S].OffY[0] + W28;
      Tag1 := B7;
      Tag2 := B_3B8E;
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
    if B10 > BF then
    begin
      B10 := 0;
      Inc(B1B);
      if B1B >= Paths[B16, 0] then B1B := 2;
    end;
    Sx := W22;
    Sy := W24;
    Pos := B1B - (B17 + 2) * B1A;
    if Pos < 0 then Pos := Paths[B16, 0] + Pos;
    if Pos < 2 then Pos := 2;
    QueueAnim(B18, ShortInt(Paths[B16, Pos] shr 8) + Sx, ShortInt(Paths[B16, Pos] and $FF) + Sy, B7, 0, B_3B8E);
    for J := B17 downto 1 do
    begin
      Pos := B1B - (J + 1) * B1A;
      if Pos < 0 then Pos := Paths[B16, 0] + Pos;
      if Pos < 2 then Pos := 2;
      QueueAnim(B19, ShortInt(Paths[B16, Pos] shr 8) + Sx, ShortInt(Paths[B16, Pos] and $FF) + Sy, B7, 0, B_3B8E);
    end;
    OldX := W26;
    OldY := W28;
    W26 := ShortInt(Paths[B16, B1B] shr 8) + Sx;
    W28 := ShortInt(Paths[B16, B1B] and $FF) + Sy;
    if W26 > OldX then
      B8 := 1
    else if W26 < OldX then
      B8 := -1;
  end;
end;

procedure MoveDropActor(ActorNo, Spr, Unused: Integer);
var
  Cx, Cy, Off: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if B9 > ShortInt(EventDefs[Idx][9]) div 2 then
    begin
      Cx := CosMul(B16, B18 * 4);
      Cy := SinMul(B17, B18 * 8);
      Inc(B18);
      W26 := W22 + Cx;
      W28 := W24 + Cy;
      if B18 < $80 then
        B8 := -1
      else
        B8 := 1;
    end
    else
    begin
      if B1C and $7F <> B5 then
      begin
        if B8 < 0 then
          NewFx3(AnimDefs^[B5].DX + W26, AnimDefs^[B5].DY + W28, -1, 1, AnimDefs^[B5].Next)
        else
          NewFx3(AnimDefs^[B6].DX + W26, AnimDefs^[B6].DY + W28, 1, 1, AnimDefs^[B6].Next);
        B5 := B1C and $7F;
        B1E := B1C and $7F;
        B6 := B1D and $7F;
        B1F := B1D and $7F;
      end;
      if B1B = 0 then
      begin
        if B8 = -1 then
        begin
          Dec(W26);
          if not CellFree(W26, W28 + 10) then B8 := 1;
        end
        else
        begin
          Inc(W26);
          if not CellFree(FrameWidth[Spr] + W26, W28 + 10) then B8 := -1;
        end;
        BE := 0;
        Inc(W28, ShortInt(B1A));
        if (GameTick and 3 = 0) and (ShortInt(B1A) < 7) then Inc(B1A);
        if W28 >= $1A2 then
        begin
          if B8 < 0 then
            Off := 7
          else
            Off := $D;
          if Byte(LevelTiles^[(W26 + Off) shr 3, 14]) <> 5 then B1B := 1;
          B1A := $F9;
        end;
      end
      else
      begin
        Inc(B1B);
        BE := 0;
        if B1B > $14 then
        begin
          if B8 < 0 then
            Off := 7
          else
            Off := $D;
          LevelTiles^[(W26 + Off) shr 3, 14] := 5;
          with DrawQueue[DrawQueueLen] do
          begin
            SprNo := 5;
            PosX := (W26 + Off) shr 3 shl 3;
            PosY := $1C0;
            Tag1 := $FC;
          end;
          Inc(DrawQueueLen);
          for LoopIdx := 0 to 7 do
            NewFx1(W26 + Off + Random(5), W28 + $1E + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[44].Frames[LoopIdx]);
          B1B := 0;
          Dec(W28, 8);
        end
        else
        begin
          LoopIdx := GameTick and 3 shr 1;
          if LoopIdx = 0 then
            Dec(W28)
          else
            Inc(W28);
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
    if B19 < 3 then
    begin
      BE := 0;
      if CosMul($80, B18 * 4 + $100) > 0 then
        B8 := 1
      else
        B8 := -1;
      Dx := SinMul($50, B18 * 4 + $100);
      Dy := $14 - SinMul($28, B18 * 8 + $300);
      Inc(B18);
      if B18 and $7F = 0 then Inc(B19);
      W26 := W22 + Dx;
      W28 := W24 + Dy;
    end
    else
    begin
      if B19 = 3 then
      begin
        B18 := 0;
        B19 := 4;
      end;
      if (B18 = 0) and ((B19 = 4) or (B19 = 5)) then
      begin
        B18 := 0;
        B1A := (PlayerX + $10) shr 5;
      end;
      if (B18 = 0) and (B19 = $A) then
      begin
        Dx := $50;
        B1A := (W22 + Dx) shr 3;
      end;
      if B19 in [4..5, $A] then
          begin
            BE := 1;
            Ox := W26;
            Oy := W28;
            if B18 < $80 then
            begin
              W26 := W26 - (W26 - B1A * 8) * B18 div $80;
              if W26 < Ox then
              begin
                B8 := -1;
                Wx := 0;
              end
              else
              begin
                if W26 > Ox then B8 := 1;
                Wx := $E;
              end;
              if not CellFree(W26 + Wx, W28 + $14) and not CellFree(W26 + Wx, W28 + $28) then
                B18 := $80
              else
                Inc(B18);
            end;
            if B18 > $7F then
            begin
              B18 := 0;
              Inc(B19);
              if B19 > $A then B19 := 0;
              if B19 = 6 then BE := B0D - 1;
            end;
          end
      else
        begin
          if PlayerCol < W26 then
            B8 := -1
          else
            B8 := 1;
          if BE = 0 then Inc(B19);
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
    B12 := 0;
    case B1B of
      0:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            W26 := W22;
            W28 := W24 + $20 - AnimDefs^[1].Unk5;
            B8 := -1;
          end;
          Dec(W26);
          if GameTick mod 5 = 0 then Inc(B7);
          Anim := 1;
          if W26 < $28 then
          begin
            B1A := 0;
            B1B := 1;
          end;
        end;
      1:
        begin
          if B1A = 0 then
          begin
            B19 := $F7;
            B8 := -1;
          end;
          if B8 = -1 then
          begin
            Inc(W28, ShortInt(B19));
            if W26 > 0 then Dec(W26);
            if B1A and 3 = 0 then Inc(B19);
            if ShortInt(B19) < 0 then
            begin
              Anim := $C;
              B7 := 0;
            end
            else
            begin
              Anim := $C;
              B7 := 1;
            end;
          end;
          if (W26 = 0) and not CellFree(W26, AnimDefs^[12].Unk5 + W28) then
          begin
            if B8 = -1 then B18 := 5;
            B8 := 1;
            Anim := 4;
            B7 := 0;
          end
          else
            BE := 0;
          Inc(B1A);
          if B1A > $C8 then
          begin
            B1A := 0;
            B1B := 2;
          end;
        end;
      2:
        begin
          if B1A = 0 then B19 := $FD;
          BE := 0;
          Inc(W28, ShortInt(B19));
          if W26 < $50 then Inc(W26);
          if B1A and 3 = 0 then Inc(B19);
          if ShortInt(B19) < 0 then
          begin
            Anim := $C;
            B7 := 0;
          end
          else
          begin
            Anim := $D;
            B7 := 1;
          end;
          if W28 > W24 - $64 then
            if not CellFree(W26, AnimDefs^[13].Unk5 + W28) then
            begin
              B1A := $C8;
              B18 := 4;
            end;
          Inc(B1A);
          if B1A > $C8 then
          begin
            B1A := 0;
            B1B := 3;
          end;
        end;
      3:
        begin
          if B1A < 4 then ShakeY := Random($14) + (-10);
          W28 := W24 + $20 - AnimDefs^[1].Unk5;
          if W26 + 8 < PlayerCol then
          begin
            B8 := 1;
            Anim := $11;
            B7 := 0;
            if PlayerY > W24 - $20 then
              if HeroSpeedX < -2 then
                Inc(HeroSpeedX)
              else if HeroSpeedX > -2 then
                Dec(HeroSpeedX);
          end
          else
          begin
            B8 := -1;
            Anim := $10;
            B7 := 0;
            if PlayerY > W24 - $20 then
              if PlayerCol < W26 then
                if HeroSpeedX < 2 then
                  Inc(HeroSpeedX)
                else if HeroSpeedX > 2 then
                  Dec(HeroSpeedX);
          end;
          Inc(B1A);
          if B1A > $C8 then
          begin
            B1A := 0;
            B1B := 4;
          end;
        end;
      4:
        begin
          if B1A = 0 then B8 := 1;
          Inc(W26);
          if GameTick mod 5 = 0 then Inc(B7);
          Anim := 2;
          if W26 >= W22 then
          begin
            B1A := 0;
            B1B := 0;
          end;
        end;
    end;
    if B18 > 0 then
    begin
      Dec(B18);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, W26, W28, B7, 0, Tag);
    B_3B8C := 1;
  end;
end;

procedure MoveFlyActor(Dy, ActorNo: Integer);
var
  Ang, I: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    case B1B of
      0:
        begin
          BA := 0;
          if GameTick and 3 = 0 then Inc(B17);
          Inc(W28, B17);
          B7 := 0;
          if not CellFree(W26 + 3, W28 + Dy) then
          begin
            B1B := 1;
            B1A := 0;
            B18 := 4;
          end;
        end;
      1:
        begin
          BA := 7;
          Inc(B1A);
          if B1A < $3C then
            B7 := 0
          else if B1A < $78 then
            B7 := 1
          else if B1A < $B4 then
            B7 := 2
          else
          begin
            B1B := 2;
            B1A := 0;
          end;
        end;
      2:
        begin
          BA := 7;
          B1A := 1;
          for I := 0 to 5 do
            NewFx1(W26 + Random(5), W28 + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[B16].Frames[I]);
          B1B := 3;
        end;
      3:
        begin
          BA := 0;
          if W28 < W_3DBC then
            Inc(W28)
          else if W28 > W_3DBC then
            Dec(W28);
          if W26 < W_3DBA then
            B8 := 1
          else if W26 > W_3DBA then
            B8 := -1
          else
            B8 := 0;
          if W_3DBC + $40 > W28 then Inc(W26, B8);
          if B8 < 0 then
            QueueAnim($2A, W26, W28, GameTick shr 2, 0, B_3B8E)
          else
            QueueAnim($2B, W26, W28, GameTick shr 2, 0, B_3B8E);
          B_3B8C := 1;
          Inc(B1A);
          if B1A > $80 then
          begin
            B1A := 0;
            B1B := 4;
          end;
        end;
      4:
        begin
          Ang := GameTick * -8 + ActorNo mod 5 * $CD;
          W26 := W_3DBA + 4 + SinMul($10, Ang);
          W28 := W_3DBC + $18 + CosMul($2D, Ang);
          if W_3DBE = 0 then
            if W_3DBC + $18 > W28 then
              QueueAnim($2B, W26, W28, GameTick shr 2, 0, B_3B8E)
            else
              QueueAnim($2A, W26, W28, GameTick shr 2, 0, B_3B8E)
          else if W_3DBE < 0 then
            QueueAnim($2A, W26, W28, GameTick shr 2, 0, B_3B8E)
          else
            QueueAnim($2B, W26, W28, GameTick shr 2, 0, B_3B8E);
          B_3B8C := 1;
        end;
    end;
    if B18 > 0 then
    begin
      Dec(B18);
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
    BE := 0;
    B12 := 0;
    case B1B of
      0:
        begin
          W_3DB8 := 5;
          B1B := 1;
        end;
      1:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            W_3DCA := PlayerCol;
            if (W_3DCA > W22 - $10) and (W_3DCA < W22) then
              W_3DCA := W22 - $10
            else if (W_3DCA < W22 + $20) and (W_3DCA >= W22) then
              W_3DCA := W22 + $20;
            W26 := W22;
            W28 := W24 + $20 - AnimDefs^[1].Unk5;
            B8 := -1;
          end;
          Cnt := 0;
          if W26 > W_3DCA then
          begin
            Dec(W26);
            B8 := -1;
            Anim := B5;
            Cnt := B1E;
          end
          else if W26 < W_3DCA then
          begin
            Inc(W26);
            B8 := 1;
            Anim := B6;
            Cnt := B1F;
          end;
          if (Cnt <> 0) and (B16 < 5) then
            QueueAnim(Cnt, AnimDefs^[Anim].SprX + W26, AnimDefs^[Anim].SprY + W28, B19, 0, B2);
          if W26 = W_3DCA then
          begin
            B1B := 2;
            B1A := 0;
          end;
          if GameTick mod 5 = 0 then Inc(B7);
        end;
      2:
        if B16 < 5 then
        begin
          Dec(W_3DB8);
          Inc(B16);
          SpawnActor(4, AnimDefs^[Anim].SprX + W26, W28 + $14 + AnimDefs^[Anim].SprY, B2);
          B1B := 3;
          B8 := 0;
        end
        else
          B1B := 5;
      3:
        begin
          if W26 > W22 then
          begin
            B8 := -1;
            Dec(W26);
            Anim := B5;
          end
          else if W26 < W22 then
          begin
            B8 := 1;
            Inc(W26);
            Anim := B6;
          end;
          if GameTick mod 5 = 0 then Inc(B7);
          if W26 = W22 then
          begin
            B1A := 0;
            B1B := 4;
          end;
        end;
      4:
        begin
          B7 := 1;
          Anim := B5;
          Inc(B1A);
          if B1A > $C8 then
          begin
            B1A := 0;
            B1B := 1;
          end;
        end;
      5:
        begin
          if B8 < 0 then
          begin
            B8 := -1;
            Dec(W26);
            Anim := B5;
            if W26 < $18 then B8 := 1;
          end
          else if B8 = 1 then
          begin
            B8 := 1;
            Inc(W26);
            Anim := B6;
            if W26 > W22 + $10 then B8 := -1;
          end;
          if GameTick mod 5 = 0 then Inc(B7);
        end;
    end;
    if W_3DB8 > 0 then B_E198 := 1;
    if B18 > 0 then
    begin
      Dec(B18);
      ShakeY := Random($14) + (-10);
    end;
    W_3DBA := W26;
    W_3DBC := W28;
    W_3DBE := B8;
    QueueAnim(Anim, W26, W28, B7, 0, B_3B8E);
    B_3B8C := 1;
  end;
end;

procedure StepSideways(Frame, Half, ActorNo: Integer);
begin
  with ActorTab[ActorNo] do
  begin
    if BE = 0 then
      if BC = 4 then
      begin
        BC := 9;
        B1E := EventDefs[Idx][$1E];
        B1F := EventDefs[Idx][$1F];
      end
      else
      begin
        BC := 4;
        B1E := EventDefs[Idx][$18];
        B1F := EventDefs[Idx][$19];
      end;
    if B10 > BF then
    begin
      B10 := 0;
      if B8 = -1 then
      begin
        if CellFree(W26 - 1, W28 + 2 + Half shr 1) and (W26 > 1) then
          Dec(W26)
        else
          B8 := 1;
      end
      else if CellFree(FrameWidth[Frame] + W26, W28 + 2 + Half shr 1) then
        Inc(W26)
      else
        B8 := -1;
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
    B12 := 0;
    case B1B of
      0:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            W26 := W22;
            W28 := W24 + $20 - AnimDefs^[1].Unk5;
            if PlayerCol < W26 then
              B8 := -1
            else
              B8 := 1;
          end;
          if B8 < 0 then
          begin
            Dec(W26);
            Anim := B5;
            if W26 < $18 then
            begin
              B1A := 0;
              B1B := 1;
            end;
          end
          else
          begin
            Inc(W26);
            Anim := B6;
            if not CellFree(W26 + $14, W24) then
            begin
              B1A := 0;
              B1B := 1;
            end;
          end;
          if GameTick and 3 = 0 then Inc(B7);
        end;
      1:
        begin
          B19 := PlayerCol shr 3;
          if B19 < W26 shr 3 then
            B8 := -1
          else
            B8 := 1;
          B1B := 3;
        end;
      2:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            W28 := W24 + $20 - AnimDefs^[1].Unk5;
            if W22 < W26 then
              B8 := -1
            else
              B8 := 1;
          end;
          if W22 < W26 then
          begin
            B8 := -1;
            Dec(W26);
            Anim := B5;
          end
          else if W22 > W26 then
          begin
            B8 := 1;
            Inc(W26);
            Anim := B6;
          end
          else
          begin
            B1A := 0;
            B1B := 0;
          end;
          if GameTick and 3 = 0 then Inc(B7);
        end;
      3:
        begin
          BE := 0;
          if B8 < 0 then
          begin
            if W26 > $18 then Dec(W26);
            Anim := B5;
          end
          else if B8 > 0 then
          begin
            if W26 < $80 then Inc(W26);
            Anim := B6;
          end;
          Inc(B1A);
          W28 := W24 + $20 - AnimDefs^[1].Unk5 - SinMul($78, B1A shl 3);
          if B1A = $3E then B18 := 5;
          if B1A > $3F then
          begin
            B1A := 0;
            B1B := 2;
          end;
          if GameTick and $F = 0 then Inc(B7);
        end;
    end;
    if B18 > 0 then
    begin
      Dec(B18);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, W26, W28, B7, 0, B_3B8E);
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
    BE := 0;
    B12 := 0;
    Cnt := EventDefs[Idx][7];
    case B1B of
      0:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            W26 := W22;
            W28 := W24 + $20 - $2C;
            Cnt := 0;
            B8 := -1;
          end;
          if B19 > 0 then
          begin
            if (Byte(DifficultyLevel) > 1) and (PlayerCol > W26) and (Crouching = 0) then
            begin
              Spr := $7F;
              Dec(B19);
              if B19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(W26 + 6, W28 + $10, 0, 0, $7C);
                FireShot(W26 + 6, W28 + $16, 1, BC, 0);
              end;
            end
            else
            begin
              Spr := $7E;
              Dec(B19);
              if B19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(W26 + 2, W28 + $10, 0, 0, $7D);
                FireShot(W26, W28 + $16, -1, BC, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Cnt);
            if (B19 = 0) and (Cnt = 3) then
            begin
              B19 := $20;
              Spr := $7E;
              Cnt := 0;
            end
            else
              Spr := 5;
            if Cnt = 6 then
            begin
              if EventDefs[Idx][$17] = 1 then
              begin
                B1B := 1;
                EventDefs[Idx][$17] := 0;
              end
              else
              begin
                B1B := 3;
                EventDefs[Idx][$17] := 1;
              end;
              B1A := 0;
              Cnt := 5;
            end;
          end;
        end;
      1:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            Cnt := 0;
          end;
          Spr := 3;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            B1A := 0;
            B1B := 2;
            Dec(Cnt);
          end;
        end;
      2:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            Cnt := 0;
            W26 := $10;
          end;
          Spr := 4;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            B1A := 0;
            B1B := 4;
            Dec(Cnt);
          end;
        end;
      3:
        begin
          Spr := 1;
          Dec(W26);
          if GameTick and 3 = 0 then Inc(Cnt);
          if W26 = $10 then
          begin
            B1A := 0;
            B1B := 4;
          end;
        end;
      4:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            Cnt := 0;
            B8 := 1;
          end;
          if B19 > 0 then
          begin
            if (Byte(DifficultyLevel) > 1) and (PlayerCol < W26) and (Crouching = 0) then
            begin
              Spr := $7E;
              Dec(B19);
              if B19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(W26 + 2, W28 + $10, 0, 0, $7D);
                FireShot(W26, W28 + $16, -1, BC, 0);
              end;
            end
            else
            begin
              Spr := $7F;
              Dec(B19);
              if B19 = 0 then Cnt := 4 else Cnt := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                NewFx0(W26 + 6, W28 + $10, 0, 0, $7C);
                FireShot(W26 + 6, W28 + $16, 1, BC, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Cnt);
            if (B19 = 0) and (Cnt = 3) then
            begin
              B19 := $20;
              Spr := $7F;
              Cnt := 0;
            end
            else
              Spr := 6;
            if Cnt = 6 then
            begin
              if EventDefs[Idx][$16] = 0 then
              begin
                B1B := 5;
                EventDefs[Idx][$16] := 1;
              end
              else
              begin
                B1B := 7;
                EventDefs[Idx][$16] := 0;
              end;
              B1A := 0;
              Cnt := 5;
            end;
          end;
        end;
      5:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            Cnt := 0;
          end;
          Spr := 3;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            B1A := 0;
            B1B := 6;
            Dec(Cnt);
          end;
        end;
      6:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            Cnt := 0;
            W26 := W22;
          end;
          Spr := 4;
          if GameTick and 3 = 0 then Inc(Cnt);
          if AnimDefs^[Spr].Count = Cnt then
          begin
            B1A := 0;
            B1B := 0;
            Dec(Cnt);
          end;
        end;
      7:
        begin
          Spr := 2;
          Inc(W26);
          if GameTick and 3 = 0 then Inc(Cnt);
          if W26 = W22 then
          begin
            B1A := 0;
            B1B := 0;
          end;
        end;
    end;
    QueueAnim(Spr, W26, W28, Cnt, 0, B_3B8E);
    EventDefs[Idx][7] := Cnt;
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
    Tag1 := $FC;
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
        B7 := 0;
        B16 := P16;
        B17 := P17;
        B8 := 0;
        W22 := X;
        W24 := Y;
        W26 := W22;
        W28 := W24 + $20 - AnimDefs^[B5].Unk5;
        B20 := X shr 3;
        B21 := Y shr 5;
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
    BE := 0;
    B12 := 0;
    if B19 < B9 then
    begin
      B19 := B9;
      W_3DB8 := 0;
      for I := 0 to 2 do A_3DC0[I] := 0;
    end;
    if B9 > B19 * 2 div 3 then
    begin
      Spr := 3;
      W26 := $80;
      W28 := $E0;
      B8 := -1;
      B5 := $1D;
      B7 := 0;
      QueueAnim(B5, W26, W28, B7, 0, B_3B8E);
    end
    else if B9 > B19 div 3 then
    begin
      if LevelTiles^[$10][7] = $A3 then
      begin
        NewFx1($80, $E0, 1, -3, AnimDefs^[$1D].Frames[0]);
        SetTile($10, 7, $A0);
      end;
      Spr := 2;
      W26 := $95;
      W28 := $E0;
      B8 := -1;
      B5 := $1E;
      B7 := 0;
      QueueAnim(B5, W26, W28, B7, 0, B_3B8E);
    end
    else
    begin
      if LevelTiles^[$12][7] = $A5 then
      begin
        NewFx1($95, $E0, -1, -3, AnimDefs^[$1E].Frames[0]);
        SetTile($12, 7, $A2);
      end;
      Spr := 1;
      W26 := $82;
      W28 := $E0;
      B8 := -1;
      B5 := $1F;
      B7 := 0;
      QueueAnim(B5, W26, W28, B7, 0, B_3B8E);
    end;
    Frame := (GameTick and $3F) shr 3;
    QueueAnim(3, $A4, $B0, Frame, 0, 0);
    if Frame = 4 then
    begin
      Cnt := 0;
      for J := 0 to $2F do
        if (ActorUsed[J] <> 0) and (ActorTab[J].B4 = $3D) then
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
    if B18 = 0 then
    begin
      if (GameTick and $3F = 0) and (Random(4) = 0) then B18 := 1;
      QueueAnim(1, $88, $83, 0, 0, 0);
    end
    else
    begin
      Frame := (B18 - 1) shr 3;
      QueueAnim(2, $88, $83, Frame, 0, 0);
      Inc(B18);
      if B18 > $60 then B18 := 0;
    end;
    if B17 = 0 then
    begin
      if ActorHitTimer[ActorNo] > 0 then B17 := 1;
      QueueAnim(4, $98, $8C, GameTick shr 3, 0, 0);
    end
    else
    begin
      with DrawQueue[DrawQueueLen] do
      begin
        SprNo := $F0;
        PosX := AnimDefs^[4].OffX[0] + $98;
        PosY := AnimDefs^[4].OffY[0] + $8C;
        Tag1 := 0;
        Tag2 := 0;
      end;
      Inc(DrawQueueLen);
      Inc(B17);
      if B17 > $F then B17 := 0;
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
    if B1B = 0 then
    begin
      if B9 > 1 then B9 := 1;
      W22 := W26 shl 2;
      Dx := PlayerX - W22;
      Dy := PlayerY - W28;
      if Dx > Dy then
        W24 := Abs(Dx) + Abs(Dy) div 2
      else
        W24 := Abs(Dy) + Abs(Dx) div 2;
      Inc(W24, Random($64));
      B19 := Random($40) + $C0;
      B1B := 1;
    end;
    if ActorTab[B17].B9 <= 0 then B9 := 0;
    Tx := PlayerX - SinMul(W24 shr 2, B19 shl 3);
    Ty := PlayerY + 10 - CosMul(W24 div 3, B19 shl 2);
    Dx := Tx - W22;
    if Dx < 0 then
    begin
      B8 := -1;
      if Byte(DifficultyLevel) <= 1 then
        Dec(W22)
      else
      begin
        if Dx < -2 then Dx := -2;
        if CellFree((W22 - 2) shr 2, W28) then
          Inc(W22, Dx)
        else
          Dec(W22);
      end;
    end
    else if Dx > 0 then
    begin
      B8 := 1;
      if Byte(DifficultyLevel) <= 1 then
        Inc(W22)
      else
      begin
        if Dx > 2 then Dx := 2;
        if CellFree((W22 + 2) shr 2, W28) then
          Inc(W22, Dx)
        else
          Inc(W22);
      end;
    end;
    Dy := Ty - W28;
    if Dy < 0 then
      Dec(W28)
    else if Dy > 0 then
      Inc(W28);
    Inc(B19);
    if W24 > $A0 then Dec(W24);
    W26 := W22 shr 2;
    if B8 < 0 then
      QueueAnim(B5, W26, W28, B7, W22 and 3, 0)
    else
      QueueAnim(B6, W26, W28, B7, W22 and 3, 0);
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
    if B19 = 0 then
    begin
      for I := 0 to Byte(DifficultyLevel) + 2 do
        SpawnTemplate($74, W26, W28, ActorNo, Longint(I shl 8) div (Byte(DifficultyLevel) + 3));
      FillChar(Bridges[0].Pts, $80, 0);
      W22 := W26 shl 2;
      W24 := 0;
      B19 := 1;
    end;
    case B1B of
      0:
        begin
          W22 := B20 shl 5 + SinMul($A0, GameTick);
          B18 := SinMul($14, GameTick) + $3C;
          if W28 + $22 > WaterLevel then
            Dec(W28)
          else if W28 + $24 < WaterLevel then
            Inc(W28);
          QueueAnim(4, (W22 + $B) shr 2, W28 + $2E, GameTick div $C, (W22 + $B) and 3, B_3B8E);
          Inc(W24);
          if W24 >= $100 then
          begin
            B1B := 1;
            B1A := 0;
            W24 := 0;
          end;
        end;
      1:
        begin
          if B1A = 0 then
          begin
            B1A := 1;
            B17 := $C0;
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
          if W24 < $384 then
          begin
            if B17 > $10 then Dec(B17);
            B18 := SinMul($14, GameTick) + $3C;
            if W28 + $22 > WaterLevel then
              Dec(W28)
            else if W28 + $24 < WaterLevel then
              Inc(W28);
            Step := B17 shr 4;
            QueueAnim(4, (W22 + $B) shr 2, W28 + $2E, GameTick div Step, (W22 + $B) and 3, B_3B8E);
            Step := $E - Step;
            if (Step > 8) and (PlayerX > W22 - $78) and (PlayerX < W22 + $78) and (PlayerY > WaterLevel) then
              if PlayerX < W22 then
                Inc(PlayerX)
              else if PlayerX > W22 then
                Dec(PlayerX);
            Bridges[0].Y := ActorTab[ActorNo].W28 + $2E + 6 + $40;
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
                Px := W22 + $13 + SinMul(Y1 - Ph shr 3, Y0 shl 1);
                QueueAnim(2, Px shr 2, Integer(Bridges[0].Y) - Ph, 0, Px and 3, 0);
              end;
          end
          else
          begin
            if B17 < $C0 then Inc(B17);
            B18 := SinMul($14, GameTick) + $3C;
            if W28 + $22 > WaterLevel then
              Dec(W28)
            else if W28 + $24 < WaterLevel then
              Inc(W28);
            Step := B17 shr 4;
            QueueAnim(4, (W22 + $B) shr 2, W28 + $2E, GameTick div Step, (W22 + $B) and 3, B_3B8E);
            Step := $E - Step;
            Bridges[0].Y := ActorTab[ActorNo].W28 + $2E + 6 + $40;
            for I := 0 to $1F do
              if Bridges[1].Pts[I].Y0 < $3F then
                with Bridges[0].Pts[I] do
                begin
                  Dec(Y0, Step);
                  Bridges[1].Pts[I].Y0 := (Bridges[1].Pts[I].Y0 + 1) and $3F;
                  Ph := Bridges[1].Pts[I].Y0;
                  Px := W22 + $13 + SinMul(Y1 - Ph shr 3, Y0 shl 1);
                  QueueAnim(2, Px shr 2, Bridges[0].Y - Ph, 0, Px and 3, 0);
                end;
          end;
          Inc(W24);
          if W24 >= $400 then
          begin
            B1B := 0;
            B1A := 0;
            B17 := 8;
            W24 := 0;
          end;
        end;
    end;
    W26 := W22 shr 2;
    QueueAnim(B5, W26, W28, GameTick shr 3, W22 and 3, B_3B8E);
    B_3B8C := 1;
  end;
end;

procedure MoveFallActor(ActorNo: Integer);
var
  Px, I, Ang: Integer;
begin
  with ActorTab[ActorNo] do
    if B19 = 1 then
    begin
      Inc(B18, FrameParity);
      if B18 > 0 then
        for I := 0 to B18 - 1 do
          if CellFree(W26, W28 + $A) then
            Inc(W28)
          else
            Break;
      if Random($A) < 3 then SpawnActor($12, W26 + 2, W28 - $14, 0);
      QueueAnim(B5, W26, W28, 0, W22 and 3, 0);
      B_3B8C := 1;
    end
    else
    begin
      if (ActorTab[B17].B9 <= 0) and (B9 > 0) then
      begin
        B9 := 0;
        BA := 7;
        B18 := 0;
        B19 := 1;
      end;
      B8 := ActorTab[B17].B8;
      Ang := B16 * 4 + (Byte(DifficultyLevel) + 2) * (GameTick * B8);
      Px := ActorTab[B17].W22 + $E + SinMul(ActorTab[B17].B18, Ang);
      W28 := ActorTab[B17].W28 + $E + CosMul(ActorTab[B17].B18, Ang);
      W26 := Px shr 2;
      QueueAnim(B5, W26, W28, 0, Px and 3, 0);
      W22 := Px;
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
        if B4 = $15 then
        begin
          SavedBlockUsed[B1B] := 0;
          BlockPtrs[B1A] := SavedBlockPtr[B1B];
          LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
        end
        else if B4 = $1C then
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
  B_E198 := 0;
  BossEnergy := 0;
  EnemyInRange := 0;
  OnBridge := 0;
  ActorsThisFrame := 0;
  PlatformDX := 0;
  PlatformDY := 0;
  for I := 0 to $2F do
    if ActorUsed[I] <> 0 then
      with ActorTab[I] do
      begin
        I_E1E4 := 0;
        Inc(ActorsThisFrame);
        B_3B8C := 0;
        B_3B8D := 0;
        B_3B8E := B2;
        if ActorHitTimer[I] > 0 then Inc(B_3B8E, ActorHitTimer[I]);
        if B4 = $3C then
        begin
          if B9 > 0 then
          begin
            BossActorNo := I;
            BossEnergy := B9;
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
              Tag1 := 0;
              Tag2 := 0;
            end;
            Inc(DrawQueueLen);
            W26 := $98;
          end
          else
          begin
            Dec(W26);
            if W26 >= -10 then QueueAnim(6, W26, $8C, GameTick shr 2, 0, 0);
          end;
          if W26 <= $7C then
          begin
            if W26 > -20 then QueueAnim(5, W26 + $C, $83, GameTick shr 2, 0, 0);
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
              Inc(PlayerScore, BB);
              PlaySfxPan(B15, W26 - ScrollCol);
              CalcLevelStats(ScrollY, ScrollX);
              ActorUsed[I] := 0;
              EventSpawned^[B20][B21] := 2;
            end;
          end;
          Break;
        end;
        if BA = 8 then
        begin
          if B9 <= 0 then
          begin
            if B8 < 0 then
              with AnimDefs^[B5] do
              begin
                B7 := B7 mod Count;
                Spr := Frames[B7];
                Hgt := Unk5;
              end
            else
              with AnimDefs^[B6] do
              begin
                B7 := B7 mod Count;
                Spr := Frames[B7];
                Hgt := Unk5;
              end;
            IdleTimer := 0;
            if FrameParity <> 0 then
            begin
              Dec(BossDeathTimer);
              if BossDeathTimer = 0 then
              begin
                if B8 < 0 then B12 := B5 else B12 := B6;
                FxSlots[0].B6 := 0;
                FxSlots[1].B6 := 0;
                NewFx4(W26, W28, 0, -10, B12);
                ClearActors;
                BossDeathTimer := -10;
                Inc(EnemiesKilled);
                Inc(PlayerScore, BB);
                PlaySfxPan(B15, W26 - ScrollCol);
                CalcLevelStats(W28 - $64, W26 shl 2 - $94);
                ActorUsed[I] := 0;
                EventSpawned^[B20][B21] := 2;
              end;
            end;
            if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + Hgt) then Inc(W28, FrameParity);
            if (CamMode = 0) and Odd(GameTick shr 2) then
            begin
              if B8 < 0 then
                QueueAnim(B5, W26, W28, B7, 0, 0)
              else
                QueueAnim(B6, W26, W28, B7, 0, 0);
              if Spr <> 0 then
              begin
                ShakeX := Random(8) + (-4);
                ShakeY := Random(8) + (-4);
                Roll := Random(3);
                case Roll of
                  0: SpawnSpark(W26 - 3 + Random(FrameWidth[Spr]), W28 - 8 + Random(FrameHeight[Spr]), DeathSparkAnim, $80);
                  1: NewFx0(W26 - 3 + Random(FrameWidth[Spr]), W28 - 8 + Random(FrameHeight[Spr]), 2 - Random(5),
                       3 - Random(10), LevelSparkAnim);
                  2: SpawnSpark(W26 + Random(FrameWidth[Spr]), W28 + Random(FrameHeight[Spr]), $7A, $80);
                end;
              end;
            end;
            Continue;
          end;
          BossActorNo := I;
          BossEnergy := B9;
        end;
        Inc(B10);
        if (ExtraShotY - $10 < W28) and (ExtraShotY + $20 + $10 > W28) and
          (((FacingRight <> 0) and (ExtraShotX < W26)) or ((FacingRight = 0) and (ExtraShotX > W26))) and
          (BA in [0, 8, $15]) then
          EnemyInRange := 1;
        if (BA = 6) and (PlatformActor = I) then
        begin
          PlatformDX := W26;
          PlatformDY := W28;
        end;
        if (B0D > 0) and (ActorTab[I].B4 <> 8) then
        begin
          Inc(BE);
          Ammo := EventDefs[ActorTab[I].Idx][1];
          if BE >= B0D then
            if (Ammo = 0) or ((Ammo <> 0) and (ActorTab[I].B1 > 0)) then
            begin
              Dec(ActorTab[I].B1);
              if BE = B0D then B7 := 0;
              if B8 < 0 then
              begin
                if B5 <> B1E then
                begin
                  if (B4 <> $15) and (B4 <> $1C) then
                  begin
                    Inc(B12);
                    if B12 > B11 then
                    begin
                      Inc(B7);
                      B12 := 0;
                    end;
                    if AnimDefs^[B1E].Count <= B7 then
                    begin
                      B7 := 0;
                      BE := 0;
                      goto Animate;
                    end;
                    FireAt := AnimDefs^[B1E].Count - 2;
                    if FireAt < 0 then FireAt := 0;
                    if B7 = FireAt then
                    begin
                      FireShot(AnimDefs^[B1E].SprX + W26, AnimDefs^[B1E].SprY + W28, B8, BC, 0);
                      Inc(B7);
                    end;
                    QueueAnim(B1E, W26, W28, B7, 0, B_3B8E);
                    B_3B8C := 1;
                    goto Drawn;
                  end;
                end
                else
                begin
                  FireShot(AnimDefs^[B5].SprX + W26, AnimDefs^[B5].SprY + W28, B8, BC, 0);
                  BE := 0;
                end;
              end
              else
              begin
                if B6 <> B1F then
                begin
                  if (B4 <> $15) and (B4 <> $1C) then
                  begin
                    Inc(B12);
                    if B12 > B11 then
                    begin
                      Inc(B7);
                      B12 := 0;
                    end;
                    if AnimDefs^[B1F].Count <= B7 then
                    begin
                      B7 := 0;
                      BE := 0;
                      goto Animate;
                    end;
                    FireAt := AnimDefs^[B1F].Count - 2;
                    if FireAt < 0 then FireAt := 0;
                    if B7 = FireAt then
                    begin
                      FireShot(AnimDefs^[B1F].SprX + W26, AnimDefs^[B1F].SprY + W28, B8, BC, 0);
                      Inc(B7);
                    end;
                    QueueAnim(B1F, W26, W28, B7, 0, B_3B8E);
                    B_3B8C := 1;
                    goto Drawn;
                  end;
                end
                else
                begin
                  FireShot(AnimDefs^[B6].SprX + W26, AnimDefs^[B6].SprY + W28, B8, BC, 0);
                  BE := 0;
                end;
              end;
            end;
        end;
      Animate:
        Inc(B12);
        if B12 > B11 then
        begin
          B12 := 0;
          Inc(B7);
        end;
        if (B4 = $1A) and (AnimDefs^[B16].Count <= B7) then
        begin
          B5 := B6;
          B7 := 1;
          B17 := 0;
        end;
        if B8 < 0 then
          with AnimDefs^[B5] do
          begin
            B7 := B7 mod Count;
            Spr := Frames[B7];
            Hgt := Unk5;
          end
        else
          with AnimDefs^[B6] do
          begin
            B7 := B7 mod Count;
            Spr := Frames[B7];
            Hgt := Unk5;
          end;
        Kind := B4;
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
        if W26 < PlayerCol then
          B8 := 1
        else if W26 > PlayerCol then
          B8 := -1
        else
          B8 := 0;
        goto Drawn;
      Kind01:
        if B10 > BF then
        begin
          Inc(W28);
          if (B16 > 0) and (ScrollY + $A7 < W28) then W28 := ScrollY;
          B10 := 0;
        end;
        goto Drawn;
      Kind02:
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            if CellFree(W26 - 1, W28 + 2 + Hgt shr 1) and not CellFree(W26 - 1, W28 + 2 + Hgt) and (W26 > 1) then
              Dec(W26)
            else
              B8 := 1;
          end
          else if CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt shr 1) and
            not CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt) and
            (W26 < $FA6) then
            Inc(W26)
          else
            B8 := -1;
        end;
        goto Drawn;
      Kind03:
        if B10 > BF then
        begin
          B10 := 0;
          if PlayerCol + $A < W26 then
          begin
            if CellFree(W26 - 1, W28 + Hgt shr 1) and not CellFree(W26 - 1, W28 + Hgt + 2) and (W26 > 1) then
            begin
              Dec(W26);
              B8 := -1;
            end;
          end
          else if W26 + $A < PlayerCol then
            if CellFree(FrameWidth[Spr] + W26, W28 + Hgt shr 1) and not CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt) and
              (W26 < $FA6) then
            begin
              Inc(W26);
              B8 := 1;
            end;
        end;
        goto Drawn;
      Kind04:
        if B16 > 0 then
        begin
          if B16 = 1 then Inc(W26, B8);
          Inc(B16, FrameParity);
          if B16 > 3 then B16 := 3;
          Inc(W28, B16);
          if not CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then B16 := 0;
        end;
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then
            begin
              if B16 = 0 then B16 := 1;
            end
            else
            begin
              B16 := 0;
              if CellFree(W26, W28 + Hgt shr 1) and (W26 > 1) then
                Dec(W26)
              else
                B8 := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then
          begin
            if B16 = 0 then B16 := 1;
          end
          else
          begin
            B16 := 0;
            if CellFree(FrameWidth[Spr] + W26, W28 + Hgt shr 1) and (W26 < $FA6) then
              Inc(W26)
            else
              B8 := -1;
          end;
        end;
        goto Drawn;
      Kind06:
        if (B10 > BF) or (B1B < 2) or (B1B > Paths[B16][0]) then
        begin
          B10 := 0;
          Px := W26;
          Py := W28;
          if B1B >= Paths[B16][0] then
            B1B := 2
          else if B1B < 2 then
            B1B := 2
          else
            Inc(B1B);
          W26 := ActorTab[I].W22 + ShortInt(Paths[B16][B1B] shr 8);
          W28 := ActorTab[I].W24 + ShortInt(Paths[B16][B1B] and $FF);
          if W26 > Px then
            B8 := 1
          else if W26 < Px then
            B8 := -1;
        end;
        goto Drawn;
      Kind07:
        MovePathActor(I);
        goto Drawn;
      Kind08:
        Inc(BE);
        if BE > B0D then BE := 0;
        if B8 < 0 then
          B8 := ShotAim(AnimDefs^[B5].SprX + W26, AnimDefs^[B5].SprY + W28, B8, BC, Boolean(BE))
        else
          B8 := ShotAim(AnimDefs^[B6].SprX + W26, AnimDefs^[B6].SprY + W28, B8, BC, Boolean(BE));
        if B10 > BF then
        begin
          B10 := 0;
          W26 := W26 + B8;
        end;
        goto Drawn;
      Kind0B:
        if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then
          B16 := 1
        else
          B16 := 0;
        if B16 > 0 then
        begin
          Inc(B16, FrameParity);
          if B16 > 3 then B16 := 3;
          Inc(W28, B16);
          if not CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then B16 := 0;
        end
        else if W26 < PlayerCol then
          B8 := 1
        else if W26 > PlayerCol then
          B8 := -1
        else
          B8 := 0;
        goto Drawn;
      Kind0C:
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            if CellFree(W26 - 1, W28 + Hgt shr 1) then
            begin
              if W26 > 1 then Dec(W26);
            end
            else
              B8 := 1;
          end
          else if CellFree(FrameWidth[Spr] + W26 + 1, W28 + Hgt shr 1) then
          begin
            if FrameWidth[Spr] + W26 < $7AF then Inc(W26);
          end
          else
            B8 := -1;
        end;
        goto Drawn;
      Kind0D:
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            if CellFree(W26 + 4, W28 - 1) and (W28 > 1) then
              Dec(W28)
            else
              B8 := 1;
          end
          else if CellFree(W26 + 4, W28 + Hgt + 1) and (W28 + Hgt < $7FF) then
            Inc(W28)
          else
            B8 := -1;
        end;
        goto Drawn;
      Kind0E:
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            Dec(W26);
            Inc(B1B);
            if B1B > B16 then
            begin
              W26 := ActorTab[I].W22 - EventDefs[ActorTab[I].Idx][$16];
              B16 := EventDefs[ActorTab[I].Idx][$16] shl 1;
              B1B := 0;
              B8 := 1;
            end;
          end
          else
          begin
            Inc(W26);
            Inc(B1B);
            if B1B > B16 then
            begin
              W26 := ActorTab[I].W22 + EventDefs[ActorTab[I].Idx][$16];
              B16 := EventDefs[ActorTab[I].Idx][$16] shl 1;
              B1B := 0;
              B8 := -1;
            end;
          end;
        end;
        goto Drawn;
      Kind0F:
        if B10 > BF then
        begin
          B10 := 0;
          if W28 > PlayerY then
          begin
            if CellFree(W26 + 3, W28 - 1) and (W28 > 1) then Dec(W28);
          end
          else if W28 < PlayerY then
            if CellFree(W26 + 3, W28 + Hgt + 1) and (W28 + Hgt < $7FF) then Inc(W28);
        end;
        if W26 > PlayerCol then
          B8 := -1
        else
          B8 := 1;
        goto Drawn;
      Kind10:
        if B10 > BF then
        begin
          Inc(W26, B8);
          if (W26 > ScrollCol + $9F) or (W26 + $50 < ScrollCol) then
          begin
            ActorUsed[I] := 0;
            EventSpawned^[B20][B21] := 0;
          end;
          B10 := 0;
        end;
        goto Drawn;
      Kind14:
        if B10 > BF then B10 := 0;
        goto Drawn;
      Kind15:
        B_3B8C := 1;
        goto Drawn;
      Kind16:
        if B10 > BF then
        begin
          B10 := 0;
          FireShot(W26 - 8 + Random($40), ScrollY + 4, 0, BC, 0);
        end;
        Inc(W28, 4);
        if ScrollY + $A7 < W28 then
        begin
          W26 := Random($40) + W22;
          W28 := W24;
        end;
        goto Drawn;
      Kind18:
        if (B10 > BF) and (B1B = 0) then
        begin
          B10 := 0;
          if CellFree(W26 + 1, W28 + Hgt) then Inc(W28, 2);
          if Ticks and $7F = 0 then Inc(BF);
          if B8 = -1 then
          begin
            if CellFree(W26, W28 + 6) then
              Dec(W26)
            else
            begin
              Dec(W28, 4);
              B8 := 1;
            end;
          end
          else if B8 = 1 then
            if CellFree(W26 + 2, W28 + 6) then
              Inc(W26)
            else
            begin
              Dec(W28, 4);
              B8 := -1;
            end;
        end;
        goto Drawn;
      Kind1A:
        if B17 = 1 then
          B5 := B16
        else
          B5 := B6;
        goto Drawn;
      Kind1B:
        if W26 < PlayerCol then
          B8 := 1
        else if W26 > PlayerCol then
          B8 := -1
        else
          B8 := 0;
        Py := W28;
        if (WaterLevel > ScrollY) and (ScrollY + $A7 > WaterLevel) then
        begin
          W28 := WaterLevel - Hgt;
          if W28 > Py then
            W28 := Py + 1
          else if W28 < Py then
            W28 := Py - 1;
          if not CellFree(W26, W28 + Hgt) then W28 := Py;
        end
        else
          W28 := W24 + $20 - Hgt;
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
        if B10 > BF then
        begin
          B10 := 0;
          if (PlayerCol - $B > W26) and (FacingRight <> 0) then
          begin
            Inc(W26);
            B8 := 1;
            if PlayerY - $20 > W28 then
              Inc(W28)
            else if PlayerY + $20 < W28 then
              Dec(W28);
          end
          else if (PlayerCol + $A < W26) and (FacingRight = 0) then
          begin
            Dec(W26);
            B8 := -1;
            if PlayerY - $20 > W28 then
              Inc(W28)
            else if PlayerY + $20 < W28 then
              Dec(W28);
          end;
        end;
        goto Drawn;
      Kind22:
        if B10 > BF then
        begin
          B10 := 0;
          if B1A = 1 then
          begin
            PlaySfxPan(B15, W26 - ScrollCol);
            B1A := 0;
            B8 := -B16;
            B19 := 0;
          end;
        end;
        Inc(B19);
        if B19 and 3 = 0 then Inc(B8);
        if B8 > 5 then B8 := 5;
        Inc(W28, B8);
        if W28 >= W24 then
        begin
          W28 := W24;
          if B17 > 0 then
            Dec(B17)
          else
          begin
            B17 := EventDefs[Idx][$17];
            B1A := 1;
          end;
        end;
        goto Drawn;
      Kind23:
        if B10 > BF then
        begin
          B10 := 0;
          if (PlayerCol + $A < W26) and (FacingRight = 0) then
          begin
            if CellFree(W26 - 1, W28 + Hgt shr 1) and not CellFree(W26 - 1, W28 + Hgt + 2) and (W26 > 1) then
            begin
              Dec(W26);
              B8 := -1;
            end;
          end
          else if (W26 + $A < PlayerCol) and (FacingRight <> 0) then
            if CellFree(FrameWidth[Spr] + W26, W28 + Hgt shr 1) and not CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt) and
              (W26 < $FA6) then
            begin
              Inc(W26);
              B8 := 1;
            end;
        end;
        goto Drawn;
      Kind24:
        if B16 > 0 then
        begin
          if B16 = 1 then Inc(W26, B8);
          Inc(B16, FrameParity);
          if B16 > 3 then B16 := 3;
          Inc(W28, B16);
          if not CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then B16 := 0;
        end;
        if B10 > BF then
        begin
          B10 := 0;
          if B8 = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then
            begin
              if B16 = 0 then B16 := 1;
            end
            else
            begin
              if PlayerCol - $1E > W26 then B8 := 1;
              B16 := 0;
              if CellFree(W26, W28 + Hgt shr 1) and (W26 > 1) then
                Dec(W26)
              else
                B8 := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then
          begin
            if B16 = 0 then B16 := 1;
          end
          else
          begin
            if PlayerCol + $1E < W26 then B8 := -1;
            B16 := 0;
            if CellFree(FrameWidth[Spr] + W26, W28 + Hgt shr 1) and (W26 < $FA6) then
              Inc(W26)
            else
              B8 := -1;
          end;
        end;
        goto Drawn;
      Kind27:
        if ((BA = 6) and OnPlatform and (PlatformActor = I)) or ((PlayerCol - 4 < W26) and (PlayerCol + 8 > W26)) then
        begin
          if B17 >= B16 then
          begin
            if B17 = B16 then PlaySfxPan(B15, W26 - ScrollCol);
            if FrameParity <> 0 then
            begin
              Inc(B18);
              if B18 > 6 then B18 := 6;
            end;
            Inc(W28, B18);
          end
          else
            Inc(B17);
        end
        else
          B17 := 0;
        goto Drawn;
      Kind29:
        MoveDropActor(I, Spr, Hgt);
        goto Drawn;
      Kind2A:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := B_E42A + ScrollX and 3;
          PosX := W26;
          PosY := W28 - 2;
          Tag1 := $FA;
          Tag2 := B_3B8E;
        end;
        Inc(DrawQueueLen);
        B_3B8C := 1;
        goto Drawn;
      Kind2B:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := B_E42A + ScrollX and 3;
          PosX := W26;
          PosY := W28 - 2;
          Tag1 := $F9;
          Tag2 := B_3B8E;
        end;
        Inc(DrawQueueLen);
        B_3B8C := 1;
        goto Drawn;
      Kind2C:
        MoveBoss(I);
        goto Drawn;
      Kind2E:
        MoveStateActor(I, B_3B8E);
        goto Drawn;
      Kind2F:
        if B8 < 0 then
        begin
          if CellFree(W26 - AnimDefs^[B5].OffX[Spr] - 1, W28) then
            Dec(W26)
          else
            ActorUsed[I] := 0;
        end
        else if CellFree(FrameWidth[Spr] + W26 + 1, W28) then
          Inc(W26)
        else
          ActorUsed[I] := 0;
        if CellFree(W26, W28 + Hgt + 4) then
        begin
          Inc(W28, 4);
          if B8 < 0 then
            QueueAnim(B1E and $7F, W26, W28, B7, B_3B8D, B_3B8E)
          else
            QueueAnim(B1F and $7F, W26, W28, B7, B_3B8D, B_3B8E);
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
        if B1B = 0 then
        begin
          B1B := 1;
          B1A := $F8;
          B16 := $F8;
        end;
        if (FrameParity <> 0) and (ShortInt(B16) < 8) then Inc(B16);
        Inc(W28, ShortInt(B16));
        if not CellFree(W26 + 4, W28) then
        begin
          Inc(B1A);
          B16 := B1A;
          B19 := 2;
        end;
        if B8 < 0 then
        begin
          Dec(W26, FrameParity + 1);
          if not CellFree(W26, W28 - $14) then
          begin
            B18 := 2;
            ActorUsed[I] := 0;
            SpawnSpark(W26, W28, B1C, 0);
          end;
        end
        else
        begin
          Inc(W26, FrameParity + 1);
          if not CellFree(W26 + 6, W28 - $14) then
          begin
            B18 := 2;
            ActorUsed[I] := 0;
            SpawnSpark(W26, W28, B1C, 0);
          end;
        end;
        if B18 > 0 then
        begin
          Dec(B18);
          ShakeX := Random($11) + (-8);
        end;
        if B19 > 0 then
        begin
          Dec(B19);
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
        if W28 + Hgt - 3 > WaterLevel then
        begin
          if B10 > BF then
          begin
            B10 := 0;
            if B8 = -1 then
            begin
              if CellFree(W26 - 1, W28 + 2 + Hgt shr 1) and not CellFree(W26 - 1, W28 + 2 + Hgt) and (W26 > 1) then
                Dec(W26)
              else
                B8 := 1;
            end
            else if CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt shr 1) and
              not CellFree(FrameWidth[Spr] + W26, W28 + 2 + Hgt) and
              (W26 < $FA6) then
              Inc(W26)
            else
              B8 := -1;
          end;
        end
        else
        begin
          if B8 < 0 then
            QueueAnim(B16, W26, W28, B7, B_3B8D, B_3B8E)
          else
            QueueAnim(B17, W26, W28, B7, B_3B8D, B_3B8E);
          B_3B8C := 1;
        end;
        goto Drawn;
      Kind36:
        if W28 + Hgt - 3 > WaterLevel then
        begin
          if (B10 > BF) or (B1B < 2) or (B1B > Paths[B18][0]) then
          begin
            B10 := 0;
            Px := W26;
            Py := W28;
            if B1B >= Paths[B18][0] then
              B1B := 2
            else if B1B < 2 then
              B1B := 2
            else
              Inc(B1B);
            W26 := ActorTab[I].W22 + ShortInt(Paths[B18][B1B] shr 8);
            W28 := ActorTab[I].W24 + ShortInt(Paths[B18][B1B] and $FF);
            if W28 < WaterLevel then W28 := WaterLevel;
            if W26 > Px then
              B8 := 1
            else if W26 < Px then
              B8 := -1;
          end;
        end
        else
        begin
          if not CellFree(FrameWidth[Spr] shr 1 + W26, W28 + 2 + Hgt) then Inc(W28);
          if B8 < 0 then
            QueueAnim(B16, W26, W28, B7, B_3B8D, B_3B8E)
          else
            QueueAnim(B17, W26, W28, B7, B_3B8D, B_3B8E);
          B_3B8C := 1;
        end;
        goto Drawn;
      Kind37:
        if B17 < B16 then
          Inc(B17)
        else
        begin
          B17 := 0;
          if W26 < PlayerCol then
            B8 := 1
          else if W26 > PlayerCol then
            B8 := -1
          else
            B8 := 0;
        end;
        goto Drawn;
      Kind38:
        if W26 < PlayerCol then
          B8 := 1
        else if W26 > PlayerCol then
          B8 := -1
        else
          B8 := 0;
        if B17 = $FF then
        begin
          Dec(B1B);
          if B1B = 0 then B17 := 0;
        end
        else if B17 = 0 then
        begin
          if ((PlayerCol + 3) shr 2 = (FrameWidth[Spr] shr 1 + W26) shr 2) and (W28 - $40 < PlayerY) and
            (PlayerY < W28) then
          begin
            if PlayerCol > W26 then
              Dec(PlayerCol)
            else if PlayerCol < W26 then
              Inc(PlayerCol);
            HeroSpeedX := 0;
            if PlayerY < W28 then
              if PlayerY + B18 > W28 then
              begin
                B17 := B16;
                PlayerY := W28;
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
          PlayerY := W28;
          PlayerCol := W26;
          HeroSpeedX := 0;
          HeroSpeedY := 0;
          Dec(B17);
          if B17 = 0 then
          begin
            B17 := $FF;
            B1B := $C8;
            PlayerY := W28 - 6;
            PlayerVy := -15;
            B_E1F0 := 0;
            B_E1F2 := 0;
            IdleTimer := 0;
            PlaySfx(B15);
          end;
        end;
        goto Drawn;
      Kind39:
        if W28 + Hgt < WaterLevel then
        begin
          BE := 0;
          B_3B8C := 1;
        end
        else
        begin
          if W26 < PlayerCol then
            B8 := 1
          else if W26 > PlayerCol then
            B8 := -1
          else
            B8 := 0;
          Inc(B1B);
          if EventDefs[Idx][$D] < B1B then
          begin
            if FrameParity <> 0 then
              BE := B0D + 2
            else
              BE := 0;
            if B1B > EventDefs[Idx][$D] + B16 then B1B := 0;
          end
          else
            BE := 0;
        end;
        goto Drawn;
      Kind3A:
        if B16 = 0 then
        begin
          W22 := W26 shl 2;
          B16 := 1;
        end;
        if (W28 > 0) and CellFree(W22 shr 2, W28 - 1) then
          Dec(W28)
        else if CellFree((W22 - 1) shr 2, W28 - 1) then
        begin
          B8 := -1;
          Dec(W22);
          Dec(W28);
        end
        else if CellFree((W22 + 1) shr 2, W28 - 1) then
        begin
          B8 := 1;
          Inc(W22);
          Dec(W28);
        end
        else
          ActorUsed[I] := 0;
        Px := W22 + SinMul(8, GameTick shl 4 + I shl 7 + W28);
        W26 := Px shr 2;
        B_3B8D := Px and 3;
        if W28 < WaterLevel then ActorUsed[I] := 0;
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
        if (B_E429 < 3) or (BA <> 8) then
        begin
          if BA = 6 then
          begin
            if PlatformActor = I then
            begin
              PlatformDX := (W26 - PlatformDX) shl 2 + I_E1E4;
              PlatformDY := W28 - PlatformDY;
            end;
            with ActorTab[I] do
              if (W26 + $78 < ScrollCol) or (W28 + $C0 < ScrollY) or (W26 > ScrollCol + $C8) or (ScrollY + $180 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $1E then
          begin
            with ActorTab[I] do
              if (W26 + $20 < ScrollCol) or (W28 + $60 < ScrollY) or (W26 > ScrollCol + $68) or (ScrollY + $120 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $14 then
          begin
            with ActorTab[I] do
              if (W26 + $30 < ScrollCol) or (W28 + $80 < ScrollY) or (W26 > ScrollCol + $80) or (ScrollY + $120 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $A then
          begin
            with ActorTab[I] do
              if (W26 + $50 < ScrollCol) or (W28 + $A0 < ScrollY) or (W26 > ScrollCol + $A0) or (ScrollY + $140 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > 5 then
          begin
            with ActorTab[I] do
              if (W26 + $A0 < ScrollCol) or (W28 + $C0 < ScrollY) or (W26 > ScrollCol + $F0) or (ScrollY + $180 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end
          else
          begin
            with ActorTab[I] do
              if (W26 + $140 < ScrollCol) or (W28 + $140 < ScrollY) or (W26 > ScrollCol + $190) or (ScrollY + $200 < W28) or
                (W28 > $7FF) or (W26 > $7FF) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := 0;
                  EventSpawned^[B20][B21] := 0;
                  if B4 = $15 then
                  begin
                    SavedBlockUsed[B1B] := 0;
                    BlockPtrs[B1A] := SavedBlockPtr[B1B];
                    LevelTiles^[B20][B21] := B1A + (LevelTiles^[B20][B21] and $FF00);
                  end
                  else if B4 = $1C then
                    ReleaseBridge(I);
                end;
          end;
        end;
        if B_3B8C = 0 then
          if B8 < 0 then
            QueueAnim(B5, W26, W28, B7, B_3B8D, B_3B8E)
          else
            QueueAnim(B6, W26, W28, B7, B_3B8D, B_3B8E);
      end;
  ActorsPrevFrame := ActorsThisFrame;
end;

end.
