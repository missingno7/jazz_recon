unit Menus;
{ Menus, options, episode selection and endings. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V-,X+}

interface

type
  THiScore = record
    Name: string[7];
    Score: Longint;
  end;
  { CONFIG.000, 32 bytes, written and read field by field (SaveConfig, LoadConfig):
      JoyOn, GravisPad                        Byte each
      keys left, right, up, down, jump, fire, special, extra = KeyCfg[2, 3, 0, 1, 6, 4, 5, 7]   Byte each
      JoyMinX, JoyMaxX, JoyMinY, JoyMaxY      Integer each
      ColorAnimMode, ColorAnimOn, ColorAnimSlow, MusicVolume, SfxVolume   Byte each
      SpeakerSfxOn, DetailLevel               Integer each
      Test8086                                Byte
      offset of this field (28)               Longint; LoadConfig accepts a file only if its size is this + 4 }
  { Menu or dialog box: frame rectangle, selected item Cur (Prev = item last drawn highlighted), index of the
    last item, item height in pixels and Style ($FF main menu with idle time-out, 1 options menu with value
    column, 0 dialog); Unk35 and Unk240 are never accessed. }
  TMenu = record
    Left, Top, Right, Bottom: Integer;
    Cur: ShortInt;
    Prev: ShortInt;
    Last, ItemH, Style: Byte;
    Title: string[39];
    Unk35: array[0..10] of Byte;
    Items: array[0..15] of string[31];
    Unk240: array[0..4] of Byte;
  end;
const
  TitleFxOn: Boolean = True;
  AttractStep: Word = 1;
  EpisodeChars: array[0..10] of Char = '123456ABCXZ';
  Unused001F: Byte = 0; { unreferenced DS:001F }
  DefaultNames: array[0..9] of string[7] = ('ARJAN','CLIFF','NICK','ROBERT','TIM','MARK','NIGEL','MIKE','CRAIG','JAMES');
  EpisodeName: array[0..10] of string[20] = ('TURTLE TERROR',
   'BALLISTIC BUNNY',
   'RABBITS REVENGE',
   'GENE MACHINE',
   'THE CHASE IS ON',
   'THE FINAL CLASH',
   'OUTTA DIS WORLD',
   'TURTLE SOUP',
   'WILD WABBIT',
   'HOLIDAY HARE',
   'BONUS LEVELS');
  MenuY: array[0..10] of Integer = (47, 61, 75, 89, 103, 117, 131, 145, 159, 173, 159);
  MenuX: array[0..10] of Integer = (8, 8, 8, 8, 8, 8, 8, 8, 8, 8, 156);
var
  TitleFxFrame: Integer;
  TitleFxTick: Integer;
  MainMenu: TMenu;
  OptMenu: TMenu;
  Dlg: TMenu;
  U_1D4E: array[1..2] of Byte; { unreferenced DS:1D4E }
  MenuPicReload: Boolean;
  MenuDrawn: Boolean;
  Unused1D52: Byte; { unreferenced DS:1D52 }
  AskEscaped: Byte;
  ColorAnimMode: Byte;
  PrevMenuJoyY: Integer;
  Unread1D58: Byte;
var
  Unread1D5A: Byte;
  CheatEpisode: Integer;
  CheatSceneName: string[5];
  SplatBackPages: Boolean;
  PlayerName: string[7];
  HiScores: array[0..9] of THiScore;
  DropStepCount: Word;
  DropBaseX: array[0..511] of Byte;
  DropY: array[0..511] of Byte;
  DropState: array[0..511] of Word;
  DropSaved: array[0..511] of Byte;
  ScrollColSave: array[0..24] of Word;
  ScrollColOfs: Word;
  MenuIdx: Integer;
  U_281E: array[1..2] of Byte; { unreferenced DS:281E }
  U_2820: Byte; { unreferenced DS:2820 }
  SaveMarker: Byte;
  BufSeg: array[0..6] of Word;
  SliceNo: Integer;
  U_2832: array[1..2] of Byte; { unreferenced DS:2832 }
  PointAX: Word;
  PointBX: Word;
  PointAVal: Word;
  PointBVal: Word;
  ScanColA: Integer;
  ScanColB: Integer;
  ScanRowA: Integer;
  ScanRowB: Integer;
  ScanOfsA: Word;
  ScanOfsB: Word;
  ScanStateA: Integer;
  ScanStateB: Integer;
  U_284C: array[1..2] of Byte; { unreferenced DS:284C }
  ScanSeg: Word;
procedure MainMenuLoop;

implementation

uses Crt, Dos, VMode, Globals, MASI, DrvLoad, Audio, Vga, U6A, MacroJoy, Clock, Keyboard, InGame, Loader,
  Bonus, Game, Scenes;

const
  EvSelect = $457; { menu events returned by RunMenu and the dialogs: select (Enter, Space, button) }
  EvBack = -111; { Esc }
  EvIdle = $BBE; { idle time-out of the main menu, starts the attract cycle }
  MmNewGame = 0; { main menu items (MainMenu.Cur) }
  MmLoadGame = 1;
  MmInstructions = 2;
  MmOptions = 3;
  MmOrder = 4;
  MmQuit = 5;
  OptMusic = 0; { options menu items (OptMenu.Cur) }
  OptSfx = 1;
  OptJoystick = 2;
  OptKeys = 3;
  OptDetail = 4;
  OptColors = 5;
  OptDone = 6;
  EpisodeBonus = 10; { episode menu entry BONUS LEVELS }
  BonusEpisodeNo = 999; { EpisodeNo of the bonus-level run ($3E7) }
  ActDirect = $AF; { episode menu: an entry was picked by its letter or digit; Dir - 1 is the entry }
  CheatBase = $FF; { CheatEpisode = EpisodeNo + CheatBase requests the ending of that episode }

procedure BonusStats; forward;

{ ======== Holiday snow: 512 flakes falling over the menu picture ======== }

{ Holiday-season snow: gives flake I a random start. Flakes 0..255 are the slow layer (1 pixel per step), 256..511 the fast
  layer (2 pixels per step); a step is one StepDrops call, made by every DrawTitleFx.
  DropBaseX is the base column (x + x div 4 gives 0..318), DropState the wobble state: bits 0-9 the sine phase (1024 per
  turn), bits 10-13 the phase speed plus 8, so the phase moves by (bits - 8) per step. Seeding draws 12 bits, so the speed is
  always -8..-5: every flake sways the same way, a full sine period every 128..205 steps. The flake is drawn at column base +
  16 sin(phase), clamped to 0..319, in row DropY (0..199). Once bit 14 of DropState is set the low bits are the column of a
  flake that slides down over the picture instead. }
procedure SeedDrop(I: Integer);
begin
  DropY[I] := Random(190);
  DropBaseX[I] := Random(255);
  DropState[I] := Random($1000);
  DropSaved[I] := $EF;
end;

{ Starts all 512 snow flakes at random heights. }
procedure InitDrops;
var
  I: Integer;
begin
  DropStepCount := 0;
  for I := 0 to 511 do
    SeedDrop(I);
end;

{ Restarts flake I near the top of the screen. }
procedure RespawnDrop(I: Integer);
begin
  DropY[I] := Random(10);
  DropBaseX[I] := Random(256);
  DropState[I] := Random($1000);
  DropSaved[I] := $EF;
end;

{ Removes every flake pixel (colour $F7) from the visible page, writing back the pixel each flake remembered, and
  reseeds all flakes (called before a page is redrawn or copied). }
procedure RestoreDrops;
var
  I: Integer;
  W: Word;
  Pos: Word;
  Phase: Word;
  Amp: Integer;
  Unused1: Integer; { unused, keeps the frame layout }
  XS: Integer;
  XN: Integer;
  X: Integer;
  Y: Integer;
  Unused2, Unused3, Unused4, Unused5: Integer; { unused, keeps the frame layout }
begin
  if HolidaySeason then
    for I := 0 to 511 do
    begin
      Y := DropY[I];
      W := DropState[I];
      if (I <= 255) and (W >= $4000) then
      begin
        X := W and $3FFF;
        Pos := Y * 320 + X;
        if (Pos >= $F8BE) or (Y > 198) then
        begin
          RespawnDrop(I);
          Continue;
        end;
        if (DropSaved[I] <> $EF) and (Mem[SegA000:Pos] = $F7) then
          Mem[SegA000:Pos] := DropSaved[I];
        SeedDrop(I);
      end
      else
      begin
        X := DropBaseX[I];
        X := X + X shr 2;
        Phase := W and $3FF;
        Amp := ((W shr 10) and $F) - 8;
        XS := SinMul(16, Phase) + X;
        if XS > 319 then
          XS := 319;
        if XS < 0 then
          XS := 0;
        Pos := Y * 320 + XS;
        if (Pos < $F9FF) and (DropSaved[I] <> $EF) and (Mem[SegA000:Pos] = $F7) then
          Mem[SegA000:Pos] := DropSaved[I];
        SeedDrop(I);
      end;
    end;
end;

{ One animation step of the snow (holiday season only). A falling flake draws one white pixel ($F7, palette entry 63, 63, 63)
  on the visible page and remembers the pixel it covers (DropSaved, $EF = none); the next step puts that pixel back before the
  flake moves. A flake that has left the bottom (row > 199) restarts at the top (RespawnDrop, row 0..9).
  A slow-layer flake that would land on a picture pixel (colour above 15, that is not plasma) switches to sliding: each step
  it moves one row down, or one row down and one column aside, into pixels below 16; when it cannot (or on the last row) it
  settles (Splat) as a permanent $F7 pixel in the visible page and page 6 (and in pages 7 and 8 when SplatBackPages), but only
  onto a pixel below $10. Fast-layer flakes never slide or settle. }
procedure StepDrops;

  procedure Splat(Pos: Word);
  begin
    if Mem[SegA000:Pos] >= $10 then
      Exit;
    if SplatBackPages then
    begin
      Mem[segscr[7]:Pos] := $F7;
      Mem[segscr[8]:Pos] := $F7;
    end;
    Mem[SegA000:Pos] := $F7;
    Mem[segscr[6]:Pos] := $F7;
  end;

var
  I: Integer;
  W: Word;
  Pos: Word;
  Phase: Word;
  Amp: Integer;
  Unused1: Integer; { unused, keeps the frame layout }
  XS: Integer;
  XN: Integer;
  X: Integer;
  Y: Integer;
  Unused2, Unused3, Unused4, Unused5: Integer; { unused, keeps the frame layout }
begin
  if HolidaySeason then
  begin
    Inc(DropStepCount);
    for I := 0 to 511 do
    begin
      Y := DropY[I];
      W := DropState[I];
      if (I <= 255) and (W >= $4000) then
      begin
        X := W and $3FFF;
        Pos := Y * 320 + X;
        if (Pos >= $F8BE) or (Y > 198) or (X > 319) then
        begin
          RespawnDrop(I);
          Continue;
        end;
        if (DropSaved[I] <> $EF) and (Mem[SegA000:Pos] = $F7) then
          Mem[SegA000:Pos] := DropSaved[I];
        if Mem[SegA000:Pos + 320] < $10 then
          Inc(Y)
        else if (X > 0) and (Mem[SegA000:Pos + 319] < $10) then
        begin
          Dec(X);
          Inc(Y);
        end
        else if (X < 319) and (Mem[SegA000:Pos + 321] < $10) then
        begin
          Inc(X);
          Inc(Y);
        end
        else
        begin
          Splat(Pos);
          RespawnDrop(I);
          Continue;
        end;
        Pos := Y * 320 + X;
        if Y = 199 then
        begin
          Splat(Pos);
          RespawnDrop(I);
          Continue;
        end;
        DropSaved[I] := Mem[SegA000:Pos];
        Mem[SegA000:Pos] := $F7;
        DropState[I] := X + $4000;
        DropY[I] := Y;
      end
      else
      begin
        X := DropBaseX[I];
        X := X + X shr 2;
        Phase := W and $3FF;
        Amp := ((W shr 10) and $F) - 8;
        XS := SinMul(16, Phase) + X;
        if XS > 319 then
          XS := 319;
        if XS < 0 then
          XS := 0;
        Pos := Y * 320 + XS;
        if (Pos < $F9FF) and (DropSaved[I] <> $EF) and (Mem[SegA000:Pos] = $F7) then
          Mem[SegA000:Pos] := DropSaved[I];
        DropState[I] := ((Phase + Amp) and $3FF) + ((Amp + 8) shl 10);
        XN := SinMul(16, DropState[I] and $3FF) + X;
        if XN > 319 then
          XN := 319;
        if XN < 0 then
          XN := 0;
        if I > 255 then
          Inc(Y, 2)
        else
          Inc(Y);
        Pos := Y * 320 + XN;
        if Y > 199 then
          RespawnDrop(I)
        else
        begin
          if Pos < $F9FF then
            if (I <= 255) and (Mem[SegA000:Pos] > 15) then
              DropState[I] := XN + $4000
            else
            begin
              DropSaved[I] := Mem[SegA000:Pos];
              Mem[SegA000:Pos] := $F7;
            end;
          DropY[I] := Y;
        end;
      end;
    end;
  end;
end;

{ ======== Title effect: plasma colour animation of the menu picture ======== }

{ Builds the 256 x 256 sine-sum texture of the title effect in the segment Page (the byte of column c, row r is at offset
  Random(128) + 256 r + c, wrapping inside the segment), restarts the effect (TitleFxFrame 0) and, in the holiday season, the
  snow.
  With x = c - 128 and y = r - 128 (-128..127), dx = |x| shr 1 and dy = |y| shr 1 (0..64) and S = SinTab (round(32767 sin(2 pi
  i / 1024))):
    texel = (S[(dx * dy) and 3FFh] + S[(16 x + 256) and 3FFh] + S[16 y and 3FFh]) div 4096
  The sum is a 16-bit Integer (it can wrap) and div truncates towards zero, so a texel is -8..7, stored as a byte. The first
  term is a radial moire, the others a cosine over 64 columns and a sine over 64 rows. Only the low 4 bits matter later. }
procedure DrawPlasma(Page: Word);

  function HalfSqrt(N: Longint): Integer; assembler;
  asm
    db 66h; xor ax,ax
    db 66h; mov bx,1; dw 0
    db 66h; mov cx,word ptr N
  @1:
    db 66h; sub cx,bx
    js @2
    db 66h; add bx,2
    db 66h; inc ax
    db 66h; sub cx,bx
    js @2
    db 66h; add bx,2
    db 66h; inc ax
    jmp @1
  @2:
    sar ax,1
  end;

var
  Y, X: Integer;
  A, B: Integer;
  Ofs: Word;
  Tab: array[0..255] of Integer;
begin
  for X := 0 to 255 do
    Tab[X] := HalfSqrt((X - 128) * (X - 128));
  Ofs := Random(128);
  for Y := -128 to 127 do
  begin
    B := SinTab[((Y shl 4) + $100) and $3FF];
    A := Tab[Y + 128];
    for X := -128 to 127 do
    begin
      Mem[Page:Ofs] := (SinTab[(Tab[X + 128] * A) and $3FF] + B + SinTab[(X shl 4) and $3FF]) div $1000;
      Inc(Ofs, 256);
    end;
    Inc(Ofs);
  end;
  TitleFxFrame := 0;
  if HolidaySeason then
    InitDrops;
end;

{ One frame of the animated title background, followed by a snow step in the holiday season. First waits for the 70 Hz tick
  counter SubSecond to change (at most one frame per tick, which paces every menu loop).
  The effect only recolours: where the menu picture (segscr[6], read through FS) has the colour indices 0..15, which are a
  ping-pong ramp of one hue (0..8..1 in the palette), the plasma colour (T1 + T2) and 15 is written; the other pixels are not
  touched. T1 and T2 are texels of the texture of DrawPlasma (segscr[5]) read through two 160 x 100 windows whose origins
  (column, row) move with f = TitleFxFrame (radians, Real arithmetic):
    window 1: (round(48 + 48 cos(f / 256)), round(48 + 47 sin(f / 192)))
    window 2: (round(48 + 48 sin(f / 144)), round(48 + 47 cos(f / 128)))
  Window row k, byte j colours the screen pixel pair (2j, 2j + 1) of scan line 2k + (f and 1): the windows are stretched 2
  times horizontally, and only one scan line of each pair is written per call (the parity alternates), so a picture takes 2
  calls and the two interleaved halves come from window positions one frame apart.
  The test is one word compare per pixel pair: the pair is recoloured unless its right pixel is above 15, or is 15 with the
  left one above 15; so a pair with a left pixel above 15 and a right pixel below 15 loses the left one. }
procedure DrawTitleFx(Page: Word);
var
  A, B: Integer;
  SegSrc, SegMap: Word;
begin
  if SubSecond = TitleFxTick then
    repeat
    until SubSecond <> TitleFxTick;
  TitleFxTick := SubSecond;
  if TitleFxOn then
  begin
    SegSrc := segscr[5];
    SegMap := segscr[6];
    A := Round((Cos(TitleFxFrame / 256) * 48 + 48) + Round(Sin(TitleFxFrame / 192) * 47 + 48) * 256);
    B := Round((Sin(TitleFxFrame / 144) * 48 + 48) + Round(Cos(TitleFxFrame / 128) * 47 + 48) * 256 - A);
    asm
      mov di,TitleFxFrame
      and di,1
      je @1
      mov di,320
    @1:
      mov ax,SegMap
      db 8Eh,0E0h
      cld
      mov ax,Page
      mov es,ax
      mov ax,A
      mov bx,B
      push ds
      mov dx,SegSrc
      mov ds,dx
      mov si,ax
      push bp
      mov cx,0F0Fh
      mov dx,100
    @2:
      mov bp,20
    @3:
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @4
      mov al,[si]
      add al,[bx+si]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @4:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @5
      mov al,[si+1]
      add al,[bx+si+1]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @5:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @6
      mov al,[si+2]
      add al,[bx+si+2]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @6:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @7
      mov al,[si+3]
      add al,[bx+si+3]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @7:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @8
      mov al,[si+4]
      add al,[bx+si+4]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @8:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @9
      mov al,[si+5]
      add al,[bx+si+5]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @9:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @10
      mov al,[si+6]
      add al,[bx+si+6]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @10:
      add di,2
      db 64h
      mov ax,word ptr [di]
      cmp ax,cx
      ja @11
      mov al,[si+7]
      add al,[bx+si+7]
      and al,0Fh
      mov ah,al
      mov es:[di],ax
    @11:
      add di,2
      add si,8
      dec bp
      je @12
      jmp @3
    @12:
      add si,96
      add di,320
      dec dx
      je @13
      jmp @2
    @13:
      pop bp
      pop ds
    end;
    Inc(TitleFxFrame);
    if HolidaySeason then
      StepDrops;
  end;
