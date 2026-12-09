unit U7A;
{ Text/page renderer unit (provisional name): RLE picture decoders, sprite blits, font text drawing, page/chunk
  reader. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V-,X+}

interface

type
  TSlot = packed record
    Pos: Longint;
    W4, W6, W8, WA: Word;
    FlagC: Byte;
    StampD: Word;
    PadF: Byte;
  end;

var
  U_369C: array[$369C..$36B1] of Byte;
  W_36B2: array[0..2, 0..127] of Word;
  B_39B2: array[0..2] of Byte;
  B_39B6: array[0..2] of Byte;
  W_39BA: array[0..2] of Word;
  W_39C0: array[0..2] of Word;
  W_39C6: array[0..2] of Word;
  P_39CC: Pointer;
  W_39D0: Word;
  B_39D2: Boolean;
  B_39D3: Byte;
  B_39D4: Byte;
  B_39D5: Byte;
  W_39D6: Word;
  W_39D8: Integer;
  W_39DA: Integer;
  W_39DC: Integer;
  W_39DE: Integer;
  W_39E0: Integer;
  W_39E2: Integer;
  W_39E4: Integer;
  B_39E6: array[0..3] of Byte;
  U_39EA: array[$39EA..$3A6D] of Byte;
  F_3A6E: File;
  W_3AEE: Integer;
  W_3AF0: Integer;
  W_3AF2: Integer;
  U_3AF4: array[$3AF4..$3AFB] of Byte;
  W_3AFC: Integer;
  B_3AFE: Byte;
  U_3AFF: Byte;
  W_3B00: Integer;
  A_3B02: array[0..7] of TSlot;
  L_3B82: Longint;

const
  B_0702: Boolean = False;

procedure DrawSprite_09B0(X, Y: Integer; var Src);
procedure DrawSpriteColor_0A5A(X, Y: Integer; Color: Byte; var Src);
procedure DrawSpriteKey_0AA4(X, Y: Integer; var Src);
procedure DrawSpriteAdd_0AEB(X, Y: Integer; Add: Word; var Src);
function TextWidth(S: string): Integer;
procedure DrawText(X, Y: Integer; S: string);
function DrawTextKey(X, Y: Integer; S: string): Integer;
procedure ClearFont(Idx: Integer);

implementation

uses MASI, U6_2CB1, U6_3CD7, U6B, U1C;

const
  Tag_11: string[2] = '11';
  Tag_1L: string[2] = '1L';
  Tag_00: string[2] = #0#0;
  Tag_PB: string[2] = 'PB';
  Tag_FF: string[2] = 'FF';
  Tag_RN: string[2] = 'RN';
  Tag_RB: string[2] = 'RB';
  Tag_RC: string[2] = 'RC';
  Tag_RL: string[2] = 'RL';
  Tag_RR: string[2] = 'RR';
  Tag_BA: string[2] = '][';
  Tag_PL: string[2] = 'PL';
  Tag_AN: string[2] = 'AN';
  Tag_UE: string[2] = '_E';
  Tag_MX: string[2] = 'MX';
  Tag_ST: string[2] = 'ST';
  Tag_SL: string[2] = 'SL';

procedure Unpack_0002(Dest, SrcSeg: Word); assembler;
asm
  cld
  push ds
  mov ax, W_39D0
  mov es, ax
  mov ds, SrcSeg
  mov di, Dest
  mov si, 0
@top:
  lodsb
  cmp al, 0FFh
  je @long
  xor ah, ah
  add di, ax
  jmp @run
@long:
  lodsw
  add di, 0FFh
  add di, ax
@run:
  xor bx, bx
  xor ah, ah
  lodsb
  cmp al, 0
  je @done
  jns @ctl
  and ax, 7Fh
  mov bx, 1
@ctl:
  cmp al, 40h
  jl @notfill
  sub ax, 40h
  cmp ax, 3Fh
  jl @cnt
  lodsw
@cnt:
  mov cx, ax
  lodsb
  jcxz @done
  rep stosb
  jmp @next
@notfill:
  cmp al, 20h
  jl @copy
  sub al, 20h
  mov cx, ax
  jcxz @done
@above:
  mov al, es:[di-140h]
  mov es:[di], al
  inc di
  dec cx
  jne @above
  jmp @next
@copy:
  mov cx, ax
  jcxz @done
  rep movsb
@next:
  cmp di, 0FA00h
  jae @done
  cmp bx, 1
  je @run
  jmp @top
