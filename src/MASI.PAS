unit MASI;

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  TChunkId = array[1..4] of Char;

  PMasiSong = ^TMasiSong;
  TMasiSong = record
    Defaults: array[0..7] of Byte;
    SampleCount: Longint;
    PatternCount: Longint;
    SongCount: Longint;
    Title: Pointer;
    Songs: Pointer;
    Patterns: Pointer;
    Samples: Pointer;
    Work: Pointer;
    Comment: Pointer;
  end;

  PMasiSongData = ^TMasiSongData;
  TMasiSongData = record
    Kind: array[0..7] of Char;
    Date: array[0..5] of Char;
    Options: Word;
    Channels: Byte;
    Unused: Byte;
    Title: Pointer;
    Opl: Pointer;
    Patterns: Pointer;
    Samples: Pointer;
  end;

  PMasiSample = ^TMasiSample;
  TMasiSample = record
    Flags: Byte;
    FileName: array[0..7] of Char;
    InsName: TChunkId;
    Name: array[0..31] of Char;
    Data: Longint;
    Reserved: array[0..2] of Byte;
    Instrument: Word;
    Length: Longint;
    LoopStart: Longint;
    LoopEnd: Longint;
    Unknown42: Byte;
    Mode: Byte;
    Volume: Byte;
    Unknown45: array[0..3] of Byte;
    Rate: Longint;
    Padding: array[0..18] of Byte;
  end;

  PMasiConfig = ^TMasiConfig;
  TMasiConfig = record
    Size: Longint;
    Unknown04: array[$04..$33] of Byte;
    DosBlock: Pointer;
    Unknown38: Longint;
    DosSize: Longint;
    Unknown40: Longint;
  end;

  PMasiInfo = ^TMasiInfo;
  TMasiInfo = record
    Unknown00: array[$00..$4F] of Byte;
    DosBuf1: Pointer;
    DosBuf2: Pointer;
  end;

function AllocMem(Size: Longint): Pointer;
procedure DisposeMem(var P: Pointer);
function AddPtr(P: Pointer; Delta: Longint): Pointer;
function LoadDosFile(Name: String; var Block: Pointer; Pos, Size: Longint): Pointer;
function InitDriver(var DrvCode; var DrvData; var Cfg: TMasiConfig): Integer;
procedure DoneDriver;
procedure FreeDosMem(P: Pointer);
function LoadSample(var F: File; var Smp: TMasiSample): Integer;
function LoadPsm(Name: String; var Song: TMasiSong; Offset: Longint): Integer;
procedure FreePsm(var Song: TMasiSong);
procedure FreeSample(var Smp: TMasiSample);

procedure SetCodeAlias(Sel: Longint);
procedure DeltaDecode(var Data; Len: Longint; SelInc: Word);
function DriverSetup(var Cfg; DataAlias, DataSeg, CodeAlias, CodeSeg: Word): Integer;
procedure DrvFn01;
function GetDriverMode: Word;
function GetDriverInfo: PMasiInfo;
procedure DrvFn18(var Smp; P: Pointer);
procedure DrvFn21;
function DrvFn23(Len: Longint): Longint;
procedure DrvFn24(Handle, Len: Longint);
function StartPsm(var Rec, Key): Integer;
procedure DrvFn08;
function DrvFn12(var Smp): Word;
procedure DrvFn15(A: Word);
procedure DrvFn17(A: Word; B: Integer);
procedure DrvFn04;
procedure DrvFn05(A, B: Word);
procedure DrvFn06(A: Word);
procedure DrvFn26(A: Word);
procedure DrvFn27(A: Word);
procedure DrvFn28;

const
  LoadFlags: array[0..8] of Boolean = (True, True, True, True, True, True, True, True, True);
  PsmIds: array[0..13] of TChunkId = ('PSM ', 'FILE', 'CMNT', 'DSMP', 'PBOD', 'SDFT', 'SONG',
    'TITL', 'DATE', 'DSAM', 'OPLH', 'NCHN', 'PATT', 'TITL');

var
  MasiMode: Word;
  DosBlock: Pointer;
  DrvDataAlias: Word;
  DrvDataSeg: Word;
  DrvCodeAlias: Word;
  DrvCodeSeg: Word;
  CodeSel: Word;
  CodeAlias: Word;

implementation

uses WinAPI;

type
  TLongRec = record
    Lo, Hi: Word;
  end;
  TPtrRec = record
    Ofs, Seg: Word;
  end;

  TPsmHeader = record
    Id: TChunkId;
    Size: Longint;
    Kind: TChunkId;
  end;

  TPsmChunk = record
    Id: TChunkId;
    Size: Longint;
  end;

