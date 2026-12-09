program R;
uses Crt, Dos;
var S: string; F: file;
begin
  S := ParamStr(1);
  Writeln(S, MaxAvail);
  Assign(F, S); Reset(F,1); Close(F);
  if KeyPressed then Halt(1);
end.