end;

{ ======== Idle loops and the text-mode exit screen ======== }

{ Erases settled snow ($F7 pixels) above row 68 of every column, on the visible page and page 6. }
procedure ClearSnowCols;
var
  Unused1: Integer; { unused, keeps the frame layout }
  I: Integer;
  Unused2, Unused3: Integer; { unused, keeps the frame layout }
  Pos: Word;
  Zero: Byte;
  Cnt: Integer;
begin
  for I := 0 to 319 do
  begin
    Pos := I + $5500;
    Zero := 0;
    Cnt := $44;
    while (Cnt > 0) and (Pos > 320) and (Mem[SegA000:Pos] = $F7) do
    begin
      Mem[SegA000:Pos] := 0;
      Mem[segscr[6]:Pos] := 0;
      Dec(Pos, 320);
    end;
  end;
end;

{ Runs the title effect until a key or a joystick button is pressed. The key test is one table entry per loop pass:
  Keys[LoopIdx] with LoopIdx cycling through 0..88 (the title effect runs once per cycle), so a press is noticed within
  one cycle. }
procedure AnimUntilKey;
begin
  FillChar(Keys, SizeOf(Keys), 0);
  LoopIdx := 0;
  repeat
    Inc(LoopIdx);
    if LoopIdx > 88 then
    begin
      DrawTitleFx(SegA000);
      LoopIdx := 0;
      if JoyOn = True then
      begin
        PollJoystick;
        if ButtonsChanged then
          Break;
      end;
    end;
  until Keys[LoopIdx] <> 0;
  FillChar(Keys, SizeOf(Keys), 0);
end;

{ As AnimUntilKey but also ends once TimeLeft (a countdown of the game clock) has dropped by N. }
procedure AnimWait(N: Integer);
var
  Limit: Longint;
begin
  FillChar(Keys, SizeOf(Keys), 0);
  Limit := TimeLeft - N;
  LoopIdx := 0;
  repeat
    Inc(LoopIdx);
    if LoopIdx > 88 then
    begin
      DrawTitleFx(SegA000);
      LoopIdx := 0;
      if JoyOn = True then
      begin
        PollJoystick;
        if ButtonsChanged then
          Break;
      end;
    end;
  until (Keys[LoopIdx] <> 0) or (TimeLeft < Limit);
  FillChar(Keys, SizeOf(Keys), 0);
end;

{ Exit effect on the DOS text screen (80 x 25 character and attribute cells): a slanted one-cell stroke moves from left to
  right, one step per vertical retrace, 90 steps. In step s the cell of row r (0..24) at column s - r is highlighted (only
  columns 0..79): foreground colour 15 on its old background. The cells of the previous step are restored from ScrollColSave
  first. Ends after the last step or at a key press (tested from the second step on). }
procedure SweepTextHighlight; assembler;
asm
  mov KeyPressed,0
  mov es,SegB800
  xor di,di
  mov si,offset ScrollColSave
  mov ScrollColOfs,0
@1:
  mov dx,3DAh
@2:
  in al,dx
  test al,8
  jnz @2
@3:
  in al,dx
  test al,8
  jz @3
  cmp ScrollColOfs,0
  je @5
  mov di,ScrollColOfs
  sub di,2
  mov cx,25
  xor bx,bx
@4:
  mov ax,[bx+si]
  mov es:[di],ax
  add bx,2
  add di,158
  loop @4
  mov ah,1
  int 16h
  jnz @9
@5:
  mov di,ScrollColOfs
  cmp di,180
  jae @9
  mov cx,25
  xor bx,bx
  mov dx,di
  shr dx,1
@6:
  mov ax,es:[di]
  mov [bx+si],ax
  cmp dx,0
  js @7
  cmp dx,80
  jae @7
  and ah,0F0h
  add ah,0Fh
  mov es:[di],ax
@7:
  dec dx
  add bx,2
  add di,158
  loop @6
  add ScrollColOfs,2
  cmp ScrollColOfs,182
  jbe @1
@9:
end;

{ Leaves the program: fades the music and effects volumes out (-8 per retrace, down to 1), shuts the sound driver, shows the
  text screen ENDING.000 (4000 bytes of character and attribute pairs, stored obfuscated: screen byte i is (b - c) xor c, with
  b the file byte and c = (4000 - i) and $FF), writes a DOS prompt on the bottom line (only when PROMPT is $P$G: the directory
  of the program with the last backslash replaced by >, else nothing), runs the highlight sweep (SweepTextHighlight), puts the
  cursor one line up and halts. }
procedure ExitScreen;
var
  I, J: Word;
  Unused1, Unused2, Unused3: Integer; { unused, keeps the frame layout }
  Prompt: string;
  S1, S2, S3: string;
  Y: Integer;
  F: File;
begin
  NoSound;
  if SoundReady and not SpeakerOnly and (MusicVolume > 1) then
    repeat
      WaitRetrace;
      if MusicVolume > 8 then
        Dec(MusicVolume, 8)
      else
        MusicVolume := 1;
      if SfxVolume > 8 then
        Dec(SfxVolume, 8)
      else
        SfxVolume := 1;
      SetMusicVolume(MusicVolume);
      SetSfxVolume(SfxVolume);
      PollMusic;
    until MusicVolume = 1;
  if SoundReady and not SpeakerOnly then
    StopAllVoices;
  FreeMenuSfx;
  SetTextMode;
  OpenFile('ENDING.000', F);
  ReadBlock(F, Mem[ScratchSeg:0], 4000);
  Close(F);
  asm
    push ds
    mov es,ScratchSeg
    mov ds,SegB800
    xor si,si
    mov cx,4000
    cld
    xor al,al
  @1:
    mov al,es:[si]
    sub al,cl
    xor al,cl
    mov [si],al
    inc si
    loop @1
    pop ds
  end;
  Y := 25;
  TextAttr := 7;
  GotoXY(1, Y);
  Prompt := '';
  for I := 1 to EnvCount do
    if Copy(EnvStr(I), 1, 7) = 'PROMPT=' then
    begin
      S1 := EnvStr(I);
      Delete(S1, 1, 7);
      for J := 1 to Length(S1) do
        S1[J] := UpCase(S1[J]);
      if S1 = '$P$G' then
      begin
        FSplit(ParamStr(0), S1, S2, S3);
        if Length(S1) > 0 then
          Prompt := Copy(S1, 1, Length(S1) - 1) + '>';
      end;
      Break;
    end;
  Write(Prompt);
  RemoveKeys;
  SweepTextHighlight;
  GotoXY(1, WhereY - 1);
  Halt;
end;

{ Converts A-Z in S to lower case. }
procedure LowerCase(var S: string);
var
  I: Integer;
begin
  for I := 1 to Length(S) do
    if S[I] in ['A'..'Z'] then
      S[I] := Chr(Ord(S[I]) + 32);
end;

{ ======== Level flow: loading banner, menu music, RunGameSession ======== }

{ Draws the loading banner on a cleared screen (all four planes 0; colour 1 is set to black) and sets the palette it needs:
  colours $F0..$F7 become a grey ramp (4, $C, $15, $1D, $26, $2E, $37, $3F in all three components), which are the pixel
  values of the FONTMN2 glyphs. A black bar (colour 1) 28 rows high is filled at row 116 (52 rows at row 68 for the bonus
  level) and the title, drawn centred (x = 160 - width div 2) into a 336 x 22 buffer of colour 1, is copied to row 120 (bonus
  level: row 72, and a second line "collect all gems" at row 94). The bonus level uses display start 0, the others the split
  screen.
  Kind 0 is a normal level: "loading <planet> level <n>", with the planet name (lower case) from the first string of
  PLANET.nnn and the level number in words (one to seven; none above); worlds $32..$34 are the Holiday Hare worlds, "level
  one", two and three, and in world $32 every level but 0 is "secret level" (no "loading"); a planet name beginning with
  "boss" gives "loading boss level". Kind 1 is "loading secret level", 2 "loading bonus level one/two/three" (BonusMapNo mod
  3), 3 "skipping level". }
procedure ShowLevelTitle(Kind: Integer);
var
  I: Integer;
  X: Integer;
  Unused1: Longint; { unused, keeps the frame layout }
  Unused2: Byte;
  Title: string[30];
  Num: string[5];
  A, B: Word;
  F: File;
begin
  SetSplitScreen;
  A := $2760;
  B := $498;
  Title := 'loading ';
  case Kind of
    0:
      begin
        Str(WorldNo, Num);
        if Length(Num) = 1 then
          Num := '00' + Num
        else if Length(Num) = 2 then
          Num := '0' + Num;
        OpenFile('PLANET.' + Num, F);
        SeekPos(F, 2);
        ReadBlock(F, PlanetName, 1);
        ReadBlock(F, PlanetName[1], Length(PlanetName));
        Close(F);
        LowerCase(PlanetName);
        if WorldNo = $32 then
        begin
          if LevelNo = 0 then
            Title := Title + PlanetName + ' level one'
          else
            Title := 'secret level';
        end
        else if WorldNo = $33 then
          Title := Title + PlanetName + ' level two'
        else if WorldNo = $34 then
          Title := Title + PlanetName + ' level three'
        else if Copy(PlanetName, 1, 4) = 'boss' then
          Title := Title + 'boss level'
        else
        begin
          Title := Title + PlanetName + ' level ';
          I := LevelNo;
          case I of
            0: Num := 'one';
            1: Num := 'two';
            2: Num := 'three';
            3: Num := 'four';
            4: Num := 'five';
            5: Num := 'six';
            6: Num := 'seven';
          else
            Num := '#';
          end;
          if Num <> '#' then
            Title := Title + Num;
        end;
        SetSplitScreen;
      end;
    1:
      begin
        Title := Title + 'secret level';
        SetSplitScreen;
      end;
    2:
      begin
        Title := Title + 'bonus level ';
        A := $17A0;
        SetStartAddr(0);
        B := $888;
        I := BonusMapNo mod 3;
        case I of
          0: Title := Title + 'one';
          1: Title := Title + 'two';
        else
          Title := Title + 'three';
        end;
      end;
    3:
      begin
        Title := 'skipping level';
        SetSplitScreen;
      end;
  end;
  SetCpuWriteMode;
  asm
    cld
    mov dx,3C4h
    mov ax,0F02h
    out dx,ax
    mov es,SegA000
    xor di,di
    mov cx,4590h
    xor ax,ax
    rep stosw
    mov dx,3C8h
    mov al,1
    out dx,al
    inc dx
    xor al,al
    out dx,al
    out dx,al
    out dx,al
    mov di,A
    sub di,150h
    mov ax,101h
    mov cx,B
    rep stosw
    mov dx,3C8h
    mov al,0F0h
    out dx,al
    inc dx
    mov al,4
    out dx,al
    out dx,al
    out dx,al
    mov al,0Ch
    out dx,al
    out dx,al
    out dx,al
    mov al,15h
    out dx,al
    out dx,al
    out dx,al
    mov al,1Dh
    out dx,al
    out dx,al
    out dx,al
    mov al,26h
    out dx,al
    out dx,al
    out dx,al
    mov al,2Eh
    out dx,al
    out dx,al
    out dx,al
    mov al,37h
    out dx,al
    out dx,al
    out dx,al
    mov al,3Fh
    out dx,al
    out dx,al
    out dx,al
  end;
  FontFree := Ptr(segscr[10], 0);
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  FontIdx := 0;
  ShadowOn := False;
  DrawSeg := segscr[1];
  FillBytes(Mem[DrawSeg:0], $2580, 1);
  TextAdd := 0;
  UpCaseText := False;
  X := $A0 - TextWidth(Title) div 2;
  DrawText(X, 0, Title);
  BlitToPlanes(DrawSeg, 0, 0, $150, $16, A);
  if Kind = 2 then
  begin
    FillBytes(Mem[DrawSeg:0], $2580, 1);
    Title := 'collect all gems';
    X := $A0 - TextWidth(Title) div 2;
    DrawText(X, 0, Title);
    BlitToPlanes(DrawSeg, 0, 0, $150, $16, A + $738);
  end;
end;

{ Starts MENUSNG.PSM unless it already plays or there is no music; first releases the sound effect voices. }
procedure StartMenuSong;
var
  I: Integer;
begin
  if SoundReady and not SpeakerOnly and not MenuSongOn then
  begin
    for I := 0 to VoiceCount - 1 do
      if Handles[I] <> $FFFF then
        StopVoice(Handles[I]);
    SongPlaying := False;
    LoadSong('MENUSNG.PSM');
    StartSong;
    MenuSongOn := True;
    SongPlaying := True;
  end;
end;

{ Stops and frees the menu song and quiets the sound driver. }
procedure StopMenuSong;
begin
  if MenuSongOn and not SpeakerOnly then
  begin
    SongPlaying := False;
    StopSound;
    MenuSongOn := False;
    FreeSong;
  end;
  if SoundReady then
    StopAllVoices;
end;

{ The game session driver, called by the main menu after difficulty and episode were chosen or a save was loaded.
  One pass of the loop: scene LevelScreenName (planet screen), loading banner, StartLevel, PlayLevel, then by
  LevelResult (0 not finished, 1 left through the ESC menu, 2 finished, 5 secret exit, 6 level skipped, 9 finished
  through a bonus warp; 4 is tested but never set) the next level and scenes. When the lives ran out CONTINUE.0SC asks
  whether to try again (YesAnswer); declining plays DEAD.0SC and returns to level 0 of world 0. After the final level
  (next level and planet $63/$63) CHEAT.0SC (cheats used), ENDE1 and in the shareware version ORDER.0SC play, but only
  when the last world was $12 (18): no HH94 world has that number (they are 50..52), so there the last level only plays
  its own end scene (ENDEX.0SC for world 52) before the return to the menu. The next level and world come
  from the level file (a world differing from LastWorld makes StartLevel show the planet approach). A result 2 or 4
  keeps LastWorld at the finished world; 5 and 6 (secret exit, skip) set LastWorld to the new one, so no approach is
  shown. EpisodeNo 999 (bonus-only mode) goes to BonusStats; BonusStart plays one bonus level and halts. }
procedure RunGameSession;
var
  Unused1, Unused2, Unused3, Unused4, Unused5, Unused6, Unused7: Integer; { unused, keeps the frame layout }
begin
  if EpisodeNo = 999 then
  begin
    BonusStats;
    Exit;
  end;
  SetUpVideoMode;
  LevelResult := 0;
  if BonusStart then
  begin
    ShowLevelTitle(2);
    BonusLevel;
    if LevelResult = 0 then
    begin
      Inc(LivesLeft);
      Inc(BonusMapNo);
      PlayScene('BONUS.0SC', segscr[4], segscr[3], segscr[2]);
      if SceneOpened then
        SetUpVideoMode;
    end;
    if SoundReady and SongLoaded then
      SetMusicVolume(0);
    BonusStart := False;
    LevelNo := 0;
    WorldNo := 0;
    Halt;
  end;
  YesAnswer := False;
  repeat
    PlayScene(LevelScreenName, segscr[4], segscr[3], segscr[2]);
    if SceneOpened then
      SetUpVideoMode;
    if LevelResult = 5 then
      ShowLevelTitle(1)
    else if LevelResult = 6 then
      ShowLevelTitle(3)
    else
      ShowLevelTitle(0);
    StartLevel;
    PlayLevel;
    if LivesLeft < 0 then
    begin
      if SoundReady and SongLoaded then
        SetMusicVolume(0);
      PlayScene('CONTINUE.0SC', segscr[4], segscr[3], segscr[2]);
      if YesAnswer then
      begin
        ResetPlayer;
        LevelResult := 0;
        YesAnswer := False;
        LastLevel := LevelNo;
        LastWorld := WorldNo;
        NextLevel := LevelNo;
        NextPlanet := WorldNo;
      end;
      if SceneOpened then
        SetUpVideoMode;
    end
    else
      case LevelResult of
        2, 4:
          begin
            if SoundReady and SongLoaded then
              SetMusicVolume(0);
            LastLevel := LevelNo;
            LastWorld := WorldNo;
            LevelNo := NextLevel;
            WorldNo := NextPlanet;
            if LevelResult = 2 then
            begin
              PlayScene(EndScreenName, segscr[4], segscr[3], segscr[2]);
              if SceneOpened then
                SetUpVideoMode;
            end;
          end;
      else
        if (LevelResult = 5) or (LevelResult = 6) then
        begin
          if SoundReady and SongLoaded then
            SetMusicVolume(0);
          LevelNo := NextLevel;
          WorldNo := NextPlanet;
          LastLevel := LevelNo;
          LastWorld := WorldNo;
        end
        else if LevelResult = 9 then
        begin
          if SoundReady and SongLoaded then
            SetMusicVolume(0);
          PlayScene(EndScreenName, segscr[4], segscr[3], segscr[2]);
          if SceneOpened then
            SetUpVideoMode;
          ShowLevelTitle(2);
          BonusLevel;
          if LevelResult = 0 then
          begin
            Inc(LivesLeft);
            Inc(BonusMapNo);
            PlayScene('BONUS.0SC', segscr[4], segscr[3], segscr[2]);
            if SceneOpened then
              SetUpVideoMode;
          end;
          if SoundReady and SongLoaded then
            SetMusicVolume(0);
          LastLevel := LevelNo;
          LastWorld := WorldNo;
          LevelNo := NextLevel;
          WorldNo := NextPlanet;
        end;
      end;
  until (LevelResult = 1) or (LivesLeft < 0) or ((NextLevel = $63) and (NextPlanet = $63));
  if (LevelResult = 2) and (LastWorld = $12) and (NextLevel = $63) and (NextPlanet = $63) then
  begin
    if CheatUsed <> 0 then
      PlayScene('CHEAT.0SC', segscr[4], segscr[3], segscr[2]);
    PlayScene('ENDE1', segscr[4], segscr[3], segscr[2]);
    if not FileExist('LEVEL0.004') and not FileExist('LEVEL0.010') then
      PlayScene('ORDER.0SC', segscr[4], segscr[3], segscr[2]);
  end
  else if LevelResult <> 1 then
  begin
    if LivesLeft < 0 then
      PlayScene('DEAD.0SC', segscr[4], segscr[3], segscr[2]);
    LevelNo := 0;
    WorldNo := 0;
  end;
