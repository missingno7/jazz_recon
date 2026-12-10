unit Actors;
{ Actors: the per-frame update of enemies, pickups, platforms and bosses, bridges, and the end of a level.

  UpdateActors runs once per frame over the 48 slots of ActorTab: firing, animation, one movement routine chosen by
  IntelType (jump table), removal far from the screen, and queueing the sprite. X is in columns of 4 pixels, y in
  pixels; angles are 1024 to the turn (SinMul, CosMul). A routine that queues its own sprites, or wants none, sets
  ActorDrawn. FrameParity alternates 0/1, so Inc(V, FrameParity) advances V every second frame. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  { Bridge plank: its y and the y it sags to at most. }
  BridgePt = record
    Y0, Y1: Integer;
  end;
  { Bridge: left end (X in columns, Y), the plank pressed down (Cur, 0 = none), last plank, plank sprite, distance of
    the planks in columns, sprite height. }
  BridgeRec = record
    Used: Byte;
    X: Integer;
    Y: Word;
    Cur, Last, Spr, Step, Hgt: Byte;
    Pts: array[0..31] of BridgePt;
  end;

procedure StartLevelEnd(CamY, CamX: Integer);
procedure StartBridge(ActorNo: Integer);
procedure ClearActors;
procedure UpdateActors;

var
  { Of the actor being updated: sprite already queued (or not wanted); sub-column shift 0..3; draw attributes
    (InFront + the hit flash colour 4..1 from ActorHitTimer) }
  ActorDrawn, ActorShift, ActorAttr: Byte;
  Bridges: array[0..3] of BridgeRec;
  { Owl boss: eggs still to lay, position and direction (its hatchlings follow them) }
  EggsLeft, OwlX, OwlY, OwlDir: Integer;
  Unread3DC0: array[0..4] of Integer;  { only cleared, by MoveDevanBoss }
  OwlTargetX: Integer;  { x the owl boss flies to, over the hero }

implementation

uses Clock, Anims, Audio, Vga, Globals, ShotFx;

const
  AnimNoMask = $7F; { stored animation byte: number (bit 7 is a flag in other fields) }
  MaxBridgePt = $1F; { last plank of a bridge, last point of the submarine boss's Bridges entries }
  LevelMax  = $7FF; { last column and last pixel row of a level }
  WalkMax   = $FA6; { right limit of walkers (beyond the 2048 columns: no effect) }

{ Level completed: lets the camera glide to (CamX, CamY) in pixels (CamMode 1) and computes the results. The enemy
  percentage is measured against the level file's total for this difficulty (Hard and Turbo share one); 1000 each for
  100 % enemies and 100 % items; time bonus 100 per full minute left, 1000 above nine minutes. The clock does not stop
  at 0 on Easy and Normal, so after 60 s of overtime the bonus is negative: shown in the tally, never paid. The bonuses
  are in PlayerScore units
  (tens of points: the score is displayed with a 0 appended), so 1000 adds 10000 to the displayed score although the
  bonus line itself shows 1000. }
procedure StartLevelEnd(CamY, CamX: Integer);
begin
  if SoundReady and not SpeakerOnly then SongPlaying := True;
  CamTargetY := CamY;
  CamTargetX := CamX;
  if CamTargetY < 0 then CamTargetY := 0;
  if CamTargetX < 0 then CamTargetX := 0;
  CamMode := 1;
  TallyTicks := 0;
  EnemyPctShown := 0;
  ItemPctShown := 0;
  UnusedPctShown := 0;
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

{ Sets up a bridge: claims a Bridges entry (the last one when all are taken) and computes how far each plank can sag,
  half a sine over the length. At most 32 planks (0 planks count as 32, the byte wraps). Original bug: one plank
  divides 512 by zero (runtime error 200). }
procedure StartBridge(ActorNo: Integer);
var
  BaseY, Ang, AngStep, I: Integer;
begin
  I := 0;
  while (Bridges[I].Used <> 0) and (I < 3) do Inc(I);
  with Bridges[I] do
    with ActorTab[ActorNo] do
    begin
      Modifier := mdPlatform;
      BridgeNo := I;
      Spr := AnimDefs^[WalkL].Frames[0];
      Step := PlankStep;
      Hgt := FrameHeight[Spr];
      Used := 1;
      X := ActX;
      Y := ActY;
      Cur := 0;
      Last := PlankCount - 1;
      if Last > 31 then Last := 31;
      AngStep := 512 div Last;
      Ang := 0;
      BaseY := ActY;
      for I := 0 to Last do
        with Pts[I] do
        begin
          Y0 := BaseY;
          Y1 := SinMul(SagDepth, Ang) + Y0;
          Inc(Ang, AngStep);
        end;
    end;
end;

{ Frees the Bridges entry of a bridge actor (claimed by StartBridge) so that the next bridge can reuse it. Called when
  ClearActors removes all actors and when UpdateActors drops a bridge that is far off screen. }
procedure ReleaseBridge(ActorNo: Integer);
begin
  Bridges[ActorTab[ActorNo].BridgeNo].Used := 0;
end;

{ Bridge: the plank under the hero sinks one pixel per frame to its limit and carries him (OnBridge); without him it
  rises one pixel every second frame. The other planks follow quarter sines from both ends. Queues the planks. }
procedure UpdateBridge(ActorNo: Integer);
var
  Ang, AngStep, Px, I, Count, Sag: Integer;
  Hit: Boolean;
begin
  with Bridges[ActorTab[ActorNo].BridgeNo] do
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
      Count := Cur;
      Sag := Pts[Cur].Y0 - Y;
      AngStep := 256 div Count;
      Ang := 0;
      for I := 0 to Cur - 1 do
        with Pts[I] do
        begin
          Y0 := Y + SinMul(Sag, Ang);
          Inc(Ang, AngStep);
        end;
      Count := Last - Cur + 1;
      AngStep := 256 div Count;
      for I := Cur + 1 to Last do
        Pts[I].Y0 := Y - SinMul(Sag, (I - Last) * AngStep);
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
          Attr := ActorAttr;
          Inc(DrawQueueLen);
        end;
        Inc(Px, Step);
      end;
  end;
end;

{ itGlider: sine in x and cosine in y around the origin, independent radii, speeds and start angles; a negative Facing
  in the event runs it backwards. DX is in pixels: the column is its quotient by 4, AnimFrame the sub-column rest
  (kept in DeathSparkL for the platform motion); pixel -1 is skipped. }
procedure MoveGlider(ActorNo: Integer);
var
  Anim, OldX, DY, DX, Spare, CentreX, CentreY: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if EventDefs[ActorTab[ActorNo].EventNo].Facing < 0 then
    begin
      DX := SinMul(RadiusX, PhaseX * 4 + (-GameTick) * SpeedX);
      DY := CosMul(RadiusY, PhaseY * 4 + (-GameTick) * SpeedY);
    end
    else
    begin
      DX := SinMul(RadiusX, SpeedX * GameTick + PhaseX * 4);
      DY := CosMul(RadiusY, SpeedY * GameTick + PhaseY * 4);
    end;
    CentreX := OrgX;
    CentreY := OrgY;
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
    ActX := DX div 4 + CentreX;
    ActY := CentreY + DY;
    if ActX > OldX then
    begin
      Facing := 1;
      Anim := WalkR;
    end
    else
    begin
      Facing := -1;
      Anim := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[Anim].Frames[0];
      PosX := AnimDefs^[Anim].OffX[0] + ActX;
      PosY := AnimDefs^[Anim].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
    ActorDrawn := 1;
  end;
end;

{ itPendulum: like itGlider, but along an arc: the angle itself is a sine (a quarter turn to each side of straight
  down), driven by the event's Facing + 1. }
procedure MovePendulum(ActorNo: Integer);
var
  Anim, OldX, V3, DX, Ang, V6, V7, V8, CentreX, CentreY, V11: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := SinMul(256, PhaseX * 4 + GameTick * (EventDefs[ActorTab[ActorNo].EventNo].Facing + 1));
    CentreX := OrgX;
    CentreY := OrgY;
    DX := SinMul(RadiusX, Ang);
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
    ActX := DX div 4 + CentreX;
    ActY := CosMul(RadiusY, Ang) + CentreY;
    if ActX > OldX then
    begin
      Facing := 1;
      Anim := WalkR;
    end
    else
    begin
      Facing := -1;
      Anim := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[Anim].Frames[0];
      PosX := AnimDefs^[Anim].OffX[0] + ActX;
      PosY := AnimDefs^[Anim].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
    ActorDrawn := 1;
  end;
end;

{ itChainSpinner: hub, LinkCount chain links LinkGap pixels apart and the ball one gap further out, turning by the
  event's Facing + 1 per frame. }
procedure MoveChainSpinner(ActorNo: Integer);
var
  Anim, OldX, V3, DX, Ang, Link, Radius: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := ChainPhase * 4 + GameTick * (EventDefs[ActorTab[ActorNo].EventNo].Facing + 1);
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := HubSpr;
      PosX := OrgX;
      PosY := OrgY;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
    Radius := LinkGap;
    for Link := 1 to LinkCount do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Radius, Ang);
        SprNo := LinkSpr;
        Attr := ActorAttr;
        if DX < 0 then
        begin
          Mode := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Mode := DX and 3;
        PosX := OrgX + DX div 4;
        PosY := OrgY + CosMul(Radius, Ang);
        Inc(DrawQueueLen);
        Inc(Radius, LinkGap);
      end;
    DX := SinMul(Radius, Ang);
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
    ActY := OrgY + CosMul(Radius, Ang);
    if ActX > OldX then
    begin
      Facing := 1;
      Anim := WalkR;
    end
    else
    begin
      Facing := -1;
      Anim := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[Anim].Frames[0];
      PosX := AnimDefs^[Anim].OffX[0] + ActX;
      PosY := AnimDefs^[Anim].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
    ActorDrawn := 1;
  end;
end;

{ itChainPendulum: the chain of itChainSpinner swinging a quarter turn to each side of straight down. }
procedure MoveChainPendulum(ActorNo: Integer);
var
  Anim, OldX, V3, DX, Ang, Cx, Cy, Link, CentreX, CentreY, Radius: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    Ang := ChainPhase * 4 + GameTick * (EventDefs[ActorTab[ActorNo].EventNo].Facing + 1);
    Ang := SinMul(256, Ang);
    CentreX := OrgX;
    CentreY := OrgY;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := HubSpr;
      PosX := CentreX;
      PosY := CentreY;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
    Radius := LinkGap;
    for Link := 1 to LinkCount do
      with DrawQueue[DrawQueueLen] do
      begin
        DX := SinMul(Radius, Ang);
        SprNo := LinkSpr;
        Attr := ActorAttr;
        if DX < 0 then
        begin
          Mode := 3 - (-DX and 3);
          Dec(DX, 4);
        end
        else
          Mode := DX and 3;
        PosX := DX div 4 + CentreX;
        PosY := CosMul(Radius, Ang) + CentreY;
        Inc(DrawQueueLen);
        Inc(Radius, LinkGap);
      end;
    Cx := ActX;  { Cx, Cy: never read }
    Cy := ActY;
    DX := SinMul(Radius, Ang);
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
    ActorDrawn := 1;
    ActX := DX div 4 + CentreX;
    ActY := CosMul(Radius, Ang) + CentreY;
    if ActX > OldX then
    begin
      Facing := 1;
      Anim := WalkR;
    end
    else
    begin
      Facing := -1;
      Anim := WalkL;
    end;
    with DrawQueue[DrawQueueLen] do
    begin
      SprNo := AnimDefs^[Anim].Frames[0];
      PosX := AnimDefs^[Anim].OffX[0] + ActX;
      PosY := AnimDefs^[Anim].OffY[0] + ActY;
      Mode := AnimFrame;
      Attr := ActorAttr;
      Inc(DrawQueueLen);
    end;
  end;
end;

{ itSnake: the head follows path PathNo, SegCount body segments and a tail tip follow SegGap path steps apart. Path
  entries: [0] = length, from [2] on x offset (columns) in the high byte and y offset (pixels) in the low byte, both
  signed, relative to the origin. }
procedure MoveSnake(ActorNo: Integer);
var
  Spare, CentreX, CentreY, Pos, Seg, OldX, OldY: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if MoveTimer > MoveDelay then
    begin
      MoveTimer := 0;
      Inc(PathPos);
      if PathPos >= Paths[PathNo, 0] then PathPos := 2;
    end;
    CentreX := OrgX;
    CentreY := OrgY;
    Pos := PathPos - (SegCount + 2) * SegGap;
    if Pos < 0 then Pos := Paths[PathNo, 0] + Pos;
    if Pos < 2 then Pos := 2;
    QueueAnim(TailAnim, ShortInt(Paths[PathNo, Pos] shr 8) + CentreX, ShortInt(Paths[PathNo, Pos] and $FF) + CentreY,
      AnimFrame, 0, ActorAttr);
    for Seg := SegCount downto 1 do
    begin
      Pos := PathPos - (Seg + 1) * SegGap;
      if Pos < 0 then Pos := Paths[PathNo, 0] + Pos;
      if Pos < 2 then Pos := 2;
      QueueAnim(SegAnim, ShortInt(Paths[PathNo, Pos] shr 8) + CentreX, ShortInt(Paths[PathNo, Pos] and $FF) + CentreY,
        AnimFrame, 0, ActorAttr);
    end;
    OldX := ActX;
    OldY := ActY;
    ActX := ShortInt(Paths[PathNo, PathPos] shr 8) + CentreX;
    ActY := ShortInt(Paths[PathNo, PathPos] and $FF) + CentreY;
    if ActX > OldX then
      Facing := 1
    else if ActX < OldX then
      Facing := -1;
  end;
end;

{ itDevonShip, in two stages. Above half its hit points it flies a figure of eight. Then it throws off its upper part
  (the chained animation of WalkL/WalkR), takes the animations in DeathSparkL/R and hops along the floor, turning at
  walls; landing on an intact tile of row 14 it trembles for 20 frames and breaks the tile (into tile 5). Row, tile
  and debris animation fit only its own level. }
procedure MoveDevonShip(ActorNo, Spr, Unused: Integer);
var
  DX, DY, EdgeX: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if Hitpoints > EventDefs[EventNo].Hitpoints div 2 then
    begin
      DX := CosMul(FlyRadiusX, FlyPhase * 4);
      DY := SinMul(FlyRadiusY, FlyPhase * 8);
      Inc(FlyPhase);
      ActX := OrgX + DX;
      ActY := OrgY + DY;
      if FlyPhase < $80 then
        Facing := -1
      else
        Facing := 1;
    end
    else
    begin
      if DeathSparkL and AnimNoMask <> WalkL then
      begin
        if Facing < 0 then
          SpawnFxLoop(AnimDefs^[WalkL].NextDX + ActX, AnimDefs^[WalkL].NextDY + ActY, -1, 1, AnimDefs^[WalkL].Next)
        else
          SpawnFxLoop(AnimDefs^[WalkR].NextDX + ActX, AnimDefs^[WalkR].NextDY + ActY, 1, 1, AnimDefs^[WalkR].Next);
        WalkL := DeathSparkL and AnimNoMask;
        FireL := DeathSparkL and AnimNoMask;
        WalkR := DeathSparkR and AnimNoMask;
        FireR := DeathSparkR and AnimNoMask;
      end;
      if StuckTime = 0 then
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
        Inc(ActY, HopSpeed);
        if (GameTick and 3 = 0) and (HopSpeed < 7) then Inc(HopSpeed);
        if ActY >= $1A2 then
        begin
          if Facing < 0 then
            EdgeX := 7
          else
            EdgeX := $D;
          if Byte(LevelTiles^[(ActX + EdgeX) shr 3, 14]) <> 5 then StuckTime := 1;
          HopSpeed := -7;
        end;
      end
      else
      begin
        Inc(StuckTime);
        FireTimer := 0;
        if StuckTime > $14 then
        begin
          if Facing < 0 then
            EdgeX := 7
          else
            EdgeX := $D;
          LevelTiles^[(ActX + EdgeX) shr 3, 14] := 5;
          with DrawQueue[DrawQueueLen] do
          begin
            SprNo := 5;
            PosX := (ActX + EdgeX) shr 3 shl 3;
            PosY := $1C0;
            Mode := dmTile;
          end;
          Inc(DrawQueueLen);
          for LoopIdx := 0 to 7 do
            SpawnFxSprite(ActX + EdgeX + Random(5), ActY + $1E + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[44].Frames[LoopIdx]);
          StuckTime := 0;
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

{ itDashBoss. DashPhase 0..2: three passes along an arch over the origin, 128 frames each; 4 and 5: rushes at the tile
  column the hero stood in, at most 128 frames or until a wall; 6..9: stands and fires four times at the hero; 10:
  rushes back to 80 columns right of the origin and starts again. }
procedure MoveDashBoss(ActorNo: Integer);
var
  OldX, OldY, V3, Dx, Dy, EdgeX: Integer;
begin
  with ActorTab[ActorNo] do
    if DashPhase < 3 then
    begin
      FireTimer := 0;
      if CosMul($80, DashStep * 4 + $100) > 0 then
        Facing := 1
      else
        Facing := -1;
      Dx := SinMul($50, DashStep * 4 + $100);
      Dy := $14 - SinMul($28, DashStep * 8 + $300);
      Inc(DashStep);
      if DashStep and $7F = 0 then Inc(DashPhase);
      ActX := OrgX + Dx;
      ActY := OrgY + Dy;
    end
    else
    begin
      if DashPhase = 3 then
      begin
        DashStep := 0;
        DashPhase := 4;
      end;
      if (DashStep = 0) and ((DashPhase = 4) or (DashPhase = 5)) then
      begin
        DashStep := 0;
        DashTile := (PlayerX + $10) shr 5;
      end;
      if (DashStep = 0) and (DashPhase = $A) then
      begin
        Dx := $50;
        DashTile := (OrgX + Dx) shr 3;
      end;
      if DashPhase in [4..5, $A] then
          begin
            FireTimer := 1;
            OldX := ActX;
            OldY := ActY;
            if DashStep < $80 then
            begin
              ActX := ActX - (ActX - DashTile * 8) * DashStep div $80;
              if ActX < OldX then
              begin
                Facing := -1;
                EdgeX := 0;
              end
              else
              begin
                if ActX > OldX then Facing := 1;
                EdgeX := $E;
              end;
              if not CellFree(ActX + EdgeX, ActY + $14) and not CellFree(ActX + EdgeX, ActY + $28) then
                DashStep := $80
              else
                Inc(DashStep);
            end;
            if DashStep > $7F then
            begin
              DashStep := 0;
              Inc(DashPhase);
              if DashPhase > $A then DashPhase := 0;
              if DashPhase = 6 then FireTimer := FireSpeed - 1;
            end;
          end
      else
        begin
          if PlayerCol < ActX then
            Facing := -1
          else
            Facing := 1;
          if FireTimer = 0 then Inc(DashPhase);
        end;
    end;
end;

{ itBigBoss: walks left, leaps at the left wall, hops out of the corner, pulls the hero with the evil eye and walks
  home. Its animation numbers are fixed. }
procedure MoveBigBoss(ActorNo: Integer; Tag: Integer);
var
  Anim: Integer;
begin
  Anim := 0;
  with ActorTab[ActorNo] do
  begin
    AnimTimer := 0;
    case State of
      0:  { walks left to column 40 }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            ActX := OrgX;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            Facing := -1;
          end;
          Dec(ActX);
          if GameTick mod 5 = 0 then Inc(AnimFrame);
          Anim := 1;
          if ActX < $28 then
          begin
            StateTime := 0;
            State := 1;
          end;
        end;
      1:  { jumps left against the wall, lands facing right }
        begin
          if StateTime = 0 then
          begin
            VSpeed := -9;
            Facing := -1;
          end;
          if Facing = -1 then
          begin
            Inc(ActY, VSpeed);
            if ActX > 0 then Dec(ActX);
            if StateTime and 3 = 0 then Inc(VSpeed);
            if VSpeed < 0 then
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
            if Facing = -1 then ShakeTime := 5;
            Facing := 1;
            Anim := 4;
            AnimFrame := 0;
          end
          else
            FireTimer := 0;
          Inc(StateTime);
          if StateTime > $C8 then
          begin
            StateTime := 0;
            State := 2;
          end;
        end;
      2:  { hops back to the right }
        begin
          if StateTime = 0 then VSpeed := -3;
          FireTimer := 0;
          Inc(ActY, VSpeed);
          if ActX < $50 then Inc(ActX);
          if StateTime and 3 = 0 then Inc(VSpeed);
          if VSpeed < 0 then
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
              StateTime := $C8;
              ShakeTime := 4;
            end;
          Inc(StateTime);
          if StateTime > $C8 then
          begin
            StateTime := 0;
            State := 3;
          end;
        end;
      3:  { evil eye: draws the hero towards it for 200 frames }
        begin
          if StateTime < 4 then ShakeY := Random($14) + (-10);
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
          Inc(StateTime);
          if StateTime > $C8 then
          begin
            StateTime := 0;
            State := 4;
          end;
        end;
      4:  { walks right to its origin }
        begin
          if StateTime = 0 then Facing := 1;
          Inc(ActX);
          if GameTick mod 5 = 0 then Inc(AnimFrame);
          Anim := 2;
          if ActX >= OrgX then
          begin
            StateTime := 0;
            State := 0;
          end;
        end;
    end;
    if ShakeTime > 0 then
    begin
      Dec(ShakeTime);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, Tag);
    ActorDrawn := 1;
  end;
end;

{ itOwlEgg: an egg laid by the owl boss; Foot = height of its base, Par16 = animation of the shell pieces, Par17 =
  fall speed. The hatchlings spread by slot number over a fifth of a turn each. }
procedure MoveOwlEgg(Foot, ActorNo: Integer);
var
  Ang, I: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    case State of
      0:  { egg falls, hurting }
        begin
          Modifier := mdEnemy;
          if GameTick and 3 = 0 then Inc(Par17);
          Inc(ActY, Par17);
          AnimFrame := 0;
          if not CellFree(ActX + 3, ActY + Foot) then
          begin
            State := 1;
            StateTime := 0;
            ShakeTime := 4;
          end;
        end;
      1:  { harmless egg cracks, 3 x 60 frames }
        begin
          Modifier := mdNothing;
          Inc(StateTime);
          if StateTime < $3C then
            AnimFrame := 0
          else if StateTime < $78 then
            AnimFrame := 1
          else if StateTime < $B4 then
            AnimFrame := 2
          else
          begin
            State := 2;
            StateTime := 0;
          end;
        end;
      2:  { bursts }
        begin
          Modifier := mdNothing;
          StateTime := 1;
          for I := 0 to 5 do
            SpawnFxSprite(ActX + Random(5), ActY + Random($14), Random(4) + (-1), Random($10) + (-8),
              AnimDefs^[Par16].Frames[I]);
          State := 3;
        end;
      3:  { hatchling flies up to the owl, 128 frames }
        begin
          Modifier := mdEnemy;
          if ActY < OwlY then
            Inc(ActY)
          else if ActY > OwlY then
            Dec(ActY);
          if ActX < OwlX then
            Facing := 1
          else if ActX > OwlX then
            Facing := -1
          else
            Facing := 0;
          if OwlY + $40 > ActY then Inc(ActX, Facing);
          if Facing < 0 then
            QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorAttr)
          else
            QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorAttr);
          ActorDrawn := 1;
          Inc(StateTime);
          if StateTime > $80 then
          begin
            StateTime := 0;
            State := 4;
          end;
        end;
      4:  { circles the owl }
        begin
          Ang := GameTick * -8 + ActorNo mod 5 * $CD;
          ActX := OwlX + 4 + SinMul($10, Ang);
          ActY := OwlY + $18 + CosMul($2D, Ang);
          if OwlDir = 0 then
            if OwlY + $18 > ActY then
              QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorAttr)
            else
              QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorAttr)
          else if OwlDir < 0 then
            QueueAnim($2A, ActX, ActY, GameTick shr 2, 0, ActorAttr)
          else
            QueueAnim($2B, ActX, ActY, GameTick shr 2, 0, ActorAttr);
          ActorDrawn := 1;
        end;
    end;
    if ShakeTime > 0 then
    begin
      Dec(ShakeTime);
      ShakeY := Random(10) + (-5);
    end;
  end;