@done:
  pop ds
end;

procedure Unpack_007E(Dest, SrcSeg: Word); assembler;
asm
  cld
  push ds
  mov ax, W_39D0
  mov es, ax
  mov ds, SrcSeg
  mov di, Dest
  mov si, 0
@top:
  lodsb
  cmp al, 0FFh
  je @long
  xor ah, ah
  add di, ax
  jmp @run
@long:
  lodsw
  add di, 0FFh
  add di, ax
@run:
  xor bx, bx
  xor ah, ah
  lodsb
  cmp al, 0
  je @done
  jns @ctl
  and ax, 7Fh
  mov bx, 1
@ctl:
  cmp al, 40h
  jl @copy
  sub ax, 40h
  cmp ax, 3Fh
  jl @cnt
  lodsw
@cnt:
  mov cx, ax
  lodsb
  jcxz @done
  rep stosb
  jmp @next
@copy:
  mov cx, ax
  jcxz @done
  rep movsb
@next:
  cmp di, 0FA00h
  jae @done
  cmp bx, 1
  je @run
  jmp @top
@done:
  pop ds
end;

procedure Unpack_00E2(DestOfs, SrcSeg, DestSeg: Word); assembler;
asm
  push ds
  mov ax, DestSeg
  mov es, ax
  mov di, DestOfs
  mov ds, SrcSeg
  mov si, 0
@top:
  xor ah, ah
  lodsb
  and al, al
  je @done
  jns @copy
  sub ax, 80h
  mov cx, ax
  lodsb
  jcxz @done
  rep stosb
  jmp @top
@copy:
  mov cx, ax
  jcxz @done
  rep movsb
  jmp @top
@done:
  movsb
  pop ds
end;

procedure Unpack_0117(SrcSeg, DestSeg: Word); assembler;
asm
  push ds
  mov ax, DestSeg
  mov es, ax
  mov di, 0
  mov ds, SrcSeg
  mov si, 0
@top:
  cmp di, 0FA00h
  jae @done
  xor ah, ah
  lodsb
  and al, al
  js @neg
  sub ax, 40h
  js @lit
  inc ax
  mov cx, ax
  cmp cx, 40h
  jne @short
  mov cx, word ptr [si]
  add si, 2
  lodsb
  mov ah, al
  shr cx, 1
  rep stosw
  adc cx, cx
  rep stosb
  jmp @top
@short:
  lodsb
  rep stosb
  jmp @top
@lit:
  add ax, 41h
  mov cx, ax
@litl:
  mov al, [si]
  cmp al, 0FFh
  jne @put
  mov al, es:[di-140h]
@put:
  stosb
  inc si
  loop @litl
  jmp @next
@neg:
  sub ax, 80h
  inc ax
  mov cx, ax
  cmp cx, 80h
  jne @cnt
  mov cx, word ptr [si]
  add si, 2
@cnt:
  shr cx, 1
  jae @words
  mov al, es:[di-140h]
  stosb
  jcxz @next
@words:
  mov ax, es:[di-140h]
  stosw
  dec cx
  jne @words
@next:
  jmp @top
@done:
  pop ds
end;

procedure StartDriver(Name: string);
begin
  if not B_7798 then
  begin
    B_E1FE := 0;
    LoadSong(Name);
    StartSong;
    B_7798 := True;
    B_E1FE := 1;
  end;
end;

procedure StopDriver;
begin
  if B_7798 then
  begin
    B_E1FE := 0;
    StopSound;
    B_7798 := False;
    FreeSong;
  end;
end;

procedure LoadPage(Slot: Integer; Rate, Seg, Dest: Word);
var
  Size: Word;
  U1: Integer;
  U5: Byte;
  Hi, Lo: Byte;
  Tag: string[2];
  Done: Boolean;
  U2: Byte;
  U3: Integer;
  I: Word;
  W: Word;
  V1: Word;
  B1: Byte;
  Pal: PaletteType;
