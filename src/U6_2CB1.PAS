unit U6_2CB1;
{ VGA helpers: retrace waits, wipes, plane selection and write modes, page start, palette loading and fades.
  (Provisional unit name.)

  The game runs in unchained 320x200 (four planes, start address in bytes of one plane); menus and scenes use
  mode 13h.  Video memory during play, per plane:

      0000  status panel, 33 rows, shown below the split line; constants of the draw code in its unseen columns
      0AD4  ring of three pages: two display pages and a clean copy of the background (see U6_0994)
      BB08  sprite pixels, for latch copies
      FCBF  panel digits and letters }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

type
  RGBColor = record
    R, G, B: Byte;
  end;
  PaletteType = array[0..255] of RGBColor;

const
  RowBytes = 84;             { video row: 320 pixels on screen + 16 of horizontal scroll margin }
  FirstPage = $0AD4;         { first page of the ring }
  PageBytes = $3ABC;         { one page: 179 rows }
  RingLast = $4590;          { FirstPage + PageBytes: offsets above it have wrapped into the next page }
  SpriteVideo = $BB08;       { FirstPage + 3 * PageBytes }
  PanelGlyphVideo = $FCBF;
  ScreenCols = 80;           { 320 pixels in 4-pixel columns }
  FadeFull = 256;            { Factor of a fade: 0 = the start palette, FadeFull = the target (8-bit fraction) }

procedure WaitRetrace;
procedure RetraceBlip;
procedure Dissolve(Src: Word; Delay: Integer);
procedure CircleWipe(Seg: Word);
procedure ScrollClear;
procedure SelectAllPlanes;
procedure SetLatchCopyMode;
procedure SetCpuWriteMode;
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
procedure StartFade(Target, Start: Pointer; Steps: Integer);
procedure StepFadeSync;
procedure StepFade;
procedure SetPaletteBios(var P: PaletteType);
procedure MapPalette(var Src: PaletteType; var Dest; Scale: Word);
procedure RemapRect(DataSeg, X1, Y1, X2, Y2: Word; var Table);

var
  ColorAnimOn, ColorAnimSlow: Byte;
  LevelPal: PaletteType;
  Pal457C: PaletteType;
  SkyPal: array[0..2] of PaletteType;   { one table of 768 sky colours, one for every three level rows }
  BasePal: PaletteType;                   { the level palette as loaded }
  CyclePal: PaletteType;                   { colour cycling: 8 steps of 16 colours for 70h.., 8 for F0h.. }
  Pal577C: PaletteType;
  Screens: array[1..20] of Pointer;
  segscr: array[1..20] of Word;
  sseg: Word;
  Page: Byte;
  XlatTab: array[0..255] of Byte;
  ScratchTab: array[0..255] of Byte;      { palette blend table / dissolve order, by mode }
  { A fade keeps its interpolated palette in the 768 bytes after the target palette: FadeWork when it fades to CurPal,
    FadePal[1] when it fades to FadePal[0]. }
  CurPal: PaletteType;                      { palette of the running level or menu, normally equal to the DAC }
  FadeWork: PaletteType;
  CurPalPtr: Pointer;                        { always @CurPal }
  FadeTarget, FadeStart: Pointer;              { the palette faded to, and the one it starts from }
  FadePalPtr: Pointer;
  FadePal: array[0..1] of PaletteType;    { [0]: black, white or the like, at the other end of a fade }
  FadeOn: Boolean;
  Unread690A: Word;
  Unused690C: Word;
  FadeStep: Integer;
  FadeSteps: Word;

implementation

uses Crt, MASI, U6B, U6_3CD7;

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
  if SpeakerOnly then
    if SpeakerSfxOn > 0 then
    begin
      Sound(100);
      WaitRetrace;
      NoSound;
    end;
end;

{ Copies the mode 13h picture in segment Src to the screen, one pixel at a time in a pseudo-random order: state := (state +
  $2B0F) * $35C5 mod 65536, started from the value of Src, and the pixel at offset state is copied when state < 64000. The
  generator has full period 65536, so every pixel is drawn exactly once, in 256 passes of 256 steps (steps with state >= 64000
  draw nothing). After every Delay + 1 passes (256 * (Delay + 1) steps) it waits for the end of one vertical retrace, so the
  whole picture takes 256 div (Delay + 1) retraces (Delay 8: 28 retraces, about 0.4 s at 70 Hz). }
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

{ Midpoint circle: copies the pixels of the circle outline from segment Seg to the mode 13h screen.  Plot copies
  two neighbouring pixels. }
procedure Circle(Seg, CX, CY, R: Integer);
var
  X, Y, D, T, E: Integer; { E > R steps X inwards; T = 2 * Y + 1, D = -2 * X - 2 are the changes of E }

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

