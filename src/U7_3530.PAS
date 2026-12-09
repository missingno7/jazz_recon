unit U7_3530;
{ Keyboard: INT 9 handlers keeping a table of key states (by scan code), the key assignment table, volume keys
  and the wait-for-key routine (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  KeyPressed: Boolean = False;
  B_0797: Boolean = False; { unreferenced DS:0797 }
  ChainOld: Boolean = False;

var
  LastKey: Byte;
  KeyCfg: array[0..7] of Byte;
  Keys: array[0..95] of Byte;
  OldInt9: Pointer;

procedure WaitKey;
procedure KeyInt; interrupt;
procedure MacroKeyInt; interrupt;
procedure HookMacroKey;
procedure HookKeys;
procedure InstallKeys;
procedure RemoveKeys;
procedure VolumeKeys;
procedure SetDefaultKeys;

implementation

uses Dos, U7_38A2, U1C, U6B, U6_3CD7, MASI;

{ Waits for a key press or joystick button with a clean key table; the game clock is restored afterwards. }
procedure WaitKey;
begin
  FillChar(Keys, SizeOf(Keys), 0);
  SavedSubSecond := SubSecond;
  SavedTimeLeft := TimeLeft;
  KeyPressed := False;
  repeat until KeyPressed or ButtonsChanged;
  FillChar(Keys, SizeOf(Keys), 0);
  SubSecond := SavedSubSecond;
  TimeLeft := SavedTimeLeft;
end;

{ INT 9 handler. Keeps Keys[scan code] = 1 while the key is down, sets KeyPressed and LastKey on a press and ignores the
  $E0 prefix. With ChainOld set (text entry) the BIOS handler is called so that ReadKey works, otherwise the interrupt is
  acknowledged here. }
procedure KeyInt;
begin
  asm
    cli
    xor ax, ax
    in al, 60h
    cmp al, 0E0h
    jne @1
    jmp @chain
  @1:
    test al, 80h
    jne @up
    mov bx, ax
    mov LastKey, bl
    mov byte ptr Keys[bx], 1
    mov KeyPressed, 1
    jmp @chain
  @up:
    and al, 7Fh
    mov bx, ax
    mov byte ptr Keys[bx], 0
  @chain:
    cmp ChainOld, 1
    jne @eoi
    pushf
    call dword ptr OldInt9
    jmp @done
  @eoi:
    sti
    mov al, 20h
    out 20h, al
  @done:
  end;
end;

{ INT 9 handler during a demo: a key press ends the demo (MacroNo := 0) once LevelEndTimer is 0; keys are not stored. }
procedure MacroKeyInt;
begin
  asm
    mov ax, MacroNo
    or ax, ax
    je @1
    mov al, LevelEndTimer
    and al, al
    jne @1
    mov MacroNo, 0
  @1:
    mov LevelEndTimer, 46h
    in al, 60h
    mov al, 20h
    out 20h, al
  end;
end;

{ Installs MacroKeyInt. }
procedure HookMacroKey;
begin
  SetIntVec(9, @MacroKeyInt);
end;

{ Installs KeyInt (without saving the old handler) and clears the key table. }
procedure HookKeys;
begin
  SetIntVec(9, @KeyInt);
  FillChar(Keys, SizeOf(Keys), 0);
end;

{ First installation of KeyInt; remembers the old handler in OldInt9. }
procedure InstallKeys;
begin
  if not KeysInstalled then
  begin
    GetIntVec(9, OldInt9);
    SetIntVec(9, @KeyInt);
    KeysInstalled := True;
    FillChar(Keys, SizeOf(Keys), 0);
  end;
end;

{ Restores the old INT 9 handler. }
procedure RemoveKeys;
begin
  if KeysInstalled then
  begin
    SetIntVec(9, OldInt9);
    KeysInstalled := False;
  end;
end;

{ Volume hotkeys: - and = (scan codes $0C, $0D) lower and raise the music volume, [ and ] ($1A, $1B) the effects volume, in
  steps of 4 up to $F0; M ($32) toggles the music. Music volume 0 stops the song; a value of 0 or 1 goes to the driver as 1. }
procedure VolumeKeys;
begin
  if SoundReady and not SpeakerOnly then
  begin
    if Keys[$0C] <> 0 then
    begin
      if MusicVolume > 3 then
      begin
        Dec(MusicVolume, 4);
        SavedMusicVolume := MusicVolume;
        if MusicVolume <= 1 then SetMusicVolume(1) else SetMusicVolume(SavedMusicVolume);
      end
      else
      begin
        MusicVolume := 0;
        if Info^.Unknown00[0] = 0 then StopSound;
      end;
    end
    else if (Keys[$0D] <> 0) and (MusicVolume < $F0) then
    begin
      if Info^.Unknown00[0] <> 0 then StartSong;
      Inc(MusicVolume, 4);
      SavedMusicVolume := MusicVolume;
      if MusicVolume <= 1 then SetMusicVolume(1) else SetMusicVolume(SavedMusicVolume);
    end
    else if (Keys[$1A] <> 0) and (SfxVolume > 3) then
    begin
      Dec(SfxVolume, 4);
      SavedSfxVolume := SfxVolume;
      if SfxVolume <= 0 then SetSfxVolume(1) else SetSfxVolume(SavedSfxVolume);
    end
    else if (Keys[$1B] <> 0) and (SfxVolume < $F0) then
    begin
      Inc(SfxVolume, 4);
      SavedSfxVolume := SfxVolume;
      if SfxVolume <= 0 then SetSfxVolume(1) else SetSfxVolume(SavedSfxVolume);
    end;
  end;
  if SoundReady and SongLoaded and (Keys[$32] <> 0) then
  begin
    if Info^.Unknown00[0] = 0 then StopSound else StartSong;
    Keys[$32] := 0;
  end;
end;

{ Default key assignment as scan codes, KeyCfg order up, down, left, right, fire, special, jump, [7]: $48 $50 $4B $4D
  Space $39, Ctrl $1D, Alt $38, right Shift $36. }
procedure SetDefaultKeys;
begin
  KeyCfg[0] := $48;
  KeyCfg[1] := $50;
  KeyCfg[2] := $4B;
  KeyCfg[3] := $4D;
  KeyCfg[4] := $39;
  KeyCfg[5] := $1D;
  KeyCfg[6] := $38;
  KeyCfg[7] := $36;
end;

begin
  KeysInstalled := False;
  SetDefaultKeys;
end.