begin
  A_3B02[Slot].W4 := Dest;
  A_3B02[Slot].W6 := 70 div Rate;
  A_3B02[Slot].FlagC := 0;
  A_3B02[Slot].StampD := 0;
  repeat
    Done := False;
    ReadBlock(F_3A6E, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if Tag = Tag_AN then
      ReadBlock(F_3A6E, V1, Size)
    else if (Tag = Tag_MX) and B_0A54 and not B_0A52 then
    begin
      NameBuf[0] := Chr(Size);
      ReadBlock(F_3A6E, NameBuf[1], Size);
      StartDriver(NameBuf);
    end
    else if (Tag = Tag_SL) and B_0A54 and not B_0A52 then
    begin
      if B_0A58 then
        FreeSfx;
      for I := 1 to 32 do
      begin
        Sfx[I].Mode := 7;
        Sfx[I].Instrument := $FFFF;
        Sfx[I].Data := -1;
        Sfx[I].Name[0] := #$FF;
      end;
      ReadBlock(F_3A6E, B1, 1);
      for I := 1 to B1 do
      begin
        ReadBlock(F_3A6E, NameBuf[0], 1);
        ReadBlock(F_3A6E, NameBuf[1], Ord(NameBuf[0]));
        W_7692 := LoadSfxFile(NameBuf, Sfx[I], 16, 7, $40, $55F0);
      end;
      B_0A58 := True;
      W_7796 := 0;
      StartSong;
    end
    else if (Tag = Tag_ST) and B_0A54 then
    begin
      ReadBlock(F_3A6E, B1, 1);
      ReadBlock(F_3A6E, W, 2);
      Longint(Sfx[B1].Unknown45) := W;
      if not B_0A52 then
        PlaySfx(B1);
    end
    else if Tag = Tag_11 then
    begin
      A_3B02[Slot].WA := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_00E2(0, Seg, W_39D0);
      Done := True;
    end
    else if Tag = Tag_1L then
    begin
      A_3B02[Slot].WA := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0117(Seg, W_39D0);
      Done := True;
    end
    else if Tag = Tag_FF then
    begin
      A_3B02[Slot].WA := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0002(0, Seg);
      Done := True;
    end
    else
      SeekPos(F_3A6E, FilePos(F_3A6E) + Size);
  until Done;
  A_3B02[Slot].W8 := FilePos(F_3A6E);
  A_3B02[Slot].Pos := FilePos(F_3A6E);
end;

procedure PlaySlot(Slot: Integer; Seg: Word);
var
  Size: Word;
  U1: Integer;
  U5: Byte;
  Hi, Lo: Byte;
  Tag: string[2];
  Done, Played: Boolean;
  U2: Integer;
  W: Word;
  Pos: Word;
  U3: Integer;
  B1: Byte;
  U4: Byte;
  Pal: PaletteType;
begin
  SeekPos(F_3A6E, A_3B02[Slot].Pos);
  Pos := A_3B02[Slot].W4;
  U4 := 0;
  Done := False;
  repeat
    Played := False;
    ReadBlock(F_3A6E, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if (Tag = Tag_ST) and B_0A54 then
    begin
      ReadBlock(F_3A6E, B1, 1);
      ReadBlock(F_3A6E, W, 2);
      Longint(Sfx[B1].Unknown45) := W;
      if not B_0A52 then
        PlaySfx(B1);
    end
    else if Tag = Tag_UE then
    begin
      Done := True;
      A_3B02[Slot].FlagC := 0;
    end
    else if Tag = Tag_RB then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_007E(Pos, Seg);
      SeekPos(F_3A6E, A_3B02[Slot].W8);
      Played := True;
    end
    else if Tag = Tag_RC then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0002(0, Seg);
      SeekPos(F_3A6E, A_3B02[Slot].W8);
      Played := True;
    end
    else if Tag = Tag_RL then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0117(Seg, SegA000);
      SeekPos(F_3A6E, A_3B02[Slot].W8);
      Played := True;
    end
    else if Tag = Tag_RR then
      SeekPos(F_3A6E, A_3B02[Slot].WA)
    else if (Tag = Tag_11) or (Tag = Tag_RN) then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_00E2(Pos, Seg, SegA000);
      Played := True;
    end
    else if (Tag = Tag_1L) or (Tag = Tag_BA) then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0117(Seg, W_39D0);
      Played := True;
    end
    else if Tag = Tag_FF then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0002(0, Seg);
      Played := True;
    end
    else if Tag = Tag_PB then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_007E(Pos, Seg);
      Played := True;
    end
    else if Tag = Tag_00 then
      Played := True
    else
      SeekPos(F_3A6E, FilePos(F_3A6E) + Size);
  until Played or Done;
  A_3B02[Slot].Pos := FilePos(F_3A6E);
end;

function ScanSlots(Seg: Word): Boolean;
var
  I: Integer;
  Saved: Longint;
  Any: Boolean;
  Diff: Longint;
begin
  Any := False;
  Saved := FilePos(F_3A6E);
  for I := 0 to 7 do
    if A_3B02[I].FlagC <> 0 then
    begin
      Any := True;
      Diff := Ticks;
      Dec(Diff, A_3B02[I].StampD);
      if Abs(Diff) > A_3B02[I].W6 then
      begin
        A_3B02[I].StampD := Ticks;
        PlaySlot(I, Seg);
      end;
    end;
  L_3B82 := Ticks;
  SeekPos(F_3A6E, Saved);
  ScanSlots := Any;
end;

procedure DrawSprite_09B0(X, Y: Integer; var Src); assembler;
var
  RowSkip, RowLen: Word;
asm
  push ds
  mov ax, W_39D0
  mov es, ax
  lds si, Src
  mov di, Y
  mov ax, di
  shl ax, 8
  shl di, 6
  add di, ax
  add di, X
  mov bx, word ptr [si]
  mov RowSkip, bx
  mov dx, word ptr [si+2]
  add si, 4
  mov cx, bx
  add cx, X
  cmp cx, 13Fh
  jle @r1
  mov bx, 140h
  sub bx, X
  and bx, bx
  jle @done
@r1:
  cmp X, 0
  jge @r2
  add bx, X
  and bx, bx
  jle @done
  sub si, X
  sub di, X
@r2:
  mov cx, dx
  add cx, Y
  cmp cx, 0C7h
  jle @r3
  mov dx, 0C8h
  sub dx, Y
  and dx, dx
  jle @done
@r3:
  cmp Y, 0
  jge @r4
  add dx, X
  and dx, dx
  jle @done
  push dx
  mov ax, X
  mul RowLen
  sub si, ax
  mov cx, 140h
  mov ax, X
  mul cx
  sub di, ax
  pop dx
@r4:
  sub RowSkip, bx
  mov RowLen, 140h
  sub RowLen, bx
  cld
@row:
  mov cx, bx
  shr cx, 1
  rep movsw
  adc cx, cx
  rep movsb
  add si, RowSkip
  add di, RowLen
  dec dx
  jne @row
@done:
  pop ds
end;

procedure DrawSpriteColor_0A5A(X, Y: Integer; Color: Byte; var Src); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax, W_39D0
  mov es, ax
  lds si, Src
  mov di, Y
  mov ax, di
  shl ax, 8
  shl di, 6
  add di, ax
  add di, X
  mov bx, word ptr [si]
  mov dx, word ptr [si+2]
  add si, 4
  cld
  mov ah, Color
@row:
  mov cx, bx
@pix:
  lodsb
  and al, al
  je @skip
  mov es:[di], ah
@skip:
  inc di
  dec cx
  jne @pix
  add di, 140h
  sub di, bx
  dec dx
  jne @row
  pop ds
  inc bx
  add W_39E2, bx
end;

procedure DrawSpriteKey_0AA4(X, Y: Integer; var Src); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax, W_39D0
  mov es, ax
  lds si, Src
  mov di, Y
  mov ax, di
  shl ax, 8
  shl di, 6
  add di, ax
  add di, X
  mov bx, word ptr [si]
  mov dx, word ptr [si+2]
  add si, 4
  cld
@row:
  mov cx, bx
@pix:
  lodsb
  and al, al
  je @skip
  mov es:[di], al
@skip:
  inc di
  dec cx
  jne @pix
  add di, 140h
  sub di, bx
  dec dx
  jne @row
  pop ds
  inc bx
  add W_39E2, bx
end;

procedure DrawSpriteAdd_0AEB(X, Y: Integer; Add: Word; var Src); assembler;
var
  Unused: Word;
asm
  push ds
  mov ax, W_39D0
  mov es, ax
  lds si, Src
  mov di, Y
  mov ax, di
  shl ax, 8
  shl di, 6
  add di, ax
  add di, X
  mov bx, word ptr [si]
  mov dx, word ptr [si+2]
  add si, 4
  cld
@row:
  mov cx, bx
@pix:
  lodsb
  and al, al
  je @skip
  xor ah, ah
  add ax, Add
  mov es:[di], al
@skip:
  inc di
  dec cx
  jne @pix
  add di, 140h
  sub di, bx
  dec dx
  jne @row
  pop ds
  inc bx
  add W_39E2, bx
end;

procedure DecodeMacros(var S: string); far;
var
  J, Unused: Integer;
  I: Integer;
  Idx: Byte;
  Res: string;
  Tmp: string[5];
  Plain: Boolean;
begin
  Res[0] := #0;
  W_3AF2 := 0;
  for I := 1 to Length(S) do
  begin
    Plain := True;
    if B_0702 then
      S[I] := UpCase(S[I]);
    if S[I] = '@' then
    begin
      Plain := False;
      Tmp := Copy(S, I + 1, 5);
      for J := 1 to 5 do
        Tmp[J] := UpCase(Tmp[J]);
      if Tmp = 'NPAGE' then
        Tmp := #$8A
      else if Tmp = 'CPAGE' then
        Tmp := #$8B
      else if Tmp = 'SCORE' then
        Tmp := #$8C
      else if Tmp = 'PICK1' then
        Tmp := #$8D
      else if Tmp = 'PICK2' then
        Tmp := #$8E
      else if Tmp = 'PICK3' then
        Tmp := #$8F
      else if Tmp = 'PICK4' then
        Tmp := #$90
      else
        Plain := True;
      if not Plain then
      begin
        Res := Res + Tmp;
        Inc(I, 5);
        W_3AF2 := 1;
      end;
    end;
    if Plain then
    begin
      case S[I] of
        'A'..'Z': Idx := Ord(S[I]) - Ord('A');
        'a'..'z': Idx := Ord(S[I]) + 26 - Ord('a');
        '0'..'9': Idx := Ord(S[I]) + 52 - Ord('0');
        '[': Idx := 62;
        ']': Idx := 63;
        '<': Idx := 64;
        '>': Idx := 65;
        #$81: Idx := 66;
        #$80: Idx := 67;
        #$82: Idx := 68;
        #$83: Idx := 69;
        #$84: Idx := 70;
        #$85: Idx := 71;
        #$86: Idx := 72;
        #$87: Idx := 73;
        #$88: Idx := 74;
        #$89: Idx := 75;
        #$8A: Idx := 76;
        #$8B: Idx := 77;
        #$8C: Idx := 78;
        #$8D: Idx := 79;
        #$8E: Idx := 80;
        #$8F: Idx := 81;
        #$90: Idx := 82;
        #$91: Idx := 83;
        #$92: Idx := 84;
        #$93: Idx := 85;
        #$94: Idx := 86;
        #$95: Idx := 87;
        #$96: Idx := 88;
        #$9A: Idx := 89;
        #$97: Idx := 90;
        #$98: Idx := 91;
        #$99: Idx := 92;
        #$9B: Idx := 93;
        #$A0: Idx := 94;
        #$A1: Idx := 95;
        #$A2: Idx := 96;
        #$A3: Idx := 97;
        #$A4: Idx := 98;
        #$A5: Idx := 99;
        ',': Idx := 100;
        '.': Idx := 101;
        '?': Idx := 102;
        '-': Idx := 103;
        '+': Idx := 104;
        '=': Idx := 105;
        '!': Idx := 106;
        '#': Idx := 107;
        '%': Idx := 108;
        '&': Idx := 109;
        '(': Idx := 110;
        ')': Idx := 111;
        ';': Idx := 112;
        ':': Idx := 113;
        '''': Idx := 114;
        '"': Idx := 115;
      else
        Idx := 126;
      end;
      Res := Res + Chr(Idx + 1);
    end;
  end;
  S := Res;
end;

procedure EncodeText(var S: string);
var
  A, B: Integer;
  I: Integer;
  Idx: Byte;
  Res: string;
  Spare: array[0..3] of Integer;
begin
  Res[0] := #0;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      'A'..'Z': Idx := Ord(S[I]) - Ord('A');
      'a'..'z':
        if B_0702 then
          Idx := Ord(S[I]) - Ord('a')
        else
          Idx := Ord(S[I]) + 26 - Ord('a');
      '0'..'9': Idx := Ord(S[I]) + 52 - Ord('0');
      '[': Idx := 62;
      ']': Idx := 63;
      '<': Idx := 64;
      '>': Idx := 65;
      #$81: Idx := 66;
      #$80: Idx := 67;
      #$82: Idx := 68;
      #$83: Idx := 69;
      #$84: Idx := 70;
      #$85: Idx := 71;
      #$86: Idx := 72;
      #$87: Idx := 73;
      #$88: Idx := 74;
      #$89: Idx := 75;
      #$8A: Idx := 76;
      #$8B: Idx := 77;
      #$8C: Idx := 78;
      #$8D: Idx := 79;
      #$8E: Idx := 80;
      #$8F: Idx := 81;
      #$90: Idx := 82;
      #$91: Idx := 83;
      #$92: Idx := 84;
      #$93: Idx := 85;
      #$94: Idx := 86;
      #$95: Idx := 87;
      #$96: Idx := 88;
      #$9A: Idx := 89;
      #$97: Idx := 90;
      #$98: Idx := 91;
      #$99: Idx := 92;
      #$9B: Idx := 93;
      #$A0: Idx := 94;
      #$A1: Idx := 95;
      #$A2: Idx := 96;
      #$A3: Idx := 97;
      #$A4: Idx := 98;
      #$A5: Idx := 99;
      ',': Idx := 100;
      '.': Idx := 101;
      '?': Idx := 102;
      '-': Idx := 103;
      '+': Idx := 104;
      '=': Idx := 105;
      '!': Idx := 106;
      '#': Idx := 107;
      '%': Idx := 108;
      '&': Idx := 109;
      '(': Idx := 110;
      ')': Idx := 111;
      ';': Idx := 112;
      ':': Idx := 113;
      '''': Idx := 114;
      '"': Idx := 115;
    else
      Idx := 126;
    end;
    Res := Res + Chr(Idx + 1);
  end;
  S := Res;
end;

function TextWidth(S: string): Integer;
var
  I, Total: Integer;
begin
  EncodeText(S);
  Total := 0;
  for I := 1 to Length(S) do
    if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
      Inc(Total, MemW[W_39C6[W_39D8]: W_36B2[W_39D8, Ord(S[I])]] + 1)
    else
      Inc(Total, B_39B6[W_39D8]);
  TextWidth := Total;
end;

procedure ExpandText(var S: string);
var
  A: Integer;
  I: Integer;
  Tmp: string[8];
  Res: string;
  Ch: Char;
begin
  Res[0] := #0;
  for I := 1 to Length(S) do
  begin
    Ch := S[I];
    Tmp[0] := #0;
    if Ch = #$8A then
      Str(W_3AEE: 0, Tmp)
    else if Ch = #$8B then
      Str(W_3AF0: 0, Tmp)
    else if Ch = #$8C then
    begin
      Str(L_E18C: 0, Tmp);
      Tmp := Tmp + '00';
    end
    else if Ch = #$8D then
      Str(A_E234[1]: 0, Tmp)
    else if Ch = #$8E then
      Str(A_E234[2]: 0, Tmp)
    else if Ch = #$8F then
      Str(A_E234[3]: 0, Tmp)
    else if Ch = #$90 then
      Str(A_E234[4]: 0, Tmp)
    else
    begin
      Res := Res + Ch;
      Continue;
    end;
    DecodeMacros(Tmp);
    Res := Res + Tmp;
  end;
  S := Res;
end;

procedure DrawText(X, Y: Integer; S: string);
var
  SX, SY, Spare: Integer;
  I: Integer;
  P: Pointer;
begin
  if S <> '' then
  begin
    EncodeText(S);
    W_39E2 := X;
    W_39E4 := Y;
    if B_39D2 then
    begin
      SX := W_39E2;
      SY := W_39E4;
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteColor_0A5A(W_39E2 - 1, W_39E4 + 1, B_39D4, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
      W_39E2 := SX;
      W_39E4 := SY;
    end;
    if (W_39D6 and $FF) <> 0 then
    begin
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteAdd_0AEB(W_39E2, W_39E4, W_39D6, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
    end
    else
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteKey_0AA4(W_39E2, W_39E4, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
  end;
end;

function DrawTextKey(X, Y: Integer; S: string): Integer;
var
  A, B, C: Integer;
  I: Integer;
  P: Pointer;
begin
  if S <> '' then
  begin
    EncodeText(S);
    W_39E2 := X;
    W_39E4 := Y;
    for I := 1 to Length(S) do
    begin
      if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
      begin
        P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
        DrawSpriteKey_0AA4(W_39E2, W_39E4, P^);
      end
      else
        Inc(W_39E2, B_39B6[W_39D8]);
      Dec(W_39E2);
    end;
  end;
end;

procedure DrawTextAligned(S: string); far;
type
  PInt = ^Integer;
var
  T0, T1, T2: Integer;
  I: Integer;
  P: PInt;
begin
  if S <> '' then
  begin
    if (W_39D8 < 0) or (W_39D8 > 2) then
      Fatal(3, '');
    case B_3AFE of
      1:
        begin
          T0 := 0;
          for I := 1 to Length(S) do
            if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
            begin
              P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
              Inc(T0, P^ + 1);
            end
            else
              Inc(T0, B_39B6[W_39D8]);
          W_39E2 := W_39DE - T0;
        end;
      2:
        begin
          T0 := 0;
          for I := 1 to Length(S) do
            if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
            begin
              P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
              Inc(T0, P^ + 1);
            end
            else
              Inc(T0, B_39B6[W_39D8]);
          W_39E2 := (W_39DE - W_39DA + 1) div 2 - T0 div 2;
        end;
    else
      B_3AFE := 0;
    end;
    if B_39D2 then
    begin
      T0 := W_39E2;
      T1 := W_39E4;
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteColor_0A5A(W_39E2 - 1, W_39E4 + 2, B_39D4, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
      W_39E2 := T0;
      W_39E4 := T1;
    end;
    if (W_39D6 and $FF) <> 0 then
    begin
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteAdd_0AEB(W_39E2, W_39E4, W_39D6, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
    end
    else
      for I := 1 to Length(S) do
        if W_36B2[W_39D8, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(W_39C6[W_39D8], W_36B2[W_39D8, Ord(S[I])]);
          DrawSpriteKey_0AA4(W_39E2, W_39E4, P^);
        end
        else
          Inc(W_39E2, B_39B6[W_39D8]);
  end;
end;

procedure NextTextLine(S: string); far;
var
  T0, T1: Integer;
begin
  if Length(S) > 0 then
    DrawTextAligned(S);
  Inc(W_39E4, B_39B2[W_39D8] + W_3AFC);
  W_39E2 := W_39DA;
end;

procedure ClearFont(Idx: Integer);
var
  I: Integer;
begin
  B_39E6[Idx] := 0;
  for I := 0 to 127 do
    W_36B2[Idx, I] := $FFFF;
end;

procedure ShiftFont(Idx: Integer);
var
  A, B: Word;
  U1, U2: Integer;
  T: Word;
  U3, I, SegV, OfsV, U4, U5, U6, J, K, U7: Integer;
begin
  if B_39E6[Idx] <> 0 then
  begin
    B_39E6[Idx] := 0;
    for I := 0 to 127 do
      W_36B2[Idx, I] := $FFFF;
    A := W_39C0[Idx];
    B := W_39BA[Idx];
    SegV := Seg(P_39CC^);
    OfsV := Ofs(P_39CC^);
    Move(Mem[SegV: A + B], Mem[SegV: A], $FA00 - B - A);
    for J := 0 to 2 do
      if B_39E6[J] <> 0 then
        for K := 0 to 127 do
          if W_36B2[J, K] <> $FFFF then
            if W_36B2[J, K] > A then
            begin
              T := W_36B2[J, K] - B;
              W_36B2[J, K] := T;
            end;
  end;
end;

begin
{$IFDEF DEV}
  if Ofs(Unpack_0002) = 0 then;
  if Ofs(Unpack_007E) = 0 then;
  if Ofs(Unpack_00E2) = 0 then;
  if Ofs(Unpack_0117) = 0 then;
  if Ofs(StartDriver) = 0 then;
  if Ofs(StopDriver) = 0 then;
  if Ofs(LoadPage) = 0 then;
  if Ofs(PlaySlot) = 0 then;
  if Ofs(ScanSlots) = 0 then;
  if Ofs(DrawSprite_09B0) = 0 then;
  if Ofs(DrawSpriteColor_0A5A) = 0 then;
  if Ofs(DrawSpriteKey_0AA4) = 0 then;
  if Ofs(DrawSpriteAdd_0AEB) = 0 then;
  if Ofs(DecodeMacros) = 0 then;
  if Ofs(EncodeText) = 0 then;
  if Ofs(TextWidth) = 0 then;
  if Ofs(ExpandText) = 0 then;
  if Ofs(DrawText) = 0 then;
  if Ofs(DrawTextKey) = 0 then;
  if Ofs(DrawTextAligned) = 0 then;
  if Ofs(NextTextLine) = 0 then;
  if Ofs(ClearFont) = 0 then;
  if Ofs(ShiftFont) = 0 then;
{$ENDIF}
end.