{ Screen wipe: grows a circle outline of radius 0, 1, 2 ... 220 around the screen centre (160, 100), copying the picture from
  Seg; three radii (the next three outlines) per retrace, so 74 retraces (about 1 s at 70 Hz). The outline of radius r covers
  every pixel at distance r from the centre only roughly (a midpoint circle), and the screen corners are 189 pixels away. }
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

{ Closes the page to black: in each of 80 retraces clears one column of four bytes, from the left, in all 200 rows
  and moves the CRTC start address on by one byte; then start address 0. }
procedure ScrollClear; assembler;
asm
  mov ax, SegA000
  mov es, ax
  xor di, di
  mov cx, ScreenCols
@row:
  mov di, ScreenCols
  sub di, cx
  shl di, 2
  mov bx, 50               { groups of four rows }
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

{ Write mode 1 (GC register 5 := 59h): a CPU write stores the four latched planes, so movsb copies all planes. }
procedure SetLatchCopyMode; assembler;
asm
  mov dx, $3CE
  mov ax, $5905
  out dx, ax
end;

{ Write mode 0 (GC register 5 := 40h): a CPU write goes to the selected planes; the normal mode. }
procedure SetCpuWriteMode; assembler;
asm
  mov dx, $3CE
  mov ax, $4005
  out dx, ax
end;

{ Block copy, ascending, by words. }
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

{ Graphics controller register 3: 0 = write as is, 8 = AND, 10h = OR with the latches. }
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

{ Loads the DAC from P in the vertical retrace.  Should also copy P to CurPalPtr^, but the source offset of that copy is
  the constant 6 instead of [bp + 6], so CurPalPtr^ receives 768 bytes from offset 6 of the segment of P. }
procedure Palette(var P: PaletteType); assembler;
asm
  push ds
  les di, CurPalPtr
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

{ Selects the memory segment that the mode 13h drawing routines draw to. }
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

{ Blocking fade of the palette CurPalPtr^ to black, in Steps + 1 retraces; the sound driver is served meanwhile. Step I (Steps
  down to 0) loads the DAC with c * F >> 8 for every component c, F = (256 div Steps) * I, from the original palette each
  time; step 0 is black. The first step is F = 256 div Steps * Steps (255 for Steps 15, 248 for 31, 252 for 63 and 7), so the
  first frame is already slightly dark (a component c > 0 gives c - 1 or less). The palette in CurPalPtr^ is left unchanged,
  and Steps must be below 256. }
procedure FadeOut(Steps: Word);
var
  I, J: Integer;
  WorkPtr: Pointer;
  Work: PaletteType;
  Factor: Word;
  Saved: Boolean;
begin
  FillBytes(Work, 768, 0);
  WorkPtr := @Work;
  Saved := SongPlaying;
  SongPlaying := False;
  for I := Steps downto 0 do
  begin
    if SoundReady and not SpeakerOnly then
      PollMusic;
    Factor := (FadeFull div Steps) * I;
    asm
      push ds
      les di, CurPalPtr
      lds si, WorkPtr
      mov bx, si
      mov cx, $300
    @1:
      mov al, es:[di]
      xor ah, ah
      mul byte ptr Factor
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
  SongPlaying := Saved;
end;

{ Blocking fade from black to the palette Target, in Steps + 1 retraces, with the arithmetic of FadeOut in rising order: step
  I = 0..Steps loads c * F >> 8, F = (256 div Steps) * I. The last DAC load is therefore slightly below Target (F = 255, 248,
  252 for Steps 15, 31, 63: components c > 0 come out as c - 1 or less) until the caller loads the palette itself. Target is
  then copied to CurPalPtr^. }
procedure FadeIn(var Target; Steps: Word);
var
  I, J: Integer;
  WorkPtr: Pointer;
  Work: PaletteType;
  Factor: Word;
  Saved: Boolean;
begin
  FillBytes(Work, 768, 0);
  WorkPtr := @Work;
  Saved := SongPlaying;
  SongPlaying := False;
  for I := 0 to Steps do
  begin
    if SoundReady and not SpeakerOnly then
      PollMusic;
    Factor := (FadeFull div Steps) * I;
    asm
      push ds
      les di, Target
      lds si, WorkPtr
      mov bx, si
      mov cx, $300
    @1:
      mov al, es:[di]
      xor ah, ah
      mul byte ptr Factor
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
    les di, CurPalPtr
    lds si, Target
    mov cx, $180
    cld
    rep movsw
    mov ds, dx
  end;
  SongPlaying := Saved;
end;

{ Blocking: in each of 32 retraces moves every component of CurPal by 1 towards the same component of Target (the second step
  in the code can never happen) and loads the DAC with the result; so a colour that differs from Target by more than 32 levels
  does not arrive. Speed is not used. }
