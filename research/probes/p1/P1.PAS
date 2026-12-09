program P1;
{$D Game System by Digital Dimensions tel: +31-10-4679962}
uses Crt, Dos;
var X: Word;
begin
  X := MemW[Seg0040:$6C];
  Writeln('Hello ', X);
  if KeyPressed then Halt(1);
end.
