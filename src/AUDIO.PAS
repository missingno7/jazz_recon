unit Audio;
{ Sound and music: PC speaker effects, digitized effects from SAMPLES\ or the SOUNDS.00x archive, PSM songs.

  Effects are numbered 1..32 (0 = none). The level file names them (SfxName[1..32], 8-character archive entry names)
  and gives each a sampling rate (SfxRate); LoadSfx loads all 32 into Sfx. Events and actors only carry the number.
  Numbers 33..36 exist only for the PC speaker (SpkSfx): Bonus plays them directly when SpeakerOnly is set, or maps a
  digitized effect N to N + 32.

  Sound configuration (set by Menus.InitSoundCard from the card driver name in SOUNDCRD.INF):
    SoundReady   the MASI driver is loaded (also true for the PC speaker "card")
    SpeakerOnly  card PCSPEAKR: no digital effects and no music, effects come from the SpkSfx table
    neither      a real card; NOSNDCRD (no sound) clears SoundReady

  A digitized effect starts on one of four rotating voice slots (NextVoice 0..3): the slot's previous voice is
  stopped first, so at most four effects sound at once. Handles[] holds the driver's voice handle of each slot
  (FFFFh = free). Menu feedback uses two extra samples (JUMPA11 on cursor movement, ORB10S on selection). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

uses MASI;

type
  { One PC speaker effect: a tone whose frequency follows a sine sweep, advanced once per frame:
      Freq = Base + (SinTab[Phase and 3FFh] sar Shift);  Phase := Phase + Step.
    Dur is the length in frames; Dur = 0 marks an unused entry (never played). }
  TSpkSfx = record
    Base: Word;      { centre frequency in Hz }
    Step: Word;      { sine phase increment per frame (1024 steps per period) }
    Shift: Byte;     { sine amplitude reduction: SinTab (+-32767) shifted right by Shift }
    Phase: Word;     { starting phase }
    Dur: Byte;       { frames }
  end;

const
  SpkSfx: array[1..36] of TSpkSfx = (
    (Base: 600; Step: 80; Shift: 7; Phase: 0; Dur: 60),
    (Base: 60; Step: 10; Shift: 9; Phase: 256; Dur: 2),
    (Base: 60; Step: 60; Shift: 10; Phase: 256; Dur: 4),
    (Base: 600; Step: 80; Shift: 7; Phase: 0; Dur: 0),
    (Base: 600; Step: 100; Shift: 8; Phase: 0; Dur: 6),
    (Base: 200; Step: 8; Shift: 8; Phase: 0; Dur: 14),
    (Base: 320; Step: 20; Shift: 6; Phase: 150; Dur: 19),
    (Base: 700; Step: 40; Shift: 8; Phase: 256; Dur: 25),
    (Base: 300; Step: 3; Shift: 7; Phase: 0; Dur: 10),
    (Base: 400; Step: 256; Shift: 8; Phase: 0; Dur: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 274; Step: 256; Shift: 8; Phase: 0; Dur: 10),
    (Base: 18; Step: 512; Shift: 8; Phase: 255; Dur: 10),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 100; Step: 64; Shift: 6; Phase: 256; Dur: 4),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Dur: 7),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Dur: 3),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 1000; Step: 8; Shift: 4; Phase: 0; Dur: 20),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Dur: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Dur: 16),
    (Base: 400; Step: 64; Shift: 5; Phase: 0; Dur: 20),
    (Base: 130; Step: 60; Shift: 3; Phase: 0; Dur: 12),
    (Base: 2000; Step: 80; Shift: 8; Phase: 0; Dur: 16),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 100; Step: 50; Shift: 8; Phase: 200; Dur: 1),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 40; Step: 80; Shift: 4; Phase: 0; Dur: 20),
    (Base: 5000; Step: 80; Shift: 8; Phase: 0; Dur: 0),
    (Base: 300; Step: 3; Shift: 7; Phase: 0; Dur: 12),
    (Base: 274; Step: 256; Shift: 8; Phase: 0; Dur: 10),
    (Base: 600; Step: 100; Shift: 8; Phase: 0; Dur: 6),
    (Base: 100; Step: 10; Shift: 8; Phase: 0; Dur: 60));
{ MusicVolume and SfxVolume are the arguments of SetMusicVolume and SetSfxVolume (0 is replaced by 1); both range 0..F0h }
const
  MusicVolume: Byte = $A0;