procedure SetCodeAlias; external;
procedure DeltaDecode; external;
function DriverSetup; external;
procedure DrvFn01; external;
function GetDriverMode; external;
function GetDriverInfo; external;
procedure DrvFn18; external;
procedure DrvFn21; external;
function DrvFn23; external;
procedure DrvFn24; external;
function StartPsm; external;
procedure DrvFn08; external;
function DrvFn12; external;
procedure DrvFn15; external;
procedure DrvFn17; external;
procedure DrvFn04; external;
procedure DrvFn05; external;
procedure DrvFn06; external;
procedure DrvFn26; external;
procedure DrvFn27; external;
procedure DrvFn28; external;
{$L MASIASM.OBJ}

function AllocMem(Size: Longint): Pointer;
var
  P: Pointer;
begin
  P := GlobalAllocPtr(gmem_Moveable, Size);
  AllocMem := P;
end;

procedure DisposeMem(var P: Pointer);
var
  Q: Pointer;
begin
  asm
        PUSH    ES
        LES     DI,P
        MOV     AX,ES:[DI]
        MOV     WORD PTR Q,AX
        MOV     AX,ES:[DI+2]
        MOV     WORD PTR Q+2,AX
        POP     ES
  end;
  if Q <> nil then GlobalFreePtr(Q);
end;

function AddPtr(P: Pointer; Delta: Longint): Pointer;
begin
  AddPtr := Ptr(TLongRec(Delta).Hi * SelectorInc + TPtrRec(P).Seg, TPtrRec(P).Ofs + TLongRec(Delta).Lo);
end;

function OpenFile(var F: File; Name: String): Integer;
begin
  Assign(F, Name);
  Reset(F, 1);
  OpenFile := IOResult;
end;

procedure CloseF(var F: File);
begin
  Close(F);
end;

function FSize(var F: File): Longint;
begin
  FSize := FileSize(F);
end;

procedure SeekF(var F: File; Pos: Longint);
begin
  Seek(F, Pos);
end;

procedure ReadF(var F: File; var Buf; Count: Word);
begin
  BlockRead(F, Buf, Count);
end;

function LoadBlock(var F: File; Size: Longint): Pointer;
var
  P: Pointer;
  Pos: Longint;
  Count: Longint;
begin
  P := AllocMem(Size);
  if P <> nil then
  begin
    Pos := 0;
    while Pos < Size do
    begin
      Count := Size - Pos;
      if Count > $8000 then Count := $8000;
      ReadF(F, AddPtr(P, Pos)^, Count);
      Inc(Pos, Count);
    end;
  end;
  LoadBlock := P;
end;

function LoadDosFile(Name: String; var Block: Pointer; Pos, Size: Longint): Pointer;
var
  F: File;
  P: Pointer;
  L: Longint;
begin
  if OpenFile(F, Name) <> 0 then
  begin
    LoadDosFile := nil;
    Exit;
  end;
  if Size = 0 then Size := FSize(F);
  L := GlobalDosAlloc(Size);
  Block := Ptr(L and $FFFF, 0);
  P := Block;
  SeekF(F, Pos);
  ReadF(F, P^, Size);
  CloseF(F);
  Block := P;
  LoadDosFile := P;
end;

function InitDriver(var DrvCode; var DrvData; var Cfg: TMasiConfig): Integer;
var
  L: Longint;
  Size: Longint;
  Spare: Word;
  Info: PMasiInfo;
begin
  CodeSel := Seg(DriverSetup);
  CodeAlias := AllocSelector(CodeSel);
  CodeAlias := PrestoChangoSelector(CodeSel, CodeAlias);
  SetCodeAlias(CodeAlias);
  DrvCodeSeg := Seg(DrvCode);
  DrvCodeAlias := AllocDStoCSAlias(Seg(DrvCode));
  DrvDataSeg := Seg(DrvData);
  DrvDataAlias := AllocDStoCSAlias(Seg(DrvData));
  Size := Cfg.DosSize;
  if Size <> 0 then
  begin
    L := GlobalDosAlloc(Size);
    if L = 0 then
    begin
      InitDriver := -2;
      Exit;
    end;
  end
  else
    L := 0;
  L := ((L and $FFFF) shl 16) + (L shr 16);
  DosBlock := Pointer(L);
  Cfg.DosBlock := DosBlock;
  Cfg.Size := $44;
  InitDriver := DriverSetup(Cfg, DrvDataAlias, DrvDataSeg, DrvCodeAlias, DrvCodeSeg);
  MasiMode := GetDriverMode;
  Info := GetDriverInfo;
  Info^.DosBuf1 := Pointer(GlobalDosAlloc($400) shl 16);
  if Info^.DosBuf1 = nil then
  begin
    InitDriver := -2;
    Exit;
  end;
  Info^.DosBuf2 := Pointer(GlobalDosAlloc($1000) shl 16);
  if Info^.DosBuf2 = nil then
  begin
    InitDriver := -2;
    Exit;
  end;
  DrvFn21;
