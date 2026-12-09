unit U6_2CB1;
{ Mode X / VGA helpers: file RLE chunk reader, planar blits, palette fades, CRTC and sequencer register helpers.
  (Provisional unit name; contains the former U6A cut 2222-23DA, see docs.) }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  PaletteType = array[0..255] of array[0..2] of Byte;

procedure SkipRleChunk(var F: File; Size: Word);
procedure ReadRleChunk(var F: File; var Dest; Size: Word);
function BlitToPlanes(SrcSeg, X1, Y1, X2, Y2, DstOfs: Word): Integer;
procedure WaitRetrace;
procedure RetraceBlip;
procedure Dissolve(Src: Word; Delay: Integer);
procedure CircleWipe(Seg: Word);
procedure ScrollClear;
procedure SelectAllPlanes;
procedure SetWriteMode0;
procedure SetWriteMode1;
procedure MoveBytes(var Src, Dest; Count: Word);
procedure FillBytes(var Dest; Count: Word; Value: Word);
procedure SetBorderColor(Color: Byte);
procedure SetGcRotate(Value: Byte);
procedure SelectPlane(Plane: Byte);
procedure CopyPlanes(DataSeg, SrcOfs, DstOfs, Count: Word);
procedure Palette(var P: PaletteType);
procedure SetPage(N: Byte);
procedure SetStartAddr(Ofs: Word);
procedure SetStartAddrSync(Ofs: Word);
procedure FadeOut(Steps: Word);
procedure FadeIn(var Target; Steps: Word);
procedure FadeToPalette(var Target; Speed: Word);
procedure StartFade(PFrom, PTo: Pointer; Steps: Integer);
procedure StepFadeSync;
procedure StepFade;
procedure SetPaletteBios(var P: PaletteType);
procedure MapPalette(var Src: PaletteType; var Dest; Scale: Word);
procedure RemapRect(DataSeg, X1, Y1, X2, Y2: Word; var Table);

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

var
  B_427A, B_427B: Byte;
  Gap1: array[1..384] of Byte;
  Pal43FC: array[0..111] of array[0..2] of Byte;
  Gap1b: array[1..816] of Byte;
  Pal487C: array[0..767] of array[0..2] of Byte;
  Pal517C: PaletteType;
  Pal547C: PaletteType;
  Gap1c: array[1..846] of Byte;
  segscr: array[0..20] of Word;
  sseg: Word;
  Page: Byte;
  Gap2: array[1..512] of Byte;
  PalA: PaletteType;
  PalB: PaletteType;
  PalPtr: Pointer;
  FadeFrom, FadeTo: Pointer;
  Ptr6304: Pointer;
  Buf6308: array[0..1535] of Byte;
  FadeOn: Boolean;
  W_690A: Word;
  W_690C: Word;
  FadeStep: Integer;
  FadeSteps: Word;

implementation

uses Crt, MASI, U6B, U6_3CD7;

{ Reads a word length from F and seeks over that many bytes; Size (the chunk size callers expect) is not used. }
procedure SkipRleChunk(var F: File; Size: Word);
var
  W: Word;
begin
  ReadBlock(F, W, 2);
  SeekPos(F, W + FilePos(F));
end;

{ Reads a word length and the chunk from F into the buffer at W_78D4:0, then expands it into Dest: a count byte
  1..127 copies that many literal bytes, 128..255 repeats the next byte (count-128) times, 0 ends (one more byte
  is copied). Size is not used. }
procedure ReadRleChunk(var F: File; var Dest; Size: Word);
var
  W: Word;
begin
  ReadBlock(F, W, 2);
  ReadBlock(F, Mem[W_78D4:0], W);
  asm
    push ds
    les di, Dest
    mov ds, W_78D4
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

{ Waits for the start of the next vertical retrace. }
procedure WaitRetrace; assembler;
asm
  mov dx, $3DA
@1:
  in al, dx
  test al, 8
  jne @1