end;

{ itOwlBoss: lays five eggs (event 4) over the hero, then patrols. Par16 = eggs laid, Par19 = animation step of the
  egg it carries (FireL/FireR); BossHitGuard is set while eggs are left. }
procedure MoveOwlBoss(ActorNo: Integer);
var
  V1, EggAnim, Anim: Integer;
  Pad: array[0..4] of Integer;
begin
  Anim := 0;
  EggAnim := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    case State of
      0:  { start }
        begin
          EggsLeft := 5;
          State := 1;
        end;
      1:  { carries an egg to the column the hero was in }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            OwlTargetX := PlayerCol;
            if (OwlTargetX > OrgX - $10) and (OwlTargetX < OrgX) then
              OwlTargetX := OrgX - $10
            else if (OwlTargetX < OrgX + $20) and (OwlTargetX >= OrgX) then
              OwlTargetX := OrgX + $20;
            ActX := OrgX;
            ActY := OrgY + $20 - AnimDefs^[1].FootOfs;
            Facing := -1;
          end;
          EggAnim := 0;
          if ActX > OwlTargetX then
          begin
            Dec(ActX);
            Facing := -1;
            Anim := WalkL;
            EggAnim := FireL;
          end
          else if ActX < OwlTargetX then
          begin
            Inc(ActX);
            Facing := 1;
            Anim := WalkR;
            EggAnim := FireR;
          end;
          if (EggAnim <> 0) and (Par16 < 5) then
            QueueAnim(EggAnim, AnimDefs^[Anim].HotX + ActX, AnimDefs^[Anim].HotY + ActY, Par19, 0, InFront);
          if ActX = OwlTargetX then
          begin
            State := 2;
            StateTime := 0;
          end;
          if GameTick mod 5 = 0 then Inc(AnimFrame);
        end;
      2:  { lays it }
        if Par16 < 5 then
        begin
          Dec(EggsLeft);
          Inc(Par16);
          SpawnActor(4, AnimDefs^[Anim].HotX + ActX, ActY + $14 + AnimDefs^[Anim].HotY, InFront);
          State := 3;
          Facing := 0;
        end
        else
          State := 5;
      3:  { flies home }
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
            StateTime := 0;
            State := 4;
          end;
        end;
      4:  { waits 200 frames }
        begin
          AnimFrame := 1;
          Anim := WalkL;
          Inc(StateTime);
          if StateTime > $C8 then
          begin
            StateTime := 0;
            State := 1;
          end;
        end;
      5:  { all eggs laid: flies back and forth }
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
    if EggsLeft > 0 then BossHitGuard := True;
    if ShakeTime > 0 then
    begin
      Dec(ShakeTime);
      ShakeY := Random($14) + (-10);
    end;
    OwlX := ActX;
    OwlY := ActY;
    OwlDir := Facing;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, ActorAttr);
    ActorDrawn := 1;
  end;
