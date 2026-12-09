unit U4A;
{ Sprite scaling and sprite-to-code compilers (provisional names). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

procedure ScaleBitmap(SrcSeg, Pad: Word; Dest: Pointer; SrcW, SrcH: Byte; DstW, DstH: Word);

function CompileSpriteA(Frame: Word; Dest: Pointer): Word;
function CompileSpriteB(Frame: Word; Dest: Pointer): Word;
function CompileBitmap(Src: Pointer; W, H, Key: Byte; Skip, DstSeg: Word): Word;

implementation

uses U6_3CD7;

procedure ScaleBitmap(SrcSeg, Pad: Word; Dest: Pointer; SrcW, SrcH: Byte; DstW, DstH: Word);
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
    mov ax, SrcSeg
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


function CompileSpriteA(Frame: Word; Dest: Pointer): Word;
var
  Size: Word;
  Prev: Byte;
  H: Byte;
  W: Byte;
  Col: Byte;
  SkipW: Word;
  Area: Word;
  Pos: Word;
  FrameW: Word;
  Cur: Word;
  SrcSeg: Word;
  SrcOfs: Word;
  PosB: Word;
  L1: Word;
  L2: Word;
begin
  FrameW := W_9E54[Frame];
  SrcSeg := Seg(P_92E8[Frame]^);
  SrcOfs := Ofs(P_92E8[Frame]^);
  H := B_A1C4[Frame];
  W := B_A09E[Frame];
  SkipW := $54 - W;
  Area := Word(H) * W;
  asm
    xor ax, ax
    mov L1, ax
    mov L2, ax
    mov Pos, ax
    mov PosB, ax
    mov Size, ax
    inc ax
    mov Prev, al
    mov di, word ptr Dest
    mov Cur, di
    mov ax, word ptr Dest+2
    mov es, ax
    mov al, 0BEh
    stosb
    mov ax, FrameW
    stosw
    mov PosB, ax
    mov L2, ax
    mov Cur, di
    push ds
    mov ax, SrcSeg
    mov ds, ax
    cld
    mov Col, 1
  @L9D:
    xor ax, ax
    mov Pos, ax
    mov ax, FrameW
    mov PosB, ax
    mov cx, Area
    mov si, SrcOfs
    mov ah, Col
  @LB1:
    lodsb
    cmp al, ah
    je @LBB
    loop @LB1
    jmp @L1B7
  @LBB:
    mov di, Cur
    mov al, Col
    sub al, Prev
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
    mov al, Col
    mov Prev, al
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
    cmp al, Col
    je @L106
    jmp @L19A
  @L106:
    mov dx, Pos
    sub dx, L1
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
    cmp dl, Col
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
    mov dx, PosB
    sub dx, L2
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
    cmp dl, Col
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
    inc PosB
    inc Pos
    mov ax, Pos
    mov L1, ax
    mov ax, PosB
    mov L2, ax
    jmp @L1A0
  @L19A:
    inc PosB
  @L19D:
    inc Pos
  @L1A0:
    mov Cur, di
    dec cl
    je @L1AA
    jmp @LF6
  @L1AA:
    mov ax, SkipW
    add Pos, ax
    dec ch
    je @L1B7
    jmp @LF3
  @L1B7:
    inc Col
    cmp Col, 0Fh
    jg @L1C3
    jmp @L9D
  @L1C3:
    mov al, 0CBh
    stosb
    sub di, word ptr Dest
    mov Size, di
    pop ds
  end;
  CompileSpriteA := Size;
end;

function CompileSpriteB(Frame: Word; Dest: Pointer): Word;
var
  Size: Word;
  W: Byte;
  H: Byte;
  Phase: Byte;
  Last: Word;
  Stride: Word;
  Area: Word;
  Pos: Word;
  Cur: Word;
  SrcSeg: Word;
  SrcOfs: Word;
begin
  SrcSeg := Seg(P_92E8[Frame]^);
  SrcOfs := Ofs(P_92E8[Frame]^);
  W := B_A1C4[Frame];
  if W = 0 then Fatal(4, '');
  H := B_A09E[Frame];
  if H = 0 then Fatal(4, '');
  Stride := $54 - H;
  Area := Word(W) * H + 1;
  asm
    xor ax, ax
    mov Size, ax
    mov Phase, al
    mov di, word ptr Dest
    mov Cur, di
    mov ax, word ptr Dest+2
    mov es, ax
    push ds
    mov ax, SrcSeg
    mov ds, ax
    cld
  @L95:
    mov Pos, 0
    mov Last, 80h
    mov si, SrcOfs
    mov ch, W
  @LA5:
    mov cl, H
  @LA8:
    lodsb
    cmp al, 0FEh
    je @LFA
    mov dx, Pos
    sub dx, Last
    cmp dx, 7Fh
    jle @LCD
    mov bx, ax
    add dx, 80h
    mov ax, 0C681h
    stosw
    mov ax, dx
    stosw
    add Last, dx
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
    inc Pos
  @LFA:
    inc Pos
    dec cl
    jne @LA8
    mov ax, Stride
    add Pos, ax
    dec ch
    jne @LA5
    cmp Phase, 3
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
    inc Phase
    cmp Phase, 3
    jg @L135
    jmp @L95
  @L135:
    mov al, 0CBh
    stosb
    sub di, word ptr Dest
    mov Size, di
    pop ds
  end;
  CompileSpriteB := Size;
end;

function CompileBitmap(Src: Pointer; W, H, Key: Byte; Skip, DstSeg: Word): Word; assembler;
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
