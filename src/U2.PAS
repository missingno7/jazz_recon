unit U2;
{ Menus, options, episode selection and endings (provisional unit name). }

{$A+,B-,F-,G+,I+,Q-,R-,S-,V+,X+}

interface

procedure P2_76C4;

implementation


uses U6_2CB1, U7A, MASI, U4E, U6B, Crt, U6_3CD7, U7_3530, U7_38A2;

procedure FillBar(Ofs, Width, Color: Word); assembler;
asm
  mov ax,W_39D0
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

procedure StorePage(N: Integer);
begin
  CopyPage(W_39D0, segscr[N + 1]);
end;

procedure LoadPage(N: Integer);
begin
  CopyPage(segscr[N + 1], W_39D0);
end;

procedure ShowScreen;
begin
  P2_0634(W_39D0);
  CopyPage(W_39D0, SegA000);
end;

procedure P2_2F58(S1, S2, S3: String);
var
  Y1, Y2, X1, X2, Unused1, Unused2, W: Integer;
begin
  Y1 := 40;
  StorePage(3);
  W_39D0 := segscr[6];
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
  P2_200F(X1, Y1, X2, Y2);
  B_0702 := False;
  W_39D6 := 8;
  DrawText(X1 + 20, Y1, S1);
  B_0702 := True;
  W_39D6 := 0;
  DrawText(X1 + 20, Y1 + 28, S2);
  if S3 <> '' then
    DrawText(X1 + 20, Y1 + 12 + 28, S3);
  ShowScreen;
  P2_090D;
  LoadPage(3);
  ShowScreen;
end;

function P2_31D3(Code: Byte): string;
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
  P2_31D3 := S;
end;
{$I-}

procedure P2_383A;
var
  Unused: Integer;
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
  Assign(F, SoundDir + 'HISCORES.');
  Reset(F, 1);
  BlockRead(F, HiScores, SizeOf(HiScores));
  Close(F);
  if IOResult <> 0 then
    ResetHiScores;
end;

procedure P2_38D9;
var
  F: file;
  R: Integer;
begin
  Assign(F, SoundDir + 'HISCORES.');
  Rewrite(F, 1);
  BlockWrite(F, HiScores, SizeOf(HiScores));
  Close(F);
  R := IOResult;
  if (R = 103) or (R = 101) or (R = 150) then
    P2_2F58('error', 'WRITE PROTECTED FILE', 'CANT WRITE HISCORES');
end;

{$I+}

procedure P2_398C;
var
  W, I, Ofs: Integer;
  S: string;
begin
  StorePage(1);
  P2_200F(20, 15, 300, 190);
  W_39D8 := 0;
  B_0702 := False;
  W_39D6 := 0;
  DrawText(38, 16, 'high scores');
  FillChar(Mem[W_39D0:$4758], $10E, $F1);
  W_39D6 := 8;
  DrawText(94, 37, 'name');
  DrawText(28, 37, 'episode');
  DrawText(245, 37, 'score');
  W_39D6 := 0;
  Ofs := 36 * 320;
  for I := 36 to 186 do
  begin
    Mem[W_39D0:Ofs + 20 + 72] := $F1;
    Mem[W_39D0:Ofs + 300 - 102] := $F1;
    Inc(Ofs, 320);
  end;
  B_0702 := True;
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

procedure P2_3C3E;
begin
  P2_398C;
  ShowScreen;
  P2_096C(10);
  LoadPage(1);
end;

procedure P2_3D6F;
var
  Unused: Integer;
  Higher, Enter, Esc: Boolean;
  Name: string[7];
  E, Blink, X, Y: Integer;
  Key: Char;

  procedure DrawField(X, Y, Style: Integer; const S: string);
  var
    W, Old: Integer;
  begin
    W := TextWidth(S);
    Old := W_39D0;
    W_39D0 := segscr[6];
    DrawText(X, Y, S);
    W_39D0 := SegA000;
    DrawText(X, Y, S);
    W_39D0 := Old;
    E := X + W;
  end;

  procedure ClearField(X1, Y1, X2, Y2, Color: Integer);
  var
    Old: Integer;
  begin
    Old := W_39D0;
    W_39D0 := segscr[6];
    P2_1C68(X1, Y1, X2, Y2, Color);
    W_39D0 := SegA000;
    P2_1C68(X1, Y1, X2, Y2, Color);
    W_39D0 := Old;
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
    P2_0634(SegA000);
    P2_0634(SegA000);
    WaitRetrace;
  end;

