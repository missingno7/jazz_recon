unit U6_0994;
{ Sprite drawing: palette animation and screen-column scroll helpers (Pascal part) and the assembler object
  U6_0994.OBJ with the eight sprite-strip drawing cores and their sixteen far entry points (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure P6_0002;
procedure P6_0974(Flag: Boolean);
procedure P6_0C59;
procedure P6_0CA1;
procedure P6_0F68;
procedure P6_0FA0;
procedure P6_1168;
procedure P6_11B0;
procedure P6_135D;
procedure P6_1395;
procedure P6_1719;
procedure P6_1761;
procedure P6_1A51;
procedure P6_1A91;
procedure P6_1E30;
procedure P6_1E82;
procedure P6_2184;
procedure P6_21C9;

var
  B_369C: Byte;
  W_369E, W_36A0, W_36A2, W_36A4, W_36A6, W_36A8, W_36AA, W_36AC, W_36AE: Word;
  B_36B0: Byte;
  U_36B2: array[$36B2..$39CB] of Byte;

implementation

uses U6_2CB1, U6_3CD7;

{ Level palette animation, selected by the theme byte B_E428: scales or rebuilds the colour ranges of the shadow
  palette PalA from the tables Pal43FC/Pal487C/Pal517C/Pal547C and loads them into the DAC (ports 3C8h/3C9h)
  unless a fade is running; B_E200 enables the extra colour-cycling range (colours 70h.. and F0h..). }
procedure P6_0002;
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
  if (B_427A = 0) or ((Test8086 = 2) and (C_148A = 0)) then Exit;
  if B_E428 = 11 then
  begin
    G := I_C548 - W_E180;
    if G >= 0 then
    begin
      if G > 510 then G := 0 else G := 255 - G shr 1;
      I := Ofs(Pal43FC);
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
  else if ((B_C538 <> 0) or FadeOn) and (B_E428 = 2) then
  begin
    F := I_C548 - 10;
    if F < 0 then F := 0;
    A := Ofs(Pal487C[F div 3]);
    C := B_78E6[F];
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
        cmp B_427B, 1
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
        cmp B_427B, 1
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
    if B_E428 = 8 then
    begin
      A := Ofs(PalA[128]);
      for D := 0 to 7 do
        for E := 0 to 7 do
          Move(Pal517C[D + $80 + E shl 3],
            PalBytes(PalA)[(((E + I_C548 shr 2) and 7) * 8 + ((W_C544 shr 2 + D) and 7)) * 3 + $180], 3);
      C := (W_E18A and $1F) + $C0;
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
          cmp B_427B, 1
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
    if B_E428 = 9 then
    begin
      A := Ofs(PalA[128]);
      for D := 0 to 31 do
        Move(Pal517C[D + $80], PalBytes(PalA)[((W_C544 shr 1 + D + I_C548) and $1F) * 3 + $180], 3);
      if not FadeOn then
        asm
          mov si, A
          mov cx, 60h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp B_427B, 1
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
    case B_E428 of
      9..10:
    begin
      A := Ofs(PalA[160]);
      C := (W_E18A and $1F) + $C0;
      E := $240;
      for D := 0 to 31 do
      begin
        Move(Pal517C[C], PalBytes(PalA)[E], 3);
        Inc(C);
        Inc(E, 3);
        if C > $DF then C := $C0;
      end;
      C := (W_E18A and $1F) + $A0;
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
          cmp B_427B, 1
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
    if B_E428 = 10 then
    begin
      A := Ofs(PalA[128]);
      C := (W_E18A and $1F) + $80;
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
          cmp B_427B, 1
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
  if B_E200 <> 0 then
  begin
    Inc(B_369C, $10);
    if B_369C > $70 then B_369C := 0;
    B := Ofs(Pal547C[B_369C]);
    if not FadeOn then
      asm
        mov dx, 3C8h
        mov cx, 2Dh
        mov si, B
        mov al, 70h
        out dx, al
        inc dx
        cmp B_427B, 1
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
    if ((B_E428 >= 3) and (B_E428 < 8)) or (B_E428 = 11) then
      if I_C548 + $A7 >= W_E180 then
      begin
        B := Ofs(Pal547C[B_369C + $80]);
        if not FadeOn then
          asm
            mov dx, 3C8h
            mov cx, 2Dh
            mov si, B
            mov al, 0F0h
            out dx, al
            inc dx
            cmp B_427B, 1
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
procedure P6_05DD(PalBefore: Boolean);
var
  I, Col, Lin, Cell, Sub, SaveA: Word;
  Shade: Byte;
  SaveOfs: Word;
  Src: Pointer;
  Hi: Byte;
begin
  SaveA := W_8DFE;
  SaveOfs := W_8E50;
  SetStartAddrSync(W_8E50);
  B_C538 := 1;
  Src := P_8DF0;
  for I := 0 to 166 do
  begin
    Lin := ((I_C548 + I) and 31) shl 5;
    Col := ((I_C548 + I) shr 5) shl 1;
    Shade := B_78E6[I_C548 + I];
    if W_E180 <= I_C548 + I then Hi := $80 else Hi := 0;
    for W_C54A := 0 to 3 do
    begin
      if W_C54A = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, W_C54A
          shl al, cl
          out dx, al
        end;
      Cell := W_C546 shr 3;
      Sub := (W_C546 and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, W_8E50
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
        add bx, offset A_89E6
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
        add bx, offset A_89E6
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
    Inc(W_8E50, $54);
  end;
  W_8E50 := SaveOfs;
end;

{ As P6_05DD, with a uniform shade (ClipTab entry B_78E6) instead of the row flag; runs the palette routine P6_0002
  before (PalBefore) or after the strip is drawn. }
procedure P6_07B4(PalBefore: Boolean);
var
  I, Col, Lin, Cell, Sub, SaveA: Word;
  Shade: Byte;
  SaveOfs: Word;
  Src: Pointer;
  Hi: Byte;
begin
  Src := P_8DF0;
  SaveA := W_8DFE;
  SaveOfs := W_8E50;
  SetStartAddrSync(W_8E50);
  B_C538 := 1;
  if PalBefore then P6_0002;
  for I := 0 to 166 do
  begin
    Lin := ((I_C548 + I) and 31) shl 5;
    Col := ((I_C548 + I) shr 5) shl 1;
    Shade := B_78E6[I_C548 + I];
    for W_C54A := 0 to 3 do
    begin
      if W_C54A = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, W_C54A
          shl al, cl
          out dx, al
        end;
      Cell := W_C546 shr 3;
      Sub := (W_C546 and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, W_8E50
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
        add bx, offset A_89E6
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
        add bx, offset A_89E6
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
    Inc(W_8E50, $54);
  end;
  W_8E50 := SaveOfs;
  if not PalBefore then P6_0002;
end;

{ Chooses the strip variant by the scroll row. }
procedure P6_0974(Flag: Boolean);
begin
  if I_C548 >= W_E17C then P6_05DD(Flag) else P6_07B4(Flag);
end;

{$L U6_0994.OBJ}
procedure P6_0C59; external;
procedure P6_0CA1; external;
procedure P6_0F68; external;
procedure P6_0FA0; external;
procedure P6_1168; external;
procedure P6_11B0; external;
procedure P6_135D; external;
procedure P6_1395; external;
procedure P6_1719; external;
procedure P6_1761; external;
procedure P6_1A51; external;
procedure P6_1A91; external;
procedure P6_1E30; external;
procedure P6_1E82; external;
procedure P6_2184; external;
procedure P6_21C9; external;

begin
  B_369C := 0;
  asm
    jmp @1
    db 'fucking rejects'
  @1:
  end;
end.
