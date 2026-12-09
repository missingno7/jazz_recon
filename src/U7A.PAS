unit U7A;
{ Text/page renderer unit (provisional name): RLE picture decoders, sprite blits, font text drawing, page/chunk
  reader, font loader and the .0SC scene player. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V-,X+}

interface

type
  { Page animation slot of the story/menu pictures: DataPos/LoopPos are the file positions after the first image
    (the animation chunks follow; LoopPos is its 16-bit copy rewound to after each frame), ImagePos the start of
    the image chunk (restart), Dest the screen offset, Interval the ticks between frames, Active an animation
    started by CmdAnimPlay and Stamp the tick count of the last frame shown. }
  TSlot = packed record
    DataPos: Longint;
    Dest, Interval, LoopPos, ImagePos: Word;
    Active: Byte;
    Stamp: Word;
    Pad: Byte;
  end;

var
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
  B_39EA: Boolean;
  U_39EB: Byte; { unreferenced DS:39EB }
  B_39EC: Boolean;
  U_39ED: Byte; { unreferenced DS:39ED }
  U_39EE: array[$39EE..$3A6D] of Byte;
  F_3A6E: File;
  W_3AEE: Integer;
  W_3AF0: Integer;
  W_3AF2: Integer;
  W_3AF4: Word;
  W_3AF6: Word;
  B_3AF8: Boolean;
  U_3AF9: Byte; { unreferenced DS:3AF9 }
  B_3AFA: Boolean;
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
procedure LoadFont(S: string; Idx: Integer);
procedure PlayScene(Name: string; FontSeg, BufSeg, DataSeg: Word);

implementation

uses Crt, MASI, U6A, U6_2CB1, U6_3CD7, U6B, U1C, U7B, U7_3530, U7_38A2;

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
  if not MenuSongOn then
  begin
    SongPlaying := False;
    LoadSong(Name);
    StartSong;
    MenuSongOn := True;
    SongPlaying := True;
  end;
end;

