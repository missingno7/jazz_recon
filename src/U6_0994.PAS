unit U6_0994;
{ Sprite drawing: palette animation and screen-column scroll helpers (Pascal part) and the assembler object
  U6_0994.OBJ with the eight sprite-strip drawing cores and their sixteen far entry points (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure AnimateLevelPalette;
procedure RedrawBackground(Flag: Boolean);
procedure RightStripB;
procedure LeftStripB;
procedure TopStripB;
procedure BottomStripB;
procedure RightStripA;
procedure LeftStripA;
procedure TopStripA;
procedure BottomStripA;
procedure RightStripC;
procedure LeftStripC;
procedure TopStripC;
procedure BottomStripC;
procedure RightStripD;
procedure LeftStripD;
procedure TopStripD;
procedure BottomStripD;

var
  CycleStep: Byte;
  StripColOfs, StripCellRow, StripLineOfs, StripCellCol, StripPlane, StripDest, StripRun, StripCount, StripCountInit: Word;
  StripRowsLeft: Byte;

implementation

uses U6_2CB1, U6_3CD7, U7A;

{ Level palette animation, selected by the theme byte LevelTheme: scales or rebuilds the colour ranges of the shadow
  palette PalA from the tables LevelPal/BlockPal/Pal517C/Pal547C and loads them into the DAC (ports 3C8h/3C9h)
  unless a fade is running; FrameParity enables the extra colour-cycling range (colours 70h.. and F0h..). }
procedure AnimateLevelPalette;
type
  PalBytes = array[0..767] of Byte;
var
  A, B: Word;
  C: Byte;
  D, E: Word;
  F, G: Integer;
  Spare: Word; { keeps frame size }
  I, J: Word;
begin
  if (ColorAnimOn = 0) or ((Test8086 = 2) and (DetailLevel = 0)) then Exit;
  if LevelTheme = 11 then
  begin
    G := ScrollY - WaterLevel;
    if G >= 0 then
    begin
      if G > 510 then G := 0 else G := 255 - G shr 1;
      I := Ofs(LevelPal[128]);
      J := Ofs(PalA[128]);
      if not FadeOn then
        asm
          cld
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dx
          mov di, I
          mov si, J
          mov cx, 150h
          xor ah, ah
        @loop:
          mov al, [di]
          mul byte ptr G
          shr ax, 8
          mov [si], al
          out dx, al
          inc si
          inc di
          dec cx
          jne @loop
          mov dx, 3C8h
          mov al, 0FFh
          out dx, al
          inc dx
          xor ax, ax
          out dx, al
          mov si, J
          xor ax, ax
          out dx, al
          mov al, 3Fh
          mul byte ptr G
          shr ax, 8
          mov [si + 2FFh], al
          out dx, al
        end
      else
        asm
          cld
          mov di, I
          mov si, J
          mov cx, 150h
          xor ah, ah
        @loop:
          mov al, [di]
          mul byte ptr G
          shr ax, 8
          mov [si], al
          inc si
          inc di
          dec cx
          jne @loop
          mov al, 3Fh
          mul byte ptr G
          shr ax, 8
          mov si, J
          mov [si + 2FFh], al
        end;
    end;
  end
  else if (ScrollDirty or FadeOn) and (LevelTheme = 2) then
  begin
    F := ScrollY - 10;
    if F < 0 then F := 0;
    A := Ofs(BlockPal[0][F div 3]);
    C := RowShade[F];
    D := $300 - C * 2 - C;
    E := $12C - D;
    if not FadeOn then
      asm
        cld
        mov cx, D
        mov si, A
        mov dx, 3C8h
        mov al, C
        out dx, al
        inc dl
        jcxz @mid
        cmp ColorAnimSlow, 1
        jne @slow1
      @fast1:
        lodsb
        out dx, al
        loop @fast1
        jmp @mid
      @slow1:
        outsb
        loop @slow1
      @mid:
        mov cx, E
        dec dl
        mov al, 9Ch
        out dx, al
        inc dl
        jcxz @done
        cmp ColorAnimSlow, 1
        jne @slow2
      @fast2:
        lodsb
        out dx, al
        loop @fast2
        jmp @done
      @slow2:
        outsb
        loop @slow2
      @done:
      end;
    MoveBytes(Mem[DSeg:A], PalBytes(PalA)[C * 3], D);
    MoveBytes(Mem[DSeg:A + D], PalA[156], E);
  end
  else
  begin
    if LevelTheme = 8 then
    begin
      A := Ofs(PalA[128]);
      for D := 0 to 7 do
        for E := 0 to 7 do
          Move(Pal517C[D + $80 + E shl 3],
            PalBytes(PalA)[(((E + ScrollY shr 2) and 7) * 8 + ((ScrollX shr 2 + D) and 7)) * 3 + $180], 3);
      C := (GameTick and $1F) + $C0;
      E := $240;
      for D := 0 to 31 do
      begin
        Move(Pal517C[C], PalBytes(PalA)[E], 3);
        Inc(C);
        Inc(E, 3);
        if C > $DF then C := $C0;
      end;
      if not FadeOn then
        asm
          mov si, A
          mov cx, 120h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @slow
        @fast:
          lodsb
          out dx, al
          loop @fast
          jmp @done
        @slow:
          outsb
          loop @slow
        @done:
        end;
    end;
    if LevelTheme = 9 then
    begin
      A := Ofs(PalA[128]);
      for D := 0 to 31 do
        Move(Pal517C[D + $80], PalBytes(PalA)[((ScrollX shr 1 + D + ScrollY) and $1F) * 3 + $180], 3);
      if not FadeOn then
        asm
          mov si, A
          mov cx, 60h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @slow
        @fast:
          lodsb
          out dx, al
          loop @fast
          jmp @done
        @slow:
          outsb
          loop @slow
        @done:
        end;
    end;
    case LevelTheme of
      9..10:
    begin
      A := Ofs(PalA[160]);
      C := (GameTick and $1F) + $C0;
      E := $240;
      for D := 0 to 31 do
      begin
        Move(Pal517C[C], PalBytes(PalA)[E], 3);
        Inc(C);
        Inc(E, 3);
        if C > $DF then C := $C0;
      end;
      C := (GameTick and $1F) + $A0;
      E := $1E0;
      for D := 0 to 31 do
      begin
        Move(Pal517C[C], PalBytes(PalA)[E], 3);
        Inc(C);
        Inc(E, 3);
        if C > $BF then C := $A0;
      end;
      if not FadeOn then
        asm
          mov si, A
          mov cx, 0C0h
          mov dx, 3C8h
          mov al, 0A0h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @slow
        @fast:
          lodsb
          out dx, al
          loop @fast
          jmp @done
        @slow:
          outsb
          loop @slow
        @done:
        end;
    end;
    end;
    if LevelTheme = 10 then
    begin
      A := Ofs(PalA[128]);
      C := (GameTick and $1F) + $80;
      E := $180;
      for D := 0 to 31 do
      begin
        Move(Pal517C[C], PalBytes(PalA)[E], 3);
        Inc(C);
        Inc(E, 3);
        if C > $9F then C := $80;
      end;
      if not FadeOn then
        asm
          mov si, A
          mov cx, 60h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @slow
        @fast:
          lodsb
          out dx, al
          loop @fast
          jmp @done
        @slow:
          outsb
          loop @slow
        @done:
        end;
    end;
  end;
  if FrameParity <> 0 then
  begin
    Inc(CycleStep, $10);
    if CycleStep > $70 then CycleStep := 0;
    B := Ofs(Pal547C[CycleStep]);
    if not FadeOn then
      asm
        mov dx, 3C8h
        mov cx, 2Dh
        mov si, B
        mov al, 70h
        out dx, al
        inc dx
        cmp ColorAnimSlow, 1
        jne @slow
      @fast:
        lodsb
        out dx, al
        loop @fast
        jmp @done
      @slow:
        outsb
        loop @slow
      @done:
      end;
    MoveBytes(Mem[DSeg:B], PalA[112], $2D);
    if ((LevelTheme >= 3) and (LevelTheme < 8)) or (LevelTheme = 11) then
      if ScrollY + $A7 >= WaterLevel then
      begin
        B := Ofs(Pal547C[CycleStep + $80]);
        if not FadeOn then
          asm
            mov dx, 3C8h
            mov cx, 2Dh
            mov si, B
            mov al, 0F0h
            out dx, al
            inc dx
            cmp ColorAnimSlow, 1
            jne @slow
          @fast:
            lodsb
            out dx, al
            loop @fast
            jmp @done
          @slow:
            outsb
            loop @slow
          @done:
          end;
        MoveBytes(Mem[DSeg:B], PalA[240], $2D);
      end;
  end;
end;

{ Draws the 167 rows of the background tile strip, one video plane at a time, into the three page copies of the
  Mode X screen (offsets +0, +3ABCh, +7578h). PalBefore is not used by this variant. }
procedure DrawBackgroundFlat(PalBefore: Boolean);
var
  I, Col, Lin, Cell, Sub, SaveA: Word;
  Shade: Byte;
  SaveOfs: Word;
  Src: Pointer;
  Hi: Byte;
begin
  SaveA := W_8DFE;
  SaveOfs := PageBaseOfs;
  SetStartAddrSync(PageBaseOfs);
  ScrollDirty := True;
  Src := TileMapRaw;
  for I := 0 to 166 do
  begin
    Lin := ((ScrollY + I) and 31) shl 5;
    Col := ((ScrollY + I) shr 5) shl 1;
    Shade := RowShade[ScrollY + I];
    if WaterLevel <= ScrollY + I then Hi := $80 else Hi := 0;
    for StripPlaneNo := 0 to 3 do
    begin
      if StripPlaneNo = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, StripPlaneNo
          shl al, cl
          out dx, al
        end;
      Cell := ScrollCol shr 3;
      Sub := (ScrollCol and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, PageBaseOfs
        mov ch, Hi
        mov cl, 54h
        lds si, Src
        mov ax, Cell
        shl ax, 7
        add ax, Col
        add si, ax
        lodsw
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, Sub
        add bx, Lin
      @loop:
        cmp Sub, 1Ch
        jle @pix
        mov Sub, 0
        inc Cell
        pop ds
        lds si, Src
        mov ax, Cell
        shl ax, 7
        add ax, Col
        add si, ax
        lodsw
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, Lin
      @pix:
        mov al, [bx]
        cmp al, 0FFh
        je @skip
        cmp al, 7Fh
        jne @put
        test ah, 80h
        je @put
        mov al, 1Fh
      @put:
        add al, ch
        cmp di, 4590h
        jle @store
        sub di, 3ABCh
      @store:
        mov es:[di], al
        mov es:[di + 3ABCh], al
        mov es:[di + 7578h], al
      @skip:
        add Sub, 4
        add bx, 4
        inc di
        dec cl
        jne @loop
        pop ds
        pop ds
      end;
      Inc(Lin);
    end;
    Inc(PageBaseOfs, $54);
  end;
  PageBaseOfs := SaveOfs;
end;

{ As DrawBackgroundFlat, with a uniform shade (ClipTab entry RowShade) instead of the row flag; runs the
 palette routine AnimateLevelPalette
  before (PalBefore) or after the strip is drawn. }
procedure DrawBackgroundGradient(PalBefore: Boolean);
var
  I, Col, Lin, Cell, Sub, SaveA: Word;
  Shade: Byte;
  SaveOfs: Word;
  Src: Pointer;
  Hi: Byte;
begin
  Src := TileMapRaw;
  SaveA := W_8DFE;
  SaveOfs := PageBaseOfs;
  SetStartAddrSync(PageBaseOfs);
  ScrollDirty := True;
  if PalBefore then AnimateLevelPalette;
  for I := 0 to 166 do
  begin
    Lin := ((ScrollY + I) and 31) shl 5;
    Col := ((ScrollY + I) shr 5) shl 1;
    Shade := RowShade[ScrollY + I];
    for StripPlaneNo := 0 to 3 do
    begin
      if StripPlaneNo = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, StripPlaneNo
          shl al, cl
          out dx, al
        end;
      Cell := ScrollCol shr 3;
      Sub := (ScrollCol and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, PageBaseOfs
        mov ch, Shade
        mov cl, 54h
        lds si, Src
        mov ax, Cell
        shl ax, 7
        add ax, Col
        add si, ax
        lodsw
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, Sub
        add bx, Lin
      @loop:
        cmp Sub, 1Ch
        jle @pix
        mov Sub, 0
        inc Cell
        pop ds
        lds si, Src
        mov ax, Cell
        shl ax, 7
        add ax, Col
        add si, ax
        lodsw
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, Lin
      @pix:
        mov al, [bx]
        cmp al, 0FFh
        je @skip
        cmp al, 7Fh
        jne @put
        mov al, ch
        test ah, 80h
        je @put
        mov al, 1Fh
      @put:
        cmp di, 4590h
        jle @store
        sub di, 3ABCh
      @store:
        mov es:[di], al
        mov es:[di + 3ABCh], al
        mov es:[di + 7578h], al
      @skip:
        add Sub, 4
        add bx, 4
        inc di
        dec cl
        jne @loop
        pop ds
        pop ds
      end;
      Inc(Lin);
    end;
    Inc(PageBaseOfs, $54);
  end;
  PageBaseOfs := SaveOfs;
  if not PalBefore then AnimateLevelPalette;
end;

{ Chooses the strip variant by the scroll row. }
procedure RedrawBackground(Flag: Boolean);
begin
  if ScrollY >= WaterShadeRow then DrawBackgroundFlat(Flag) else DrawBackgroundGradient(Flag);
end;

{$L U6_0994.OBJ}
procedure RightStripB; external;
procedure LeftStripB; external;
procedure TopStripB; external;
procedure BottomStripB; external;
procedure RightStripA; external;
procedure LeftStripA; external;
procedure TopStripA; external;
procedure BottomStripA; external;
procedure RightStripC; external;
procedure LeftStripC; external;
procedure TopStripC; external;
procedure BottomStripC; external;
procedure RightStripD; external;
procedure LeftStripD; external;
procedure TopStripD; external;
procedure BottomStripD; external;

begin
  CycleStep := 0;
  asm
    jmp @1
    db 'fucking rejects'
  @1:
  end;
end.