end;

procedure DoneDriver;
var
  Info: PMasiInfo;
begin
  DrvFn01;
  GlobalDosFree(Seg(DosBlock^));
  Info := GetDriverInfo;
  GlobalDosFree(Seg(GetDriverInfo^.DosBuf1^));
  GlobalDosFree(Seg(GetDriverInfo^.DosBuf2^));
  FreeSelector(CodeAlias);
  FreeSelector(DrvCodeAlias);
  FreeSelector(DrvDataAlias);
end;

procedure FreeDosMem(P: Pointer);
begin
  GlobalDosFree(Seg(P^));
end;

function LoadSample(var F: File; var Smp: TMasiSample): Integer;
var
  P: Pointer;
begin
  if Smp.Length <> 0 then
  begin
    P := LoadBlock(F, Smp.Length);
    if P = nil then
    begin
      LoadSample := 1;
      Exit;
    end;
    if MasiMode = 2 then
    begin
      Smp.Data := DrvFn23(Smp.Length);
      if Smp.Data = -1 then
      begin
        LoadSample := 2;
        Exit;
      end;
    end
    else
      Smp.Data := Longint(P);
    if Smp.Flags and $10 = 0 then
      DeltaDecode(P^, Smp.Length, SelectorInc);
    if MasiMode <> 0 then
      DrvFn18(Smp, P);
    if MasiMode = 2 then
      DisposeMem(P);
  end
  else
    Smp.Data := -1;
  LoadSample := 0;
end;

procedure PutLong(var Buf; Index: Word; Value: Longint); assembler;
asm
        PUSH    ES
        LES     DI,Buf
        ADD     DI,Index
        MOV     AX,WORD PTR Value
        STOSW
        MOV     AX,WORD PTR Value+2
        STOSW
        POP     ES
end;

function GetLong(var Buf; Index: Word): Longint; assembler;
asm
        PUSH    DS
        LDS     SI,Buf
        ADD     SI,Index
        LODSW
        MOV     DX,AX
        LODSW
        XCHG    DX,AX
        POP     DS
end;

function ReadChunk(var F: File; var P: Pointer; Size: Longint): Word;
begin
  P := AllocMem(Size + 4);
  PutLong(P^, 0, Size);
  ReadF(F, AddPtr(P, 4)^, Size);
end;

function LoadPsm(Name: String; var Song: TMasiSong; Offset: Longint): Integer;
var
  Pos: Longint;
  F: File;
  Res: Integer;
  SampleTable: Pointer;
  Smp: PMasiSample;
  Err: Integer;
  Pat: Pointer;
  PrevPat: Pointer;
  SongRec: Pointer;
  PrevSong: Pointer;
  SongData: PMasiSongData;
  Hdr: TPsmHeader;
  Chunk: TPsmChunk;
  SongEnd: Longint;
