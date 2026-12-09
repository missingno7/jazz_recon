unit U5;
{ Main game loop, HUD and cheats (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure P5_6828;

implementation

uses U6_2CB1, U6B, U6_3CD7, U4B, U4C, U9, U4D, U7_3530, U1C, U7_38A2, MASI, U8, Crt, U1B, U6_0994, U7B, U6A;

procedure P5_0002(Ofs: Word); assembler;
asm
  mov dx,3CEh
  mov ax,0803h
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,Ofs
  mov al,7Fh
  mov cx,51h
@1:
  mov dl,es:[di]
  mov es:[di],al
  mov dl,es:[di+3ABCh]
  mov es:[di+3ABCh],al
  cmp di,4590h
  jg @2
  mov dl,es:[di+7578h]
  mov es:[di+7578h],al
  jmp @3
@2:
  mov dl,es:[di-3ABCh]
  mov es:[di-3ABCh],al
@3:
  inc di
  dec cx
  jnz @1
end;

procedure P5_004D(Ofs: Word); assembler;
asm
  mov dx,3CEh
  mov ax,1003h
  out dx,ax
  mov ax,SegA000
  mov es,ax
  mov di,Ofs
  mov al,80h
  mov cx,51h
@1:
  mov dl,es:[di]
  mov es:[di],al
  mov dl,es:[di+3ABCh]
  mov es:[di+3ABCh],al
  cmp di,4590h
  jg @2
  mov dl,es:[di+7578h]
  mov es:[di+7578h],al
  jmp @3
@2:
  mov dl,es:[di-3ABCh]
  mov es:[di-3ABCh],al
@3:
  inc di
  dec cx
  jnz @1
end;

procedure P5_0098(Ofs, Count, Rows: Word; Value: Integer); assembler;
asm
  mov es,SegA000
  mov di,Ofs
  mov al,byte ptr Value
  mov cx,Rows
  mov bx,Count
  mov si,54h
  sub si,bx
  shl bx,1
@Row:
  jmp word ptr cs:[bx+offset @Tab]
@Tab:
  dw offset @E40
  dw offset @E1
  dw offset @E2
  dw offset @E3
  dw offset @E4
  dw offset @E5
  dw offset @E6
  dw offset @E7
  dw offset @E8
  dw offset @E9
  dw offset @E10
  dw offset @E11
  dw offset @E12
  dw offset @E13
  dw offset @E14
  dw offset @E15
  dw offset @E16
  dw offset @E17
  dw offset @E18
  dw offset @E19
  dw offset @E20
  dw offset @E21
  dw offset @E22
  dw offset @E23
  dw offset @E24
  dw offset @E25
  dw offset @E26
  dw offset @E27
  dw offset @E28
  dw offset @E29
  dw offset @E30
  dw offset @E31
  dw offset @E32
  dw offset @E33
  dw offset @E34
  dw offset @E35
  dw offset @E36
  dw offset @E37
  dw offset @E38
  dw offset @E39
  dw offset @E40
@E40:
  mov ah,es:[di]
  stosb
@E39:
  mov ah,es:[di]
  stosb
@E38:
  mov ah,es:[di]
  stosb
@E37:
  mov ah,es:[di]
  stosb
@E36:
  mov ah,es:[di]
  stosb
@E35:
  mov ah,es:[di]
  stosb
@E34:
  mov ah,es:[di]
  stosb
@E33:
  mov ah,es:[di]
  stosb
@E32:
  mov ah,es:[di]
  stosb
@E31:
  mov ah,es:[di]
  stosb
@E30:
  mov ah,es:[di]
  stosb
@E29:
  mov ah,es:[di]
  stosb
@E28:
  mov ah,es:[di]
  stosb
@E27:
  mov ah,es:[di]
  stosb
@E26:
  mov ah,es:[di]
  stosb
@E25:
  mov ah,es:[di]
  stosb
@E24:
  mov ah,es:[di]
  stosb
@E23:
  mov ah,es:[di]
  stosb
@E22:
  mov ah,es:[di]
  stosb
@E21:
  mov ah,es:[di]
  stosb
@E20:
  mov ah,es:[di]
  stosb
@E19:
  mov ah,es:[di]
  stosb
@E18:
  mov ah,es:[di]
  stosb
@E17:
  mov ah,es:[di]
  stosb
@E16:
  mov ah,es:[di]
  stosb
@E15:
  mov ah,es:[di]
  stosb
@E14:
  mov ah,es:[di]
  stosb
@E13:
  mov ah,es:[di]
  stosb
@E12:
  mov ah,es:[di]
  stosb
@E11:
  mov ah,es:[di]
  stosb
@E10:
  mov ah,es:[di]
  stosb
@E9:
  mov ah,es:[di]
  stosb
@E8:
  mov ah,es:[di]
  stosb
@E7:
  mov ah,es:[di]
  stosb
@E6:
  mov ah,es:[di]
  stosb
@E5:
  mov ah,es:[di]
  stosb
@E4:
  mov ah,es:[di]
  stosb
@E3:
  mov ah,es:[di]
  stosb
@E2:
  mov ah,es:[di]
  stosb
@E1:
  mov ah,es:[di]
  stosb
  add di,si
  dec cx
  je @Done
  jmp @Row
@Done:
end;

procedure P5_01B5(N: Integer);
var
  K: Integer;
  Ofs: Word;
  U: Integer;
  X, A, B: Integer;
begin
  K := B_E200 * 128 + N;
  with A_EA6E[K] do
    begin
      if (W6 = 0) or (B0 <= 0) then Exit;
      X := W4;
      A := B0;
      B := B1;
      Ofs := W8 - Mul84[X - I_C548];
      if (I_C548 + $A7 < X) or (X + B < W_E180) then Exit;
      if (X < W_E180) and (X + B >= W_E180) then
      begin
        B := X + B - W_E180 - 1;
        X := W_E180 + 1;
      end;
      if B <= 0 then Exit;
      Inc(Ofs, Mul84[X - I_C548]);
      P5_0098(Ofs, A + 1, B + 3, -$80);
    end;
end;

procedure P5_0292;
var
  Delta: Integer;
  I: Integer;
  Spare1, Spare2, Spare3: Integer; { unreferenced, keeps frame size }
begin
  SelectAllPlanes;
  Delta := SinMul(15, W_E18A shl 3) + $10;
  W_E180 := W_E182 + Delta;
  if W_E180 < W_3678 then
    repeat
      if (I_C548 <= W_3678) and (I_C548 + $A7 >= W_3678) then
        P5_004D(Mul84[W_3678 - I_C548] + W_8E50);
      Dec(W_3678);
    until W_E180 >= W_3678
  else if W_E180 > W_3678 then
    repeat
      Inc(W_3678);
      if (I_C548 < W_3678) and (I_C548 + $A7 >= W_3678) then
        P5_0002(Mul84[W_3678 - 1 - I_C548] + W_8E50);
    until W_E180 <= W_3678;
  W_3678 := W_E180;
  if I_C548 + $A7 > W_E180 then
  begin
    SetGcRotate($10);
    for I := 0 to W_E21C do
      P5_01B5(I);
  end;
  SetGcRotate(0);
end;

procedure P5_0384(Page, N: Integer);
var
  Y, Skip, Span: Integer;
  Src, Dst: Word;
  K, Wd, Ht: Integer;
begin
  K := Page * 128 + N;
  with A_EA6E[K] do
  begin
    Src := W6;
    if Src = 0 then Exit;
    Wd := B0;
    Ht := B1;
    Dst := W8;
    Y := W4;
    if Y < I_C548 then
    begin
      Skip := I_C548 - Y;
      asm
        mov cx,Skip
        mov bx,cx
        add bx,bx
        sub Ht,cx
        mov ax,word ptr [bx+12F4h]
        add Dst,ax
        add Src,ax
      end;
      Y := I_C548;
    end
    else if I_C548 + $A7 < Y then
    begin
      W6 := 0;
      Exit;
    end
    else if Y + Ht > I_C548 + $A7 then
      Ht := I_C548 + $A7 - Y;
    if (Ht <= 0) or (Wd <= 0) then
    begin
      W6 := 0;
      Exit;
    end;
    Span := Mul84[Ht];
    asm
      push ds
      mov si,Src
      add si,7578h
      mov di,Dst
      mov bl,byte ptr Ht
      xor ch,ch
      mov bh,byte ptr Wd
      mov dx,54h
      sub dl,bh
      mov ax,SegA000
      mov es,ax
      mov ds,ax
      mov cl,bh
      cmp si,0BB08h
      ja @A
      mov ax,si
      add ax,Span
      cmp ax,0BB08h
      jbe @B
    @C:
      mov cl,bh
    @D:
      cmp si,0BB08h
      ja @A
      movsb
      dec cx
      jne @D
      add di,dx
      add si,dx
      dec bl
      jne @C
      jmp @E
    @A:
      sub si,0B034h
      jmp @F
    @B:
      mov cl,bh
    @F:
      rep movsb
      add di,dx
      add si,dx
      dec bl
      jne @B
    @E:
      pop ds
    end;
  end;
end;

procedure P5_04BC(N: Integer);
var
  U1, U2: Integer;
  W, H, K, X, Y: Integer;
begin
  K := B_E200 * 128 + N;
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    if Tag1 >= $FD then
    begin
      if Tag1 = $FF then
      begin
        W := 8;
        H := $20;
      end
      else
      begin
        A_EA6E[K].W6 := 0;
        Exit;
      end;
    end
    else
    begin
      W := B_A09E[SprNo];
      H := B_A1C4[SprNo];
      if Tag1 > 0 then
        case Lo(W_9E54[SprNo]) of
          1, 3: Inc(W);
        end;
    end;
  end;
  if (Y >= $A7) or (X > I_E1BE) or (X + W < 0) or (Y + H <= 0) then
  begin
    A_EA6E[K].W6 := 0;
    Exit;
  end;
  if X < 0 then
  begin
    Inc(W, X);
    X := 0;
  end;
  if Y < 0 then
  begin
    Inc(H, Y);
    Y := 0;
  end;
  if X + W > I_E1BE then W := I_E1C0 + 1 - X;
  if Y + H >= $A7 then H := $A7 - Y;
  with A_EA6E[K] do
  begin
    if (W <= 0) or (H <= 0) then
    begin
      W6 := 0;
      Exit;
    end;
    W8 := W_8E52 + X + Mul84[Y];
    W6 := W_8E50 + X + Mul84[Y];
    B0 := W;
    B1 := H;
    W4 := Y + I_C548;
    W2 := X + W_C546;
  end;
end;

procedure P5_0693(N: Integer);
var
  U1, U2, U3, U4: Integer;
  K, X, Y: Integer;
begin
  K := B_E200 * 128 + N;
  Y := $8C - I_E192;
  X := $46;
  with A_EA6E[K] do
  begin
    W8 := W_8E52 + X + Mul84[Y];
    W6 := W_8E50 + X + Mul84[Y];
    if (W_C544 and 3) = 0 then
      B0 := 3
    else
      B0 := 4;
    B1 := I_E192;
    W4 := Y + I_C548;
    W2 := X + W_C546;
  end;
end;

procedure P5_075F;
var
  Fill: Word;
  K: Integer;
  Ofs: Word;
begin
  K := B_E200 * 128 + W_E21C;
  Ofs := A_EA6E[K].W8;
  if B_DD3C[W_E194] > 1 then
    Fill := 0
  else
    Fill := $2020;
  asm
    push ds
    push ds
    mov ds,SegA000
    pop es
    mov di,Ofs
    mov si,di
    mov cx,es:[I_E192]
    cld
    mov bx,es:[W_C544]
    and bx,3
    mov dx,3C4h
    mov al,2
    mov ah,byte ptr es:[bx+EdgeMaskL]
    out dx,ax
    inc dx
    mov ax,Fill
  @1:
    mov [di],al
    add di,54h
    dec cx
    jne @1
    mov al,0Fh
    out dx,al
    inc si
    mov di,si
    mov cx,es:[I_E192]
    mov ax,Fill
  @2:
    mov [di],ax
    add di,54h
    dec cx
    jne @2
    mov al,byte ptr es:[bx+EdgeMaskR]
    and al,al
    je @4
    out dx,al
    add si,2
    mov di,si
    mov cx,es:[I_E192]
    xor ax,ax
    mov ax,Fill
  @3:
    mov [di],al
    add di,54h
    dec cx
    jne @3
    mov dx,3C4h
    mov ax,0F02h
    out dx,ax
  @4:
    pop ds
  end;
end;

  procedure MaskTabA; assembler;
  asm
    db 0Fh,2,4,8
  end;

  procedure MaskTabB; assembler;
  asm
    db 1,2,4,8
  end;

procedure P5_0811(N: Integer);
var
  Spr: Integer;
  Ofs: Word;
  U: Integer;
  Skip, Wd: Word;
  Ht: Byte;
  X, Y: Integer;
  Fill: Word;
  P, Q, R: Integer;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
    if Tag1 = $FA then
      Fill := $2020
    else
      Fill := $3030;
  end;
  A_EA6E[B_E200 * 128 + N].W6 := 0;
  Ofs := W_8E52 + X + Y * 84;
  if (Y >= $A7) or (X > I_E1BE) or (X + 8 <= 0) or (Y + $10 <= 0) then Exit;
  U := 0;
  Wd := 8;
  Ht := $10;
  if Y < 0 then
  begin
    Inc(Ht, Y);
    Ofs := W_8E52 + X;
  end;
  if Ht + Y >= $A7 then Ht := $A7 - Y;
  if X < 0 then
  begin
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > I_E1BE then Wd := I_E1C0 - X;
  Skip := $54 - Wd;
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    R := 0;
    asm
      mov si,Skip
      mov dx,3C4h
      mov bx,P
      mov ah,cs:[bx+offset MaskTabA]
      mov al,2
      out dx,ax
      mov dx,3CEh
      mov ah,bl
      mov al,4
      out dx,ax
      mov es,SegA000
      mov di,Ofs
      mov dx,Fill
      mov ah,cl
      mov ch,Ht
    @2:
      mov cl,byte ptr Wd
      mov bx,R
      add bx,bx
      mov bx,word ptr [bx+12F4h]
      neg bx
      add R,4
    @3:
      cmp cl,1
      je @5
      mov ax,es:[bx+di]
      and ax,0F0Fh
      add ax,dx
      mov es:[di],ax
      add di,2
      sub cl,2
      jne @3
      add di,si
      dec ch
      jne @2
      jmp @4
    @5:
      mov al,es:[bx+di]
      and al,0Fh
      add al,dl
      mov es:[di],al
      inc di
      add di,si
      dec ch
      jne @2
    @4:
    end;
  end;
  asm
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_09D5(N: Integer);
var
  Spr: Integer;
  Ofs, Src: Word;
  U1: Integer;
  X, Y, P: Integer;
  U2: Integer;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
  end;
  Ofs := W_8E52 + X + Mul84[Y];
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  P := 0;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset A_89E6
    mov dx,[bx+2]
    mov bx,[bx]
    mov Src,bx
    mov ds,dx
  @Plane:
    mov di,Ofs
    mov bx,Src
    mov dx,3C5h
    mov al,1
    mov cx,P
    shl al,cl
    out dx,al
    mov dx,3CEh
    mov ah,byte ptr P
    mov al,4
    out dx,ax
    mov cl,1Ch
    mov ah,7Fh
  @Row:

    cmp es:[di],ah
    jb @N0
    mov al,[bx]
    cmp al,ah
    je @N0
    mov es:[di],al
  @N0:
    inc di
    cmp es:[di],ah
    jb @N1
    mov al,[bx+4]
    cmp al,ah
    je @N1
    mov es:[di],al
  @N1:
    inc di
    cmp es:[di],ah
    jb @N2
    mov al,[bx+8]
    cmp al,ah
    je @N2
    mov es:[di],al
  @N2:
    inc di
    cmp es:[di],ah
    jb @N3
    mov al,[bx+12]
    cmp al,ah
    je @N3
    mov es:[di],al
  @N3:
    inc di
    cmp es:[di],ah
    jb @N4
    mov al,[bx+16]
    cmp al,ah
    je @N4
    mov es:[di],al
  @N4:
    inc di
    cmp es:[di],ah
    jb @N5
    mov al,[bx+20]
    cmp al,ah
    je @N5
    mov es:[di],al
  @N5:
    inc di
    cmp es:[di],ah
    jb @N6
    mov al,[bx+24]
    cmp al,ah
    je @N6
    mov es:[di],al
  @N6:
    inc di
    cmp es:[di],ah
    jb @N7
    mov al,[bx+28]
    cmp al,ah
    je @N7
    mov es:[di],al
  @N7:
    add bx,20h
    add di,4Dh
    dec cl
    je @Next
    jmp @Row
  @Next:
    inc Src
    inc P
    cmp P,4
    jge @Done
    jmp @Plane
  @Done:
    pop ds
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_0B1B(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd, Ht: Word;
  X, Y, P: Integer;
  SStride, Rows: Word;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
  end;
  if (Y >= $A7) or (X > I_E1BE) or (X + 8 <= 0) or (Y + $20 <= 0) then Exit;
  Ofs := W_8E52 + X + Y * 84;
  Src := 0;
  Wd := 8;
  Ht := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs((-Y) shl 5));
    Inc(Ht, Y);
    Ofs := W_8E52 + X;
  end;
  if Y + Ht >= $A7 then Ht := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > I_E1BE then Wd := I_E1C0 - X;
  Skip := $54 - Wd;
  SStride := (8 - Wd) shl 2;
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,3C5h
      mov al,1
      mov cx,P
      shl al,cl
      out dx,al
      mov dx,3CEh
      mov ax,P
      mov ah,al
      mov al,4
      out dx,ax
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ch,cl
      mov ax,Ht
      mov Rows,ax
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset A_89E6
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @1:
      mov cl,ch
    @2:
      cmp byte ptr es:[di],7Fh
      jb @3
      mov al,[bx]
      cmp al,7Fh
      je @3
      mov es:[di],al
    @3:
      inc di
      add bx,4
      dec cl
      jne @2
      add bx,si
      add di,Skip
      dec Rows
      jne @1
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_0CE7(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd: Word;
  Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
  end;
  Ofs := W_8E52 + X + Y * 84;
  if (Y >= $A7) or (X > I_E1BE) or (X + 8 <= 0) or (Y + $20 <= 0) then Exit;
  Src := 0;
  Wd := 8;
  Ht := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(Ht, Y);
    Ofs := W_8E52 + X;
  end
  else if Ht + Y >= $A7 then
    Ht := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end
  else if X + Wd > I_E1BE then
    Wd := I_E1C0 - X;
  Skip := $54 - Wd;
  SStride := (8 - Wd) shl 2;
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,3C5h
      mov al,1
      mov cx,P
      shl al,cl
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ah,cl
      mov ch,Ht
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset A_89E6
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @1:
      mov cl,ah
    @2:
      mov al,[bx]
      cmp al,7Fh
      je @3
      mov es:[di],al
    @3:
      inc di
      add bx,4
      dec cl
      jne @2
      add bx,si
      add di,Skip
      dec ch
      jne @1
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_0E91(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip, Wd: Word;
  Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
  end;
  Ofs := W_8E52 + X + Y * 84;
  if (Y >= $A7) or (X > I_E1BE) or (X + 8 <= 0) or (Y + $20 <= 0) then Exit;
  Src := 0;
  Wd := 8;
  Ht := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs(-Y) shl 5);
    Inc(Ht, Y);
    Ofs := W_8E52 + X;
  end;
  if Ht + Y >= $A7 then
    Ht := $A7 - Y;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if X + Wd > I_E1BE then
    Wd := I_E1C0 - X;
  Skip := $54 - Wd;
  SStride := (8 - Wd) shl 2;
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,3C5h
      mov bx,P
      mov al,cs:[bx+offset MaskTabA]
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov cx,Wd
      mov ah,cl
      mov ch,Ht
      mov si,SStride
      mov bx,Spr
      shl bx,2
      add bx,offset A_89E6
      mov dx,[bx+2]
      mov bx,[bx]
      mov ds,dx
      add bx,Src
    @1:
      mov cl,ah
    @2:
      mov al,[bx]
      cmp al,0FFh
      je @3
      mov es:[di],al
    @3:
      inc di
      add bx,4
      dec cl
      jne @2
      add bx,si
      add di,Skip
      dec ch
      jne @1
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_1038(N: Integer);
var
  Spr: Integer;
  Ofs, Src, Skip: Word;
  Wd, Ht: Byte;
  X, Y, P: Integer;
  SStride: Word;
  Hi, Lo: Byte;
  U: Integer;
begin
  with A_E66A[N] do
  begin
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
  end;
  Ofs := W_8E50 + X + Y * 84;
  if (Y >= $A7) or (X > I_E1BE) or (X + 8 <= 0) or (Y + $20 <= 0) then Exit;
  Src := 0;
  Wd := 8;
  Ht := $20;
  if Y < 0 then
  begin
    Inc(Src, Abs((-Y) shl 5));
    Inc(Ht, Y);
    Y := 0;
    Ofs := W_8E50 + X;
  end;
  if Ht + Y >= $A7 then Ht := $A7 - Y;
  if Y + I_C548 > W_E180 then
    Lo := 0
  else if Y + I_C548 + Ht <= W_E180 then
    Lo := $7F
  else
    Lo := W_E180 - (Y + I_C548) + 1;
  if Lo = 0 then
    Hi := $80
  else
    Hi := 0;
  if X < 0 then
  begin
    Inc(Src, (-X) shl 2);
    Inc(Wd, X);
    Inc(Ofs, -X);
  end;
  if Wd + X > I_E1C0 + 1 then Wd := I_E1C0 + 1 - X;
  Skip := $54 - Wd;
  SStride := (8 - Wd) shl 2;
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
  end;
  for P := 0 to 3 do
  begin
    asm
      mov dx,3C5h
      mov bx,P
      mov al,cs:[bx+offset MaskTabA]
      out dx,al
      push ds
      mov es,SegA000
      mov di,Ofs
      mov ch,Ht
      mov dh,Hi
      mov dl,Lo
      mov bx,Spr
      shl bx,2
      add bx,offset A_89E6
      mov ax,[bx+2]
      mov bx,[bx]
      mov ds,ax
      add bx,Src
    @1:
      dec dl
      jns @2
      mov dh,80h
    @2:
      mov cl,Wd
    @3:
      mov al,[bx]
      cmp al,0FFh
      je @6
      cmp al,7Fh
      jne @4
      mov al,1Fh
    @4:
      cmp di,4590h
      jle @5
      sub di,3ABCh
    @5:
      add al,dh
      mov es:[di],al
      mov es:[di+3ABCh],al
      mov es:[di+7578h],al
    @6:
      inc di
      add bx,4
      dec cl
      jne @3
      add bx,SStride
      add di,Skip
      dec ch
      jne @1
      pop ds
    end;
    Inc(Src);
  end;
  asm
    mov dx,3CEh
    mov ax,4105h
    out dx,ax
  end;
end;

procedure P5_1252(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > 8) or (Ht > $20) then Exit;
  Skip := $54 - Wd;
  asm
    mov dx,3CEh
    mov ax,803h
    out dx,ax
    mov dx,3C4h
    mov ax,0F02h
    out dx,ax
    mov es,SegA000
    mov di,Ofs
    mov ah,8Fh
  @1:
    mov dx,Ht
  @2:
    mov cx,Wd
  @3:
    mov al,es:[di]
    mov es:[di],ah
    inc di
    loop @3
    add di,Skip
    dec dx
    jne @2
    mov dx,3CEh
    mov ax,3
    out dx,ax
    mov dx,3C4h
    mov ax,0F02h
    out dx,ax
  end;
end;

procedure P5_12B7(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > 8) or (Ht > $20) then Exit;
  Skip := $54 - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset A_89E6
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,3C5h
    mov P,0
  @1:
    mov bx,P
    mov al,cs:[bx+offset MaskTabA]
    out dx,al
    mov bx,Src
    mov si,8
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @2:
    mov ch,al
  @3:
    mov ah,[bx]
    cmp ah,0FFh
    je @4
    mov es:[di],ah
  @4:
    inc di
    add bx,4
    dec ch
    jne @3
    add bx,si
    add di,Skip
    dec cl
    jne @2
    inc Src
    inc P
    cmp P,3
    jle @1
    pop ds
  end;
end;

procedure P5_134E(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > 8) or (Ht > $20) then Exit;
  Skip := $54 - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset A_89E6
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,3C5h
    mov P,0
  @1:
    mov bx,Src
    push bx
    mov dx,3C4h
    mov bx,P
    mov ah,cs:[bx+offset MaskTabB]
    mov al,2
    out dx,ax
    mov dx,3CEh
    mov ah,bl
    mov al,4
    out dx,ax
    pop bx
    mov si,8
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @2:
    mov ch,al
  @3:
    mov ah,[bx]
    cmp ah,7Fh
    je @5
    cmp ah,80h
    jb @4
    mov ah,es:[di]
    and ah,0Fh
    add ah,80h
  @4:
    mov es:[di],ah
  @5:
    inc di
    add bx,4
    dec ch
    jne @3
    add bx,si
    add di,Skip
    dec cl
    jne @2
    inc Src
    inc P
    cmp P,3
    jle @1
    pop ds
  end;
end;

procedure P5_1403(Spr, Ofs, Src, Wd, Ht: Word);
var
  P, Skip: Integer;
begin
  if (Wd = 0) or (Ht = 0) or (Wd > 8) or (Ht > $20) then Exit;
  Skip := $54 - Wd;
  asm
    push ds
    mov es,SegA000
    mov bx,Spr
    shl bx,2
    add bx,offset A_89E6
    mov dx,[bx+2]
    mov bx,[bx]
    mov ds,dx
    add bx,Src
    mov Src,bx
    mov dx,3C5h
    mov P,0
  @1:
    mov bx,Src
    mov al,1
    mov cx,P
    shl al,cl
    out dx,al
    mov si,8
    sub si,Wd
    shl si,2
    mov di,Ofs
    mov ax,Wd
    mov cx,Ht
  @2:
    mov ch,al
  @3:
    mov ah,[bx]
    cmp ah,7Fh
    je @4
    mov es:[di],ah
  @4:
    inc di
    add bx,4
    dec ch
    jne @3
    add bx,si
    add di,Skip
    dec cl
    jne @2
    inc Src
    inc P
    cmp P,3
    jle @1
    pop ds
  end;
end;

procedure P5_1499(N: Integer);
var
  Tile: Word;
  Idx, Spare: Integer;
  TileIdx, Attr: Word;
  X0, Y0: Integer;
  Xr, Yr: Word;
  Wm1, Hm1: Integer;
  Tx, Ty, PX1, PX2, PY1, PY2: Word;
begin
  with A_E66A[N] do
    if (Tag1 >= $FD) or (W_9E54[SprNo] = 3) then Exit;
  Idx := B_E200 shl 7 + N;
  with A_EA6E[Idx] do
  begin
    if W6 = 0 then Exit;
    X0 := W2;
    Wm1 := B0 - 1;
    Hm1 := B1 - 1;
    Xr := (X0 + Wm1 + 7) shr 3;
    if Xr > $FF then Xr := $FF;
    Y0 := W4;
    Yr := (Y0 + Hm1 + $1F) shr 5;
    if Yr > $3F then Yr := $3F;
  end;
  for Tx := X0 shr 3 to Xr do
    for Ty := Y0 shr 5 to Yr do
    begin
      Tile := P_78D8^[Tx][Ty];
      TileIdx := Hi(Tile) and $7F;
      Attr := A_C54C[TileIdx][4];
      if (Byte(TileIdx) in [$7B..$7D]) or (Byte(Attr) in [$25..$26, $28, $2D]) then
      begin
      asm
        mov ax,Tx
        shl ax,3
        cmp ax,W_C546
        jge @1
        mov ax,W_C546
      @1:
        cmp ax,X0
        jge @2
        mov ax,X0
      @2:
        mov PX1,ax
        mov ax,Tx
        shl ax,3
        add ax,7
        mov bx,W_C546
        add bx,I_E1C0
        cmp ax,bx
        jle @3
        mov ax,W_C546
        add ax,I_E1BE
      @3:
        mov bx,X0
        add bx,Wm1
        cmp ax,bx
        jle @4
        mov ax,bx
      @4:
        mov PX2,ax
        mov ax,Ty
        shl ax,5
        cmp ax,I_C548
        jge @5
        mov ax,I_C548
      @5:
        cmp ax,Y0
        jge @6
        mov ax,Y0
      @6:
        mov PY1,ax
        mov ax,Ty
        shl ax,5
        add ax,1Fh
        mov bx,I_C548
        add bx,0A7h
        cmp ax,bx
        jle @7
        mov ax,bx
        dec ax
      @7:
        mov bx,Y0
        add bx,Hm1
        cmp ax,bx
        jle @8
        mov ax,bx
      @8:
        mov PY2,ax
      end;
      if (TileIdx = $7D) or (Attr = $25) then
        P5_1403(Lo(Tile), W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
          (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
      else if (TileIdx = $7C) or (Attr = $26) then
        P5_12B7(Lo(Tile), W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
          (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
      else if C_148A >= 1 then
      begin
        if TileIdx = $7B then
        begin
          if B_E200 <> 0 then
            P5_1403(A_C54C[$7B][22], W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
              (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
          else
            P5_1403(A_C54C[$7B][23], W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
              (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1);
        end
        else if Attr = $28 then
          P5_1252(Lo(Tile), W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
            (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1)
        else if Attr = $2D then
          P5_134E(Lo(Tile), W_8E52 + PX1 - W_C546 + Mul84[PY1 - I_C548],
            (PX1 and 7) shl 2 + (PY1 and $1F) shl 5, PX2 + 1 - PX1, PY2 + 1 - PY1);
      end;
      end;
    end;
end;

procedure P5_18C3(N: Integer);
label
  Done;
var
  Spr: Word;
  Src: Word;
  Dst: Word;
  Info: Word;
  SrcSeg: Word;
  MSeg, MOfs: Word;
  Skip: Word;
  Count: Word;
  X, Y: Integer;
  P, Wd, Ht: Byte;
  Rows: Word;
  Plane0: Word;
  Color, Tag: Byte;
  Stride: Word;
  U: Integer;  { keeps frame size }
  Code: Pointer;
begin
  with A_E66A[N] do
  begin
    if Tag1 >= $80 then
      case Tag1 of
        $FF:
          begin
            P5_09D5(N);
            Exit;
          end;
        $FE:
          begin
            P5_0E91(N);
            Exit;
          end;
        $FD:
          begin
            P5_0CE7(N);
            Exit;
          end;
        $FC:
          begin
            P5_1038(N);
            Exit;
          end;
        $FB:
          begin
            P5_0B1B(N);
            Exit;
          end;
        $FA, $F9:
          begin
            P5_0811(N);
            Exit;
          end;
        $F0: A_EA6E[B_E200 * 128 + N].W6 := 0;
        $80: Exit;
      end;
    X := PosX - W_C546;
    Y := PosY - I_C548;
    Spr := SprNo;
    Tag := Tag1;
    Color := Tag2 and $7F;
  end;
  if Spr > $124 then Exit;
  Wd := B_A09E[Spr];
  Ht := B_A1C4[Spr];
  if (Wd + X <= 0) or ((P_92E8[Spr] = nil) and (P_8E54[Spr] = nil)) or (Y >= $A7) or (X > I_E1BE) or
    (Ht + Y <= 0) or (Wd = 0) or (Ht = 0) then Exit;
  Dst := W_8E52 + X + Mul84[Y];
  Info := W_9E54[Spr];
  if (Info >= $BB08) and (Color = 0) and (Y >= 0) and (Ht + Y < $B3) and (X >= -2) and
    (Wd + X < I_E1BE + 2) then
  begin
    Code := P_977C[Spr];
    if Code <> nil then
    begin
      asm
        push ds
        mov ax,SegA000
        mov es,ax
        mov ds,ax
        mov cx,53h
        mov di,Dst
        mov dx,3C4h
        mov al,2
        out dx,al
        inc dx
        mov ax,1
        call Code
        pop ds
      end;
      Exit;
    end;
  end;
  if Info = 3 then Info := 1;
  if (Info = 1) and ((Color = 0) or (Color = $35)) then
  begin
    if Color = $35 then
      asm
        mov dx,3CEh
        mov ax,1803h
        out dx,ax
        mov ax,3F00h
        out dx,ax
        mov ax,0F08h
        out dx,ax
        mov es,SegA000
        mov al,es:[52h]
      end;
    if (Y >= 0) and (Ht + Y < $B3) and (X >= -2) and (Wd + X < I_E1BE + 2) then
    begin
      Code := P_977C[Spr];
      if Code <> nil then
      begin
        asm
          mov dx,3CEh
          mov ax,4005h
          out dx,ax
          push ds
          mov ax,SegA000
          mov ds,ax
          mov di,Dst
          add di,80h
          mov si,di
          mov dx,3C4h
          mov al,2
          out dx,al
          inc dx
          mov cl,Tag
          mov ax,11h
          rol ax,cl
          out dx,al
          cld
          call Code
          pop ds
          mov dx,3CEh
          mov ax,4105h
          out dx,ax
        end;
        goto Done;
      end;
    end;
  end;
  if Spr >= W_E176 then Exit;
  SrcSeg := Seg(P_92E8[Spr]^);
  Src := Ofs(P_92E8[Spr]^);
  Skip := $54 - Wd;
  if (Color > 0) and (Info > 3) then
  begin
    asm
      mov dx,3CEh
      mov ax,4005h
      out dx,ax
    end;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := W_8E52 + X;
    end;
    if Ht + Y >= $A7 then Ht := $A7 - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @1:
        mov cx,Count
      @2:
        lodsb
        and al,al
        je @3
        out dx,al
        and ch,ch
        jns @3
        mov es:[di],bl
      @3:
        dec ch
        inc di
        dec cl
        jne @2
        add di,Skip
        dec ah
        jne @1
        pop ds
      end;
    end
    else if Wd + X > I_E1BE then
    begin
      Count := Swap(Lo(I_E1BE - X)) + Wd;
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @1:
        mov cx,Count
      @2:
        lodsb
        and al,al
        je @3
        out dx,al
        and ch,ch
        js @3
        mov es:[di],bl
      @3:
        dec ch
        inc di
        dec cl
        jne @2
        add di,Skip
        dec ah
        jne @1
        pop ds
      end;
    end
    else
      asm
        push ds
        mov es,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bl,Color
        mov si,Src
        mov ds,SrcSeg
        mov ah,Ht
      @1:
        mov cl,Wd
      @2:
        lodsb
        and al,al
        je @3
        out dx,al
        mov es:[di],bl
      @3:
        inc di
        dec cl
        jne @2
        add di,Skip
        dec ah
        jne @1
        pop ds
      end;
    asm
      mov dx,3CEh
      mov ax,4105h
      out dx,ax
    end;
  end
  else if (Color > 0) and (Color <> $35) and (Info = 1) and (Tag < 4) then
  begin
    asm
      mov dx,3CEh
      mov ax,4005h
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := W_8E52 + X;
    end;
    if Ht + Y >= $A7 then Ht := $A7 - Y;
    Rows := Ht;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          jns @3
          mov es:[di],ah
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,bx
          dec bp
          jne @1
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > I_E1BE then
    begin
      Count := Swap(Lo(I_E1BE - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          js @3
          mov es:[di],ah
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,bx
          dec bp
          jne @1
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,Wd
          mov si,Src
          mov ds,SrcSeg
          mov bx,Skip
          mov ah,Color
          push bp
          mov bp,Rows
        @1:
          mov cl,dl
        @2:
          lodsb
          cmp al,0FEh
          je @3
          mov es:[di],ah
        @3:
          inc di
          dec cl
          jne @2
          add di,bx
          dec bp
          jne @1
          pop bp
          pop ds
        end;
        Inc(Src, Stride);
      end;
    asm
      mov dx,3CEh
      mov ax,4105h
      out dx,ax
    end;
  end
  else if (Info = 1) and (Tag < 4) then
  begin
    asm
      mov dx,3CEh
      mov ax,4005h
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := W_8E52 + X;
    end;
    if Ht + Y >= $A7 then Ht := $A7 - Y;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          jns @3
          mov es:[di],al
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,bx
          dec ah
          jne @1
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > I_E1BE then
    begin
      Count := Swap(Lo(I_E1BE - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          js @3
          mov es:[di],al
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,bx
          dec ah
          jne @1
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dl,Wd
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
          mov bx,Skip
        @1:
          mov cl,dl
        @2:
          lodsb
          cmp al,0FEh
          je @3
          mov es:[di],al
        @3:
          inc di
          dec cl
          jne @2
          add di,bx
          dec ah
          jne @1
          pop ds
        end;
        Inc(Src, Stride);
      end;
    asm
      mov dx,3CEh
      mov ax,4105h
      out dx,ax
    end;
  end
  else if Info = 1 then
  begin
    asm
      mov dx,3CEh
      mov ax,4005h
      out dx,ax
    end;
    Stride := Wd * Ht + 1;
    if Y < 0 then
    begin
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := W_8E52 + X;
    end;
    if Ht + Y >= $A7 then Ht := $A7 - Y;
    Plane0 := Tag and 3;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          jns @3
          mov es:[di],al
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,Skip
          dec ah
          jne @1
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end
    else if Wd + X > I_E1BE then
    begin
      Count := Swap(Lo(I_E1BE - X)) + Wd;
      for P := Plane0 to Plane0 + 3 do
      begin
        if (P <> Plane0) and (P and 3 = 0) then Inc(Dst);
        asm
          push ds
          mov es,SegA000
          mov di,Dst
          mov dx,3C5h
          mov cl,P
          and cl,3
          mov al,1
          shl al,cl
          out dx,al
          mov dx,Count
          mov si,Src
          mov ds,SrcSeg
          mov ah,Ht
        @1:
          mov cx,dx
        @2:
          lodsb
          cmp al,0FEh
          je @3
          and ch,ch
          js @3
          mov es:[di],al
        @3:
          dec ch
          inc di
          dec cl
          jne @2
          add di,Skip
          dec ah
          jne @1
          pop ds
        end;
        Inc(Src, Stride);
      end;
    end;
    asm
      mov dx,3CEh
      mov ax,4105h
      out dx,ax
    end;
  end
  else
  begin
    if P_8E54[Spr] = nil then Exit;
    MSeg := Seg(P_8E54[Spr]^);
    MOfs := Ofs(P_8E54[Spr]^);
    if Y < 0 then
    begin
      Inc(Info, MemW[MSeg:MOfs + (-Y) shl 1]);
      Inc(Src, Abs(-Y * Wd));
      Inc(Ht, Y);
      Dst := W_8E52 + X;
    end;
    if Ht + Y >= $A7 then Ht := $A7 - Y;
    if X < 0 then
    begin
      Count := Swap(Lo(-X - 1)) + Wd;
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bx,Src
        mov si,Info
        mov es,SrcSeg
        mov ah,Ht
      @1:
        mov cx,Count
      @2:
        and ch,ch
        js @4
        cmp byte ptr es:[bx],0
        je @3
        inc si
      @3:
        dec ch
        inc di
        inc bx
        dec cl
        jne @2
        add di,Skip
        dec ah
        jne @1
        jmp @6
      @4:
        mov al,es:[bx]
        and al,al
        je @5
        out dx,al
        lodsb
        mov [di],al
      @5:
        inc di
        inc bx
        dec cl
        jne @4
        add di,Skip
        dec ah
        jne @1
      @6:
        pop ds
      end;
    end
    else if Wd + X > I_E1BE then
    begin
      Count := Swap(Lo(I_E1BE - X)) + Wd;
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bx,Src
        mov si,Info
        mov ax,SrcSeg
        mov es,ax
      @1:
        mov cx,Count
      @2:
        mov al,es:[bx]
        and al,al
        je @3
        mov ah,[si]
        inc si
        and ch,ch
        js @3
        out dx,al
        mov [di],ah
      @3:
        dec ch
        inc di
        inc bx
        dec cl
        jne @2
        add di,Skip
        dec Ht
        jne @1
        pop ds
      end;
    end
    else
      asm
        push ds
        mov ds,SegA000
        mov di,Dst
        mov dx,3C5h
        mov bx,Src
        mov si,Info
        mov es,SrcSeg
        mov ah,Ht
      @1:
        mov cl,Wd
      @2:
        mov al,es:[bx]
        and al,al
        je @3
        out dx,al
        lodsb
        mov [di],al
      @3:
        inc di
        inc bx
        dec cl
        jne @2
        add di,Skip
        dec ah
        jne @1
        pop ds
      end;
  end;
Done:
  if Color = $35 then
    asm
      mov dx,3CEh
      mov ax,3
      out dx,ax
      mov ax,0FF08h
      out dx,ax
    end;
end;

procedure P5_2534(Y: Integer; S: string);
var
  Idx, I, Spare: Integer;
  X: Word;
  Row: Integer;
begin
  X := 0;
  Row := I_C548 + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      S[I] := #$64;
      Inc(X, 4);
      Continue;
    end;
    S[I] := Chr(Idx);
    Inc(X, B_A09E[W_E176 + Idx]);
  end;
  X := (W_C544 shr 2) + ($28 - X shr 1);
  for I := 1 to Length(S) do
  begin
    if S[I] = #$64 then
      Inc(X, 4)
    else
      with A_E66A[W_E21C] do
      begin
        Idx := Ord(S[I]) + W_E176;
        SprNo := Idx;
        PosX := X;
        Inc(X, B_A09E[Idx]);
        PosY := Row;
        Tag1 := W_C544 and 3;
        Inc(W_E21C);
      end;
  end;
end;

procedure P5_2705(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (W_C544 + X) shr 2;
  Row := I_C548 + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Dec(Col, 4);
      Continue;
    end;
    Idx := W_E176 + Idx;
    Dec(Col, B_A09E[Idx]);
    with A_E66A[W_E21C] do
    begin
      SprNo := Idx;
      PosX := Col;
      PosY := Row;
      Tag1 := W_C544 and 3;
    end;
    Inc(W_E21C);
  end;
end;

procedure P5_284B(X, Y: Integer; Idx: Integer; Plane: Word);
var
  Ofs: Word;
  Draw: Pointer;
begin
  if (Idx > $124) or (Idx < W_E176) then Exit;
  Draw := P_977C[Idx];
  if Draw = nil then Exit;
  X := X - W_C546;
  Y := Y - I_C548;
  Ofs := W_8E52 + X + Mul84[Y];
  asm
    mov dx,3CEh
    mov ax,4005h
    out dx,ax
    push ds
    mov es,SegA000
    mov ds,SegA000
    mov di,Ofs
    add di,80h
    mov si,di
    mov dx,3C5h
    mov cl,byte ptr Plane
    and cl,3
    mov ax,11h
    rol ax,cl
    out dx,al
    call dword ptr Draw
    pop ds
  end;
end;

procedure P5_2903(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (W_C544 + X) shr 2;
  Row := I_C548 + Y;
  for I := 1 to Length(S) do
  begin
    if S[I] in ['0'..'9'] then
      Idx := $23
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Inc(Col, 4);
      Continue;
    end;
    Idx := W_E176 + Idx;
    P5_284B(Col, Row, Idx, W_C544 and 3);
    Inc(Col, B_A09E[Idx]);
  end;
end;

procedure P5_2A2A(X, Y: Integer; S: string);
var
  Idx, I, Col, Row: Integer;
begin
  Col := (W_C544 + X) shr 2;
  Row := I_C548 + Y;
  for I := Length(S) downto 1 do
  begin
    if S[I] in ['0'..'9'] then
      Idx := Ord(S[I]) + $1A - Ord('0')
    else if S[I] in ['A'..'Z'] then
      Idx := Ord(S[I]) - Ord('A')
    else if S[I] in ['a'..'z'] then
      Idx := Ord(S[I]) - Ord('a')
    else if S[I] = '%' then
      Idx := $24
    else
    begin
      Dec(Col, 4);
      Continue;
    end;
    Idx := W_E176 + Idx;
    Dec(Col, B_A09E[Idx]);
    P5_284B(Col, Row, Idx, W_C544 and 3);
  end;
end;

procedure P5_2B54; assembler;
asm
  mov al,2
  mov dx,3C4h
  out dx,al
  mov es,SegA000
  xor cx,cx
  mov bl,1Fh
  cld
@1:
  add ax,2B0Fh
  mov dx,35C5h
  mul dx
  push ax
  push cx
  mov si,ax
  shr si,2
  cmp si,3ABCh
  jl @2
  mov si,3ABCh
@2:
  mov cx,ax
  and cl,3
  mov al,1
  shl al,cl
  mov dx,3C5h
  out dx,al
  mov es:[si],bl
  mov es:[si+0AD4h],bl
  mov es:[si+4590h],bl
  mov es:[si-7FB4h],bl
  pop cx
  pop ax
  loop @1
end;

{$I-}

procedure P5_2BAC(Ext, Num: Integer);
var
  Spare: Longint;
  Name, S1, S2: string;
  F: File;
begin
  Str(Ext, S1);
  if Length(S1) = 1 then
    S1 := '00' + S1
  else if Length(S1) = 2 then
    S1 := '0' + S1;
  Str(Num, S2);
  S2[0] := #1;
  Name := 'LEVEL' + S2 + '.' + S1;
  OpenFile(Name, F);
  SeekPos(F, $27);
  ReadRleChunk(F, P_78D8^, $8000);
  Close(F);
end;

procedure P5_2CC4(Steps, R, G, B: Byte); assembler;
asm
  les di,Ptr6304
  mov cx,100h
  cld
  mov al,R
  mov ah,G
  mov bl,B
@1:
  stosw
  mov es:[di],bl
  inc di
  dec cx
  jne @1
  mov di,offset Buf6308
  push ds
  push di
  mov di,offset PalA
  push ds
  push di
  mov al,Steps
  xor ah,ah
  push ax
  call StartFade
end;

procedure P5_2CF9;
var
  I: Integer;
begin
  SpawnSpark(I_E186, I_E188 - $1E, C_1484, $80);
  SpawnSpark(I_E186 - 6, I_E188 - $A, C_1484, $80);
  SpawnSpark(I_E186 + 6, I_E188 - $A, C_1484, $80);
  SpawnSpark(I_E186 - 6, I_E188 + $A, C_1484, $80);
  SpawnSpark(I_E186 + 6, I_E188 + $A, C_1484, $80);
  SpawnSpark(I_E186, I_E188 + $1E, C_1484, $80);
  I_E466 := $A;
  I := 0;
  repeat
    if (B_D52C[I] <> 0) and (A_D55C[I].B9 > 0) then
      with A_D55C[I] do
      begin
        B_DD3C[I] := 4;
        Dec(B9);
        if B9 > 0 then Dec(B9);
        if B9 = 0 then
        begin
          if (B4 = 7) and (B17 > 0) then
          begin
            NewFx0(W26, W28, 1, 0, B19);
            Dec(B17);
            B_D52C[I] := 1;
            B9 := A_C54C[Idx][9];
          end
          else
          begin
            if (BA = 0) or (B4 = $15) or (BA = 6) then
            begin
              if (B8 < 0) and (B1C <> 0) then
                SpawnSpark(W26, W28, B1C, 0)
              else if (B8 >= 0) and (B1D <> 0) then
                SpawnSpark(W26, W28, B1D, 0)
              else
                SpawnSpark(W26, W28, C_1484, 0);
              if B4 <> $15 then Inc(W_E178);
              Inc(L_E18C, BB);
              B_D52C[I] := 0;
            end
            else
              SpawnSpark(W26, W28, C_1484, 0);
            PlaySfxPan(B15, W26 - W_C546);
            B9 := -99;
            B7 := 0;
            B12 := 0;
            P_78D8^[B20][B21] := P_78D8^[B20][B21] and $80FF;
            if B4 = $15 then
            begin
              B_8E00[B1B] := 0;
              P_78D8^[B20][B21] := B16 + (P_78D8^[B20][B21] and $FF00);
              A_89E6[B1A] := A_8E10[B1B];
              with A_E66A[W_E21C] do
              begin
                SprNo := B16;
                PosX := W22;
                PosY := W24;
                Tag1 := $FC;
              end;
              Inc(W_E21C);
            end
            else if (B4 = $18) and (B1B = 1) then
            begin
              B1B := 0;
              B_D52C[I] := 1;
              B9 := 1;
            end;
          end;
        end
        else if (B4 = $15) and (B17 <> 0) then
        begin
          A_89E6[B1B + $F0] := A_89E6[B17];
          Move(A_80E6[B17], A_80E6[B1B + $F0], 8);
          with A_E66A[W_E21C] do
          begin
            SprNo := B17;
            PosX := W22;
            PosY := W24;
            Tag1 := $FC;
          end;
          Inc(W_E21C);
        end
        else
          SpawnSpark(W26, W28, C_1484, 0);
      end;
    Inc(I);
  until I > $2F;
  MoveBytes(PalA, Buf6308, $300);
  asm
    les di,Ptr6304
    mov cx,100h
    cld
  @1:
    mov al,es:[di]
    add al,0Fh
    shl al,1
    cmp al,3Fh
    jbe @2
    mov al,3Fh
  @2:
    stosb
    shr byte ptr es:[di],1
    inc di
    shr byte ptr es:[di],1
    inc di
    dec cx
    jne @1
    mov ax,3F3Fh
    mov cx,0C0h
  end;
  StartFade(@Buf6308, @PalA, $F);
  I_363A := $E;
end;

procedure P5_31B8(var A: ActRec);
label
  L1, L2, L3, L4, L5, L9, L10, L11, L12, L13, L14, L15, L16, L17, L18, L19, L20, L21, L22, L23, L24, L25, L26,
  L27, L30, L33, L34, L35, L36, L37, L38, L39, L40, L41, Dflt, Done;
var
  AccX, AccY, StepX, StepY, Spare: Integer;
  I, Cmd: Integer;
  Flag: Boolean;
begin
  with A do
  begin
    Inc(L_E18C, BB);
    PlaySfxPan(B15, W26 - W_C546);
    if BA <= $29 then
    begin
      Flag := False;
      if (B_E42C = 0) and (A_E234[1] = 0) and (A_E234[2] = 0) and (A_E234[3] = 0) and (A_E234[4] = 0) then
        Flag := True;
      Cmd := BA;
      asm
        mov bx,Cmd
        add bx,bx
        jmp word ptr cs:[bx+offset @Tab]
      @Tab:
        dw offset Dflt
        dw offset L1
        dw offset L2
        dw offset L3
        dw offset L4
        dw offset L5
        dw offset Dflt
        dw offset Dflt
        dw offset Dflt
        dw offset L9
        dw offset L10
        dw offset L11
        dw offset L12
        dw offset L13
        dw offset L14
        dw offset L15
        dw offset L16
        dw offset L17
        dw offset L18
        dw offset L19
        dw offset L20
        dw offset L21
        dw offset L22
        dw offset L23
        dw offset L24
        dw offset L25
        dw offset L26
        dw offset L27
        dw offset Dflt
        dw offset Dflt
        dw offset L30
        dw offset Dflt
        dw offset Dflt
        dw offset L33
        dw offset L34
        dw offset L35
        dw offset L36
        dw offset L37
        dw offset L38
        dw offset L39
        dw offset L40
        dw offset L41
      end;
      L1:
        begin
          W_E204 := B16 * 60;
          W_E206 := B15;
        end;
        goto Done;
      L2:
        begin
          Inc(I_E1C8, 8);
          if B_E1C2 < I_E1C8 then I_E1C8 := B_E1C2;
        end;
        goto Done;
      L3:
        I_E1C8 := B_E1C2;
        goto Done;
      L4:
        Inc(I_E1C6);
        goto Done;
      L5:
        Dec(W_E22E);
        goto Done;
      L9:
        begin
          if I_3E4A < $21B then
            Inc(I_3E4A, $3C)
          else
            I_3E4A := $257;
          W_362C := $FFEC;
        end;
        goto Done;
      L10:
        begin
          W_E226 := W_C544;
          I_E228 := I_C548;
          I_E222 := W26 shl 2;
          I_E224 := W28 - $28;
        end;
        goto Done;
      L11:
        Inc(I_E1CA);
        goto Done;
      L12:
        if B_E414 <> 0 then
        begin
          if I_E416 > 6 then Dec(I_E416);
        end
        else
        begin
          I_E416 := $F;
          B_E414 := 1;
        end;
        goto Done;
      L13:
        begin
          I_363A := $F;
          P5_2CC4($F, 0, $3F, $3F);
          B_3622 := True;
          I_3626 := B16 shl 5;
          I_3628 := B17 shl 5;
        end;
        goto Done;
      L14:
        Inc(A_E234[6], $A);
        goto Done;
      L15:
        begin
          if Flag then B_E42C := 1;
          Inc(A_E234[1], $F);
        end;
        goto Done;
      L16:
        begin
          if Flag then B_E42C := 2;
          Inc(A_E234[2], $F);
        end;
        goto Done;
      L17:
        begin
          if Flag then B_E42C := 3;
          Inc(A_E234[3], $F);
        end;
        goto Done;
      L18:
        begin
          if Flag then B_E42C := 1;
          Inc(A_E234[1], 2);
        end;
        goto Done;
      L19:
        begin
          if Flag then B_E42C := 2;
          Inc(A_E234[2], 2);
        end;
        goto Done;
      L20:
        begin
          if Flag then B_E42C := 3;
          Inc(A_E234[3], 2);
        end;
        goto Done;
      L21:
        Inc(A_E234[6]);
        goto Done;
      L22:
        begin
          MoveBytes(B_E2AC[0], B_E254, $58);
          if W_E20A = $457 then W_E20A := 0;
        end;
        goto Done;
      L23:
        begin
          MoveBytes(B_E2AC[1], B_E254, $58);
          W_E20A := $8AE;
        end;
        goto Done;
      L24:
        begin
          MoveBytes(B_E2AC[2], B_E254, $58);
          if W_E20A = $457 then W_E20A := 0;
        end;
        goto Done;
      L25:
        begin
          MoveBytes(B_E2AC[3], B_E254, $58);
          if W_E20A = $457 then W_E20A := 0;
        end;
        goto Done;
      L26:
        begin
          if W_E418 = 0 then
          begin
            if B_0A56 then DrvFn06(Rgb_E47A[2]);
            P5_2CC4($F, 0, $3F, $3F);
            I_363A := $A;
          end;
          if W_E418 <> $FA00 then W_E418 := B16 * 60;
        end;
        goto Done;
      L27:
        CalcLevelStats(W28 - $64, W26 shl 2 - $94);
        goto Done;
      L30:
        begin
          Inc(A_E234[5]);
          C_1484 := B16;
        end;
        goto Done;
      L33:
        W_E20C := $457;
        goto Done;
      L34:
        if I_E208 = 0 then
        begin
          I_E208 := $457;
          W_E1F6 := $1F;
          W26 := W26 shl 2;
          StepX := I_E184 - W26;
          AccX := 0;
          StepY := I_E188 - W28;
          AccY := 0;
          for I := 0 to $1F do
          begin
            MemW[segscr[1]:$F000 + I * 4] := AccX div 64 + W26;
            MemW[segscr[1]:$F002 + I * 4] := AccY div 64 + W28;
            Inc(AccX, StepX);
            Inc(AccY, StepY);
          end;
        end;
        goto Done;
      L35:
        if W_E20A <> $8AE then W_E20A := $457;
        goto Done;
      L36:
        I_E456 := 4;
        goto Done;
      L37:
        begin
          PlaySfx(B_E445);
          B_E448 := 1;
          P5_2CC4($F, $3F, $3F, 0);
          I_363A := $A;
        end;
        goto Done;
      L38:
        if (W_E20A <> 0) and (W_E20A <> $8AE) then
        begin
          W_E20A := 0;
          if B_E1F1 <> 0 then
            NewFx3(I_E186, I_E188 + $1D, 1, 1, B_E471)
          else
            NewFx3(I_E186, I_E188 + $1D, -1, 1, B_E470);
        end;
        goto Done;
      L39:
        Inc(A_E234[4], $F);
        goto Done;
      L40:
        Inc(A_E234[4], 2);
        goto Done;
      L41:
        begin
          B_E244 := B16;
          B_E245 := B17;
          B_E41A := 5;
          B_E666 := $3C;
          FillBytes(Buf6308, $300, 0);
          StartFade(@Buf6308, @PalA, 7);
          I_363A := 6;
        end;
        goto Done;
      Dflt:
        goto Done;
    end;
  end;
Done:
end;

procedure P5_369D;
var
  U1, U2: Integer;  { keep frame size }
  I: Integer;
  V: Integer;
  X, Y, W: Integer;
  U3: Integer;  { keeps frame size }
  U4: Byte;  { keeps frame size }
  Hit: Boolean;
begin
  B_E1DE := False;
  SetAnimBox;
  for I := 0 to 47 do
    if B_D52C[I] <> 0 then
      with A_D55C[I] do
        if BA = 6 then
        begin
          if B_E1DE then Continue;
          I_E1E2 := I;
            with P_78DC^[B5] do
            begin
              X := OffX[B7] + W26;
              Y := OffY[B7] + W28;
              W := B_A09E[Frames[B7]] - 2;
            end;
            if (I_E186 + 6 > X) and (X + W > I_E186) and (Y + 5 > I_E188) and (I_E188 + $1E > Y) then
              B_E1DE := True
            else
              B_E1DE := False;
            if B_E1DE then
            begin
              I_E188 := Y - $1D;
              if I_E186 < X then
                I_E1E0 := -1
              else if I_E186 + 5 > X + W then
                I_E1E0 := 1
              else
                I_E1E0 := 0;
            end;
        end
        else
        begin
          if B9 < 0 then
            Hit := True
          else if B8 < 0 then
            Hit := AnimHitsBox(B5, W26, W28, B7)
          else
            Hit := AnimHitsBox(B6, W26, W28, B7);
          if Hit then
          begin
            if (W_E204 = 0) and ((I_E456 > 0) or (W_E20C = $457)) and (B4 <> $15) and (BA = 0) then
            begin
              Dec(B9);
              if (B9 = 0) and (BA <> 8) then
              begin
                B_DD3C[I] := 4;
                Inc(L_E18C, BB);
                B_D52C[I] := 0;
                Inc(W_E178);
                B9 := -99;
                B12 := 0;
                P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                if B8 < 0 then
                  B12 := B5
                else
                  B12 := B6;
                B12 := P_78DC^[B12].Frames[B7];
                if I_E46C = 0 then
                  V := -B8
                else if I_E46C > 0 then
                  V := I_E46C div 4 + 1
                else
                  V := I_E46C div 4 + (-1);
                NewFx1(W26, W28, V, -1, B12);
                if I_E456 > 0 then
                  Dec(I_E456)
                else if W_E20C = $457 then
                  W_E20C := 0;
                B12 := 0;
                B7 := 0;
                PlaySfxPan(B15, W26 - W_C546);
              end;
            end
            else if (B9 > 0) and ((BA = 0) or (BA = 8)) then
              Proc9_0056
            else if B9 <= 0 then
              case BA of
                $0D:
                  begin
                    Inc(L_E18C, BB);
                    I_363A := $0F;
                    P5_2CC4($0F, 0, $3F, $3F);
                    B_3622 := True;
                    I_3626 := B16 shl 5;
                    I_3628 := B17 shl 5;
                  end;
                $1D:
                  begin
                    I_3656 := 0;
                    I_362A := 0;
                    B17 := 1;
                    I_E1FC := ShortInt(A_C54C[Idx][8]);
                    Dec(I_E188, 4);
                    B_E1F0 := 0;
                    B_E1F2 := 0;
                    W_E1EC := 0;
                    PlaySfx(B15);
                    if B1B = 1 then
                    begin
                      P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                      B9 := -99;
                      B_D52C[I] := 0;
                    end;
                  end;
                $2B:
                  begin
                    I_3656 := 0;
                    I_362A := 0;
                    I_E1FC := ShortInt(A_C54C[Idx][8]);
                    Dec(I_E188, 4);
                    B_E1F0 := 0;
                    B_E1F2 := 0;
                    W_E1EC := 0;
                    PlaySfx(B15);
                  end;
                7:
                  if B9 < 0 then
                  begin
                    P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                    B_D52C[I] := 0;
                  end;
                $1F:
                  if W_E182 < $7FF then
                  begin
                    P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                    B9 := -99;
                    B_D52C[I] := 0;
                    if (B8 < 0) and (B1C <> 0) then
                      SpawnSpark(W26, W28, B1C, 0)
                    else if (B8 >= 0) and (B1D <> 0) then
                      SpawnSpark(W26, W28, B1D, 0);
                    PlaySfxPan(B15, W26 - W_C546);
                    if B3 <> 0 then NewFx2(W26, W28, B3);
                    I_363C := W28;
                  end;
              else
                if BA <> 8 then
                begin
                  P_78D8^[B20, B21] := P_78D8^[B20, B21] and $80FF;
                  B9 := -99;
                  B_D52C[I] := 0;
                  if (B8 < 0) and (B1C <> 0) then
                    SpawnSpark(W26, W28, B1C, 0)
                  else if (B8 >= 0) and (B1D <> 0) then
                    SpawnSpark(W26, W28, B1D, 0);
                  if B3 <> 0 then NewFx2(W26, W28, B3);
                  P5_31B8(A_D55C[I]);
                end;
              end;
          end;
        end;
end;

procedure P5_3DA6;
var
  U1, U2: Integer;  { keep frame size }
  PY: Integer;
  J: Integer;
  K: Integer;
  Attr: Integer;
  Over: Integer;
begin
  if W_E18A mod A_0660[Abs(I_E46C)] = 0 then Inc(W_C536);
  if W_E418 = $FA00 then
    Attr := $35
  else
    Attr := 0;
  B_3640 := W_E21C;
  Over := 0;
  if (W_E20A = $457) and (I_E188 < W_E180) then
  begin
    PY := I_E188 - A_03D8[W_E18A and $FF];
    if PY < 0 then PY := 0;
    if B_E1F1 <> 0 then
      Over := B_E471
    else
      Over := B_E470;
    QueueAnim(Over, I_E186, PY + $1D, W_E18A and $FF, I_E184 and 3, Attr);
  end
  else
    PY := I_E188;
  Inc(W_369A);
  W_369A := W_369A and 7;
  with A_367A[W_369A] do
  begin
    TX := I_E184;
    TY := PY;
  end;
  if ((B_E666 > 0) and (B_E41A = 0)) or (I_E1DC > 0) then
  begin
    QueueAnim(B_E254[30], I_E186, PY, P_78DC^[B_E254[30]].Count - 1, I_E184 and 3, 0);
    Exit;
  end;
  if (I_E1D4 = $21) and (I_E188 > W_E180) and (W_E18A and $3F = 0) then
  begin
    K := -1;
    repeat
      Inc(K);
      if K > 47 then Break;
    until B_D52C[K] = 0;
    if K <= 47 then
    begin
      K := I_E186 - SinMul(8, W_E18A shl 4 + K shl 7 + I_E188 - $1E) div 4;
      if W_E1EC > W_E40C then
      begin
        W_E1EC := 0;
        if Random(10) = 0 then
          for J := 0 to 15 do
            if B_E1F1 <> 0 then
              SpawnActor($12, K + 2 + Random(2), I_E188 - $14 + Random(10), I_E46C)
            else
              SpawnActor($12, K + 2 + Random(2), I_E188 - $14 + Random(10), I_E46C);
      end
      else if B_E1F1 <> 0 then
        SpawnActor($12, K + 8, I_E188 - $1E, I_E46C)
      else
        SpawnActor($12, K, I_E188 - $1E, I_E46C);
    end;
  end;
  if (B_E202 > 0) or (I_E1DC > 0) then
  begin
    if B_E1F2 <> 0 then
    begin
      QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, Attr);
      B_E202 := $78;
      I_3630 := 0;
    end
    else
    begin
      QueueAnim(B_E254[30], I_E186, PY, I_3630, I_E184 and 3, Attr);
      if W_E18A and 7 = 0 then Inc(I_3630);
      if P_78DC^[B_E254[30]].Count <= I_3630 then
      begin
        if B_E202 = 0 then
          I_3630 := P_78DC^[B_E254[30]].Count
        else
          B_E202 := 1;
      end
      else
        B_E202 := $78;
    end;
  end
  else if ((B_E426 <> 0) or ((I_E1F4 > 0) and (B_E1F2 = 0))) and (B_E1C2 > I_E1C8) then
  begin
    if W_E18A mod 6 < 3 then
      QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, Attr)
    else
      QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, $35);
  end
  else if W_E418 > 0 then
  begin
    if C_148A = 2 then
    begin
      with A_367A[(W_369A - 2) and 7] do
      begin
        QueueAnim(B_E253, (I_E184 + TX) shr 3, (PY + TY) shr 1, W_C536, (I_E184 + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (I_E184 + TX) shr 3, (PY + TY) shr 1 + $1D, W_E18A and $FF, (I_E184 + TX) and 3,
            Attr);
      end;
      QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, Attr);
    end
    else
    begin
      with A_367A[(W_369A - 4) and 7] do
      begin
        QueueAnim(B_E253, (I_E184 + TX) shr 3, (PY + TY) shr 1, W_C536, (I_E184 + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (I_E184 + TX) shr 3, (PY + TY) shr 1 + $1D, W_E18A and $FF, (I_E184 + TX) and 3,
            Attr);
      end;
      with A_367A[(W_369A - 2) and 7] do
      begin
        QueueAnim(B_E253, (I_E184 + TX) shr 3, (PY + TY) shr 1, W_C536, (I_E184 + TX) and 3, Attr);
        if Over <> 0 then
          QueueAnim(Over, (I_E184 + TX) shr 3, (PY + TY) shr 1 + $1D, W_E18A and $FF, (I_E184 + TX) and 3,
            Attr);
      end;
      QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, Attr);
    end;
  end
  else if (B_E478 <> 0) and not B_3645 and (I_E46C = 0) and (I_E46E = 0) then
  begin
    I_78D6 := I_E184 + W_E18A shr 1 and 1;
    QueueAnim(B_E253, I_78D6 shr 2, PY, W_C536, I_78D6 and 3, Attr);
  end
  else
    QueueAnim(B_E253, I_E186, PY, W_C536, I_E184 and 3, Attr);
  if I_E1F4 > 0 then
  begin
    Dec(I_E1F4);
    if I_E1F4 < $3C then B_E1F2 := 0;
  end;
  if (W_E418 > 0) and (W_E418 < $FA00) then
  begin
    Dec(W_E418);
    if (W_E418 = 0) and B_0A56 then DrvFn06(Rgb_E47A[0]);
  end;
  B_E426 := 0;
  if I_E1C8 < 0 then
  begin
    I_E1C8 := 0;
    if B_E202 = 0 then B_E202 := $78;
  end;
  if (Byte(W_E41C) >= 2) and (I_E212 = 0) and (I_3E4A < $3C) then
  begin
    if I_3E4A = 0 then
    begin
      if B_E202 = 0 then
      begin
        B_E202 := $78;
        I_3630 := 0;
      end;
      W_362C := $53;
      W_362E := $1E;
      S_3662 := 'TIME UP';
    end
    else if I_3E4A > 0 then
    begin
      Str(I_3E4A, S_3662);
      if Length(S_3662) = 1 then S_3662 := '0' + S_3662;
      W_362C := 10;
      W_362E := $FF;
    end;
  end;
  if B_E202 > 0 then
  begin
    Dec(B_E202);
    if B_3619 then Inc(I_E188);
    if I_E188 > $7FF then
    begin
      B_E202 := 0;
      I_E188 := $7FF;
    end;
    if B_E202 = 0 then
    begin
      Dec(I_E1C6);
      if I_E1C6 < 0 then
      begin
        B_E41A := 0;
        B_E666 := $2D;
        W_E20A := 0;
        FillBytes(Buf6308, $300, 0);
        StartFade(@Buf6308, @PalA, $1F);
      end
      else
      begin
        if B_0A54 and not B_0A52 then B_E1FE := 1;
        if (W_E418 > 0) and B_0A56 then DrvFn06(Rgb_E47A[0]);
        ClearActors;
        P5_2BAC(I_E1D4, W_E1D6);
        MoveBytes(B_E2AC, B_E254, $58);
        I_E192 := 0;
        W_E204 := 0;
        FillBytes(B_3006, $600, 0);
        B_E414 := 0;
        I_E416 := $0F;
        W_E182 := I_E17E;
        I_363C := W_E182;
        I_E1C8 := B_E1C2;
        W_E418 := 0;
        I_E208 := 0;
        if W_E20A = $457 then W_E20A := 0;
        I_E456 := 0;
        W_E178 := 0;
        I_E1CA := 0;
        I_362A := 0;
        B_E1F1 := 1;
        W_E22E := W_365A;
        W_362C := $FFE2;
        S_3662 := '';
        B_E448 := 0;
        W_E1EC := 0;
        FillChar(A_E234, $10, 0);
        B_E42C := 0;
        LoadPortrait(0);
        if B_E42E = 1 then
          P5_2CC4($1F, $3F, 0, 0)
        else
        begin
          FillBytes(Buf6308, $300, 0);
          StartFade(@Buf6308, @PalA, $1F);
        end;
        I_E1DC := $1F;
        I_3E4A := W_E17A;
      end;
    end;
  end;
end;

procedure P5_4682(X, Y: Integer);
label
  Spawn;
var
  Ev: Byte;
  I: Integer;
  U1, U2, U3, U4: Integer;
begin
  if (X < 0) or (X > $FF) or (Y < 0) or (Y > $3F) then Exit;
  Ev := Hi(P_78D8^[X][Y]) and $7F;
  if (Ev = 0) or (Ev >= $7A) then Exit;
  with EventRec(A_C54C[Ev]) do
  begin
    if (A_C54C[Ev][0] = 3) and (Byte(W_E41C) = 0) then
      goto Spawn
    else if (A_C54C[Ev][0] = 4) and (Byte(W_E41C) = 1) then
      goto Spawn
    else if (Byte(W_E41C) < 2) and (A_C54C[Ev][0] = 5) then
      goto Spawn
    else if A_C54C[Ev][0] > Byte(W_E41C) then Exit;
  Spawn:
    if A_C54C[Ev][4] in [$19, $25..$26, $28, $2D] then Exit;
  end;
  if P_78E0^[X][Y] <> 0 then Exit;
  I := -1;
  repeat
    Inc(I);
    if I > $2F then Break;
  until B_D52C[I] = 0;
  if I > $2F then Exit;
  P_78E0^[X][Y] := 1;
  B_D52C[I] := 1;
  MoveBytes(A_C54C[Ev], A_D55C[I], 32);
  with A_D55C[I] do
    if B4 = $15 then
    begin
      I := -1;
      repeat
        Inc(I);
      until (B_8E00[I] = 0) or (I > $F);
      if I > $F then
      begin
        P_78E0^[X][Y] := 0;
        B_D52C[I] := 0;
        Exit;
      end;
      B_8E00[I] := 1;
      B1A := P_78D8^[X][Y] and $FF;
      A_8E10[I] := A_89E6[B1A];
      A_89E6[I + $F0] := A_89E6[B1A];
      P_78D8^[X][Y] := (I + $F0) + (P_78D8^[X][Y] and $FF00);
      MoveBytes(A_80E6[B1A], A_80E6[I + $F0], 8);
      W22 := X shl 3;
      W24 := Y shl 5;
      W26 := W22;
      W28 := W24;
      B20 := X;
      B21 := Y;
      B1B := I;
    end
    else if B4 = $1C then
    begin
      W26 := X shl 3;
      W28 := Y shl 5 + $20 - P_78DC^[B5].Unk5;
      B20 := X;
      B21 := Y;
      W22 := X shl 3;
      W24 := Y shl 5;
      StartBridge(I);
    end
    else
    begin
      I_E1E2 := I;
      B7 := Random(31);
      I := P_78DC^[B5].Frames[B7 mod P_78DC^[B5].Count];
      W22 := X shl 3;
      W24 := Y shl 5;
      W26 := W22;
      W28 := W24 + $20 - P_78DC^[B5].Unk5;
      B20 := X;
      B21 := Y;
    end;
end;

procedure P5_4A82;
var
  X, Y: Integer;
begin
  W_3636 := W_C546 shr 3;
  W_3638 := I_C548 shr 5;
  for X := W_3636 - 4 to W_3636 + $C do
    for Y := W_3638 - 2 to W_3638 + 8 do
      P5_4682(X, Y);
  W_3632 := W_3636;
  W_3634 := W_3638;
end;

procedure P5_4AF6;
var
  V, Col, Row, U: Integer;
begin
  if (W_E204 = 0) and (I_E188 > 0) then
    if (Hi(P_78D8^[(I_E184 + $A) shr 5][I_E188 shr 5]) and $7F = $7E) or
       (Hi(P_78D8^[(I_E184 + $14) shr 5][I_E188 shr 5]) and $7F = $7E) or
       (Hi(P_78D8^[(I_E184 + $14) shr 5][(I_E188 + $1B) shr 5]) and $7F = $7E) or
       (Hi(P_78D8^[(I_E184 + $A) shr 5][(I_E188 + $1B) shr 5]) and $7F = $7E) then
      Proc9_0056;
  if W_3632 <> W_3636 then
  begin
    if I_E1BA < 0 then
    begin
      V := W_3636 - 4;
      for Row := W_3638 - 2 to W_3638 + 8 do
        P5_4682(V, Row);
    end
    else if I_E1BA > 0 then
    begin
      V := W_3636 + $C;
      for Row := W_3638 - 2 to W_3638 + 8 do
        P5_4682(V, Row);
    end;
    W_3632 := W_3636;
  end;
  if W_3634 <> W_3638 then
  begin
    if I_E1BC < 0 then
    begin
      V := W_3638 - 2;
      for Col := W_3636 - 4 to W_3636 + $C do
        P5_4682(Col, V);
    end
    else if I_E1BC > 0 then
    begin
      V := W_3638 + 8;
      for Col := W_3636 - 4 to W_3636 + $C do
        P5_4682(Col, V);
    end;
    W_3634 := W_3638;
  end;
end;

procedure P5_4CD7;
var
  X, Y, U, I, N, Anim: Integer;
begin
  if W_E204 > 0 then
  begin
    B_3606 := (B_3606 + 1) and $FF;
    Dec(W_E204);
    if B_0A54 and ((W_E204 = $78) or (W_E204 = $3C)) and (W_E206 > 0) and (I_E1F4 = 0) then
      PlaySfx(W_E206);
    if I_E1F4 = 0 then
      with B_3006[B_3606] do
      begin
        B1 := $F;
        W2 := I_E186;
        W4 := I_E188;
        B0 := B_3606 * $43;
      end;
    N := $FF;
    for I := 0 to N do
      with B_3006[I] do
        if B1 > 0 then
        begin
          Dec(B1);
          B0 := (B0 + 1) and $FF;
          if W_E21C < $7F then
            with A_E66A[W_E21C] do
            begin
              SprNo := B_E662 + B1 shr 2;
              PosX := B_A2EA[SprNo] + (W2 + A_03D8[B0]);
              PosY := B_A410[SprNo] + (W4 + A_02D8[B0]);
              Tag1 := (C_04D8[B0] + I_E184) and 3;
              Inc(W_E21C);
            end
          else
            Break;
        end;
  end
  else
  begin
    FillBytes(B_3006, $600, 0);
    if not ((W_E20C > 0) or (I_E456 > 0)) then Exit;
    if I_E456 > 0 then
    begin
      Anim := B_E454;
      W_E20C := 0;
    end
    else
      Anim := B_E20E;
    if I_E46C = 0 then
      if B_E1F1 <> 0 then
        Inc(W_364A, 2)
      else
        Dec(W_364A, 2)
    else
      Inc(W_364A, I_E46C);
    if I_E456 >= 4 then
    begin
      I_E456 := 4;
      X := A_05D8[(W_364A + $20) and $7F] + I_E184;
      Y := A_05D8[W_364A and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $60) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $40) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $20 + $20) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $20) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $20 + $60) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $20 + $40) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
    end
    else if I_E456 = 3 then
    begin
      X := A_05D8[(W_364A + $20) and $7F] + I_E184;
      Y := A_05D8[W_364A and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $20 + $2A) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $2A) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $20 + $55) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $55) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
    end
    else if (I_E456 = 2) or (W_E20C > 0) then
    begin
      X := A_05D8[(W_364A + $20) and $7F] + I_E184;
      Y := A_05D8[W_364A and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
      X := A_05D8[(W_364A + $60) and $7F] + I_E184;
      Y := A_05D8[(W_364A + $40) and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
    end
    else
    begin
      X := A_05D8[(W_364A + $20) and $7F] + I_E184;
      Y := A_05D8[W_364A and $7F] + I_E188;
      QueueAnim(Anim, X shr 2, Y, W_E18A shr 2, X and 3, 0);
    end;
  end;
end;

procedure P5_524C;
var
  Spr, Xm, X1, Y1, X2, Y2, U1, Y3, U2: Integer;
  Ofs: Word;
begin
  if I_E208 < 0 then
  begin
    Dec(I_E208);
    if I_E208 < -$3C then I_E208 := 0;
  end;
  W_E1F6 := (W_E1F6 + 1) and $1F;
  Ofs := ((W_E1F6 and $1F) shl 2) + $F000;
  X1 := MemW[segscr[1]: Ofs];
  Y1 := MemW[segscr[1]: Ofs + 2] - $1E;
  Ofs := (((W_E1F6 + 1) and $1F) shl 2) + $F000;
  X2 := MemW[segscr[1]: Ofs];
  Ofs := (((W_E1F6 - 8) and $1F) shl 2) + $F002;
  Y2 := MemW[segscr[1]: Ofs] - $1E;
  Ofs := (((W_E1F6 - 4) and $1F) shl 2) + $F000;
  Y3 := MemW[segscr[1]: Ofs + 2] - $1E;
  I_E1FA := (Y1 + Y2 + Y3) div 3;
  X1 := (X1 + X2) div 2;
  Dec(I_E1FA, A_03D8[W_E18A and $FF]);
  Xm := A_03D8[(W_E18A + $40) and $FF] + X1;
  I_E1F8 := Xm shr 2;
  if W_E418 = $FA00 then
    Spr := $35
  else
    Spr := 0;
  if I_E1FA + $14 > W_E180 then I_E1FA := W_E180 - $14;
  if I_E208 < 0 then
    if W_E18A and 3 < 2 then
      QueueAnim(B_E472, I_E1F8, I_E1FA, W_C536, Xm and 3, $35)
    else
      QueueAnim(B_E472, I_E1F8, I_E1FA, W_C536, Xm and 3, Spr)
  else if B_E1F1 <> 0 then
    QueueAnim(B_E473, I_E1F8, I_E1FA, W_C536, Xm and 3, Spr)
  else
    QueueAnim(B_E472, I_E1F8, I_E1FA, W_C536, Xm and 3, Spr);
  Ofs := (W_E1F6 shl 2) + $F000;
  MemW[segscr[1]: Ofs] := I_E184;
  Inc(Ofs, 2);
  if B_E41E <> 0 then
    MemW[segscr[1]: Ofs] := I_E188 + $A
  else
    MemW[segscr[1]: Ofs] := I_E188;
end;

procedure P5_547A;
var
  U1: Longint;
  U2: Byte;
  S: string[10];
  Changed: Boolean;
begin
  B_365C := 1;
  Changed := False;
  W_E24A := W_E21C - 1;
  Inc(I_E1A8);
  Inc(W_E1AA);
  if W_E1AA > 2 then
  begin
    W_E1AA := 0;
    if I_E1AC > 0 then
    begin
      if I_E1AC > $32 then
      begin
        Dec(I_E1AC, 10);
        Inc(L_E18C, 10);
      end
      else
      begin
        Dec(I_E1AC);
        Inc(L_E18C);
      end;
      Changed := True;
    end;
    if I_E19C < I_E1A2 then
    begin
      if I_E1A2 - 5 > I_E19C then
        Inc(I_E19C, 5)
      else
        Inc(I_E19C);
      Changed := True;
    end;
    if I_E19E < I_E1A4 then
    begin
      if I_E1A4 - 5 > I_E19E then
        Inc(I_E19E, 5)
      else
        Inc(I_E19E);
      Changed := True;
    end;
    if I_E1A6 > 0 then
    begin
      if I_E1A6 > $32 then
      begin
        Dec(I_E1A6, 10);
        Inc(L_E18C, 10);
      end
      else
      begin
        Dec(I_E1A6);
        Inc(L_E18C);
      end;
      Changed := True;
    end;
    if not Changed and (I_E1A8 > $B4) then
    begin
      I_E212 := 3;
      B_E666 := $28;
      if B_E448 <> 0 then
      begin
        B_E41A := 9;
        PlaySfx(B_E445);
        FillBytes(Buf6308, $300, 0);
      end
      else
      begin
        PlaySfx(B_E442);
        FillBytes(Buf6308, $300, 0);
        B_E41A := 2;
      end;
      StartFade(@Buf6308, @PalA, $1F);
      Exit;
    end;
  end;
  if Changed then PlaySfx(B_E441);
  Str(I_E1AC:0, S);
  P5_2705($11E, $2C, S);
  Str(I_E1A2:0, S);
  P5_2705($136, $40, S + '%');
  Str(I_E1A4:0, S);
  P5_2705($136, $54, S + '%');
  Str(I_E1A6:0, S);
  P5_2705($11E, $68, S);
  if L_E18C = 0 then
    P5_2705($11E, $90, '0')
  else
  begin
    Str(L_E18C:6, S);
    P5_2705($11E, $90, S + '0');
  end;
  SelectAllPlanes;
end;

procedure P5_56E6;
begin
  B_365C := 0;
  W_E24A := W_E21C - 1;
  if MacroNo > 0 then
  begin
    P5_2534(10, 'DEMO');
    B_365C := 1;
  end
  else if Integer(W_362C) > -$14 then
    if W_362E = $FF then
    begin
      P5_2534(W_362C, S_3662);
      B_365C := 1;
    end
    else
    begin
      B_365C := 1;
      Dec(W_362E, B_E200);
      if Integer(W_362E) < 0 then Inc(W_362C, W_362E);
      P5_2534(W_362C, S_3662);
      if Integer(W_362C) < -$13 then W_362C := $FFEC;
    end
  else if W_3654 = 1 then
  begin
    P5_2534($1E, 'PAUSE');
    B_365C := 1;
  end;
  if B_365C = 0 then W_E24A := W_E21C - 1;
  SelectAllPlanes;
end;

procedure P5_5791;
begin
  if I_E1AC > 0 then
  begin
    Inc(L_E18C, I_E1AC);
    I_E1AC := 0;
  end;
  if I_E19C < I_E1A2 then I_E19C := I_E1A2;
  if I_E19E < I_E1A4 then I_E19E := I_E1A4;
  if I_E1A6 > 0 then
  begin
    Inc(L_E18C, I_E1A6);
    I_E1A6 := 0;
  end;
  I_E212 := 3;
  B_E666 := $28;
  if B_E448 <> 0 then
  begin
    B_E41A := 9;
    PlaySfx(B_E445);
  end
  else
    B_E41A := 2;
  FillBytes(Buf6308, $300, 0);
  StartFade(@Buf6308, @PalA, $1F);
  PlaySfx(B_E442);
end;

procedure P5_585E;
var
  U: Integer;
  S: string[10];
begin
  P5_2903(10, $28, 'Time ');
  P5_2903(10, $3C, 'enemies');
  P5_2903(10, $50, 'items');
  P5_2903(10, $64, 'perfect');
  P5_2903(10, $8C, 'score');
  if I_E212 = 3 then
  begin
    P5_2A2A($11E, $2C, '0');
    Str(I_E1A2:0, S);
    P5_2A2A($136, $40, S + '%');
    Str(I_E1A4:0, S);
    P5_2A2A($136, $54, S + '%');
    P5_2A2A($11E, $68, '0');
    if L_E18C = 0 then
      P5_2A2A($11E, $90, '0')
    else
    begin
      Str(L_E18C:6, S);
      P5_2A2A($11E, $90, S + '0');
    end;
  end;
  SelectAllPlanes;
end;

procedure RenderFrame;
var
  I: Word;
  Spare1, Spare2, Spare3: Integer; { unreferenced, keeps frame size }
  N: Integer;
  List: array[0..63] of Integer;
begin
  if (C_148A = 2) and (B_E429 = 1) then
    with A_E66A[W_E21C] do
    begin
      SprNo := B_E42A + (W_C544 and 3);
      PosX := W_C546 + $40;
      PosY := I_C548 + $14;
      Tag1 := $FF;
      Inc(W_E21C);
    end;
  P5_4CD7;
  if I_E208 <> 0 then P5_524C;
  if I_E192 > 0 then
  begin
    if (B_E196 = 0) and (B_DD3C[W_E194] > 1) then B_E196 := 1;
    if B_E196 > 0 then
    begin
      QueueAnim(B_E410, W_C546 + $46, I_C548 + $8C - I_E192, B_E196, W_C544 and 3, $80);
      Inc(B_E196);
      if P_78DC^[B_E410].Count < B_E196 then B_E196 := 0;
    end
    else
      QueueAnim(B_E410, W_C546 + $46, I_C548 + $8C - I_E192, 0, W_C544 and 3, $80);
  end;
  B_365C := 0;
  if I_E212 = 2 then
    P5_547A
  else
  begin
    W_E24A := W_E21C - 1;
    P5_56E6;
  end;
  I_E1BE := $50 - Byte(W_C544 and 3 = 0);
  I_E1C0 := $51 - Byte(W_C544 and 3 = 0);
  Dec(W_E21C);
  SetWriteMode0;
  SelectAllPlanes;
  if B_E200 = 0 then
  begin
    if B_3658 <> 0 then
    begin
      if I_EA6C <> -1 then
        for I := 0 to I_EA6C do P5_0384(1, I);
      I_EA6C := -1;
    end;
    if I_EA6A <> -1 then
      for I := 0 to I_EA6A do P5_0384(0, I);
    I_EA6A := W_E21C;
  end
  else
  begin
    if B_3658 <> 0 then
    begin
      if I_EA6A <> -1 then
        for I := 0 to I_EA6A do P5_0384(0, I);
      I_EA6A := -1;
    end;
    if I_EA6C <> -1 then
      for I := 0 to I_EA6C do P5_0384(1, I);
    I_EA6C := W_E21C;
  end;
  if W_E21C <> $FFFF then
  begin
    for I := 0 to W_E21C do P5_04BC(I);
    if I_E192 > 0 then P5_0693(W_E21C + 1);
    N := 0;
    for I := 0 to W_E24A do
      if A_E66A[I].Tag2 and $80 = 0 then
        P5_18C3(I)
      else
      begin
        List[N] := I;
        Inc(N);
      end;
    if N > 0 then
      for I := 0 to N - 1 do P5_18C3(List[I]);
    SetWriteMode1;
    if (Test8086 <> 2) or (C_148A <> 0) then
      for I := 0 to W_E24A do
        if A_E66A[I].Tag2 and $80 = 0 then P5_1499(I);
    if B_365C <> 0 then
    begin
      SetWriteMode0;
      for I := W_E24A + 1 to W_E21C do P5_18C3(I);
      SetWriteMode1;
    end;
    if I_E192 > 0 then
    begin
      Inc(W_E21C);
      P5_075F;
      if B_E200 = 0 then Inc(I_EA6A) else Inc(I_EA6C);
    end;
  end
  else
    SetWriteMode1;
end;

procedure CheckPlayerTiles;
var
  Spare: array[1..22] of Integer; { unreferenced, keeps frame size }
begin
  B_3620 := CellFree(I_E186 + 3, I_E188 + $1F) and CellFree(I_E186 + 3, I_E188 + $28);
  B_3621 := CellFree(I_E186 + 5, I_E188 + $1F) and CellFree(I_E186 + 5, I_E188 + $28);
  B_3619 := CellFree(I_E186 + 3, I_E188 + $1F) and (not B_E1DE) and (B_E430 = 0) and
    CellFree(I_E186 + 5, I_E188 + $1F);
  B_361E := B_3619 and CellFree(I_E186 + 3, I_E188 + $22) and CellFree(I_E186 + 5, I_E188 + $22);
  B_361A := B_3619 and CellFree(I_E186 + 3, I_E188 + $28) and CellFree(I_E186 + 5, I_E188 + $28);
  B_3618 := CellFree(I_E186 + 5, I_E188) and CellFree(I_E186 + 3, I_E188);
  B_3642 := False;
  if I_E188 > 0 then
    if ((Hi(P_78D8^[I_E186 shr 3, I_E188 shr 5]) and $7F) = $7A) or
       ((Hi(P_78D8^[(I_E186 + 7) shr 3, I_E188 shr 5]) and $7F) = $7A) or
       ((Hi(P_78D8^[I_E186 shr 3, (I_E188 + $1E) shr 5]) and $7F) = $7A) or
       ((Hi(P_78D8^[(I_E186 + 7) shr 3, (I_E188 + $1E) shr 5]) and $7F) = $7A) then
    begin
      B_3618 := True;
      B_3642 := True;
    end;
  W_E432 := Hi(P_78D8^[(I_E186 + 3) shr 3, (I_E188 + $13) shr 5]) and $7F;
  with EventRec(A_C54C[W_E432]) do
    if (not B_3619 and (Code = $1C)) or (Code = $20) or (Kind = $25) or (Kind = $26) then
    begin
      W_E1EC := 0;
      if B_E431 = 0 then
      begin
        W_E438 := W_E18A;
        if B_E1F1 <> 0 then
          PlaySfxPan(A_C54C[W_E432][$15], $14)
        else
          PlaySfxPan(A_C54C[W_E432][$15], $3C);
        B_E431 := 1;
      end
      else if (W_E18A and $1F) = (W_E438 and $1F) then
      begin
        if B_E1F1 <> 0 then
          PlaySfxPan(A_C54C[W_E432][$15], $14)
        else
          PlaySfxPan(A_C54C[W_E432][$15], $3C);
      end;
      I_E434 := ShortInt(E7[8]);
      if E11[$17] = 1 then
        I_E436 := -E11[$16]
      else
        I_E436 := E11[$16];
      if ((Kind = $25) or (Kind = $26)) and (I_E434 = 0) then
      begin
        I_E184 := (I_E184 + $10) and $FFE0;
        I_E186 := I_E184 shr 2;
      end;
      W_E43A := E11[$18];
    end
    else
    begin
      if (B_E431 <> 0) and (I_E436 < 0) then
      begin
        B_3618 := True;
        B_E1F0 := 0;
        I_E46E := I_E436 shl 2;
      end;
      B_E431 := 0;
    end;
end;

procedure ScrollBy;
begin
  I_E1BA := I_3612;
  I_E1BC := I_3614;
  B_3658 := 0;
  B_C538 := 0;
  B_3644 := 0;
  if I_3614 > 0 then
  begin
    while (I_3614 > 0) and (I_C548 <= $758) do
    begin
      Inc(I_C548);
      Inc(W_8E50, $54);
      if W_8E50 > $4590 then
      begin
        B_3658 := 1;
        Dec(W_8E50, $3ABC);
      end;
      P_E4AA;
      Dec(I_3614);
    end;
    B_C538 := 1;
  end
  else if I_3614 < 0 then
  begin
    while (I_3614 < 0) and (I_C548 > 0) do
    begin
      Dec(I_C548);
      Dec(W_8E50, $54);
      if W_8E50 < $AD4 then
      begin
        B_3658 := 2;
        Inc(W_8E50, $3ABC);
      end;
      P_E4A6;
      Inc(I_3614);
    end;
    B_C538 := 1;
  end;
  if I_3612 < 0 then
  begin
    while (I_3612 < 0) and (W_C544 > 0) do
    begin
      if W_C544 and 3 = 0 then
      begin
        Dec(W_8E50);
        if W_8E50 < $AD4 then
        begin
          if B_3658 = 0 then B_3658 := 2 else B_3658 := 0;
          Inc(W_8E50, $3ABC);
        end;
        Dec(W_C546);
        P_E49E;
      end;
      Dec(W_C544);
      Inc(I_3612);
    end;
  end
  else if I_3612 > 0 then
  begin
    while (I_3612 > 0) and (W_C546 < $7AB) do
    begin
      if W_C544 and 3 = 3 then
      begin
        Inc(W_8E50);
        if W_8E50 > $4590 then
        begin
          if B_3658 = 0 then B_3658 := 1 else B_3658 := 0;
          Dec(W_8E50, $3ABC);
        end;
        P_E4A2;
        Inc(W_C546);
      end;
      Inc(W_C544);
      Dec(I_3612);
    end;
  end;
  Dec(I_E1BA, I_3612);
  Dec(I_E1BC, I_3614);
  if B_3658 <> 0 then B_E200 := Byte(B_E200 = 0);
end;

procedure CheatInput;
var
  Count: Integer;
  I: Word;
  Found: Integer;
  S: string[20];
  Armed: Boolean;
begin
  asm
    jmp @1
    db 'Hiya cheatfinders! have fun with this'
  @1:
  end;
  FillChar(Keys, SizeOf(Keys), 0);
  if LastKey <> $E then LastKey := 0;
  I_3E4E := I_3E48;
  I_3E4C := I_3E4A;
  Found := -1;
  S := '';
  Armed := False;
  repeat
    if not Armed then
    begin
      if LastKey = $E then
      begin
        Armed := True;
        LastKey := 0;
      end
      else if LastKey <> 0 then
        Break;
    end
    else
    begin
      if Length(S) > 10 then Break;
      if (LastKey > 1) and (LastKey <> $1C) and (LastKey <> $39) then
      begin
        S := S + Chr(LastKey);
        for I := 0 to 15 do
          if S = CheatKeys[I] then Found := I;
        LastKey := 0;
      end
      else
        case LastKey of
          1, $1C, $39: Break;
        end;
    end;
  until ButtonsChanged or (Found <> -1);
  if Found <> -1 then
  begin
  B_E216 := 1;
  case Found of
    0: { GUNHED }
      begin
        I_E416 := 6;
        B_E414 := 1;
        A_E234[1] := $64;
        A_E234[2] := $64;
        A_E234[3] := $64;
        A_E234[5] := 5;
        B_E42C := 1;
        W_362C := $53;
        W_362E := $1E;
        S_3662 := 'BIG GUN';
        P5_2CC4($F, 0, $3F, 0);
        I_363A := $F;
      end;
    4: { DARCY }
      case W_E20C of
        0:
          if I_E456 > 0 then
            I_E456 := 0
          else
            W_E20C := $457;
        $457:
          begin
            I_E456 := 4;
            W_E20C := 0;
          end;
      else
        W_E20C := 0;
      end;
    5: { DOOM }
      begin
        P5_2CC4($1F, $3F, 0, 0);
        I_363A := $1F;
        asm
          mov si, offset A_C54C
          add si, 20h
          mov cx, 7Eh
          cld
        @2:
          mov byte ptr [si+0Fh], 0
          mov al, [si+9]
          and al, al
          jle @3
          add al, 0Ah
          mov [si+9], al
        @3:
          add si, 20h
          dec cx
          jne @2
        end;
      end;
    6: Halt; { KEN }
    7: { HOOKER }
      begin
        PlaySfx(B_E445);
        B_E448 := 1;
        P5_2CC4($F, $3F, $3F, 0);
        I_363A := $A;
      end;
    8: { MARK }
      begin
        Inc(I_E1C6);
        B_E202 := $78;
        I_3630 := 0;
      end;
    9: { BAD }
      if I_E208 = 0 then
      begin
        I_E208 := $457;
        W_E1F6 := 0;
        for I := 0 to $1F do
        begin
          MemW[segscr[1]: I * 4 + $F000] := I_E184;
          MemW[segscr[1]: I * 4 + $F002] := I_E188 + ($1F - I) * 2;
        end;
      end
      else
        I_E208 := 0;
    $A: { LAMER }
      if B_E666 = 0 then
      begin
        B_E41A := 6;
        B_E666 := $32;
        FillBytes(Buf6308, $300, 0);
        StartFade(@Buf6308, @PalA, $F);
      end;
    $B: { HOCUS }
      begin
        I := 0;
        repeat
          I_3626 := Random($FF);
          I_3628 := Random($3C);
          Inc(I);
        until (I > $3E8) or ((Hi(P_78D8^[I_3626, I_3628]) and $7F) = 1);
        if I < $3E8 then
        begin
          W_362C := $53;
          W_362E := $1E;
          S_3662 := 'ABRACADABRA';
          I_363A := $F;
          P5_2CC4($F, 0, $3F, $3F);
          B_3622 := True;
          I_3626 := I_3626 shl 5;
          I_3628 := I_3628 shl 5;
        end;
      end;
    3: { CSTRIKE }
      if W_E20A = $457 then
      begin
        W_E20A := 0;
        if B_E1F1 <> 0 then
          NewFx3(I_E186, I_E188 + $1D, 1, 1, B_E471)
        else
          NewFx3(I_E186, I_E188 + $1D, -1, 1, B_E470);
      end
      else
      begin
        P5_2CC4($F, 0, $3F, 0);
        I_363A := $F;
        if W_E20A = 0 then W_E20A := $457;
      end;
    1: { BOUF }
      begin
        I_E1C8 := B_E1C2;
        I_E1F4 := 0;
        if W_E204 = 0 then
        begin
          W_E204 := $1770;
          P5_2CC4($F, 0, $3F, 0);
          I_363A := $F;
        end
        else
          W_E204 := 0;
      end;
    2: { SABLE }
      if W_E418 = 0 then
      begin
        P5_2CC4($F, 0, $3F, $3F);
        I_363A := $F;
        W_E418 := $FA00;
        if B_0A56 then DrvFn06(Rgb_E47A[2]);
      end
      else
      begin
        W_E418 := 0;
        if B_0A56 then DrvFn06(Rgb_E47A[0]);
      end;
    $C: { CHECK }
      begin
        SetWriteMode0;
        SelectAllPlanes;
        DrawWord(0, 5, MaxAvail div $400);
        DrawWord($3F0, 5, I_E184);
        DrawWord($3FA, 5, I_E188);
        DrawWord($404, 5, I_E4AE);
        Count := 0;
        for I := 0 to 15 do
          if B_8E00[I] <> 0 then Inc(Count);
        DrawWord($7E0, 5, Count);
        SetWriteMode1;
      end;
    $D: { ARJAN }
      begin
        W_362C := $53;
        W_362E := $1E;
        S_3662 := 'HAHAHA';
        I_E466 := $3E8;
        Inc(L_E18C, $2710);
      end;
    $E: ShowGreetings; { GREETZ }
    $F: { TIM }
      begin
        W_362C := $53;
        W_362E := $1E;
        S_3662 := 'AWESOME';
        Dec(W_E22E);
      end;
  end;
  end;
  FillChar(Keys, SizeOf(Keys), 0);
  I_3E48 := I_3E4E;
  I_3E4A := I_3E4C;
end;

procedure P5_6828;
{ The in-level main loop: level setup, then one frame per pass (input, macro record/playback, menus, player
  movement and animation, camera, actors, display flip) until B_E666 passes $40. }
var
  Shot, I: Integer;
  Unused: array[1..8] of Byte; { keeps frame layout: bp-5..bp-0C never referenced }
  JoyB, Code: Byte;
begin
  StartSong;
  if B_0A54 and not B_0A52 then B_E1FE := 1;
  SetBorderColor($1F);
  InitStatus;
  FillBytes(B_78E6, $7FF, $7F);
  P_E49E := P6_11B0;
  P_E4A2 := P6_1168;
  P_E4A6 := P6_135D;
  P_E4AA := P6_1395;
  if B_E428 = 1 then
  begin
    FillBytes(B_78E6, $7FF, $7F);
    P_E49E := P6_0CA1;
    P_E4A2 := P6_0C59;
    P_E4A6 := P6_0F68;
    P_E4AA := P6_0FA0;
  end
  else if B_E428 = 2 then
  begin
    for I := 0 to $7FF do
      B_78E6[I] := (I shr 1) mod 100 + $9C;
    P_E49E := P6_1761;
    P_E4A2 := P6_1719;
    P_E4A6 := P6_1A51;
    P_E4AA := P6_1A91;
  end
  else if B_E428 in [3..7, 11] then
  begin
    for I := 0 to W_E17C do
      B_78E6[I] := (I shr 1) mod 100 + $9C;
    for I := W_E17C to $7FF do
      B_78E6[I] := $7F;
    P_E49E := P6_1E82;
    P_E4A2 := P6_1E30;
    P_E4A6 := P6_2184;
    P_E4AA := P6_21C9;
  end;
  if B_0A54 and not B_0A52 then
  begin
    B_E21B := B_0A4C;
    B_E21A := B_0A4E;
    if B_0A56 then DrvFn06(Rgb_E47A[0]);
  end
  else
    B_0A56 := False;
  B_E448 := 0;
  I_E1CA := 0;
  W_E418 := 0;
  W_365A := W_E22E;
  W_E1EC := 0;
  B_E666 := 0;
  B_E426 := 0;
  B_E430 := 0;
  I_E46E := 0;
  I_E46C := 0;
  I_E212 := 0;
  Button1 := False;
  Button2 := False;
  Button3 := False;
  Button4 := False;
  LoadPortrait(B_E42C);
  P5_4A82;
  FillChar(Keys, $60, 0);
  I_3656 := 0;
  I_363C := W_E182;
  I_E452 := $21;
  FillBytes(A_3608, 4, 0);
  FillBytes(A_360C, 4, 0);
  RandSeed := 0;
  I_3610 := 0;
  W_3654 := 0;
  I_E1AC := 0;
  W_E18A := 0;
  I_E1DC := 0;
  I_363A := 0;
  W_E178 := 0;
  I_E468 := 0;
  I_E46A := 0;
  I_E1FC := 0;
  B_E231 := False;
  W_E19A := 0;
  B_E1F1 := 1;
  B_E210 := 0;
  B_3622 := False;
  W_E424 := 0;
  B_E422 := 0;
  case Byte(W_E41C) of
    0:
      begin
        C_14C8 := 8;
        C_14CA := 7;
        UseUnchain := False;
        B_E1C2 := $20;
        W_E17A := $258;
      end;
    1:
      begin
        C_14C8 := $A;
        C_14CA := 8;
        UseUnchain := False;
        B_E1C2 := $18;
        W_E17A := $1E0;
      end;
  else
    C_14C8 := $C;
    C_14CA := 8;
    B_E1C2 := $10;
    if Byte(W_E41C) = 2 then W_E17A := $168 else W_E17A := $F0;
  end;
  I_3E4A := W_E17A;
  if B_E1C2 < I_E1C8 then I_E1C8 := B_E1C2;
  if JoyOn = True then PollJoystick;
  B_E230 := False;
  B_E231 := False;
  B_E232 := False;
  if MacroNo <= 0 then
  begin
    W_362C := $53;
    W_362E := $1E;
    S_3662 := 'GET READY';
  end;
  B_E44E := B_E42C;
  B_E1F2 := 0;
  B_E1FE := 0;
  repeat
    if I_E1DC > 0 then
    begin
      Dec(I_E1DC);
      if I_E1DC = 0 then
      begin
        I_E184 := I_E222;
        I_E186 := I_E184 shr 2;
        I_E188 := I_E224;
        W_C544 := W_E226;
        W_C546 := W_C544 shr 2;
        I_C548 := I_E228;
        I_E468 := 0;
        I_E46A := 0;
        P6_0974(False);
        P5_4A82;
        FadeOn := True;
        B_C538 := 1;
        P6_0002;
        FillBytes(Buf6308, $300, 0);
        StartFade(@PalA, @Buf6308, $1F);
        I_3E4A := W_E17A;
        W_E204 := $78;
        I_E1F4 := $79;
        B_E1FE := 0;
      end;
    end
    else if I_363A > 0 then
    begin
      Dec(I_363A);
      if I_363A = 0 then
      begin
        if B_3622 then
        begin
          I_E184 := I_3626;
          I_E186 := I_E184 shr 2;
          I_E188 := I_3628;
          W_C544 := I_E184 - $92;
          W_C546 := W_C544 shr 2;
          I_C548 := I_E188 - $4E;
          FadeOn := True;
          P6_0974(False);
          P5_4A82;
          B_3622 := False;
          W_E204 := $78;
          I_E1F4 := $79;
        end;
        B_C538 := 1;
        P6_0002;
        StartFade(@PalA, @Buf6308, $1F);
        B_E1FE := 0;
      end;
    end;
    if I_363C > W_E182 then
    begin
      Inc(W_E182);
      if I_363C > W_E182 then Inc(W_E182);
    end
    else if I_363C < W_E182 then
    begin
      Dec(W_E182);
      if I_363C < W_E182 then Dec(W_E182);
    end;
    CheckPlayerTiles;
    B_3645 := False;
    B_E41E := 0;
    B_364C := False;
    if (B_E1F2 <> 0) and (W_E20A > 0) and (I_E1F4 < $3C) then B_E1F2 := 0;
    if (B_E1F2 = 0) and (B_E202 <= 0) then
    begin
      if (W_E18A and 3) = 1 then
      begin
        if MacroNo > 0 then
        begin
          Code := MacroBuf[MacroState];
          Inc(MacroState);
          JoyDirX := (Code and 3) - 1;
          JoyDirY := ((Code shr 2) and 3) - 1;
          B_E230 := (Code and $10) = $10;
          B_E232 := (Code and $20) = $20;
          B_E231 := (Code and $40) = $40;
          if (Code and $80) = $80 then
          begin
            B_E666 := $32;
            MacroNo := 0;
            FillBytes(Buf6308, $300, 0);
            StartFade(@Buf6308, @PalA, $F);
            I_E1C6 := 0;
          end;
        end
        else if JoyOn = True then
        begin
          PollJoystick;
          if ButtonDown($10) then
          begin
            if not Button1 then
            begin
              B_E230 := True;
              Button1 := True;
            end;
          end
          else
          begin
            B_E230 := False;
            Button1 := False;
          end;
          if ButtonDown($20) then
          begin
            if not Button2 then
            begin
              B_E231 := True;
              Button2 := True;
            end;
          end
          else
          begin
            Button2 := False;
            B_E231 := False;
          end;
          if ((B_C53A = 0) and B_E230 and (JoyDirY = -1)) or ButtonDown($40) then
          begin
            I_3656 := 0;
            I_362A := 0;
            if not Button3 then
            begin
              B_E230 := False;
              B_E232 := True;
              Button3 := True;
            end;
          end
          else
          begin
            Button3 := False;
            B_E232 := False;
          end;
          if MacroNo <= -1 then
          begin
            JoyB := JoyDirX + 1;
            Code := JoyB;
            JoyB := JoyDirY + 1;
            Code := Code + JoyB shl 2;
            if B_E230 then Code := Code + $10;
            if B_E232 then Code := Code + $20;
            if B_E231 then Code := Code + $40;
            if (B_E666 > 0) or (Word(MacroState) >= $3FF) then
            begin
              Code := Code + $80;
              MacroBuf[MacroState] := Code;
              Inc(MacroState);
              W_E44A := $FFFF;
              SaveMacro(-MacroNo);
              Write(#7);
              NoSound;
              MacroNo := 0;
            end
            else
            begin
              MacroBuf[MacroState] := Code;
              Inc(MacroState);
            end;
          end;
        end
        else
        begin
          JoyDirX := 0;
          JoyDirY := 0;
          B_E230 := False;
          B_E231 := False;
          B_E232 := False;
        end;
      end;
      if (Keys[KeyCfg[1]] <> 0) or (JoyDirY = 1) then
      begin
        W_E1EC := 0;
        if W_E20A = $457 then
        begin
          if W_E418 > 0 then I_E46E := 4 else I_E46E := 2;
          I_3656 := 0;
        end
        else if not B_3619 then
        begin
          I_E46E := 0;
          B_E41E := 1;
          Inc(I_3656);
        end
        else
          Inc(I_E46E);
      end
      else if (W_E20A = $457) and (Keys[KeyCfg[0]] = 0) and (JoyDirY <> -1) then
        I_E46E := 0;
      if (Keys[KeyCfg[3]] = 0) and (Keys[KeyCfg[2]] = 0) and (JoyDirX = 0) then W_365E := 0;
      if ((Keys[KeyCfg[3]] = 0) and (Keys[KeyCfg[2]] <> 0)) or (JoyDirX = -1) then
      begin
        W_E1EC := 0;
        if I_E188 > W_E180 then
        begin
          if I_E46C = 0 then I_E46C := -1
          else if W_E418 > 0 then Dec(I_E46C, B_E200)
          else if (W_E18A and $F) = 0 then Dec(I_E46C);
        end
        else if W_E418 > 0 then Dec(I_E46C, B_E200)
        else if B_E478 = 1 then
        begin
          if I_E46C > 0 then
          begin
            if (W_E18A and 3) = 0 then Dec(I_E46C);
          end
          else if I_E46C = 0 then I_E46C := -1
          else if (W_E18A and 7) = 0 then Dec(I_E46C);
        end
        else
        begin
          if I_E46C > 0 then
          begin
            if (W_E18A and 1) = 0 then Dec(I_E46C);
          end
          else if I_E46C = 0 then I_E46C := -1
          else if (W_E18A and 7) = 0 then Dec(I_E46C);
        end;
        B_E1F1 := 0;
      end
      else if I_E46C < 0 then
      begin
        if I_E188 > W_E180 then
        begin
          if (W_E18A and 1) = 0 then Inc(I_E46C);
        end
        else if B_E478 = 1 then
        begin
          if (W_E18A and 7) = 0 then Inc(I_E46C);
        end
        else
          Inc(I_E46C, B_E1EA);
      end;
      if ((Keys[KeyCfg[3]] <> 0) and (Keys[KeyCfg[2]] = 0)) or (JoyDirX = 1) then
      begin
        W_E1EC := 0;
        if I_E188 > W_E180 then
        begin
          if I_E46C = 0 then I_E46C := 1
          else if W_E418 > 0 then Inc(I_E46C, B_E200)
          else if (W_E18A and $F) = 0 then Inc(I_E46C);
        end
        else if W_E418 > 0 then Inc(I_E46C, B_E200)
        else if B_E478 = 1 then
        begin
          if I_E46C < 0 then
          begin
            if (W_E18A and 3) = 0 then Inc(I_E46C);
          end
          else if I_E46C = 0 then I_E46C := 1
          else if (W_E18A and 7) = 0 then Inc(I_E46C);
        end
        else
        begin
          if I_E46C < 0 then
          begin
            if (W_E18A and 1) = 0 then Inc(I_E46C);
          end
          else if I_E46C = 0 then I_E46C := 1
          else if (W_E18A and 7) = 0 then Inc(I_E46C);
        end;
        B_E1F1 := 1;
      end
      else if I_E46C > 0 then
      begin
        if I_E188 > W_E180 then
        begin
          if (W_E18A and 1) = 0 then Dec(I_E46C);
        end
        else if B_E478 = 1 then
        begin
          if (W_E18A and 7) = 0 then Dec(I_E46C);
        end
        else
          Dec(I_E46C, B_E1EA);
      end;
      if Keys[$58] <> 0 then FillChar(Keys, $60, 0);
      if B_E200 = 0 then VolumeKeys;
      if Keys[$14] <> 0 then
      begin
        Keys[$14] := 0;
        B_E210 := Byte(B_E210 = 0);
      end
      else if Keys[$19] <> 0 then
      begin
        Keys[$19] := 0;
        W_3654 := 1;
      end
      else if Keys[1] <> 0 then
      begin
        if B_0A54 and not B_0A52 then B_E1FE := 1;
        Keys[1] := 0;
        RetraceBlip;
        if (B_E666 = 0) and not FadeOn then
        begin
          I := GameMenu;
          case I of
            7:
              begin
                B_E41A := 1;
                B_E666 := $40;
                FillBytes(Buf6308, $300, 0);
                StartFade(@Buf6308, @PalA, $F);
                Break;
              end;
            1: Keys[$40] := 1;
            2: Keys[$3F] := 1;
          end;
        end;
        B_E1FE := 0;
      end;
      if not FadeOn and ((Keys[$3F] <> 0) or (Keys[$26] <> 0)) then
      begin
        if B_0A54 and not B_0A52 then B_E1FE := 1;
        Keys[$3F] := 0;
        Keys[$26] := 0;
        if B_E666 = 0 then
        begin
          if B_0A54 and not B_0A52 then B_E1FE := 1;
          I := SlotMenu(0);
          if I >= 0 then
          begin
            I := ReadSaveFile(I);
            if I = 0 then
            begin
              B_E41A := 0;
              B_E666 := $46;
              FillBytes(Buf6308, $300, 0);
              StartFade(@Buf6308, @PalA, 7);
              P5_2B54;
              Break;
            end;
          end;
        end;
        B_E1FE := 0;
      end
      else if not FadeOn and ((Keys[$40] <> 0) or (Keys[$1F] <> 0)) then
      begin
        Keys[$40] := 0;
        Keys[$1F] := 0;
        if B_E666 = 0 then
        begin
          if B_0A54 and not B_0A52 then B_E1FE := 1;
          I := SlotMenu(1);
          B_E1FE := 0;
        end;
      end;
      if (Keys[$0E] <> 0) and (Keys[$3C] <> 0) then
      begin
        SaveScreenshot;
        Keys[$3C] := 0;
      end;
      if Keys[2] <> 0 then
      begin
        B_E42C := 0;
        A_E234[0] := $3E7;
        Keys[2] := 0;
      end
      else if Keys[3] <> 0 then
      begin
        B_E42C := 1;
        Keys[3] := 0;
      end
      else if Keys[4] <> 0 then
      begin
        B_E42C := 2;
        Keys[4] := 0;
      end
      else if Keys[5] <> 0 then
      begin
        B_E42C := 3;
        Keys[5] := 0;
      end
      else if Keys[6] <> 0 then
      begin
        B_E42C := 5;
        Keys[6] := 0;
      end;
      if (Keys[KeyCfg[0]] <> 0) or (JoyDirY = -1) then
      begin
        W_E1EC := 0;
        if W_E20A = $457 then
        begin
          if B_3618 then
            if W_E418 > 0 then I_E46E := -4 else I_E46E := -2;
          I_3656 := 0;
        end
        else if I_E46C = 0 then
          Dec(I_3656);
      end
      else if (Keys[KeyCfg[1]] = 0) and (JoyDirY <> 1) and (W_E20A = $457) then
        I_E46E := 0;
      if I_3656 <> 0 then
      begin
        if (Keys[KeyCfg[1]] = 0) and (JoyDirY <> 1) and (Keys[KeyCfg[0]] = 0) and (JoyDirY <> -1) then
        begin
          I_362A := 0;
          I_3656 := 0;
        end;
        if I_3656 < -$3C then Dec(I_362A, 2)
        else if I_3656 > $3C then Inc(I_362A, 2);
        if I_362A <> 0 then
          if I_362A < -$4A then I_362A := -$4A
          else if I_362A > $3C then I_362A := $3C;
      end;
      B_364D := False;
      if (((Keys[KeyCfg[6]] <> 0) and (W_E20A = 0)) or B_E231) and (I_E46E >= 0) and (I_E188 < W_E180) and
        B_3618 and (not B_361E) then
      begin
        if B_E231 then B_3643 := True else B_3643 := False;
        I_3656 := 0;
        I_362A := 0;
        I_E1FC := W_E22E;
        B_E1F0 := 1;
        if W_E418 > 0 then Dec(I_E1FC, 2);
        W_E1EC := 0;
        Dec(I_E1FC, Abs(I_E46C) shr 1);
        if I_E188 > W_E180 then Inc(I_E1FC);
        if W_E418 > 0 then W_E1EE := 1
        else if Abs(I_E46C) < 4 then W_E1EE := 8
        else W_E1EE := Random(10);
        if Abs(W_E18A - W_3646) > 7 then PlaySfx(B_E43C);
        W_3646 := W_E18A;
      end
      else if (I_E188 - $A > W_E180) and ((Keys[KeyCfg[6]] <> 0) or B_E231) then
      begin
        I_3656 := 0;
        I_362A := 0;
        if B_E231 then B_3643 := True else B_3643 := False;
        I_E1FC := W_E22E;
        B_E1F0 := 1;
        if W_E418 > 0 then Dec(I_E1FC, 2);
        I_E1FC := I_E1FC div 3;
        W_E1EC := 0;
        W_E1EE := 8;
        B_364D := True;
        W_3646 := W_E18A;
      end
      else if (I_E188 > W_E180) and B_3618 and ((Keys[KeyCfg[6]] <> 0) or B_E231) then
      begin
        I_3656 := 0;
        I_362A := 0;
        if B_E231 then B_3643 := True else B_3643 := False;
        I_E1FC := W_E22E;
        B_E1F0 := 1;
        if W_E418 > 0 then Dec(I_E1FC, 2);
        W_E1EC := 0;
        W_E1EE := 8;
        W_3646 := W_E18A;
      end;
      if B_3643 then
      begin
        if (B_E1F0 <> 0) and (I_E1FC < 0) and not B_E231 then
          if I_E188 > W_E180 then Inc(I_E1FC, B_E1EA) else Inc(I_E1FC);
      end
      else if (B_E1F0 <> 0) and (I_E1FC < 0) and (Keys[KeyCfg[6]] = 0) then
        if I_E188 > W_E180 then Inc(I_E1FC, B_E1EA) else Inc(I_E1FC);
      if (Keys[KeyCfg[5]] <> 0) or B_E232 then
      begin
        B_E232 := False;
        W_E1EC := B_E42C;
        A_E234[0] := 1;
        repeat
          Inc(B_E42C);
          asm and B_E42C,7 end;
        until A_E234[B_E42C] > 0;
        Keys[KeyCfg[5]] := 0;
        if B_E42C = W_E1EC then I_E452 := -1;
        W_E1EC := 0;
      end
      else if A_E234[B_E42C] = 0 then
      begin
        for I := 4 downto 0 do
          if I = 0 then
          begin
            B_E42C := 0;
            Break;
          end
          else if A_E234[I] > 0 then
          begin
            B_E42C := I;
            Break;
          end;
        if B_E44E <> B_E42C then B_E44E := B_E42C;
      end;
      if (I_E208 <> 0) and (B_E422 <> 0) and (Abs(W_E18A - W_E424) > $10) then
      begin
        W_E424 := W_E18A;
        if B_E1F1 <> 0 then
          with P_78DC^[B_E473] do FireShot(SprX + I_E1F8, SprY + I_E1FA, 1, B_E252, 1)
        else
          with P_78DC^[B_E472] do FireShot(SprX + I_E1F8, SprY + I_E1FA, -1, B_E252, 1);
      end;
      if ((Keys[KeyCfg[4]] <> 0) or B_E230) and (B_E202 = 0) then
      begin
        W_365E := 0;
        if B_E414 <> 0 then
          if (W_E18A > W_E19A + I_E416) or (W_E18A < W_E19A - I_E416) then B_3652 := False;
        if not B_3652 then
        begin
          B_3652 := True;
          if (I_E212 = 2) and (I_E1A8 > $8C) then P5_5791;
          W_E1EC := 0;
          W_E19A := W_E18A;
          B_364C := True;
          W_C536 := 0;
          if B_E42C > 0 then Dec(A_E234[B_E42C]);
          Shot := B_E42C;
          if Shot = 4 then Shot := B_E476;
          if B_E42C > 4 then
          begin
            if B_E42C = 6 then
              { nothing }
            else
              P5_2CF9;
            for I := 4 downto 0 do
              if I = 0 then
              begin
                B_E42C := 0;
                Break;
              end
              else if A_E234[I] > 0 then
              begin
                B_E42C := I;
                Break;
              end;
          end
          else if (B_E41E <> 0) and (I_E46C = 0) then
          begin
            if B_E1F1 <> 0 then
              with P_78DC^[B_E254[9]] do FireShot(SprX + I_E186, SprY + I_E188, 1, Shot, 1)
            else
              with P_78DC^[B_E254[8]] do FireShot(SprX + I_E186, SprY + I_E188, -1, Shot, 1);
          end
          else if B_E1F1 <> 0 then
            with P_78DC^[B_E254[7]] do FireShot(SprX + I_E186, SprY + I_E188, 1, Shot, 1)
          else
            with P_78DC^[B_E254[6]] do FireShot(SprX + I_E186, SprY + I_E188, -1, Shot, 1);
        end;
      end
      else
        B_3652 := False;
    end;
    if (W_E20A = 0) and not B_364D and (W_E1EC >= W_E40C) then
    begin
      if W_E1EC < $7FFF then
      begin
        W_E1EC := $7FFF;
        W_C536 := 0;
        W_363E := $14;
        PlaySfx(B_E43E);
      end
      else
      begin
        Inc(W_E1EC);
        if W_E1EC > $81FF then
        begin
          W_C536 := 0;
          W_E1EC := 0;
        end;
      end;
      B_3645 := True;
    end
    else
      Inc(W_E1EC);
    B_3660 := 0;
    if B_E431 <> 0 then
      if W_E43A <> 0 then
      begin
        I_E46C := I_E434;
        I_E46E := I_E436;
      end
      else
      begin
        if I_E434 > 0 then
        begin
          if (Keys[KeyCfg[2]] <> 0) or (JoyDirX = -1) then
          begin
            if (W_E18A and 7) = 0 then Inc(I_E46C);
          end
          else if I_E46C < I_E434 then Inc(I_E46C);
        end
        else if I_E434 < 0 then
        begin
          if (Keys[KeyCfg[3]] <> 0) or (JoyDirX = 1) then
          begin
            if (W_E18A and 7) = 0 then Dec(I_E46C);
          end
          else if I_E46C > I_E434 then Dec(I_E46C);
        end;
        if I_E436 > 0 then
        begin
          if (Keys[KeyCfg[0]] <> 0) or (JoyDirY = -1) then
          begin
            if (W_E18A and 7) = 0 then Inc(I_E46E);
          end
          else if I_E46E < I_E436 then Inc(I_E46E);
        end
        else if I_E436 < 0 then
        begin
          if (Keys[KeyCfg[1]] <> 0) or (JoyDirY = 1) then
          begin
            if (W_E18A and 7) = 0 then Dec(I_E46E);
          end
          else if I_E46E > I_E436 then Dec(I_E46E);
        end;
      end;
    B_3650 := True;
    if I_E46C < 0 then
    begin
      if I_E184 <= 0 then I_E46C := 0;
      B_3660 := -1;
      if CellFree((I_E184 shr 2) + 0, I_E188 + 6) or CellFree((I_E184 shr 2) + 0, I_E188 + $12) then
      begin
        if (W_E418 > 0) or (B_E431 <> 0) then
        begin
          if I_E188 > W_E180 then
          begin
            if I_E46C < -4 then I_E46C := -4;
          end
          else if -C_14C8 > I_E46C then I_E46C := -C_14C8;
        end
        else if I_E188 > W_E180 then
        begin
          if I_E46C < -2 then I_E46C := -2;
        end
        else if I_E46C < -6 then I_E46C := -6;
        I_E184 := I_E184 + I_E46C;
        if not CellFree(I_E184 shr 2, I_E188 + $1E) then
        begin
          if W_E20A = $457 then
          begin
            if CellFree(I_E184 shr 2, I_E188 + I_E46C - 1) or B_3642 then
              I_E188 := I_E188 + I_E46C;
          end
          else
            I_E188 := I_E188 + I_E46C;
          if I_E188 < 0 then I_E188 := 0;
          if (W_E418 = 0) and (I_E46C < -5) then I_E46C := -5;
        end
        else if (I_E1FC >= 0) and (W_E20A = 0) and not CellFree((I_E184 shr 2) + 4, I_E188 + $20 - I_E46C) then
          for I := 0 to -I_E46C - 1 do
            if CellFree((I_E184 shr 2) + 3, I_E188 + $20) then
              Inc(I_E188)
            else
              Break;
        if I_E184 < 0 then I_E184 := 0;
      end
      else
        I_E46C := 0;
    end
    else if I_E46C > 0 then
    begin
      B_3660 := 1;
      if CellFree((I_E184 shr 2) + 8, I_E188 + 6) or CellFree((I_E184 shr 2) + 8, I_E188 + $12) then
      begin
        if (W_E418 > 0) or (B_E431 <> 0) then
        begin
          if I_E188 > W_E180 then
          begin
            if I_E46C > 4 then I_E46C := 4;
          end
          else if I_E46C > C_14C8 then I_E46C := C_14C8;
        end
        else if I_E188 > W_E180 then
        begin
          if I_E46C > 2 then I_E46C := 2;
        end
        else if I_E46C > 6 then I_E46C := 6;
        I_E184 := I_E184 + I_E46C;
        if not CellFree((I_E184 shr 2) + 7, I_E188 + $1E) then
        begin
          if W_E20A = $457 then
          begin
            if CellFree((I_E184 shr 2) + 7, I_E188 - I_E46C - 1) or B_3642 then
              I_E188 := I_E188 - I_E46C;
          end
          else
            I_E188 := I_E188 - I_E46C;
          if I_E188 < 0 then I_E188 := 0;
          if (W_E418 = 0) and (I_E46C > 5) then I_E46C := 5;
        end
        else if (I_E1FC >= 0) and (W_E20A = 0) and not CellFree((I_E184 shr 2) + 3, I_E188 + $20 + I_E46C) then
          for I := 0 to I_E46C - 1 do
            if CellFree((I_E184 shr 2) + 4, I_E188 + $20) then
              Inc(I_E188)
            else
              Break;
        if I_E184 > $1FE0 then I_E184 := $1FE0;
      end
      else
        I_E46C := 0;
    end;
    if B_E202 > 0 then
    begin
      I_E46C := 0;
      I_E46E := 0;
      I_E1FC := 4;
    end;
    if I_E1FC < 0 then
    begin
      if I_E188 > W_E180 then
      begin
        if (W_E18A and 3) = (W_3646 and 3) then Inc(I_E1FC);
        I_E46E := I_E1FC;
        if I_E46E < -3 then I_E46E := -3;
      end
      else
      begin
        if (W_E18A and 1) = (W_3646 and 1) then Inc(I_E1FC);
        I_E46E := I_E1FC;
      end;
    end
    else if I_E188 > W_E180 then
    begin
      I_E46E := 0;
      if (Keys[KeyCfg[1]] <> 0) or (JoyDirY = 1) then I_E46E := 1;
      if W_E418 > 0 then Inc(I_E46E, B_E200 shl 1)
      else Inc(I_E46E, B_E200);
    end
    else if W_E20A = 0 then
      if (W_E18A and 1) = (W_3646 and 1) then Inc(I_E46E);
    if I_E46E < 0 then
    begin
      if B_3618 then
      begin
        if B_E1F0 <> 0 then
        begin
          if I_E46E < -5 then I_E46E := -5;
        end
        else if I_E46E < -$C then I_E46E := -$C;
        if B_3642 then
          Inc(I_E188, I_E46E)
        else
          for I := 0 to -I_E46E do
          begin
            Dec(I_E188);
            if (I_E188 <= 0) or
              (not CellFree((I_E184 shr 2) + 3, I_E188 - 1) and not CellFree((I_E184 shr 2) + 6, I_E188 - 1)) then
            begin
              I_E46E := 0;
              Break;
            end;
          end;
        if I_E188 < -1 then
        begin
          I_E188 := -1;
          I_E1FC := 0;
          I_E46E := 0;
        end;
      end
      else
      begin
        I_E1FC := 0;
        I_E46E := 0;
      end;
    end
    else if I_E46E > 0 then
    begin
      if B_3619 then
      begin
        if (W_E418 > 0) or (B_E431 <> 0) then
        begin
          if I_E46E > 8 then I_E46E := 8;
        end
        else if I_E46E > 5 then I_E46E := 5;
        for I := 0 to I_E46E do
        begin
          Inc(I_E188);
          if not CellFree((I_E184 shr 2) + 3, I_E188 + $20) and not CellFree((I_E184 shr 2) + 6, I_E188 + $20) then
          begin
            I_E46E := 0;
            Break;
          end;
        end;
        if (I_E188 >= $7E0) and (B_E202 = 0) then
        begin
          B_E202 := $3C;
          I_3630 := 0;
        end;
      end
      else
      begin
        B_E1F2 := 0;
        I_E46E := 0;
      end;
    end;
    I_E186 := I_E184 shr 2;
    UpdateActors;
    if (B_E200 <> 0) or B_364C then
    begin
      if (B_E1F2 <> 0) and (W_E20A = 0) then
      begin
        if B_E1F3 <> 0 then B_E253 := $D else B_E253 := $C;
      end
      else if I_E188 > W_E180 then
      begin
        if B_E1F1 <> 0 then B_E253 := $1B else B_E253 := $1A;
      end
      else if W_E20A = $457 then
      begin
        if B_E1F2 <> 0 then
        begin
          if B_E1F3 <> 0 then B_E253 := $11 else B_E253 := $10;
        end
        else if B_E1F1 <> 0 then B_E253 := $11 else B_E253 := $10;
      end
      else if (((Keys[KeyCfg[3]] <> 0) and (Keys[KeyCfg[2]] = 0)) or (JoyDirX = 1)) and (not B_361A) then
      begin
        if I_E46C = 0 then
        begin
          B_E253 := 1;
          if not CellFree(I_E186 + 8, I_E188 + 8) and not CellFree(I_E186 + 8, I_E188 + $12) then
          begin
            if W_365E > $34 then B_E253 := $F;
            Inc(W_365E);
            if (W_365E and $3F) = $34 then
              if B_E1F1 <> 0 then PlaySfxPan(B_E440, $14) else PlaySfxPan(B_E440, $3C);
          end;
        end
        else if I_E46C < 0 then
        begin
          if B_E478 = 1 then B_E253 := $10 else B_E253 := $20;
        end
        else if I_E46C >= 4 then B_E253 := $1D
        else B_E253 := 1;
      end
      else if (((Keys[KeyCfg[2]] <> 0) and (Keys[KeyCfg[3]] = 0)) or (JoyDirX = -1)) and (not B_361A) then
      begin
        if I_E46C = 0 then
        begin
          B_E253 := 0;
          if not CellFree(I_E186, I_E188 + 8) and not CellFree(I_E186, I_E188 + $12) then
          begin
            if W_365E > $34 then B_E253 := $E;
            Inc(W_365E);
            if (W_365E and $3F) = $34 then
              if B_E1F1 <> 0 then PlaySfxPan(B_E440, $14) else PlaySfxPan(B_E440, $3C);
          end;
        end
        else if I_E46C > 0 then
        begin
          if B_E478 = 1 then B_E253 := $11 else B_E253 := $21;
        end
        else if I_E46C <= -4 then B_E253 := $1C
        else B_E253 := 0;
      end
      else if B_364D then
      begin
        if B_E1F1 <> 0 then B_E253 := $1B else B_E253 := $1A;
      end
      else if (I_E46C = 0) and (I_362A <> 0) then
      begin
        if I_362A < 0 then B_E253 := $18
        else if W_E19A + 8 > W_E18A then
        begin
          if B_E1F1 <> 0 then B_E253 := 9 else B_E253 := 8;
        end
        else B_E253 := $19;
      end
      else if (I_E46E < 0) and B_3619 then
      begin
        if B_E1F0 = 0 then
        begin
          if B_E1F1 <> 0 then B_E253 := $24 else B_E253 := $25;
        end
        else if W_E1EE < 3 then
        begin
          if B_E1F1 <> 0 then B_E253 := 5 else B_E253 := 4;
        end
        else if W_E418 > 0 then
        begin
          if B_E1F1 <> 0 then B_E253 := $1D else B_E253 := $1C;
        end
        else if B_E1F1 <> 0 then B_E253 := 3
        else B_E253 := 2;
      end
      else if B_E41E <> 0 then
      begin
        if B_E1F1 <> 0 then B_E253 := 9 else B_E253 := 8;
      end
      else if B_3619 and B_361A then
      begin
        if Abs(I_E46C) > 5 then
        begin
          if B_E1F1 <> 0 then B_E253 := $1D else B_E253 := $1C;
        end
        else if B_E1F1 <> 0 then B_E253 := $B
        else B_E253 := $A;
      end
      else if B_3645 then
        B_E253 := W_363E
      else
      begin
        if I_E46C < 0 then
        begin
          if B_E478 = 1 then B_E253 := $10 else B_E253 := $22;
        end
        else if I_E46C > 0 then
        begin
          if B_E478 = 1 then B_E253 := $11 else B_E253 := $23;
        end
        else if B_E430 <> 0 then
        begin
          if B_E1F1 <> 0 then B_E253 := $13 else B_E253 := $12;
        end
        else if B_E1DE then
        begin
          if B_E1F1 <> 0 then
          begin
            if I_E1E0 > 0 then B_E253 := $17 else B_E253 := $13;
          end
          else if I_E1E0 < 0 then B_E253 := $16
          else B_E253 := $12;
        end
        else if (B_E1F1 <> 0) and B_3621 then B_E253 := $17
        else if (B_E1F1 = 0) and B_3620 then B_E253 := $16
        else if B_E1F1 <> 0 then B_E253 := $13
        else B_E253 := $12;
        if (W_E19A + 8 > W_E18A) and (W_E18A > W_E19A) then
          if B_E1F1 <> 0 then B_E253 := 7 else B_E253 := 6;
      end;
      B_E253 := B_E254[B_E253];
    end;
    if B_E1DE then
    begin
      if I_E1E6 > 0 then
      begin
        for I := 0 to I_E1E6 - 1 do
          if CellFree(I_E186 + 8, I_E188 + 8) and CellFree(I_E186 + 8, I_E188 + $12) then
          begin
            Inc(I_E184);
            I_E186 := I_E184 shr 2;
          end;
      end
      else if I_E1E6 < 0 then
        for I := 0 downto I_E1E6 + 1 do
          if CellFree(I_E186 + 1, I_E188 + 8) and CellFree(I_E186 + 1, I_E188 + $12) then
          begin
            Dec(I_E184);
            I_E186 := I_E184 shr 2;
          end;
      if I_E1E8 > 0 then
      begin
        for I := 0 to I_E1E8 - 1 do
          if CellFree(I_E186 + 2, I_E188 + $1F) and CellFree(I_E186 + 6, I_E188 + $1F) and
            (I_E188 < $7FF) then
            Inc(I_E188);
      end
      else if (I_E1E8 < 0) and (I_E188 > 0) then
      begin
        Inc(I_E188, I_E1E8);
        if not CellFree(I_E186 + 2, I_E188 + 3) or not CellFree(I_E186 + 6, I_E188 + 3) then
        begin
          W_E1EE := $A;
          if B_E1F1 <> 0 then I_E46C := -4 else I_E46C := 4;
          I_E1FC := -1;
          B_E1F0 := 0;
          Inc(I_E188, $D);
          PlaySfx(B_E43D);
        end;
      end;
    end;
    if (I_E466 > 0) and ((W_E18A and 3) = 0) then
    begin
      Dec(I_E466);
      I_E468 := -10 + Random($14);
      I_E46A := -10 + Random($14);
    end;
    if I_E212 = 0 then
    begin
      if I_E184 < W_C544 + $92 then
      begin
        I_3612 := I_E184 - (W_C544 + $92) + I_E468;
        if -C_14C8 > I_3612 then I_3612 := -C_14C8;
      end
      else if I_E184 > W_C544 + $92 then
      begin
        I_3612 := I_E184 - (W_C544 + $92) + I_E468;
        if I_3612 > C_14C8 then I_3612 := C_14C8;
      end
      else
        I_3612 := I_E46C + I_E468;
      if B_E429 >= 3 then
      begin
        if B_E429 = 3 then I := I_C548 + $1E - I_362A
        else I := I_C548 + $32 - I_362A;
        if I + $4E > I_E188 then
        begin
          if I_E188 >= 0 then I_3614 := I_E188 - (I + $4E) + I_E46A;
          if -C_14CA > I_3614 then I_3614 := -C_14CA;
        end
        else if I + $50 < I_E188 then
        begin
          I_3614 := I_E188 - (I + $50) + I_E46A;
          if I_3614 > C_14CA then I_3614 := C_14CA;
        end
        else
          I_3614 := I_E46E + I_E46A;
      end
      else if I_C548 + $4E - I_362A > I_E188 then
      begin
        if I_E188 >= 0 then I_3614 := I_E188 - (I_C548 + $4E - I_362A) + I_E46A;
        if -C_14CA > I_3614 then I_3614 := -C_14CA;
      end
      else if I_C548 + $50 - I_362A < I_E188 then
      begin
        I_3614 := I_E188 - (I_C548 + $50 - I_362A) + I_E46A;
        if I_3614 > C_14CA then I_3614 := C_14CA;
      end
      else
        I_3614 := I_E46E + I_E46A;
      if I_E46A > 0 then Dec(I_E46A)
      else if I_E46A < 0 then Inc(I_E46A);
      if I_E468 > 0 then Dec(I_E468)
      else if I_E468 < 0 then Inc(I_E468);
      A_3608[I_3610] := I_3612;
      A_360C[I_3610] := I_3614;
      I_3614 := I_3614 div 2;
      for I := 0 to 1 do
        Inc(I_3614, A_360C[I]);
      I_3614 := I_3614 div 2;
      A_360C[I_3610] := I_3614;
      Inc(I_3610);
      if I_3610 > 1 then I_3610 := 0;
    end
    else
    begin
      I_362A := 0;
      I_3656 := 0;
      I_3612 := 0;
      I_3614 := 0;
      if I_E212 = 1 then
      begin
        if Abs(I_E464 - I_C548) > 1 then
        begin
          I_3614 := I_E464 - I_C548;
          if I_3614 > 2 then I_3614 := 2
          else if I_3614 < -2 then I_3614 := -2;
        end;
        if Abs(I_E462 - W_C544) > 1 then
        begin
          I_3612 := I_E462 - W_C544;
          if I_3612 > 2 then I_3612 := 2
          else if I_3612 < -2 then I_3612 := -2;
        end;
        if (Abs(I_E464 - I_C548) <= 1) and (Abs(I_E462 - W_C544) <= 1) then I_E212 := 2;
      end;
    end;
    B_E200 := Byte(B_E200 = 0);
    ScrollBy;
    I_E186 := I_E184 shr 2;
    W_3636 := W_C546 shr 3;
    W_3638 := I_C548 shr 5;
    W_8E52 := W_8E50;
    if B_E200 <> 0 then Inc(W_8E52, $3ABC);
    Inc(W_E18A);
    B_E1EA := Byte((W_E18A and 3) = 0);
    if B_E666 > 0 then Inc(B_E666);
    P5_4AF6;
    P5_3DA6;
    if (I_E212 < 2) and (B_E202 = 0) then P5_369D;
    UpdateShots;
    UpdateSparks;
    UpdateFx;
    UpdateStatus;
    if B_0A52 and (W_789A > 0) and (W_78A4 > 0) then Sound(W_78A6) else NoSound;
    RenderFrame;
    if ((B_E428 >= 3) and (B_E428 < 8)) or (B_E428 = $B) then P5_0292;
    if I_E212 >= 2 then P5_585E;
    W_E21C := 0;
    FillBytes(A_E66A, $400, 0);
    if B_0A54 then DrvFn04;
    asm
      mov dx,3DAh
@1:   in al,dx
      test al,8
      jnz @1
      mov dx,3D4h
      mov bx,W_8E52
      mov ah,bh
      mov al,0Ch
      out dx,ax
      mov ah,bl
      mov al,0Dh
      out dx,ax
      mov dx,3DAh
@2:   in al,dx
      test al,8
      jz @2
      mov dx,3C0h
      mov al,33h
      out dx,al
      mov ax,W_C544
      and ax,3
      shl ax,1
      out dx,al
      sti
    end;
    P6_0002;
    StepFade;
    if (B_E666 > 0) and B_0A54 then
    begin
      if B_E21B > 2 then Dec(B_E21B, 2) else B_E21B := 1;
      if B_E21A > 4 then Dec(B_E21A, 4) else B_E21A := 1;
      DrvFn26(B_E21B);
      DrvFn27(B_E21A);
    end;
    if W_3654 = 1 then
    begin
      if B_0A54 then
      begin
        StopSound;
        for I := 0 to 9 do
          WaitRetrace;
      end;
      CheatInput;
      if B_0A54 and B_0A56 then StartSong;
      W_3654 := 0;
    end;
    if B_E210 <> 0 then
    begin
      WaitRetrace;
      if B_0A54 then DrvFn04;
    end;
    StepSpeakerSfx;
  until B_E666 > $40;
  NoSound;
  if B_0A54 and not B_0A52 then B_E1FE := 1;
  SetBorderColor($1F);
  while FadeOn do
  begin
    WaitRetrace;
    StepFadeSync;
    if B_0A54 then
    begin
      if B_E21B > 4 then Dec(B_E21B, 4) else B_E21B := 1;
      if B_E21A > 4 then Dec(B_E21A, 4) else B_E21A := 1;
      DrvFn26(B_E21B);
      DrvFn27(B_E21A);
      DrvFn04;
    end;
  end;
  if B_0A54 and (B_E21B > 1) then
    repeat
      WaitRetrace;
      if B_E21B > 4 then Dec(B_E21B, 4) else B_E21B := 1;
      if B_E21A > 8 then Dec(B_E21A, 8) else B_E21A := 1;
      DrvFn26(B_E21B);
      DrvFn27(B_E21A);
      DrvFn04;
    until B_E21B = 1;
  if B_0A54 then DrvFn28;
end;

begin
  W_8E50 := $AD4;
  W_8E52 := W_8E50;
  B_E253 := 1;
  B_E200 := 1;
  B_E1F1 := 1;
  W_C536 := 0;
  B_3658 := 0;
  B_E42C := 0;
  W_3632 := 0;
  W_3634 := 0;
  W_E18A := 0;
  B_E1DE := False;
  I_E1E6 := 0;
  I_E1E8 := 0;
  B_E41E := 0;
  B_3660 := 0;
  B_364E := 0;
  I_E1F4 := 0;
  W_E206 := 0;
end.