procedure StopDriver;
begin
  if MenuSongOn then
  begin
    SongPlaying := False;
    StopSound;
    MenuSongOn := False;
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
  A_3B02[Slot].Dest := Dest;
  A_3B02[Slot].Interval := 70 div Rate;
  A_3B02[Slot].Active := 0;
  A_3B02[Slot].Stamp := 0;
  repeat
    Done := False;
    ReadBlock(F_3A6E, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if Tag = Tag_AN then
      ReadBlock(F_3A6E, V1, Size)
    else if (Tag = Tag_MX) and SoundReady and not SpeakerOnly then
    begin
      NameBuf[0] := Chr(Size);
      ReadBlock(F_3A6E, NameBuf[1], Size);
      StartDriver(NameBuf);
    end
    else if (Tag = Tag_SL) and SoundReady and not SpeakerOnly then
    begin
      if SfxLoaded then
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
        LoadResult := LoadSfxFile(NameBuf, Sfx[I], 16, 7, $40, $55F0);
      end;
      SfxLoaded := True;
      NextVoice := 0;
      StartSong;
    end
    else if (Tag = Tag_ST) and SoundReady then
    begin
      ReadBlock(F_3A6E, B1, 1);
      ReadBlock(F_3A6E, W, 2);
      Longint(Sfx[B1].Unknown45) := W;
      if not SpeakerOnly then
        PlaySfx(B1);
    end
    else if Tag = Tag_11 then
    begin
      A_3B02[Slot].ImagePos := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_00E2(0, Seg, W_39D0);
      Done := True;
    end
    else if Tag = Tag_1L then
    begin
      A_3B02[Slot].ImagePos := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0117(Seg, W_39D0);
      Done := True;
    end
    else if Tag = Tag_FF then
    begin
      A_3B02[Slot].ImagePos := FilePos(F_3A6E) - 4;
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0002(0, Seg);
      Done := True;
    end
    else
      SeekPos(F_3A6E, FilePos(F_3A6E) + Size);
  until Done;
  A_3B02[Slot].LoopPos := FilePos(F_3A6E);
  A_3B02[Slot].DataPos := FilePos(F_3A6E);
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
  SeekPos(F_3A6E, A_3B02[Slot].DataPos);
  Pos := A_3B02[Slot].Dest;
  U4 := 0;
  Done := False;
  repeat
    Played := False;
    ReadBlock(F_3A6E, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if (Tag = Tag_ST) and SoundReady then
    begin
      ReadBlock(F_3A6E, B1, 1);
      ReadBlock(F_3A6E, W, 2);
      Longint(Sfx[B1].Unknown45) := W;
      if not SpeakerOnly then
        PlaySfx(B1);
    end
    else if Tag = Tag_UE then
    begin
      Done := True;
      A_3B02[Slot].Active := 0;
    end
    else if Tag = Tag_RB then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_007E(Pos, Seg);
      SeekPos(F_3A6E, A_3B02[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RC then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0002(0, Seg);
      SeekPos(F_3A6E, A_3B02[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RL then
    begin
      ReadBlock(F_3A6E, Mem[Seg: 0], Size);
      Unpack_0117(Seg, SegA000);
      SeekPos(F_3A6E, A_3B02[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RR then
      SeekPos(F_3A6E, A_3B02[Slot].ImagePos)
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
  A_3B02[Slot].DataPos := FilePos(F_3A6E);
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
    if A_3B02[I].Active <> 0 then
    begin
      Any := True;
      Diff := Ticks;
      Dec(Diff, A_3B02[I].Stamp);
      if Abs(Diff) > A_3B02[I].Interval then
      begin
        A_3B02[I].Stamp := Ticks;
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
      Str(PlayerScore: 0, Tmp);
      Tmp := Tmp + '00';
    end
    else if Ch = #$8D then
      Str(WeaponAmmo[1]: 0, Tmp)
    else if Ch = #$8E then
      Str(WeaponAmmo[2]: 0, Tmp)
    else if Ch = #$8F then
      Str(WeaponAmmo[3]: 0, Tmp)
    else if Ch = #$90 then
      Str(WeaponAmmo[4]: 0, Tmp)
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

procedure LoadFont(S: string; Idx: Integer);
var
  Spare1, Spare2: Longint; { unused locals, keep frame layout }
  P: Integer;
  Len: Integer;
  Spare3: Integer; { unused local, keeps frame layout }
  I: Integer;
  Total: Word;
  SegV, OfsV: Word;
  Hdr: string[19];
  F: File;
  Data: Pointer;
begin
  if Idx > 2 then
    Fatal(2, S);
  if B_39E6[Idx] = 0 then
  begin
    P := Pos('.', S);
    if P > 0 then
      Delete(S, P, Length(S) - P + 1);
    S := S + '.0FN';
    OpenFile(S, F);
    ReadBlock(F, Hdr[1], 19);
    Hdr[0] := #19;
    if Hdr <> Company then
      Fatal(3, S);
    ReadBlock(F, B_39B6[Idx], 1);
    ReadBlock(F, B_39B2[Idx], 1);
    SegV := Seg(P_39CC^);
    W_39C6[Idx] := SegV;
    OfsV := Ofs(P_39CC^);
    W_39C0[Idx] := OfsV;
    Total := 0;
    I := 0;
    while not Eof(F) do
    begin
      ReadBlock(F, Len, 2);
      if Len <= 0 then
        W_36B2[Idx, I] := $FFFF
      else
      begin
        W_36B2[Idx, I] := OfsV;
        Data := Ptr(W_39C6[Idx], W_36B2[Idx, I]);
        ReadRleChunk(F, Data^, Len);
        Inc(OfsV, Len);
        Inc(Total, Len);
        if OfsV > $FA00 then
          Fatal(3, S);
      end;
      Inc(I);
    end;
    W_39BA[Idx] := Total;
    P_39CC := Ptr(SegV, OfsV);
    Close(F);
    if IOResult <> 0 then
      Fatal(8, S);
    B_39E6[Idx] := 1;
  end;
end;

const
  CmdPalette: Char = 'P';
  CmdEnd: Char = 'E';
  CmdSprite: Char = 'L';
  CmdMusic: Char = '*';
  CmdMusicName: Char = '(';
  CmdStopMusic: Char = '-';
  CmdTextAdd: Char = 'A';
  CmdFont: Char = 'X';
  CmdSelectFont: Char = 'F';
  CmdShiftFont: Char = 'R';
  CmdShow: Char = 'S';
  CmdTransition: Char = '?';
  CmdTextPos: Char = 'G';
  CmdText: Char = '@';
  CmdTextExpand: Char = '^';
  CmdTile: Char = 'T';
  CmdWindow: Char = 'W';
  CmdAlign: Char = 'J';
  CmdTime: Char = ']';
  CmdShadow: Char = #$DB;
  CmdRemap: Char = #$B1;
  CmdAnim: Char = #$A6;
  CmdAnimPlay: Char = #$A7;
  CmdNext: Char = 'Q';
  CmdHold: Char = '>';
  CmdFill: Char = ' ';
  CmdLineSpace: Char = '_';
  CmdTextScreen: Char = '|';
  CmdCursor: Char = '"';
  CmdUpCase: Char = 'H';
  CmdYesNo: Char = '#';

{$I+}
procedure PlayScene(Name: string; FontSeg, BufSeg, DataSeg: Word);
var
  Spare1: Longint; { unused local, keeps frame layout }
  PagePos: Longint;
  TablePos: Longint;
  Spare2: Longint; { unused local, keeps frame layout }
  Count: Integer;
  I, J: Integer;
  Spare3: Byte; { unused local, keeps frame layout }
  Hold: Boolean;
  FadeNeeded: Boolean;
  ModeNeeded: Boolean;
  Quit: Boolean;
  ResumeMusic: Boolean;
  MusicName: string[13];
  YesNo: Boolean;
  StopMusic: Boolean;

  procedure LeavePage;
  begin
    case W_3B00 of
      3: ScrollClear;
      4: ;
    else
      FadeOut(15);
    end;
    FadeNeeded := False;
  end;

  procedure RunPage(Page: Integer);
  var
    SavePos: Longint;
    DataPos: Longint;
    TX, TY: Integer;
    I: Integer;
    X, Y: Integer;
    Cmd: Char;
    Color: Byte;
    Slot: Byte;
    Rate: Byte;
    Text: string;
    Anim: Boolean;
    Done: Boolean;

    procedure RevealPage;
    begin
      if ModeNeeded then
      begin
        SetMode13;
        ModeNeeded := False;
      end;
      case W_3B00 of
        1:
          begin
            asm
              mov ax, SegA000
              mov es, ax
              xor di, di
              mov cx, 3E80h
              cld
              db 66h; xor ax, ax
              db 66h; rep stosw
            end;
            Palette(LevelPal);
            Move(LevelPal, PalA, $300);
            Dissolve(W_39D0, 8);
            W_39D0 := SegA000;
          end;
        2:
          begin
            asm
              mov ax, SegA000
              mov es, ax
              xor di, di
              mov cx, 3E80h
              cld
              db 66h; xor ax, ax
              db 66h; rep stosw
            end;
            Palette(LevelPal);
            Move(LevelPal, PalA, $300);
            CircleWipe(W_39D0);
            W_39D0 := SegA000;
          end;
        4:
          begin
            Palette(LevelPal);
            Move(LevelPal, PalA, $300);
            asm
              mov dx, ds
              mov es, SegA000
              mov ds, W_39D0
              xor di, di
              xor si, si
              mov cx, 3E80h
              cld
              db 66h; rep movsw
              mov ds, dx
              mov W_39D0, es
            end;
          end;
      else
        asm
          mov dx, ds
          mov ax, SegA000
          mov es, ax
          mov ax, W_39D0
          mov ds, ax
          xor di, di
          xor si, si
          mov cx, 3E80h
          cld
          db 66h; rep movsw
          mov ds, dx
        end;
        W_39D0 := SegA000;
        FadeIn(LevelPal, 15);
      end;
    end;

  begin
    if FadeNeeded then
      LeavePage;
    YesNo := False;
    ResumeMusic := False;
    StopMusic := False;
    for I := 0 to 7 do
      A_3B02[I].Active := 0;
    Hold := False;
    FadeNeeded := True;
    W_3AF6 := 0;
    Anim := False;
    B_3AF8 := True;
    Ticks := 0;
    L_3B82 := 0;
    W_39DA := 0;
    W_39DE := 319;
    W_39DC := 0;
    W_39E0 := 199;
    W_39E2 := 0;
    W_39E4 := 0;
    W_39D0 := BufSeg;
    asm
      mov ax, W_39D0
      mov es, ax
      db 66h; xor ax, ax
      xor di, di
      mov cx, 3E80h
      db 66h; rep stosw
    end;
    if (Page < 1) or (Page > W_3AEE) then
      Fatal(2, Name);
    SeekPos(F_3A6E, Page * 4 + 25 - 4);
    ReadBlock(F_3A6E, PagePos, 4);
    SeekPos(F_3A6E, PagePos);
    while True do
    begin
      ReadBlock(F_3A6E, Cmd, 1);
      if Cmd = CmdPalette then
      begin
        ReadBlock(F_3A6E, W_3AF0, 2);
        ReadBlock(F_3A6E, W_3AF4, 2);
        if (W_3AF4 < 0) or (W_3AF4 > Count) then
          Fatal(2, Name);
        SavePos := FilePos(F_3A6E);
        SeekPos(F_3A6E, TablePos + 2 + W_3AF4 * 4);
        ReadBlock(F_3A6E, DataPos, 4);
        SeekPos(F_3A6E, DataPos);
        ReadRleChunk(F_3A6E, LevelPal, 0);
        SeekPos(F_3A6E, SavePos);
      end
      else if Cmd = CmdShow then
        RevealPage
      else if Cmd = CmdEnd then
      begin
        if W_39D0 <> SegA000 then
          RevealPage;
        Break;
      end
      else if Cmd = CmdSprite then
      begin
        ReadBlock(F_3A6E, X, 2);
        ReadBlock(F_3A6E, Y, 2);
        ReadBlock(F_3A6E, W_3AF4, 2);
        if (W_3AF4 < 0) or (W_3AF4 > Count) then
          Fatal(2, Name);
        SavePos := FilePos(F_3A6E);
        SeekPos(F_3A6E, TablePos + 2 + W_3AF4 * 4);
        ReadBlock(F_3A6E, DataPos, 4);
        SeekPos(F_3A6E, DataPos);
        ReadRleChunk(F_3A6E, Mem[DataSeg: 0], 0);
        DrawSprite_09B0(X, Y, Mem[DataSeg: 0]);
        SeekPos(F_3A6E, SavePos);
      end
      else if Cmd = CmdTile then
      begin
        ReadBlock(F_3A6E, W_3AF4, 2);
        if (W_3AF4 < 0) or (W_3AF4 > Count) then
          Fatal(2, Name);
        SavePos := FilePos(F_3A6E);
        SeekPos(F_3A6E, TablePos + 2 + W_3AF4 * 4);
        ReadBlock(F_3A6E, DataPos, 4);
        SeekPos(F_3A6E, DataPos);
        ReadRleChunk(F_3A6E, Mem[DataSeg: 0], 0);
        X := MemW[DataSeg: 0];
        Y := MemW[DataSeg: 2];
        for TY := 200 div Y downto 0 do
          for TX := 320 div X downto 0 do
            DrawSprite_09B0(TX * X, TY * Y, Mem[DataSeg: 0]);
        SeekPos(F_3A6E, SavePos);
      end
      else if Cmd = CmdSelectFont then
      begin
        ReadBlock(F_3A6E, W_39D8, 2);
        if B_39E6[W_39D8] = 0 then
          Fatal(2, '');
      end
      else if Cmd = CmdLineSpace then
        ReadBlock(F_3A6E, W_3AFC, 2)
      else if Cmd = CmdTextAdd then
        ReadBlock(F_3A6E, W_39D6, 2)
      else if Cmd = CmdShadow then
      begin
        ReadBlock(F_3A6E, B_39D2, 1);
        ReadBlock(F_3A6E, B_39D4, 1);
      end
      else if Cmd = CmdAlign then
        ReadBlock(F_3A6E, B_3AFE, 1)
      else if Cmd = CmdTransition then
        ReadBlock(F_3A6E, W_3B00, 1)
      else if Cmd = CmdYesNo then
        YesNo := True
      else if Cmd = CmdWindow then
      begin
        ReadBlock(F_3A6E, W_39DA, 2);
        W_39E2 := W_39DA;
        ReadBlock(F_3A6E, W_39DC, 2);
        W_39E4 := W_39DC;
        ReadBlock(F_3A6E, W_39DE, 2);
        ReadBlock(F_3A6E, W_39E0, 2);
      end
      else if Cmd = CmdRemap then
      begin
        ReadBlock(F_3A6E, I, 2);
        MapPalette(LevelPal, XlatTab, I);
        RemapRect(W_39D0, W_39DA, W_39DC, W_39DE, W_39E0, XlatTab);
      end
      else if Cmd = CmdFill then
      begin
        ReadBlock(F_3A6E, Color, 1);
        asm
          mov ax, W_39D0
          mov es, ax
          mov di, W_39DC
          mov dx, di
          shl di, 8
          shl dx, 6
          add di, dx
          add di, W_39DA
          mov bx, W_39DE
          sub bx, W_39DA
          mov al, Color
          mov ah, al
          mov dx, W_39E0
          sub dx, W_39DC
        @row:
          mov cx, bx
          shr cx, 1
          rep stosw
          add di, 140h
          sub di, bx
          dec dx
          jne @row
        end;
      end
      else if Cmd = CmdShiftFont then
      begin
        ReadBlock(F_3A6E, I, 2);
        ShiftFont(I);
      end
      else if Cmd = CmdNext then
        B_3AFA := True
      else if Cmd = CmdTextPos then
      begin
        ReadBlock(F_3A6E, W_39E2, 2);
        ReadBlock(F_3A6E, W_39E4, 2);
      end
      else if Cmd = CmdTime then
      begin
        ReadBlock(F_3A6E, Rate, 1);
        ChainCount := 0;
        W_3AF6 := Rate * 18;
        ReadBlock(F_3A6E, B_3AF8, 1);
      end
      else if Cmd = CmdAnim then
      begin
        ReadBlock(F_3A6E, Slot, 1);
        ReadBlock(F_3A6E, X, 2);
        ReadBlock(F_3A6E, Y, 2);
        ReadBlock(F_3A6E, Rate, 1);
        ReadBlock(F_3A6E, W_3AF4, 2);
        if (W_3AF4 < 0) or (W_3AF4 > Count) then
          Fatal(2, Name);
        SavePos := FilePos(F_3A6E);
        SeekPos(F_3A6E, TablePos + 2 + W_3AF4 * 4);
        ReadBlock(F_3A6E, DataPos, 4);
        SeekPos(F_3A6E, DataPos);
        LoadPage(Slot, Rate, DataSeg, Y * 320 + X);
        SeekPos(F_3A6E, SavePos);
      end
      else if Cmd = CmdUpCase then
        ReadBlock(F_3A6E, B_0702, 1)
      else if Cmd = CmdHold then
        Hold := True
      else if Cmd = CmdAnimPlay then
      begin
        ReadBlock(F_3A6E, Slot, 1);
        A_3B02[Slot].Active := 1;
        Anim := True;
      end
      else if Cmd = CmdFont then
      begin
        ReadBlock(F_3A6E, W_39D8, 2);
        ReadBlock(F_3A6E, Text[0], 1);
        ReadBlock(F_3A6E, Text[1], Ord(Text[0]));
        LoadFont(Text, W_39D8);
      end
      else if Cmd = CmdMusic then
      begin
        ReadBlock(F_3A6E, Text[0], 1);
        ReadBlock(F_3A6E, Text[1], Ord(Text[0]));
        if SoundReady then
        begin
          if StopMusic then
            StopDriver;
          StartDriver(Text);
        end;
      end
      else if Cmd = CmdMusicName then
      begin
        ReadBlock(F_3A6E, MusicName[0], 1);
        ReadBlock(F_3A6E, MusicName[1], Ord(MusicName[0]));
        if SoundReady then
        begin
          if StopMusic then
            StopDriver;
          StartDriver(Text);
        end;
      end
      else if Cmd = CmdStopMusic then
      begin
        if SoundReady then
          StopMusic := True;
      end
      else if Cmd = CmdTextScreen then
      begin
        SetTextMode;
        ReadBlock(F_3A6E, W_3AF4, 2);
        if (W_3AF4 < 0) or (W_3AF4 > Count) then
          Fatal(2, Name);
        SavePos := FilePos(F_3A6E);
        SeekPos(F_3A6E, TablePos + 2 + W_3AF4 * 4);
        ReadBlock(F_3A6E, DataPos, 4);
        SeekPos(F_3A6E, DataPos);
        ReadRleChunk(F_3A6E, Mem[SegB800: 0], 4000);
        SeekPos(F_3A6E, SavePos);
        B_3AFA := True;
      end
      else if Cmd = CmdCursor then
      begin
        ReadBlock(F_3A6E, X, 2);
        ReadBlock(F_3A6E, Y, 2);
        GotoXY(X, Y);
      end
      else if Cmd = CmdText then
      begin
        ReadBlock(F_3A6E, Text[0], 1);
        ReadBlock(F_3A6E, Text[1], Ord(Text[0]));
        NextTextLine(Text);
      end
      else if Cmd = CmdTextExpand then
      begin
        ReadBlock(F_3A6E, Text[0], 1);
        ReadBlock(F_3A6E, Text[1], Ord(Text[0]));
        ExpandText(Text);
        NextTextLine(Text);
      end;
    end;
    Done := False;
    repeat
      Anim := ScanSlots(DataSeg);
      if YesNo then
      begin
        if JoyOn = True then
        begin
          PollJoystick;
          if JoyDirX = -1 then
            Keys[$15] := 1;
          if JoyDirX = 1 then
            Keys[$31] := 1;
        end;
        if (Keys[$01] <> 0) or (Keys[$31] <> 0) then
        begin
          Done := True;
          B_3AFA := True;
          Keys[$01] := 0;
          Keys[$31] := 0;
          B_39EC := False;
        end;
        if (Keys[$15] <> 0) or (Keys[$2C] <> 0) then
        begin
          Inc(W_3AF0);
          if W_3AF0 > W_3AEE then
          begin
            W_3AF0 := W_3AEE;
            Quit := True;
          end;
          Done := True;
          Keys[$15] := 0;
          Keys[$2C] := 0;
          B_39EC := True;
        end;
      end
      else
      begin
        if JoyOn = True then
        begin
          PollJoystick;
          if (JoyDirX = -1) or (JoyDirY = -1) then
            Keys[$48] := 1;
          if (JoyDirX = 1) or (JoyDirY = 1) or ButtonsChanged then
            Keys[$50] := 1;
        end;
        if Keys[$01] <> 0 then
        begin
          Quit := True;
          Done := True;
        end
        else if B_3AF8 then
        begin
          if (Keys[$48] <> 0) or (Keys[$4B] <> 0) or (Keys[$49] <> 0) then
          begin
            if W_3AF0 > 1 then
            begin
              Dec(W_3AF0);
              Done := True;
              B_3AFA := False;
            end;
            Keys[$48] := 0;
            Keys[$49] := 0;
            Keys[$4B] := 0;
            KeyPressed := False;
            Hold := False;
          end
          else if (Keys[$39] <> 0) or (Keys[$50] <> 0) or (Keys[$4D] <> 0) or (Keys[$51] <> 0) or
            (Keys[$1C] <> 0) then
          begin
            Inc(W_3AF0);
            if W_3AF0 > W_3AEE then
            begin
              W_3AF0 := W_3AEE;
              Quit := True;
            end;
            Done := True;
            Hold := False;
            KeyPressed := False;
            Keys[$4D] := 0;
            Keys[$1C] := 0;
            Keys[$50] := 0;
            Keys[$39] := 0;
            Keys[$51] := 0;
          end;
        end;
        if ((W_3AF6 = 0) and not Anim and not B_3AF8) or ((W_3AF6 <> 0) and (ChainCount > W_3AF6)) then
        begin
          Done := True;
          Inc(W_3AF0);
          if W_3AF0 > W_3AEE then
          begin
            W_3AF0 := W_3AEE;
            Quit := True;
          end;
        end;
      end;
    until Done;
    if SfxLoaded then
      FreeSfx;
    LeavePage;
    if StopMusic then
      StopDriver;
    if ResumeMusic then
    begin
      StartDriver(MusicName);
      ResumeMusic := False;
    end;
  end;

begin
  if SoundReady and not SpeakerOnly then
    SongPlaying := True;
  KeyPressed := False;
  B_39EC := False;
  StopMusic := False;
  B_0702 := False;
  FadeNeeded := False;
  DirectVideo := False;
  ModeNeeded := True;
  B_39D2 := False;
  W_3AFC := 0;
  B_3AFE := 0;
  W_3B00 := 0;
  W_39D6 := 0;
  W_3AF0 := 1;
  W_39D8 := $FF;
  Quit := False;
  for I := 0 to 2 do
    B_39E6[I] := 0;
  for I := 0 to 2 do
    for J := 0 to 127 do
      W_36B2[I, J] := $FFFF;
  P_39CC := Ptr(FontSeg, 0);
  if Pos('.', Name) = 0 then
    Name := Name + '.0SC';
  Assign(F_3A6E, Name);
  {$I-}
  Reset(F_3A6E, 1);
  {$I+}
  if IOResult <> 0 then
    B_39EA := False
  else
  begin
    SeekPos(F_3A6E, 19);
    ReadBlock(F_3A6E, TablePos, 4);
    ReadBlock(F_3A6E, W_3AEE, 2);
    SeekPos(F_3A6E, TablePos);
    ReadBlock(F_3A6E, Count, 2);
    B_3AFA := False;
    if KeysInstalled then
    begin
      FillChar(Keys, SizeOf(Keys), 0);
      KeyPressed := False;
    end;
    repeat
      RunPage(W_3AF0);
    until Quit or B_3AFA;
    if StopMusic then
      StopDriver;
    if ResumeMusic then
      StartDriver(MusicName);
    if FadeNeeded then
      FadeOut(15);
    Close(F_3A6E);
    W_39DA := 0;
    W_39DE := 319;
    W_39DC := 0;
    W_39E0 := 199;
    B_39EA := True;
    B_0702 := True;
    NoSound;
  end;
end;

end.
