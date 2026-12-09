program P2;
{ Pulls in a broad set of System routines to compare against Jazz's System segment. }
uses Crt;
type TRec = record a: Integer; b: Longint; end;
var
  L, M: Longint; W: Word; I: Integer; R, Q: Real; S, T: string; F: file; TF: Text;
  FR: file of TRec; Rec: TRec; P: Pointer; PR: ^TRec; St: set of Char; C: Char; B: Boolean;
  Buf: array[0..255] of Byte;
begin
  L := ParamCount; M := L * 1234567; L := M div 77; M := M mod 13;
  L := L shl (W and 31); M := M shr (W and 31);
  R := L; Q := R * 2.5 / 3.0 + Sqrt(R) + Sin(R) + Cos(R) + ArcTan(R) + Ln(Abs(R)+1) + Exp(R/1000);
  I := Round(Q); L := Trunc(Q); R := Frac(Q) + Int(Q);
  S := ParamStr(0); T := Copy(S, 2, 3) + S; Insert('x', S, 2); Delete(S, 1, 1);
  I := Pos('a', S); Str(L, S); Val(S, L, I); Str(R:8:2, T); Val(T, R, I);
  St := ['a'..'z']; B := S[1] in St; C := UpCase(S[1]);
  FillChar(Buf, SizeOf(Buf), 0); Move(Buf, Buf[1], 10);
  GetMem(P, 100); FreeMem(P, 100); New(PR); Dispose(PR); W := MaxAvail + MemAvail;
  Randomize; I := Random(100); R := Random;
  Assign(F, 'X'); {$I-} Reset(F, 1); BlockRead(F, Buf, 1); Seek(F, 0); I := FileSize(F); Close(F);
  Rewrite(F, 1); BlockWrite(F, Buf, 1); Close(F); Erase(F); {$I+}
  I := IOResult;
  Assign(TF, 'Y'); {$I-} Reset(TF); Readln(TF, S); Read(TF, I); Close(TF); Append(TF); Rewrite(TF);
  Writeln(TF, S, I:5, L, R:6:2, C, B); Close(TF); {$I+}
  Assign(FR, 'Z'); {$I-} Reset(FR); Read(FR, Rec); Write(FR, Rec); Close(FR); {$I+}
  if Eof(TF) or Eoln(TF) then Halt(2);
  GetDir(0, S); ChDir(S); MkDir('Q'); RmDir('Q');
  Writeln(S, L, ' ', W, ' ', R:0:3, ' ', Hi(W), Lo(W), Swap(W), Odd(L), Ord(C), Chr(65), Length(S));
  RunError(3);
end.
