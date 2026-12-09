unit MASI;
{ Generic MASI Interface Routines v1.14a (Joshua C. Jensen): PSM song and sample loading and the glue to the MASI sound
  drivers. Pascal part of the library; the driver stubs are in MASIASM.ASM, linked at the end of the unit.

  Memory: AllocMem/DisposeMem use GlobalAllocPtr (protected mode); driver images and the driver's DMA buffers are DOS
  (conventional) memory from GlobalDosAlloc, reached through the real-mode segment half of the returned value.

  A loaded song is a TMasiSong: counts and singly linked lists of blocks. Every list block starts with a Longint
  next pointer (pattern blocks and song blocks, 4 bytes before the payload); text and table chunks (ReadChunk)
  start with their size instead. LoadPsm returns 0 on success, 1 out of memory, 4 file not found, 6 not a PSM file,
  or the code of LoadSample (1 out of memory, 2 out of sound card memory). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

type
  TChunkId = array[1..4] of Char;

  PMasiSong = ^TMasiSong;
  { The loaded form of a PSM file. Songs, Patterns and Samples are filled by LoadPsm; Work is a 200h-byte scratch block
    for the player. Pointers are nil until the corresponding chunk was seen. }
  TMasiSong = record
    Defaults: array[0..7] of Byte;   { raw SDFT chunk (song defaults) }
    SampleCount: Longint;
    PatternCount: Longint;
    SongCount: Longint;
    Title: Pointer;
    Songs: Pointer;                  { list of song blocks (next link, then TMasiSongData) }
    Patterns: Pointer;               { list of pattern blocks (next link, then the PBOD chunk body) }
    Samples: Pointer;                { table of 256 pointers to TMasiSample, indexed by instrument number }
    Work: Pointer;
    Comment: Pointer;
  end;

  PMasiSongData = ^TMasiSongData;
  { One SONG chunk: the header read straight from the file (Kind .. Channels) followed by the pointers to its
    sub-chunks (TITL, OPLH, PATT order list, DSAM sample list; each starts with its size). }
  TMasiSongData = record
    Kind: array[0..7] of Char;
    Date: array[0..5] of Char;
    Options: Word;
    Channels: Byte;                  { number of channels (NCHN); read as a single byte }
    Unused: Byte;
    Title: Pointer;
    Opl: Pointer;
    Patterns: Pointer;
    Samples: Pointer;
  end;

  PMasiSample = ^TMasiSample;
  { Sample header, 60h bytes: the body of a DSMP chunk as stored in PSM files (STRONG, ProTracker Studio Module notes),
    followed by the 8-bit delta-coded sample data in the file. After loading, Data and PlayRate are runtime fields.
    Data overlays file bytes: a pointer to the sample (MasiMode 0, 1), the card memory handle (mode 2) or -1 (none).
    Jazz builds its sound effect samples by hand (Audio.LoadSfxFile): Pan 7, Volume 40h, Voice FFh. }
  TMasiSample = record
    Flags: Byte;                     { bit 3 converted for the card, 4 not delta coded (Jazz effects), 7 looped }
    FileName: array[0..7] of Char;
    InsName: TChunkId;
    Name: string[31];                { Pascal string; length byte FFh marks a sample shared with another entry }
    Data: Longint;
    Reserved: array[0..1] of Byte;
    Voice: Byte;                     { mixer voice it last played on, FFh = none }
    Instrument: Word;                { instrument number, FFFFh = none (not entered into the song's sample table) }
    Length: Longint;
    LoopStart: Longint;
    LoopEnd: Longint;                { exclusive }
    PanKind: Byte;                   { bit 0 surround, bit 1 centre, 0 = use Pan }
    Pan: ShortInt;                   { start position, -127 left .. 127 right }
    Volume: Byte;                    { start volume 0..7Fh }
    PlayRate: Longint;               { rate in Hz PlaySample uses, set by Jazz for its effects; 0 in the PSM files }
    Rate: Longint;                   { rate in Hz of note C-4 when a song plays the sample }
    Padding: array[0..18] of Byte;
  end;

  PMasiConfig = ^TMasiConfig;
  { Driver configuration, 44h bytes: the parameter block that SETUP.EXE stores in the card driver file (LoadSoundCard
    copies it from the file, DrvLoad) plus the buffer fields InitDriver adds. The fields are those of the Sound Blaster
    driver (MDRV004D, DosSize 7000h); the block of the other drivers is all zero in their files. }
  TMasiConfig = record
    Size: Longint;                   { set to 44h by InitDriver }
    Version, DriverVersion: Longint; { filled in by the driver: interface 114Ah, driver 290Ah = 2.90 }
    Unknown0C: array[$0C..$0F] of Byte;
    Flags: Longint;                  { bit 1 stereo allowed, bit 5 no card detection, bit 6 read the DMA counter }
    Unknown14: Longint;
    Port, Irq, Irq2: Longint;        { 220h, 7; Irq2 on the Ultrasound only }
    Unknown24: Longint;
    DmaIn, DmaOut: Longint;          { the Sound Blaster uses DmaOut }
    MixRate: Longint;                { bytes per second, both channels together (20100) }
    DosBlock: Pointer;               { real-mode address of the driver's DOS buffer (InitDriver) }
    Unknown38: Longint;
    DosSize: Longint;                { size of that buffer in bytes, 0 = none }
    PollRate: Longint;               { interrupts per second when Flags bit 6 is clear; 0 = 70 }
  end;

  PMasiInfo = ^TMasiInfo;
  { The player state record of the MLPR module (5Ch bytes at MLPR+160h; GetDriverInfo returns it). StartPsm fills
    in the song; the rest is kept by the song player. }
  TMasiInfo = record
    State: Byte;                     { 0 playing, 1 stopped or ended, 2 paused }
    MusicVolume, SfxVolume: Byte;
    Unused03: Byte;
    Channels, Voices: Word;          { channels of the song, voices of the mixer }
    SongData, Patterns, Samples: Pointer;
    InstrumentMap: Pointer;          { the song's Work block: sample number of each instrument }
    Opl: Pointer;
    Unused1C: Longint;
    Line, LastLine: Longint;         { pattern line; -1 at the start }
    Unknown28: Byte;
    Tick, Speed, Tempo: Byte;        { a line lasts Speed ticks; Tempo * 2 div 5 ticks per second }
    LinePtr, PatternPtr: Pointer;
    DelayLeft, DelayAsked: Byte;     { pattern delay }
    Jump: Byte;                      { 1 pattern loop, 2 break, at the end of the line }
    LoopCount, OrderLoop: Byte;
    Unused39: array[$39..$3B] of Byte;
    BreakLine, LoopLine, LineCount: Longint;
    OrderPos: Longint;
    Unused4C: Longint;
    LineTable: Pointer;              { 400h bytes of DOS memory allocated by InitDriver }
    OrderTable: Pointer;             { 1000h bytes of DOS memory allocated by InitDriver }
  end;

function AllocMem(Size: Longint): Pointer;
procedure DisposeMem(var P: Pointer);
function AddPtr(P: Pointer; Delta: Longint): Pointer;
function LoadDosFile(Name: String; var Block: Pointer; Pos, Size: Longint): Pointer;
function InitDriver(var Mlpr; var Card; var Cfg: TMasiConfig): Integer;
procedure DoneDriver;
procedure FreeDosMem(P: Pointer);
function LoadSample(var F: File; var Smp: TMasiSample): Integer;
function LoadPsm(Name: String; var Song: TMasiSong; Offset: Longint): Integer;
procedure FreePsm(var Song: TMasiSong);
procedure FreeSample(var Smp: TMasiSample);

procedure SetCodeAlias(Sel: Longint);
procedure DeltaDecode(var Data; Len: Longint; SelInc: Word);
function DriverSetup(var Cfg; CardAlias, CardSeg, MlprAlias, MlprSeg: Word): Integer;
procedure ShutdownDriver;
function GetDriverMode: Word;
function GetDriverInfo: PMasiInfo;
procedure UploadSample(var Smp; P: Pointer);
procedure InitCardHeap;
function AllocCardMem(Len: Longint): Longint;
procedure FreeCardMem(Handle, Len: Longint);
function StartPsm(var Rec, Key): Integer;
procedure StopSong;
function PlaySample(var Smp): Word;
procedure StopVoice(A: Word);
procedure SetVoicePan(A: Word; B: Integer);
procedure PollMusic;
procedure SetMixer(Voices, Gain: Word);
procedure SetTempo(A: Word);
procedure SetMusicVolume(A: Word);
procedure SetSfxVolume(A: Word);
procedure StopAllVoices;

const
  { Which PSM chunks LoadPsm keeps: [0] CMNT, [1] DSMP, [2] PBOD, [3] SONG, [4] song TITL, [5] TITL in SONG,
    [6] PATT in SONG, [7] DSAM in SONG, [8] unused. All true. }
  LoadFlags: array[0..8] of Boolean = (True, True, True, True, True, True, True, True, True);
  PsmIds: array[0..13] of TChunkId = ('PSM ', 'FILE', 'CMNT', 'DSMP', 'PBOD', 'SDFT', 'SONG',
    'TITL', 'DATE', 'DSAM', 'OPLH', 'NCHN', 'PATT', 'TITL');

var
  MasiMode: Word;       { card class: 0 PC speaker, 1 DMA digital card, 2 Gravis Ultrasound (PROVEN from the drivers) }
  DosBlock: Pointer;    { the driver's DOS buffer (Cfg.DosBlock) }
  CardAlias: Word;      { code alias of the card module, called through this selector }
  CardSeg: Word;        { data selector of the card module image }
  MlprAlias: Word;      { code alias of the MLPR module (the song player, MDRV000D) }
  MlprSeg: Word;        { data selector of the MLPR module image }
  CodeSel: Word;        { selector of the code segment holding the object (Seg(DriverSetup)) }
  CodeAlias: Word;      { writable alias of that segment: the stubs address their variables through it }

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
procedure ShutdownDriver; external;
function GetDriverMode; external;
function GetDriverInfo; external;
procedure UploadSample; external;
procedure InitCardHeap; external;
function AllocCardMem; external;
procedure FreeCardMem; external;
function StartPsm; external;
procedure StopSong; external;
function PlaySample; external;
procedure StopVoice; external;
procedure SetVoicePan; external;
procedure PollMusic; external;
procedure SetMixer; external;
procedure SetTempo; external;
procedure SetMusicVolume; external;
procedure SetSfxVolume; external;
procedure StopAllVoices; external;
{$L MASIASM.OBJ}

{ Allocates Size bytes of (moveable) global memory; nil when out of memory. }
function AllocMem(Size: Longint): Pointer;
var
  P: Pointer;
begin
  P := GlobalAllocPtr(gmem_Moveable, Size);
  AllocMem := P;
end;

{ Frees the block P points to (when not nil); P itself is not cleared. }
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

{ P + Delta for blocks larger than 64 KB: the high word of Delta advances the selector by SelectorInc, the low word is
  added to the offset. }
function AddPtr(P: Pointer; Delta: Longint): Pointer;
begin
  AddPtr := Ptr(TLongRec(Delta).Hi * SelectorInc + TPtrRec(P).Seg, TPtrRec(P).Ofs + TLongRec(Delta).Lo);
end;

{ Opens Name with record size 1; returns IOResult (0 = opened). }
function OpenFile(var F: File; Name: String): Integer;
begin
  Assign(F, Name);
  Reset(F, 1);
  OpenFile := IOResult;
end;

{ Closes F. }
procedure CloseF(var F: File);
begin
  Close(F);
end;

{ Length of the file in bytes (record size 1). }
function FSize(var F: File): Longint;
begin
  FSize := FileSize(F);
end;

{ Moves the file position to byte Pos. }
procedure SeekF(var F: File; Pos: Longint);
begin
  Seek(F, Pos);
end;

{ Reads Count bytes into Buf; the I/O result is not checked here. }
procedure ReadF(var F: File; var Buf; Count: Word);
begin
  BlockRead(F, Buf, Count);
end;

{ Reads Size bytes from the file into a new block, in pieces of at most 8000h bytes; nil when out of memory. }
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

{ Reads Size bytes (0 = rest of the file) from file offset Pos into a new DOS memory block. Returns the protected mode
  pointer (nil when the file cannot be opened) and the same pointer in Block. }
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

{ Starts the driver pair loaded by DrvLoad (Mlpr = MDRV000D image, Card = card module image): creates a writable alias
  of the object's code segment (CodeAlias) and executable aliases of both images, allocates Cfg.DosSize bytes of DOS
  memory, runs DriverSetup (which returns the card class, stored in MasiMode), then allocates the two DOS buffers of
  the player state record and calls InitCardHeap. Returns -2 when DOS memory is exhausted; otherwise the result of
  DriverSetup (-1 is treated as failure by the caller). }
function InitDriver(var Mlpr; var Card; var Cfg: TMasiConfig): Integer;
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
  MlprSeg := Seg(Mlpr);
  MlprAlias := AllocDStoCSAlias(Seg(Mlpr));
  CardSeg := Seg(Card);
  CardAlias := AllocDStoCSAlias(Seg(Card));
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
  InitDriver := DriverSetup(Cfg, CardAlias, CardSeg, MlprAlias, MlprSeg);
  MasiMode := GetDriverMode;
  Info := GetDriverInfo;
  Info^.LineTable := Pointer(GlobalDosAlloc($400) shl 16);
  if Info^.LineTable = nil then
  begin
    InitDriver := -2;
    Exit;
  end;
  Info^.OrderTable := Pointer(GlobalDosAlloc($1000) shl 16);
  if Info^.OrderTable = nil then
  begin
    InitDriver := -2;
    Exit;
  end;
  InitCardHeap;
end;

{ Shuts the driver down (ShutdownDriver) and frees the DOS blocks and selectors made by InitDriver. }
procedure DoneDriver;
var
  Info: PMasiInfo;
begin
  ShutdownDriver;
  GlobalDosFree(Seg(DosBlock^));
  Info := GetDriverInfo;
  GlobalDosFree(Seg(GetDriverInfo^.LineTable^));
  GlobalDosFree(Seg(GetDriverInfo^.OrderTable^));
  FreeSelector(CodeAlias);
  FreeSelector(MlprAlias);
  FreeSelector(CardAlias);
end;

{ Releases a block obtained from LoadDosFile. }
procedure FreeDosMem(P: Pointer);
begin
  GlobalDosFree(Seg(P^));
end;

{ Reads the sample data that follows a DSMP header in F (Smp.Length bytes) and makes it playable.
  MasiMode 2 (Ultrasound): the data goes through AllocCardMem into card memory, Smp.Data = card handle, the buffer is freed.
  Otherwise Smp.Data points to the buffer. Data that is delta coded (Flags bit 4 clear) is decoded in place. Modes 1 and 2
  then pass the sample to the driver (UploadSample). A zero length leaves Smp.Data = -1. Returns 0, 1 out of memory,
  2 out of card memory. }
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
      Smp.Data := AllocCardMem(Smp.Length);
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
      UploadSample(Smp, P);
    if MasiMode = 2 then
      DisposeMem(P);
  end
  else
    Smp.Data := -1;
  LoadSample := 0;
end;

{ Stores Value at byte offset Index of Buf (unaligned). }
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

{ Reads the Longint at byte offset Index of Buf. }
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

{ Reads a chunk body of Size bytes into a new block of Size + 4 bytes whose first Longint is Size. }
function ReadChunk(var F: File; var P: Pointer; Size: Longint): Word;
begin
  P := AllocMem(Size + 4);
  PutLong(P^, 0, Size);
  ReadF(F, AddPtr(P, 4)^, Size);
end;

{ Loads the PSM file Name (the PSM data starts at file offset Offset) into Song. The file is a 12-byte header ('PSM '
  size 'FILE') followed by chunks of (4-character id, size). Chunks: CMNT comment; DSMP sample (60h-byte header plus data,
  entered into the 256-entry table by instrument number); PBOD pattern bodies (linked list); SDFT song defaults (copied
  to Song.Defaults); SONG (header, then its own sub-chunks DATE, TITL, OPLH, PATT, DSAM); TITL title. Unknown chunks
  are skipped. The result codes are listed at the top of the unit. }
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

{ Releases everything LoadPsm allocated: text blocks, pattern list, song list with its sub-chunks, every sample (through
  FreeSample) and the sample table. }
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

{ Releases a sample loaded by LoadSample: card memory in mode 2 (FreeCardMem), the buffer otherwise. Data = -1 means none. }
procedure FreeSample(var Smp: TMasiSample);
var
  P: Pointer;
begin
  if MasiMode = 2 then
  begin
    if Smp.Data <> -1 then FreeCardMem(Smp.Data, Smp.Length);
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