@2:
  in al, dx
  test al, 8
  je @2
end;

{ Short speaker blip timed by one retrace, when sound is enabled. }
procedure RetraceBlip;
begin
  if B_0A52 then
    if W_789A > 0 then
    begin
      Sound(100);
      WaitRetrace;
      NoSound;
    end;
end;

{ Copies Src pixels to the screen in pseudo-random order (multiplicative generator), waiting one retrace
  every Delay steps. }
procedure Dissolve(Src: Word; Delay: Integer); assembler;
asm
  push ds
  mov ax, SegA000
  mov es, ax
  mov ax, Src
  mov ds, ax
  xor cx, cx
  cld
  mov bl, 0
@outer:
  mov bh, 0
@inner:
  add ax, $2B0F
  mov dx, $35C5
  mul dx
  mov si, ax
  cmp si, $FA00
  jae @skip
  mov dl, [si]
  mov es:[si], dl
@skip:
  dec bh
  jne @inner
  inc cx
  cmp cx, Delay
  jle @next
  xor cx, cx
  push ax
  mov dx, $3DA
@w1:
  in al, dx
  test al, 8
  je @w1
@w2:
  in al, dx
  test al, 8
  jne @w2
  pop ax
@next:
  dec bl
  jne @outer
  pop ds
end;

{ Midpoint circle: copies the pixels of the circle outline from segment Seg to the screen. }
procedure Circle(Seg, CX, CY, R: Integer);
var
  X, Y, D, T, E: Integer;

  procedure Plot(S: Word; PX, PY: Integer); assembler;
  asm
    push ds
    mov ax, SegA000
    mov es, ax
    mov ax, S
    mov ds, ax
    mov ax, PY
    cmp ax, 0
    js @out
    cmp ax, 200
    jge @out
    mov bx, PX
    cmp bx, 0
    js @out
    cmp bx, 320
    jge @out
    mov di, ax
    shl ax, 8
    shl di, 6
    add di, ax
    add di, bx
    mov ax, [di]
    mov es:[di], ax
  @out:
    pop ds
  end;

begin
  X := R;
  Y := 0;
  D := -2 - 2 * X;
  T := 1;
  E := 0;
  while -D >= T do
  begin
    Plot(Seg, CX + Y, CY + X);
    Plot(Seg, CX - Y, CY + X);
    Plot(Seg, CX - Y, CY - X);
    Plot(Seg, CX + Y, CY - X);
    Plot(Seg, CX + X, CY - Y);
    Plot(Seg, CX - X, CY - Y);
    Plot(Seg, CX + X, CY + Y);
    Plot(Seg, CX - X, CY + Y);
    Inc(Y);
    Inc(E, T);
    if E > R then
    begin
      Inc(E, D);
      Inc(D, 2);
      Dec(X);
    end;
    Inc(T, 2);
  end;
end;

{ Screen wipe: grows a circle outline over the screen, three radii per retrace. }
procedure CircleWipe(Seg: Word);
var
  I: Integer;
begin
  I := 0;
  while I < 220 do
  begin
    Circle(Seg, 160, 100, I);
    Inc(I);
    Circle(Seg, 160, 100, I);
    Inc(I);
    Circle(Seg, 160, 100, I);
    Inc(I);
    asm
      mov dx, $3DA
    @1:
      in al, dx
      test al, 8
      jne @1
    @2:
      in al, dx
      test al, 8
      je @2
    end;
  end;
end;

{ Clears the rows of the page while scrolling the CRTC start address, one retrace per row. }
procedure ScrollClear; assembler;
asm
  mov ax, SegA000
  mov es, ax
  xor di, di
  mov cx, $50
@row:
  mov di, $50
  sub di, cx
  shl di, 2
  mov bx, $32
  db $66
  xor ax, ax
@clr:
  db $66
  mov es:[di], ax
  db $66
  mov es:[di + $140], ax
  db $66
  mov es:[di + $280], ax
  db $66
  mov es:[di + $3C0], ax
  add di, $500
  dec bx
  jne @clr
  mov dx, $3DA