end;

{ Enters the game graphics mode and plays a demo level (BonusMapNo = $FFFF) or a bonus level. }
procedure PlayDemo(Dummy: Word);
begin
  SetUpVideoMode;
  if BonusMapNo = $FFFF then
  begin
    StartLevel;
    StartSong;
    PlayLevel;
    StopSound;
    FreeSong;
  end
  else
    BonusLevel;
end;

{ ======== Options labels, menu state and page/drawing primitives ======== }

{ Fills a bar of Width x 12 pixels at offset Ofs of DrawSeg (volume sliders of the options menu). }
procedure FillBar(Ofs, Width, Color: Word); assembler;
asm
  mov ax,DrawSeg
  mov es,ax
  mov di,Ofs
  mov bl,12
  mov ax,Color
  mov dx,Width
@1:
  mov cx,dx
  rep stosb
  mov cx,320
  sub cx,dx
  add di,cx
  dec bl
  jnz @1
end;

{ Sets the first two option labels from the volume state (OFF when the volume is 0). }
procedure UpdateSoundLabels;
var
  I, J: Integer;
begin
  if (MusicVolume = 0) and not SpeakerOnly then
    OptMenu.Items[OptMusic] := 'MUSIC OFF'
  else
    OptMenu.Items[OptMusic] := 'MUSIC VOLUME ';
  if (SfxVolume = 0) and not SpeakerOnly then
    OptMenu.Items[OptSfx] := 'SOUND FX OFF'
  else
    OptMenu.Items[OptSfx] := 'SOUND FX VOLUME ';
end;

{ Sets the graphics detail label: DetailLevel 0 low, 1 medium, 2 high (other values reset to 0). }
procedure UpdateDetailLabel;
begin
  OptMenu.Items[OptDetail] := 'GRAPHICS DETAIL ';
  case DetailLevel of
    1: OptMenu.Items[OptDetail] := OptMenu.Items[OptDetail] + 'MEDIUM';
    2: OptMenu.Items[OptDetail] := OptMenu.Items[OptDetail] + 'HIGH';
  else
    begin
      DetailLevel := 0;
      OptMenu.Items[OptDetail] := OptMenu.Items[OptDetail] + 'LOW';
    end;
  end;
end;

{ Sets the colour animation label and the two flags it controls: mode 0 fast (on, fast), 1 slow (on, slow), 2 none
  (off, slow); other values reset to 0. }
procedure UpdateColorLabel;
begin
  case ColorAnimMode of
    1:
      begin
        OptMenu.Items[OptColors] := 'SLOW COLOR ANIMATION';
        ColorAnimOn := 1;
        ColorAnimSlow := 1;
      end;
    2:
      begin
        OptMenu.Items[OptColors] := 'NO COLOR ANIMATION';
        ColorAnimOn := 0;
        ColorAnimSlow := 1;
      end;
  else
    begin
      ColorAnimMode := 0;
      OptMenu.Items[OptColors] := '[DEFAULT] FAST COLORS';
      ColorAnimOn := 1;
      ColorAnimSlow := 0;
    end;
  end;
end;

{ Unit initialisation: geometry and labels of the main menu and the options menu. }
procedure InitMenuState;
var
  I, J: Integer;
begin
  PlayerName[0] := #0;
  MainMenu.Cur := 0;
  MainMenu.Prev := 0;
  MainMenu.Style := $FF;
  MainMenu.Last := MmQuit;
  OptMenu.Left := 50;
  OptMenu.Top := 70;
  OptMenu.Right := 270;
  OptMenu.Bottom := 194;
  OptMenu.ItemH := 14;
  OptMenu.Style := 1;
  OptMenu.Cur := 0;
  OptMenu.Prev := 0;
  OptMenu.Last := OptDone;
  OptMenu.Title := 'gameplay options';
  UpdateSoundLabels;
  OptMenu.Items[OptJoystick] := 'SETUP JOYSTICK';
  OptMenu.Items[OptKeys] := 'CHANGE KEYS';
  UpdateDetailLabel;
  UpdateColorLabel;
  OptMenu.Items[OptDone] := 'DONE';
end;

{ Copies a 64000-byte 320 x 200 page from segment Src to segment Dst. }
procedure CopyPage(Src, Dst: Word); assembler;
asm
  mov dx,ds
  mov ax,Dst
  mov es,ax
  xor di,di
  xor si,si
  mov ax,Src
  mov ds,ax
  mov cx,16000
  cld
  db 66h; rep movsw
  mov ds,dx
end;

{ Clears the 64000-byte page in segment Sel. }
procedure ClearPage(Sel: Word); assembler;
asm
  xor di,di
  mov ax,Sel
  mov es,ax
  db 66h; xor ax,ax
  mov cx,16000
  cld
  db 66h; rep stosw
end;

{ Saves the current draw page into the scratch page segscr[N + 1]. }
procedure StorePage(N: Integer);
begin
  CopyPage(DrawSeg, segscr[N + 1]);
end;

{ Restores the draw page from segscr[N + 1] (counterpart of StorePage). }
procedure LoadPage(N: Integer);
begin
  CopyPage(segscr[N + 1], DrawSeg);
end;

{ One title effect frame, then copies the draw page to the visible screen. }
procedure ShowScreen;
begin
  DrawTitleFx(DrawSeg);
  CopyPage(DrawSeg, SegA000);
end;

{ Draws a one pixel 3-D frame of W x H into DrawSeg: top and left in Light, bottom and right in Dark. }
procedure Bevel(X, Y, W, H, Light, Dark: Word); assembler;
asm
  mov ax,DrawSeg
  mov es,ax
  mov di,Y
  mov ax,di
  shl ax,8
  shl di,6
  add di,ax
  add di,X
  mov dx,H
  sub dx,2
  mov ax,Light
  mov ah,al
  mov bx,W
  mov si,320
  sub si,bx
  mov cx,bx
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
  add di,si
  push dx
  mov dx,Light
  mov ax,Dark
  sub dx,ax
  js @1
  inc byte ptr es:[di-320]
@1:
  mov dx,Light
  mov ah,dl
  pop dx
@2:
  mov es:[di],ah
  mov es:[bx+di-1],al
  add di,320
  dec dx
  jne @2
  mov ax,Dark
  mov ah,al
  mov cx,bx
  shr cx,1
  rep stosw
  adc cx,cx
  rep stosb
  mov dx,Light
  sub dl,al
  jns @3
  inc byte ptr es:[di-1]
@3:
end;

{ Fills a rectangle of DrawSeg with Color. }
procedure FillRect(X1, Y1, X2, Y2, Color: Word);
var
  I, J: Integer;
begin
  WinLeft := X1;
  WinRight := X2;
  WinTop := Y1;
  WinBottom := Y2;
  asm
    mov ax,DrawSeg
    mov es,ax
    mov di,Y1
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,X1
    mov bx,Y2
    sub bx,Y1
    inc bx
    mov ax,Color
    mov ah,al
    mov dx,X2
    sub dx,X1
    inc dx
    mov si,320
    sub si,dx
  @1:
    mov cx,dx
    shr cx,1
    rep stosw
    adc cx,cx
    rep stosb
    add di,si
    dec bx
    jne @1
  end;
end;

{ ======== Menu screen: MENU.000 picture, panels and item boxes ======== }

{ Reads MENU.000, 20 run-length chunks: [0] palette (768 bytes), [1] main menu picture (320 x 200), [2] the same with the item
  boxes drawn highlighted (the box of the selected item is copied from it), [3..5] palette and the two pictures of the holiday
  variant (grey instead of blue), [6] palette and [7] picture shared by the difficulty and episode screens (the four
  portraits, see TransitionEffect), [8] palette of the episode screen and [9..19] the eleven episode pictures (134 x 110
  pixels each, read by EpisodeMenu).
  Here the variant selected by HolidaySeason goes to LevelPal and pages 7 (normal) and 8 (highlighted), the other is skipped,
  then [6] to SkyPal[0] and [7] to page 9. }
procedure LoadMenuPicture;
var
  F: File;
begin
  OpenFile('MENU.000', F);
  ScratchSeg := segscr[1];
  if HolidaySeason then
  begin
    SkipRleChunk(F, $300);
    SkipRleChunk(F, $FA00);
    SkipRleChunk(F, $FA00);
    ReadRleChunk(F, LevelPal, $300);
    ReadRleChunk(F, Mem[segscr[7]:0], $FA00);
    ReadRleChunk(F, Mem[segscr[8]:0], $FA00);
  end
  else
  begin
    ReadRleChunk(F, LevelPal, $300);
    ReadRleChunk(F, Mem[segscr[7]:0], $FA00);
    ReadRleChunk(F, Mem[segscr[8]:0], $FA00);
    SkipRleChunk(F, $300);
    SkipRleChunk(F, $FA00);
    SkipRleChunk(F, $FA00);
  end;
  ReadRleChunk(F, SkyPal[0], $300);
  ReadRleChunk(F, Mem[segscr[9]:0], $FA00);
  Close(F);
end;

{ Makes the menu page current; the first time after MenuPicReload it loads picture, palette, font and plasma. }
procedure InitMenuScreen;
begin
  if not MenuDrawn then
  begin
    if MenuPicReload then
    begin
      SetMode13;
      LoadMenuPicture;
      SetPaletteBios(LevelPal);
      Move(LevelPal, CurPal, $300);
      FillChar(LevelPal, $30, $3F);
      MapPalette(LevelPal, XlatTab, $80);
      FillChar(XlatTab, $10, $22);
      Move(CurPal, LevelPal, $300);
      FontFree := Ptr(segscr[10], 0);
      ClearFont(0);
      LoadFont('FONTMN2', 0);
      FontIdx := 0;
      ShadowOn := False;
      ShadowColor := $10;
      UpCaseText := True;
      DrawPlasma(segscr[5]);
      MenuPicReload := False;
    end;
    CopyPage(segscr[7], segscr[6]);
  end;
  DrawSeg := segscr[6];
end;

{ Copies the rectangle of main menu item N from page Src to page Dst (item highlight on and off). }
procedure CopyItemBox(Src, Dst: Word; N: Integer);
var
  Unk, Ofs, Wid, Hgt: Word;
begin
  case N of
    0:
      begin
        Ofs := $2C1C;
        Hgt := $16;
        Wid := $88;
      end;
    1:
      begin
        Ofs := $48DA;
        Hgt := $16;
        Wid := $8E;
      end;
    2:
      begin
        Ofs := $6818;
        Hgt := $16;
        Wid := $90;
      end;
    3:
      begin
        Ofs := $8894;
        Hgt := $17;
        Wid := $98;
      end;
    4:
      begin
        Ofs := $AB92;
        Hgt := $1A;
        Wid := $9C;
      end;
    5:
      begin
        Ofs := $CFCE;
        Hgt := $1D;
        Wid := $A6;
      end;
  end;
  asm
    push ds
    mov es,Dst
    mov di,Ofs
    mov si,di
    mov bx,Hgt
    mov dx,Wid
    mov ax,320
    sub ax,dx
    shr dx,1
    cld
    mov ds,Src
  @1:
    mov cx,dx
    rep movsw
    add di,ax
    mov si,di
    dec bx
    jne @1
    pop ds
  end;
end;

{ Draws the main menu, or only the two item boxes that changed (Prev, Cur) when it is already shown. }
procedure ShowMenu;
begin
  SplatBackPages := True;
  if not MenuDrawn then
  begin
    InitMenuScreen;
    DrawTitleFx(segscr[6]);
    CopyItemBox(segscr[8], segscr[6], MainMenu.Cur);
    DrawTitleFx(segscr[6]);
    CopyPage(segscr[6], SegA000);
    MenuDrawn := True;
    MainMenu.Prev := MainMenu.Cur;
  end
  else if MainMenu.Cur <> MainMenu.Prev then
  begin
    CopyItemBox(segscr[7], SegA000, MainMenu.Prev);
    CopyItemBox(segscr[8], SegA000, MainMenu.Cur);
    CopyItemBox(segscr[7], segscr[6], MainMenu.Prev);
    CopyItemBox(segscr[8], segscr[6], MainMenu.Cur);
    MainMenu.Prev := MainMenu.Cur;
  end;
end;

{ Dialog panel: body $10, bevelled frame ($F1 light, $F2 dark) and the border and the 21 pixel title bar darkened by remapping
  the picture underneath through XlatTab (InitMenuScreen: every colour becomes the palette entry nearest to half its
  brightness (MapPalette scale $80), the plasma colours 0..15 become $22). }
procedure DrawPanel(L, T, R, B: Integer);
begin
  FillRect(L + 4, T + $15, R - 4, B - 4, $10);
  Bevel(L + 4, T + $15, R - 4 + 1 - (L + 4), B - 4 - (T + $14), $F1, $F2);
  RemapRect(DrawSeg, L + 4, B - 3, R - 4, B, XlatTab);
  RemapRect(DrawSeg, L, T + $15, L + 3, B, XlatTab);
  RemapRect(DrawSeg, R - 3, T + $15, R, B, XlatTab);
  RemapRect(DrawSeg, L, T, R, T + $14, XlatTab);
  Bevel(L, T - 1, R - L + 2, B + 2 - T, $F2, $F1);
end;

{ Draws a whole menu: panel, title and items (selected item with TextAdd 8) and, for Style 1, the volume bars. }
procedure DrawMenu(M: TMenu);
var
  Y, I: Integer;
  Unk: array[0..9] of Byte;
begin
  InitMenuScreen;
  DrawPanel(M.Left, M.Top, M.Right, M.Bottom);
  FontIdx := 0;
  UpCaseText := False;
  Y := M.Top;
  TextAdd := 0;
  DrawText(M.Left + $12, Y + 1, M.Title);
  UpCaseText := True;
  Inc(Y, $18);
  if M.Style = 1 then
  begin
    for I := 0 to M.Last do
    begin
      if M.Cur = I then
        TextAdd := 8
      else
        TextAdd := 0;
      if I = 0 then
      begin
        DrawText(M.Left + $14, Y, M.Items[0]);
        if SpeakerOnly then
          FillBar(Y * 320 + M.Right - $32, MusicVolume shr 3, $FF)
        else
          FillBar(Y * 320 + M.Right - $32, MusicVolume shr 3, $90);
      end
      else if I = 1 then
      begin
        DrawText(M.Left + $14, Y, M.Items[1]);
        if SpeakerOnly then
          FillBar(Y * 320 + M.Right - $32, SfxVolume shr 3, $FF)
        else
          FillBar(Y * 320 + M.Right - $32, SfxVolume shr 3, $90);
      end
      else
        DrawText(M.Left + $14, Y, M.Items[I]);
      Inc(Y, M.ItemH);
    end;
  end
  else
    for I := 0 to M.Last do
    begin
      if M.Cur = I then
        TextAdd := 8
      else
        TextAdd := 0;
      DrawText(M.Left + $14, Y, M.Items[I]);
      Inc(Y, M.ItemH);
    end;
  MenuDrawn := True;
end;

{ Redraws the item area of a menu without its panel; same item rules as DrawMenu. }
procedure RedrawMenu(M: TMenu);
var
  Y, I: Integer;
  Unk: array[0..9] of Byte;
begin
  DrawSeg := segscr[6];
  FillRect(M.Left + 5, M.Top + $16, M.Right - 5, M.Bottom - 5, $10);
  Y := M.Top;
  TextAdd := 0;
  Inc(Y, $18);
  if M.Style = 1 then
  begin
    for I := 0 to M.Last do
    begin
      if M.Cur = I then
        TextAdd := 8
      else
        TextAdd := 0;
      if I = 0 then
      begin
        DrawText(M.Left + $14, Y, M.Items[0]);
        if SpeakerOnly then
          FillBar(Y * 320 + M.Right - $32, MusicVolume shr 3, $FF)
        else
          FillBar(Y * 320 + M.Right - $32, MusicVolume shr 3, $90);
      end
      else if I = 1 then
      begin
        DrawText(M.Left + $14, Y, M.Items[1]);
        if SpeakerOnly then
          FillBar(Y * 320 + M.Right - $32, SfxVolume shr 3, $FF)
        else
          FillBar(Y * 320 + M.Right - $32, SfxVolume shr 3, $90);
      end
      else
        DrawText(M.Left + $14, Y, M.Items[I]);
      Inc(Y, M.ItemH);
    end;
  end
  else
    for I := 0 to M.Last do
    begin
      if M.Cur = I then
        TextAdd := 8
      else
        TextAdd := 0;
      DrawText(M.Left + $14, Y, M.Items[I]);
      Inc(Y, M.ItemH);
    end;
  MenuDrawn := True;
end;

{ ======== Bonus level statistics screen ======== }

{ Bonus-only mode (episode BONUS LEVELS, EpisodeNo 999): plays the BONUSMAP.0nn files in order (missing numbers are
  skipped, up to $3C) until LevelResult is 8 (quit), then shows stages finished, total gems and the average time left.
  Only a won stage (LevelResult 0) counts: its remaining time (SavedTimeLeft) goes into A and the next map is tried. A map
  file without the trailer words keeps the 120 s preset here as its time limit. A holds 27 stages (Holiday Hare has
  3, the CD 30; nothing checks the bound: the last three overwrite S). EpisodeNo is 0 while the stages run (sound archive
  SOUNDS.000) and 999 again at the end. }
procedure BonusStats;
var
  S: string[20];
  A: array[0..26] of Integer;
  Sum, I, N, Avg: Integer;
