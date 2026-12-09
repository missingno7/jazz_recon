unit U2;
{ Menus, options, episode selection and endings (provisional unit name). }

{$A+,B-,F-,G+,I+,Q-,R-,S-,V+,X+}

interface

procedure P2_76C4;

implementation


uses U6_2CB1, U7A, MASI, U4E, U6B;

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
