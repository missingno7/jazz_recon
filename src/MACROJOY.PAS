unit MacroJoy;
{ Macro record/playback and joystick polling (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

{ MACRO.n (demo recording), read and written field by field: the Integers BonusMapNo, LevelNo, WorldNo and
  DifficultyLevel (a Byte variable: the high byte lands in the next variable), then 1024 input bytes, one per
  fourth game tick. }
procedure LoadMacro(var N: Integer);
procedure SaveMacro(N: Integer);
{ Reads the analog joystick at port $201: triggers the one-shots and counts loops until both axis bits drop, with
  interrupts off. JoyX and JoyY are the counts (JoyY halved because both bits are summed), JoyCount the loop count; a
  count overflow disables the joystick. JoyDirX/Y become -1, 0 or 1 against the limits JoyMin..JoyMax. }
procedure PollJoystick;
function ButtonsChanged: Boolean;
{ True if the joystick button selected by Mask ($10, $20, $40, $80; active low at port $201) is pressed. }
function ButtonDown(Mask: Byte): Boolean;
function InitJoystick: Boolean;

var
  JoyOn: Boolean;
  JoyX, JoyY: Integer;
  JoyDirX, JoyDirY: Integer;
  JoyCount: Integer;
  JoyMinX, JoyMaxX, JoyMinY, JoyMaxY: Integer;
  Button1, Button2, Button3, Button4: Boolean;
  MacroBuf: array[0..1023] of Byte;
  MacroNo: Integer;
  MacroMark: Integer;
  MacroState: Word;

implementation

uses Crt, Globals;

{ Loads MACRO.<N> (demo recording): the words BonusMapNo, LevelNo, WorldNo and difficulty, then 1024 input bytes.
  On an I/O error N becomes -1; otherwise playback starts at byte 0 (MacroState). }
procedure LoadMacro(var N: Integer);
var
  F: file;
  S: string[3];
begin
  Str(N:0, S);
  Assign(F, 'MACRO.' + S[1]);
  Reset(F, 1);
  BlockRead(F, BonusMapNo, 2);
  BlockRead(F, LevelNo, 2);
  BlockRead(F, WorldNo, 2);
  BlockRead(F, DifficultyLevel, 2);
  BlockRead(F, MacroBuf, 1024);
  Close(F);
  if IOResult <> 0 then
    N := -1
  else
  begin
    MacroState := 0;
    MacroNo := N;
  end;
end;

{ Writes MACRO.<N> in the layout of LoadMacro, with a tone while writing. }
procedure SaveMacro(N: Integer);
var
  F: file;
  S: string[3];
begin
  Sound(1000);
  Str(N:0, S);
  Assign(F, 'MACRO.' + S[1]);
  Rewrite(F, 1);
  WriteBlock(F, BonusMapNo, 2);
  WriteBlock(F, LevelNo, 2);
  WriteBlock(F, WorldNo, 2);
  WriteBlock(F, DifficultyLevel, 2);
  WriteBlock(F, MacroBuf, 1024);
  Close(F);
  NoSound;
end;

procedure PollJoystick; assembler;
asm
  push bp
  mov JoyDirX, 0
  mov JoyDirY, 0
  cmp JoyOn, 1
  jne @done
  xor bx, bx
  xor bp, bp
  xor cx, cx
  cli
  mov dx, 201h
  mov al, 0FFh
  out dx, al
  in al, dx
  and al, 3
  cmp al, 0
  je @sample
@loop:
  in al, dx
  and ax, 1
  add bx, ax
  in al, dx
  and ax, 2
  add bp, ax
  inc cx
  js @timeout
  in al, dx
  and al, 3
  cmp al, 0
  jne @loop
  jmp @sample
@timeout:
  mov JoyOn, 0
@sample:
  sti
  shr bp, 1
  mov JoyY, bp
  mov JoyX, bx
  mov JoyCount, cx
  mov JoyDirX, 0
  mov JoyDirY, 0
  cmp bx, JoyMinX
  jge @hix
  mov JoyDirX, 0FFFFh
  jmp @ydir
@hix:
  cmp bx, JoyMaxX
  jle @ydir
  mov JoyDirX, 1
@ydir:
  cmp bp, JoyMinY
  jge @hiy
  mov JoyDirY, 0FFFFh
  jmp @done
@hiy:
  cmp bp, JoyMaxY
  jle @done
  mov JoyDirY, 1
@done:
  pop bp
end;

function ButtonDown(Mask: Byte): Boolean; assembler;
asm
  mov dx, 201h
  cli
  in al, dx
  sti
  and al, Mask
  shr al, 4
  cmp al, 0
  je @z
  mov al, 1
@z:
  xor al, 1
end;

{ Updates Button1..Button4 from the port; True when any button went from released to pressed. }
function ButtonsChanged: Boolean;
var
  Changed: Boolean;
begin
  Changed := False;
  if JoyOn = True then
  begin
    if ButtonDown($10) then
    begin
      if not Button1 then
      begin
        Button1 := True;
        Changed := True;
      end;
      Button1 := True;
    end
    else
      Button1 := False;
    if ButtonDown($20) then
    begin
      if not Button2 then
      begin
        Button2 := True;
        Changed := True;
      end;
      Button2 := True;
    end
    else
      Button2 := False;
    if ButtonDown($40) then
    begin
      if not Button3 then
      begin
        Button3 := True;
        Changed := True;
      end;
      Button3 := True;
    end
    else
      Button3 := False;
    if ButtonDown($80) then
    begin
      if not Button4 then
      begin
        Button4 := True;
        Changed := True;
      end;
      Button4 := True;
    end
    else
      Button4 := False;
  end;
  ButtonsChanged := Changed;
end;

{ Detects a joystick (both axes must read above 0); sets and returns JoyOn. }
function InitJoystick: Boolean;
begin
  JoyOn := True;
  PollJoystick;
  if (JoyX > 0) and (JoyY > 0) then
    JoyOn := True
  else
    JoyOn := False;
  InitJoystick := JoyOn;
end;

begin
  Button1 := False;
  Button2 := False;
  Button3 := False;
  Button4 := False;
  MacroNo := 0;
  MacroMark := -1;
end.