begin
  SampleTable := nil;
  PrevPat := nil;
  PrevSong := nil;
  FillChar(Song, SizeOf(Song), 0);
  if OpenFile(F, Name) <> 0 then
  begin
    LoadPsm := 4;
    Exit;
  end;
  SeekF(F, Offset);
  ReadF(F, Hdr, SizeOf(Hdr));
  if (Hdr.Id <> PsmIds[0]) or (Hdr.Kind <> PsmIds[1]) then
  begin
    CloseF(F);
    LoadPsm := 6;
    Exit;
  end;
  Pos := Offset + 12;
  Chunk.Size := 0;
  while True do
  begin
    Inc(Pos, Chunk.Size);
    if Offset + Hdr.Size + 12 <= Pos then Break;
    ReadF(F, Chunk, 8);
    Inc(Pos, 8);
    if (Chunk.Id = PsmIds[2]) and LoadFlags[0] then
    begin
      ReadChunk(F, Song.Comment, Chunk.Size);
      Continue;
    end;
    if (Chunk.Id = PsmIds[3]) and LoadFlags[1] then
    begin
      if SampleTable = nil then
      begin
        SampleTable := AllocMem($400);
        if SampleTable = nil then
        begin
          CloseF(F);
          LoadPsm := 1;
          Exit;
        end;
        Song.Samples := SampleTable;
        FillChar(SampleTable^, $400, 0);
      end;
      Smp := AllocMem($60);
      ReadF(F, Smp^, $60);
      if Smp^.Instrument <> -1 then
        PutLong(SampleTable^, Smp^.Instrument shl 2, Longint(Smp));
      Err := LoadSample(F, Smp^);
      if Err > 0 then
      begin
        CloseF(F);
        LoadPsm := Err;
        Exit;
      end;
      Inc(Song.SampleCount);
      Continue;
    end;
    if (Chunk.Id = PsmIds[4]) and LoadFlags[2] then
    begin
      Pat := AllocMem(Chunk.Size + 4);
      if Song.Patterns = nil then Song.Patterns := Pat;
      if PrevPat <> nil then PutLong(PrevPat^, 0, Longint(Pat));
      PutLong(Pat^, 0, 0);
      ReadF(F, AddPtr(Pat, 4)^, Chunk.Size);
      PrevPat := Pat;
      Inc(Song.PatternCount);
      Continue;
    end;
    if Chunk.Id = PsmIds[5] then
    begin
      ReadF(F, Song, Chunk.Size);
      Continue;
    end;
    if (Chunk.Id = PsmIds[6]) and LoadFlags[3] then
    begin
      SongEnd := Pos + Chunk.Size;
      SongRec := AllocMem($26);
      if Song.Songs = nil then Song.Songs := SongRec;
      if PrevSong <> nil then PutLong(PrevSong^, 0, Longint(SongRec));
      PrevSong := SongRec;
      Inc(Song.SongCount);
      FillChar(SongRec^, $26, 0);
      PutLong(SongRec^, 0, 0);
      SongData := AddPtr(SongRec, 4);
      ReadF(F, SongData^, 8);
      ReadF(F, SongData^.Options, 2);
      ReadF(F, SongData^.Channels, 1);
      Inc(Pos, 11);
      Chunk.Size := 0;
      while True do
      begin
        Inc(Pos, Chunk.Size);
        if Pos >= SongEnd then Break;
        ReadF(F, Chunk, 8);
        Inc(Pos, 8);
        if Chunk.Id = PsmIds[8] then
        begin
          ReadF(F, SongData^.Date, 6);
          Continue;
        end;
        if (Chunk.Id = PsmIds[13]) and LoadFlags[5] then
        begin
          ReadChunk(F, SongData^.Title, Chunk.Size);
          Continue;
        end;
        if Chunk.Id = PsmIds[10] then
        begin
          ReadChunk(F, SongData^.Opl, Chunk.Size);
          Continue;
        end;
        if (Chunk.Id = PsmIds[12]) and LoadFlags[6] then
        begin
          ReadChunk(F, SongData^.Patterns, Chunk.Size);
          Continue;
        end;
        if (Chunk.Id = PsmIds[9]) and LoadFlags[7] then
        begin
          ReadChunk(F, SongData^.Samples, Chunk.Size);
          Continue;
        end;
        SeekF(F, Pos + Chunk.Size);
      end;
      SeekF(F, SongEnd);
      Pos := SongEnd;
      Chunk.Size := 0;
      Continue;
    end;
    if (Chunk.Id = PsmIds[7]) and LoadFlags[4] then
    begin
      ReadChunk(F, Song.Title, Chunk.Size);
      Continue;
    end;
    SeekF(F, Pos + Chunk.Size);
  end;
  CloseF(F);
  Song.Work := AllocMem($200);
  LoadPsm := 0;
  Exit;
  LoadPsm := Res;
end;

procedure FreePsm(var Song: TMasiSong);
var
  I: Word;
  Table: Pointer;
  Spare: Pointer;
  Smp: Pointer;
  P: Pointer;
  Next: Pointer;
  S: Pointer;
  SNext: Pointer;
  SData: PMasiSongData;
  Ofs: Longint;
begin
  DisposeMem(Song.Title);
  DisposeMem(Song.Work);
  DisposeMem(Song.Comment);
  P := Song.Patterns;
  while P <> nil do
  begin
    Next := Pointer(GetLong(P^, 0));
    DisposeMem(P);
    P := Next;
  end;
  S := Song.Songs;
  while S <> nil do
  begin
    SNext := Pointer(GetLong(S^, 0));
    SData := AddPtr(S, 4);
    DisposeMem(SData^.Title);
    DisposeMem(SData^.Opl);
    DisposeMem(SData^.Patterns);
    DisposeMem(SData^.Samples);
    DisposeMem(S);
    S := SNext;
  end;
  Ofs := 0;
  if Song.Samples <> nil then
  begin
    Table := Song.Samples;
    Ofs := 0;
    for I := 0 to 255 do
    begin
      Smp := Pointer(GetLong(Table^, Ofs));
      if Smp <> nil then
      begin
        FreeSample(PMasiSample(Smp)^);
        DisposeMem(Smp);
      end;
      Inc(Ofs, 4);
    end;
    DisposeMem(Song.Samples);
  end;
end;

procedure FreeSample(var Smp: TMasiSample);
var
  P: Pointer;
begin
  if MasiMode = 2 then
  begin
    if Smp.Data <> -1 then DrvFn24(Smp.Data, Smp.Length);
  end
  else if Smp.Data <> -1 then
  begin
    P := Pointer(Smp.Data);
    DisposeMem(P);
  end;
end;

begin
  DosBlock := nil;
  MasiMode := 0;
end.
