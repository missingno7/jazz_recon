unit U4E;
{ Sound driver loader: SOUNDCRD.INF and the MDRV000D.MUS driver image (provisional name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  TSoundParams = array[0..67] of Byte;

const
  SoundDir: string[81] = '.';

var
  CardName: string[8];
  CardImage: Pointer;
  CardBlock: Pointer;
  DriverImage: Pointer;
  DriverBlock: Pointer;

function LoadSoundCard(var Params: TSoundParams): Integer;
function LoadDriverImage: Integer;
procedure FreeSoundImages;

implementation

uses MASI;

type
  PCardHeader = ^TCardHeader;
  TCardHeader = record
    Pad: array[0..47] of Byte;
    ParamOfs: Longint;
  end;

function LoadSoundCard(var Params: TSoundParams): Integer;
var
  Ok: Boolean;
  Sig: array[0..23] of Byte;
  Name: string[81];
  I: Integer;
  Spare: Longint;
  P: Pointer;
  F: file;
  Hdr: PCardHeader;
begin
  Assign(F, SoundDir + 'SOUNDCRD.INF');
  {$I-}
  Reset(F, 1);
  {$I+}
  if IOResult <> 0 then
  begin
    LoadSoundCard := -1;
    Exit;
  end;
  BlockRead(F, Sig, 24);
  CardName[0] := #8;
  Move(Sig[12], CardName[1], 8);
  BlockRead(F, Name[0], 1);
  BlockRead(F, Name[1], Ord(Name[0]));
  Close(F);
  CardImage := LoadDosFile(SoundDir + Name, CardBlock, 0, 0);
  if CardImage = nil then
  begin
    LoadSoundCard := -2;
    Exit;
  end;
  P := CardImage;
  Hdr := CardImage;
  Ok := True;
  for I := 0 to 23 do
  begin
    P := Ptr(Seg(CardImage^), Ofs(CardImage^) + I);
    if Byte(P^) <> Sig[I] then
      Ok := False;
  end;
  if not Ok then
  begin
    LoadSoundCard := -3;
    Exit;
  end;
  P := Ptr(Seg(CardImage^), Ofs(CardImage^) + Hdr^.ParamOfs);
  if Byte(P^) = 0 then
  begin
    LoadSoundCard := -4;
    Exit;
  end;
  P := Ptr(Seg(P^), Ofs(P^) + 1);
  Move(P^, Params, 68);
  LoadSoundCard := 0;
end;

function LoadDriverImage: Integer;
begin
  DriverImage := LoadDosFile(SoundDir + 'MDRV000D.MUS', DriverBlock, 0, 0);
  if DriverImage = nil then
    LoadDriverImage := -1
  else
    LoadDriverImage := 0;
end;

procedure FreeSoundImages;
begin
  FreeDosMem(DriverBlock);
  FreeDosMem(CardBlock);
end;

end.