begin
  EpisodeNo := 0;
  BonusMapNo := 0;
  N := 0;
  Sum := 0;
  SetUpVideoMode;
  repeat
    Str(BonusMapNo, S);
    if Length(S) = 1 then
      S := '0' + S;
    S := 'BONUSMAP.0' + S;
    if not FileExist(S) then
      repeat
        Inc(BonusMapNo);
        Str(BonusMapNo, S);
        if Length(S) = 1 then
          S := '0' + S;
        S := 'BONUSMAP.0' + S;
      until FileExist(S) or (BonusMapNo > $3C);
    if BonusMapNo > $3C then
    begin
      LevelResult := 0;
      Break;
    end;
    TimeLeft := $78;
    SavedTimeLeft := TimeLeft;
    ShowLevelTitle(2);
    BonusLevel;
    if LevelResult = 0 then
    begin
      Inc(BonusMapNo);
      A[N] := SavedTimeLeft;
      Inc(N);
      Inc(Sum, BonusGems);
    end;
    if SoundReady and SongLoaded then
      SetMusicVolume(0);
  until LevelResult = 8;
  MainMenu.Cur := 0;
  MenuPicReload := True;
  MenuDrawn := False;
  TitleFxOn := False;
  InitMenuScreen;
  MenuDrawn := True;
  ClearPage(segscr[6]);
  ClearPage(segscr[7]);
  ClearPage(segscr[8]);
  DrawPanel(40, 40, 280, 160);
  Bevel(54, 70, 212, 60, $F2, $F1);
  FontIdx := 0;
  UpCaseText := False;
  TextAdd := 0;
  DrawText(58, 41, 'bonus round statistics');
  UpCaseText := True;
  DrawText(72, 74, 'stages finished');
  Str(N, S);
  DrawText(220, 74, S);
  DrawText(72, 90, 'total gems');
  Str(Sum, S);
  DrawText(220, 90, S);
  Avg := 0;
  if N > 0 then
  begin
    for I := 0 to N - 1 do
      Inc(Avg, A[I]);
    Avg := Avg div N;
  end;
  DrawText(72, 106, 'avg time');
  S := Chr(Avg div 60 + 48) + ':' + Chr(Avg mod 60 div 10 + 48) + Chr(Avg mod 10 + 48);
  DrawText(220, 106, S);
  TitleFxOn := True;
  TextAdd := 8;
  DrawText(56, 140, 'press any key to continue');
  EpisodeNo := $3E7;
  ShowScreen;
  CopyPage(DrawSeg, segscr[4]);
  AnimUntilKey;
  FadeOut(15);
end;

{ ======== Dialog input: cursor, yes/no box, RunMenu, info box ======== }

{ Moves the highlight of dialog M from item Prev to item Cur by redrawing both texts on the screen. }
procedure MoveCursor(var M: TMenu);
var
  A, B, C: Integer;
begin
  if M.Cur <> M.Prev then
  begin
    DrawSeg := SegA000;
    TextAdd := 0;
    DrawText(M.Left + $14, M.Top + $18 + M.Prev * M.ItemH, M.Items[M.Prev]);
    Unread1D5A := $FF; { dead stores: Unread1D58 and Unread1D5A are written (here and in RunMenu), no code reads them }
    Unread1D58 := $1F;
    TextAdd := 8;
    DrawText(M.Left + $14, M.Top + $18 + M.Cur * M.ItemH, M.Items[M.Cur]);
    M.Prev := M.Cur;
  end;
end;

{ Modal yes/no box on a saved copy of the page. Returns 1 yes (Y, Z or Enter on YES), 0 no (N or Enter on NO), -1 Esc
  (AskEscaped set). Left/right or the joystick change the choice (initially YES), a joystick button takes it. }
function AskYesNo(Msg: string): Integer;
var
  Y, T, B, L, R, Sel, Unk, W: Integer;
  C: Word;
begin
  Y := $5A;
  StorePage(3);
  DrawSeg := segscr[6];
  UpCaseText := False;
  W := TextWidth(Msg);
  W := W + $28;
  if W > 320 then
    W := 320;
  T := Y;
  B := Y + $2E;
  L := $A0 - W div 2;
  R := W div 2 + $9E;
  DrawPanel(L, T, R, B);
  TextAdd := 0;
  DrawText(L + $14, Y, Msg);
  UpCaseText := True;
  TextAdd := 8;
  DrawText(L + $14, Y + $18, 'YES');
  DrawText(R - $28, Y + $18, 'NO');
  ShowScreen;
  Sel := 1;
  C := 0;
  DrawSeg := SegA000;
  FillBytes(Keys, $60, 0);
  while True do
  begin
    if Sel = 1 then
    begin
      if C < 8 then
        TextAdd := 0
      else
        TextAdd := 8;
      DrawText(L + $14, Y + $18, 'YES');
      TextAdd := 8;
      DrawText(R - $28, Y + $18, 'NO');
    end
    else if Sel = 0 then
    begin
      TextAdd := 8;
      DrawText(L + $14, Y + $18, 'YES');
      if C < 8 then
        TextAdd := 0
      else
        TextAdd := 8;
      DrawText(R - $28, Y + $18, 'NO');
    end;
    Inc(C);
    asm
      and C, $F
    end;
    if JoyOn = True then
    begin
      PollJoystick;
      if ButtonsChanged then
        Break;
    end
    else
      JoyDirX := 0;
    if (Keys[ScanLeft] <> 0) or (JoyDirX = -1) then
    begin
      Sel := 1;
      Keys[ScanLeft] := 0;
    end
    else if (Keys[ScanRight] <> 0) or (JoyDirX = 1) then
    begin
      Sel := 0;
      Keys[ScanRight] := 0;
    end
    else if Keys[ScanEsc] <> 0 then
    begin
      AskEscaped := 1;
      Sel := -1;
      Break;
    end
    else if (Keys[ScanY] <> 0) or (Keys[ScanZ] <> 0) then
    begin
      Sel := 1;
      Break;
    end
    else if Keys[ScanN] <> 0 then
    begin
      Sel := 0;
      Break;
    end
    else if Keys[ScanEnter] <> 0 then
      Break;
    DrawTitleFx(SegA000);
  end;
  FillBytes(Keys, $60, 0);
  DrawSeg := segscr[6];
  LoadPage(3);
  ShowScreen;
  AskYesNo := Sel;
end;

{ Input loop shared by all menus. Up/down (also joystick Y) move M.Cur with wrap-around and a click, Home/End jump to the
  first/last item. Returns Key: -11 left, 11 right, 1111 ($457) select (Enter, Space, joystick button), -111 Esc,
  3006 ($BBE) after 700 idle loops in the main menu (Style $FF), which starts the attract cycle. }
procedure RunMenu(var M: TMenu; var Key: Integer);
var
  Unk: Integer;
  Idle: Word;
begin
  Key := 0;
  Unread1D58 := $1F;
  Unread1D5A := $FF;
  SavedTimeLeft := 0;
  if JoyOn = True then
  begin
    PollJoystick;
    PrevMenuJoyY := JoyDirY;
  end;
  Idle := 0;
  repeat
    DrawTitleFx(SegA000);
    if M.Style = $FF then
      ShowMenu
    else
      MoveCursor(M);
    Inc(Idle);
    if JoyOn = True then
    begin
      if (SubSecond and $F) <> (SavedTimeLeft and $F) then
      begin
        SavedTimeLeft := SubSecond;
        PollJoystick;
        if (JoyDirY = 1) and (PrevMenuJoyY <> 1) then
        begin
          Inc(M.Cur);
          PlayMenuSfx(1);
          RetraceBlip;
          Idle := 0;
          if M.Cur > M.Last then
            M.Cur := 0;
          PrevMenuJoyY := 1;
          Idle := 0;
        end
        else if (JoyDirY = -1) and (PrevMenuJoyY <> -1) then
        begin
          Dec(M.Cur);
          PlayMenuSfx(1);
          RetraceBlip;
          Idle := 0;
          if M.Cur < 0 then
            M.Cur := M.Last;
          PrevMenuJoyY := -1;
          Idle := 0;
        end
        else if JoyDirY = 0 then
          PrevMenuJoyY := 0;
        if JoyDirY = 0 then
        begin
          if JoyDirX = -1 then
            Keys[ScanLeft] := 1
          else if JoyDirX = 1 then
            Keys[ScanRight] := 1;
        end;
        if ButtonsChanged then
          Key := EvSelect;
      end;
    end;
    if Keys[ScanDown] <> 0 then
    begin
      Inc(M.Cur);
      if M.Cur > M.Last then
        M.Cur := 0;
      PlayMenuSfx(1);
      RetraceBlip;
      Idle := 0;
      Keys[ScanDown] := 0;
    end
    else if Keys[ScanUp] <> 0 then
    begin
      Dec(M.Cur);
      if M.Cur < 0 then
        M.Cur := M.Last;
      PlayMenuSfx(1);
      RetraceBlip;
      Idle := 0;
      Keys[ScanUp] := 0;
    end
    else if Keys[ScanLeft] <> 0 then
    begin
      Key := -11;
      Keys[ScanLeft] := 0;
    end
    else if Keys[ScanRight] <> 0 then
    begin
      Key := 11;
      Keys[ScanRight] := 0;
    end
    else if Keys[ScanHome] <> 0 then
    begin
      Idle := 0;
      M.Cur := 0;
      Keys[ScanHome] := 0;
    end
    else if Keys[ScanEnd] <> 0 then
    begin
      Idle := 0;
      M.Cur := M.Last;
      Keys[ScanEnd] := 0;
    end
    else if Keys[ScanEsc] <> 0 then
    begin
      Key := EvBack;
      Keys[ScanEsc] := 0;
    end
    else if (Keys[ScanSpace] <> 0) or (Keys[ScanEnter] <> 0) then
    begin
      Key := EvSelect;
      Keys[ScanSpace] := 0;
      Keys[ScanEnter] := 0;
    end;
    if (Idle > $2BC) and (M.Style = $FF) then
    begin
      M.Cur := 0;
      Key := EvIdle;
    end;
  until Key <> 0;
  if (Key = EvSelect) or (Key = EvBack) then
    PlayMenuSfx(2)
  else
    PlayMenuSfx(1);
  RetraceBlip;
  if (M.Style <> $FF) and (M.Cur <> M.Prev) then
  begin
    DrawSeg := SegA000;
    TextAdd := 8;
    DrawText(M.Left + $14, M.Top + $18 + M.Cur * M.ItemH, M.Items[M.Cur]);
    M.Prev := M.Cur;
  end;
end;

{ Message box with a heading S1 and one or two lines (S3 optional); waits for a key. }
procedure InfoBox(S1, S2, S3: String);
var
  Y1, Y2, X1, X2, Unused1, Unused2, W: Integer;
begin
  Y1 := 40;
  StorePage(3);
  DrawSeg := segscr[6];
  W := TextWidth(S1);
  if TextWidth(S2) > W then
    W := TextWidth(S2);
  if TextWidth(S3) > W then
    W := TextWidth(S3);
  W := W + 40;
  Y2 := Y1 + 46;
  if S3 <> '' then
    Inc(Y2, 16);
  X1 := 160 - W div 2;
  X2 := X1 + W;
  DrawPanel(X1, Y1, X2, Y2);
  UpCaseText := False;
  TextAdd := 8;
  DrawText(X1 + 20, Y1, S1);
  UpCaseText := True;
  TextAdd := 0;
  DrawText(X1 + 20, Y1 + 28, S2);
  if S3 <> '' then
    DrawText(X1 + 20, Y1 + 12 + 28, S3);
  ShowScreen;
  AnimUntilKey;
  LoadPage(3);
  ShowScreen;
end;

{ Name of a keyboard scan code for the key setup screen. }
function KeyName(Code: Byte): string;
var
  S: string[15];
begin
  case Code of
    2: S := '1';
    3: S := '2';
    4: S := '3';
    5: S := '4';
    6: S := '5';
    7: S := '6';
    8: S := '7';
    9: S := '8';
    10: S := '9';
    11: S := '0';
    12: S := 'MINUS';
    13: S := 'PLUS';
    14: S := 'Backspace';
    15: S := 'TAB';
    16: S := 'Q';
    17: S := 'W';
    18: S := 'E';
    19: S := 'R';
    20: S := 'T';
    21: S := 'Y';
    22: S := 'U';
    23: S := 'I';
    24: S := 'O';
    25: S := 'P';
    28: S := 'ENTER';
    29: S := 'CTRL';
    30: S := 'A';
    31: S := 'S';
    32: S := 'D';
    33: S := 'F';
    34: S := 'G';
    35: S := 'H';
    36: S := 'J';
    37: S := 'K';
    38: S := 'L';
    39: S := ';';
    42: S := 'Left Shift';
    43: S := 'Back Slash';
    44: S := 'Z';
    45: S := 'X';
    46: S := 'C';
    47: S := 'V';
    48: S := 'B';
    49: S := 'N';
    50: S := 'M';
    51: S := 'COMMA';
    52: S := 'PERIOD';
    53: S := 'Slash';
    54: S := 'Right Shift';
    56: S := 'Alt';
    57: S := 'Space';
    58: S := 'CapsLock';
    71: S := 'Home';
    72: S := 'Cursor Up';
    73: S := 'Pg Up';
    75: S := 'Cursor Left';
    76: S := '5';
    77: S := 'Cursor Right';
    79: S := 'End';
    80: S := 'Cursor Down';
    81: S := 'Pg Dn';
    82: S := 'Insert';
    83: S := 'Delete';
  else S := 'Unknown';
  end;
  KeyName := S;
end;

{ ======== Hi-score table (HISCORES file, display and name entry) ======== }

{ Reads HISCORES (10 records of Name: string[7] and Score: Longint, 120 bytes); on any error resets the table. }
procedure LoadHiScores;
var
  Unused: Integer; { unused, keeps the frame layout }
  F: file;
  
  procedure ResetHiScores;
  var
    I: Integer;
  begin
    for I := 0 to 9 do
      with HiScores[I] do
      begin
        Score := 10000;
        Name := DefaultNames[I];
      end;
  end;

begin
  Assign(F, ConfigDir + 'HISCORES.');
  Reset(F, 1);
  BlockRead(F, HiScores, SizeOf(HiScores));
  Close(F);
  if IOResult <> 0 then
    ResetHiScores;
end;

{ Writes HISCORES; reports a write-protected medium. }
procedure SaveHiScores;
var
  F: file;
  R: Integer;
begin
  Assign(F, ConfigDir + 'HISCORES.');
  Rewrite(F, 1);
  BlockWrite(F, HiScores, SizeOf(HiScores));
  Close(F);
  R := IOResult;
  if (R = 103) or (R = 101) or (R = 150) then
    InfoBox('error', 'WRITE PROTECTED FILE', 'CANT WRITE HISCORES');
end;

{ Draws the table on a panel: a header (episode, name, score), then one line per episode 0..9 (the episode letter centred at x
  = 54, the name at x = 94, the score right aligned at x = 292), 12 rows apart from row 60. The score is shown as its decimal
  digits, with a dot before the last three digits when there are 4 to 6 and from 7 digits on as the leading digits, a dot, the
  next two digits and " MIL"; a negative score is meant to read HACKED, but its 6 letters take the 4 to 6 digit path and come
  out as HAC.KED. }
procedure DrawHiScores;
var
  W, I, Ofs: Integer;
  S: string;
begin
  StorePage(1);
  DrawPanel(20, 15, 300, 190);
  FontIdx := 0;
  UpCaseText := False;
  TextAdd := 0;
  DrawText(38, 16, 'high scores');
  FillChar(Mem[DrawSeg:$4758], $10E, $F1);
  TextAdd := 8;
  DrawText(94, 37, 'name');
  DrawText(28, 37, 'episode');
  DrawText(245, 37, 'score');
  TextAdd := 0;
  Ofs := 36 * 320;
  for I := 36 to 186 do
  begin
    Mem[DrawSeg:Ofs + 20 + 72] := $F1;
    Mem[DrawSeg:Ofs + 300 - 102] := $F1;
    Inc(Ofs, 320);
  end;
  UpCaseText := True;
  for I := 0 to 9 do
  begin
    S := EpisodeChars[I];
    W := TextWidth(S) div 2;
    DrawText(54 - W, I * 12 + 60, S);
    DrawText(94, I * 12 + 60, HiScores[I].Name);
    Str(HiScores[I].Score:0, S);
    if S[1] = '-' then
      S := 'HACKED';
    W := Length(S);
    if W > 6 then
      S := Copy(S, 1, W - 6) + '.' + S[W - 5] + S[W - 4] + ' MIL'
    else if W > 3 then
      S := Copy(S, 1, W - 3) + '.' + S[W - 2] + S[W - 1] + S[W];
    W := TextWidth(S);
    DrawText($124 - W, I * 12 + 60, S);
  end;
end;

{ Shows the table briefly. }
procedure ShowHiScores;
begin
  DrawHiScores;
  ShowScreen;
  AnimWait(10);
  LoadPage(1);
end;

{$I+}

{ After a game of episode EpisodeNo (0..9): loads the table; when PlayerScore beats that episode's entry, asks for a name
  (up to 7 characters of A-Z, 0-9, space; Enter accepts, Esc keeps PlayerName) and saves it; otherwise shows the table. }
procedure EnterHiScore;
var
  Unused: Integer; { unused, keeps the frame layout }
  Higher, Enter, Esc: Boolean;
  Name: string[7];
  E, Blink, X, Y: Integer;
  Key: Char;

  procedure DrawField(X, Y, Style: Integer; const S: string);
  var
    W, Old: Integer;
  begin
    W := TextWidth(S);
    Old := DrawSeg;
    DrawSeg := segscr[6];
    DrawText(X, Y, S);
    DrawSeg := SegA000;
    DrawText(X, Y, S);
    DrawSeg := Old;
    E := X + W;
  end;

  procedure ClearField(X1, Y1, X2, Y2, Color: Integer);
  var
    Old: Integer;
  begin
    Old := DrawSeg;
    DrawSeg := segscr[6];
    FillRect(X1, Y1, X2, Y2, Color);
    DrawSeg := SegA000;
    FillRect(X1, Y1, X2, Y2, Color);
    DrawSeg := Old;
  end;

  procedure BlinkCursor;
  begin
    Inc(Blink);
    if Blink > 5 then
    begin
      ClearField(E + 1, Y, E + 9, Y + 9, $10);
      if Blink > 10 then
        Blink := 0;
    end
    else
      ClearField(E + 1, Y, E + 9, Y + 9, $F6);
    DrawTitleFx(SegA000);
    DrawTitleFx(SegA000);
    WaitRetrace;
  end;

