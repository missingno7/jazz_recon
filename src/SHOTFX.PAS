unit ShotFx;
{ Hero damage, actor spawning, the short-lived effect slots (FxSlots), the animation list (SparkAnim) and the shot
  list (ShotTab) with the player and enemy projectile rules (provisional name). X coordinates of sprites, shots and
  effects are in 4-pixel columns, Y coordinates in pixels. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

function CellFree(X, Y: Integer): Boolean;
procedure HurtHero;
procedure SpawnActor(Kind: Integer; Col, Y: Word; Dir: Integer);
procedure SpawnFxRise(PosX, PosY, AnimNo: Integer);
procedure SpawnFxSprite(PosX, PosY, VelX: Integer; VelY: ShortInt; AnimNo: Integer);
procedure SpawnFxHold(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
procedure SpawnFxOnce(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
procedure SpawnFxLoop(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
procedure UpdateFx;
procedure SpawnSpark(PosX, PosY, AnimNo, Flags: Integer);
procedure UpdateSparks;
function ShotAim(X, Y, Facing: Integer; Kind: Byte; AimOnly: Boolean): Integer;
procedure FireShot(X, Y, Dir: Integer; Kind, Owner: Byte);
procedure UpdateShots;

implementation

uses Anims, Audio, Vga, Globals;

const
  { ShotRec.Tag: bits 0..4 shot type (index into ShotTypes), bit 5 fired by the hero, bits 6..7 the class loaded from
    ShotType.Mode (LoadLevel turns the level file's gravity value 0..3 into 0, $40, $80, $C0). }
  ShotKindMask = $1F;
  ShotPlayerBit = $20;
  ShotClassMask = $C0;
  ShotFalls = $40;      { class bit 0: Vy grows by 1 on every second frame }
  ShotTimed = $80;      { class bit 1: Timer-driven path of UpdateShots (see there) }
  ShotSpawnsActor = 4;  { ShotType.Mode value LoadLevel leaves alone: start actor template Spr[k] instead of a shot }
  { ShotType.Pattern }
  PatternDirected = 0;  { entries are filtered by the firing direction }
  PatternAnyDir = 1;    { every entry fires whatever the direction }
  PatternDebrisA = 2;   { one falling piece (random sprite of four), drifting with the direction }
  PatternDebrisB = 3;   { one falling piece, straight down }
  PatternCarried = 4;   { filtered by direction; the shot bounces and adds the hero's speed }
  { FxRec.Motion }
  FxOnce = 0;           { ballistic, plays its animation once }
  FxSprite = 1;         { ballistic, Anim is a sprite number }
  FxRise = 2;           { accelerates upwards, animation advances }
  FxLoop = 3;           { drifts, animation advances every frame }
  FxHold = 4;           { ballistic, first animation frame only }
  AnimNoMask = $7F;     { SparkAnim entry: animation number }
  AnimLate = $80;       { SparkAnim entry / QueueAnim attribute: drawn after the other sprites }
  MaxBirdTrail = $1F;   { the bird companion's position trail has 32 entries (segscr[1]:$F000, 4 bytes each) }

{ True when the 4 x 4 pixel cell at column X, row Y of the level is free. The tile of TileMapRaw (8 columns x 32 rows,
  coordinates taken modulo 2048) gives a block number; BlockMask holds 8 bytes per block, one per 4 pixel rows and one
  bit per column, and a clear bit means free. Every shot and actor collision with the scenery goes through it. }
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

{ Damages the hero; ignored while dying, respawning, invincible, already hurt or at the end of the level.
  Only ShieldHits > 0 prevents the knockback (HeroSpeedX -4/+4, PlayerVy -5, jump cancelled), whichever of the
  absorbers below pays. Invincibility lasts 120 frames. The damage is absorbed by the first of: the bird companion
  (BirdState := -1: it flashes for 60 passes while its 32-entry position trail at segscr[1]:$F000, X/Y words in pixels,
  is re-laid as a diagonal line that it follows for 32 passes), the one-hit shield, one ShieldHits point; otherwise
  8 energy points are lost. Sounds are panned by facing. }
procedure HurtHero;
var
  TrailY, TrailX, I: Integer;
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
  if BirdState <> 0 then
  begin
    if FacingRight then PlaySfxPan(SfxShieldBreak, $14) else PlaySfxPan(SfxShieldBreak, $3C);
    BirdState := -1;
    TrailX := MemW[segscr[1]: BirdTrailPos shl 2 + $F000];
    TrailY := MemW[segscr[1]: BirdTrailPos shl 2 + $F002];
    for I := 0 to MaxBirdTrail do
    begin
      BirdTrailPos := (BirdTrailPos + 1) and MaxBirdTrail;
      MemW[segscr[1]: BirdTrailPos shl 2 + $F000] := TrailX;
      MemW[segscr[1]: BirdTrailPos shl 2 + $F002] := TrailY;
      Dec(TrailX, 4);
      Dec(TrailY, 2);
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

{ Starts actor template Kind (1..$79 of EventDefs) in the first free of the 48 actor slots; Dir is stored as the initial
  Facing as it is (FireShot passes Mask and Dir, 0 or 128, which a ShortInt stores as 0 or -128: never -1/+1, so kinds
  that test Facing = -1 or 1 do not walk). Col is the origin column, Y the pixel row of the tile's top: the actor's feet
  are put at Y + $20 using the FootOfs of its left walking animation. Does nothing when no slot is free. }
procedure SpawnActor(Kind: Integer; Col, Y: Word; Dir: Integer);
var
  I: Integer;
begin
  if (Kind > 0) and (Kind < $7A) then
  begin
    I := -1;
    repeat
      Inc(I);
      if I > MaxActor then Break;
    until not ActorUsed[I];
    if I <= MaxActor then
    begin
      ActorUsed[I] := True;
      MoveBytes(EventDefs[Kind], ActorTab[I], 32);
      with ActorTab[I] do
      begin
        EventNo := I;
        PlatformActor := I;
        AnimFrame := 0;
        Facing := Dir;
        OrgX := Col;
        OrgY := Y;
        ActX := OrgX;
        ActY := OrgY + $20 - AnimDefs^[WalkL].FootOfs;
        StartX := Col shr 3;
        StartY := Y shr 5;
      end;
    end;
  end;
end;

{ Rising effect (FxRise): no horizontal motion; Y decreases by Vy, which starts at 0 and grows by GravityTick up to 6, so
  it accelerates upwards. The animation AnimNo advances every second frame and the slot is freed above the view. Started
  by pickups when collected and by the water valve (actors with a FxAnim). Effect slots: the first free of the eight (Anim
  = 0) is claimed, using the global LoopIdx; nothing happens when all are in use. }
procedure SpawnFxRise(PosX, PosY, AnimNo: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PosX;
        Y := PosY;
        Vy := 0;
        Anim := AnimNo;
        Motion := FxRise;
        Frame := 0;
        Exit;
      end;
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Sprite effect (FxSprite): AnimNo is a sprite number, not an animation; thrown with (VelX, VelY), Vy +1 per frame up to
  6, freed below the view. }
procedure SpawnFxSprite(PosX, PosY, VelX: Integer; VelY: ShortInt; AnimNo: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PosX;
        Y := PosY;
        Vx := VelX;
        Vy := VelY;
        Anim := AnimNo;
        Motion := FxSprite;
        Frame := 0;
        Exit;
      end;
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Hold effect (FxHold): like FxSprite but draws the animation AnimNo (bit 7 ignored) frozen on its first frame; moves and
  draws only on frames with FrameParity <> 0. Used for the body of a beaten boss. }
procedure SpawnFxHold(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PosX;
        Y := PosY;
        Vx := VelX;
        Vy := VelY;
        Anim := AnimNo and $7F;
        Motion := FxHold;
        Frame := 0;
        Exit;
      end;
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Ballistic effect (FxOnce): moves with (VelX, VelY), Vy growing by GravityTick up to 6; the animation AnimNo (bit 7
  ignored) plays once and frees the slot. Muzzle flashes, spark bursts, debris of killed actors. }
procedure SpawnFxOnce(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PosX;
        Y := PosY;
        Vx := VelX;
        Vy := VelY;
        Anim := AnimNo and $7F;
        Motion := FxOnce;
        Frame := 0;
        Exit;
      end;
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Drifting effect (FxLoop): moves with (VelX, VelY), Vy growing by GravityTick up to 4 (on every second frame); the
  animation AnimNo (bit 7 ignored) loops until the effect leaves the bottom of the view. Used for the airboard the hero
  drops and the upper part the Devon ship throws off. }
procedure SpawnFxLoop(PosX, PosY: Integer; VelX, VelY: ShortInt; AnimNo: Integer);
begin
  LoopIdx := 0;
  repeat
    with FxSlots[LoopIdx] do
      if Anim = 0 then
      begin
        X := PosX;
        Y := PosY;
        Vx := VelX;
        Vy := VelY;
        Anim := AnimNo and $7F;
        Motion := FxLoop;
        Frame := 0;
        Exit;
      end;
    Inc(LoopIdx);
  until LoopIdx > 7;
end;

{ Moves the 8 effect slots and queues their animations (QueueAnim, attribute $80 = drawn after the other sprites). With
  FrameParity = 0 FxOnce, FxSprite, FxRise and FxLoop move and queue as with FrameParity <> 0, but FxOnce and FxRise do
  not advance their animation frame (FxOnce is freed at the end of its animation only on odd frames), FxLoop gets no
  gravity (so it gets it only when GravityTick and FrameParity <> 0 coincide) and FxHold neither moves nor draws. FxSprite
  sets the draw attribute $80 on frames with FrameParity = 0 only (DrawQueue is cleared each frame). A slot is freed when
  it passes the bottom of the view (FxRise: the top). }
procedure UpdateFx;
var
  J, I: Integer; { J unused: keeps frame size }
begin
  if FrameParity <> 0 then
  begin
    for I := 0 to MaxFx do
      with FxSlots[I] do
        if Anim <> 0 then
          case Motion of
            FxOnce:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
                  Inc(Frame);
                  if AnimDefs^[Anim].Count <= Frame then Anim := 0;
                end;
              end;
            FxSprite:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + ViewRows < Y then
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
            FxRise:
              begin
                Dec(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if Y + $A < ScrollY then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
                  Inc(Frame);
                end;
              end;
            FxLoop:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 4 then Inc(Vy, GravityTick);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
                  Inc(Frame);
                end;
              end;
            FxHold:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
              end;
          end;
  end
  else
    for I := 0 to MaxFx do
      with FxSlots[I] do
        if Anim <> 0 then
          case Motion of
            FxOnce:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
              end;
            FxSprite:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if Vy < 6 then Inc(Vy);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                begin
                  with DrawQueue[DrawQueueLen] do
                  begin
                    SprNo := Anim;
                    PosX := X;
                    PosY := Y;
                    Attr := AnimLate;
                  end;
                  Inc(DrawQueueLen);
                end;
              end;
            FxRise:
              begin
                Dec(Y, Vy);
                if Vy < 6 then Inc(Vy, GravityTick);
                if Y + $A < ScrollY then
                  Anim := 0
                else
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
              end;
            FxLoop:
              begin
                Inc(X, Vx);
                Inc(Y, Vy);
                if ScrollY + ViewRows < Y then
                  Anim := 0
                else
                begin
                  QueueAnim(Anim, X, Y, Frame, 0, AnimLate);
                  Inc(Frame);
                end;
              end;
          end;
end;

{ Starts an animation at a fixed world position (PosX column, PosY pixel). AnimNo with bit 7 set makes a burst instead:
  six FxOnce particles with VelX 1, 0, -1, 1, 0, -1 and VelY 3 - Random(6). Otherwise the first free of the 16
  entries of the animation list (SparkAnim = 0) is claimed; Flags bit 7 is kept as the foreground flag in
  SparkAnim. The search loop runs one index past the list when all 16 entries are in use: SparkAnim[16] is
  SparkFrame[0] and a write there reaches SparkFrame[16], the low byte of FrameOffCount. }
procedure SpawnSpark(PosX, PosY, AnimNo, Flags: Integer);
var
  I: Integer;
begin
  if AnimNo and AnimLate = AnimLate then
    for I := 0 to 5 do
      SpawnFxOnce(PosX, PosY, 1 - I mod 3, 3 - Random(6), AnimNo)
  else
  begin
    I := -1;
    repeat
      Inc(I);
      if SparkAnim[I] = 0 then
      begin
        SparkFrame[I] := 0;
        SparkAnim[I] := (Flags and AnimLate) + AnimNo;
        SparkX[I] := PosX;
        SparkY[I] := PosY;
        Break;
      end;
    until I > MaxSpark;
  end;
end;

{ Plays the 16-entry animation list at its fixed world positions. On frames with FrameParity <> 0 each entry is queued,
  its frame advances and a finished entry is freed; on the other frames entries with the foreground flag (bit 7)
  are not queued, so they show on every second frame only. }
procedure UpdateSparks;
var
  J, I: Integer; { J unused: keeps frame size }
begin
  if FrameParity <> 0 then
    for I := 0 to MaxSpark do
    begin
      if SparkAnim[I] > 0 then
      begin
        QueueAnim(SparkAnim[I] and AnimNoMask, SparkX[I], SparkY[I], SparkFrame[I], 0, SparkAnim[I] and AnimLate);
        Inc(SparkFrame[I]);
        if AnimDefs^[SparkAnim[I] and AnimNoMask].Count <= SparkFrame[I] then SparkAnim[I] := 0;
      end;
    end
  else
    for I := 0 to MaxSpark do
      if (SparkAnim[I] > 0) and (SparkAnim[I] < AnimLate) then
        QueueAnim(SparkAnim[I] and AnimNoMask, SparkX[I], SparkY[I], SparkFrame[I], 0, SparkAnim[I] and AnimLate);
end;

{ Aiming for a walking shooter at (X, Y) with direction Facing. Returns the direction (-1..1) in which to step so that the
  fall of shot type Kind lands on the hero. For the entries 0 and 1 of the type, whose sprite, VelX and VelY are not zero,
  the landing column is X + HeroDy * VelX div VelY, HeroDy being the vertical distance to the hero; when AimOnly is False
  and that column lies 1..9 columns right of the hero's, the shot is created (so the shooter fires as it passes under the
  target; Timer and State stay unset and no FireSfx is played). Original bug: the landing columns divide by VelY without a
  test (0 is runtime error 200). When the shooter is below the hero it just walks towards it, keeping its direction while
  within 40 columns. The returned step is minus half the smaller landing error, limited to -1..1. }
function ShotAim(X, Y, Facing: Integer; Kind: Byte; AimOnly: Boolean): Integer;
var
  SpeedX, SpeedY, Dx, HeroDy, Unused1, Dy2, Land0, Land1, Step, Unused2, Unused3, Slot: Integer; { Dx, Dy2, Unused*: unread }
  Mask: Byte;

  procedure FindFreeShot;
  begin
    Slot := 0;
    repeat
      if ShotTab[Slot].Spr = 0 then Exit;
      Inc(Slot);
    until Slot > MaxShot;
    Slot := $FF;
  end;

begin
  HeroDy := PlayerY - Y;
  Dy2 := PlayerY + $1F - Y;
  Dx := PlayerCol - X;
  if Y > PlayerY then
  begin
    if X - PlayerCol < -40 then
      Facing := 1
    else if X - PlayerCol > 40 then
      Facing := -1;
    ShotAim := Facing;
  end
  else
  begin
    if (ShotTypes[Kind].Pattern <> PatternDirected) or (Facing = 0) then Mask := 0 else Mask := $80;
    Facing := Mask and Facing;
    SpeedX := ShotTypes[Kind].VelX[0];
    SpeedY := ShotTypes[Kind].VelY[0];
    Land0 := HeroDy * SpeedX div SpeedY;
    if not AimOnly then
      if ShotTypes[Kind].Spr[0] <> 0 then
        if ShotTypes[Kind].VelX[0] and Mask = Facing then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (X + Land0 > PlayerCol) and (X + Land0 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[0];
              Vx := SpeedX;
              Vy := SpeedY;
              Tag := ShotTypes[Kind].Mode[0] + Kind;
            end;
        end;
    SpeedX := ShotTypes[Kind].VelX[1];
    SpeedY := ShotTypes[Kind].VelY[1];
    Land1 := HeroDy * SpeedX div SpeedY;
    if not AimOnly then
      if ShotTypes[Kind].Spr[1] <> 0 then
        if ShotTypes[Kind].VelX[1] and Mask = Facing then
        begin
          FindFreeShot;
          if (Slot <> $FF) and (X + Land1 > PlayerCol) and (X + Land1 < PlayerCol + 10) then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[1];
              Vx := ShotTypes[Kind].VelX[1];
              Vy := ShotTypes[Kind].VelY[1];
              Tag := ShotTypes[Kind].Mode[1] + Kind;
            end;
        end;
    Land0 := (X + Land0 - (PlayerCol + 4)) div 2;
    Land1 := (X + Land1 - (PlayerCol + 4)) div 2;
    if Abs(Land0) > Abs(Land1) then Step := -Land1 else Step := -Land0;
    if Step < -1 then Step := -1 else if Step > 1 then Step := 1;
    ShotAim := Step;
  end;
end;

{ Fires shot type Kind from the point (X, Y) with direction Dir (-1 left, 1 right, 0 none) for Owner (1 hero, 0 enemy)
  and plays ShotType.FireSfx. A type holds up to four shots (Spr[0..3], 0 = unused). Patterns 0 and 4 start only the
  entries whose VelX is 0 or has the sign of Dir (Pattern 4 always filters); pattern 1 starts all entries;
  patterns 2 and 3 start one falling piece with a random one of the four sprites, no sound, and a random upward
  speed; the entry mode 4 starts the actor template Spr[k] instead of a shot. A shot starts level with the
  middle of its sprite, a left-going one a sprite width to the left. Pattern 4 also adds HeroSpeedX div 4 to Vx
  and sets State = 1 (bouncing). A full list (16) drops the shot silently. Timer starts at 0 for every shot. }
procedure FireShot(X, Y, Dir: Integer; Kind, Owner: Byte);
var
  J, Slot: Integer; { J unused: keeps frame size }
  Bouncing, Mask, TagBase: Byte;

  procedure FindFreeShot;
  begin
    Slot := 0;
    repeat
      if ShotTab[Slot].Spr = 0 then Exit;
      Inc(Slot);
    until Slot > MaxShot;
    Slot := $FF;
  end;

begin
  TagBase := (Owner shl 5) + Kind;
  if (ShotTypes[Kind].Pattern <> PatternDirected) or (Dir = 0) then Mask := 0 else Mask := $80;
  case ShotTypes[Kind].Pattern of
  PatternDebrisA..PatternDebrisB:
  begin
    FindFreeShot;
    if Slot <> $FF then
      with ShotTab[Slot] do
      begin
        SX := X;
        SY := Y;
        case Random(4) of
          0: Spr := ShotTypes[Kind].Spr[1];
          1: Spr := ShotTypes[Kind].Spr[2];
          2: Spr := ShotTypes[Kind].Spr[3];
        else
          Spr := ShotTypes[Kind].Spr[0];
        end;
        Dec(SX, FrameWidth[Spr] shr 1);
        if ShotTypes[Kind].Pattern = PatternDebrisB then Vx := 0 else Vx := Dir;
        Vy := -1 - Random(Abs(ShotTypes[Kind].VelY[0]));
        Tag := TagBase + $40;
        Timer := 0;
        State := 0;
      end;
  end
  else
  begin
    if ShotTypes[Kind].Pattern = PatternCarried then
    begin
      Mask := $80;
      Bouncing := 1;
    end
    else
      Bouncing := 0;
    Dir := Mask and Dir;
    if ShotTypes[Kind].Spr[0] <> 0 then
      if (ShotTypes[Kind].VelX[0] = 0) or (ShotTypes[Kind].VelX[0] and Mask = Dir) then
        if ShotTypes[Kind].Mode[0] = ShotSpawnsActor then
          SpawnActor(ShotTypes[Kind].Spr[0], X, Y, Dir)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[0];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[Kind].VelX[0];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Tag := ShotTypes[Kind].Mode[0] + TagBase;
              Vy := ShotTypes[Kind].VelY[0];
              Timer := 0;
              State := Bouncing;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[Kind].Spr[1] <> 0 then
      if (ShotTypes[Kind].VelX[1] = 0) or (ShotTypes[Kind].VelX[1] and Mask = Dir) then
        if ShotTypes[Kind].Mode[1] = ShotSpawnsActor then
          SpawnActor(ShotTypes[Kind].Spr[1], X, Y, Dir)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[1];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[Kind].VelX[1];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[Kind].VelY[1];
              Tag := ShotTypes[Kind].Mode[1] + TagBase;
              Timer := 0;
              State := Bouncing;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[Kind].Spr[2] <> 0 then
      if (ShotTypes[Kind].VelX[2] = 0) or (ShotTypes[Kind].VelX[2] and Mask = Dir) then
        if ShotTypes[Kind].Mode[2] = ShotSpawnsActor then
          SpawnActor(ShotTypes[Kind].Spr[2], X, Y, Dir)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[2];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[Kind].VelX[2];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[Kind].VelY[2];
              Tag := ShotTypes[Kind].Mode[2] + TagBase;
              Timer := 0;
              State := Bouncing;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if ShotTypes[Kind].Spr[3] <> 0 then
      if (ShotTypes[Kind].VelX[3] = 0) or (ShotTypes[Kind].VelX[3] and Mask = Dir) then
        if ShotTypes[Kind].Mode[3] = ShotSpawnsActor then
          SpawnActor(ShotTypes[Kind].Spr[3], X, Y, Dir)
        else
        begin
          FindFreeShot;
          if Slot <> $FF then
            with ShotTab[Slot] do
            begin
              SX := X;
              SY := Y;
              Spr := ShotTypes[Kind].Spr[3];
              Dec(SY, FrameHeight[Spr] shr 1);
              Vx := ShotTypes[Kind].VelX[3];
              if Vx < 0 then Dec(SX, FrameWidth[Spr]);
              Vy := ShotTypes[Kind].VelY[3];
              Tag := ShotTypes[Kind].Mode[3] + TagBase;
              Timer := 0;
              State := Bouncing;
              if State <> 0 then Inc(Vx, HeroSpeedX div 4);
            end;
        end;
    if Dir >= 0 then
      PlaySfxPan(ShotTypes[Kind].FireSfx, $14)
    else
      PlaySfxPan(ShotTypes[Kind].FireSfx, $14);
  end;
  end;
end;

{ Per-frame update of the 16 shots (and the countdown of the 48 ActorHitTimer entries). Every live shot (Spr > 0)
  queues its sprite, then by kind:
  - timed class (Tag bit 7): Timer > 0 would be a falling bomb (Timer -1 every 4th tick, Vy +1 when class bit 6 too,
    stops on solid ground) and ends the update, but FireShot starts every shot with Timer = 0 and nothing else sets
    it. At Timer = 0 the shot blasts on every update: BlastSpr, the first sprite of its hit animation, hurts the hero
    if it overlaps, the animation starts at the shot and HitSfx plays; a hero shot then uses BlastSpr as its damage
    rectangle and is freed, an enemy shot flies on and blasts again each frame.
  - hero shot (ShotPlayerBit): freed on leaving the view; hits the first actor in slot order that has Hitpoints > 0
    (rectangle test AnimHitsRectB), 1 point of damage; bouncing shots (State > 0) reflect off walls up to 16 times,
    the others burst on solid scenery; moves by Vx + ScrollDX div 4, so its speed relative to the screen does not
    depend on camera scrolling. Original bug: a shot freed on leaving the view still runs the actor test once, with
    Spr = 0 against actor slot 0, and can hit it.
  - enemy shot: freed outside the view plus a margin and above the map (SY < 0); hurts the hero on contact
    (AnimHitsRectA) or bursts on scenery. While CamMode = 2 (results tally) enemy shots neither move nor hit.
  Class bit 6 adds 1 to Vy on every second frame, for both owners. }
procedure UpdateShots;
var
  Unused1, J, I, Unused2, ProbeX, ProbeY: Integer; { Unused1, Unused2: keep frame layout }
  Hit: Boolean;
  BlastSpr: Word;
  Left, Right, Top, Bottom: Boolean;
  OldState: Byte;
begin
  { count the 48 ActorHitTimer bytes down to 0 }
  asm
    mov di, offset ActorHitTimer
    xor ch, ch
    cld
    mov dx, MaxActor + 1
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
  for I := 0 to MaxShot do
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
        BlastSpr := 0;
        { timed class }
        if Tag and ShotClassMask > ShotFalls then
        begin
          if Timer <= 0 then
          begin
            BlastSpr := AnimDefs^[ShotTypes[Tag and ShotKindMask].HitAnim].Frames[0];
            if BlastSpr > 0 then
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, BlastSpr, SX, SY) then HurtHero;
            SpawnSpark(SX + FrameWidth[Spr] shr 1, SY + FrameHeight[Spr] shr 1, ShotTypes[Tag and ShotKindMask].HitAnim, 0);
            PlaySfxPan(ShotTypes[Tag and ShotKindMask].HitSfx, SX - ScrollCol);
          end
          else
          begin
            if GameTick and 3 = 0 then
            begin
              Dec(Timer);
              if (Vy > 0) and (Vy < 7) and (Tag and ShotFalls = ShotFalls) then Inc(Vy);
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
        { hero shot }
        if Tag and ShotPlayerBit = ShotPlayerBit then
        begin
          J := 0;
          if (SY + $20 < ScrollY) or (ScrollY + ViewRows < SY) or (SX + 0 < ScrollCol) { literal 0 kept }
            or (SX > ScrollCol + ViewCols - FrameWidth[Spr]) then
            Spr := 0;
          repeat
            if ActorUsed[J] and (ActorTab[J].Hitpoints > 0) then
              with ActorTab[J] do
              begin
                if BlastSpr > 0 then
                begin
                  if Facing < 0 then
                    Hit := AnimHitsRectB(WalkL, ActX, ActY, AnimFrame, BlastSpr, SX, SY)
                  else
                    Hit := AnimHitsRectB(WalkR, ActX, ActY, AnimFrame, BlastSpr, SX, SY);
                end
                else if Facing < 0 then
                  Hit := AnimHitsRectB(WalkL, ActX, ActY, AnimFrame, Spr, SX, SY)
                else
                  Hit := AnimHitsRectB(WalkR, ActX, ActY, AnimFrame, Spr, SX, SY);
                if Hit then
                begin
                  ActorHitTimer[J] := 4;
                  if BlastSpr = 0 then Spr := 0;
                  Dec(Hitpoints);
                  { Modifier 8 is a boss: a hit costs a hit point and arms BossDeathTimer; BossHitGuard (set by the owl,
                    itOwlBoss, while it has eggs left) absorbs the arming of one hit but not the hit point }
                  if Modifier = mdBoss then
                  begin
                    if BossHitGuard then BossHitGuard := False else BossDeathTimer := $7E;
                  end
                  else if Hitpoints = 0 then
                  begin
                    { actors of intel type 7 are revived with the template's Hitpoints Par17 times }
                    if (IntelType = itSnake) and (Par17 > 0) then
                    begin
                      if Vx > 0 then
                        SpawnFxOnce(ActX, ActY, 1, 0, Par19)
                      else
                        SpawnFxOnce(ActX, ActY, -1, 0, Par19);
                      Dec(Par17);
                      ActorUsed[J] := True;
                      Hitpoints := EventDefs[EventNo].Hitpoints;
                    end
                    else
                    begin
                      { enemy, destructible scenery ($15) or platform: death spark, kill count, score; slot freed.
                        ShotTypes[IntelType and $1F] below indexes by the victim's kind, inside the with of the actor;
                        original bug (probably meant the shot's Kind), the same in the two other uses }
                      if (Modifier = mdEnemy) or (IntelType = itScenery) or (Modifier = mdPlatform) then
                      begin
                        if (Facing < 0) and (DeathSparkL <> 0) then
                          SpawnSpark(ActX, ActY, DeathSparkL, 0)
                        else if (Facing >= 0) and (DeathSparkR <> 0) then
                          SpawnSpark(ActX, ActY, DeathSparkR, 0)
                        else
                          SpawnSpark(FrameWidth[Spr] + SX, SY, ShotTypes[IntelType and $1F].HitAnim, 0);
                        if IntelType <> itScenery then Inc(EnemiesKilled);
                        Inc(PlayerScore, Score);
                        ActorUsed[J] := False;
                      end
                      else
                        SpawnSpark(FrameWidth[Spr] + SX, SY, ShotTypes[IntelType and $1F].HitAnim, 0);
                      PlaySfxPan(Sample, SX - ScrollCol);
                      Hitpoints := -99;
                      AnimFrame := 0;
                      AnimTimer := 0;
                      { removes the event number of the tile the actor was started from }
                      LevelTiles^[StartX, StartY] := LevelTiles^[StartX, StartY] and $80FF;
                      if IntelType = itScenery then
                      begin
                        SavedBlockUsed[Par1B] := False;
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
                      else if (IntelType = itRoller) and (Par1B = 1) then
                      begin  { woken with 1 hit point; original bug: it was counted in EnemiesKilled above and is again }
                        Par1B := 0;
                        ActorUsed[J] := True;
                        Hitpoints := 1;
                      end;
                    end;
                  end
                  else
                  begin
                    if (IntelType = itScenery) and (Par17 <> 0) then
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
          { bouncing shot: probes the four edges, reflects the velocity per blocked edge }
          if State > 0 then
          begin
            Right := CellFree(SX + FrameWidth[Spr], SY);
            Left := CellFree(SX, SY);
            Top := CellFree(SX + FrameWidth[Spr] shr 1, SY);
            Bottom := CellFree(SX + FrameWidth[Spr] shr 1, SY + FrameHeight[Spr]);
            OldState := State;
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
            if OldState <> State then PlaySfxPan(ShotTypes[Tag and ShotKindMask].HitSfx, SX - ScrollCol);
            if State > $10 then
            begin
              if Vx > 0 then ProbeX := SX + FrameWidth[Spr] else ProbeX := SX;
              if Vy > 0 then ProbeY := SY + FrameHeight[Spr] else ProbeY := SY;
              SpawnSpark(ProbeX, ProbeY, ShotTypes[Tag and ShotKindMask].HitAnim, 0);
              Spr := 0;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end
          else
          begin
            if Spr <> 0 then
            begin
              if Vx > 0 then ProbeX := SX - 1 + FrameWidth[Spr] else ProbeX := SX + 1;
              if Vy > 0 then ProbeY := SY - 1 + FrameHeight[Spr] else ProbeY := SY + 1;
              if not CellFree(ProbeX, ProbeY) then
              begin
                if BlastSpr = 0 then
                begin
                  SpawnSpark(ProbeX, ProbeY, ShotTypes[Tag and ShotKindMask].HitAnim, 0);
                  PlaySfxPan(ShotTypes[Tag and ShotKindMask].HitSfx, ProbeX - ScrollCol);
                  Spr := 0;
                end
                else
                  Vy := 0;
              end;
            end;
            if BlastSpr = 0 then
              Inc(SX, Vx + ScrollDX div 4)
            else if Timer <= 0 then
              Spr := 0;
            Inc(SY, Vy);
          end;
        end
        else
        begin
          { enemy shot }
          if CamMode <> 2 then
          begin
            if (SY < 0) or (SY + $3C < ScrollY) or (ScrollY + ViewRows + $3C < SY) or (SX + $14 < ScrollCol)
              or (SX > ScrollCol + $63) then
              Spr := 0;
            if Spr > 0 then
            begin
              if AnimHitsRectA(HeroAnim, PlayerCol, PlayerY, PlayerFrame, Spr, SX, SY) then
              begin
                HurtHero;
                SpawnSpark(FrameWidth[Spr] shr 1 + SX, FrameHeight[Spr] shr 1 + SY,
                  ShotTypes[Tag and ShotKindMask].HitAnim, 0);
                PlaySfx(ShotTypes[Tag and ShotKindMask].HitSfx);
                Spr := 0;
              end
              else
              begin
                if Vx > 0 then ProbeX := SX + FrameWidth[Spr] else ProbeX := SX;
                if Vy > 0 then ProbeY := SY + FrameHeight[Spr] else ProbeY := SY;
                if not CellFree(ProbeX, ProbeY) then
                begin
                  SpawnSpark(ProbeX, ProbeY, ShotTypes[Tag and ShotKindMask].HitAnim, 0);
                  PlaySfxPan(ShotTypes[Tag and ShotKindMask].HitSfx, ProbeX - ScrollCol);
                  Spr := 0;
                end;
              end;
            end;
            Inc(SX, Vx);
            Inc(SY, Vy);
          end;
        end;
        { falling class: Vy + 1 on every second frame }
        if FrameParity <> 0 then
          if Tag and ShotFalls = ShotFalls then Inc(Vy);
      end;
end;

end.
