unit DrvLoad;
{ Sound driver loader (provisional unit name): reads SOUNDCRD.INF, loads the card driver module it names and the
  common MDRV000D.MUS module into DOS memory for MASI.InitDriver.

  SOUNDCRD.INF (written by SETUP.EXE, 38 bytes): a 24-byte signature identical to the first 24 bytes of the card
  driver file - FEh 'PMOD16' FEh (16-bit protected mode driver), 'MASI', the 8-character card name ('SBSERIES',
  'ULTRASND', 'PASERIES', 'PCSPEAKR'; NOSNDCRD means none), four flag bytes - then the card driver file name as a
  Pascal string (MDRV002D..MDRV005D.MUS). The card file's header holds the offset of its parameter block (Longint at
  +30h): a flag byte (0 = SETUP never ran) and the 44h bytes of configuration SETUP stored there, which become the
  TMasiConfig. MDRV000D.MUS is the common module of the player (MLPR, the song processor); it is the same for every
  card. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  TSoundParams = array[0..67] of Byte;   { the 44h-byte parameter block, laid over a TMasiConfig }

const
  ConfigDir: string[80] = '.\';  { directory of the driver files and also of CONFIG.000, saves and high scores
                                 (command line PATH=); the name is misleading }

var
  CardName: string[8];     { card name from SOUNDCRD.INF }
  CardImage: Pointer;      { the loaded card driver module }
  CardBlock: Pointer;      { its DOS memory block }
  DriverImage: Pointer;    { the loaded MDRV000D module (MLPR) }
  DriverBlock: Pointer;

function LoadSoundCard(var Params: TSoundParams): Integer;
function LoadDriverImage: Integer;
procedure FreeSoundImages;

implementation

uses MASI;

type
  { Start of a card driver file. }
  PCardHeader = ^TCardHeader;
  TCardHeader = record
    Pad: array[0..47] of Byte;
    ParamOfs: Longint;     { +30h: offset of the parameter block (flag byte, then the configuration) }
  end;

{ Reads SOUNDCRD.INF and loads the card driver it names; copies the configured parameter block into Params.
  Returns 0, or -1 SOUNDCRD.INF missing, -2 driver file missing, -3 its signature differs from SOUNDCRD.INF,
  -4 the parameter flag byte is zero (SETUP never configured the card). Sets CardName. }
function LoadSoundCard(var Params: TSoundParams): Integer;
var
  Ok: Boolean;
  Sig: array[0..23] of Byte;   { signature; bytes 12..19 are the card name }
  Name: string[81];            { driver file name }
  I: Integer;
  Spare: Longint;
  P: Pointer;
  F: file;
  Hdr: PCardHeader;
begin
  Assign(F, ConfigDir + 'SOUNDCRD.INF');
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
  CardImage := LoadDosFile(ConfigDir + Name, CardBlock, 0, 0);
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

{ Loads MDRV000D.MUS into DOS memory; 0, or -1 when the file is missing. }
function LoadDriverImage: Integer;
begin
  DriverImage := LoadDosFile(ConfigDir + 'MDRV000D.MUS', DriverBlock, 0, 0);
  if DriverImage = nil then
    LoadDriverImage := -1
  else
    LoadDriverImage := 0;
end;

{ Releases both driver images. }
procedure FreeSoundImages;
begin
  FreeDosMem(DriverBlock);
  FreeDosMem(CardBlock);
end;

end.
