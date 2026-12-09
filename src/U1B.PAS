unit U1B;
{ Screenshot: writes the VGA screen (unchained mode) as an IFF PBM file SCREEN-n.LBM, numbered upwards
  (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  { IFF FORM/PBM header and BMHD chunk: 320x200, 8 planes }
  LbmHeader: array[0..39] of Byte = (
    $46, $4F, $52, $4D, $00, $00, $FD, $30, $50, $42, $4D, $20, $42, $4D, $48, $44, $00, $00, $00, $14,
    $01, $40, $00, $C8, $00, $00, $00, $00, $08, $00, $00, $00, $00, $00, $01, $01, $01, $40, $00, $C8);

procedure SaveScreenshot;

implementation

uses U6_3CD7;

procedure SaveScreenshot;
var
  A, I, J, K: Integer;
  Pl: Byte;
  F: file;
  Pal: Pointer;
  S: string;
  Buf: array[0..767] of Byte;

  function GetPix(Ofs: Word; Plane: Byte): Byte; assembler;
  asm
      mov ax, SegA000
      mov es, ax
      mov di, Ofs
      mov ah, Plane
      mov al, 4
      mov dx, 3CEh
      out dx, ax
      mov al, es:[di]
  end;

begin
  Assign(F, ScreenName);
  ScreenName[8] := Chr(Ord(ScreenName[8]) + 1);
  Rewrite(F, 1);
  WriteBlock(F, LbmHeader, 40);
  S := 'CMAP'#0#0#3#0;
  WriteBlock(F, S[1], 8);
  Pal := @Buf;
  asm
    les dx, Pal
    mov al, 17h
    mov ah, 10h
    xor bx, bx
    mov cx, 100h
    int 10h
  end;
  for I := 0 to $2FF do Buf[I] := Buf[I] shl 2;
  WriteBlock(F, Buf, $300);
  S := 'BODY'#0#0#$FA#0;
  WriteBlock(F, S[1], 8);
  A := W_8E52;
  for I := 0 to 166 do
  begin
    Pl := W_C544 and 3;
    K := 0;
    for J := 0 to 319 do
    begin
      Buf[J] := GetPix(A + K, Pl);
      Inc(Pl);
      if Pl > 3 then
      begin
        Inc(K);
        Pl := 0;
      end;
    end;
    WriteBlock(F, Buf, 320);
    Inc(A, $54);
  end;
  A := 0;
  for I := 0 to 33 do
  begin
    for J := 0 to 319 do
      Buf[J] := GetPix(J shr 2 + A, J and 3);
    WriteBlock(F, Buf, 320);
    Inc(A, $54);
  end;
  FillChar(Buf, 320, 0);
  WriteBlock(F, Buf, 320);
  Close(F);
end;

end.
