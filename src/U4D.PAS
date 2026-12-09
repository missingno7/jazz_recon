unit U4D;
{ Animation chains: queueing a chain for drawing, and hit tests of a chain against a rectangle or the last box
  (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

procedure QueueAnim(Anim, X, Y, Frame: Integer; Attr1, Attr2: Byte);
function AnimHitsRectA(Anim, X, Y, Frame, Spr, RX, RY: Integer): Boolean;
function AnimHitsRectB(Anim, X, Y, Frame, Spr, RX, RY: Integer): Boolean;
procedure SetAnimBox;
function AnimHitsBox(Spr, X, Y, Frame: Integer): Boolean;

var
  BoxL, BoxT, BoxR, BoxB: Integer;

implementation

uses U6_3CD7;

procedure QueueAnim(Anim, X, Y, Frame: Integer; Attr1, Attr2: Byte);
var
  Idx: Integer;
  Cnt: Word;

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
          Mode := Attr1;
          Attr := Attr2;
          Inc(DrawQueueLen);
        end;
        if (Next > 0) and (Cnt < 9) then
        begin
          Inc(Cnt);
          Anim := Next;
          Inc(X, NextDX);
          Inc(Y, NextDY);
          Step;
        end;
      end;
    end;
  end;

begin
  Cnt := 0;
  Step;
end;

function AnimHitsRectA(Anim, X, Y, Frame, Spr, RX, RY: Integer): Boolean;
var
  Cnt: Word;
  Hit: Boolean;
  RR, RB: Integer;

  procedure Step;
  var
    Idx, Fr, A, B: Integer;
  begin
    if (Anim < 0) or (Anim > 128) then Exit;
    with AnimDefs^[Anim] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X + 1;
        B := OffY[Idx] + Y;
        if (RR > A) and (A - 1 + FrameWidth[Fr] > RX) and (RB > B) and (FrameHeight[Fr] + B > RY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Anim := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Cnt := 0;
  RR := FrameWidth[Spr] + RX;
  RB := FrameHeight[Spr] + RY;
  Step;
  AnimHitsRectA := Hit;
end;

function AnimHitsRectB(Anim, X, Y, Frame, Spr, RX, RY: Integer): Boolean;
var
  Cnt: Word;
  Hit: Boolean;
  RR, RB: Integer;

  procedure Step;
  var
    Idx, Fr, A, B: Integer;
  begin
    if (Anim < 0) or (Anim > 128) then Exit;
    with AnimDefs^[Anim] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X;
        B := OffY[Idx] + Y;
        if (RR >= A) and (FrameWidth[Fr] + A > RX) and (RB > B) and (FrameHeight[Fr] + B > RY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Anim := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Cnt := 0;
  RR := FrameWidth[Spr] + RX;
  RB := FrameHeight[Spr] + RY;
  Step;
  AnimHitsRectB := Hit;
end;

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

function AnimHitsBox(Spr, X, Y, Frame: Integer): Boolean;
var
  Cnt: Byte;
  Hit: Boolean;

  procedure Step;
  var
    Idx, Fr, A, B: Integer;
  begin
    with AnimDefs^[Spr] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X;
        B := OffY[Idx] + Y;
        if (BoxR > A) and (FrameWidth[Fr] + A > BoxL) and (BoxB > B) and (FrameHeight[Fr] + B > BoxT) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Next < 129) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Spr := Next;
        Inc(X, NextDX);
        Inc(Y, NextDY);
        Step;
      end;
    end;
  end;

begin
  if (Spr < 0) or (Spr > 128) then
    AnimHitsBox := False
  else
  begin
    Cnt := 0;
    Hit := False;
    Step;
    AnimHitsBox := Hit;
  end;
end;

end.