end;

{ itTankBoss: walks between walls and changes weapon after every volley: shot type 4 (bossSHOT) with the firing
  animations in the event's Par18/Par19, or 9, which starts an itBouncer, with FireL/FireR. }
procedure MoveTankBoss(Frame, Foot, ActorNo: Integer);
begin
  with ActorTab[ActorNo] do
  begin
    if FireTimer = 0 then
      if FireType = 4 then
      begin
        FireType := 9;
        FireL := EventDefs[EventNo].FireL;
        FireR := EventDefs[EventNo].FireR;
      end
      else
      begin
        FireType := 4;
        FireL := EventDefs[EventNo].Par18;
        FireR := EventDefs[EventNo].Par19;
      end;
    if MoveTimer > MoveDelay then
    begin
      MoveTimer := 0;
      if Facing = -1 then
      begin
        if CellFree(ActX - 1, ActY + 2 + Foot shr 1) and (ActX > 1) then
          Dec(ActX)
        else
          Facing := 1;
      end
      else if CellFree(FrameWidth[Frame] + ActX, ActY + 2 + Foot shr 1) then
        Inc(ActX)
      else
        Facing := -1;
    end;
  end;
end;

{ itSlamBoss: walks to the wall, leaps across towards the hero and lands with a shake, walks back to its origin. }
procedure MoveSlamBoss(ActorNo, Unused: Integer);
var
  Anim, Pad: Integer;
begin
  Anim := 0;
  with ActorTab[ActorNo] do
  begin
    AnimTimer := 0;
    case State of
      0:  { walks to the wall ahead }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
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
              StateTime := 0;
              State := 1;
            end;
          end
          else
          begin
            Inc(ActX);
            Anim := WalkR;
            if not CellFree(ActX + $14, OrgY) then
            begin
              StateTime := 0;
              State := 1;
            end;
          end;
          if GameTick and 3 = 0 then Inc(AnimFrame);
        end;
      1:  { turns to the hero }
        begin
          Par19 := PlayerCol shr 3;
          if Par19 < ActX shr 3 then
            Facing := -1
          else
            Facing := 1;
          State := 3;
        end;
      2:  { walks home }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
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
            StateTime := 0;
            State := 0;
          end;
          if GameTick and 3 = 0 then Inc(AnimFrame);
        end;
      3:  { leap: half a sine, 120 pixels high }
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
          Inc(StateTime);
          ActY := OrgY + $20 - AnimDefs^[1].FootOfs - SinMul($78, StateTime shl 3);
          if StateTime = $3E then ShakeTime := 5;
          if StateTime > $3F then
          begin
            StateTime := 0;
            State := 2;
          end;
          if GameTick and $F = 0 then Inc(AnimFrame);
        end;
    end;
    if ShakeTime > 0 then
    begin
      Dec(ShakeTime);
      ShakeY := Random($14) + (-10);
    end;
    QueueAnim(Anim, ActX, ActY, AnimFrame, 0, ActorAttr);
    ActorDrawn := 1;
  end;
end;

{ itZoonikBoss: fires bursts of 32 frames (Par19 counts them down, a shot every 8) from its origin and from column 16,
  changing places in turn by running and by vanishing. On hard and turbo it turns round to shoot a standing hero
  behind it. The animation step and the two "which way next time" flags live in its event template (AnimFrame, Par16,
  Par17), StateTime only marks a state as entered. }
procedure MoveZoonikBoss(ActorNo: Integer);
var
  Frame, Anim, Pad: Integer;
begin
  Anim := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    Frame := EventDefs[EventNo].AnimFrame;
    case State of
      0:  { right place, facing left: one burst }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            ActX := OrgX;
            ActY := OrgY + $20 - $2C;
            Frame := 0;
            Facing := -1;
          end;
          if Par19 > 0 then
          begin
            if (DifficultyLevel > 1) and (PlayerCol > ActX) and (not Crouching) then
            begin
              Anim := $7F;
              Dec(Par19);
              if Par19 = 0 then Frame := 4 else Frame := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                SpawnFxOnce(ActX + 6, ActY + $10, 0, 0, $7C);
                FireShot(ActX + 6, ActY + $16, 1, FireType, 0);
              end;
            end
            else
            begin
              Anim := $7E;
              Dec(Par19);
              if Par19 = 0 then Frame := 4 else Frame := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                SpawnFxOnce(ActX + 2, ActY + $10, 0, 0, $7D);
                FireShot(ActX, ActY + $16, -1, FireType, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Frame);
            if (Par19 = 0) and (Frame = 3) then
            begin
              Par19 := $20;
              Anim := $7E;
              Frame := 0;
            end
            else
              Anim := 5;
            if Frame = 6 then
            begin
              if EventDefs[EventNo].Par17 = 1 then
              begin
                State := 1;
                EventDefs[EventNo].Par17 := 0;
              end
              else
              begin
                State := 3;
                EventDefs[EventNo].Par17 := 1;
              end;
              StateTime := 0;
              Frame := 5;
            end;
          end;
        end;
      1:  { goes away }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Frame := 0;
          end;
          Anim := 3;
          if GameTick and 3 = 0 then Inc(Frame);
          if AnimDefs^[Anim].Count = Frame then
          begin
            StateTime := 0;
            State := 2;
            Dec(Frame);
          end;
        end;
      2:  { comes out at the left place }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Frame := 0;
            ActX := $10;
          end;
          Anim := 4;
          if GameTick and 3 = 0 then Inc(Frame);
          if AnimDefs^[Anim].Count = Frame then
          begin
            StateTime := 0;
            State := 4;
            Dec(Frame);
          end;
        end;
      3:  { runs to the left place }
        begin
          Anim := 1;
          Dec(ActX);
          if GameTick and 3 = 0 then Inc(Frame);
          if ActX = $10 then
          begin
            StateTime := 0;
            State := 4;
          end;
        end;
      4:  { left place, facing right: one burst }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Frame := 0;
            Facing := 1;
          end;
          if Par19 > 0 then
          begin
            if (DifficultyLevel > 1) and (PlayerCol < ActX) and (not Crouching) then
            begin
              Anim := $7E;
              Dec(Par19);
              if Par19 = 0 then Frame := 4 else Frame := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                SpawnFxOnce(ActX + 2, ActY + $10, 0, 0, $7D);
                FireShot(ActX, ActY + $16, -1, FireType, 0);
              end;
            end
            else
            begin
              Anim := $7F;
              Dec(Par19);
              if Par19 = 0 then Frame := 4 else Frame := GameTick and 1;
              if GameTick and 7 = 0 then
              begin
                SpawnFxOnce(ActX + 6, ActY + $10, 0, 0, $7C);
                FireShot(ActX + 6, ActY + $16, 1, FireType, 0);
              end;
            end;
          end
          else
          begin
            if GameTick and 3 = 0 then Inc(Frame);
            if (Par19 = 0) and (Frame = 3) then
            begin
              Par19 := $20;
              Anim := $7F;
              Frame := 0;
            end
            else
              Anim := 6;
            if Frame = 6 then
            begin
              if EventDefs[EventNo].Par16 = 0 then
              begin
                State := 5;
                EventDefs[EventNo].Par16 := 1;
              end
              else
              begin
                State := 7;
                EventDefs[EventNo].Par16 := 0;
              end;
              StateTime := 0;
              Frame := 5;
            end;
          end;
        end;
      5:  { goes away }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Frame := 0;
          end;
          Anim := 3;
          if GameTick and 3 = 0 then Inc(Frame);
          if AnimDefs^[Anim].Count = Frame then
          begin
            StateTime := 0;
            State := 6;
            Dec(Frame);
          end;
        end;
      6:  { comes out at the right place }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Frame := 0;
            ActX := OrgX;
          end;
          Anim := 4;
          if GameTick and 3 = 0 then Inc(Frame);
          if AnimDefs^[Anim].Count = Frame then
          begin
            StateTime := 0;
            State := 0;
            Dec(Frame);
          end;
        end;
      7:  { runs to the right place }
        begin
          Anim := 2;
          Inc(ActX);
          if GameTick and 3 = 0 then Inc(Frame);
          if ActX = OrgX then
          begin
            StateTime := 0;
            State := 0;
          end;
        end;
    end;
    QueueAnim(Anim, ActX, ActY, Frame, 0, ActorAttr);
    EventDefs[EventNo].AnimFrame := Frame;
    ActorDrawn := 1;
  end;
end;

{ Replaces a level tile (its event number too) and queues it to be redrawn. }
procedure SetTile(Col, Row, Tile: Integer);
begin
  with DrawQueue[DrawQueueLen] do
  begin
    SprNo := Tile;
    PosX := Col shl 3;
    PosY := Row shl 5;
    Mode := dmTile;
  end;
  Inc(DrawQueueLen);
  LevelTiles^[Col][Row] := Tile;
end;

{ SpawnActor with two parameters for minions: starts event Ev at (X, Y) as a child of slot Parent. }
procedure SpawnMinion(Ev, X, Y, Parent, Phase: Integer);
var
  I: Integer;
begin
  if (Ev > 0) and (Ev < $7A) then
  begin
    I := -1;
    repeat
      Inc(I);
      if I > MaxActor then Break;
    until not ActorUsed[I];
    if I <= MaxActor then
    begin
      ActorUsed[I] := True;
      MoveBytes(EventDefs[Ev], ActorTab[I], 32);
      with ActorTab[I] do
      begin
        EventNo := I;
        PlatformActor := I;
        AnimFrame := 0;
        OrbitPhase := Phase;
        ParentNo := Parent;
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

{ itDevanBoss: three targets in turn by remaining hit points (above 2/3, above 1/3, the rest): the left dome, the right
  dome and the middle of the machine; leaving one breaks its tiles. Whenever no itDevanBird lives, three more (event $74)
  come out of the hatch. Two figures are only decoration: the guard holding the princess, moving at random times (Par18),
  and Devan, shocked when the machine is hit (Par17). Par19 = full hit points.
  Positions, tiles and animations belong to one level. }
procedure MoveDevanBoss(ActorNo: Integer);
var
  Unused, I, Stage, Frame, J, Birds: Integer;
begin
  Unused := 0;
  with ActorTab[ActorNo] do
  begin
    FireTimer := 0;
    AnimTimer := 0;
    if Par19 < Hitpoints then
    begin
      Par19 := Hitpoints;
      EggsLeft := 0;
      for I := 0 to 2 do Unread3DC0[I] := 0;
    end;
    if Hitpoints > Par19 * 2 div 3 then
    begin
      Stage := 3;
      ActX := $80;
      ActY := $E0;
      Facing := -1;
      WalkL := $1D;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorAttr);
    end
    else if Hitpoints > Par19 div 3 then
    begin
      if LevelTiles^[$10][7] = $A3 then
      begin
        SpawnFxSprite($80, $E0, 1, -3, AnimDefs^[$1D].Frames[0]);
        SetTile($10, 7, $A0);
      end;
      Stage := 2;
      ActX := $95;
      ActY := $E0;
      Facing := -1;
      WalkL := $1E;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorAttr);
    end
    else
    begin
      if LevelTiles^[$12][7] = $A5 then
      begin
        SpawnFxSprite($95, $E0, -1, -3, AnimDefs^[$1E].Frames[0]);
        SetTile($12, 7, $A2);
      end;
      Stage := 1;
      ActX := $82;
      ActY := $E0;
      Facing := -1;
      WalkL := $1F;
      AnimFrame := 0;
      QueueAnim(WalkL, ActX, ActY, AnimFrame, 0, ActorAttr);
    end;
    Frame := (GameTick and $3F) shr 3;
    QueueAnim(3, $A4, $B0, Frame, 0, 0);
    if Frame = 4 then
    begin
      Birds := 0;
      for J := 0 to MaxActor do
        if ActorUsed[J] and (ActorTab[J].IntelType = itDevanBird) then
        begin
          Inc(Birds);
          Break;
        end;
      if Birds = 0 then
      begin
        SpawnMinion($74, $A8, $BE, ActorNo, 0);
        SpawnMinion($74, $A8, $BE, ActorNo, 0);
        SpawnMinion($74, $A8, $BE, ActorNo, 0);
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
    ActorDrawn := 1;
  end;