begin
  LoadHiScores;
  if (EpisodeNo < 0) or (EpisodeNo > 9) then
  begin
    Write(#7);
    Exit;
  end;
  Higher := False;
  if PlayerScore > HiScores[EpisodeNo].Score then
    Higher := True;
  if not Higher then
    ShowHiScores
  else
  begin
    if Length(PlayerName) > 7 then
      PlayerName[0] := #7;
    HiScores[EpisodeNo].Score := PlayerScore;
    HiScores[EpisodeNo].Name := PlayerName;
    DrawHiScores;
    TextAdd := 8;
    X := $5E;
    Y := EpisodeNo * 12 + $3C;
    DrawField(X, Y, 2, PlayerName);
    ShowScreen;
    DrawSeg := SegA000;
    Name := PlayerName;
    Enter := False;
    Esc := False;
    ChainOld := True;
    Blink := 0;
    repeat
      ClearField(X, Y, $C5, Y + 9, $10);
      DrawField(X, Y, 2, Name);
      repeat
        BlinkCursor;
      until Crt.KeyPressed;
      PlaySfx($1B);
      RetraceBlip;
      Key := ReadKey;
      case Key of
        ' ', '0'..'9', 'a'..'z', 'A'..'Z':
          if Length(Name) < 7 then
            Name := Name + UpCase(Key);
        #8:
          if Length(Name) > 0 then
            Delete(Name, Length(Name), 1);
        #13:
          Enter := True;
        #27:
          Esc := True;
      end;
    until Enter or Esc;
    ChainOld := False;
    if Enter then
    begin
      PlayerName := Name;
      HiScores[EpisodeNo].Name := PlayerName;
      SaveHiScores;
    end;
    PlaySfx(10);
    TextAdd := 0;
    ClearField(X, Y, $C5, Y + 9, $10);
    DrawField(X, Y, 1, PlayerName);
    AnimWait(30);
    LoadPage(1);
  end;
  MenuDrawn := False;
  MenuPicReload := True;
end;

{$I-}

{ ======== Joystick calibration ======== }

{ Joystick setup: the player circles the stick; the largest X and Y readings (readings with JoyCount >= 1000 are
  timeouts and ignored) become MaxX/MaxY, and the dead zone is the middle third: JoyMin = Max div 3, JoyMax = Max * 2 div 3.
  A button or key ends it (Esc disables the joystick), then it asks whether the pad is a Gravis GamePad (GravisPad). }
procedure CalibrateJoystick;
var
  Unused1, Unused2, Unused3, Done, MaxX, MaxY: Integer;

  procedure DrawJoyDialog;
  var
    T: Integer;
  begin
    DrawSeg := segscr[6];
    DrawPanel(Dlg.Left, Dlg.Top, Dlg.Right, Dlg.Bottom);
    UpCaseText := False;
    T := Dlg.Top;
    TextAdd := 0;
    DrawText(Dlg.Left + 18, T, Dlg.Title);
    UpCaseText := True;
    T := Dlg.Top + 24;
    TextAdd := 0;
    DrawText(Dlg.Left + 20, T, Dlg.Items[0]);
    DrawText(Dlg.Left + 20, T + 14, Dlg.Items[1]);
  end;

  procedure FillRect(X, Y, W, H, Color: Integer); assembler;
  asm
    mov ax,SegA000
    mov es,ax
    mov di,Y
    mov ax,di
    shl ax,8
    shl di,6
    add di,ax
    add di,X
    mov bx,H
    mov ax,Color
    mov ah,al
    mov dx,W
    shr dx,1
    mov si,dx
    shl si,1
    neg si
    add si,320
  @1:
    mov cx,dx
    rep stosw
    add di,si
    dec bx
    jne @1
  end;

  procedure DrawJoyGrid;
  var
    Col, Unused, XC, YC, I, J, Left, Top, CellW, CellH: Integer;
  begin
    Left := Dlg.Left + 20;
    Top := Dlg.Top + 50;
    CellW := (Dlg.Right - Dlg.Left - 40) div 3;
    CellH := (Dlg.Bottom - Dlg.Top - 58) div 3;
    if MaxX div 3 > JoyX then
      XC := 0
    else if MaxX * 2 div 3 < JoyX then
      XC := 2
    else
      XC := 1;
    if MaxY div 3 > JoyY then
      YC := 0
    else if MaxY * 2 div 3 < JoyY then
      YC := 2
    else
      YC := 1;
    for I := 0 to 2 do
      for J := 0 to 2 do
        if (XC = I) and (YC = J) then
        begin
          FillRect(CellW * I + Left + 1, CellH * J + Top + 1, CellW - 2, CellH - 2, $FF);
          Bevel(CellW * I + Left, CellH * J + Top, CellW, CellH, $F0, $FD);
        end
        else
        begin
          if (I = 1) and (J = 1) then
            Col := $F6
          else if (I = 1) or (J = 1) then
            Col := $F5
          else
            Col := $F4;
          FillRect(CellW * I + Left, CellH * J + Top, CellW, CellH, Col);
        end;
  end;

begin
  if not InitJoystick then
  begin
    InfoBox('error', 'NO JOYSTICK DETECTED !', 'CHECK IF CABLE IS CONNECTED');
    JoyOn := False;
    Exit;
  end;
  StorePage(2);
  Dlg.Left := 20;
  Dlg.Top := 60;
  Dlg.Right := 200;
  Dlg.Bottom := 194;
  Dlg.Style := 0;
  Dlg.ItemH := 14;
  Dlg.Cur := 0;
  Dlg.Prev := 0;
  Dlg.Last := 0;
  Dlg.Title := 'setup joystick';
  Dlg.Items[0] := 'CIRCLE JOYSTICK';
  Dlg.Items[1] := 'TO CENTER IT';
  Unused3 := 0;
  DrawJoyDialog;
  ShowScreen;
  FillBytes(Keys, 96, 0);
  Keyboard.KeyPressed := False;
  JoyOn := True;
  MaxX := 0;
  MaxY := 0;
  Done := 0;
  repeat
    PollJoystick;
    if JoyCount < 1000 then
    begin
      if JoyX > MaxX then
        MaxX := JoyX;
      if JoyY > MaxY then
        MaxY := JoyY;
    end;
    DrawJoyGrid;
    if ButtonsChanged then
      Done := EvSelect;
    if Keyboard.KeyPressed then
      Done := EvSelect;
    DrawTitleFx(SegA000);
  until Done = EvSelect;
  if Keys[ScanEsc] <> 0 then
    JoyOn := False
  else
  begin
    JoyMinX := MaxX div 3;
    JoyMaxX := MaxX * 2 div 3;
    JoyMinY := MaxY div 3;
    JoyMaxY := MaxY * 2 div 3;
    LoadPage(2);
    Done := AskYesNo('do you have a gravis gamepad ?');
    if Done = 1 then
      GravisPad := True
    else
      GravisPad := False;
  end;
  FillBytes(Keys, 96, 0);
  Keyboard.KeyPressed := False;
  LoadPage(2);
end;

{ ======== Configuration file CONFIG.000 ======== }

{ Reads CONFIG.000 (layout in the engine notes). False means defaults were set: SetupRequested, no file, size not equal
  to the trailer value, or wrong CPU check byte; the caller then runs the first-time setup. }
function LoadConfig: Boolean;
var
  F: file;
  Size: Longint;
  Check: Byte;
  Unused: Real; { unused, keeps the frame layout }
  Sig: string;

  procedure SetDefaultConfig;
  begin
    LoadConfig := False;
    SetDefaultKeys;
    MusicVolume := $8C;
    SfxVolume := $B4;
    JoyOn := False;
    GravisPad := False;
    DetailLevel := 2;
    ColorAnimMode := 0;
    ColorAnimOn := 0;
    ColorAnimSlow := 0;
  end;

begin
  Sig := 'END.0SC';
  if SetupRequested then
  begin
    SetDefaultConfig;
    Exit;
  end;
  Assign(F, ConfigDir + 'CONFIG.000');
  FileMode := 0;
  Reset(F, 1);
  if IOResult = 0 then
  begin
    Seek(F, FileSize(F) - 4);
    BlockRead(F, Size, 4);
    Inc(Size, 4);
    if IOResult <> 0 then
      Size := $0FFFFFFF;
    if FileSize(F) <> Size then
    begin
      Close(F);
      SetDefaultConfig;
      Exit;
    end;
    Seek(F, 0);
    BlockRead(F, JoyOn, 1);
    BlockRead(F, GravisPad, 1);
    if JoyOn = True then
    begin
      Button1 := ButtonDown($10);
      Button2 := ButtonDown($20);
      Button3 := ButtonDown($40);
      Button4 := ButtonDown($80);
    end;
    BlockRead(F, KeyCfg[2], 1);
    BlockRead(F, KeyCfg[3], 1);
    BlockRead(F, KeyCfg[0], 1);
    BlockRead(F, KeyCfg[1], 1);
    BlockRead(F, KeyCfg[6], 1);
    BlockRead(F, KeyCfg[4], 1);
    BlockRead(F, KeyCfg[5], 1);
    BlockRead(F, KeyCfg[7], 1);
    BlockRead(F, JoyMinX, 2);
    BlockRead(F, JoyMaxX, 2);
    BlockRead(F, JoyMinY, 2);
    BlockRead(F, JoyMaxY, 2);
    BlockRead(F, ColorAnimMode, 1);
    BlockRead(F, ColorAnimOn, 1);
    BlockRead(F, ColorAnimSlow, 1);
    BlockRead(F, MusicVolume, 1);
    BlockRead(F, SfxVolume, 1);
    BlockRead(F, SpeakerSfxOn, 2);
    BlockRead(F, DetailLevel, 2);
    BlockRead(F, Check, 1);
    if Check <> Test8086 then
    begin
      Close(F);
      SetDefaultConfig;
      Exit;
    end;
    Close(F);
    if IOResult <> 0 then
    begin
      SetDefaultConfig;
      Exit;
    end
    else
      LoadConfig := True;
  end
  else
  begin
    SetDefaultConfig;
    Exit;
  end;
end;

{ Writes CONFIG.000: the settings, the check byte Test8086 and a Longint trailer holding the offset of the trailer. }
procedure SaveConfig;
var
  F: file;
  Pos, Unused: Longint;
  R: Integer;
begin
  Assign(F, ConfigDir + 'CONFIG.000');
  Rewrite(F, 1);
  BlockWrite(F, JoyOn, 1);
  BlockWrite(F, GravisPad, 1);
  BlockWrite(F, KeyCfg[2], 1);
  BlockWrite(F, KeyCfg[3], 1);
  BlockWrite(F, KeyCfg[0], 1);
  BlockWrite(F, KeyCfg[1], 1);
  BlockWrite(F, KeyCfg[6], 1);
  BlockWrite(F, KeyCfg[4], 1);
  BlockWrite(F, KeyCfg[5], 1);
  BlockWrite(F, KeyCfg[7], 1);
  BlockWrite(F, JoyMinX, 2);
  BlockWrite(F, JoyMaxX, 2);
  BlockWrite(F, JoyMinY, 2);
  BlockWrite(F, JoyMaxY, 2);
  BlockWrite(F, ColorAnimMode, 1);
  BlockWrite(F, ColorAnimOn, 1);
  BlockWrite(F, ColorAnimSlow, 1);
  BlockWrite(F, MusicVolume, 1);
  BlockWrite(F, SfxVolume, 1);
  BlockWrite(F, SpeakerSfxOn, 2);
  BlockWrite(F, DetailLevel, 2);
  BlockWrite(F, Test8086, 1);
  Pos := FilePos(F);
  BlockWrite(F, Pos, 4);
  Close(F);
  R := IOResult;
  if (R = 103) or (R = 101) or (R = 150) then
    InfoBox('error', 'WRITE PROTECTED FILE', 'CANT WRITE CONFIG')
  else if R <> 0 then
    InfoBox('error', 'ERROR WHILE SAVING CONFIGURATION', '');
end;

{ ======== Key assignment dialog ======== }

{ Key assignment dialog: LEFT, RIGHT, UP, DOWN, JUMP, FIRE, SPECIAL each read one key press into KeyCfg[2,3,0,1,6,4,5]
  (Esc and left Shift are not accepted); DONE refuses duplicates among those seven. KeyCfg[7] is not offered. }
procedure KeySetupMenu;
var
  Done: Boolean;
  Pad1: Integer; { unused, keeps the frame layout }
  Ev: Integer;
  Pad2: array[0..7] of Byte; { unused, keeps the frame layout }

  procedure DrawKeyNames;
  var
    Y: Integer;
    Pad3: Word; { unused, keeps the frame layout }
  begin
    DrawSeg := segscr[6];
    Y := Dlg.Top + 4 + $14 + Dlg.ItemH;
    if (Ev = EvSelect) and (Dlg.Cur = 1) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[2]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 2) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[3]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 3) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[0]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 4) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[1]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 5) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[6]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 6) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[4]));
    Inc(Y, Dlg.ItemH);
    if (Ev = EvSelect) and (Dlg.Cur = 7) then TextAdd := 8 else TextAdd := 0;
    DrawText(Dlg.Left + $78, Y, KeyName(KeyCfg[5]));
    ShowScreen;
    MenuDrawn := True;
  end;

  function ReadKeyCode: Byte;
  var
    I: Integer;
  begin
    RedrawMenu(Dlg);
    DrawKeyNames;
    ShowScreen;
    Ev := 0;
    FillBytes(Keys, 96, 0);
    I := 0;
    repeat
      Inc(I);
      if I > $58 then
      begin
        DrawTitleFx(SegA000);
        I := 0;
      end;
    until (Keys[I] <> 0) and (I <> $2A) and (I <> 1);
    Keys[I] := 0;
    ReadKeyCode := I;
  end;

  procedure CheckKeys;
  var
    A: array[0..6] of Byte;
    I, J: Integer;
    Ok: Boolean;
  begin
    A[0] := KeyCfg[2];
    A[1] := KeyCfg[3];
    A[2] := KeyCfg[0];
    A[3] := KeyCfg[1];
    A[4] := KeyCfg[6];
    A[5] := KeyCfg[4];
    A[6] := KeyCfg[5];
    Ok := True;
    for I := 1 to 6 do
      for J := 0 to I - 1 do
        if A[I] = A[J] then Ok := False;
    if Ok then
      Done := True
    else
    begin
      InfoBox('key setup error', 'YOU USED THE SAME KEY TWICE !', 'TRY AGAIN');
      Dlg.Cur := 0;
    end;
  end;

begin
  StorePage(1);
  Dlg.Left := 40;
  Dlg.Top := 42;
  Dlg.Right := $118;
  Dlg.Bottom := $C3;
  Dlg.ItemH := 14;
  Dlg.Style := 0;
  Dlg.Cur := 0;
  Dlg.Prev := 0;
  Dlg.Last := 8;
  Dlg.Title := 'custom key setup';
  Dlg.Items[0] := 'LOAD DEFAULT KEYS';
  Dlg.Items[1] := 'LEFT';
  Dlg.Items[2] := 'RIGHT';
  Dlg.Items[3] := 'UP';
  Dlg.Items[4] := 'DOWN';
  Dlg.Items[5] := 'JUMP';
  Dlg.Items[6] := 'FIRE';
  Dlg.Items[7] := 'SPECIAL';
  Dlg.Items[8] := 'DONE';
  DrawMenu(Dlg);
  DrawKeyNames;
  ShowScreen;
  Done := False;
  repeat
    RunMenu(Dlg, Ev);
    RedrawMenu(Dlg);
    DrawKeyNames;
    ShowScreen;
    if Ev = EvBack then
      CheckKeys
    else if Ev = EvSelect then
      case Dlg.Cur of
        0: SetDefaultKeys;
        1: begin KeyCfg[2] := ReadKeyCode; Inc(Dlg.Cur); end;
        2: begin KeyCfg[3] := ReadKeyCode; Inc(Dlg.Cur); end;
        3: begin KeyCfg[0] := ReadKeyCode; Inc(Dlg.Cur); end;
        4: begin KeyCfg[1] := ReadKeyCode; Inc(Dlg.Cur); end;
        5: begin KeyCfg[6] := ReadKeyCode; Inc(Dlg.Cur); end;
        6: begin KeyCfg[4] := ReadKeyCode; Inc(Dlg.Cur); end;
        7: begin KeyCfg[5] := ReadKeyCode; Inc(Dlg.Cur); end;
        8: CheckKeys;
      end;
    RedrawMenu(Dlg);
    DrawKeyNames;
    ShowScreen;
  until Done;
  LoadPage(1);
end;

{ ======== Saved game slot list ======== }

{ Load-game dialog over SAVE.0..3 (title = first 16 bytes, byte 17 must be $1A). Returns the slot or -1. }
function SelectSavedGame: Integer;
var
  J, I: Integer;
  Names: array[0..3] of string[20];
  SR: SearchRec;
  F: File;
  Edit: string;
  Ev: Integer;
  Pad: Integer; { unused, keeps the frame layout }
  Done: Boolean;
begin
  FindFirst(ConfigDir + 'SAVE.?', Archive, SR);
  for I := 0 to 3 do Names[I] := 'EMPTY';
  while DosError = 0 do
  begin
    I := Ord(SR.Name[6]) - Ord('0');
    if I <= 3 then
    begin
      Assign(F, ConfigDir + SR.Name);
      Reset(F, 1);
      BlockRead(F, Names[I][1], 16);
      Names[I][0] := #16;
      BlockRead(F, SaveMarker, 1);
      Close(F);
      Ev := 0;
      if SaveMarker <> $1A then
        Ev := 1
      else
        for J := 1 to 16 do
          if not (Names[I][J] in [' ', '0'..'9', 'A'..'Z']) then
          begin
            Ev := 1;
            Break;
          end;
      if (IOResult <> 0) or (Ev <> 0) then
        Names[I] := 'EMPTY'
      else
        while Names[I][Length(Names[I])] = ' ' do
          Delete(Names[I], Length(Names[I]), 1);
    end;
    FindNext(SR);
  end;
  Dlg.Title := 'select game to load';
  Dlg.Left := $3C;
  Dlg.Right := $118;
  Dlg.Top := $28;
  Dlg.Bottom := $92;
  Dlg.Last := 4;
  Dlg.Style := 0;
  Dlg.ItemH := 14;
  Dlg.Cur := 0;
  Dlg.Prev := Dlg.Cur;
  for I := 0 to 4 do Dlg.Items[I] := Names[I];
  Dlg.Items[4] := 'QUIT BACK TO MENU';
  StorePage(1);
  DrawMenu(Dlg);
  ShowScreen;
  Done := False;
  repeat
    RunMenu(Dlg, Ev);
    RedrawMenu(Dlg);
    ShowScreen;
    if Ev = EvSelect then
    begin
      if Dlg.Cur = 4 then
        Break
      else if Names[Dlg.Cur] <> 'EMPTY' then
        Break;
    end
    else if Ev = EvBack then
    begin
      Dlg.Cur := 4;
      Break;
    end;
    RedrawMenu(Dlg);
    ShowScreen;
  until Done;
  LoadPage(1);
  if Dlg.Cur = 4 then Dlg.Cur := -1;
  SelectSavedGame := Dlg.Cur;
