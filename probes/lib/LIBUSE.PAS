unit LibUse;
{ Library probe: uses exactly the System/Crt services Jazz HH94 links (doc 14 14.4), so that the
  stock System objects linked by smart linking are the same set as in the oracle's segment 10. }
{$G+,S-,R-,Q-,N-}
interface
procedure Exercise;
implementation
uses Crt;
type
  Big = array[1..300] of Byte;
procedure Exercise;
{ all variables are local: LibUse adds nothing to DS, so Crt's and System's data stay adjacent as in Jazz }
var
  F: file;
  T: Text;
  S, S2: string;
  P: Pointer;
  L: Longint;
  R: Real;
  I, Code: Integer;
  W: Word;
  C: Char;
  A, B: Big;
  Pk: array[1..8] of Char;
begin
  GetMem(P, 10);
  L := MaxAvail;
  Assign(F, 'X'); Reset(F, 1); Rewrite(F, 1);
  BlockRead(F, A, 1); BlockWrite(F, A, 1); Seek(F, 0);
  L := FilePos(F); L := FileSize(F);
  if Eof(F) then ;
  Close(F);
  I := IOResult;
  Assign(T, 'Y'); Rewrite(T);
  Write(T, S); Write(T, C); Write(T, I); WriteLn(T);
  Close(T);
  S := ParamStr(ParamCount);
  A := B;
  L := L * L; L := L div I; L := L shl I; L := L shr I;
  S := Copy(S, 1, 2) + S2; I := Pos(S, S2); Delete(S, 1, 1);
  if S = S2 then ; S := C; S := Pk;
  R := I; R := R + R; R := R - R; R := R * R; R := R / R; I := Round(R); R := Sin(R) + Cos(R);
  Randomize; I := Random(10);
  Str(I, S); Val(S, I, Code);
  Move(A, B, 1); FillChar(A, 1, 0);
  C := UpCase(C);
  Sound(100); NoSound; GotoXY(1, 1); I := WhereY;
  if KeyPressed then C := ReadKey;
  Halt(1);
end;
end.