end;

{ itDevanBird: wanders towards the hero on a drifting Lissajous figure around him that tightens over time. OrgX holds its
  x in pixels, OrgY the figure's size (at first the distance to the hero, down to 160), Par19 its angle. One hit
  point, none once its parent is dead. Up to two pixels per frame on hard and turbo where no wall is in the way.
  Original bug: the start size compares the signed offsets Dx > Dy where |Dx| > |Dy| was meant. }
procedure MoveDevanBird(ActorNo: Integer);
var
  Pad: array[0..3] of Integer;
  Dx, Dy, Tx, Ty: Integer;
begin
  with ActorTab[ActorNo] do
  begin
    if State = 0 then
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
      State := 1;
    end;
    if ActorTab[ParentNo].Hitpoints <= 0 then Hitpoints := 0;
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
    ActorDrawn := 1;
  end;
end;

{ itSubmarineBoss: floats on the water line (column StartX, swaying 160 pixels) ringed by 3 + DifficultyLevel
  itSpikeMines (event $74); Par18 = radius of the ring, pulsating. 256 calm frames alternate with 1024 of whirlpool of 32
  bubbles (Par17 = animation period, counts down; the first 900 draw a submerged hero within 120 pixels one pixel per
  frame towards the boss once the spin is fast, then the bubbles die down). OrgX is x in pixels, OrgY the frame counter of
  the state, Par19 = 1 once started. The bubbles borrow the bridge table: Bridges[0].Pts[I] = angle and radius,
  Bridges[1].Pts[I].Y0 = height above Bridges[0].Y, so such a level can have no bridges. }
