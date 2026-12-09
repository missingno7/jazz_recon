program CG;
{ Code-generation comparison probe: compiled by BPC 7.0 and BPC 7.01. }
{$G+,R-,S-,I-,Q-,X+}
uses Crt, Dos;
type
  PNode = ^TNode;
  TNode = record Next: PNode; Val: Longint; Name: string[30]; end;
  TObj = object
    X, Y: Integer;
    constructor Init(AX, AY: Integer);
    procedure Move(DX, DY: Integer); virtual;
    function Area: Longint; virtual;
    destructor Done; virtual;
  end;
  PObj = ^TObj;
  TBuf = array[0..319] of Byte;
var
  Head: PNode; O: PObj; Buf: TBuf; Scr: array[0..199] of ^TBuf;
  I, J, K: Integer; W: Word; L, M: Longint; S: string; C: Char; B: Boolean;
  St: set of 0..63; Regs: Registers; Tab: array[1..16] of Integer;
const
  Names: array[0..3] of string[8] = ('ZERO', 'ONE', 'TWO', 'THREE');
  Speeds: array[0..4] of Shortint = (-2, -1, 0, 1, 2);
constructor TObj.Init(AX, AY: Integer); begin X := AX; Y := AY; end;
procedure TObj.Move(DX, DY: Integer); begin Inc(X, DX); Dec(Y, DY); end;
function TObj.Area: Longint; begin Area := Longint(X) * Y; end;
destructor TObj.Done; begin end;
function Clamp(V, Lo, Hi: Integer): Integer;
begin if V < Lo then Clamp := Lo else if V > Hi then Clamp := Hi else Clamp := V; end;
procedure Outer(N: Integer; var Res: Longint);
var T: Integer;
  procedure Inner(D: Integer); begin Inc(T, D * N); if T > 100 then Res := T; end;
begin T := 0; while N > 0 do begin Inner(N and 7); Dec(N); end; end;
function Sum(const A: array of Integer): Longint;
var I: Integer; R: Longint; begin R := 0; for I := Low(A) to High(A) do R := R + A[I]; Sum := R; end;
procedure Blit(var Dst; const Src; Count: Word); assembler;
asm
  push ds; lds si, Src; les di, Dst; mov cx, Count; cld; shr cx, 1; rep movsw; adc cx, cx; rep movsb; pop ds
end;
procedure AddNode(V: Longint; const N: string);
var P: PNode; begin New(P); P^.Val := V; P^.Name := N; P^.Next := Head; Head := P; end;
function Mix(A, B: Word): Word; inline($58/$5A/$31/$D0);
begin
  Head := nil;
  for I := 1 to 16 do Tab[I] := Clamp(I * 37 - 200, -50, 50);
  L := Sum(Tab); Outer(ParamCount + 5, L);
  for I := 0 to 3 do AddNode(I * L, Names[I]);
  New(O, Init(3, 4)); O^.Move(Speeds[1], Speeds[4]); M := O^.Area; Dispose(O, Done);
  case ParamCount of
    0: S := 'none'; 1..3: S := 'few'; 4, 6, 8: S := 'even'; else S := 'many';
  end;
  St := [1, 3, 5..9]; B := (ParamCount in St) and not (Byte(L) in [10..20]);
  W := Mix(Lo(L), Hi(M)); C := Chr(Ord('A') + W mod 26);
  with Regs do begin AX := $13; Intr($10, Regs); end;
  FillChar(Buf, SizeOf(Buf), C); Blit(Buf[1], Buf[0], 100);
  K := 0; J := 0;
  repeat Inc(K); J := J + K shl 2 - K shr 1; until (K >= 20) or KeyPressed;
  if Port[$60] = 1 then Halt(1);
  Mem[SegA000:0] := Lo(J); MemW[Seg0040:$17] := W;
  while Head <> nil do begin S := S + Head^.Name; Head := Head^.Next; end;
  Writeln(S, L, M, B, C, J);
end.
