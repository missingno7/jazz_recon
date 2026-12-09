unit FP;
{$G+,S-,R-,Q-,I-}
interface
var B: Byte;
procedure P1;
procedure P2;
procedure P3;
implementation
procedure P1;
begin
  Port[$3C8] := 0;
  B := 1;
end;
procedure P2;
begin
  asm
    mov ax, 13h
    int 10h
  end;
  B := 2;
end;
procedure P3; assembler;
asm
  mov B, 3
end;
end.
