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
    Pad: Byte; { unused, keeps the frame layout }
  end;

var
  GlyphOfs: array[0..2, 0..127] of Word;
  FontHeight: array[0..2] of Byte;
  FontAdvance: array[0..2] of Byte;
  FontBytes: array[0..2] of Word;
  FontBase: array[0..2] of Word;
  FontDataSeg: array[0..2] of Word;
  FontFree: Pointer;
  DrawSeg: Word;
  ShadowOn: Boolean;
  B_39D3: Byte;
  ShadowColor: Byte;
  TextAdd: Word;
  FontIdx: Integer;
  WinLeft: Integer;
  WinTop: Integer;
  WinRight: Integer;
  WinBottom: Integer;
  TextCurX: Integer;
  TextCurY: Integer;
  FontLoaded: array[0..3] of Byte;
  SceneOpened: Boolean;
  U_39EB: Byte; { unreferenced DS:39EB }
  YesAnswer: Boolean;
  U_39EE: array[$39EE..$3A6D] of Byte;
  SceneFile: File;
  PageCount: Integer;
  CurPage: Integer;
  MacroSeen: Integer;
  ChunkIdx: Word;
  PageTicks: Word;
  KeysAdvance: Boolean;
  U_3AF9: Byte; { unreferenced DS:3AF9 }
  SceneDone: Boolean;
  LineSpacing: Integer;
  TextAlign: Byte;
  Transition: Integer;
  AnimSlots: array[0..7] of TSlot;
  LastScanTick: Longint;

const
  UpCaseText: Boolean = False;

procedure BlitImage(X, Y: Integer; var Src);
procedure DrawGlyphColor(X, Y: Integer; Color: Byte; var Src);
procedure DrawGlyphKey(X, Y: Integer; var Src);
procedure DrawGlyphAdd(X, Y: Integer; Add: Word; var Src);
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

{ Decodes a delta image chunk from segment SrcSeg into DrawSeg at Dest: a skip count (255 = 16-bit count follows), then
  a run: fill with the next byte (control >= $40), copy from the row above (control $20..$3F) or literal bytes
  (below $20); bit 7 of the control byte means another run follows without a skip. Ends at control 0 or offset $FA00. }
procedure UnpackDeltaAbove(Dest, SrcSeg: Word); assembler;
asm
  cld
  push ds
  mov ax, DrawSeg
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

{ As UnpackDeltaAbove without the copy-from-above run (control >= $40 fill, otherwise literal). }
procedure UnpackDelta(Dest, SrcSeg: Word); assembler;
asm
  cld
  push ds
  mov ax, DrawSeg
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

{ Plain RLE: a byte below $80 copies that many bytes, $80 + n repeats the next byte n times, 0 ends. }
procedure UnpackRle(DestOfs, SrcSeg, DestSeg: Word); assembler;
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

{ RLE decoder for full pictures: runs, literals (byte $FF in a literal copies the pixel above) and runs that copy the
  row above; fills DestSeg from offset 0 to $FA00. }
procedure UnpackRleAbove(SrcSeg, DestSeg: Word); assembler;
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

{ Loads and starts the song of a scene unless a menu song already plays. }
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

{ Stops and frees the scene song. }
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

