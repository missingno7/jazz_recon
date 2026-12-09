unit U6_3CD7;
{ HARNESS-ONLY stand-in for the not yet reconstructed Jazz unit U6_3CD7 (DS vars 78D4-F46D): the four words
  saved in MACRO.n files and the routine at 6:3B3B. Names are the kb/ PROV names. Never part of src/. }
{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
interface
var
  W_E1D4: Word;
  W_E1D6: Word;
  Gap1: array[1..580] of Byte;
  W_E41C: Word;
  Gap2: array[1..44] of Byte;
  W_E44A: Word;
procedure WriteBlock(var F: File; var Buf; Count: Word);
implementation
procedure WriteBlock(var F: File; var Buf; Count: Word);
begin
end;
end.