@w0:
  in al, dx
  test al, 8
  jne @w0
  mov dx, $3D4
  mov bx, $51
  sub bx, cx
  mov ah, bh
  mov al, $0C
  out dx, ax
  mov ah, bl
  mov al, $0D
  out dx, ax
  mov dx, $3DA
@w1:
  in al, dx
  test al, 8
  je @w1
  loop @row
  mov dx, $3DA
@w2:
  in al, dx
  test al, 8
  jne @w2
  mov dx, $3D4
  xor ax, ax
  mov al, $0C
  out dx, ax
  mov al, $0D
  out dx, ax
  mov dx, $3DA
@w3:
  in al, dx
  test al, 8
  je @w3
end;

{ Sequencer map mask: all four planes. }
procedure SelectAllPlanes; assembler;
asm
  mov dx, $3C4
  mov ax, $0F02
  out dx, ax
end;

{ Graphics controller mode register 5 := 59h. }
procedure SetWriteMode0; assembler;
asm
  mov dx, $3CE
  mov ax, $5905
  out dx, ax
end;

{ Graphics controller mode register 5 := 40h. }
procedure SetWriteMode1; assembler;
asm
  mov dx, $3CE
  mov ax, $4005
  out dx, ax
end;

{ Block copy (word moves then the odd byte). }
procedure MoveBytes(var Src, Dest; Count: Word); assembler;
asm
  mov dx, ds
  lds si, Src
  les di, Dest
  mov cx, Count
  shr cx, 1
  rep movsw
  adc cx, cx
  rep movsb
  mov ds, dx
end;

{ Block fill with the low byte of Value. }
procedure FillBytes(var Dest; Count: Word; Value: Word); assembler;
asm
  les di, Dest
  mov ax, Value
  mov ah, al
  mov cx, Count
  shr cx, 1
  rep stosw
  adc cx, cx
  rep stosb
end;

{ Attribute controller register 31h (overscan colour). }
procedure SetBorderColor(Color: Byte); assembler;
asm
  mov dx, $3DA
  in al, dx
  mov dx, $3C0
  mov al, $31
  out dx, al
  mov al, Color
  out dx, al
end;

{ Graphics controller register 3 (data rotate / function select). }
procedure SetGcRotate(Value: Byte); assembler;
asm
  mov dx, $3CE
  mov al, 3
  mov ah, Value
  out dx, ax
end;

{ Sequencer map mask := 1 shl Plane. }
procedure SelectPlane(Plane: Byte); assembler;
asm
  mov dx, $3C4
  mov al, 2
  out dx, al
  inc dx
  mov al, 1
  mov cl, Plane
  shl al, cl
  out dx, al
end;

{ Copies Count bytes per plane from interleaved (4-byte stride) source memory to the four planes of video memory. }
procedure CopyPlanes(DataSeg, SrcOfs, DstOfs, Count: Word); assembler;
asm
  push ds
  mov ax, SegA000
  mov es, ax
  mov ds, DataSeg
  mov si, SrcOfs
  mov di, DstOfs
  mov cx, Count
  mov dx, $3C4
  mov ax, $0102
  out dx, ax
@1:
  movsb
  add si, 3
  loop @1
  mov si, SrcOfs
  add si, 1
  mov di, DstOfs
  mov cx, Count
  mov dx, $3C4
  mov ax, $0202
  out dx, ax
@2:
  movsb
  add si, 3
  loop @2
  mov si, SrcOfs
  add si, 2
  mov di, DstOfs
  mov cx, Count
  mov dx, $3C4
  mov ax, $0402
  out dx, ax
@3:
  movsb
  add si, 3
  loop @3
  mov si, SrcOfs
  add si, 3
  mov di, DstOfs
  mov cx, Count
  mov dx, $3C4
  mov ax, $0802
  out dx, ax
