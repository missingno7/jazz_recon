unit U6A;
{ File RLE chunk reader and the chunky-to-planar rectangle blit (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure SkipRleChunk(var F: File; Size: Word);
procedure ReadRleChunk(var F: File; var Dest; Size: Word);
function BlitToPlanes(SrcSeg, X1, Y1, X2, Y2, DstOfs: Word): Integer;

const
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

uses U6_3CD7, U6_2CB1;

{ Reads a word length from F and seeks over that many bytes; Size (the chunk size callers expect) is not used. }
procedure SkipRleChunk(var F: File; Size: Word);
var
  W: Word;
begin
  ReadBlock(F, W, 2);
  SeekPos(F, W + FilePos(F));
end;

{ Reads a word length and the chunk from F into the buffer at ScratchSeg:0, then expands it into Dest: a count byte
  1..127 copies that many literal bytes, 128..255 repeats the next byte (count-128) times, 0 ends (one more byte
  is copied). Size is not used. }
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

{ Copies a chunky (320-byte-pitch) rectangle from SrcSeg to video memory, one plane at a time (every fourth
  source byte per plane). Returns the plane width in bytes. The unused locals keep the original frame layout. }
function BlitToPlanes(SrcSeg, X1, Y1, X2, Y2, DstOfs: Word): Integer;
var
  Plane: Integer;
  J: Integer;
  Dst: Word;
  Src: Word;
  U: Integer;
  W4: Integer;
  SrcOfs: Word;

  procedure Step;
  var
    K, I: Integer;
  begin
    SelectPlane(Plane);
    Src := SrcOfs;
    Dst := DstOfs;
    for K := 0 to Y2 do
    begin
      for I := 0 to W4 - 1 do
        Mem[SegA000:Dst + I] := Mem[SrcSeg:Src + I * 4];
      Inc(Dst, W4);
      Inc(Src, 320);
    end;
    Inc(SrcOfs);
    Inc(Plane);
  end;

begin
  SelectAllPlanes;
  Plane := 0;
  SrcOfs := RowOfs[Y1] + X1;
  X2 := X2 - X1;
  W4 := X2 shr 2;
  Y2 := Y2 - Y1;
  for J := 0 to 3 do
    Step;
  BlitToPlanes := W4;
end;

end.
