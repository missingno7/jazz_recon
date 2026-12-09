unit U6A;
{ Reader of the RLE chunks of the game's data files, and the chunky-to-planar rectangle copy to video memory
  (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure SkipRleChunk(var F: File; Size: Word);
procedure ReadRleChunk(var F: File; var Dest; Size: Word);
function BlitToPlanes(SrcSeg, X1, Y1, X2, Y2, DstOfs: Word): Integer;

const
  { Offset of each row of a 320 x 200 chunky bitmap (row * 320). }
  RowOfs: array[0..199] of Word = (
    0, 320, 640, 960, 1280, 1600, 1920, 2240, 2560, 2880,
    3200, 3520, 3840, 4160, 4480, 4800, 5120, 5440, 5760, 6080,
    6400, 6720, 7040, 7360, 7680, 8000, 8320, 8640, 8960, 9280,
    9600, 9920, 10240, 10560, 10880, 11200, 11520, 11840, 12160, 12480,
    12800, 13120, 13440, 13760, 14080, 14400, 14720, 15040, 15360, 15680,
    16000, 16320, 16640, 16960, 17280, 17600, 17920, 18240, 18560, 18880,
    19200, 19520, 19840, 20160, 20480, 20800, 21120, 21440, 21760, 22080,
    22400, 22720, 23040, 23360, 23680, 24000, 24320, 24640, 24960, 25280,
    25600, 25920, 26240, 26560, 26880, 27200, 27520, 27840, 28160, 28480,
    28800, 29120, 29440, 29760, 30080, 30400, 30720, 31040, 31360, 31680,
    32000, 32320, 32640, 32960, 33280, 33600, 33920, 34240, 34560, 34880,
    35200, 35520, 35840, 36160, 36480, 36800, 37120, 37440, 37760, 38080,
    38400, 38720, 39040, 39360, 39680, 40000, 40320, 40640, 40960, 41280,
    41600, 41920, 42240, 42560, 42880, 43200, 43520, 43840, 44160, 44480,
    44800, 45120, 45440, 45760, 46080, 46400, 46720, 47040, 47360, 47680,
    48000, 48320, 48640, 48960, 49280, 49600, 49920, 50240, 50560, 50880,
    51200, 51520, 51840, 52160, 52480, 52800, 53120, 53440, 53760, 54080,
    54400, 54720, 55040, 55360, 55680, 56000, 56320, 56640, 56960, 57280,
    57600, 57920, 58240, 58560, 58880, 59200, 59520, 59840, 60160, 60480,
    60800, 61120, 61440, 61760, 62080, 62400, 62720, 63040, 63360, 63680);


implementation

uses Globals, Vga;

{ Skips one RLE chunk: reads its word length (the stored, compressed size) and seeks over that many bytes. Size (the
  decoded size callers expect) is not used. }
procedure SkipRleChunk(var F: File; Size: Word);
var
  W: Word;
begin
  ReadBlock(F, W, 2);
  SeekPos(F, W + FilePos(F));
end;

{ Reads one RLE chunk of F: a word with the stored size, then the data, which is read into the buffer at ScratchSeg:0
  and expanded into Dest. A count byte 1..127 copies that many literal bytes, 128..255 repeats the following byte
  (count - 128) times, and 0 ends the chunk after copying one more literal byte (so a chunk always ends with 00 and a
  last data byte). The count 128 also ends it: it skips its repeat byte and then copies one literal, a case no shipped
  chunk uses. Size (the decoded size callers expect) is not used: the stream alone decides how much is written, so
  Dest must be large enough; the stored size is at most one segment. In the shipped files the decoded length equals
  Size, except the CDBONUS1.000 background chunk (Size $4100, decodes to $6800) and the two bonus maps ($FFFF given,
  $FFFF decoded: the map is 65535 bytes, not 65536). }
procedure ReadRleChunk(var F: File; var Dest; Size: Word);
var
  W: Word;
begin
  ReadBlock(F, W, 2);
  ReadBlock(F, Mem[ScratchSeg:0], W);
  asm
    push ds
    les di, Dest
    mov ds, ScratchSeg
    mov si, 0
  @next:
    xor ah, ah
    lodsb
    and al, al
    je @last
    jns @copy
    sub ax, $80
    mov cx, ax
    lodsb
    jcxz @last
    rep stosb
    jmp @next
  @copy:
    mov cx, ax
    jcxz @last
    rep movsb
    jmp @next
  @last:
    movsb
    pop ds
  end;
end;

{ Copies the pixels X1..X2-1 of the rows Y1..Y2 (inclusive) of a chunky 8-bit bitmap with 320-byte rows at SrcSeg to
  planar video memory at A000:DstOfs. Plane p receives the source pixels X1+p, X1+p+4, ...; the rows of one plane
  are packed with a pitch equal to the plane width (X2 - X1) div 4, which is also the result. The unused local U
  keeps the frame layout. }
function BlitToPlanes(SrcSeg, X1, Y1, X2, Y2, DstOfs: Word): Integer;
var
  Plane: Integer;
  J: Integer;
  DstPtr: Word;
  SrcPtr: Word;
  U: Integer;
  PlaneWidth: Integer;
  PlaneSrc: Word;

  procedure CopyPlane;
  var
    Row, Col: Integer;
  begin
    SelectPlane(Plane);
    SrcPtr := PlaneSrc;
    DstPtr := DstOfs;
    for Row := 0 to Y2 do
    begin
      for Col := 0 to PlaneWidth - 1 do
        Mem[SegA000:DstPtr + Col] := Mem[SrcSeg:SrcPtr + Col * 4];
      Inc(DstPtr, PlaneWidth);
      Inc(SrcPtr, 320);
    end;
    Inc(PlaneSrc);
    Inc(Plane);
  end;

begin
  SelectAllPlanes;
  Plane := 0;
  PlaneSrc := RowOfs[Y1] + X1;
  X2 := X2 - X1;
  PlaneWidth := X2 shr 2;
  Y2 := Y2 - Y1;
  for J := 0 to 3 do
    CopyPlane;
  BlitToPlanes := PlaneWidth;
end;

end.