end;

{ ======== Difficulty screen with the portrait transition effect (TransitionEffect, nested) ======== }

{ Dialog panel in the colours of the difficulty screen (palette indices $15..$38). }
procedure DrawMenuBox(X1, Y1, X2, Y2: Integer);
begin
  FillRect(X1 + 4, Y1 + $15, X2 - 4, Y2 - 4, $10);
  Bevel(X1 + 4, Y1 + $15, X2 - 4 + 1 - (X1 + 4), Y2 - 4 - (Y1 + $14), $1C, $24);
  FillRect(X1 + 4, Y2 - 3, X2 - 4, Y2, $15);
  FillRect(X1, Y1 + $15, X1 + 3, Y2, $15);
  FillRect(X2 - 3, Y1 + $15, X2, Y2, $15);
  FillRect(X1, Y1, X2, Y1 + $14, $15);
  Bevel(X1, Y1 - 1, X2 - X1 + 2, Y2 + 2 - Y1, $24, $1C);
  Mem[DrawSeg: (Y1 - 1) * 320 + X1] := $38;
  Mem[DrawSeg: (X2 - 4) + (Y2 - 4) * 320] := $38;
end;

{ Difficulty screen: EASY, MEDIUM, HARD, TURBO (DifficultyLevel 0..3, initially 1), each with a portrait from segscr[9] (128 x
  99 pixels, colour 0 transparent, in the 160 x 100 cell at column (n and 1) * 160 + 20, row ((n and 3) shr 1) * 100). Moving
  the choice morphs the old portrait into the new one (TransitionEffect mode 0), Enter dissolves the screen (mode 2); Esc sets
  DifficultyLevel to $FF and dissolves differently (mode 1). TURBO sets UseUnchain, which makes VMode.SetUpVideoMode choose
  the 70 Hz mode instead of 59.7 Hz: a pass of the level loop is one retrace, so Turbo then plays 17% faster (the mode is
  not set again after a planet approach, which ends in SetModeX). }