procedure MoveSubmarineBoss(ActorNo: Integer);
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
        SpawnMinion($74, ActX, ActY, ActorNo, Longint(I shl 8) div (DifficultyLevel + 3));
      FillChar(Bridges[0].Pts, $80, 0);
      OrgX := ActX shl 2;
      OrgY := 0;
      Par19 := 1;
    end;
    case State of
      0:  { drifts across the water line, 256 frames }
        begin
          OrgX := StartX shl 5 + SinMul($A0, GameTick);
          Par18 := SinMul($14, GameTick) + $3C;
          if ActY + $22 > WaterLevel then
            Dec(ActY)
          else if ActY + $24 < WaterLevel then
            Inc(ActY);
          QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div $C, (OrgX + $B) and 3, ActorAttr);
          Inc(OrgY);
          if OrgY >= $100 then
          begin
            State := 1;
            StateTime := 0;
            OrgY := 0;
          end;
        end;
      1:  { whirlpool below it, 1024 frames }
        begin
          if StateTime = 0 then
          begin
            StateTime := 1;
            Par17 := $C0;
            for I := 0 to MaxBridgePt do
              with Bridges[0].Pts[I] do
              begin
                Y0 := I shl 7 + Random($50);
                Y1 := Random($C) + $E;
              end;
            for I := 0 to MaxBridgePt do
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
            QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div Step, (OrgX + $B) and 3, ActorAttr);
            Step := $E - Step;
            if (Step > 8) and (PlayerX > OrgX - $78) and (PlayerX < OrgX + $78) and (PlayerY > WaterLevel) then
              if PlayerX < OrgX then
                Inc(PlayerX)
              else if PlayerX > OrgX then
                Dec(PlayerX);
            Bridges[0].Y := ActorTab[ActorNo].ActY + $2E + 6 + $40;
            for I := 0 to MaxBridgePt do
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
            QueueAnim(4, (OrgX + $B) shr 2, ActY + $2E, GameTick div Step, (OrgX + $B) and 3, ActorAttr);
            Step := $E - Step;
            Bridges[0].Y := ActorTab[ActorNo].ActY + $2E + 6 + $40;
            for I := 0 to MaxBridgePt do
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
            State := 0;
            StateTime := 0;
            Par17 := 8;
            OrgY := 0;
          end;
        end;
    end;
    ActX := OrgX shr 2;
    QueueAnim(WalkL, ActX, ActY, GameTick shr 3, OrgX and 3, ActorAttr);
    ActorDrawn := 1;
  end;
end;

{ itSpikeMine: circles its parent at the parent's radius Par18, in its Facing direction, faster on higher difficulty;
  when the parent dies it falls to the floor (Par19 = 1), leaving bubbles (event $12). }
procedure MoveSpikeMine(ActorNo: Integer);
var
  Px, I, Ang: Integer;
begin
  with ActorTab[ActorNo] do
    if Par19 = 1 then
    begin
      Inc(MinionFall, FrameParity);
      if MinionFall > 0 then
        for I := 0 to MinionFall - 1 do
          if CellFree(ActX, ActY + $A) then
            Inc(ActY)
          else
            Break;
      if Random($A) < 3 then SpawnActor($12, ActX + 2, ActY - $14, 0);
      QueueAnim(WalkL, ActX, ActY, 0, OrgX and 3, 0);
      ActorDrawn := 1;
    end
    else
    begin
      if (ActorTab[ParentNo].Hitpoints <= 0) and (Hitpoints > 0) then
      begin
        Hitpoints := 0;
        Modifier := mdNothing;
        MinionFall := 0;
        Par19 := 1;
      end;
      Facing := ActorTab[ParentNo].Facing;
      Ang := OrbitPhase * 4 + (DifficultyLevel + 2) * (GameTick * Facing);
      Px := ActorTab[ParentNo].OrgX + $E + SinMul(ActorTab[ParentNo].Par18, Ang);
      ActY := ActorTab[ParentNo].ActY + $E + CosMul(ActorTab[ParentNo].Par18, Ang);
      ActX := Px shr 2;
      QueueAnim(WalkL, ActX, ActY, 0, Px and 3, 0);
      OrgX := Px;
      ActorDrawn := 1;
    end;
end;

{ Removes all actors: gives destructible tiles their own tile number back, frees the bridges and lets every event tile
  spawn again. Original bug: only 47 of the 48 slots are cleared. }
procedure ClearActors;
var
  I: Integer;
begin
  for I := 0 to MaxActor do
    if ActorUsed[I] then
      with ActorTab[I] do
        if IntelType = itScenery then
        begin
          SavedBlockUsed[BlockSlot] := False;
          BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
          LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
        end
        else if IntelType = itBridge then
          ReleaseBridge(I);
  FillBytes(EventSpawned^, MapCells, 0);
  FillBytes(ActorUsed, MaxActor, 0);  { one short: the last slot survives }
end;

{ One frame of all actors, in slot order. Order of work inside one slot:
    1. draw attribute: InFront plus the ActorHitTimer flash;
    2. a Devan boss without hit points, or any boss with Hitpoints <= 0, only plays its death (explosions, sinking, then
       ClearActors and StartLevelEnd) and nothing else of the slot runs;
    3. MoveTimer + 1; the bird's EnemyInRange test and, for the platform the hero rides, the position snapshot, both
       from the position before this pass's move;
    4. firing: FireTimer + 1; at FireSpeed the shot leaves at once (FireL/R = WalkL/R), or the actor stands and plays
       FireL/R, shooting two steps before its end; that draws the actor and skips 5 and 6;
    5. animation timer and frame (AnimTimer > AnimSpeed advances), sprite number and foot offset of the current frame;
    6. the kind's movement (jump table), which may queue the sprite itself (ActorDrawn);
    7. removal: outside the window of ActorsPrevFrame (the actor count of the previous pass) the slot is freed and
       EventSpawned of its StartX/StartY cleared, so the tile may start it afresh; for an actor made by SpawnActor
       or SpawnMinion that is the tile it was made on, which can belong to another, living event. The platform ridden
       by the hero turns its snapshot into PlatformDX/DY (pixels moved this pass);
    8. the sprite is queued unless 4 or 6 did; a slot freed in 7 is still drawn in this pass. }
procedure UpdateActors;
label
  Animate, Drawn, DoStill, DoFaller, DoLedgeWalker, DoLedgeChaser, DoWalker, DoPathFlyer, DoSnake, DoAimFlyer,
  DoSinker, DoSideMover, DoUpDownMover, DoPacer, DoVertChaser, DoFlyAcross, DoSlimeDrop, DoScenery,
  DoStoneRain, DoRoller, DoSpring, DoFloater, DoBridge, DoChainSpinner, DoChainPendulum, DoGlider, DoPendulum,
  DoShyFlyer, DoJumper, DoShyWalker, DoHeroWalker, DoDropPlatform, DoDevonShip, DoMirrorA, DoMirrorB,
  DoDashBoss, DoBigBoss, DoCrawlShot, DoOwlBoss, DoTankBoss, DoBouncer, DoOwlEgg, DoSlamBoss, DoWaterWalker,
  DoSwimmer, DoTurner, DoLauncher, DoBubbleSource, DoBubble, DoZoonikBoss, DoDevanBoss, DoDevanBird, DoSubmarineBoss,
  DoSpikeMine;