@4:
  movsb
  add si, 3
  loop @4
  pop ds
end;

{ Loads the DAC from P after waiting for retrace and copies P to the shadow palette PalPtr^ (the copy starts
  at DS:6, which looks like a slip of the original author). }
procedure Palette(var P: PaletteType); assembler;
asm
  push ds
  les di, PalPtr
  mov cx, $300
  lds si, P
  mov dx, $3DA
@1:
  in al, dx
  test al, 8
  je @1
  mov dl, $C8
  xor al, al
  out dx, al
  inc dl
@2:
  lodsb
  out dx, al
  loop @2
  mov si, 6
  mov cx, $180
  rep movsw
  pop ds
end;

procedure SetPage(N: Byte);
begin
  sseg := segscr[N];
  Page := N;
end;

{ CRTC start address (registers 0Ch/0Dh). }
procedure SetStartAddr(Ofs: Word); assembler;
asm
  mov dx, $3D4
  mov bx, Ofs
  mov ah, bh
  mov al, $0C
  out dx, ax
  mov ah, bl
  mov al, $0D
  out dx, ax
end;

{ CRTC start address, set inside the retrace window. }
procedure SetStartAddrSync(Ofs: Word); assembler;
asm
  mov dx, $3DA
@1:
  in al, dx
  test al, 8
  jne @1
  mov dx, $3D4
  mov bx, Ofs
  mov ah, bh
  mov al, $0C
  out dx, ax
  mov ah, bl
  mov al, $0D
  out dx, ax
  mov dx, $3DA
@2:
  in al, dx
  test al, 8
  je @2
end;

{ Blocking fade of the shadow palette PalPtr^ to black in Steps+1 retraces. }
procedure FadeOut(Steps: Word);
var
  I, J: Integer;
  Q: Pointer;
  Tmp: PaletteType;
  Fac: Word;
  Saved: Byte;
begin
  FillBytes(Tmp, 768, 0);
  Q := @Tmp;
  Saved := B_E1FE;
  B_E1FE := 0;
  for I := Steps downto 0 do
  begin
    if B_0A54 and not B_0A52 then
      DrvFn04;
    Fac := (256 div Steps) * I;
    asm
      push ds
      les di, PalPtr
      lds si, Q
      mov bx, si
      mov cx, $300
    @1:
      mov al, es:[di]
      xor ah, ah
      mul byte ptr Fac
      mov [si], ah
      inc si
      inc di
      loop @1
      mov si, bx
      mov cx, $300
      mov dx, $3DA
    @2:
      in al, dx
      test al, 8
      jne @2
    @3:
      in al, dx
      test al, 8
      je @3
      mov dl, $C8
      xor al, al
      out dx, al
      inc dl
    @4:
      lodsb
      out dx, al
      loop @4
      pop ds
    end;
  end;
  B_E1FE := Saved;
end;

{ Blocking fade from black to the palette Target in Steps+1 retraces; Target becomes the shadow palette. }
procedure FadeIn(var Target; Steps: Word);
var
  I, J: Integer;
  Q: Pointer;
  Tmp: PaletteType;
  Fac: Word;
  Saved: Byte;
begin
  FillBytes(Tmp, 768, 0);
  Q := @Tmp;
  Saved := B_E1FE;
  B_E1FE := 0;
  for I := 0 to Steps do
  begin
    if B_0A54 and not B_0A52 then
      DrvFn04;
    Fac := (256 div Steps) * I;
    asm
      push ds
      les di, Target
      lds si, Q
      mov bx, si
      mov cx, $300
    @1:
      mov al, es:[di]
      xor ah, ah
      mul byte ptr Fac
      mov [si], ah
      inc si
      inc di
      loop @1
      mov si, bx
      mov cx, $300
      mov dx, $3DA
    @2:
      in al, dx
      test al, 8
      jne @2
    @3:
      in al, dx
      test al, 8
      je @3
      mov dl, $C8
      xor al, al
      out dx, al
      inc dl
    @4:
      lodsb
      out dx, al
      loop @4
      pop ds
    end;
  end;
  asm
    mov dx, ds
    les di, PalPtr
    lds si, Target
    mov cx, $180
    cld
    rep movsw
    mov ds, dx
  end;
  B_E1FE := Saved;
