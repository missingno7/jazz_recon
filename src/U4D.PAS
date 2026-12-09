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
    with P_78DC^[Anim] do
    begin
      if Count = 0 then Exit;
      Idx := Frame mod Count;
      with A_E66A[W_E21C] do
      begin
        if Frames[Idx] <> $FF then
        begin
          SprNo := Frames[Idx];
          PosX := OffX[Idx] + X;
          PosY := OffY[Idx] + Y;
          Tag1 := Attr1;
          Tag2 := Attr2;
          Inc(W_E21C);
        end;
        if (Next > 0) and (Cnt < 9) then
        begin
          Inc(Cnt);
          Anim := Next;
          Inc(X, DX);
          Inc(Y, DY);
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
    with P_78DC^[Anim] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X + 1;
        B := OffY[Idx] + Y;
        if (RR > A) and (A - 1 + B_A09E[Fr] > RX) and (RB > B) and (B_A1C4[Fr] + B > RY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Anim := Next;
        Inc(X, DX);
        Inc(Y, DY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Cnt := 0;
  RR := B_A09E[Spr] + RX;
  RB := B_A1C4[Spr] + RY;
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
    with P_78DC^[Anim] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X;
        B := OffY[Idx] + Y;
        if (RR >= A) and (B_A09E[Fr] + A > RX) and (RB > B) and (B_A1C4[Fr] + B > RY) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Anim := Next;
        Inc(X, DX);
        Inc(Y, DY);
        Step;
      end;
    end;
  end;

begin
  Hit := False;
  Cnt := 0;
  RR := B_A09E[Spr] + RX;
  RB := B_A1C4[Spr] + RY;
  Step;
  AnimHitsRectB := Hit;
end;

procedure SetAnimBox;
var
  Idx: Integer;
begin
  with P_78DC^[B_E253] do
  begin
    Idx := W_C536 mod Count;
    BoxL := OffX[Idx] + I_E186 + 1;
    BoxR := BoxL - 2 + B_A09E[Frames[Idx]];
    BoxT := OffY[Idx] + I_E188;
    BoxB := B_A1C4[Frames[Idx]] + BoxT;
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
    with P_78DC^[Spr] do
    begin
      Idx := Frame mod Count;
      Fr := Frames[Idx];
      if Fr <> $FF then
      begin
        A := OffX[Idx] + X;
        B := OffY[Idx] + Y;
        if (BoxR > A) and (B_A09E[Fr] + A > BoxL) and (BoxB > B) and (B_A1C4[Fr] + B > BoxT) then
        begin
          Hit := True;
          Exit;
        end;
      end;
      if (Next > 0) and (Next < 129) and (Cnt < 9) then
      begin
        Inc(Cnt);
        Spr := Next;
        Inc(X, DX);
        Inc(Y, DY);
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