begin
  P2_383A;
  if (I_E1D8 < 0) or (I_E1D8 > 9) then
  begin
    Write(#7);
    Exit;
  end;
  Higher := False;
  if L_E18C > HiScores[I_E1D8].Score then
    Higher := True;
  if not Higher then
    P2_3C3E
  else
  begin
    if Length(PlayerName) > 7 then
      PlayerName[0] := #7;
    HiScores[I_E1D8].Score := L_E18C;
    HiScores[I_E1D8].Name := PlayerName;
    P2_398C;
    W_39D6 := 8;
    X := $5E;
    Y := I_E1D8 * 12 + $3C;
    DrawField(X, Y, 2, PlayerName);
    ShowScreen;
    W_39D0 := SegA000;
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
      HiScores[I_E1D8].Name := PlayerName;
      P2_38D9;
    end;
    PlaySfx(10);
    W_39D6 := 0;
    ClearField(X, Y, $C5, Y + 9, $10);
    DrawField(X, Y, 1, PlayerName);
    P2_096C(30);
    LoadPage(1);
  end;
  B_1D51 := 0;
  B_1D50 := 1;
end;

procedure P2_428D;
var
  Unused1, Unused2, Unused3, Done, MaxX, MaxY: Integer;

  procedure DrawJoyDialog;
  var
    T: Integer;
  begin
    W_39D0 := segscr[6];
    P2_200F(Dlg.X1, Dlg.Y1, Dlg.X2, Dlg.Y2);
    B_0702 := False;
    T := Dlg.Y1;
    W_39D6 := 0;
    DrawText(Dlg.X1 + 18, T, Dlg.Title);
    B_0702 := True;
    T := Dlg.Y1 + 24;
    W_39D6 := 0;
    DrawText(Dlg.X1 + 20, T, Dlg.Line1);
    DrawText(Dlg.X1 + 20, T + 14, Dlg.Line2);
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
    Left := Dlg.X1 + 20;
    Top := Dlg.Y1 + 50;
    CellW := (Dlg.X2 - Dlg.X1 - 40) div 3;
    CellH := (Dlg.Y2 - Dlg.Y1 - 58) div 3;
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
          P2_1BEF(CellW * I + Left, CellH * J + Top, CellW, CellH, $F0, $FD);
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
    P2_2F58('error', 'NO JOYSTICK DETECTED !', 'CHECK IF CABLE IS CONNECTED');
    JoyOn := False;
    Exit;
  end;
  StorePage(2);
  Dlg.X1 := 20;
  Dlg.Y1 := 60;
  Dlg.X2 := 200;
  Dlg.Y2 := 194;
  Dlg.B14 := 0;
  Dlg.B13 := 14;
  Dlg.B10 := 0;
  Dlg.B11 := 0;
  Dlg.B12 := 0;
  Dlg.Title := 'setup joystick';
  Dlg.Line1 := 'CIRCLE JOYSTICK';
  Dlg.Line2 := 'TO CENTER IT';
  Unused3 := 0;
  DrawJoyDialog;
  ShowScreen;
  FillBytes(Keys, 96, 0);
  U7_3530.KeyPressed := False;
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
      Done := $457;
    if U7_3530.KeyPressed then
      Done := $457;
    P2_0634(SegA000);
  until Done = $457;
  if Keys[1] <> 0 then
    JoyOn := False
  else
  begin
    JoyMinX := MaxX div 3;
    JoyMaxX := MaxX * 2 div 3;
    JoyMinY := MaxY div 3;
    JoyMaxY := MaxY * 2 div 3;
    LoadPage(2);
    Done := P2_29A1('do you have a gravis gamepad ?');
    if Done = 1 then
      B_C53A := 1
    else
      B_C53A := 0;
  end;
  FillBytes(Keys, 96, 0);
  U7_3530.KeyPressed := False;
  LoadPage(2);
end;

{$I-}

function P2_4473: Boolean;
var
  F: file;
  Size: Longint;
  Check: Byte;
  Unused: Real;
  Sig: string;

  procedure SetDefaultConfig;
  begin
    P2_4473 := False;
    SetDefaultKeys;
    B_0A4C := $8C;
    B_0A4E := $B4;
    JoyOn := False;
    B_C53A := 0;
    C_148A := 2;
    B_1D54 := 0;
    B_427A := 0;
    B_427B := 0;
  end;

begin
  Sig := 'END.0SC';
  if B_C53C then
  begin
    SetDefaultConfig;
    Exit;
  end;
  Assign(F, SoundDir + 'CONFIG.000');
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
    BlockRead(F, B_C53A, 1);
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
    BlockRead(F, B_1D54, 1);
    BlockRead(F, B_427A, 1);
    BlockRead(F, B_427B, 1);
    BlockRead(F, B_0A4C, 1);
    BlockRead(F, B_0A4E, 1);
    BlockRead(F, W_789A, 2);
    BlockRead(F, C_148A, 2);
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
      P2_4473 := True;
  end
  else
  begin
    SetDefaultConfig;
    Exit;
  end;
end;

procedure P2_481D;
var
  F: file;
  Pos, Unused: Longint;
  R: Integer;
begin
  Assign(F, SoundDir + 'CONFIG.000');
  Rewrite(F, 1);
  BlockWrite(F, JoyOn, 1);
  BlockWrite(F, B_C53A, 1);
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
  BlockWrite(F, B_1D54, 1);
  BlockWrite(F, B_427A, 1);
  BlockWrite(F, B_427B, 1);
  BlockWrite(F, B_0A4C, 1);
  BlockWrite(F, B_0A4E, 1);
  BlockWrite(F, W_789A, 2);
  BlockWrite(F, C_148A, 2);
  BlockWrite(F, Test8086, 1);
  Pos := FilePos(F);
  BlockWrite(F, Pos, 4);
  Close(F);
  R := IOResult;
  if (R = 103) or (R = 101) or (R = 150) then
    P2_2F58('error', 'WRITE PROTECTED FILE', 'CANT WRITE CONFIG')
  else if R <> 0 then
    P2_2F58('error', 'ERROR WHILE SAVING CONFIGURATION', '');
end;
{$I+}

procedure P2_6438;
begin
  B_1D54 := 0;
  P2_1A34;
  B_1684 := 0;
  B_1D50 := 1;
  B_1D51 := 0;
  C_0010 := False;
  P2_1DF5;
  B_1D51 := 1;
  ClearPage(segscr[6]);
  ClearPage(segscr[7]);
  ClearPage(segscr[8]);
end;

procedure P2_64E4;

  procedure P2_64AA;
  begin
    P2_6438;
    P2_2F58('setup', 'PLEASE RUN SETUP TO', 'CONFIGURE YOUR SOUND CARD');
    B_0A54 := False;
    Halt;
  end;

begin
  B_0A54 := True;
  if (LoadSoundCard(TSoundParams(Cfg_693E)) <> 0) or (LoadDriverImage <> 0) then
    P2_64AA;
  if InitDriver(DriverImage^, CardImage^, Cfg_693E) = -1 then
  begin
    FreeSoundImages;
    P2_64AA;
  end;
  if B_0A54 then
  begin
    B_0A50 := 1;
    P_6982 := P9_3393;
    if CardName = 'NOSNDCRD' then
    begin
      B_0A54 := False;
      B_0A52 := False;
      W_789A := 0;
      B_0A4C := 0;
      B_0A4E := 0;
    end
    else if CardName = 'PCSPEAKR' then
    begin
      B_0A54 := True;
      B_0A52 := True;
      W_789A := 1;
      B_0A4C := 0;
      B_0A4E := 0;
    end
    else
    begin
      B_0A52 := False;
      W_789A := 0;
      B_0A54 := True;
      P6_38AC;
    end;
  end;
end;

procedure P2_65B5;
var
  I: Integer;
begin
  if not P2_4473 then
  begin
    P2_6438;
    P2_64E4;
    P2_13D3;
    P2_624F;
    P2_481D;
  end
  else
    P2_64E4;
  C_0010 := True;
end;

end.