end;

{ 32 retraces of stepping every DAC component of PalA by at most 2 towards Target. }
procedure FadeToPalette(var Target; Speed: Word);
var
  I, J: Integer;
  Cur: Pointer;
  K: Integer;
begin
  Cur := @PalA;
  for I := 0 to 31 do
    asm
      cld
      push ds
      les di, Target
      lds si, Cur
      mov cx, $300
    @1:
      mov ah, es:[di]
      mov al, [si]
      cmp al, ah
      jl @lo
      jg @hi
      jmp @next
    @lo:
      inc al
      cmp al, ah
      jle @s1
      inc al
    @s1:
      mov [si], al
      jmp @next
    @hi:
      dec al
      cmp al, ah
      jge @s2
      dec al
    @s2:
      mov [si], al
    @next:
      inc si
      inc di
      dec cx
      jne @1
      sub si, $300
      mov cx, $300
      mov dx, $3DA
    @3:
      in al, dx
      test al, 8
      jne @3
    @4:
      in al, dx
      test al, 8
      je @4
      mov dl, $C8
      xor al, al
      out dx, al
      inc dl
    @5:
      lodsb
      out dx, al
      loop @5
      pop ds
    end;
end;

{ Starts a non-blocking fade between two palettes; a negative Steps first waits for retrace. }
procedure StartFade(PFrom, PTo: Pointer; Steps: Integer);
begin
  FadeFrom := PFrom;
  FadeTo := PTo;
  FadeStep := 0;
  if Steps < 0 then
  begin
    WaitRetrace;
    W_690A := 0;
    FadeSteps := -Steps;
  end
  else
    FadeSteps := Steps;
  FadeOn := True;
end;

{ One step of the fade, with a retrace wait before writing the DAC (all components at once). }
procedure StepFadeSync;
var
  Fac: Word;
begin
  if FadeOn then
  begin
    if FadeSteps = FadeStep then
      asm
        push ds
        cld
        lds si, FadeFrom
        mov cx, $300
        xor ax, ax
        mov dx, $3C8
        out dx, al
        inc dx
      @1:
        lodsb
        out dx, al
        loop @1
        pop ds
      end
    else
    begin
      Fac := (256 div FadeSteps) * FadeStep;
      asm
        push ds
        cld
        les di, FadeTo
        lds si, FadeFrom
        push si
        mov cx, $300
      @1:
        mov al, [si]
        mov bl, es:[di]
        sub al, bl
        js @neg
        xor ah, ah
        mul byte ptr Fac
        add ah, bl
        mov [si + $300], ah
        inc si
        inc di
        loop @1
        jmp @done
      @neg:
        neg al
        xor ah, ah
        mul byte ptr Fac
        sub bl, ah
        mov [si + $300], bl
        inc si
        inc di
        loop @1
      @done:
        pop si
        add si, $300
        mov dx, $3DA
      @2:
        in al, dx
        test al, 8
        jne @2
        mov cx, $300
        mov dx, $3C8
        xor ax, ax
        out dx, al
        inc dl
      @3:
        lodsb
        out dx, al
        loop @3
        pop ds
      end;
    end;
    Inc(FadeStep);
    if FadeStep > FadeSteps then
    begin
      FadeOn := False;
      asm
        mov dx, ds
        les di, PalPtr
        lds si, FadeFrom
        mov cx, $180
        rep movsw
        mov ds, dx
      end;
    end;
  end;
end;

{ One step of the fade, writing the DAC while interpolating. }
procedure StepFade;
var
  Fac: Word;