{ Starts the animation of AnimSlots[Slot] (picture at screen offset Dest, Rate frames per second): reads chunks of the
  scene file (2-letter tag, 16-bit size) until the first image chunk (11, 1L, FF) and decodes it into DrawSeg. MX starts
  music, SL loads the scene's sound effects, ST plays one, AN is read and ignored, others are skipped. DataPos and
  LoopPos are left after the image; PlaySlot then reads the frames. }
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
  AnimSlots[Slot].Dest := Dest;
  AnimSlots[Slot].Interval := 70 div Rate;
  AnimSlots[Slot].Active := 0;
  AnimSlots[Slot].Stamp := 0;
  repeat
    Done := False;
    ReadBlock(SceneFile, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if Tag = Tag_AN then
      ReadBlock(SceneFile, V1, Size)
    else if (Tag = Tag_MX) and SoundReady and not SpeakerOnly then
    begin
      NameBuf[0] := Chr(Size);
      ReadBlock(SceneFile, NameBuf[1], Size);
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
      ReadBlock(SceneFile, B1, 1);
      for I := 1 to B1 do
      begin
        ReadBlock(SceneFile, NameBuf[0], 1);
        ReadBlock(SceneFile, NameBuf[1], Ord(NameBuf[0]));
        LoadResult := LoadSfxFile(NameBuf, Sfx[I], 16, 7, $40, $55F0);
      end;
      SfxLoaded := True;
      NextVoice := 0;
      StartSong;
    end
    else if (Tag = Tag_ST) and SoundReady then
    begin
      ReadBlock(SceneFile, B1, 1);
      ReadBlock(SceneFile, W, 2);
      Longint(Sfx[B1].PlayRate) := W;
      if not SpeakerOnly then
        PlaySfx(B1);
    end
    else if Tag = Tag_11 then
    begin
      AnimSlots[Slot].ImagePos := FilePos(SceneFile) - 4;
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackRle(0, Seg, DrawSeg);
      Done := True;
    end
    else if Tag = Tag_1L then
    begin
      AnimSlots[Slot].ImagePos := FilePos(SceneFile) - 4;
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackRleAbove(Seg, DrawSeg);
      Done := True;
    end
    else if Tag = Tag_FF then
    begin
      AnimSlots[Slot].ImagePos := FilePos(SceneFile) - 4;
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackDeltaAbove(0, Seg);
      Done := True;
    end
    else
      SeekPos(SceneFile, FilePos(SceneFile) + Size);
  until Done;
  AnimSlots[Slot].LoopPos := FilePos(SceneFile);
  AnimSlots[Slot].DataPos := FilePos(SceneFile);
end;

{ Draws the next frame of animation Slot on the screen by its chunk tag: RB, RC, RL frames (then back to LoopPos), PB, FF,
  1L, 11, RN, [] frames, RR restarts at ImagePos, _E ends the animation, an empty tag (00) is a frame without drawing. }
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
  SeekPos(SceneFile, AnimSlots[Slot].DataPos);
  Pos := AnimSlots[Slot].Dest;
  U4 := 0;
  Done := False;
  repeat
    Played := False;
    ReadBlock(SceneFile, Tag[1], 4);
    Size := Hi shl 8 + Lo;
    Tag[0] := #2;
    if (Tag = Tag_ST) and SoundReady then
    begin
      ReadBlock(SceneFile, B1, 1);
      ReadBlock(SceneFile, W, 2);
      Longint(Sfx[B1].PlayRate) := W;
      if not SpeakerOnly then
        PlaySfx(B1);
    end
    else if Tag = Tag_UE then
    begin
      Done := True;
      AnimSlots[Slot].Active := 0;
    end
    else if Tag = Tag_RB then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackDelta(Pos, Seg);
      SeekPos(SceneFile, AnimSlots[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RC then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackDeltaAbove(0, Seg);
      SeekPos(SceneFile, AnimSlots[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RL then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackRleAbove(Seg, SegA000);
      SeekPos(SceneFile, AnimSlots[Slot].LoopPos);
      Played := True;
    end
    else if Tag = Tag_RR then
      SeekPos(SceneFile, AnimSlots[Slot].ImagePos)
    else if (Tag = Tag_11) or (Tag = Tag_RN) then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackRle(Pos, Seg, SegA000);
      Played := True;
    end
    else if (Tag = Tag_1L) or (Tag = Tag_BA) then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackRleAbove(Seg, DrawSeg);
      Played := True;
    end
    else if Tag = Tag_FF then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackDeltaAbove(0, Seg);
      Played := True;
    end
    else if Tag = Tag_PB then
    begin
      ReadBlock(SceneFile, Mem[Seg: 0], Size);
      UnpackDelta(Pos, Seg);
      Played := True;
    end
    else if Tag = Tag_00 then
      Played := True
    else
      SeekPos(SceneFile, FilePos(SceneFile) + Size);
  until Played or Done;
  AnimSlots[Slot].DataPos := FilePos(SceneFile);
end;

{ Advances every active animation whose interval (timer ticks) has elapsed; True if any is active. }
function ScanSlots(Seg: Word): Boolean;
var
  I: Integer;
  Saved: Longint;
  Any: Boolean;
  Diff: Longint;
begin
  Any := False;
  Saved := FilePos(SceneFile);
  for I := 0 to 7 do
    if AnimSlots[I].Active <> 0 then
    begin
      Any := True;
      Diff := Ticks;
      Dec(Diff, AnimSlots[I].Stamp);
      if Abs(Diff) > AnimSlots[I].Interval then
      begin
        AnimSlots[I].Stamp := Ticks;
        PlaySlot(I, Seg);
      end;
    end;
  LastScanTick := Ticks;
  SeekPos(SceneFile, Saved);
  ScanSlots := Any;
end;

{ Copies a bitmap (word width, word height, then rows) to X, Y of DrawSeg, clipped to the 320 x 200 screen. }
procedure BlitImage(X, Y: Integer; var Src); assembler;
var
  RowSkip, RowLen: Word;
asm
  push ds
  mov ax, DrawSeg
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

{ Draws a glyph (width, height, pixels; 0 transparent) in the single colour Color (text shadow). }
procedure DrawGlyphColor(X, Y: Integer; Color: Byte; var Src); assembler;
var
  Unused: Word; { unused, keeps the frame layout }
asm
  push ds
  mov ax, DrawSeg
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
  add TextCurX, bx
end;

{ Draws a glyph with its own colours, colour 0 transparent. }
procedure DrawGlyphKey(X, Y: Integer; var Src); assembler;
var
  Unused: Word; { unused, keeps the frame layout }
asm
  push ds
  mov ax, DrawSeg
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
  add TextCurX, bx
end;

{ As DrawGlyphKey with the value Add added to every non-zero pixel (palette shift for highlighted text). }
procedure DrawGlyphAdd(X, Y: Integer; Add: Word; var Src); assembler;
var
  Unused: Word; { unused, keeps the frame layout }
asm
  push ds
  mov ax, DrawSeg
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
  add TextCurX, bx
end;

{ Converts text to glyph codes (glyph index + 1): letters, digits, punctuation and the accented characters $80..$A5
  map to the indexes of the .0FN fonts (unknown characters to 126). "@NPAGE", "@CPAGE", "@SCORE" and "@PICK1".."@PICK4"
  become the single codes $8A..$90, which ExpandText replaces by numbers. UpCaseText forces upper case first. }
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
  MacroSeen := 0;
  for I := 1 to Length(S) do
  begin
    Plain := True;
    if UpCaseText then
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
        MacroSeen := 1;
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

{ DecodeMacros without the macros; with UpCaseText lower case letters use the upper case glyphs. }
procedure EncodeText(var S: string);
var
  A, B: Integer;
  I: Integer;
  Idx: Byte;
  Res: string;
  Spare: array[0..3] of Integer; { unused, keeps the frame layout }
begin
  Res[0] := #0;
  for I := 1 to Length(S) do
  begin
    case S[I] of
      'A'..'Z': Idx := Ord(S[I]) - Ord('A');
      'a'..'z':
        if UpCaseText then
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

{ Width of S in the current font in pixels (glyph width + 1; undefined glyphs use FontAdvance). }
function TextWidth(S: string): Integer;
var
  I, Total: Integer;
begin
  EncodeText(S);
  Total := 0;
  for I := 1 to Length(S) do
    if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
      Inc(Total, MemW[FontDataSeg[FontIdx]: GlyphOfs[FontIdx, Ord(S[I])]] + 1)
    else
      Inc(Total, FontAdvance[FontIdx]);
  TextWidth := Total;
end;

{ Replaces the macro codes by text: page count, current page, score followed by "00", ammunition of weapons 1..4. }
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
      Str(PageCount: 0, Tmp)
    else if Ch = #$8B then
      Str(CurPage: 0, Tmp)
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

{ Draws S at X, Y in the current font with optional shadow (ShadowOn) and palette shift (TextAdd low byte). }
procedure DrawText(X, Y: Integer; S: string);
var
  SX, SY, Spare: Integer;
  I: Integer;
  P: Pointer;
begin
  if S <> '' then
  begin
    EncodeText(S);
    TextCurX := X;
    TextCurY := Y;
    if ShadowOn then
    begin
      SX := TextCurX;
      SY := TextCurY;
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphColor(TextCurX - 1, TextCurY + 1, ShadowColor, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
      TextCurX := SX;
      TextCurY := SY;
    end;
    if (TextAdd and $FF) <> 0 then
    begin
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphAdd(TextCurX, TextCurY, TextAdd, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
    end
    else
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphKey(TextCurX, TextCurY, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
  end;
end;

{ Draws S with glyphs one pixel closer together (the approach banner), colour 0 transparent. }
function DrawTextKey(X, Y: Integer; S: string): Integer;
var
  A, B, C: Integer;
  I: Integer;
  P: Pointer;
begin
  if S <> '' then
  begin
    EncodeText(S);
    TextCurX := X;
    TextCurY := Y;
    for I := 1 to Length(S) do
    begin
      if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
      begin
        P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
        DrawGlyphKey(TextCurX, TextCurY, P^);
      end
      else
        Inc(TextCurX, FontAdvance[FontIdx]);
      Dec(TextCurX);
    end;
  end;
end;

{ Draws one line in the text window, left, right or centred by TextAlign 0/1/2. }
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
    if (FontIdx < 0) or (FontIdx > 2) then
      Fatal(3, '');
    case TextAlign of
      1:
        begin
          T0 := 0;
          for I := 1 to Length(S) do
            if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
            begin
              P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
              Inc(T0, P^ + 1);
            end
            else
              Inc(T0, FontAdvance[FontIdx]);
          TextCurX := WinRight - T0;
        end;
      2:
        begin
          T0 := 0;
          for I := 1 to Length(S) do
            if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
            begin
              P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
              Inc(T0, P^ + 1);
            end
            else
              Inc(T0, FontAdvance[FontIdx]);
          TextCurX := (WinRight - WinLeft + 1) div 2 - T0 div 2;
        end;
    else
      TextAlign := 0;
    end;
    if ShadowOn then
    begin
      T0 := TextCurX;
      T1 := TextCurY;
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphColor(TextCurX - 1, TextCurY + 2, ShadowColor, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
      TextCurX := T0;
      TextCurY := T1;
    end;
    if (TextAdd and $FF) <> 0 then
    begin
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphAdd(TextCurX, TextCurY, TextAdd, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
    end
    else
      for I := 1 to Length(S) do
        if GlyphOfs[FontIdx, Ord(S[I])] <> $FFFF then
        begin
          P := Ptr(FontDataSeg[FontIdx], GlyphOfs[FontIdx, Ord(S[I])]);
          DrawGlyphKey(TextCurX, TextCurY, P^);
        end
        else
          Inc(TextCurX, FontAdvance[FontIdx]);
  end;
end;

{ Draws S (when not empty) and moves the text cursor to the next line of the window. }
procedure NextTextLine(S: string); far;
var
  T0, T1: Integer;
begin
  if Length(S) > 0 then
    DrawTextAligned(S);
  Inc(TextCurY, FontHeight[FontIdx] + LineSpacing);
  TextCurX := WinLeft;
end;

{ Marks font slot Idx as not loaded and all its glyphs undefined. }
procedure ClearFont(Idx: Integer);
var
  I: Integer;
begin
  FontLoaded[Idx] := 0;
  for I := 0 to 127 do
    GlyphOfs[Idx, I] := $FFFF;
end;

{ Unloads font Idx and moves the fonts stored after it down in font memory, fixing their glyph offsets. }
procedure ShiftFont(Idx: Integer);
var
  A, B: Word;
  U1, U2: Integer;
  T: Word;
  U3, I, SegV, OfsV, U4, U5, U6, J, K, U7: Integer;
begin
  if FontLoaded[Idx] <> 0 then
  begin
    FontLoaded[Idx] := 0;
    for I := 0 to 127 do
      GlyphOfs[Idx, I] := $FFFF;
    A := FontBase[Idx];
    B := FontBytes[Idx];
    SegV := Seg(FontFree^);
    OfsV := Ofs(FontFree^);
    Move(Mem[SegV: A + B], Mem[SegV: A], $FA00 - B - A);
    for J := 0 to 2 do
      if FontLoaded[J] <> 0 then
        for K := 0 to 127 do
          if GlyphOfs[J, K] <> $FFFF then
            if GlyphOfs[J, K] > A then
            begin
              T := GlyphOfs[J, K] - B;
              GlyphOfs[J, K] := T;
            end;
  end;
end;

{ Loads a .0FN font into slot Idx (0..2): signature "Digital Dimensions" and $1A, advance width, height, then one chunk
  per glyph (word size, RLE data; size 0 = undefined). Glyphs are stored at FontFree in glyph code order. }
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
  if FontLoaded[Idx] = 0 then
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
    ReadBlock(F, FontAdvance[Idx], 1);
    ReadBlock(F, FontHeight[Idx], 1);
    SegV := Seg(FontFree^);
    FontDataSeg[Idx] := SegV;
    OfsV := Ofs(FontFree^);
    FontBase[Idx] := OfsV;
    Total := 0;
    I := 0;
    while not Eof(F) do
    begin
      ReadBlock(F, Len, 2);
      if Len <= 0 then
        GlyphOfs[Idx, I] := $FFFF
      else
      begin
        GlyphOfs[Idx, I] := OfsV;
        Data := Ptr(FontDataSeg[Idx], GlyphOfs[Idx, I]);
        ReadRleChunk(F, Data^, Len);
        Inc(OfsV, Len);
        Inc(Total, Len);
        if OfsV > $FA00 then
          Fatal(3, S);
      end;
      Inc(I);
    end;
    FontBytes[Idx] := Total;
    FontFree := Ptr(SegV, OfsV);
    Close(F);
    if IOResult <> 0 then
      Fatal(8, S);
    FontLoaded[Idx] := 1;
  end;
end;

const
  SceneTablePtrPos = 19; { .0SC header: after the 19 byte signature come TablePos (Longint), PageCount (Word) }
  ScenePageOffsets = 25; { and PageCount page offsets (Longint each) }
  TransFadeIn = 0; { CmdTransition values: entering a page 0 and 3 fade in, 1 dissolve, 2 circle wipe, 4 cut; }
  TransDissolve = 1; { leaving it 3 scrolls the page away, 4 leaves it, anything else fades out }
  TransCircle = 2;
  TransScroll = 3;
  TransCut = 4;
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
{ Plays a .0SC scene page by page (command set and file layout in the engine notes). SceneOpened tells whether the file
  existed. A page ends with Esc (leaves the scene), a forward key, the CmdTime timeout or, on yes/no pages, Y/Z
  (yes) or N/Esc (no); back keys return to the previous page. FontSeg holds the fonts, BufSeg the page being built,
  DataSeg the decode buffer. }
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
    case Transition of
      TransScroll: ScrollClear;
      TransCut: ;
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
      case Transition of
        TransDissolve:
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
            Move(LevelPal, CurPal, $300);
            Dissolve(DrawSeg, 8);
            DrawSeg := SegA000;
          end;
        TransCircle:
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
            Move(LevelPal, CurPal, $300);
            CircleWipe(DrawSeg);
            DrawSeg := SegA000;
          end;
        TransCut:
          begin
            Palette(LevelPal);
            Move(LevelPal, CurPal, $300);
            asm
              mov dx, ds
              mov es, SegA000
              mov ds, DrawSeg
              xor di, di
              xor si, si
              mov cx, 3E80h
              cld
              db 66h; rep movsw
              mov ds, dx
              mov DrawSeg, es
            end;
          end;
      else
        asm
          mov dx, ds
          mov ax, SegA000
          mov es, ax
          mov ax, DrawSeg
          mov ds, ax
          xor di, di
          xor si, si
          mov cx, 3E80h
          cld
          db 66h; rep movsw
          mov ds, dx
        end;
        DrawSeg := SegA000;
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
      AnimSlots[I].Active := 0;
    Hold := False;
    FadeNeeded := True;
    PageTicks := 0;
    Anim := False;
    KeysAdvance := True;
    Ticks := 0;
    LastScanTick := 0;
    WinLeft := 0;
    WinRight := 319;
    WinTop := 0;
    WinBottom := 199;
    TextCurX := 0;
    TextCurY := 0;
    DrawSeg := BufSeg;
    asm
      mov ax, DrawSeg
      mov es, ax
      db 66h; xor ax, ax
      xor di, di
      mov cx, 3E80h
      db 66h; rep stosw
    end;
    if (Page < 1) or (Page > PageCount) then
      Fatal(2, Name);
    SeekPos(SceneFile, Page * 4 + ScenePageOffsets - 4);
    ReadBlock(SceneFile, PagePos, 4);
    SeekPos(SceneFile, PagePos);
    while True do
    begin
      ReadBlock(SceneFile, Cmd, 1);
      if Cmd = CmdPalette then
      begin
        ReadBlock(SceneFile, CurPage, 2);
        ReadBlock(SceneFile, ChunkIdx, 2);
        if (ChunkIdx < 0) or (ChunkIdx > Count) then
          Fatal(2, Name);
        SavePos := FilePos(SceneFile);
        SeekPos(SceneFile, TablePos + 2 + ChunkIdx * 4);
        ReadBlock(SceneFile, DataPos, 4);
        SeekPos(SceneFile, DataPos);
        ReadRleChunk(SceneFile, LevelPal, 0);
        SeekPos(SceneFile, SavePos);
      end
      else if Cmd = CmdShow then
        RevealPage
      else if Cmd = CmdEnd then
      begin
        if DrawSeg <> SegA000 then
          RevealPage;
        Break;
      end
      else if Cmd = CmdSprite then
      begin
        ReadBlock(SceneFile, X, 2);
        ReadBlock(SceneFile, Y, 2);
        ReadBlock(SceneFile, ChunkIdx, 2);
        if (ChunkIdx < 0) or (ChunkIdx > Count) then
          Fatal(2, Name);
        SavePos := FilePos(SceneFile);
        SeekPos(SceneFile, TablePos + 2 + ChunkIdx * 4);
        ReadBlock(SceneFile, DataPos, 4);
        SeekPos(SceneFile, DataPos);
        ReadRleChunk(SceneFile, Mem[DataSeg: 0], 0);
        BlitImage(X, Y, Mem[DataSeg: 0]);
        SeekPos(SceneFile, SavePos);
      end
      else if Cmd = CmdTile then
      begin
        ReadBlock(SceneFile, ChunkIdx, 2);
        if (ChunkIdx < 0) or (ChunkIdx > Count) then
          Fatal(2, Name);
        SavePos := FilePos(SceneFile);
        SeekPos(SceneFile, TablePos + 2 + ChunkIdx * 4);
        ReadBlock(SceneFile, DataPos, 4);
        SeekPos(SceneFile, DataPos);
        ReadRleChunk(SceneFile, Mem[DataSeg: 0], 0);
        X := MemW[DataSeg: 0];
        Y := MemW[DataSeg: 2];
        for TY := 200 div Y downto 0 do
          for TX := 320 div X downto 0 do
            BlitImage(TX * X, TY * Y, Mem[DataSeg: 0]);
        SeekPos(SceneFile, SavePos);
      end
      else if Cmd = CmdSelectFont then
      begin
        ReadBlock(SceneFile, FontIdx, 2);
        if FontLoaded[FontIdx] = 0 then
          Fatal(2, '');
      end
      else if Cmd = CmdLineSpace then
        ReadBlock(SceneFile, LineSpacing, 2)
      else if Cmd = CmdTextAdd then
        ReadBlock(SceneFile, TextAdd, 2)
      else if Cmd = CmdShadow then
      begin
        ReadBlock(SceneFile, ShadowOn, 1);
        ReadBlock(SceneFile, ShadowColor, 1);
      end
      else if Cmd = CmdAlign then
        ReadBlock(SceneFile, TextAlign, 1)
      else if Cmd = CmdTransition then
        ReadBlock(SceneFile, Transition, 1)
      else if Cmd = CmdYesNo then
        YesNo := True
      else if Cmd = CmdWindow then
      begin
        ReadBlock(SceneFile, WinLeft, 2);
        TextCurX := WinLeft;
        ReadBlock(SceneFile, WinTop, 2);
        TextCurY := WinTop;
        ReadBlock(SceneFile, WinRight, 2);
        ReadBlock(SceneFile, WinBottom, 2);
      end
      else if Cmd = CmdRemap then
      begin
        ReadBlock(SceneFile, I, 2);
        MapPalette(LevelPal, XlatTab, I);
        RemapRect(DrawSeg, WinLeft, WinTop, WinRight, WinBottom, XlatTab);
      end
      else if Cmd = CmdFill then
      begin
        ReadBlock(SceneFile, Color, 1);
        asm
          mov ax, DrawSeg
          mov es, ax
          mov di, WinTop
          mov dx, di
          shl di, 8
          shl dx, 6
          add di, dx
          add di, WinLeft
          mov bx, WinRight
          sub bx, WinLeft
          mov al, Color
          mov ah, al
          mov dx, WinBottom
          sub dx, WinTop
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
        ReadBlock(SceneFile, I, 2);
        ShiftFont(I);
      end
      else if Cmd = CmdNext then
        SceneDone := True
      else if Cmd = CmdTextPos then
      begin
        ReadBlock(SceneFile, TextCurX, 2);
        ReadBlock(SceneFile, TextCurY, 2);
      end
      else if Cmd = CmdTime then
      begin
        ReadBlock(SceneFile, Rate, 1);
        ChainCount := 0;
        PageTicks := Rate * 18;
        ReadBlock(SceneFile, KeysAdvance, 1);
      end
      else if Cmd = CmdAnim then
      begin
        ReadBlock(SceneFile, Slot, 1);
        ReadBlock(SceneFile, X, 2);
        ReadBlock(SceneFile, Y, 2);
        ReadBlock(SceneFile, Rate, 1);
        ReadBlock(SceneFile, ChunkIdx, 2);
        if (ChunkIdx < 0) or (ChunkIdx > Count) then
          Fatal(2, Name);
        SavePos := FilePos(SceneFile);
        SeekPos(SceneFile, TablePos + 2 + ChunkIdx * 4);
        ReadBlock(SceneFile, DataPos, 4);
        SeekPos(SceneFile, DataPos);
        LoadPage(Slot, Rate, DataSeg, Y * 320 + X);
        SeekPos(SceneFile, SavePos);
      end
      else if Cmd = CmdUpCase then
        ReadBlock(SceneFile, UpCaseText, 1)
      else if Cmd = CmdHold then
        Hold := True
      else if Cmd = CmdAnimPlay then
      begin
        ReadBlock(SceneFile, Slot, 1);
        AnimSlots[Slot].Active := 1;
        Anim := True;
      end
      else if Cmd = CmdFont then
      begin
        ReadBlock(SceneFile, FontIdx, 2);
        ReadBlock(SceneFile, Text[0], 1);
        ReadBlock(SceneFile, Text[1], Ord(Text[0]));
        LoadFont(Text, FontIdx);
      end
      else if Cmd = CmdMusic then
      begin
        ReadBlock(SceneFile, Text[0], 1);
        ReadBlock(SceneFile, Text[1], Ord(Text[0]));
        if SoundReady then
        begin
          if StopMusic then
            StopDriver;
          StartDriver(Text);
        end;
      end
      else if Cmd = CmdMusicName then
      begin
        ReadBlock(SceneFile, MusicName[0], 1);
        ReadBlock(SceneFile, MusicName[1], Ord(MusicName[0]));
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
        ReadBlock(SceneFile, ChunkIdx, 2);
        if (ChunkIdx < 0) or (ChunkIdx > Count) then
          Fatal(2, Name);
        SavePos := FilePos(SceneFile);
        SeekPos(SceneFile, TablePos + 2 + ChunkIdx * 4);
        ReadBlock(SceneFile, DataPos, 4);
        SeekPos(SceneFile, DataPos);
        ReadRleChunk(SceneFile, Mem[SegB800: 0], 4000);
        SeekPos(SceneFile, SavePos);
        SceneDone := True;
      end
      else if Cmd = CmdCursor then
      begin
        ReadBlock(SceneFile, X, 2);
        ReadBlock(SceneFile, Y, 2);
        GotoXY(X, Y);
      end
      else if Cmd = CmdText then
      begin
        ReadBlock(SceneFile, Text[0], 1);
        ReadBlock(SceneFile, Text[1], Ord(Text[0]));
        NextTextLine(Text);
      end
      else if Cmd = CmdTextExpand then
      begin
        ReadBlock(SceneFile, Text[0], 1);
        ReadBlock(SceneFile, Text[1], Ord(Text[0]));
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
            Keys[ScanY] := 1;
          if JoyDirX = 1 then
            Keys[ScanN] := 1;
        end;
        if (Keys[ScanEsc] <> 0) or (Keys[ScanN] <> 0) then
        begin
          Done := True;
          SceneDone := True;
          Keys[ScanEsc] := 0;
          Keys[ScanN] := 0;
          YesAnswer := False;
        end;
        if (Keys[ScanY] <> 0) or (Keys[ScanZ] <> 0) then
        begin
          Inc(CurPage);
          if CurPage > PageCount then
          begin
            CurPage := PageCount;
            Quit := True;
          end;
          Done := True;
          Keys[ScanY] := 0;
          Keys[ScanZ] := 0;
          YesAnswer := True;
        end;
      end
      else
      begin
        if JoyOn = True then
        begin
          PollJoystick;
          if (JoyDirX = -1) or (JoyDirY = -1) then
            Keys[ScanUp] := 1;
          if (JoyDirX = 1) or (JoyDirY = 1) or ButtonsChanged then
            Keys[ScanDown] := 1;
        end;
        if Keys[ScanEsc] <> 0 then
        begin
          Quit := True;
          Done := True;
        end
        else if KeysAdvance then
        begin
          if (Keys[ScanUp] <> 0) or (Keys[ScanLeft] <> 0) or (Keys[ScanPgUp] <> 0) then
          begin
            if CurPage > 1 then
            begin
              Dec(CurPage);
              Done := True;
              SceneDone := False;
            end;
            Keys[ScanUp] := 0;
            Keys[ScanPgUp] := 0;
            Keys[ScanLeft] := 0;
            KeyPressed := False;
            Hold := False;
          end
          else if (Keys[ScanSpace] <> 0) or (Keys[ScanDown] <> 0) or (Keys[ScanRight] <> 0) or (Keys[ScanPgDn] <> 0) or
            (Keys[ScanEnter] <> 0) then
          begin
            Inc(CurPage);
            if CurPage > PageCount then
            begin
              CurPage := PageCount;
              Quit := True;
            end;
            Done := True;
            Hold := False;
            KeyPressed := False;
            Keys[ScanRight] := 0;
            Keys[ScanEnter] := 0;
            Keys[ScanDown] := 0;
            Keys[ScanSpace] := 0;
            Keys[ScanPgDn] := 0;
          end;
        end;
        if ((PageTicks = 0) and not Anim and not KeysAdvance) or ((PageTicks <> 0) and (ChainCount > PageTicks)) then
        begin
          Done := True;
          Inc(CurPage);
          if CurPage > PageCount then
          begin
            CurPage := PageCount;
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
  YesAnswer := False;
  StopMusic := False;
  UpCaseText := False;
  FadeNeeded := False;
  DirectVideo := False;
  ModeNeeded := True;
  ShadowOn := False;
  LineSpacing := 0;
  TextAlign := 0;
  Transition := TransFadeIn;
  TextAdd := 0;
  CurPage := 1;
  FontIdx := $FF;
  Quit := False;
  for I := 0 to 2 do
    FontLoaded[I] := 0;
  for I := 0 to 2 do
    for J := 0 to 127 do
      GlyphOfs[I, J] := $FFFF;
  FontFree := Ptr(FontSeg, 0);
  if Pos('.', Name) = 0 then
    Name := Name + '.0SC';
  Assign(SceneFile, Name);
  {$I-}
  Reset(SceneFile, 1);
  {$I+}
  if IOResult <> 0 then
    SceneOpened := False
  else
  begin
    SeekPos(SceneFile, SceneTablePtrPos);
    ReadBlock(SceneFile, TablePos, 4);
    ReadBlock(SceneFile, PageCount, 2);
    SeekPos(SceneFile, TablePos);
    ReadBlock(SceneFile, Count, 2);
    SceneDone := False;
    if KeysInstalled then
    begin
      FillChar(Keys, SizeOf(Keys), 0);
      KeyPressed := False;
    end;
    repeat
      RunPage(CurPage);
    until Quit or SceneDone;
    if StopMusic then
      StopDriver;
    if ResumeMusic then
      StartDriver(MusicName);
    if FadeNeeded then
      FadeOut(15);
    Close(SceneFile);
    WinLeft := 0;
    WinRight := 319;
    WinTop := 0;
    WinBottom := 199;
    SceneOpened := True;
    UpCaseText := True;
    NoSound;
  end;
end;

end.
