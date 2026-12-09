unit DosUse;
{ Library probe: links the six stock Dos objects Jazz HH94 links (TIME FIND VECT SPLT ENVS INTR.OBP,
  docs/notes/unitmap.md); one call per object suffices, an object is linked whole. }
{$G+,S-,R-,Q-,N-}
interface
procedure Exercise;
implementation
uses Dos;
procedure Exercise;
var
  Y, M, D, W: Word;
  SR: SearchRec;
  P: Pointer;
  Dir: DirStr; Nam: NameStr; Ext: ExtStr;
  R: Registers;
  S: string;
  I: Integer;
begin
  GetDate(Y, M, D, W);
  FindFirst('*.*', AnyFile, SR); FindNext(SR);
  GetIntVec(8, P); SetIntVec(8, P);
  FSplit('A.B', Dir, Nam, Ext);
  I := EnvCount; S := EnvStr(I);
  MsDos(R);
end;
end.
