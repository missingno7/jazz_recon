unit U6B;
{ Sound and music: PC speaker effects, digitized effects from SAMPLES\ or the SOUNDS.00x archive, PSM songs
  (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

uses MASI;

type
  TSpkSfx = record
    Base: Word;
    Step: Word;
    Shift: Byte;
    Phase: Word;
    Dur: Byte;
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
{ MusicVolume and SfxVolume are the arguments of DrvFn26 and DrvFn27 (0 is replaced by 1) }
const
  MusicVolume: Byte = $A0;
const
  SfxVolume: Byte = $F0;
const
  DriverLoaded: Boolean = False;
const
  SpeakerOnly: Boolean = False;
const
  SoundReady: Boolean = False;
const
  SongLoaded: Boolean = False;
const
  SfxLoaded: Boolean = False;
const
  VoicesLoaded: Boolean = False;

var
  Song: TMasiSong;
  Cfg: TMasiConfig;
  Info: PMasiInfo;
  CurSong: string[8];
  VoiceA: TMasiSample;
  Sfx: array[0..32] of TMasiSample;
  Handles: array[0..32] of Word;
  LoadResult: Integer;
  NameBuf: string;
  VoiceCount: Integer;
  NextVoice: Word;
  MenuSongOn: Boolean;
  SongName: string;
  SpeakerSfxOn: Word;
  SpkBase: Word;
  SpkStep: Word;
  SpkPhase: Word;
  SpkShift: Word;
  SpkTicks: Integer;
  SpkFreq: Word;

procedure UnloadDriver;
procedure SetVoicesGame;
procedure SetVoicesMenu;
function LoadSfxFile(Name: string; var Smp: TMasiSample; Flags, Mode, Volume: Byte; Rate: Word): Integer;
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
procedure LoadVoices;
procedure FreeVoices;
procedure PlayVoice(N: Word);

implementation

uses Crt, U4E, U6_3CD7;

procedure UnloadDriver;
begin
  if DriverLoaded then
  begin
    DrvFn28;
    DoneDriver;
    FreeSoundImages;
    DriverLoaded := False;
  end;
end;

procedure SetVoicesGame;
begin
  if GetDriverMode = 2 then
  begin
    VoiceCount := 8;
    DrvFn05($10, $C0);
  end
  else
  begin
    VoiceCount := 4;
    DrvFn05(8, $C0);
  end;
end;

procedure SetVoicesMenu;
begin
  if GetDriverMode = 2 then
  begin
    VoiceCount := 8;
    DrvFn05($10, $C0);
  end
  else
  begin
    VoiceCount := 4;
    DrvFn05($C, $C0);
  end;
end;

function LoadSfxFile(Name: string; var Smp: TMasiSample; Flags, Mode, Volume: Byte; Rate: Word): Integer;
var
  Spare: Longint; { unused local, keeps frame layout }
  Res: Integer;
  S: string[12];
  FName: string[12];
  F: File;
  DirSize, EndPos: Longint;
  Size, Ofs, DirStart: Longint;
  DirLen: Word;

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
    Smp.Reserved[2] := $FF;
    Smp.Flags := Flags;
    Smp.Length := Size;
    Smp.LoopStart := 0;
    Smp.LoopEnd := Smp.Length;
    Res := LoadSample(F, Smp);
    Smp.Mode := Mode;
    Smp.Volume := Volume;
    Longint(Smp.Unknown45) := Rate;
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


{ Reuses the data of an earlier sample with the same name (never matches in practice, see the Tmp[0] test). }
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
        Longint(Sfx[Idx].Unknown45) := Rate;
        Sfx[Idx].Name[0] := #$FF;
        Found := True;
        Break;
      end;
    end;
  SameSample := Found;
end;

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
    DrvFn15(Handles[NextVoice]);
    Handles[NextVoice] := DrvFn12(Sfx[N]);
  end;
end;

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
    DrvFn15(Handles[NextVoice]);
    Handles[NextVoice] := DrvFn12(Sfx[N]);
    if Pan < 0 then
      DrvFn17(Handles[NextVoice], -$7F)
    else if Pan > $52 then
      DrvFn17(Handles[NextVoice], $7F)
    else
      DrvFn17(Handles[NextVoice], (Pan - $29) * 3);
  end;
end;

{ Digitized effects 1..32; Sfx[0] and VoiceA hold the two extra voice samples (LoadVoices). }
procedure FreeSfx;
var
  I: Integer;
begin
  if SoundReady and SfxLoaded then
  begin
    for I := 0 to VoiceCount - 1 do
      if Handles[I] <> $FFFF then DrvFn15(Handles[I]);
    for I := 1 to $20 do
    begin
      if Sfx[I].Name[0] <> #$FF then FreeSample(Sfx[I]);
      Sfx[I].Data := -1;
    end;
    FillChar(Handles, SizeOf(Handles), $FF);
  end;
  SfxLoaded := False;
end;

procedure FreeSong;
begin
  if SoundReady and SongLoaded then
  begin
    DrvFn08;
    FreePsm(Song);
    SongLoaded := False;
  end;
end;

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

procedure LoadSfx;
var
  I: Integer;
begin
  if SoundReady and not SpeakerOnly then
  begin
    if SfxLoaded then FreeSfx;
    for I := 1 to $20 do
    begin
      Sfx[I].Mode := 7;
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

procedure StartSong;
begin
  if SoundReady and not SpeakerOnly then
  begin
    if SongName = 'MENUSNG.PSM' then
      SetVoicesMenu
    else
      SetVoicesGame;
    CurSong := 'MAINSONG';
    if SongLoaded then
    begin
      StartPsm(Song, CurSong[1]);
      SongSpeed[0] := $7D;
      SongSpeed[2] := $A0;
      if MusicVolume <= 0 then
        DrvFn26(1)
      else
        DrvFn26(MusicVolume);
    end;
    if SfxVolume <= 0 then
      DrvFn27(1)
    else
      DrvFn27(SfxVolume);
    NextVoice := 0;
  end;
end;

procedure StopSound;
var
  I: Integer;
begin
  if SpeakerOnly then
    NoSound
  else if SoundReady then
  begin
    if SongLoaded then DrvFn08;
    if SfxLoaded then
      for I := 0 to VoiceCount - 1 do
        if Handles[I] <> $FFFF then DrvFn15(Handles[I]);
    DrvFn28;
  end;
end;

procedure ShutdownSound;
begin
  if SoundReady then
  begin
    FreeVoices;
    FreeSong;
    FreeSfx;
    UnloadDriver;
    SoundReady := False;
  end;
end;

procedure LoadVoices;
begin
  if SoundReady and not VoicesLoaded then
  begin
    LoadSfxFile('JUMPA11', VoiceA, $10, 7, $40, 13000);
    LoadSfxFile('ORB10S', Sfx[0], $10, 7, $40, 10000);
    VoicesLoaded := True;
    NextVoice := 0;
    FillChar(Handles, SizeOf(Handles), $FF);
  end;
end;

procedure FreeVoices;
var
  I: Integer;
begin
  if SoundReady and VoicesLoaded then
  begin
    for I := 0 to VoiceCount - 1 do
      if Handles[I] <> $FFFF then DrvFn15(Handles[I]);
    DrvFn28;
    FreeSample(Sfx[0]);
    FreeSample(VoiceA);
    VoicesLoaded := False;
  end;
end;

procedure PlayVoice(N: Word);
begin
  if (N <> 1) and (N <> 2) then Exit;
  if SoundReady and VoicesLoaded then
  begin
    Inc(NextVoice);
    if NextVoice > 3 then NextVoice := 0;
    if Handles[NextVoice] <> $FFFF then DrvFn15(Handles[NextVoice]);
    if N = 1 then
      Handles[NextVoice] := DrvFn12(VoiceA)
    else
      Handles[NextVoice] := DrvFn12(Sfx[0]);
  end;
end;

end.