procedure FadeToPalette(var Target; Speed: Word);
var
  I, J: Integer;
  CurPtr: Pointer;
  K: Integer;
begin
  CurPtr := @CurPal;
  for I := 0 to 31 do
    asm
      cld
      push ds
      les di, Target
      lds si, CurPtr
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

{ Starts a fade from palette Start to palette Target in Steps + 1 calls of StepFade or StepFadeSync (one call per frame or per
  retrace; the fade is done when FadeOn is False); a negative Steps first waits for retrace and runs -Steps steps. The 768
  bytes after Target are used as work space (the palette on screen is Start + (Target - Start) * F / 256, see StepFade). }
procedure StartFade(Target, Start: Pointer; Steps: Integer);
begin
  FadeTarget := Target;
  FadeStart := Start;
  FadeStep := 0;
  if Steps < 0 then
  begin
    WaitRetrace;
    Unread690A := 0;
    FadeSteps := -Steps;
  end
  else
    FadeSteps := Steps;
  FadeOn := True;
end;

{ One step of the fade (see StepFade), with the palette worked out first; the load into the DAC starts when the current
  retrace has ended, so callers call WaitRetrace first. The last step, number FadeSteps, loads Target itself and copies it to
  CurPalPtr^; so this one ends exactly on Target. }
procedure StepFadeSync;
var
  Factor: Word;
begin
  if FadeOn then
  begin
    if FadeSteps = FadeStep then
      asm
        push ds
        cld
        lds si, FadeTarget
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
      Factor := (FadeFull div FadeSteps) * FadeStep;
      asm
        push ds
        cld
        les di, FadeStart
        lds si, FadeTarget
        push si
        mov cx, $300
      @1:
        mov al, [si]
        mov bl, es:[di]
        sub al, bl
        js @neg
        xor ah, ah
        mul byte ptr Factor
        add ah, bl
        mov [si + $300], ah
        inc si
        inc di
        loop @1
        jmp @done
      @neg:
        neg al
        xor ah, ah
        mul byte ptr Factor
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
        les di, CurPalPtr
        lds si, FadeTarget
        mov cx, $180
        rep movsw
        mov ds, dx
      end;
    end;
  end;
end;

{ One step of the fade without waiting for retrace: loads the DAC while interpolating. Step n (0..FadeSteps) loads, per
  component, Start + d * F >> 8 with F = (256 div FadeSteps) * n and d = Target - Start taken as an absolute value, added or
  subtracted by its sign (so the rounding is towards Start). Step 0 is Start, and the last step has F = 255 (FadeSteps 15),
  248, 252 and so does not quite reach Target in the DAC; at the end Target is copied to CurPalPtr^ but not loaded (callers
  either load it or continue animating the palette). }
procedure StepFade;
var
  Factor: Word;
begin
  if FadeOn then
  begin
    Factor := (FadeFull div FadeSteps) * FadeStep;
    asm
      push ds
      cld
      les di, FadeStart
      lds si, FadeTarget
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
      mul byte ptr Factor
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
      mul byte ptr Factor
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
        les di, CurPalPtr
        lds si, FadeTarget
        mov cx, $180
        rep movsw
        mov ds, dx
      end;
    end;
  end;
end;

{ Loads the DAC through INT 10h AX=1012h and copies P to CurPalPtr^. }
procedure SetPaletteBios(var P: PaletteType); assembler;
asm
  mov al, $12
  mov ah, $10
  xor bx, bx
  mov cx, $100
  les dx, P
  int $10
  push ds
  les di, CurPalPtr
  lds si, P
  mov cx, $180
  cld
  rep movsw
  pop ds
end;

{ For each of the 256 colours i of Src, scales its three components by Scale / 256 (c * Scale >> 8; $100 keeps them, $80
  halves them), finds the colour of Src whose sum of absolute component differences is smallest (the lowest index wins a tie,
  a difference of 1000 or more matches none: colour 0) and stores its index in Dest[i]. Used to darken parts of the screen
  with RemapRect. }
procedure MapPalette(var Src: PaletteType; var Dest; Scale: Word);
var
  R, G, B: Word;
  Best: Word;
  Left, DestLeft: Word;
begin
  asm
    push ds
    les di, Dest
    lds si, Src
    mov DestLeft, $100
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
    mov di, 1000               { best difference so far }
    mov Left, $100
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
    sub di, Left
    mov Best, di
    mov di, cx
  @6:
    dec Left
    jne @2
    pop di
    pop si
    mov ax, Best
    mov es:[di], al
    inc di
    add si, 3
    dec DestLeft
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
  CurPalPtr := @CurPal;
  FadeOn := False;
  ColorAnimSlow := 0;
  ColorAnimOn := 0;
  FadePalPtr := @FadePal;
end.