begin
  if FadeOn then
  begin
    Fac := (256 div FadeSteps) * FadeStep;
    asm
      push ds
      cld
      les di, FadeTo
      lds si, FadeFrom
      mov cx, $300
      mov dx, $3C8
      xor ax, ax
      out dx, al
      inc dx
    @1:
      mov al, [si]
      mov bl, es:[di]
      sub al, bl
      js @neg
      xor ah, ah
      mul byte ptr Fac
      mov al, ah
      add al, bl
      mov [si + $300], al
      out dx, al
      inc si
      inc di
      loop @1
      jmp @done
    @neg:
      neg al
      xor ah, ah
      mul byte ptr Fac
      sub bl, ah
      mov al, bl
      mov [si + $300], al
      out dx, al
      inc si
      inc di
      loop @1
    @done:
      pop ds
    end;
    Inc(FadeStep);
    if FadeStep > FadeSteps then
    begin
      FadeOn := False;
      asm
        mov dx, ds
        les di, PalPtr
        lds si, FadeFrom
        mov cx, $180
        rep movsw
        mov ds, dx
      end;
    end;
  end;
end;

{ Loads the DAC through INT 10h AX=1012h and copies P to the shadow palette. }
procedure SetPaletteBios(var P: PaletteType); assembler;
asm
  mov al, $12
  mov ah, $10
  xor bx, bx
  mov cx, $100
  les dx, P
  int $10
  push ds
  les di, PalPtr
  lds si, P
  mov cx, $180
  cld
  rep movsw
  pop ds
end;

{ For each of 256 colours, scaled by Scale/256, finds the nearest colour of Src (sum of absolute differences) and
  stores its index in Dest. }
procedure MapPalette(var Src: PaletteType; var Dest; Scale: Word);
var
  R, G, B: Word;
  Best: Word;
  K, N: Word;
begin
  asm
    push ds
    les di, Dest
    lds si, Src
    mov N, $100
    cld
  @1:
    xor ah, ah
    mov al, [si]
    mul Scale
    shr ax, 8
    mov R, ax
    xor ah, ah
    mov al, [si + 1]
    mul Scale
    shr ax, 8
    mov G, ax
    xor ah, ah
    mov al, [si + 2]
    mul Scale
    shr ax, 8
    mov B, ax
    push si
    push di
    lds si, Src
    mov di, $3E8
    mov K, $100
  @2:
    lodsb
    xor ah, ah
    sub ax, R
    jns @3
    neg ax
  @3:
    mov cx, ax
    lodsb
    xor ah, ah
    sub ax, G
    jns @4
    neg ax
  @4:
    add cx, ax
    lodsb
    xor ah, ah
    sub ax, B
    jns @5
    neg ax
  @5:
    add cx, ax
    cmp cx, di
    jge @6
    mov di, $100
    sub di, K
    mov Best, di
    mov di, cx
  @6:
    dec K
    jne @2
    pop di
    pop si
    mov ax, Best
    mov es:[di], al
    inc di
    add si, 3
    dec N
    jne @1
    pop ds
  end;
end;

{ Remaps the pixels of a rectangle of a 320-wide image through the 256-byte Table. }
procedure RemapRect(DataSeg, X1, Y1, X2, Y2: Word; var Table); assembler;
asm
  push ds
  les di, Table
  mov ds, DataSeg
  mov si, Y1
  mov ax, si
  shl ax, 8
  shl si, 6
  add si, ax
  add si, X1
  mov ax, X2
  sub ax, X1
  inc ax
  mov dx, Y2
  sub dx, Y1
  inc dx
  xor bh, bh
@row:
  mov cx, ax
@pix:
  mov bl, [si]
  mov bl, es:[bx + di]
  mov [si], bl
  inc si
  dec cx
  jne @pix
  add si, $140
  sub si, ax
  dec dx
  jne @row
  pop ds
end;

begin
  PalPtr := @PalA;
  FadeOn := False;
  B_427B := 0;
  B_427A := 0;
  Ptr6304 := @Buf6308;
end.