procedure SelectDifficulty;
var
  Dir: Integer;
  Act: Integer;
  Pad1: array[0..1] of Word; { unused, keeps the frame layout }
  Done: Boolean;
  Prev: Word;
  Pad2: array[0..2] of Word; { unused, keeps the frame layout }
  A, B, T: Integer;

  { Animates the portrait box (128 x 98 pixels at screen offset Ofs) in 32 frames. X and Y are the offsets in page 9 of the
    old and the new portrait (Y unused in modes 1 and 2). Every frame starts as a copy of the background box (page 6); then
    every opaque pixel of the old portrait is moved along a straight line over the 32 frames, in steps of 1/32 of the line
    (LineGradient: frame k holds the pixel after k + 1 steps, so the last frame is at the end of the line; the colour index is
    interpolated the same way). Frames are 128 pixels wide, 100 rows, 12800 bytes each, frame k in BufSeg[k div 5] at (k mod
    5) * $3200. Then the frames are shown in turn, one per retrace (0.46 s at 70 Hz).
      mode 0 (the choice moved): the line goes to a pixel of the new portrait; both portraits are scanned in a shuffled order
        (ScratchTab: permutations of the columns and rows) and the scan of the portrait with fewer pixels is restarted, so
        that
        every pixel of both is used;
      mode 1 (Esc): each pixel flies, colour unchanged, to a random point of the box border (left or right edge at a random
        row, or top or bottom row at a random column);
      mode 2 (Enter): each pixel flies, colour unchanged, to the middle of the box (64, 50). }
  procedure TransitionEffect(Mode, Ofs, X, Y: Word);
  var
    SrcSeg: Word;
    DstSeg: Word;
    DstOfs: Word;

    { Plots one moving pixel into all 32 frames: position (X, Y) and colour V run from (X0, Y0, V0) to (X1, Y1, V1) in 32
      equal steps, kept as 8.8 fixed point (delta * 256 / 32 per frame, a step is added before the first store). Frame k
      gets colour byte V at row Y * 128 + column X, in the layout BufSeg[k div 5] + (k mod 5) * $3200; the 32 stores are
      unrolled. }
    procedure LineGradient(X0, Y0, V0, X1, Y1, V1: Integer); assembler;
    asm
        mov ax, word ptr X1
        sub ax, word ptr X0
        shl ax, 8
        sar ax, 5
        mov di, ax
        mov dx, word ptr X0
        shl dx, 8
        add dx, ax
        mov ax, word ptr Y1
        sub ax, word ptr Y0
        shl ax, 8
        sar ax, 5
        mov si, ax
        mov cx, word ptr Y0
        shl cx, 8
        add cx, ax
        mov ax, word ptr V1
        sub ax, word ptr V0
        shl ax, 8
        sar ax, 5
        push bp
        mov bp, word ptr V0
        shl bp, 8
        add bp, ax
        xchg bp, ax
        mov es, word ptr BufSeg[0]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[2]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[4]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[6]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[8]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[10]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 06400h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 06A00h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx - 03800h], ah
        add cx, si
        add dx, di
        add ax, bp
        mov es, word ptr BufSeg[12]
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx], ah
        add cx, si
        add dx, di
        add ax, bp
        mov bh, ch
        mov bl, dh
        add bl, bl
        shr bx, 1
        mov byte ptr es:[bx + 03200h], ah
        pop bp
    end;
    { Pixel scanners of the transition. ScanA (and ScanB for the second portrait, whose column index is offset by $40) looks
      for the next opaque (non-zero) pixel of the portrait whose top left is at offset Base of segscr[9]: ScanOfsA is the
      offset of the current row, ScanColA / ScanRowA count columns 0..127 and rows 0..98. Its colour goes to PointAVal and
      its column to PointAX. While ScanStateA is 1 it walks the rows in order and, inside a row, the columns in the
      shuffled order ScratchTab[(col + row) and $7F]. When the rows run out it sets ScanStateA to -1 and from then on takes
      a row from ScratchTab[$80 + (col + row) and $7F] (a shuffle of 0..98), so the portrait is scanned again in random
      order: the smaller portrait is reused until the larger is used up. Modes 1 and 2 use only StepA and NextA, which
      step the cursor over the first portrait in plain row and column order, once (the end is ScanStateA = -1). }
    procedure StepA;
    begin
      Inc(ScanColA);
      if ScanColA > $7F then
      begin
        Inc(ScanRowA);
        if ScanRowA >= $63 then
        ScanStateA := -1
      else
        Inc(ScanOfsA, $140);
        ScanColA := 0;
      end;
    end;

    procedure ScanA(Base: Word); assembler;
    asm
        mov ax, ScanSeg
        mov es, ax
        mov di, ScanOfsA
        mov cx, ScanColA
        mov dx, ScanRowA
        mov bx, cx
        add bx, dx
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        mov ax, ScanStateA
        cmp ax, 0FFFFh
        je @4
      @1:
        inc cx
        cmp cx, 07Fh
        jle @3
        xor cx, cx
        inc dx
        cmp dx, 063h
        jb @2
        mov ScanStateA, 0FFFFh
        jmp @4
      @2:
        add di, 0140h
      @3:
        mov bx, cx
        add bx, dx
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        cmp byte ptr es:[bx + di], 0
        je @1
        jmp @6
      @4:
        inc cx
        cmp cx, 07Fh
        jle @5
        xor cx, cx
        inc dx
      @5:
        mov si, cx
        add si, dx
        and si, 07Fh
        add si, offset ScratchTab
        mov dl, byte ptr [si + 080h]
        mov ax, dx
        mov di, ax
        shl di, 6
        shl ax, 8
        add di, ax
        add di, word ptr Base
        mov bx, cx
        add bx, dx
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        cmp byte ptr es:[bx + di], 0
        je @4
      @6:
        mov al, byte ptr es:[bx + di]
        xor ah, ah
        mov PointAVal, ax
        mov ScanOfsA, di
        mov PointAX, bx
        mov ScanColA, cx
        mov ScanRowA, dx
    end;
    procedure ScanB(Base: Word); assembler;
    asm
        mov ax, ScanSeg
        mov es, ax
        mov di, ScanOfsB
        mov cx, ScanColB
        mov dx, ScanRowB
        mov bx, cx
        add bx, dx
        add bx, 040h
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        mov ax, ScanStateB
        cmp ax, 0FFFFh
        je @4
      @1:
        inc cx
        cmp cx, 07Fh
        jle @3
        xor cx, cx
        inc dx
        cmp dx, 063h
        jb @2
        mov ScanStateB, 0FFFFh
        jmp @4
      @2:
        add di, 0140h
      @3:
        mov bx, cx
        add bx, dx
        add bx, 040h
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        cmp byte ptr es:[bx + di], 0
        je @1
        jmp @6
      @4:
        inc cx
        cmp cx, 07Fh
        jle @5
        xor cx, cx
        inc dx
      @5:
        mov si, cx
        add si, dx
        and si, 07Fh
        add si, offset ScratchTab
        mov dl, byte ptr [si + 080h]
        mov ax, dx
        mov di, ax
        shl di, 6
        shl ax, 8
        add di, ax
        add di, word ptr Base
        mov bx, cx
        add bx, dx
        add bx, 040h
        and bx, 07Fh
        mov bl, byte ptr ScratchTab[bx]
        cmp byte ptr es:[bx + di], 0
        je @4
      @6:
        mov al, byte ptr es:[bx + di]
        xor ah, ah
        mov PointBVal, ax
        mov ScanOfsB, di
        mov PointBX, bx
        mov ScanColB, cx
        mov ScanRowB, dx
    end;
    procedure NextA; assembler;
    asm
        inc ScanColA
        mov ax, ScanStateA
        cmp ax, 0FFFFh
        je @2
        mov ax, ScanColA
        cmp ax, 07Fh
        jle @3
        mov ScanColA, 0
        inc ScanRowA
        mov ax, ScanRowA
        cmp ax, 063h
        jb @1
        mov ScanStateA, 0FFFFh
        jmp @2
      @1:
        add ScanOfsA, 0140h
        jmp @3
      @2:
        mov di, ScanRowA
        add di, ScanColA
        and di, 07Fh
        mov bx, offset ScratchTab
        mov bl, byte ptr [bx + di + 080h]
        xor bh, bh
        mov ScanRowA, bx
        mov di, bx
        shl di, 8
        shl bx, 6
        add di, bx
        add di, X { BASM addresses the parent's X in this frame: reads DstSeg (result unused) }
        mov ScanOfsA, di
      @3:
        mov di, ScanRowA
        add di, ScanColA
        and di, 07Fh
        mov bx, offset ScratchTab
        mov al, byte ptr [bx + di]
        xor ah, ah
        mov PointAX, ax
    end;
  begin
    for SliceNo := 0 to $1F do
    begin
      DstSeg := BufSeg[SliceNo div 5];
      DstOfs := (SliceNo mod 5) * $3200 + 2 + $80;
      SrcSeg := segscr[6];
      asm
        mov dx, ds
        mov es, DstSeg
        mov di, DstOfs
        mov si, Ofs
        mov ds, SrcSeg
        mov bx, 062h
        cld
      @1:
        mov cx, 020h
        db 66h
        rep movsw
        add si, 0C0h
        dec bx
        jne @1
        mov ds, dx
      end;
    end;
    ScanColA := 0;
    ScanRowA := 0;
    ScanOfsA := X;
    ScanColB := 0;
    ScanRowB := 0;
    ScanOfsB := Y;
    ScanSeg := segscr[9];
    if Mode = 0 then
    begin
      ScanStateA := 1;
      ScanStateB := 1;
      repeat
        ScanA(X);
        ScanB(Y);
        LineGradient(PointAX, ScanRowA, PointAVal, PointBX, ScanRowB, PointBVal);
      until (ScanStateA = -1) and (ScanStateB = -1);
    end
    else if Mode = 1 then
    begin
      ScanStateA := 1;
      repeat
        while (ScanRowA < $63) and (Mem[ScanSeg: ScanColA + ScanOfsA] = 0) do StepA;
        PointAVal := Mem[ScanSeg: ScanColA + ScanOfsA];
        if Random(2) = 0 then
        begin
          if Random(2) = 0 then ScanColB := $7F else ScanColB := 0;
          ScanRowB := Random($64);
        end
        else
        begin
          ScanColB := Random($80);
          ScanRowB := Random(2) * $63;
        end;
        LineGradient(ScanColA, ScanRowA, PointAVal, ScanColB, ScanRowB, PointAVal);
        NextA;
      until ScanStateA = -1;
    end
    else
    begin
      ScanStateA := 1;
      repeat
        while (ScanRowA < $63) and (Mem[ScanSeg: ScanColA + ScanOfsA] = 0) do StepA;
        PointAVal := Mem[ScanSeg: ScanColA + ScanOfsA];
        LineGradient(ScanColA, ScanRowA, PointAVal, $40, $32, PointAVal);
        NextA;
      until ScanStateA = -1;
    end;
    DstSeg := segscr[6];
    asm
      mov dx, ds
      cld
      mov es, SegA000
      mov di, Ofs
      add di, 027E0h
      mov si, di
      mov ds, DstSeg
      mov bx, 050h
    @1:
      mov cx, 010h
      rep movsw
      add di, 0120h
      add si, 0120h
      dec bx
      jne @1
      mov ds, dx
    end;
    for SliceNo := 0 to $1F do
    begin
      DstSeg := BufSeg[SliceNo div 5];
      DstOfs := (SliceNo mod 5) * $3200 + 2 + $80;
      asm
        mov dx, ds
        mov es, SegA000
        mov di, Ofs
        mov si, DstOfs
        mov ds, DstSeg
        mov bx, 062h
        cld
      @1:
        mov cx, 01Ch
        db 66h
        rep movsw
        add di, 0D0h
        add si, 010h
        dec bx
        jne @1
        mov ds, dx
      end;
      WaitRetrace;
    end;
  end;

  procedure DrawMasked(Dest, SrcSeg, SrcOfs: Word); assembler;
  asm
      mov dx, ds
      mov es, SegA000
      mov di, word ptr Dest
      mov si, word ptr SrcOfs
      mov ds, word ptr SrcSeg
      mov bx, 062h
      cld
    @1:
      mov cx, 038h
    @2:
      lodsw
      or al, al
      je @3
      mov byte ptr es:[di], al
    @3:
      or ah, ah
      je @4
      mov byte ptr es:[di + 1], ah
    @4:
      add di, 2
      dec cx
      jne @2
      add di, 0D0h
      add si, 0D0h
      dec bx
      jne @1
      mov ds, dx
  end;
begin
  SplatBackPages := False;
  Dlg.Title := 'select difficulty';
  Dlg.Left := $50;
  Dlg.Right := $F2;
  Dlg.Top := $3C;
  Dlg.Bottom := $B4;
  Dlg.Last := 3;
  Dlg.Style := $F0;
  Dlg.ItemH := 14;
  Dlg.Cur := 1;
  Dlg.Prev := Dlg.Cur;
  Dlg.Items[0] := 'EASY';
  Dlg.Items[1] := 'MEDIUM';
  Dlg.Items[2] := 'HARD';
  Dlg.Items[3] := 'TURBO';
  for MenuIdx := 0 to $7F do
    ScratchTab[MenuIdx] := MenuIdx and $7F;
  for MenuIdx := 0 to $FF do
  begin
    A := Random($80);
    B := Random($80);
    T := ScratchTab[A];
    ScratchTab[A] := ScratchTab[B];
    ScratchTab[B] := T;
  end;
  for MenuIdx := 0 to $7F do
    ScratchTab[MenuIdx + $80] := MenuIdx mod $63;
  for MenuIdx := 0 to $FF do
  begin
    A := Random($80);
    B := Random($80);
    T := ScratchTab[A + $80];
    ScratchTab[A + $80] := ScratchTab[B + $80];
    ScratchTab[B + $80] := T;
  end;
  BufSeg[0] := segscr[1];
  BufSeg[1] := segscr[2];
  BufSeg[2] := segscr[3];
  BufSeg[3] := segscr[14];
  BufSeg[4] := segscr[11];
  BufSeg[5] := segscr[12];
  BufSeg[6] := segscr[13];
  FadeOut($F);
  ClearPage(SegA000);
  Move(LevelPal, SkyPal[0], $30);
  Move(LevelPal[240], SkyPal[0][240], $30);
  DrawSeg := segscr[6];
  ClearPage(DrawSeg);
  Done := False;
  DifficultyLevel := 1;
  Dir := 0;
  DrawMenuBox(Dlg.Left, Dlg.Top, Dlg.Right, Dlg.Bottom);
  FontIdx := 0;
  UpCaseText := False;
  TextAdd := 0;
  DrawText(Dlg.Left + 8, Dlg.Top, Dlg.Title);
  UpCaseText := True;
  Bevel(Dlg.Left + $10, Dlg.Top + $2A, $3C, $3B, $F2, $F1);
  for MenuIdx := 0 to 3 do
    DrawText(Dlg.Left + $14, Dlg.Top + $2D + MenuIdx * $E, Dlg.Items[MenuIdx]);
  ShowScreen;
  CopyPage(DrawSeg, segscr[4]);
  TextAdd := 8;
  DrawText(Dlg.Left + $14, Dlg.Top + $2D + DifficultyLevel * $E, Dlg.Items[DifficultyLevel]);
  DrawSeg := SegA000;
  DrawText(Dlg.Left + $14, Dlg.Top + $2D + DifficultyLevel * $E, Dlg.Items[DifficultyLevel]);
  TextAdd := 0;
  DrawMasked(Dlg.Right - $72 + (Dlg.Top + $A) * 320, segscr[9],
    (DifficultyLevel and 1) * $A0 + $14 + ((DifficultyLevel and 3) shr 1) * $64 * 320);
  RestoreDrops;
  Prev := DifficultyLevel;
  FadeIn(SkyPal[0], $1F);
  repeat
    Act := 0;
    repeat
      DrawTitleFx(SegA000);
      if JoyOn = True then
      begin
        if (SubSecond and $F) <> (SavedTimeLeft and $F) then
        begin
          SavedTimeLeft := SubSecond;
          PollJoystick;
          if (JoyDirY = 1) and (PrevMenuJoyY <> 1) then
          begin
            Dir := 1;
            PrevMenuJoyY := 1;
          end
          else if (JoyDirY = -1) and (PrevMenuJoyY <> -1) then
          begin
            Dir := -1;
            PrevMenuJoyY := -1;
          end
          else if JoyDirY = 0 then
            PrevMenuJoyY := 0;
          if JoyDirY = 0 then
            if JoyDirX = -1 then
              Keys[ScanLeft] := 1
            else if JoyDirX = 1 then
              Keys[ScanRight] := 1;
        end;
        if ButtonsChanged then
        begin
          Done := True;
          Act := EvSelect;
        end;
      end;
      if (Keys[ScanDown] <> 0) or (Keys[ScanRight] <> 0) then
      begin
        Dir := 1;
        Keys[ScanDown] := 0;
        Keys[ScanRight] := 0;
      end
      else if (Keys[ScanUp] <> 0) or (Keys[ScanLeft] <> 0) then
      begin
        Dir := -1;
        Keys[ScanUp] := 0;
        Keys[ScanLeft] := 0;
      end
      else if Keys[ScanEsc] <> 0 then
      begin
        Done := True;
        DifficultyLevel := $FF;
        Dir := 0;
        Act := EvBack;
        Keys[ScanEsc] := 0;
      end
      else if (Keys[ScanSpace] <> 0) or (Keys[ScanEnter] <> 0) then
      begin
        Act := EvSelect;
        Done := True;
        Keys[ScanSpace] := 0;
        Keys[ScanEnter] := 0;
      end;
    until (Dir <> 0) or (Act <> 0);
    if Dir <> 0 then
    begin
      PlayMenuSfx(1);
      RetraceBlip;
      Prev := DifficultyLevel and 3;
      if Dir = -1 then
        if DifficultyLevel > 0 then Dec(DifficultyLevel) else DifficultyLevel := 3;
      if Dir = 1 then
        if DifficultyLevel < 3 then Inc(DifficultyLevel) else DifficultyLevel := 0;
      Dir := 0;
      DrawSeg := segscr[6];
      CopyPage(segscr[4], DrawSeg);
      TextAdd := 8;
      DrawText(Dlg.Left + $14, Dlg.Top + $2D + DifficultyLevel * $E, Dlg.Items[DifficultyLevel]);
      TextAdd := 0;
      TransitionEffect(0, Dlg.Right - $72 + (Dlg.Top + $A) * 320,
        (Prev and 1) * $A0 + $14 + ((Prev and 3) shr 1) * $64 * 320,
        (DifficultyLevel and 1) * $A0 + $14 + ((DifficultyLevel and 3) shr 1) * $64 * 320);
      RestoreDrops;
      Prev := DifficultyLevel;
    end;
  until Done;
  PlayMenuSfx(2);
  RetraceBlip;
  if DifficultyLevel = 3 then UseUnchain := True else UseUnchain := False;
  if DifficultyLevel = $FF then
  begin
    TransitionEffect(1, Dlg.Right - $72 + (Dlg.Top + $A) * 320,
      (Prev and 1) * $A0 + $14 + ((Prev and 3) shr 1) * $64 * 320, 0);
    ClearPage(SegA000);
    SetPaletteBios(LevelPal);
  end
  else
    TransitionEffect(2, Dlg.Right - $72 + (Dlg.Top + $A) * 320,
      (Prev and 1) * $A0 + $14 + ((Prev and 3) shr 1) * $64 * 320, 0);
  FadeOut($F);
  MenuPicReload := True;
  MenuDrawn := False;
end;

{ ======== Options menu ======== }

{ Options: music volume, sound effect volume (steps of 8, up to $F0), joystick setup, key setup, graphics detail,
  colour animation, DONE. Left/right change the value, Enter opens the sub-dialogs. }
procedure OptionsMenu;
var
  Done: Boolean;
  Pad1: Integer; { unused, keeps the frame layout }
  Ev: Integer;
  Pad2: array[0..13] of Byte; { unused, keeps the frame layout }
begin
  UpdateSoundLabels;
  UpdateColorLabel;
  UpdateDetailLabel;
  DrawMenu(OptMenu);
  RedrawMenu(OptMenu);
  ShowScreen;
  Done := False;
  repeat
    RunMenu(OptMenu, Ev);
    RedrawMenu(OptMenu);
    ShowScreen;
    if Ev = EvBack then
      Done := True
    else
      case OptMenu.Cur of
        OptMusic:
          if SoundReady and not SpeakerOnly then
          begin
            if Ev < 0 then
            begin
              if MusicVolume <= 8 then MusicVolume := 0 else Dec(MusicVolume, 8);
            end
            else if Ev > 0 then
            begin
              Inc(MusicVolume, 8);
              if MusicVolume > $F0 then MusicVolume := $F0;
            end;
            UpdateSoundLabels;
            if MenuSongOn then
              if MusicVolume <= 0 then SetMusicVolume(1) else SetMusicVolume(MusicVolume);
          end;
        OptSfx:
          if SoundReady and not SpeakerOnly then
          begin
            if Ev < 0 then
            begin
              if SfxVolume <= 8 then SfxVolume := 1 else Dec(SfxVolume, 8);
            end
            else if Ev > 0 then
            begin
              Inc(SfxVolume, 8);
              if SfxVolume > $F0 then SfxVolume := $F0;
            end;
            UpdateSoundLabels;
            if SfxVolume <= 0 then SetSfxVolume(1) else SetSfxVolume(SfxVolume);
          end;
        OptJoystick: if Ev = EvSelect then CalibrateJoystick;
        OptKeys: if Ev = EvSelect then KeySetupMenu;
        OptDetail:
          begin
            if Ev < 0 then
            begin
              if DetailLevel = 0 then DetailLevel := 2 else Dec(DetailLevel);
            end
            else if Ev > 0 then
            begin
              if DetailLevel = 2 then DetailLevel := 0 else Inc(DetailLevel);
            end;
            UpdateDetailLabel;
          end;
        OptColors:
          begin
            if Ev < 0 then
            begin
              if ColorAnimMode = 0 then ColorAnimMode := 2 else Dec(ColorAnimMode);
            end
            else if Ev > 0 then
            begin
              if ColorAnimMode = 2 then ColorAnimMode := 0 else Inc(ColorAnimMode);
            end;
            UpdateColorLabel;
          end;
        OptDone: if Ev = EvSelect then Done := True;
      end;
    if not Done then
    begin
      RedrawMenu(OptMenu);
      ShowScreen;
    end;
  until Done;
  MenuDrawn := False;
  ShowMenu;
end;

{ ======== Sound card initialisation and start-up ======== }

{ Prepares empty menu pages for dialogs that run before a main menu exists (first-run setup, sound failure). }
procedure ResetMenuPages;
begin
  ColorAnimMode := 0;
  UpdateColorLabel;
  MainMenu.Cur := 0;
  MenuPicReload := True;
  MenuDrawn := False;
  TitleFxOn := False;
  InitMenuScreen;
  MenuDrawn := True;
  ClearPage(segscr[6]);
  ClearPage(segscr[7]);
  ClearPage(segscr[8]);
end;

{ Loads the card configuration and driver, initialises it and sets the flags from the card name: NOSNDCRD no sound,
  PCSPEAKR speaker only (SpeakerOnly, effects on), anything else a real card (voices loaded). A failure tells the
  player to run SETUP and halts. }
procedure InitSoundCard;

  procedure SoundSetupFailed;
  begin
    ResetMenuPages;
    InfoBox('setup', 'PLEASE RUN SETUP TO', 'CONFIGURE YOUR SOUND CARD');
    SoundReady := False;
    Halt;
  end;

begin
  SoundReady := True;
  if (LoadSoundCard(TSoundParams(Cfg)) <> 0) or (LoadDriverImage <> 0) then
    SoundSetupFailed;
  if InitDriver(DriverImage^, CardImage^, Cfg) = -1 then
  begin
    FreeSoundImages;
    SoundSetupFailed;
  end;
  if SoundReady then
  begin
    DriverLoaded := True;
    Info := GetDriverInfo;
    if CardName = 'NOSNDCRD' then
    begin
      SoundReady := False;
      SpeakerOnly := False;
      SpeakerSfxOn := 0;
      MusicVolume := 0;
      SfxVolume := 0;
    end
    else if CardName = 'PCSPEAKR' then
    begin
      SoundReady := True;
      SpeakerOnly := True;
      SpeakerSfxOn := 1;
      MusicVolume := 0;
      SfxVolume := 0;
    end
    else
    begin
      SpeakerOnly := False;
      SpeakerSfxOn := 0;
      SoundReady := True;
      LoadMenuSfx;
    end;
  end;
end;

{ Startup: without a valid CONFIG.000 shows the options menu and saves the result; always initialises sound. }
procedure StartupSetup;
var
  I: Integer;
begin
  if not LoadConfig then
  begin
    ResetMenuPages;
    InitSoundCard;
    StartMenuSong;
    OptionsMenu;
    SaveConfig;
  end
  else
    InitSoundCard;
  TitleFxOn := True;
end;

{ ======== Episode selection ======== }

{ Episode selection with 11 entries (10 episodes and BONUS LEVELS). Up/down or the letters 1-6, A, B, C, X, Z select, Enter
  accepts; unavailable episodes are drawn dim and refused with the order message. BONUS LEVELS sets EpisodeNo to 999. Holding
  F10, F11 and F12 together plays that episode's ending scene instead (CheatEpisode = EpisodeNo + $FF).
  The picture (134 x 110 pixels at column 164, row 50; MENU.000 chunks 9..19, four per segment of segscr[2..4] at (n and 3) *
  $3E80) changes with a cross-fade through a grey palette: GrayPalette moves the picture colours $50..$EF towards grey in 32
  retraces, Blend frames follow until 64 timer ticks have passed (the loop adds the ticks elapsed since its last pass; a key
  or button cuts it short), the new picture is drawn and RestorePalette moves the colours back to the picture palette in 32
  retraces. }
procedure EpisodeMenu;
var
  F: File;
  Unused1, Unused2: Integer; { unused, keeps the frame layout }
  I: Integer;
  Unused3: Byte; { unused, keeps the frame layout }
  Done: Boolean;
  Sel: Integer;
  Y: Integer;
  Action: Integer;
  Dir: Integer;
  Img: ^Byte;
  Table: array[0..255] of Byte;
  Gray: array[0..255] of Byte;
  Avail: array[0..10] of Boolean;

  { One frame of the cross-fade: for each pixel of the 134 x 110 picture (136 per row are processed) the screen at DstOfs gets
    the colour $10 + (gB * MulA) div 128 + (gA * MulB) div 128, with gA and gB the grey levels g = (30 R + 59 G + 11 B) div
    100 (0..63) of the pixel in A (SegA, the old picture, read SrcOfs bytes further on, so the old picture slides sideways)
    and in B (SegB, the new picture); palette entries $10..$4F are a grey ramp. The caller uses MulA = 2 I and MulB = 128 - 2
    I, I rising from 0 to 63. }
  procedure Blend(SegA, SegB, DstOfs, SrcOfs: Word; MulA, MulB: Byte);
  var
    Spare, J: Integer;
  begin
    for J := 0 to 255 do
    begin
      XlatTab[J] := Gray[J] * MulA shr 7 + $10;
      ScratchTab[J] := Gray[J] * MulB shr 7;
    end;
    asm
      mov es,SegA000
      mov ax,SegA
      db 8Eh,0E0h
      mov ax,SegB
      db 8Eh,0E8h
      xor bh,bh
      cld
      mov di,3F24h
      add di,DstOfs
      mov si,3F24h
      add si,SrcOfs
      push bp
      mov bp,6Eh
    @1:
      mov cx,22h
    @2:
      db 65h,66h
      mov dx,[di]
      db 66h
      rol dx,16
      mov bl,dl
      mov al,byte ptr [bx+offset XlatTab]
      db 64h
      mov bl,[si+2]
      add al,byte ptr [bx+offset ScratchTab]
      mov bl,dh
      mov ah,byte ptr [bx+offset XlatTab]
      db 64h
      mov bl,[si+3]
      add ah,byte ptr [bx+offset ScratchTab]
      db 66h
      rol dx,16
      db 66h
      shl ax,16
      mov bl,dl
      mov al,byte ptr [bx+offset XlatTab]
      db 64h
      mov bl,[si]
      add al,byte ptr [bx+offset ScratchTab]
      mov bl,dh
      mov ah,byte ptr [bx+offset XlatTab]
      db 64h
      mov bl,[si+1]
      add ah,byte ptr [bx+offset ScratchTab]
      db 66h
      stosw
      add si,4
      loop @2
      add di,0B8h
      add si,0B8h
      dec bp
      jne @1
      pop bp
    end;
  end;

  procedure PutPicture(var Src; Dest: Word); assembler;
  asm
    push ds
    mov es,Dest
    mov di,3F24h
    lds si,Src
    cld
    xor ax,ax
    mov dx,6Eh
  @1:
    mov cx,43h
    rep movsw
    add di,0BAh
    dec dx
    jne @1
    pop ds
  end;

  procedure MessageBox(const L1, L2, L3, L4: string);
  var
    TextY, Top, Bottom, Left, Right, Spare, W2, W1, SavedPage: Integer;
    { Top and Bottom first hold line widths, then the box rows }
  begin
    CopyPage(segscr[6], segscr[7]);
    CopyPage(SegA000, segscr[6]);
    CopyPage(segscr[6], segscr[1]);
    SavedPage := DrawSeg;
    TextY := $46;
    DrawSeg := segscr[6];
    UpCaseText := False;
    W1 := TextWidth(L1);
    W2 := TextWidth(L2);
    Top := TextWidth(L3);
    Bottom := TextWidth(L4);
    if Bottom > Top then
      Top := Bottom;
    if Top > W2 then
      W2 := Top;
    if W2 > W1 then
      W1 := W2;
    W1 := W1 + $28;
    if W1 > $140 then
      W1 := $140;
    Top := $46;
    Bottom := $90;
    Left := $A0 - W1 div 2;
    Right := Left + W1;
    FillRect(Left, Top, Right, Bottom, $10);
    Bevel(Left + 4, Top + $15, Right - 4 + 1 - (Left + 4), Bottom - 4 - (Top + $14), $F0, $F1);
    Bevel(Left, Top - 1, Right - Left + 2, Bottom + 2 - Top, $F1, $F0);
    TextAdd := 8;
    DrawText(Left + $14, TextY, L1);
    UpCaseText := True;
    TextAdd := 0;
    DrawText(Left + $14, TextY + $18, L2);
    DrawText(Left + $14, TextY + $26, L3);
    DrawText(Left + $14, TextY + $26 + $E, L4);
    CopyPage(DrawSeg, SegA000);
    AnimUntilKey;
    CopyPage(segscr[7], segscr[6]);
    DrawTitleFx(segscr[1]);
    DrawTitleFx(segscr[1]);
    CopyPage(segscr[1], SegA000);
    DrawSeg := SavedPage;
  end;

  { Sets WorldNo (first world of the episode's files LEVEL0.nnn / SPRITES.nnn) and BonusMapNo for EpisodeNo (clamped to
    0..9, the entry 10 maps to WorldNo -1) and tells whether the episode's files exist: world 0, 3, 6, 9, 12, 15 for
    episodes 1-6, then 30, 33, 36 and 50 for the extra ones; BonusMapNo 0, 3, 6, 9, 12, 15, 18, 21, 24, 27. }
  function EpisodeAvailable: Boolean;
  var
    S: string[3];
  begin
    if EpisodeNo < 0 then
      EpisodeNo := 9
    else if EpisodeNo > 9 then
      EpisodeNo := 0;
    case EpisodeNo of
      0:
        begin
          WorldNo := 0;
          BonusMapNo := WorldNo;
        end;
      1:
        begin
          WorldNo := 3;
          BonusMapNo := WorldNo;
        end;
      2:
        begin
          WorldNo := 6;
          BonusMapNo := WorldNo;
        end;
      3:
        begin
          WorldNo := 9;
          BonusMapNo := WorldNo;
        end;
      4:
        begin
          WorldNo := 12;
          BonusMapNo := WorldNo;
        end;
      5:
        begin
          WorldNo := 15;
          BonusMapNo := 15;
        end;
      6:
        begin
          WorldNo := 30;
          BonusMapNo := 18;
        end;
      7:
        begin
          WorldNo := 33;
          BonusMapNo := 21;
        end;
      8:
        begin
          WorldNo := 36;
          BonusMapNo := 24;
        end;
      9:
        begin
          WorldNo := 50;
          BonusMapNo := 27;
        end;
    else
      WorldNo := -1;
    end;
    WorldCount := 0;
    Str(WorldNo, S);
    if Length(S) = 1 then
      S := '00' + S
    else if Length(S) = 2 then
      S := '0' + S;
    if FileExist('LEVEL0.' + S) and FileExist('SPRITES.' + S) then
      EpisodeAvailable := True
    else
      EpisodeAvailable := False;
  end;

  { Moves the picture colours (palette entries $50..$EF of the episode palette) towards grey, g = (30 R + 59 G + 11 B) div 100
    in all three components, by one DAC level per retrace for 32 retraces (FadeToPalette), so a component further than 32
    levels from g does not arrive; the other colours stay. }
  procedure GrayPalette;
  var
    J: Integer;
    V: Byte;
  begin
    Move(SkyPal[2], CurPal, $300);
    Move(SkyPal[2], Pal457C, $300);
    for J := $50 to $EF do
      with Pal457C[J] do
      begin
        V := (R * 30 + G * 59 + B * 11) div 100;
        R := V;
        G := V;
        B := V;
      end;
    FadeToPalette(Pal457C, $10);
  end;

  procedure RestorePalette;
  begin
    MoveBytes(SkyPal[2], Pal457C, $300);
    FadeToPalette(Pal457C, $10);
  end;

  { Highlights episode entry Idx: the 146 x 15 pixels at (MenuX + 6, MenuY + 2) become Delta - (pixel and 7), a reversed ramp:
    $F7 - v (colours $F0..$F7) for Delta -9, an available episode, $FF - v ($F8..$FF) for Delta -1. }
  procedure Highlight(Idx, Delta: Integer); assembler;
  asm
    mov es,DrawSeg
    mov bx,Idx
    add bx,bx
    mov ax,word ptr MenuY[bx]
    add ax,2
    mov bx,ax
    shl ax,8
    shl bx,6
    add ax,bx
    mov di,6
    add di,ax
    mov bx,Idx
    add bx,bx
    add di,word ptr MenuX[bx]
    mov dl,byte ptr Delta
    mov bx,0Fh
    cld
  @1:
    mov cx,92h
  @2:
    mov al,es:[di]
    and al,7
    mov ah,dl
    sub ah,al
    mov es:[di],ah
    inc di
    dec cx
    jne @2
    add di,0AEh
    dec bx
    jne @1
  end;

begin
  SplatBackPages := False;
  ClearPage(SegA000);
  OpenFile('MENU.000', F);
  ScratchSeg := segscr[1];
  SkipRleChunk(F, $300);
  SkipRleChunk(F, $FA00);
  SkipRleChunk(F, $FA00);
  SkipRleChunk(F, $300);
  SkipRleChunk(F, $FA00);
  SkipRleChunk(F, $FA00);
  SkipRleChunk(F, $300);
  SkipRleChunk(F, $FA00);
  ReadRleChunk(F, Pal457C, $300);
  for I := 0 to 10 do
    ReadRleChunk(F, Mem[segscr[I div 4 + 2]:(I and 3) * $3E80], $3888);
  Close(F);
  Move(Pal457C, CurPal, $300);
  FillChar(Pal457C, $30, $3F);
  Pal457C[0].R := 7;
  Pal457C[0].G := 7;
  Pal457C[0].B := $F;
  MapPalette(Pal457C, Table, 100);
  FillChar(Table, $12, $12);
  Move(CurPal, Pal457C, $300);
  for I := 0 to 255 do
    Gray[I] := (Pal457C[I].R * 30 + Pal457C[I].G * 59 + Pal457C[I].B * 11) div 100;
  ClearPage(segscr[8]);
  ClearPage(segscr[9]);
  DrawSeg := segscr[6];
  ClearPage(DrawSeg);
  DrawTitleFx(DrawSeg);
  DrawTitleFx(DrawSeg);
  Move(LevelPal, Pal457C, $30);
  Move(LevelPal[240], Pal457C[240], $30);
  Move(Pal457C, SkyPal[2], $300);
  DrawMenuBox(8, $10, $138, $C4);
  FontIdx := 0;
  UpCaseText := False;
  TextAdd := 0;
  Y := $A0 - TextWidth('episodes') div 2;
  DrawText(Y, $10, 'episodes');
  UpCaseText := True;
  for EpisodeNo := 0 to 9 do
    Avail[EpisodeNo] := EpisodeAvailable;
  EpisodeNo := 0;
  if (not Avail[0]) and (Avail[9] = True) then
    EpisodeNo := 9;
  if FileExist('BONUS.000') then
    Avail[10] := True;
  RestoreDrops;
  Img := Ptr(segscr[EpisodeNo div 4 + 2], (EpisodeNo and 3) * $3E80);
  PutPicture(Img^, DrawSeg);
  Bevel($A3, $31, $88, $70, $F2, $F1);
  Sel := -1;
  for I := 0 to 10 do
  begin
    if Sel = I then
      FillRect(MenuX[I] + 5, MenuY[I] + 2, MenuX[I] + $97, MenuY[I] + $10, $10);
    if Avail[I] then
      TextAdd := 0
    else
      TextAdd := 8;
    DrawText(MenuX[I] + 6, MenuY[I] + 4, EpisodeChars[I]);
    DrawText(MenuX[I] + $18, MenuY[I] + 4, EpisodeName[I]);
    if EpisodeNo = I then
      if Avail[I] then
        Highlight(EpisodeNo, -9)
      else
        Highlight(EpisodeNo, -1);
  end;
  Sel := EpisodeNo;
  TextAdd := 0;
  DrawTitleFx(DrawSeg);
  DrawTitleFx(DrawSeg);
  CopyPage(DrawSeg, SegA000);
  CopyPage(DrawSeg, segscr[7]);
  DrawSeg := SegA000;
  CheatEpisode := 0;
  FadeIn(Pal457C, $1F);
  Done := False;
  repeat
    Dir := 0;
    Action := 0;
    repeat
      DrawTitleFx(SegA000);
      if JoyOn = True then
      begin
        if (SubSecond and $F) <> (SavedTimeLeft and $F) then
        begin
          SavedTimeLeft := SubSecond;
          PollJoystick;
          if (JoyDirY = 1) and (PrevMenuJoyY <> 1) then
          begin
            Dir := 1;
            PrevMenuJoyY := 1;
          end
          else if (JoyDirY = -1) and (PrevMenuJoyY <> -1) then
          begin
            Dir := -1;
            PrevMenuJoyY := -1;
          end
          else if JoyDirY = 0 then
            PrevMenuJoyY := 0;
          if JoyDirY = 0 then
          begin
            if JoyDirX = -1 then
              Keys[ScanLeft] := 1
            else if JoyDirX = 1 then
              Keys[ScanRight] := 1;
          end;
        end;
        if ButtonsChanged then
        begin
          Done := True;
          Action := EvSelect;
        end;
      end;
      if (Keys[ScanDown] <> 0) or (Keys[ScanRight] <> 0) then
      begin
        Dir := 1;
        Keys[ScanDown] := 0;
        Keys[ScanRight] := 0;
      end
      else if (Keys[ScanUp] <> 0) or (Keys[ScanLeft] <> 0) then
      begin
        Dir := -1;
        Keys[ScanUp] := 0;
        Keys[ScanLeft] := 0;
      end
      else if Keys[ScanEsc] <> 0 then
      begin
        Dir := 0;
        DifficultyLevel := $FF;
        Done := True;
        Action := EvBack;
        Keys[ScanEsc] := 0;
      end
      else if (Keys[ScanSpace] <> 0) or (Keys[ScanEnter] <> 0) then
      begin
        Action := EvSelect;
        Done := True;
        Keys[ScanSpace] := 0;
        Keys[ScanEnter] := 0;
      end
      else if (Keys[Scan1] <> 0) or (Keys[ScanHome] <> 0) then
      begin
        Action := ActDirect;
        Dir := 1;
        Keys[Scan1] := 0;
        Keys[ScanHome] := 0;
      end
      else if Keys[Scan2] <> 0 then
      begin
        Action := ActDirect;
        Dir := 2;
        Keys[Scan2] := 0;
      end
      else if Keys[Scan3] <> 0 then
      begin
        Action := ActDirect;
        Dir := 3;
        Keys[Scan3] := 0;
      end
      else if Keys[Scan4] <> 0 then
      begin
        Action := ActDirect;
        Dir := 4;
        Keys[Scan4] := 0;
      end
      else if Keys[Scan5] <> 0 then
      begin
        Action := ActDirect;
        Dir := 5;
        Keys[Scan5] := 0;
      end
      else if Keys[Scan6] <> 0 then
      begin
        Action := ActDirect;
        Dir := 6;
        Keys[Scan6] := 0;
      end
      else if Keys[ScanA] <> 0 then
      begin
        Action := ActDirect;
        Dir := 7;
        Keys[ScanA] := 0;
      end
      else if Keys[ScanB] <> 0 then
      begin
        Action := ActDirect;
        Dir := 8;
        Keys[ScanB] := 0;
      end
      else if Keys[ScanX] <> 0 then
      begin
        Action := ActDirect;
        Dir := $A;
        Keys[ScanX] := 0;
      end
      else if Keys[ScanZ] <> 0 then
      begin
        Action := ActDirect;
        Dir := $B;
        Keys[Scan0] := 0;  { original bug: clears 0, not Z, so Z stays down until released }
      end
      else if (Keys[ScanC] <> 0) or (Keys[ScanEnd] <> 0) then
      begin
        Action := ActDirect;
        Dir := 9;
        Keys[ScanC] := 0;
        Keys[ScanEnd] := 0;
      end
      else if (Keys[ScanF12] <> 0) and (Keys[ScanF11] <> 0) and (Keys[ScanF10] <> 0) then
      begin
        Write(#7);
        Action := EvSelect;
        if Avail[EpisodeNo] then
          CheatEpisode := EpisodeNo + CheatBase;
        Keys[ScanF12] := 0;
        Keys[ScanF11] := 0;
        Keys[ScanF10] := 0;
      end;
    until (Dir <> 0) or (Action <> 0);
    if CheatEpisode > 0 then
    begin
      FadeOut($F);
      Exit;
    end;
    KeyPressed := False;
    if Dir <> 0 then
    begin
      PlayMenuSfx(1);
      RetraceBlip;
      Img := Ptr(segscr[EpisodeNo div 4 + 2], (EpisodeNo and 3) * $3E80);
      PutPicture(Img^, segscr[8]);
      if Action <> ActDirect then
      begin
        Inc(EpisodeNo, Dir);
        if EpisodeNo > 10 then
          EpisodeNo := 0
        else if EpisodeNo < 0 then
          EpisodeNo := 10;
      end
      else
        EpisodeNo := Dir - 1;
      Img := Ptr(segscr[EpisodeNo div 4 + 2], (EpisodeNo and 3) * $3E80);
      PutPicture(Img^, segscr[9]);
      RestoreDrops;
      for I := 0 to 10 do
      begin
        if Sel = I then
          FillRect(MenuX[I] + 5, MenuY[I] + 2, MenuX[I] + $97, MenuY[I] + $10, $10);
        if Avail[I] then
          TextAdd := 0
        else
          TextAdd := 8;
        DrawText(MenuX[I] + 6, MenuY[I] + 4, EpisodeChars[I]);
        DrawText(MenuX[I] + $18, MenuY[I] + 4, EpisodeName[I]);
        if EpisodeNo = I then
          if Avail[I] then
            Highlight(EpisodeNo, -9)
          else
            Highlight(EpisodeNo, -1);
      end;
      Sel := EpisodeNo;
      TextAdd := 0;
      DrawTitleFx(SegA000);
      GrayPalette;
      I := 0;
      Ticks := 0;
      Y := 0;
      repeat
        if Dir > 0 then
          Blend(segscr[8], segscr[9], 0, Y, I + I, $80 - I - I)
        else
          Blend(segscr[8], segscr[9], 0, -Y, I + I, $80 - I - I);
        if Ticks = 0 then
          repeat
          until Ticks <> 0;
        Inc(Y, 2);
        Inc(I, Integer(Ticks));
        Ticks := 0;
      until (I > $3F) or KeyPressed or ButtonsChanged;
      PutPicture(Img^, SegA000);
      if I > $3F then
        RestorePalette
      else
      begin
        MoveBytes(SkyPal[2], Pal457C, $300);
        FadeToPalette(Pal457C, 4);
      end;
      RestoreDrops;
    end;
    if (DifficultyLevel <> $FF) and Done then
    begin
      if EpisodeNo = EpisodeBonus then
        EpisodeNo := BonusEpisodeNo
      else if not EpisodeAvailable then
      begin
        PlayMenuSfx(2);
        RetraceBlip;
        Done := False;
        MessageBox('episode not available', 'READ THE ORDER INFO TO FIND OUT',
          'HOW TO PURCHASE THIS EPISODE FROM', 'EPIC MEGAGAMES');
      end;
    end;
  until Done;
  PlayMenuSfx(2);
  RetraceBlip;
  LevelNo := 0;
  FadeOut($1F);
  MenuPicReload := True;
  MenuDrawn := False;
end;

{ ======== Main menu loop and attract cycle ======== }

{ Main program after InitJazz: setup, optional demo given on the command line (MacroRecordNo), STARTUP.0SC, then the menu:
  NEW GAME (difficulty, episode, RunGameSession, hi-score entry), LOAD GAME, INSTRUCTIONS (INSTRUCT.0SC), OPTIONS, ORDER
  (ORDER.0SC), QUIT. After 700 idle loops the attract cycle runs, step by step (AttractStep): demo 1; hi-score table
  and demo 2; demo 3; hi-score table and demo 4; STARTUP.0SC; repeat. Quit plays END.0SC and ExitScreen. }
procedure MainMenuLoop;
var
  Joy: Integer;
  Evt: Integer;
  Quit: Boolean;
begin
  SongPlaying := False;
  MenuSongOn := False;
  StartupSetup;
  if MacroRecordNo >= 0 then
  begin
    if MacroRecordNo > 0 then
    begin
      MenuDrawn := False;
      MenuPicReload := True;
      ShowMenu;
      SelectDifficulty;
    end
    else
    begin
      DifficultyLevel := 1;
      UseUnchain := False;
    end;
    if DifficultyLevel <> $FF then
    begin
      MacroNo := -MacroRecordNo;
      MacroPos := 0;
      RunGameSession;
      MenuPicReload := True;
      MenuDrawn := False;
    end;
  end;
  StartMenuSong;
  if not DebugMode then
  begin
    PlayScene('STARTUP.0SC', segscr[4], segscr[3], segscr[2]);
    MenuDrawn := False;
    MenuPicReload := True;
  end;
  StartMenuSong;
  Quit := False;
  MainMenu.Cur := 0;
  MenuPicReload := True;
  MenuDrawn := False;
  ShowMenu;
  AttractStep := 1;
  repeat
    RunMenu(MainMenu, Evt);
    ShowMenu;
    if Evt = EvIdle then
    begin
      if AttractStep > 4 then
      begin
        AttractStep := 0;
        FadeOut($F);
        PlayScene('STARTUP.0SC', segscr[4], segscr[3], segscr[2]);
        MenuDrawn := False;
        MenuPicReload := True;
      end
      else
      begin
        if (AttractStep = 2) or (AttractStep = 4) then
        begin
          EpisodeNo := 0;
          PlayerScore := 0;
          EnterHiScore;
        end;
        MacroNo := AttractStep;
        LoadMacro(MacroNo);
        if MacroNo <> -1 then
        begin
          FadeOut($F);
          StopMenuSong;
          Joy := Byte(JoyOn);
          JoyOn := True;
          HookMacroKey;
          ResetPlayer;
          DifficultyLevel := 1;
          UseUnchain := False;
          PlayDemo(1);
          HookKeys;
          JoyOn := Boolean(Joy);
          MenuPicReload := True;
          MenuDrawn := False;
          StartMenuSong;
        end;
      end;
      Inc(AttractStep);
    end
    else if Evt = EvBack then
      Quit := True
    else if Evt = EvSelect then
    begin
      case MainMenu.Cur of
        MmNewGame:
          begin
            if not DebugMode then
            begin
              LevelNo := 0;
              WorldNo := 0;
            end;
            SelectDifficulty;
            if (DifficultyLevel <> $FF) and (not DebugMode) then
            begin
              EpisodeMenu;
              if CheatEpisode > 0 then
              begin
                if CheatEpisode - CheatBase = 9 then
                  CheatSceneName := 'ENDEX'
                else if CheatEpisode - CheatBase = EpisodeBonus then
                  CheatSceneName := 'BONUS'
                else
                begin
                  Str(CheatEpisode - $FE, CheatSceneName);
                  CheatSceneName := 'ENDE' + CheatSceneName;
                end;
                StopMenuSong;
                PlayScene(CheatSceneName, segscr[4], segscr[3], segscr[2]);
                StartMenuSong;
                MenuDrawn := False;
                MenuPicReload := True;
                CheatEpisode := 0;
                Continue;
              end;
            end;
            LevelEndTimer := 0;
            UnusedGameWord := 0;
            ResetPlayer;
            if DifficultyLevel = $FF then
              MenuDrawn := False
            else
            begin
              if SongPlaying and SoundReady then
              begin
                StopMenuSong;
                RunGameSession;
                StartMenuSong;
              end
              else
                RunGameSession;
              MenuPicReload := True;
              if (LevelResult <> 1) and (EpisodeNo <> BonusEpisodeNo) then
              begin
                MenuDrawn := False;
                ShowMenu;
                PlayerScore := PlayerScore * 10;
                EnterHiScore;
              end
              else
                MenuDrawn := False;
            end;
          end;
        MmLoadGame:
          begin
            ResetPlayer;
            MenuIdx := SelectSavedGame;
            if MenuIdx >= 0 then
            begin
              if ReadSaveFile(Byte(MenuIdx)) = 0 then
              begin
                if SoundReady and not SpeakerOnly then
                  SongPlaying := True;
                if SongPlaying and SoundReady then
                begin
                  StopMenuSong;
                  RunGameSession;
                  StartMenuSong;
                end
                else
                  RunGameSession;
                MenuPicReload := True;
              end;
            end;
            MenuDrawn := False;
          end;
        MmInstructions:
          begin
            PlayScene('INSTRUCT.0SC', segscr[4], segscr[3], segscr[2]);
            MenuDrawn := False;
            MenuPicReload := True;
          end;
        MmOptions:
          begin
            OptionsMenu;
            SaveConfig;
            if HolidaySeason then
              ClearSnowCols;
          end;
        MmOrder:
          begin
            PlayScene('ORDER.0SC', segscr[4], segscr[3], segscr[2]);
            MenuDrawn := False;
            MenuPicReload := True;
          end;
      else
        Quit := True;
      end;
    end;
    if not MenuDrawn then
      ShowMenu;
  until Quit;
  if not DebugMode then
  begin
    FadeOut($1F);
    PlayScene('END.0SC', segscr[4], segscr[3], segscr[2]);
  end;
  ExitScreen;
end;

begin
  InitMenuState;
end.
