unit SprComp;
{ Bitmap scaler and the three compilers that turn a sprite or glyph bitmap into a 286 routine drawing it into planar
  video memory (provisional names). The routines end in RETF; callers set the sequencer map-mask register
  (DX = 3C5h) and DI/SI, see DrawEntry. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

procedure ScaleBitmap(var Src, Dest; SrcW, SrcH: Byte; DstW, DstH: Word);

function CompileLatchSprite(Frame, DestSeg, DestOfs: Word): Word;
function CompileStoreSprite(Frame, DestSeg, DestOfs: Word): Word;
function CompileBitmap(var Src; W, H, Key: Byte; Skip, DstSeg: Word): Word;

implementation

uses Globals;

{ Nearest-neighbour scaling of an 8-bit bitmap: the SrcW x SrcH pixels at Src (rows of 320 bytes, as read from the
  sprite files) become DstW x DstH pixels at Dest, whose rows are padded with zeros to 128 bytes. StepX and StepY are
  the source advance per destination pixel, 16.16 fixed point. }
procedure ScaleBitmap(var Src, Dest; SrcW, SrcH: Byte; DstW, DstH: Word);
var
  Unused: Integer; { keeps frame size }
  Fill: Integer;
  StepX: Longint;
  StepY: Longint;
  Acc: Longint;
begin
  StepX := Longint(SrcW) * 65536 div DstW;
  StepY := Longint(SrcH) * 65536 div DstH;
  Fill := $80 - DstW;
  Acc := 0;
  asm
    push ds
    les di, Dest
    mov ax, word ptr Src+2
    mov ds, ax
    dec word ptr StepX+2
  @Row:
    mov ax, word ptr Acc+2
    mov si, ax
    shl ax, 8
    shl si, 6
    add si, ax
    mov cx, DstW
    xor bx, bx
    mov dx, word ptr StepX
    mov ax, word ptr StepX+2
  @Col:
    movsb
    add bx, dx
    adc si, ax
    loop @Col
    mov cx, Fill
    xor ax, ax
    rep stosb
    mov dx, word ptr StepY
    mov bx, word ptr StepY+2
    add word ptr Acc, dx
    adc word ptr Acc+2, bx
    dec DstH
    jne @Row
    pop ds
  end;
end;


{ Compiles sprite Frame whose pixel planes live in video memory (FrameInfo[Frame] >= $BB08 is the address) into code
  at DestSeg:DestOfs; returns its size. FrameData is a mask bitmap (one byte per 4-pixel group, 0 = transparent, 1..15
  = the planes to copy). The code loads SI with the video address and, for every mask value in turn, sets the map
  mask and performs one MOVSB per group with that mask (the latches carry the four planes, so the graphics controller
  must be in the latch-copy write mode that SetLatchCopyMode programs), stepping SI and DI by the cheapest ADD or INC.
  Entry: ES = DS = A000h, DX = 3C5h, AX = 1, CX = 53h (row pitch 84 - 1), DI = destination. The sprite is W columns
  wide and H rows high. }
function CompileLatchSprite(Frame, DestSeg, DestOfs: Word): Word;
var
  Size: Word;
  PrevMask: Byte;
  H: Byte;
  W: Byte;
  Mask: Byte;
  RowSkip: Word;
  Area: Word;
  DstPos: Word;
  VramOfs: Word;
  OutPos: Word;
  SrcSeg: Word;
  SrcOfs: Word;
  SrcPos: Word;
  LastDst: Word;
  LastSrc: Word;
begin
  VramOfs := FrameInfo[Frame];
  SrcSeg := Seg(FrameData[Frame]^);
  SrcOfs := Ofs(FrameData[Frame]^);
  H := FrameHeight[Frame];
  W := FrameWidth[Frame];
  RowSkip := $54 - W;
  Area := Word(H) * W;
  asm
    xor ax, ax
    mov LastDst, ax
    mov LastSrc, ax
    mov DstPos, ax
    mov SrcPos, ax
    mov Size, ax
    inc ax
    mov PrevMask, al
    mov di, DestOfs
    mov OutPos, di
    mov ax, DestSeg
    mov es, ax
    mov al, 0BEh
    stosb
    mov ax, VramOfs
    stosw
    mov SrcPos, ax
    mov LastSrc, ax
    mov OutPos, di
    push ds
    mov ax, SrcSeg
    mov ds, ax
    cld
    mov Mask, 1
  @L9D:
    xor ax, ax
    mov DstPos, ax
    mov ax, VramOfs
    mov SrcPos, ax
    mov cx, Area
    mov si, SrcOfs
    mov ah, Mask
  @LB1:
    lodsb
    cmp al, ah
    je @LBB
    loop @LB1
    jmp @L1B7
  @LBB:
    mov di, OutPos
    mov al, Mask
    sub al, PrevMask
    je @LE4
    cmp al, 1
    jne @LCF
    mov al, 40h
    stosb
    jmp @LE4
  @LCF:
    cmp al, 2
    jne @LD9
    mov al, 40h
    stosb
    stosb
    jmp @LE4
  @LD9:
    mov ah, al
    mov al, 5
    stosb
    mov al, ah
    stosb
    xor al, al
    stosb
  @LE4:
    mov al, Mask
    mov PrevMask, al
    mov si, SrcOfs
    mov ch, H
    mov al, 0EEh
    stosb
  @LF3:
    mov cl, W
  @LF6:
    lodsb
    and al, al
    jne @LFE
    jmp @L19D
  @LFE:
    cmp al, Mask
    je @L106
    jmp @L19A
  @L106:
    mov dx, DstPos
    sub dx, LastDst
    and dx, dx
    je @L14A
    cmp dx, 53h
    jne @L11B
    mov ax, 0F903h
    stosw
    jmp @L14A
  @L11B:
    cmp dx, 1
    jne @L125
    mov al, 47h
    stosb
    jmp @L14A
  @L125:
    cmp dx, 7Fh
    jg @L143
    cmp dx, -80h
    jl @L143
    cmp dl, Mask
    je @L13D
    mov ax, 0C783h
    stosw
    mov al, dl
    stosb
    jmp @L14A
  @L13D:
    mov ax, 0F803h
    stosw
    jmp @L14A
  @L143:
    mov ax, 0C781h
    stosw
    mov ax, dx
    stosw
  @L14A:
    mov dx, SrcPos
    sub dx, LastSrc
    and dx, dx
    je @L183
    cmp dx, 1
    jne @L15E
    mov al, 46h
    stosb
    jmp @L183
  @L15E:
    cmp dx, 7Fh
    jg @L17C
    cmp dx, -80h
    jl @L17C
    cmp dl, Mask
    je @L176
    mov ax, 0C683h
    stosw
    mov al, dl
    stosb
    jmp @L183
  @L176:
    mov ax, 0F003h
    stosw
    jmp @L183
  @L17C:
    mov ax, 0C681h
    stosw
    mov ax, dx
    stosw
  @L183:
    mov al, 0A4h
    stosb
    inc SrcPos
    inc DstPos
    mov ax, DstPos
    mov LastDst, ax
    mov ax, SrcPos
    mov LastSrc, ax
    jmp @L1A0
  @L19A:
    inc SrcPos
  @L19D:
    inc DstPos
  @L1A0:
    mov OutPos, di
    dec cl
    je @L1AA
    jmp @LF6
  @L1AA:
    mov ax, RowSkip
    add DstPos, ax
    dec ch
    je @L1B7
    jmp @LF3
  @L1B7:
    inc Mask
    cmp Mask, 0Fh
    jg @L1C3
    jmp @L9D
  @L1C3:
    mov al, 0CBh
    stosb
    sub di, DestOfs
    mov Size, di
    pop ds
  end;
  CompileLatchSprite := Size;
end;

{ Compiles sprite or font glyph Frame (FrameInfo 1 or 3: four lane copies of Rows x Cols pixels, 0FEh = transparent,
  one lane per VGA plane, each lane Area bytes) into code at DestSeg:DestOfs; returns its size. The code expects
  AL = map-mask value, DX = 3C5h and DI = SI = destination + 80h; per lane it stores the opaque pixels as immediate
  bytes or words (MOV [SI+disp], imm), adding to SI when the displacement leaves -128..127, then rotates the mask
  to the next plane and carries into DI (the high nibble of AL makes ROL set the carry after plane 3). A zero
  width or height is the fatal error 4. The names Rows and Cols hold FrameHeight and FrameWidth. }
function CompileStoreSprite(Frame, DestSeg, DestOfs: Word): Word;
var
  Size: Word;
  Rows: Byte;
  Cols: Byte;
  Lane: Byte;
  LastDst: Word;
  Stride: Word;
  Area: Word;
  DstPos: Word;
  OutPos: Word;
  SrcSeg: Word;
  SrcOfs: Word;
begin
  SrcSeg := Seg(FrameData[Frame]^);
  SrcOfs := Ofs(FrameData[Frame]^);
  Rows := FrameHeight[Frame];
  if Rows = 0 then Fatal(4, '');
  Cols := FrameWidth[Frame];
  if Cols = 0 then Fatal(4, '');
  Stride := $54 - Cols;
  Area := Word(Rows) * Cols + 1;
  asm
    xor ax, ax
    mov Size, ax
    mov Lane, al
    mov di, DestOfs
    mov OutPos, di
    mov ax, DestSeg
    mov es, ax
    push ds
    mov ax, SrcSeg
    mov ds, ax
    cld
  @L95:
    mov DstPos, 0
    mov LastDst, 80h
    mov si, SrcOfs
    mov ch, Rows
  @LA5:
    mov cl, Cols
  @LA8:
    lodsb
    cmp al, 0FEh
    je @LFA
    mov dx, DstPos
    sub dx, LastDst
    cmp dx, 7Fh
    jle @LCD
    mov bx, ax
    add dx, 80h
    mov ax, 0C681h
    stosw
    mov ax, dx
    stosw
    add LastDst, dx
    mov dx, 0FF80h
    mov ax, bx
  @LCD:
    cmp cl, 1
    je @LD9
    mov bl, byte ptr [si]
    cmp bl, 0FEh
    jne @LE6
  @LD9:
    mov bl, al
    mov ax, 44C6h
    stosw
    mov al, dl
    mov ah, bl
    stosw
    jmp @LFA
  @LE6:
    mov bh, al
    mov ax, 44C7h
    stosw
    mov al, dl
    stosb
    mov ah, bh
    lodsb
    xchg ah, al
    stosw
    dec cl
    inc DstPos
  @LFA:
    inc DstPos
    dec cl
    jne @LA8
    mov ax, Stride
    add DstPos, ax
    dec ch
    jne @LA5
    cmp Lane, 3
    je @L123
    mov ax, 0C0D0h
    stosw
    mov ax, 0D783h
    stosw
    xor ax, ax
    stosb
    mov ax, 0F78Bh
    stosw
    mov al, 0EEh
    stosb
  @L123:
    mov ax, Area
    add SrcOfs, ax
    inc Lane
    cmp Lane, 3
    jg @L135
    jmp @L95
  @L135:
    mov al, 0CBh
    stosb
    sub di, DestOfs
    mov Size, di
    pop ds
  end;
  CompileStoreSprite := Size;
end;

{ Compiles the W x H bitmap Src (pixels equal to Key are transparent) into code at DstSeg:0 like CompileStoreSprite, but
  from one chunky bitmap: lane k takes the pixels k, k+4, ...; a pixel is stored at [SI + Pos + Idx - Skip], Pos
  advancing by the 84-byte screen row, and two neighbouring opaque pixels of a lane become one word store. Planes
  without pixels are skipped by ROL/ADC/OUT only. Returns the code size. Used for the font glyphs and the
  scaled bonus-level bitmaps. }
function CompileBitmap(var Src; W, H, Key: Byte; Skip, DstSeg: Word): Word; assembler;
var
  Width: Integer;
  Col: Integer;
  Row: Integer;
  Idx: Integer;
  Pos: Integer;
  Lane: Integer;
  LaneDone: Integer;
  Total: Integer;
asm
  push ds
  xor ax, ax
  mov Col, ax
  mov Row, ax
  mov Idx, ax
  mov Pos, ax
  mov Lane, ax
  mov LaneDone, ax
  lds si, Src
  mov ax, DstSeg
  mov es, ax
  xor di, di
  mov al, W
  xor ah, ah
  mov Width, ax
  mov bl, al
  mov al, H
  xor ah, ah
  mul bl
  mov Total, ax
@Top:
  mov bx, Col
  add bx, Row
  mov al, byte ptr [bx+si]
  cmp al, Key
  jne @Diff
  jmp @Next
@Diff:
  mov dx, LaneDone
  cmp dx, Lane
  je @SkipLane
@LL:
  mov word ptr es:[di], 0C0D0h
  add di, 2
  mov word ptr es:[di], 0D683h
  add di, 2
  mov byte ptr es:[di], 0
  inc di
  inc dx
  cmp dx, Lane
  jl @LL
  mov byte ptr es:[di], 0EEh
  inc di
  mov LaneDone, dx
@SkipLane:
  mov dx, Pos
  add dx, Idx
  sub dx, Skip
  add Col, 4
  mov cx, Col
  cmp cx, Width
  jge @L92
  inc Idx
  mov ah, byte ptr [bx+si+4]
  cmp ah, Key
  jne @LBE
@L92:
  cmp dx, 7Fh
  jg @LAA
  cmp dx, -80h
  jl @LAA
  mov word ptr es:[di], 44C6h
  add di, 2
  mov byte ptr es:[di], dl
  inc di
  jmp @LB8
@LAA:
  mov word ptr es:[di], 84C6h
  add di, 2
  mov word ptr es:[di], dx
  add di, 2
@LB8:
  mov byte ptr es:[di], al
  inc di
  jmp @Next
@LBE:
  cmp dx, 7Fh
  jg @LD6
  cmp dx, -80h
  jl @LD6
  mov word ptr es:[di], 44C7h
  add di, 2
  mov byte ptr es:[di], dl
  inc di
  jmp @LE4
@LD6:
  mov word ptr es:[di], 84C7h
  add di, 2
  mov word ptr es:[di], dx
  add di, 2
@LE4:
  mov word ptr es:[di], ax
  add di, 2
@Next:
  inc Idx
  mov ax, Col
  add ax, 4
  cmp ax, Width
  jl @L131
  mov dx, Pos
  add dx, 54h
  mov cx, Row
  add cx, Width
  cmp cx, Total
  jl @L123
  inc Lane
  mov cx, Lane
  cmp cx, 4
  je @End
  cmp Width, 4
  jg @L11F
  cmp cx, Width
  jge @End
@L11F:
  xor cx, cx
  mov dx, cx
@L123:
  mov Pos, dx
  mov Row, cx
  mov Idx, 0
  mov ax, Lane
@L131:
  mov Col, ax
  jmp @Top
@End:
  mov byte ptr es:[di], 0CBh
  inc di
  mov ax, di
  pop ds
end;

end.