var
  I: Word;
  FireAt, Roll: Integer;
  Spare1: Integer;  { unreferenced; keeps the frame layout }
  Px, Py: Integer;
  Spare2: array[1..6] of Integer;  { unreferenced; keeps the frame layout }
  Ammo, Foot, Spr: Integer;
  Kind: Word;
begin
  BossHitGuard := False;
  BossEnergy := 0;
  EnemyInRange := False;
  OnBridge := False;
  ActorsThisFrame := 0;
  PlatformDX := 0;
  PlatformDY := 0;
  for I := 0 to MaxActor do
    if ActorUsed[I] then
      with ActorTab[I] do
      begin
        PlatformPhaseDX := 0;
        Inc(ActorsThisFrame);
        ActorDrawn := 0;
        ActorShift := 0;
        ActorAttr := InFront;
        if ActorHitTimer[I] > 0 then Inc(ActorAttr, ActorHitTimer[I]);
        { final boss: own death scene, the machine breaks and its crew runs off to the left }
        if IntelType = itDevanBoss then
        begin
          if Hitpoints > 0 then
          begin
            BossActorNo := I;
            BossEnergy := Hitpoints;
            goto DoDevanBoss;
          end;
          if LevelTiles^[19][6] = $9C then  { first pass of the scene: rebuilds tiles, puts the hero at column $88, row $100 }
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
              ActorUsed[I] := False;
              EventSpawned^[StartX][StartY] := 2;
            end;
          end;
          Break;  { not Continue: the slots above this one are neither updated nor drawn while the scene runs }
        end;
        if Modifier = mdBoss then
        begin
          if Hitpoints <= 0 then
          begin
            if Facing < 0 then
              with AnimDefs^[WalkL] do
              begin
                AnimFrame := AnimFrame mod Count;
                Spr := Frames[AnimFrame];
                Foot := FootOfs;
              end
            else
              with AnimDefs^[WalkR] do
              begin
                AnimFrame := AnimFrame mod Count;
                Spr := Frames[AnimFrame];
                Foot := FootOfs;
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
                SpawnFxHold(ActX, ActY, 0, -10, AnimTimer);
                ClearActors;
                BossDeathTimer := -10;
                Inc(EnemiesKilled);
                Inc(PlayerScore, Score);
                PlaySfxPan(Sample, ActX - ScrollCol);
                StartLevelEnd(ActY - $64, ActX shl 2 - $94);
                ActorUsed[I] := False;
                EventSpawned^[StartX][StartY] := 2;
              end;
            end;
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + Foot) then Inc(ActY, FrameParity);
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
                  1: SpawnFxOnce(ActX - 3 + Random(FrameWidth[Spr]), ActY - 8 + Random(FrameHeight[Spr]), 2 - Random(5),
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
        if (BirdY - $10 < ActY) and (BirdY + $20 + $10 > ActY) and
          ((FacingRight and (BirdX < ActX)) or ((not FacingRight) and (BirdX > ActX))) and
          (Modifier in [mdEnemy, mdBoss, $15]) then  { $15 as a Modifier is a small-ammo pickup; the
          destructible tile is IntelType $15, which was probably meant }
          EnemyInRange := True;
        if (Modifier = mdPlatform) and (PlatformActor = I) then
        begin
          PlatformDX := ActX;
          PlatformDY := ActY;
        end;
        if (FireSpeed > 0) and (ActorTab[I].IntelType <> itAimFlyer) then
        begin
          Inc(FireTimer);
          Ammo := EventDefs[ActorTab[I].EventNo].Shots;
          if FireTimer >= FireSpeed then
            if (Ammo = 0) or ((Ammo <> 0) and (ActorTab[I].Shots > 0)) then
            begin
              Dec(ActorTab[I].Shots);
              if FireTimer = FireSpeed then AnimFrame := 0;
              if Facing < 0 then
              begin
                if WalkL <> FireL then
                begin
                  if (IntelType <> itScenery) and (IntelType <> itBridge) then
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
                    QueueAnim(FireL, ActX, ActY, AnimFrame, 0, ActorAttr);
                    ActorDrawn := 1;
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
                  if (IntelType <> itScenery) and (IntelType <> itBridge) then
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
                    QueueAnim(FireR, ActX, ActY, AnimFrame, 0, ActorAttr);
                    ActorDrawn := 1;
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
        if (IntelType = itSpring) and (AnimDefs^[BounceAnim].Count <= AnimFrame) then
        begin
          WalkL := WalkR;
          AnimFrame := 1;
          Bouncing := 0;
        end;
        if Facing < 0 then
          with AnimDefs^[WalkL] do
          begin
            AnimFrame := AnimFrame mod Count;
            Spr := Frames[AnimFrame];
            Foot := FootOfs;
          end
        else
          with AnimDefs^[WalkR] do
          begin
            AnimFrame := AnimFrame mod Count;
            Spr := Frames[AnimFrame];
            Foot := FootOfs;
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
          dw DoStill, DoFaller, DoLedgeWalker, DoLedgeChaser  { $00 }
          dw DoWalker, Drawn, DoPathFlyer, DoSnake  { $04 }
          dw DoAimFlyer, Drawn, Drawn, DoSinker  { $08 }
          dw DoSideMover, DoUpDownMover, DoPacer, DoVertChaser  { $0C }
          dw DoFlyAcross, Drawn, Drawn, Drawn  { $10 }
          dw DoSlimeDrop, DoScenery, DoStoneRain, Drawn  { $14 }
          dw DoRoller, DoScenery, DoSpring, DoFloater  { $18 }
          dw DoBridge, DoChainSpinner, DoChainPendulum, DoGlider  { $1C }
          dw DoPendulum, DoShyFlyer, DoJumper, DoShyWalker  { $20 }
          dw DoHeroWalker, Drawn, Drawn, DoDropPlatform  { $24 }
          dw Drawn, DoDevonShip, DoMirrorA, DoMirrorB  { $28 }
          dw DoDashBoss, Drawn, DoBigBoss, DoCrawlShot  { $2C }
          dw DoOwlBoss, DoTankBoss, DoBouncer, DoOwlEgg  { $30 }
          dw DoSlamBoss, DoWaterWalker, DoSwimmer, DoTurner  { $34 }
          dw DoLauncher, DoBubbleSource, DoBubble, DoZoonikBoss  { $38 }
          dw DoDevanBoss, DoDevanBird, DoSubmarineBoss, DoSpikeMine  { $3C }
        end;
      DoStill:  { faces the hero; so do several kinds below }
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        goto Drawn;
      DoFaller:  { Par16 > 0: comes back at the top of the screen }
        if MoveTimer > MoveDelay then
        begin
          Inc(ActY);
          if (Par16 > 0) and (ScrollY + ViewRows < ActY) then ActY := ScrollY;
          MoveTimer := 0;
        end;
        goto Drawn;
      DoLedgeWalker:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(ActX - 1, ActY + 2 + Foot shr 1) and not CellFree(ActX - 1, ActY + 2 + Foot) and (ActX > 1) then
              Dec(ActX)
            else
              Facing := 1;
          end
          else if CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot shr 1) and
            not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot) and
            (ActX < WalkMax) then
            Inc(ActX)
          else
            Facing := -1;
        end;
        goto Drawn;
      DoLedgeChaser:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if PlayerCol + $A < ActX then
          begin
            if CellFree(ActX - 1, ActY + Foot shr 1) and not CellFree(ActX - 1, ActY + Foot + 2) and (ActX > 1) then
            begin
              Dec(ActX);
              Facing := -1;
            end;
          end
          else if ActX + $A < PlayerCol then
            if CellFree(FrameWidth[Spr] + ActX, ActY + Foot shr 1) and
              not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot) and (ActX < WalkMax) then
            begin
              Inc(ActX);
              Facing := 1;
            end;
        end;
        goto Drawn;
      DoWalker:  { FallSpeed is 0 on the ground, then 1..3; the first falling step still moves ahead }
        if FallSpeed > 0 then
        begin
          if FallSpeed = 1 then Inc(ActX, Facing);
          Inc(FallSpeed, FrameParity);
          if FallSpeed > 3 then FallSpeed := 3;
          Inc(ActY, FallSpeed);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then FallSpeed := 0;
        end;
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then
            begin
              if FallSpeed = 0 then FallSpeed := 1;
            end
            else
            begin
              FallSpeed := 0;
              if CellFree(ActX, ActY + Foot shr 1) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then
          begin
            if FallSpeed = 0 then FallSpeed := 1;
          end
          else
          begin
            FallSpeed := 0;
            if CellFree(FrameWidth[Spr] + ActX, ActY + Foot shr 1) and (ActX < WalkMax) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end;
        goto Drawn;
      DoPathFlyer:  { path entries: see MoveSnake; PathPos 2..length }
        if (MoveTimer > MoveDelay) or (PathPos < 2) or (PathPos > Paths[PathNo][0]) then
        begin
          MoveTimer := 0;
          Px := ActX;
          Py := ActY;
          if PathPos >= Paths[PathNo][0] then
            PathPos := 2
          else if PathPos < 2 then
            PathPos := 2
          else
            Inc(PathPos);
          ActX := ActorTab[I].OrgX + ShortInt(Paths[PathNo][PathPos] shr 8);
          ActY := ActorTab[I].OrgY + ShortInt(Paths[PathNo][PathPos] and $FF);
          if ActX > Px then
            Facing := 1
          else if ActX < Px then
            Facing := -1;
        end;
        goto Drawn;
      DoSnake:
        MoveSnake(I);
        goto Drawn;
      DoAimFlyer:  { the only kind that does its own firing, once per FireSpeed + 1 frames }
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
      DoSinker:
        if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then
          FallSpeed := 1
        else
          FallSpeed := 0;
        if FallSpeed > 0 then
        begin
          Inc(FallSpeed, FrameParity);
          if FallSpeed > 3 then FallSpeed := 3;
          Inc(ActY, FallSpeed);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then FallSpeed := 0;
        end
        else if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        goto Drawn;
      DoSideMover:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(ActX - 1, ActY + Foot shr 1) then
            begin
              if ActX > 1 then Dec(ActX);
            end
            else
              Facing := 1;
          end
          else if CellFree(FrameWidth[Spr] + ActX + 1, ActY + Foot shr 1) then
          begin
            if FrameWidth[Spr] + ActX < $7AF then Inc(ActX);
          end
          else
            Facing := -1;
        end;
        goto Drawn;
      DoUpDownMover:  { Facing -1 = up }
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
          else if CellFree(ActX + 4, ActY + Foot + 1) and (ActY + Foot < LevelMax) then
            Inc(ActY)
          else
            Facing := -1;
        end;
        goto Drawn;
      DoPacer:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            Dec(ActX);
            Inc(PaceStep);
            if PaceStep > PaceLen then
            begin
              ActX := ActorTab[I].OrgX - EventDefs[ActorTab[I].EventNo].Par16;
              PaceLen := EventDefs[ActorTab[I].EventNo].Par16 shl 1;
              PaceStep := 0;
              Facing := 1;
            end;
          end
          else
          begin
            Inc(ActX);
            Inc(PaceStep);
            if PaceStep > PaceLen then
            begin
              ActX := ActorTab[I].OrgX + EventDefs[ActorTab[I].EventNo].Par16;
              PaceLen := EventDefs[ActorTab[I].EventNo].Par16 shl 1;
              PaceStep := 0;
              Facing := -1;
            end;
          end;
        end;
        goto Drawn;
      DoVertChaser:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if ActY > PlayerY then
          begin
            if CellFree(ActX + 3, ActY - 1) and (ActY > 1) then Dec(ActY);
          end
          else if ActY < PlayerY then
            if CellFree(ActX + 3, ActY + Foot + 1) and (ActY + Foot < LevelMax) then Inc(ActY);
        end;
        if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 1;
        goto Drawn;
      DoFlyAcross:  { freed a screen width outside the screen; its tile may start it again }
        if MoveTimer > MoveDelay then
        begin
          Inc(ActX, Facing);
          if (ActX > ScrollCol + $9F) or (ActX + $50 < ScrollCol) then
          begin
            ActorUsed[I] := False;
            EventSpawned^[StartX][StartY] := 0;
          end;
          MoveTimer := 0;
        end;
        goto Drawn;
      DoSlimeDrop:
        if MoveTimer > MoveDelay then MoveTimer := 0;
        goto Drawn;
      DoScenery:
        ActorDrawn := 1;
        goto Drawn;
      DoStoneRain:  { four pixels per frame, over eight tiles }
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          FireShot(ActX - 8 + Random($40), ScrollY + 4, 0, FireType, 0);
        end;
        Inc(ActY, 4);
        if ScrollY + ViewRows < ActY then
        begin
          ActX := Random($40) + OrgX;
          ActY := OrgY;
        end;
        goto Drawn;
      DoRoller:  { Par1B = 1 until the first shot (UpdateShots); slows down with time: MoveDelay + 1 every 128th clock tick
        (Ticks, wall clock, so not a function of the frame count) }
        if (MoveTimer > MoveDelay) and (Par1B = 0) then
        begin
          MoveTimer := 0;
          if CellFree(ActX + 1, ActY + Foot) then Inc(ActY, 2);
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
      DoSpring:  { HeroVsActors sets Bouncing when the hero jumps on it }
        if Bouncing = 1 then
          WalkL := BounceAnim
        else
          WalkL := WalkR;
        goto Drawn;
      DoFloater:
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        Py := ActY;
        if (WaterLevel > ScrollY) and (ScrollY + ViewRows > WaterLevel) then
        begin
          ActY := WaterLevel - Foot;
          if ActY > Py then
            ActY := Py + 1
          else if ActY < Py then
            ActY := Py - 1;
          if not CellFree(ActX, ActY + Foot) then ActY := Py;
        end
        else
          ActY := OrgY + $20 - Foot;
        goto Drawn;
      DoBridge:
        UpdateBridge(I);
        ActorDrawn := 1;
        goto Drawn;
      DoChainSpinner:
        MoveChainSpinner(I);
        goto Drawn;
      DoChainPendulum:
        MoveChainPendulum(I);
        goto Drawn;
      DoGlider:
        MoveGlider(I);
        goto Drawn;
      DoPendulum:
        MovePendulum(I);
        goto Drawn;
      DoShyFlyer:  { comes from behind, stops when looked at }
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
      DoJumper:  { Facing is the vertical speed here }
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if JumpReady = 1 then
          begin
            PlaySfxPan(Sample, ActX - ScrollCol);
            JumpReady := 0;
            Facing := -JumpSpeed;
            JumpTime := 0;
          end;
        end;
        Inc(JumpTime);
        if JumpTime and 3 = 0 then Inc(Facing);
        if Facing > 5 then Facing := 5;
        Inc(ActY, Facing);
        if ActY >= OrgY then
        begin
          ActY := OrgY;
          if JumpWait > 0 then
            Dec(JumpWait)
          else
          begin
            JumpWait := EventDefs[EventNo].Par17;
            JumpReady := 1;
          end;
        end;
        goto Drawn;
      DoShyWalker:
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if (PlayerCol + $A < ActX) and (not FacingRight) then
          begin
            if CellFree(ActX - 1, ActY + Foot shr 1) and not CellFree(ActX - 1, ActY + Foot + 2) and (ActX > 1) then
            begin
              Dec(ActX);
              Facing := -1;
            end;
          end
          else if (ActX + $A < PlayerCol) and FacingRight then
            if CellFree(FrameWidth[Spr] + ActX, ActY + Foot shr 1) and
              not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot) and (ActX < WalkMax) then
            begin
              Inc(ActX);
              Facing := 1;
            end;
        end;
        goto Drawn;
      DoHeroWalker:
        if FallSpeed > 0 then
        begin
          if FallSpeed = 1 then Inc(ActX, Facing);
          Inc(FallSpeed, FrameParity);
          if FallSpeed > 3 then FallSpeed := 3;
          Inc(ActY, FallSpeed);
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then FallSpeed := 0;
        end;
        if MoveTimer > MoveDelay then
        begin
          MoveTimer := 0;
          if Facing = -1 then
          begin
            if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then
            begin
              if FallSpeed = 0 then FallSpeed := 1;
            end
            else
            begin
              if PlayerCol - $1E > ActX then Facing := 1;
              FallSpeed := 0;
              if CellFree(ActX, ActY + Foot shr 1) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end;
          end
          else if CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then
          begin
            if FallSpeed = 0 then FallSpeed := 1;
          end
          else
          begin
            if PlayerCol + $1E < ActX then Facing := -1;
            FallSpeed := 0;
            if CellFree(FrameWidth[Spr] + ActX, ActY + Foot shr 1) and (ActX < WalkMax) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end;
        goto Drawn;
      DoDropPlatform:
        if ((Modifier = mdPlatform) and OnPlatform and (PlatformActor = I)) or
          ((PlayerCol - 4 < ActX) and (PlayerCol + 8 > ActX)) then
        begin
          if DropTimer >= DropDelay then
          begin
            if DropTimer = DropDelay then PlaySfxPan(Sample, ActX - ScrollCol);
            if FrameParity <> 0 then
            begin
              Inc(DropSpeed);
              if DropSpeed > 6 then DropSpeed := 6;
            end;
            Inc(ActY, DropSpeed);
          end
          else
            Inc(DropTimer);
        end
        else
          DropTimer := 0;
        goto Drawn;
      DoDevonShip:
        MoveDevonShip(I, Spr, Foot);
        goto Drawn;
      DoMirrorA:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := SkyOrbBlock + ScrollX and 3;
          PosX := ActX;
          PosY := ActY - 2;
          Mode := dmMirrorA;
          Attr := ActorAttr;
        end;
        Inc(DrawQueueLen);
        ActorDrawn := 1;
        goto Drawn;
      DoMirrorB:
        with DrawQueue[DrawQueueLen] do
        begin
          SprNo := SkyOrbBlock + ScrollX and 3;
          PosX := ActX;
          PosY := ActY - 2;
          Mode := dmMirrorB;
          Attr := ActorAttr;
        end;
        Inc(DrawQueueLen);
        ActorDrawn := 1;
        goto Drawn;
      DoDashBoss:
        MoveDashBoss(I);
        goto Drawn;
      DoBigBoss:
        MoveBigBoss(I, ActorAttr);
        goto Drawn;
      DoCrawlShot:  { a column per frame, sinks four pixels where there is no floor }
        if Facing < 0 then
        begin
          if CellFree(ActX - AnimDefs^[WalkL].OffX[Spr] - 1, ActY) then  { original bug: Spr, not AnimFrame, indexes OffX }
            Dec(ActX)
          else
            ActorUsed[I] := False;
        end
        else if CellFree(FrameWidth[Spr] + ActX + 1, ActY) then
          Inc(ActX)
        else
          ActorUsed[I] := False;
        if CellFree(ActX, ActY + Foot + 4) then
        begin
          Inc(ActY, 4);
          if Facing < 0 then
            QueueAnim(FireL and AnimNoMask, ActX, ActY, AnimFrame, ActorShift, ActorAttr)
          else
            QueueAnim(FireR and AnimNoMask, ActX, ActY, AnimFrame, ActorShift, ActorAttr);
          ActorDrawn := 1;
        end;
        goto Drawn;
      DoOwlBoss:
        MoveOwlBoss(I);
        goto Drawn;
      DoTankBoss:
        MoveTankBoss(Spr, Foot, I);
        goto Drawn;
      DoBouncer:  { rebounds one lower each time; shakes the screen }
        if Started = 0 then
        begin
          Started := 1;
          Rebound := -8;
          BallVY := -8;
        end;
        if (FrameParity <> 0) and (BallVY < 8) then Inc(BallVY);
        Inc(ActY, BallVY);
        if not CellFree(ActX + 4, ActY) then
        begin
          Inc(Rebound);
          BallVY := Rebound;
          BallShakeY := 2;
        end;
        if Facing < 0 then
        begin
          Dec(ActX, FrameParity + 1);
          if not CellFree(ActX, ActY - $14) then
          begin
            BallShakeX := 2;
            ActorUsed[I] := False;
            SpawnSpark(ActX, ActY, DeathSparkL, 0);
          end;
        end
        else
        begin
          Inc(ActX, FrameParity + 1);
          if not CellFree(ActX + 6, ActY - $14) then
          begin
            BallShakeX := 2;
            ActorUsed[I] := False;
            SpawnSpark(ActX, ActY, DeathSparkL, 0);
          end;
        end;
        if BallShakeX > 0 then
        begin
          Dec(BallShakeX);
          ShakeX := Random($11) + (-8);
        end;
        if BallShakeY > 0 then
        begin
          Dec(BallShakeY);
          ShakeY := Random($11) + (-8);
        end;
        goto Drawn;
      DoOwlEgg:
        MoveOwlEgg(Foot, I);
        goto Drawn;
      DoSlamBoss:
        MoveSlamBoss(I, Foot);
        goto Drawn;
      DoWaterWalker:
        if ActY + Foot - 3 > WaterLevel then
        begin
          if MoveTimer > MoveDelay then
          begin
            MoveTimer := 0;
            if Facing = -1 then
            begin
              if CellFree(ActX - 1, ActY + 2 + Foot shr 1) and not CellFree(ActX - 1, ActY + 2 + Foot) and (ActX > 1) then
                Dec(ActX)
              else
                Facing := 1;
            end
            else if CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot shr 1) and
              not CellFree(FrameWidth[Spr] + ActX, ActY + 2 + Foot) and
              (ActX < WalkMax) then
              Inc(ActX)
            else
              Facing := -1;
          end;
        end
        else
        begin
          if Facing < 0 then
            QueueAnim(DryAnimL, ActX, ActY, AnimFrame, ActorShift, ActorAttr)
          else
            QueueAnim(DryAnimR, ActX, ActY, AnimFrame, ActorShift, ActorAttr);
          ActorDrawn := 1;
        end;
        goto Drawn;
      DoSwimmer:  { out of the water it sinks only while inside a wall (the test looks inverted) }
        if ActY + Foot - 3 > WaterLevel then
        begin
          if (MoveTimer > MoveDelay) or (PathPos < 2) or (PathPos > Paths[SwimPath][0]) then
          begin
            MoveTimer := 0;
            Px := ActX;
            Py := ActY;
            if PathPos >= Paths[SwimPath][0] then
              PathPos := 2
            else if PathPos < 2 then
              PathPos := 2
            else
              Inc(PathPos);
            ActX := ActorTab[I].OrgX + ShortInt(Paths[SwimPath][PathPos] shr 8);
            ActY := ActorTab[I].OrgY + ShortInt(Paths[SwimPath][PathPos] and $FF);
            if ActY < WaterLevel then ActY := WaterLevel;
            if ActX > Px then
              Facing := 1
            else if ActX < Px then
              Facing := -1;
          end;
        end
        else
        begin
          if not CellFree(FrameWidth[Spr] shr 1 + ActX, ActY + 2 + Foot) then Inc(ActY);
          if Facing < 0 then
            QueueAnim(DryAnimL, ActX, ActY, AnimFrame, ActorShift, ActorAttr)
          else
            QueueAnim(DryAnimR, ActX, ActY, AnimFrame, ActorShift, ActorAttr);
          ActorDrawn := 1;
        end;
        goto Drawn;
      DoTurner:
        if TurnTimer < TurnDelay then
          Inc(TurnTimer)
        else
        begin
          TurnTimer := 0;
          if ActX < PlayerCol then
            Facing := 1
          else if ActX > PlayerCol then
            Facing := -1
          else
            Facing := 0;
        end;
        goto Drawn;
      DoLauncher:  { HoldTimer: 0 = waiting, $FF = recovering for 200 frames. The sideways pull and the hold write
        PlayerCol only, which PlayLevel recomputes from PlayerX later in the pass: no lasting effect (PlayerY is held) }
        if ActX < PlayerCol then
          Facing := 1
        else if ActX > PlayerCol then
          Facing := -1
        else
          Facing := 0;
        if HoldTimer = $FF then
        begin
          Dec(RearmTimer);
          if RearmTimer = 0 then HoldTimer := 0;
        end
        else if HoldTimer = 0 then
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
              if PlayerY + CatchDepth > ActY then
              begin
                HoldTimer := HoldTime;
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
          Dec(HoldTimer);
          if HoldTimer = 0 then
          begin
            HoldTimer := $FF;
            RearmTimer := $C8;
            PlayerY := ActY - 6;
            PlayerVy := -15;
            JumpActive := False;
            KnockedBack := False;
            IdleTimer := 0;
            PlaySfx(Sample);
          end;
        end;
        goto Drawn;
      DoBubbleSource:  { every second frame for BurstLen frames, pause FireSpeed }
        if ActY + Foot < WaterLevel then
        begin
          FireTimer := 0;
          ActorDrawn := 1;
        end
        else
        begin
          if ActX < PlayerCol then
            Facing := 1
          else if ActX > PlayerCol then
            Facing := -1
          else
            Facing := 0;
          Inc(BurstTimer);
          if EventDefs[EventNo].FireSpeed < BurstTimer then
          begin
            if FrameParity <> 0 then
              FireTimer := FireSpeed + 2
            else
              FireTimer := 0;
            if BurstTimer > EventDefs[EventNo].FireSpeed + BurstLen then BurstTimer := 0;
          end
          else
            FireTimer := 0;
        end;
        goto Drawn;
      DoBubble:  { OrgX holds the x in pixels }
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
          ActorUsed[I] := False;
        Px := OrgX + SinMul(8, GameTick shl 4 + I shl 7 + ActY);
        ActX := Px shr 2;
        ActorShift := Px and 3;
        if ActY < WaterLevel then ActorUsed[I] := False;
        goto Drawn;
      DoZoonikBoss:
        MoveZoonikBoss(I);
        goto Drawn;
      DoDevanBoss:
        MoveDevanBoss(I);
        goto Drawn;
      DoDevanBird:
        MoveDevanBird(I);
        goto Drawn;
      DoSubmarineBoss:
        MoveSubmarineBoss(I);
        goto Drawn;
      DoSpikeMine:
        MoveSpikeMine(I);
      Drawn:
        { far from the screen the actor is dropped and its tile may start it again, undamaged; the more actors there
          were in the last frame the narrower the margin. Platforms keep theirs, bosses stay from LevelKind = 3 on }
        if (LevelKind < 3) or (Modifier <> mdBoss) then
        begin
          if Modifier = mdPlatform then
          begin
            if PlatformActor = I then
            begin
              PlatformDX := (ActX - PlatformDX) shl 2 + PlatformPhaseDX;
              PlatformDY := ActY - PlatformDY;
            end;
            with ActorTab[I] do
              if (ActX + $78 < ScrollCol) or (ActY + $C0 < ScrollY) or (ActX > ScrollCol + $C8) or (ScrollY + $180 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $1E then
          begin
            with ActorTab[I] do
              if (ActX + $20 < ScrollCol) or (ActY + $60 < ScrollY) or (ActX > ScrollCol + $68) or (ScrollY + $120 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $14 then
          begin
            with ActorTab[I] do
              if (ActX + $30 < ScrollCol) or (ActY + $80 < ScrollY) or (ActX > ScrollCol + $80) or (ScrollY + $120 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > $A then
          begin
            with ActorTab[I] do
              if (ActX + $50 < ScrollCol) or (ActY + $A0 < ScrollY) or (ActX > ScrollCol + $A0) or (ScrollY + $140 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end
          else if ActorsPrevFrame > 5 then
          begin
            with ActorTab[I] do
              if (ActX + $A0 < ScrollCol) or (ActY + $C0 < ScrollY) or (ActX > ScrollCol + $F0) or (ScrollY + $180 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end
          else
          begin
            with ActorTab[I] do
              if (ActX + $140 < ScrollCol) or (ActY + $140 < ScrollY) or (ActX > ScrollCol + $190) or
                (ScrollY + $200 < ActY) or
                (ActY > LevelMax) or (ActX > LevelMax) then
                with ActorTab[I] do
                begin
                  ActorUsed[I] := False;
                  EventSpawned^[StartX][StartY] := 0;
                  if IntelType = itScenery then
                  begin
                    SavedBlockUsed[BlockSlot] := False;
                    BlockPtrs[OwnTile] := SavedBlockPtr[BlockSlot];
                    LevelTiles^[StartX][StartY] := OwnTile + (LevelTiles^[StartX][StartY] and $FF00);
                  end
                  else if IntelType = itBridge then
                    ReleaseBridge(I);
                end;
          end;
        end;
        if ActorDrawn = 0 then
          if Facing < 0 then
            QueueAnim(WalkL, ActX, ActY, AnimFrame, ActorShift, ActorAttr)
          else
            QueueAnim(WalkR, ActX, ActY, AnimFrame, ActorShift, ActorAttr);
      end;
  ActorsPrevFrame := ActorsThisFrame;
end;

end.
