unit PasProbe;
{ Compiled-Pascal vocabulary for game-style code that Turbo Vision lacks (ports, Mem, shifts, Longint math,
  loops over arrays, sets, case, nested procedures). Pure Pascal: no asm, no inline. Training data for
  tools/formcensus.py only; never part of src/. }
{$G+,S-,R-,Q-,I-}
interface
type
  TRow = array[0..319] of Byte;
  PRow = ^TRow;
  TRec = record X, Y: Integer; W: Word; L: Longint; B: Byte; S: string[12]; end;
var
  G, H: Word; GI: Integer; GB, GC: Byte; GL, GM: Longint; GP: PRow; GR: TRec; GBool: Boolean;
  Tab: array[0..63] of Word; BTab: array[0..255] of Byte; Recs: array[1..16] of TRec;
procedure PortOps;
procedure MemOps;
procedure ShiftOps;
procedure LongOps;
function LoopOps(N: Integer): Word;
procedure SetCase(K: Byte);
procedure Nested(A: Integer);
function StrOps(const S: string): Byte;
procedure RecOps(var R: TRec; V: TRec);
procedure PtrOps(P: Pointer);
procedure BoolOps(A, B: Boolean);
procedure WaitRetrace;
procedure SetPal(C, R, G_, B: Byte);
procedure FillOps;
function Clamp(V, Lo_, Hi_: Integer): Integer;
type
  TFrame = record W, H: Byte; Data: array[0..3] of Word; XO, YO: Shortint; end;
  TAnim = record Count, Speed: Byte; Frames: array[0..15] of TFrame; end;
  PAnimArr = ^TAnimArr;
  TAnimArr = array[0..127] of TAnim;
var
  Anims: PAnimArr; BoxX1, BoxY1, BoxX2, BoxY2: Integer;
function HitTest(Anim, X, Y, Frame, RX, RY: Integer): Boolean;
procedure Queue(Anim, X, Y, Frame: Integer; A1, A2: Byte);
implementation
procedure PortOps;
var V: Byte; W: Word;
begin
  Port[$3C8] := GB;
  Port[$3C9] := BTab[GC];
  V := Port[$3DA];
  W := PortW[$3C4];
  PortW[$3C4] := $0F02;
  PortW[$3D4] := (H shl 8) or $0C;
  if V and 8 <> 0 then GB := V;
  G := W;
end;
procedure MemOps;
var I: Word;
begin
  Mem[SegA000:G] := GB;
  MemW[SegA000:G + 2] := H;
  GB := Mem[$40:$49];
  for I := 0 to 319 do Mem[SegA000:I] := GP^[I];
  MemL[Seg(GL):Ofs(GL)] := GM;
  GP^[G] := Lo(H);
  GC := Hi(H);
  H := Swap(H);
end;
procedure ShiftOps;
begin
  G := G shl 2;
  H := H shr GC;
  GI := GI div 2;
  GI := GI shl 1 + GI;
  G := (G and $FF00) or GB;
  GB := Byte(G xor H);
  GL := GL shl 8;
  GM := GM shr 4;
  G := G mod 320;
  GI := -GI;
  G := not G;
end;
procedure LongOps;
begin
  GL := GL * GM;
  GL := GL div 320;
  GM := GM mod 7;
  GL := Longint(G) * H;
  GL := GL + G;
  if GL > GM then GL := GM;
  GI := Integer(GL);
  GL := Abs(GL);
  GM := GL - 100000;
end;
function LoopOps(N: Integer): Word;
var I, J: Integer; S: Word;
begin
  S := 0;
  for I := 1 to N do
    for J := N downto 0 do
      Inc(S, Tab[(I + J) and 63]);
  I := 0;
  while (I < N) and (BTab[I] <> 0) do Inc(I);
  repeat Dec(I) until (I <= 0) or (BTab[I] = 255);
  LoopOps := S + I;
end;
procedure SetCase(K: Byte);
begin
  case K of
    0: G := 1;
    1..4: G := 2;
    5, 7, 9: G := 3;
    $80..$FF: G := 4;
  else G := 0;
  end;
  if K in [1, 3, 5, 10..20] then Inc(H);
  if Odd(K) then Dec(H, 2);
end;
procedure Nested(A: Integer);
var T: Integer;
  procedure Step(D: Integer);
  begin
    T := T + D * A;
    if T > 100 then Exit;
    GI := T;
  end;
begin
  T := 0;
  Step(1);
  Step(-A);
end;
function StrOps(const S: string): Byte;
var L: string[20]; K: Byte;
begin
  L := Copy(S, 2, 5);
  K := Pos('A', S);
  if S = 'XY' then K := 0;
  L := L + 'Z';
  StrOps := Length(L) + K + Ord(S[1]);
end;
procedure RecOps(var R: TRec; V: TRec);
begin
  with R do
  begin
    X := V.X + 1;
    Y := V.Y;
    W := W + 1;
  end;
  R.S := V.S;
  Recs[GB] := R;
  Recs[GC].X := Recs[GB].Y;
end;
procedure PtrOps(P: Pointer);
var Q: PRow;
begin
  Q := P;
  if Q <> nil then Q^[0] := 0;
  GP := Ptr(Seg(P^), Ofs(P^) + 16);
  Move(Q^, GP^, 320);
  FillChar(Q^, 320, 0);
end;
procedure BoolOps(A, B: Boolean);
begin
  GBool := A and not B;
  if A or (G > H) then GBool := not GBool;
  if (GI < 0) or (GI > 199) then Exit;
  GBool := (G = H) xor A;
end;
procedure WaitRetrace;
begin
  while Port[$3DA] and 8 <> 0 do;
  while Port[$3DA] and 8 = 0 do;
end;
procedure SetPal(C, R, G_, B: Byte);
begin
  Port[$3C8] := C;
  Port[$3C9] := R;
  Port[$3C9] := G_;
  Port[$3C9] := B;
end;
procedure FillOps;
var I: Integer;
begin
  for I := 0 to 63 do Tab[I] := I * 84;
  FillChar(BTab, SizeOf(BTab), 255);
  Move(Tab, BTab, 128);
end;
function Clamp(V, Lo_, Hi_: Integer): Integer;
begin
  if V < Lo_ then V := Lo_ else if V > Hi_ then V := Hi_;
  Clamp := V;
end;
function HitTest(Anim, X, Y, Frame, RX, RY: Integer): Boolean;
var P: ^TAnim; F, W, H: Integer; Hit: Boolean;
  procedure Step;
  begin
    if (X + W < RX) or (Y + H < RY) then Exit;
    if X > RX + P^.Frames[F].W then Exit;
    Hit := True;
  end;
begin
  Hit := False;
  if (Anim < 0) or (Anim > 127) then begin HitTest := False; Exit; end;
  P := @Anims^[Anim];
  F := Frame mod P^.Count;
  W := P^.Frames[F].W;
  if W = 255 then begin HitTest := False; Exit; end;
  H := P^.Frames[F].H + P^.Frames[F].YO + Y + 1;
  Step;
  HitTest := Hit;
end;
procedure Queue(Anim, X, Y, Frame: Integer; A1, A2: Byte);
var I: Integer;
  procedure Put(D: Integer);
  begin
    Inc(I);
    Tab[I and 63] := Anim shl 6 + D + X;
    BTab[I] := A1 or A2;
    if Y < BoxY1 then BoxY1 := Y;
    if X + D > BoxX2 then BoxX2 := X + D;
  end;
begin
  I := Frame;
  with Anims^[Anim] do
    if Count > 0 then
    begin
      Put(Frames[0].XO);
      Put(Speed);
    end;
  Put(-1);
end;
end.
