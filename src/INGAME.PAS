unit InGame;
{ In-game menu, save/load slots, level-select helpers and the greetings box (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

function WriteSaveFile(Slot: Byte; Title: string): Integer;
function ReadSaveFile(Slot: Byte): Integer;
procedure ShowGreetings;
function GameMenu: Integer;
function SlotMenu(Saving: Integer): Integer;

const
  Greeting: string[34] = 'try figure diz out! greetz, arjan';

var
  PrevJoyX, PrevJoyY: Integer;
  TextEnd: Integer;

implementation

uses Crt, Dos, Clock, DrvLoad, Vga, Globals, Audio, MacroJoy, Keyboard, Game;

const
  SaveTitleLen = 16; { SAVE.n: title bytes, then SaveMark, then the writer's RandSeed (at SaveSeedPos) }
  SaveMark = $1A;
  SaveSeedPos = $11;
  SaveFillerMax1 = 2000; { Random() bound of the filler between the seed and the second seed }
  SaveFillerMax2 = 1000; { and of the filler after the nine masked words }
  GmContinue = 0; { GameMenu items }
  GmSave = 1;
  GmLoad = 2;
  GmMusic = 3;
  GmSfx = 4;
  GmSlow = 5;
  GmDetail = 6;
  GmQuit = 7;
  ActSelect = 1111; { MenuInput results besides +-1 (down/up) and +-11 (right/left) }
  ActBack = -1111;

{ Writes SAVE.<Slot> (layout in the engine notes): 16 byte title, $1A, the random seed, 0..1999 random filler bytes,
  the seed again, nine words masked with the following random numbers (level, world, difficulty, start X, start Y,
  episode, world count, bonus map; the cheat flag unmasked), 0..999 more filler bytes and the greeting text.
  Random and RandSeed are those of the Borland System unit (seed := seed * $08088405 + 1, Random(n) = seed * n shr 32),
  which a reader of the file has to reproduce exactly. Returns 0, or -1 on an I/O error. }
function WriteSaveFile(Slot: Byte; Title: string): Integer;
var
  S: string[1];
  F: File;
  Pad: Longint; { keeps frame layout }
  I: Integer;
  N: Integer;
  B: Byte;
begin
  Str(Slot:1, S);
  Assign(F, ConfigDir + 'SAVE.' + S);
  Rewrite(F, 1);
  for I := Length(Title) + 1 to SaveTitleLen do Title[I] := ' ';
  BlockWrite(F, Title[1], SaveTitleLen);
  S := Chr(SaveMark);
  BlockWrite(F, S[1], 1);
  Randomize;
  BlockWrite(F, RandSeed, 4);
  N := Random(SaveFillerMax1);
  for I := 1 to N do
  begin
    B := Random(256);
    BlockWrite(F, B, 1);
  end;
  BlockWrite(F, RandSeed, 4);
  I := LevelNo xor Random(256);
  BlockWrite(F, I, 2);
  I := WorldNo xor Random(256);
  BlockWrite(F, I, 2);
  I := DifficultyLevel xor Random(256);
  BlockWrite(F, I, 2);
  I := Random(256) xor PlayerStartX;
  BlockWrite(F, I, 2);
  I := Random(256) xor PlayerStartY;
  BlockWrite(F, I, 2);
  I := EpisodeNo xor Random(256);
  BlockWrite(F, I, 2);
  I := WorldCount xor Random(256);
  BlockWrite(F, I, 2);
  I := Random(256) xor BonusMapNo;
  BlockWrite(F, I, 2);
  I := CheatUsed;
  BlockWrite(F, I, 2);
  N := Random(SaveFillerMax2);
  for I := 1 to N do
  begin
    B := Random(256);
    BlockWrite(F, B, 1);
  end;
  BlockWrite(F, Greeting[1], SizeOf(Greeting) - 1);
  Close(F);
  if IOResult <> 0 then
    WriteSaveFile := -1
  else
    WriteSaveFile := 0;
end;

{ Loads SAVE.<Slot>: replays the random generator to skip the filler and unmask the words; -1 when LEVEL0.<world> or
  SPRITES.<world> does not exist. Restores level, world, difficulty, episode, world count, bonus map and cheat flag, and
  reads the start position, which LoadLevel overwrites from the level file before it is used (a loaded game starts at the
  level's start). UseUnchain is not recomputed from the loaded difficulty (the refresh stays that of the last difficulty
  menu: a Turbo save may run at 60 Hz, a Hard one after a Turbo game at 70 Hz); everything else is reset as for a new game
  (3 lives, full energy, score 0, no ammunition, no shield). }
function ReadSaveFile(Slot: Byte): Integer;
var
  S: string[1];
  T: string[3];
  F: File;
  NewLevel, NewWorld: Integer;
  Unused1, Unused2, Unused3, Unused4: Integer; { keeps frame layout }
  RawLevel, RawWorld, RawDifficulty, RawStartX, RawStartY, RawEpisode, RawWorldCount, RawBonusMap, RawCheat: Integer;
  Unused5: Integer; { keeps frame layout }
begin
  ReadSaveFile := 0;
  Str(Slot:1, S);
  Assign(F, ConfigDir + 'SAVE.' + S);
  Reset(F, 1);
  Seek(F, SaveSeedPos);
  BlockRead(F, RandSeed, 4);
  Seek(F, FilePos(F) + Random(SaveFillerMax1));
  BlockRead(F, RandSeed, 4);
  BlockRead(F, RawLevel, 2);
  BlockRead(F, RawWorld, 2);
  BlockRead(F, RawDifficulty, 2);
  BlockRead(F, RawStartX, 2);
  BlockRead(F, RawStartY, 2);
  BlockRead(F, RawEpisode, 2);
  BlockRead(F, RawWorldCount, 2);
  BlockRead(F, RawBonusMap, 2);
  BlockRead(F, RawCheat, 2);
  Close(F);
  NewLevel := RawLevel xor Random(256);
  NewWorld := RawWorld xor Random(256);
  Str(NewWorld:0, T);
  if Length(T) = 1 then
    T := '00' + T
  else if Length(T) = 2 then
    T := '0' + T;
  if (IOResult <> 0) or not FileExist('LEVEL0.' + T) or not FileExist('SPRITES.' + T) then
  begin
    ReadSaveFile := -1;
    Exit;
  end;
  DifficultyLevel := RawDifficulty xor Random(256);
  PlayerStartX := RawStartX xor Random(256);
  PlayerStartY := RawStartY xor Random(256);
  EpisodeNo := RawEpisode xor Random(256);
  WorldCount := RawWorldCount xor Random(256);
  BonusMapNo := RawBonusMap xor Random(256);
  CheatUsed := Byte(RawCheat);
  WorldNo := NewWorld;
  LevelNo := NewLevel;
  LivesLeft := 3;
  BirdState := 0;
  ShieldOneHit := 0;
  FlyMode := 0;
  SpeedBoostTime := 0;
  PlayerEnergy := MaxEnergy;
  PlayerScore := 0;
  ShieldAnim := 0;
  ShieldHits := 0;
  InvincibleTime := 0;
  EnemiesKilled := 0;
  BonusWarp := False;
  FacingRight := True;
  FillChar(WeaponAmmo, 16, 0);
  FillBytes(EventSpawned^, $4000, 0);
  ReadSaveFile := 0;
end;

{ Copies the screen strip back from the off-screen planes. }
procedure RestoreStrip;
var
  Len1, Len2: Integer;
begin
  SelectAllPlanes;
  SetLatchCopyMode;
  Len1 := $804C - (PageBaseOfs + $3ABC);
  Len2 := $3ABC - Len1;
  if Len1 > 0 then
    Move(Mem[SegA000:PageBaseOfs + $7578], Mem[SegA000:VisPageOfs], Len1 + 1);
  if Len2 > 0 then
    Move(Mem[SegA000:$AD5], Mem[SegA000:VisPageOfs + 1 + Len1], Len2);
  SetCpuWriteMode;
end;

{ Draws text with the glyph routines; Style > 0 adds a latch-copied shadow. }
procedure DrawText(X, Y, Style: Integer; const S: string);
var
  Ofs, Row: Integer;
  PX: Integer;
  I: Word;
  Glyph: Pointer;
  Idx: Word;
begin
  SelectAllPlanes;
  if Style > 0 then
    asm
      mov dx, 3CEh
      mov ax, 1803h
      out dx, ax
      mov ax, 3F00h
      out dx, ax
      mov ax, 0F08h
      out dx, ax
      mov es, SegA000
      mov di, Style
      mov al, es:[di + 51h]
    end;
  Row := VisPageOfs + Mul84[Y];
  PX := X + (ScrollX and 3);
  for I := 1 to Length(S) do
  begin
    case S[I] of
      'A'..'Z': Idx := Ord(S[I]) - Ord('A') + 1;
      'a'..'z': Idx := Ord(S[I]) + 26 - Ord('a') + 1;
      '0'..'9': Idx := Ord(S[I]) + 52 - Ord('0') + 1;
    else
      begin
        Idx := 0;
        Inc(PX, GlyphWidth[0]);
        Continue;
      end;
    end;
    asm
      and Idx, 7Fh { memory form; Pascal 'and' compiles to mov/and/mov }
    end;
    Glyph := GlyphCode[Idx];
    if Glyph <> nil then
    begin
      Ofs := Row + PX shr 2;
      asm
        push ds
        mov ds, SegA000
        mov si, Ofs
        add si, 80h
        mov dx, 3C5h
        mov cx, PX
        and cx, 3
        mov ax, 11h
        rol ax, cl
        out dx, al
        call Glyph
        pop ds
      end;
      Inc(PX, GlyphWidth[Idx]);
    end;
  end;
  if Style > 0 then
    asm
      mov dx, 3CEh
      mov ax, 3
      out dx, ax
      mov ax, 0FF08h
      out dx, ax
    end;
  TextEnd := PX;
end;

{ Fills a rectangle on the visible mode X page; X coordinates count in pixels but work in groups of 4. }
procedure FillRect(X1, Y1, X2, Y2: Word; Color: Byte); assembler;
asm
  mov es, SegA000
  mov ax, Y1
  shl ax, 2
  mov di, ax
  shl ax, 2
  add di, ax
  shl ax, 2
  add di, ax
  add di, VisPageOfs
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov ax, X1
  shr ax, 2
  add di, ax
  mov bx, X2
  sub bx, X1
  shr bx, 2
  mov al, Color
  mov dx, Y2
  sub dx, Y1
@Row:
  mov cx, bx
  rep stosb
  add di, 54h
  sub di, bx
  dec dx
  jne @Row
end;

{ One pixel frame on the mode X page: top and left in Light, bottom and right in Dark. }
procedure Bevel(X1, Y1, X2, Y2: Word; Light, Dark: Byte); assembler;
asm
  mov es, SegA000
  mov ax, Y1
  shl ax, 2
  mov di, ax
  shl ax, 2
  add di, ax
  shl ax, 2
  add di, ax
  add di, VisPageOfs
  mov si, di
  mov dx, 3C4h
  mov al, 2
  out dx, al
  inc dx
  mov cx, X1
  and cx, 3
  mov al, 1
  shl al, cl
  out dx, al
  mov cx, Y2
  sub cx, Y1
  mov bx, cx
  mov di, si
  mov ax, X1
  shr ax, 2
  add di, ax
  mov al, Light
@Left:
  mov es:[di], al
  add di, 54h
  dec cx
  jne @Left
  mov cx, X2
  and cx, 3
  mov al, 1
  shl al, cl
  out dx, al
  mov cx, bx
  mov di, si
  mov ax, X2
  shr ax, 2
  add di, ax
  mov al, Dark
@Right:
  mov es:[di], al
  add di, 54h
  dec cx
  jne @Right
  mov di, si
  mov ax, X1
  shr ax, 2
  add di, ax
  mov si, X2
  sub si, X1
  inc si
  mov cx, X1
  and cx, 3
  mov al, 11h
  rol al, cl
  mov bl, Light
  push dx
  mov dl, bl
  sub dl, Dark
  jns @Top
  out dx, al
  mov byte ptr es:[di], 1
  rol al, 1
  adc di, 0
  dec si
  je @Bottom
@Top:
  pop dx
@Loop:
  out dx, al
  mov es:[di], bl
  rol al, 1
  adc di, 0
  dec si
  jne @Loop
@Bottom:
  mov si, X2
  sub si, X1
  inc si
  mov ax, Y2
  shl ax, 2
  mov di, ax
  shl ax, 2
  add di, ax
  shl ax, 2
  add di, ax
  add di, VisPageOfs
  mov ax, X1
  shr ax, 2
  add di, ax
  mov cx, X1
  and cx, 3
  mov al, 11h
  rol al, cl
  mov bl, Dark
  jmp @Out
@Next:
  rol al, 1
  adc di, 0
@Out:
  out dx, al
  mov es:[di], bl
  dec si
  jne @Next
  mov dl, Light
  sub bl, dl
  jns @Done
  mov byte ptr es:[di], 1
@Done:
end;

{ Draws a frame that grows from the centre of the rectangle to its full size. }
procedure OpenBox(X1, Y1, X2, Y2: Integer);
var
  Steps: Integer;
  CX, CY, CX2, CY2: Integer;
  Shift: Byte;
begin
  Shift := ScrollX and 3;
  Inc(X1, Shift);
  Inc(X2, Shift);
  CX := (X2 - X1) shr 1 + X1;
  CY := (Y2 - Y1) shr 1 + Y1;
  CX2 := CX + 1;
  CY2 := CY + 1;
  Steps := 0;
  repeat
    Bevel(CX, CY, CX2, CY2, 31, 31);
    if CX > X1 then Dec(CX);
    if CY > Y1 then Dec(CY);
    if CX2 < X2 then Inc(CX2);
    if CY2 < Y2 then Inc(CY2);
    Inc(Steps);
    if (Steps and 3) = 0 then WaitRetrace;
  until (CX = X1) and (CX2 = X2) and (CY = Y1) and (CY2 = Y2);
  Bevel(X1, Y1, X2, Y2, 13, 15);
  Bevel(X1 + 4, Y1 + 21, X2 - 4, Y2 - 4, 15, 13);
end;

{ Waits for a menu action: +-1 up/down, +-11 left/right, 1111 select, -1111 back. }
function MenuInput: Integer;
var
  Dir: Integer;
begin
  Dir := 0;
  repeat
    if JoyOn = True then
    begin
      PollJoystick;
      if (JoyDirY = 1) and (PrevJoyY <> 1) then
      begin
        Dir := 1;
        PrevJoyY := 1;
      end
      else if (JoyDirY = -1) and (PrevJoyY <> -1) then
      begin
        Dir := -1;
        PrevJoyY := -1;
      end
      else if JoyDirY = 0 then
        PrevJoyY := 0;
      if (JoyDirX = 1) and (PrevJoyX <> 1) then
      begin
        Dir := 11;
        PrevJoyX := 1;
      end
      else if (JoyDirX = -1) and (PrevJoyX <> -1) then
      begin
        Dir := -11;
        PrevJoyX := -1;
      end
      else if JoyDirX = 0 then
        PrevJoyX := 0;
      if ButtonsChanged then Dir := ActSelect;
    end;
    if Keys[ScanRight] <> 0 then
    begin
      Dir := 11;
      Keys[ScanRight] := 0;
    end
    else if Keys[ScanLeft] <> 0 then
    begin
      Dir := -11;
      Keys[ScanLeft] := 0;
    end
    else if Keys[ScanDown] <> 0 then
    begin
      Dir := 1;
      Keys[ScanDown] := 0;
    end
    else if Keys[ScanUp] <> 0 then
    begin
      Dir := -1;
      Keys[ScanUp] := 0;
    end
    else if (Keys[ScanSpace] <> 0) or (Keys[ScanEnter] <> 0) then
    begin
      Dir := ActSelect;
      Keys[ScanSpace] := 0;
      Keys[ScanEnter] := 0;
    end;
    if Keys[ScanEsc] <> 0 then
    begin
      Dir := ActBack;
      Keys[ScanEsc] := 0;
    end;
  until Dir <> 0;
  MenuInput := Dir;
end;

{ Draws the two-row volume bar at video offset Ofs (Level 0..32). }
procedure VolumeBar(Ofs, Level: Word); assembler;
asm
  push ds
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  cld
  mov di, Ofs
  add di, VisPageOfs
  mov Ofs, di
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  inc dx
  mov cx, 4
  mov ax, SegA000
  mov es, ax
  mov ds, ax
  mov ax, 1F1Fh
  rep stosw
  sub di, 8
  mov cl, 10h
  mov si, Level
  xor al, al
  and si, si
  jle @Done
  mov bl, 1
  or al, bl
@Shift:
  shl bl, 1
  cmp bl, 10h
  jne @Same
  out dx, al
  xor al, al
  mov bl, 1
  mov es:[di], cl
  inc di
@Same:
  or al, bl
  dec si
  jne @Shift
  xor al, bl
  out dx, al
  mov es:[di], cl
@Done:
  mov dx, 3C4h
  mov ax, 0F02h
  out dx, ax
  mov dx, 3CEh
  mov ax, 4105h
  out dx, ax
  mov cx, 8
  mov si, Ofs
  mov di, si
  add di, 54h
  rep movsb
  mov dx, 7
@Copy:
  mov cx, 8
  sub si, cx
  add di, 4Ch
  rep movsb
  dec dx
  jne @Copy
  mov dx, 3CEh
  mov ax, 4005h
  out dx, ax
  pop ds
end;

{ Greetings box of the programmer; waits for a key. }
procedure ShowGreetings;
begin
  OpenBox(20, 30, 168, 156);
  DrawText(30, 31, 0, 'arjan greetz:');
  DrawText(30, 65, 2, 'SILENTS PC    ID');
  DrawText(30, 75, 2, 'LORD C   MICHIEL');
  DrawText(30, 85, 2, 'FC   WITAN   OC');
  DrawText(30, 95, 2, 'SP  PU   WREAM');
  DrawText(30, 105, 2, 'MR BROWN DEATH ');
  DrawText(30, 115, 2, 'JAMES  LARS DCE');
  DrawText(30, 125, 2, 'TRAN  FAKER MRF');
  DrawText(30, 135, 0, 'SEE YA');
  WaitKey;
  RestoreStrip;
end;

{ In-game ESC menu: CONTINUE, SAVE, LOAD, MUSIC, SOUND FX, SLOW MOTION, DETAIL, QUIT. Returns the chosen item (0 continue
  or Esc, 1 save, 2 load, 7 quit); the other items act in place. Volumes use the VolumeKeys steps; with only a PC speaker
  there is an on/off switch for the effects. The game clock is restored on exit so menu time does not count. }
function GameMenu: Integer;
var
  Key, Hi, Sel: Integer;
begin
  NoSound;
  SavedSubSecond := SubSecond;
  SavedTimeLeft := TimeLeft;
  OpenBox(20, 20, 168, 146);
  DrawText(30, 21, 0, 'esc pressed');
  Sel := GmContinue;
  while True do
  begin
    Hi := Byte(Sel = GmContinue);
    DrawText(30, 45, Hi, 'CONTINUE GAME');
    Hi := Byte(Sel = GmSave);
    DrawText(30, 57, Hi, 'SAVE GAME');
    Hi := Byte(Sel = GmLoad);
    DrawText(30, 69, Hi, 'LOAD GAME');
    Hi := Byte(Sel = GmSlow);
    if SlowMotion then
    begin
      FillRect(130, 105, 166, 117, 31);
      DrawText(30, 105, Hi, 'SLOW MOTION ON');
    end
    else
    begin
      FillRect(130, 105, 166, 117, 31);
      DrawText(30, 105, Hi, 'SLOW MOTION OFF');
    end;
    Hi := Byte(Sel = GmDetail);
    FillRect(30, 117, 144, 129, 31);
    case DetailLevel of
      1: DrawText(30, 117, Hi, 'MEDIUM DETAIL');
      2: DrawText(30, 117, Hi, 'HIGH DETAIL');
    else
      begin
        DetailLevel := 0;
        DrawText(30, 117, Hi, 'LOW DETAIL');
      end;
    end;
    Hi := Byte(Sel = GmQuit);
    DrawText(30, 129, Hi, 'QUIT GAME');
    if SpeakerOnly then
    begin
      Hi := Byte(Sel = GmMusic);
      DrawText(30, 81, Hi, 'MUSIC');
      Hi := Byte(Sel = GmSfx);
      FillRect(110, 93, 144, 105, 31);
      if SpeakerSfxOn > 0 then
        DrawText(30, 93, Hi, 'SOUND FX ON')
      else
        DrawText(30, 93, Hi, 'SOUND FX OFF');
    end
    else if SoundReady then
    begin
      Hi := Byte(Sel = GmMusic);
      DrawText(30, 81, Hi, 'MUSIC');
      VolumeBar($1B08, SavedMusicVolume shr 3);
      Hi := Byte(Sel = GmSfx);
      DrawText(30, 93, Hi, 'SOUND FX');
      VolumeBar($1EF8, SavedSfxVolume shr 3);
    end
    else
    begin
      Hi := Byte(Sel = GmMusic);
      DrawText(30, 81, Hi, 'MUSIC OFF');
      VolumeBar($1B08, SavedMusicVolume shr 3);
      Hi := Byte(Sel = GmSfx);
      DrawText(30, 93, Hi, 'SOUND FX OFF');
    end;
    Key := MenuInput;
    RetraceBlip;
    if (Key = ActSelect) and (Sel in [GmContinue..GmLoad, GmQuit]) then
      Break
    else if Key = ActBack then
    begin
      PlaySfx(10);
      RetraceBlip;
      Sel := GmContinue;
      Break;
    end
    else if Key <= -11 then
    begin
      if Sel = GmSlow then SlowMotion := not SlowMotion;
      if Sel = GmDetail then
      begin
        if DetailLevel = 0 then
          DetailLevel := 2
        else
          Dec(DetailLevel);
      end;
      if SpeakerOnly and (Sel = GmSfx) then
      begin
        if SpeakerSfxOn = 0 then
          SpeakerSfxOn := 1
        else
          SpeakerSfxOn := 0;
      end
      else if SoundReady and not SpeakerOnly and (Sel in [GmMusic..GmSfx]) then
      begin
        PlaySfx($1B);
        if Sel = GmMusic then
        begin
          Keys[ScanMinus] := 1;
          VolumeKeys;
          VolumeKeys;
          Keys[ScanMinus] := 0;
          VolumeBar($1B08, SavedMusicVolume shr 3);
        end
        else if Sel = GmSfx then
        begin
          Keys[ScanLBracket] := 1;
          VolumeKeys;
          VolumeKeys;
          Keys[ScanLBracket] := 0;
          VolumeBar($1EF8, SavedSfxVolume shr 3);
        end;
      end;
    end
    else if Key >= 11 then
    begin
      if Sel = GmSlow then SlowMotion := not SlowMotion;
      if Sel = GmDetail then
      begin
        Inc(DetailLevel);
        if DetailLevel > 2 then DetailLevel := 0;
      end;
      if SpeakerOnly and (Sel = GmSfx) then
      begin
        if SpeakerSfxOn = 0 then
          SpeakerSfxOn := 1
        else
          SpeakerSfxOn := 0;
      end
      else if SoundReady and not SpeakerOnly and (Sel in [GmMusic..GmSfx]) then
      begin
        PlaySfx($1B);
        if Sel = GmMusic then
        begin
          Keys[ScanEquals] := 1;
          VolumeKeys;
          VolumeKeys;
          Keys[ScanEquals] := 0;
          VolumeBar($1B08, SavedMusicVolume shr 3);
        end
        else if Sel = GmSfx then
        begin
          Keys[ScanRBracket] := 1;
          VolumeKeys;
          VolumeKeys;
          Keys[ScanRBracket] := 0;
          VolumeBar($1EF8, SavedSfxVolume shr 3);
        end;
      end;
    end
    else
    begin
      PlaySfx($1B);
      RetraceBlip;
      Inc(Sel, Key);
      if Sel < 0 then
        Sel := GmQuit
      else if Sel > GmQuit then
        Sel := GmContinue;
    end;
  end;
  RestoreStrip;
  SubSecond := SavedSubSecond;
  TimeLeft := SavedTimeLeft;
  GameMenu := Sel;
end;

{ Slot list over SAVE.0..3. Saving = 1: the title is typed in (up to 16 characters of A-Z, 0-9, space) and the file is
  written at once. Returns the slot or -1. }
function SlotMenu(Saving: Integer): Integer;
var
  J, I, Key, Hi, Sel: Integer;
  Slots: array[0..3] of string[20];
  SR: SearchRec;
  F: File;
  Edit: string;
  Esc, Done: Boolean;
  Ch: Char;
  Phase: Integer;
  Unused: Integer; { keeps frame layout }

  procedure Blink;
  begin
    WaitRetrace;
    WaitRetrace;
    Bevel(4 - Phase + TextEnd, Sel * 12 + $42 + (4 - Phase), TextEnd + 4 + Phase, Sel * 12 + $42 + 5 + Phase, 14, 14);
    Phase := (Phase + 1) mod 5;
    Bevel(4 - Phase + TextEnd, Sel * 12 + $42 + (4 - Phase), TextEnd + 4 + Phase, Sel * 12 + $42 + 5 + Phase, 0, 0);
  end;

begin
  NoSound;
  SavedSubSecond := SubSecond;
  SavedTimeLeft := TimeLeft;
  FindFirst(ConfigDir + 'SAVE.?', Archive, SR);
  for I := 0 to 3 do Slots[I] := 'EMPTY';
  while DosError = 0 do
  begin
    I := Ord(SR.Name[6]) - Ord('0');
    if I <= 3 then
    begin
      Assign(F, ConfigDir + SR.Name);
      Reset(F, 1);
      BlockRead(F, Slots[I][1], 16);
      Slots[I][0] := #16;
      BlockRead(F, Ch, 1);
      Close(F);
      Key := 0;
      if Ch <> #26 then
        Key := 1
      else
        for J := 1 to 16 do
          if not (Slots[I][J] in [' ', '0'..'9', 'A'..'Z']) then
          begin
            Key := 1;
            Break;
          end;
      if (IOResult <> 0) or (Key <> 0) then
        Slots[I] := 'EMPTY'
      else
        while Slots[I][Length(Slots[I])] = ' ' do
          Delete(Slots[I], Length(Slots[I]), 1);
    end;
    FindNext(SR);
  end;
  OpenBox(40, 40, 280, 140);
  if Saving = 1 then
    DrawText(50, 41, 0, 'save game')
  else
    DrawText(50, 41, 0, 'load game');
  Sel := 0;
  while True do
  begin
    for I := 0 to 3 do
    begin
      Hi := Byte(Sel = I);
      DrawText(60, I * 12 + $41, Hi, Slots[I]);
    end;
    if Sel = 4 then
      Hi := 1
    else
      Hi := 0;
    DrawText(50, $76, Hi, 'QUIT BACK TO GAME');
    Key := MenuInput;
    RetraceBlip;
    if Key = ActSelect then
    begin
      if Sel = 4 then
        Break
      else if Saving = 1 then
      begin
        Edit := Slots[Sel];
        if Edit = 'EMPTY' then Edit[0] := #0;
        Done := False;
        Esc := False;
        ChainOld := True;
        Phase := 0;
        repeat
          FillRect(52, Sel * 12 + $41, 278, Sel * 12 + $4C, 14);
          DrawText(60, Sel * 12 + $41, 2, Edit);
          repeat
            Blink;
          until Crt.KeyPressed;
          PlaySfx($1B);
          RetraceBlip;
          Ch := ReadKey;
          if (Ch = #0) and Crt.KeyPressed then
            Ch := ReadKey
          else
            case Ch of
              ' ', '0'..'9', 'a'..'z', 'A'..'Z':
                if Length(Edit) < 16 then Edit := Edit + UpCase(Ch);
              #8:
                if Length(Edit) > 0 then Delete(Edit, Length(Edit), 1);
              #13:
                begin
                  Slots[Sel] := Edit;
                  Done := True;
                end;
              #27: Esc := True;
            end;
        until Done or Esc;
        PlaySfx(10);
        ChainOld := False;
        FillRect(52, Sel * 12 + $41, 278, Sel * 12 + $4C, 31);
        DrawText(60, Sel * 12 + $41, 1, Slots[Sel]);
        if Done then
        begin
          WriteSaveFile(Sel, Edit);
          Break;
        end;
      end
      else if Slots[Sel] <> 'EMPTY' then
        Break;
    end
    else if Key = ActBack then
    begin
      Sel := -1;
      Break;
    end
    else
    begin
      Inc(Sel, Key);
      if Sel < 0 then
        Sel := 4
      else if Sel > 4 then
        Sel := 0;
    end;
  end;
  if Sel = 4 then Sel := -1;
  SubSecond := SavedSubSecond;
  TimeLeft := SavedTimeLeft;
  RestoreStrip;
  SlotMenu := Sel;
end;

end.