const
  SfxVolume: Byte = $F0;
const
  DriverLoaded: Boolean = False;  { InitDriver succeeded; UnloadDriver undoes it }
const
  SpeakerOnly: Boolean = False;   { PC speaker card: SpkSfx effects only }
const
  SoundReady: Boolean = False;    { sound is available at all }
const
  SongLoaded: Boolean = False;    { Song holds a loaded PSM }
const
  SfxLoaded: Boolean = False;     { Sfx holds the level's 32 effects }
const
  MenuSfxLoaded: Boolean = False;  { the two menu samples are loaded }

var
  Song: TMasiSong;
  Cfg: TMasiConfig;
  Info: PMasiInfo;               { player state record of the driver (GetDriverInfo) }
  SongKey: string[8];            { name of the song block StartPsm looks up ('MAINSONG') }
  MenuMoveSmp: TMasiSample;      { JUMPA11, PlayMenuSfx(1): cursor movement }
  MenuSelectSmp: TMasiSample;    { ORB10S, PlayMenuSfx(2): selection }
  Sfx: array[1..32] of TMasiSample;
  Handles: array[0..32] of Word; { voice handle per slot (only 0..3 are used), FFFFh = free }
  LoadResult: Integer;           { last LoadPsm / LoadSfxFile result }
  NameBuf: string;
  VoiceCount: Integer;           { slots examined when stopping effects: 8 with an Ultrasound, else 4 }
  NextVoice: Word;               { slot the next effect uses, rotates 0..3 }
  MenuSongOn: Boolean;           { the menu song is running (Menus) }
  SongName: string;              { upper-case file name of the loaded song }
  SpeakerSfxOn: Word;            { PC speaker effects enabled (saved in CONFIG.000) }
  SpkBase: Word;                 { state of the running PC speaker effect, see TSpkSfx }
  SpkStep: Word;
  SpkPhase: Word;
  SpkShift: Word;
  SpkTicks: Integer;             { frames left, 0 = silent }
  SpkFreq: Word;                 { frequency of the current frame (the main loop re-sounds it every frame) }

procedure UnloadDriver;
procedure SetVoicesGame;
procedure SetVoicesMenu;
function LoadSfxFile(Name: string; var Smp: TMasiSample; Flags, Pan, Volume: Byte; Rate: Word): Integer;
procedure StepSpeakerSfx;
procedure PlaySfx(N: Word);
procedure PlaySfxPan(N: Word; Pan: Integer);
procedure FreeSfx;
procedure FreeSong;
procedure LoadSong(Name: string);
procedure LoadSfx;
procedure StartSong;
procedure StopSound;
procedure ShutdownSound;
procedure LoadMenuSfx;
procedure FreeMenuSfx;
procedure PlayMenuSfx(N: Word);

implementation

uses Crt, DrvLoad, Globals;

{ Shuts the sound driver down and releases the driver images (no-op when it was not loaded). }
procedure UnloadDriver;
begin
  if DriverLoaded then
  begin
    StopAllVoices;
    DoneDriver;
    FreeSoundImages;
    DriverLoaded := False;
  end;
end;

{ Mixer setup for the in-game song: SetMixer(16, C0h) on an Ultrasound, else SetMixer(8, C0h); 8 and 16 are
  the mixer voices (the song and the effects share them), C0h a gain of 0.75. Sets VoiceCount (8 or 4). }
procedure SetVoicesGame;
begin
  if GetDriverMode = 2 then
  begin
    VoiceCount := 8;
    SetMixer($10, $C0);
  end
  else
  begin
    VoiceCount := 4;
    SetMixer(8, $C0);
  end;
end;

{ As SetVoicesGame for the menu song, which uses SetMixer(12, C0h) instead of 8 on the other cards. }
procedure SetVoicesMenu;
begin
  if GetDriverMode = 2 then
  begin
    VoiceCount := 8;
    SetMixer($10, $C0);
  end
  else
  begin
    VoiceCount := 4;
    SetMixer($C, $C0);
  end;
end;

{ Loads one digitized effect into Smp and fills its header by hand (PSM files carry the header; the archive does not).
  Name containing 'SAMPLES\' is a plain file; any other name is looked up in the episode's archive SOUNDS.00n (n =
  first digit of EpisodeNo, so 999 gives SOUNDS.009).

  Archive layout (PROVEN from SOUNDS.000/.009): the last 4 bytes of the file hold the offset of the directory, which
  runs up to those 4 bytes. A directory entry is 18 bytes: 12-byte name padded with zero bytes, Longint offset of the
  sample data, Word length. A negative offset means 'the entry of SOUNDS.000 at the absolute value': the episode
  archives hold only a directory of such references. Offset 0 = not found (the data of the first entry starts at 4).
  The name search compares only as many characters as the key has, so a key matches any entry it is a prefix of
  (first one wins).

  Result: -1 nothing loaded (empty name, entry or file missing); otherwise the LoadSample result (0 ok). Smp.PlayRate
  is Rate (Hz); on any failure Smp.Instrument = FFFFh and Smp.Data = -1. }
function LoadSfxFile(Name: string; var Smp: TMasiSample; Flags, Pan, Volume: Byte; Rate: Word): Integer;
var
  Spare: Longint; { unused local, keeps frame layout }
  Res: Integer;
  S: string[12];
  FName: string[12];
  F: File;
  DirSize, EndPos: Longint;
  Size, Ofs, DirStart: Longint;
  DirLen: Word;

  { Looks Key up in the directory at DirStart (read into the scratch segment): upper-cases Key in place, then sets Ofs
    and Size from the first entry Key is a prefix of (Ofs = 0 when there is none). In assembler; the original used 32-bit
    loads that BASM cannot encode, hence the db 66h prefixes. }
  procedure FindEntry(Key: string);
  var
    P: ^string;
    Count: Word;
    ROfs, RSize: Longint;
  begin
    P := @Key;
    asm
      push ds
      lds si, P
      lodsb
      xor ah, ah
      mov cx, ax
      jcxz @done
      mov bl, 'a'
      mov bh, 'z'
    @next:
      lodsb
      cmp al, bl
      jb @skip
      cmp al, bh
      ja @skip
      sub byte ptr [si - 1], 20h
    @skip:
      loop @next
    @done:
      pop ds
    end;
    Seek(F, DirStart);
    BlockRead(F, Mem[ScratchSeg:0], DirLen);
    Count := DirLen;
    asm
      push ds
      mov ax, ScratchSeg
      mov es, ax
      xor di, di
      mov dx, Count
      lds si, P
      lodsb
      xor ah, ah
      mov cx, ax
      mov bx, si
      jmp @check
    @advance:
      add di, 12h
    @check:
      cmp di, dx
      jb @cmp0
      jmp @fail
    @cmp0:
      mov al, [si]
      cmp al, es:[di]
      jne @advance
      cmp cl, 1
      jne @cmp1
      jmp @found
    @cmp1:
      mov al, [si + 1]
      cmp al, es:[di + 1]
      jne @advance
      cmp cl, 2
      jne @cmp2
      jmp @found
    @cmp2:
      mov al, [si + 2]
      cmp al, es:[di + 2]
      jne @advance
      cmp cl, 3
      jne @cmp3
      jmp @found
    @cmp3:
      mov al, [si + 3]
      cmp al, es:[di + 3]
      jne @advance
      cmp cl, 4
      je @found
      mov al, [si + 4]
      cmp al, es:[di + 4]
      jne @advance
      cmp cl, 5
      je @found
      mov al, [si + 5]
      cmp al, es:[di + 5]
      jne @advance
      cmp cl, 6
      je @found
      mov al, [si + 6]
      cmp al, es:[di + 6]
      jne @advance
      cmp cl, 7
      je @found
      mov al, [si + 7]
      cmp al, es:[di + 7]
      jne @advance
      cmp cl, 8
      je @found
      mov al, [si + 8]
      cmp al, es:[di + 8]
      je @c9
      jmp @advance
    @c9:
      cmp cl, 9
      je @found
      mov al, [si + 9]
      cmp al, es:[di + 9]
      je @c10
      jmp @advance
    @c10:
      cmp cl, 10
      je @found
      mov al, [si + 10]
      cmp al, es:[di + 10]
      je @c11
      jmp @advance
    @c11:
      cmp cl, 11
      je @found
      mov al, [si + 11]
      cmp al, es:[di + 11]
      je @found
      jmp @advance
    @found:
      db 66h
      mov ax, es:[di + 0Ch]
      jmp @store
    @fail:
      db 66h, 31h, 0C0h { xor eax, eax: BASM would encode 33h }
    @store:
      pop ds
      db 66h
      mov word ptr ROfs, ax
      db 66h, 31h, 0DBh
      mov bx, es:[di + 10h]
      db 66h
      mov word ptr RSize, bx
    end;
    Ofs := ROfs;
    Size := RSize;
  end;

begin
  LoadSfxFile := -1;
  if Name <> '' then
  begin
    if Pos('SAMPLES\', Name) = 0 then
    begin
      Str(EpisodeNo:1, S);
      FName := 'SOUNDS.00' + S[1];
      OpenFile(FName, F);
      EndPos := FileSize(F) - 4;
      Seek(F, EndPos);
      BlockRead(F, DirStart, 4);
      Seek(F, DirStart);
      DirSize := EndPos - DirStart;
      DirLen := DirSize;
      FindEntry(Name);
      if Ofs = 0 then
      begin
        Close(F);
        Exit;
      end;
      if Ofs < 0 then
      begin
        Close(F);
        FName := 'SOUNDS.000';
        OpenFile(FName, F);
        Ofs := -Ofs;
      end;
      Seek(F, Ofs);
    end
    else
    begin
      Assign(F, Name);
      Reset(F, 1);
      if IOResult <> 0 then Exit;
      Size := FileSize(F);
    end;
    Smp.Voice := $FF;
    Smp.Flags := Flags;
    Smp.Length := Size;
    Smp.LoopStart := 0;
    Smp.LoopEnd := Smp.Length;
    Res := LoadSample(F, Smp);
    Smp.Pan := Pan;
    Smp.Volume := Volume;
    Smp.PlayRate := Rate;
    Move(Name, Smp.Name, 13);
    Close(F);
    if (Res <> 0) or (IOResult <> 0) then
    begin
      Smp.Instrument := $FFFF;
      Smp.Data := -1;
    end;
    LoadSfxFile := Res;
  end;
end;


{ Meant to share the data of an earlier effect with the same file name (several effect numbers use one sample): copies
  its header, keeps this Rate and marks the copy with Name[0] = FFh so FreeSfx skips it. The comparison tests the length
  byte of the stored name against the whole Name string, so it never succeeds in practice. }
function SameSample(Idx: Integer; Rate: Word; Name: string): Boolean;
var
  J: Integer;
  Tmp: string[12];
  Found: Boolean;
begin
  Found := False;
  if Idx > 1 then
    for J := 1 to Idx - 1 do
    begin
      Move(Sfx[J].Name, Tmp, 13);
      if Tmp[0] = Name then { compares the length byte as a Char, as the original code does }
      begin
        Move(Sfx[J], Sfx[Idx], $60);
        Sfx[Idx].PlayRate := Rate;
        Sfx[Idx].Name[0] := #$FF;
        Found := True;
        Break;
      end;
    end;
  SameSample := Found;
end;

{ Starts PC speaker effect N (1..36) when speaker effects are enabled: loads the SpkSfx entry into the Spk* state and
  sounds its first tone. Entries with Dur = 0 are ignored. A running effect is replaced. }
procedure SpeakerSfx(N: Word);
var
  Spare: Word; { unused local, keeps frame layout }
begin
  if (N > $24) or (SpeakerSfxOn = 0) then Exit;
  with SpkSfx[N] do
    if Dur <> 0 then
    begin
      SpkTicks := Dur;
      SpkPhase := Phase;
      SpkShift := Shift;
      SpkBase := Base;
      SpkStep := Step;
    end;
  if SpkTicks > 0 then
  begin
    asm
      mov bx, SpkPhase
      and bx, 3FFh
      add bx, bx
      mov bx, word ptr SinTab[bx]
      mov cx, SpkShift
      sar bx, cl
      add bx, SpkBase
      mov SpkFreq, bx
    end;
    Sound(SpkFreq);
    Inc(SpkPhase, SpkStep);
  end;
end;

{ Once per frame: counts the running PC speaker effect down, silences the speaker when it ends, otherwise sounds the next
  tone of the sweep. }
procedure StepSpeakerSfx;
begin
  if SpkTicks > 0 then
  begin
    Dec(SpkTicks);
    if SpkTicks <= 0 then
      NoSound
    else
    begin
      asm
        mov bx, SpkPhase
        and bx, 3FFh
        add bx, bx
        mov bx, word ptr SinTab[bx]
        mov cx, SpkShift
        sar bx, cl
        add bx, SpkBase
        mov SpkFreq, bx
      end;
      Sound(SpkFreq);
      Inc(SpkPhase, SpkStep);
    end;
  end;
end;

{ Plays effect N (1..32; speaker table up to 36 when SpeakerOnly) with no stereo position: the next voice slot is
  stopped and reused. }
procedure PlaySfx(N: Word);
var
  Spare: Word; { unused local, keeps frame layout }
begin
  if N = 0 then Exit;
  if SpeakerOnly then
    SpeakerSfx(N)
  else if SoundReady and SfxLoaded and (N <= $20) then
  begin
    Inc(NextVoice);
    if NextVoice > 3 then NextVoice := 0;
    StopVoice(Handles[NextVoice]);
    Handles[NextVoice] := PlaySample(Sfx[N]);
  end;
end;

{ PlaySfx with a stereo position. Pan is the effect's horizontal position relative to the left edge of the view in
  the units of ActX - ScrollCol: 29h is the screen centre, and the driver pan (SetVoicePan, -7Fh..7Fh) is (Pan - 29h) * 3
  clamped, so positions below 0 / above 52h are fully left / right. Numbers above 32 are ignored. }
procedure PlaySfxPan(N: Word; Pan: Integer);
var
  Spare: Word; { unused local, keeps frame layout }
begin
  if (N = 0) or (N > $20) then Exit;
  if SpeakerOnly then
    SpeakerSfx(N)
  else if SoundReady and SfxLoaded then
  begin
    Inc(NextVoice);
    if NextVoice > 3 then NextVoice := 0;
    StopVoice(Handles[NextVoice]);
    Handles[NextVoice] := PlaySample(Sfx[N]);
    if Pan < 0 then
      SetVoicePan(Handles[NextVoice], -$7F)
    else if Pan > $52 then
      SetVoicePan(Handles[NextVoice], $7F)
    else
      SetVoicePan(Handles[NextVoice], (Pan - $29) * 3);
  end;
end;

{ Stops the effect voices and frees the 32 samples of the level (the menu samples are separate: FreeMenuSfx). }
procedure FreeSfx;
var
  I: Integer;
begin
  if SoundReady and SfxLoaded then
  begin
    for I := 0 to VoiceCount - 1 do
      if Handles[I] <> $FFFF then StopVoice(Handles[I]);
    for I := 1 to $20 do
    begin
      if Sfx[I].Name[0] <> #$FF then FreeSample(Sfx[I]);
      Sfx[I].Data := -1;
    end;
    FillChar(Handles, SizeOf(Handles), $FF);
  end;
  SfxLoaded := False;
end;

{ Stops the song and frees the loaded PSM. }
procedure FreeSong;
begin
  if SoundReady and SongLoaded then
  begin
    StopSong;
    FreePsm(Song);
    SongLoaded := False;
  end;
end;

{ Loads the PSM song Name (extension .PSM when none is given) unless sound is off or the PC speaker is selected; a
  loaded song is freed first. A load error stops the game with Fatal code 11. SongName is the upper-cased file name. }
procedure LoadSong(Name: string);
var
  S: string[6];
  I: Integer;
begin
  if not SoundReady or SpeakerOnly then Exit;
  if SongLoaded then FreeSong;
  SongLoaded := False;
  if Pos('.', Name) = 0 then Name := Name + '.PSM';
  LoadResult := LoadPsm(Name, Song, 0);
  SongName := Name;
  for I := 1 to Length(SongName) do
    SongName[I] := UpCase(SongName[I]);
  if LoadResult > 0 then
  begin
    Str(LoadResult, S);
    Fatal(11, S + ' in ' + Name);
  end
  else
    SongLoaded := True;
end;

{ Loads the level's 32 effects (SfxName/SfxRate from the level file) as digitized samples (Flags 10h: not delta coded;
  pan 7, volume 40h), after freeing the previous ones; resets the voice rotation. A failed effect is left empty
  (Data = -1, Instrument = FFFFh). }
procedure LoadSfx;
var
  I: Integer;
begin
  if SoundReady and not SpeakerOnly then
  begin
    if SfxLoaded then FreeSfx;
    for I := 1 to $20 do
    begin
      Sfx[I].Pan := 7;
      Sfx[I].Instrument := $FFFF;
      Sfx[I].Data := -1;
      if not SameSample(I, SfxRate[I], SfxName[I]) then
        LoadResult := LoadSfxFile(SfxName[I], Sfx[I], $10, 7, $40, SfxRate[I]);
    end;
    SfxLoaded := True;
    NextVoice := 0;
    FillChar(Handles, SizeOf(Handles), $FF);
  end
  else
    SfxLoaded := False;
end;

{ Starts the loaded song: sets the mixer for the menu song or the game, then StartPsm of the song block 'MAINSONG', the
  normal and fast tempo bytes (SongSpeed[0] = 7Dh = 125, [2] = A0h = 160; SetTempo switches between them for the speed
  boost) and the music volume; also sets the effect volume. Volumes of 0 are passed as 1. }
procedure StartSong;
begin
  if SoundReady and not SpeakerOnly then
  begin
    if SongName = 'MENUSNG.PSM' then
      SetVoicesMenu
    else
      SetVoicesGame;
    SongKey := 'MAINSONG';
    if SongLoaded then
    begin
      StartPsm(Song, SongKey[1]);
      SongSpeed[0] := $7D;
      SongSpeed[2] := $A0;
      if MusicVolume <= 0 then
        SetMusicVolume(1)
      else
        SetMusicVolume(MusicVolume);
    end;
    if SfxVolume <= 0 then
      SetSfxVolume(1)
    else
      SetSfxVolume(SfxVolume);
    NextVoice := 0;
  end;
end;

{ Silences everything: the PC speaker, or the song, the effect voices and the driver (StopAllVoices). }
procedure StopSound;
var
  I: Integer;
begin
  if SpeakerOnly then
    NoSound
  else if SoundReady then
  begin
    if SongLoaded then StopSong;
    if SfxLoaded then
      for I := 0 to VoiceCount - 1 do
        if Handles[I] <> $FFFF then StopVoice(Handles[I]);
    StopAllVoices;
  end;
end;

{ Frees all sound resources and the driver; SoundReady := False. }
procedure ShutdownSound;
begin
  if SoundReady then
  begin
    FreeMenuSfx;
    FreeSong;
    FreeSfx;
    UnloadDriver;
    SoundReady := False;
  end;
end;

{ Loads the two menu feedback samples (JUMPA11 at 13000 Hz, ORB10S at 10000 Hz) from the archive; once per run. }
procedure LoadMenuSfx;
begin
  if SoundReady and not MenuSfxLoaded then
  begin
    LoadSfxFile('JUMPA11', MenuMoveSmp, $10, 7, $40, 13000);
    LoadSfxFile('ORB10S', MenuSelectSmp, $10, 7, $40, 10000);
    MenuSfxLoaded := True;
    NextVoice := 0;
    FillChar(Handles, SizeOf(Handles), $FF);
  end;
end;

{ Stops the voices and frees the two menu samples. }
procedure FreeMenuSfx;
var
  I: Integer;
begin
  if SoundReady and MenuSfxLoaded then
  begin
    for I := 0 to VoiceCount - 1 do
      if Handles[I] <> $FFFF then StopVoice(Handles[I]);
    StopAllVoices;
    FreeSample(MenuSelectSmp);
    FreeSample(MenuMoveSmp);
    MenuSfxLoaded := False;
  end;
end;

{ Plays a menu sound: 1 = cursor movement (JUMPA11), 2 = selection (ORB10S); other values are ignored. Uses the same voice
  slots as the effects. }
procedure PlayMenuSfx(N: Word);
begin
  if (N <> 1) and (N <> 2) then Exit;
  if SoundReady and MenuSfxLoaded then
  begin
    Inc(NextVoice);
    if NextVoice > 3 then NextVoice := 0;
    if Handles[NextVoice] <> $FFFF then StopVoice(Handles[NextVoice]);
    if N = 1 then
      Handles[NextVoice] := PlaySample(MenuMoveSmp)
    else
      Handles[NextVoice] := PlaySample(MenuSelectSmp);
  end;
end;

end.
