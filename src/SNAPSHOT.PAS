unit Snapshot;
{ Screenshot: writes the VGA screen (unchained mode) as an IFF PBM file SCREEN-n.LBM, numbered upwards
  (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  { Multi-byte IFF fields are big-endian, stored as byte pairs. }
  Be16 = array[0..1] of Byte;
  Be32 = array[0..3] of Byte;
  IffPbmHeader = record
    FormId: array[0..3] of Char;
    FormSize: Be32;
    PbmId: array[0..3] of Char;
    BmhdId: array[0..3] of Char;
    BmhdSize: Be32;
    Width, Height: Be16;
    XOrigin, YOrigin: Be16;
    Planes, Masking, Compression, Pad: Byte;
    Transparent: Be16;
    XAspect, YAspect: Byte;
    PageWidth, PageHeight: Be16;
  end;

const
  { FORM/PBM header and BMHD chunk: 320x200, 8 planes, uncompressed; FORM size = whole file - 8 }
  LbmHeader: IffPbmHeader = (
    FormId: 'FORM'; FormSize: ($00, $00, $FD, $30); PbmId: 'PBM '; BmhdId: 'BMHD'; BmhdSize: ($00, $00, $00, $14);
    Width: ($01, $40); Height: ($00, $C8); XOrigin: ($00, $00); YOrigin: ($00, $00);
    Planes: 8; Masking: 0; Compression: 0; Pad: 0; Transparent: ($00, $00);
    XAspect: 1; YAspect: 1; PageWidth: ($01, $40); PageHeight: ($00, $C8));

procedure SaveScreenshot;

implementation

uses Globals;

{ Writes the current screen as the next file SCREEN-n.LBM in the current directory (ScreenName, digit 0..9 incremented
  after the name is taken; no existence check, so a second run in a directory overwrites SCREEN-1 and so on). The file is
  an uncompressed 320 x 200 IFF PBM: header (LbmHeader), the VGA palette read with INT 10h function 1017h (6-bit values
  shifted left by 2), and the pixels read through the VGA read-map register (GC index 4), one pixel at a time:
    - 167 rows of the visible page from VisPageOfs (84 bytes per row; the first pixel is ScrollX and 3, the sub-4-pixel
      pan of the scrolled playfield),
    - 34 rows of the status panel, which lives at video offset 0 (not panned),
    - one black row.
  That is 202 rows, two more than the 200 the header and the BODY size ($FA00) declare. }
procedure SaveScreenshot;
var
  A, I, J, K: Integer;
  Pl: Byte;
  F: file;
  Pal: Pointer;
  S: string;
  Buf: array[0..767] of Byte;

  { Pixel of the unchained screen: read-map select (GC register 4) = Plane, then the byte at A000:Ofs. }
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
  WriteBlock(F, LbmHeader, SizeOf(LbmHeader));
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
  A := VisPageOfs;
  for I := 0 to ViewRows - 1 do
  begin
    Pl := ScrollX and 3;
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
