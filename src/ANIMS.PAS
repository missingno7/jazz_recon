unit Anims;
{ Animation chains: queueing the sprites of an animation for drawing, and overlap tests of an animation against a
  sprite-sized rectangle or against the hero's box (provisional name). X is in 4-pixel columns, Y in pixels. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

procedure QueueAnim(Anim, X, Y, Frame: Integer; Shift, InFront: Byte);
function AnimHitsRectA(Anim, X, Y, Frame, RectSpr, RectX, RectY: Integer): Boolean;
function AnimHitsRectB(Anim, X, Y, Frame, RectSpr, RectX, RectY: Integer): Boolean;
procedure SetAnimBox;
function AnimHitsBox(Anim, X, Y, Frame: Integer): Boolean;

var
  BoxL, BoxT, BoxR, BoxB: Integer;

implementation

uses Globals;

{ Queues for drawing the sprite of frame Frame (modulo the frame count) of animation Anim, positioned at (X, Y) plus the
  frame's offsets, then the sprite of the animation chained by Next (shifted by NextDX/NextDY), at most 9 links. Each
  queued DrawRec gets Mode = Shift (0..3, the pixel within the column) and Attr = InFront (bit 7: drawn after the other
  sprites; bits 0..6: solid colour override). Frames numbered $FF are skipped; an animation outside 0..127 or without
  frames queues nothing. DrawQueue (128 entries) is not checked for overflow. }
procedure QueueAnim(Anim, X, Y, Frame: Integer; Shift, InFront: Byte);
var
  Idx: Integer;
  Links: Word;

  procedure Step;
  begin
    if (Anim < 0) or (Anim > 127) then Exit;
    with AnimDefs^[Anim] do
    begin
      if Count = 0 then Exit;
      Idx := Frame mod Count;
      with DrawQueue[DrawQueueLen] do
      begin
        if Frames[Idx] <> $FF then
        begin
          SprNo := Frames[Idx];
          PosX := OffX[Idx] + X;
          PosY := OffY[Idx] + Y;
          Mode := Shift;
          Attr := InFront;
          Inc(DrawQueueLen);
        end;
        if (Next > 0) and (Links < 9) then
        begin
          Inc(Links);
          Anim := Next;
          Inc(X, NextDX);
          Inc(Y, NextDY);
          Step;
        end;
      end;
    end;
  end;

begin
  Links := 0;
  Step;
end;

{ True when animation Anim, drawn at (X, Y) with frame Frame, overlaps the rectangle of sprite RectSpr placed at (RectX,
  RectY); every sprite of the chain (Next, up to 9 links, shifted by NextDX/NextDY) is tested.
  Variant A (enemy shots against the hero): sprites one column narrower on the left than in B.
  Divides by the frame count. }
function AnimHitsRectA(Anim, X, Y, Frame, RectSpr, RectX, RectY: Integer): Boolean;
var
  Links: Word;
  Hit: Boolean;
  RectR, RectB: Integer;

  procedure Step;
  var
    Idx, SprNo, Left, Top: Integer;
  begin
    if (Anim < 0) or (Anim > 128) then Exit;
    with AnimDefs^[Anim] do
    begin
      Idx := Frame mod Count;
      SprNo := Frames[Idx];
      if SprNo <> $FF then
      begin
        Left := OffX[Idx] + X + 1;
        Top := OffY[Idx] + Y;
        if (RectR > Left) and (Left - 1 + FrameWidth[SprNo] > RectX) and (RectB > Top) and
          (FrameHeight[SprNo] + Top > RectY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Links < 9) then
      begin
        Inc(Links);
        Anim := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Links := 0;
  RectR := FrameWidth[RectSpr] + RectX;
  RectB := FrameHeight[RectSpr] + RectY;
  Step;
  AnimHitsRectA := Hit;
end;

{ True when animation Anim, drawn at (X, Y) with frame Frame, overlaps the rectangle of sprite RectSpr placed at (RectX,
  RectY); every sprite of the chain (Next, up to 9 links, shifted by NextDX/NextDY) is tested.
  Variant B (hero shots against actors): full sprite width.
  Divides by the frame count. }
function AnimHitsRectB(Anim, X, Y, Frame, RectSpr, RectX, RectY: Integer): Boolean;
var
  Links: Word;
  Hit: Boolean;
  RectR, RectB: Integer;

  procedure Step;
  var
    Idx, SprNo, Left, Top: Integer;
  begin
    if (Anim < 0) or (Anim > 128) then Exit;
    with AnimDefs^[Anim] do
    begin
      Idx := Frame mod Count;
      SprNo := Frames[Idx];
      if SprNo <> $FF then
      begin
        Left := OffX[Idx] + X;
        Top := OffY[Idx] + Y;
        if (RectR >= Left) and (FrameWidth[SprNo] + Left > RectX) and (RectB > Top) and
          (FrameHeight[SprNo] + Top > RectY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Links < 9) then
      begin
        Inc(Links);
        Anim := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Links := 0;
  RectR := FrameWidth[RectSpr] + RectX;
  RectB := FrameHeight[RectSpr] + RectY;
  Step;
  AnimHitsRectB := Hit;
end;

{ Sets the hero's hit box (BoxL..BoxB) from the frame PlayerFrame of animation HeroAnim: the sprite rectangle at
  (PlayerCol, PlayerY), one column narrower on each side. Divides by the frame count. }
procedure SetAnimBox;
var
  Idx: Integer;
begin
  with AnimDefs^[HeroAnim] do
  begin
    Idx := PlayerFrame mod Count;
    BoxL := OffX[Idx] + PlayerCol + 1;
    BoxR := BoxL - 2 + FrameWidth[Frames[Idx]];
    BoxT := OffY[Idx] + PlayerY;
    BoxB := FrameHeight[Frames[Idx]] + BoxT;
  end;
end;

{ True when animation Anim (0..128) at (X, Y) with frame Frame overlaps the hero's box set by SetAnimBox; every sprite
  of the chain is tested (Next, up to 9 links, only while Next < 129). }
function AnimHitsBox(Anim, X, Y, Frame: Integer): Boolean;
var
  Links: Byte;
  Hit: Boolean;

  procedure Step;
  var
    Idx, SprNo, Left, Top: Integer;
  begin
    with AnimDefs^[Anim] do
    begin
      Idx := Frame mod Count;
      SprNo := Frames[Idx];
      if SprNo <> $FF then
      begin
        Left := OffX[Idx] + X;
        Top := OffY[Idx] + Y;
        if (BoxR > Left) and (FrameWidth[SprNo] + Left > BoxL) and (BoxB > Top) and (FrameHeight[SprNo] + Top > BoxT) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Next < 129) and (Links < 9) then
      begin
        Inc(Links);
        Anim := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  if (Anim < 0) or (Anim > 128) then
    AnimHitsBox := False
  else
  begin
    Links := 0;
    Hit := False;
    Step;
    AnimHitsBox := Hit;
  end;
end;

end.
