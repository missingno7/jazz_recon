unit U5;
{ Main game loop, HUD and cheats (provisional unit name). }

{$A+,B-,F-,G+,I+,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

procedure P5_6828;

implementation

uses U6_2CB1, U6B, U6_3CD7, U4B, U4C, U9, U4D, U7_3530, U1C, U7_38A2, MASI;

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
  if W_E212 = 2 then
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
  B_3619 := CellFree(I_E186 + 3, I_E188 + $1F) and (B_E1DE = 0) and (B_E430 = 0) and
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
        W_E416 := 6;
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
        W_363A := $F;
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
        W_363A := $1F;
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
        W_363A := $A;
      end;
    8: { MARK }
      begin
        Inc(I_E1C6);
        B_E202 := $78;
        W_3630 := 0;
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
          W_3626 := Random($FF);
          W_3628 := Random($3C);
          Inc(I);
        until (I > $3E8) or ((Hi(P_78D8^[W_3626, W_3628]) and $7F) = 1);
        if I < $3E8 then
        begin
          W_362C := $53;
          W_362E := $1E;
          S_3662 := 'ABRACADABRA';
          W_363A := $F;
          P5_2CC4($F, 0, $3F, $3F);
          B_3622 := True;
          W_3626 := W_3626 shl 5;
          W_3628 := W_3628 shl 5;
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
        W_363A := $F;
        if W_E20A = 0 then W_E20A := $457;
      end;
    1: { BOUF }
      begin
        I_E1C8 := B_E1C2;
        W_E1F4 := 0;
        if W_E204 = 0 then
        begin
          W_E204 := $1770;
          P5_2CC4($F, 0, $3F, 0);
          W_363A := $F;
        end
        else
          W_E204 := 0;
      end;
    2: { SABLE }
      if W_E418 = 0 then
      begin
        P5_2CC4($F, 0, $3F, $3F);
        W_363A := $F;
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
        DrawWord($404, 5, W_E4AE);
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
        W_E466 := $3E8;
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
  B_E1DE := 0;
  W_E1E6 := 0;
  W_E1E8 := 0;
  B_E41E := 0;
  B_3660 := 0;
  B_364E := 0;
  W_E1F4 := 0;
  W_E206 := 0;
end.
