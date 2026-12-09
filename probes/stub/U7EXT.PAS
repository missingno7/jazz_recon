unit U7Ext;
{ HARNESS-ONLY stand-in for not yet reconstructed Jazz units: four DS words read by the macro loader and the
  routine at 6:3B3B (unit U6_3CD7). Never part of src/. }
{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
interface
var
  HdrC: Word;
  HdrB: Word;
  Gap1: array[1..580] of Byte;
  HdrD: Word;
  Gap2: array[1..44] of Byte;
  HdrA: Word;
procedure BlockOut(var F: File; var Buf; Count: Word);
implementation
procedure BlockOut(var F: File; var Buf; Count: Word);
begin
end;
end.
