unit Loader;
{ Program start-up and level start: banner, command line, memory, exit and heap-error handlers; loading of the level,
  block, sprite, font and panel files; split-screen set-up; palettes of the level themes (provisional name).

  Memory is taken in 17 segments, segscr[1..17]:
      1       scratch: file input, sprite compiler output
      2       panel picture, EventSpawned at BA00h
      3..6    blocks, 60 in each
      7..15   sprite data and compiled sprite code, filled in order
      16, 17  scratch: fonts, video memory saved by SaveSpriteVideo

  Run-length chunks (ReadRleChunk): a word with the packed length, then control bytes: 1..7Fh = that many bytes
  follow, 80h + n = the next byte n times; a 0 control byte is followed by one last byte and ends the chunk. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}

interface

const
  Unread01B0: Byte = 0;
  DebugCode: string = #12#1#13#5#16#12#1#25; { 'LAMEPLAY' less $40 }

var
  LevelFile: File;
  Unused2FE8: Word; { unreferenced DS:2FE8 }
  ExitIdx: Word;
  SaveExit: Pointer;

procedure SetSplitScreen;
procedure InitJazz;
procedure StartLevel;
procedure ResetPlayer;

implementation

uses Crt, Dos, WinAPI, U6A, Vga, Globals, DrvLoad, Audio, VMode, MASI, Keyboard, Clock, MacroJoy, Approach,
  Scenes, Backgrnd, SprComp;

const
  LevelCheat = False;
  FirstSpriteSeg = 7;
  LastSpriteSeg = 15;
  SpriteSegLimit = $FA00;    { a block must end below it }
  FontFrames = $100;         { frames 256.. are the glyphs of FONTS.000 }
  SavedBytes = 20000;        { per plane: sprites, panel glyphs and, past 64K, the first 928h bytes of the }
                             { status panel }

{ Saves the video memory from SpriteVideo on in segments 16 (planes 0, 1) and 17 (planes 2, 3) while a full-screen
  scene is shown. }
procedure SaveSpriteVideo;
var
  Dest: Word;
begin
  Dest := segscr[16];
  asm
    push ds
    mov ds, SegA000
    mov es, Dest
    xor di, di
    cld
    mov dx, $3CE
    mov ax, $0004
    out dx, ax
    mov si, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    mov dx, $3CE
    mov ax, $0104
    out dx, ax
    mov si, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    pop ds
  end;
  Dest := segscr[17];
  asm
    push ds
    mov ds, SegA000
    mov es, Dest
    xor di, di
    cld
    mov dx, $3CE
    mov ax, $0204
    out dx, ax
    mov si, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    mov dx, $3CE
    mov ax, $0304
    out dx, ax
    mov si, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    pop ds
  end;
end;

{ Brings back what SaveSpriteVideo saved. }
procedure RestoreSpriteVideo;
var
  Src: Word;
begin
  Src := segscr[16];
  asm
    push ds
    mov es, SegA000
    mov ds, Src
    xor si, si
    cld
    mov dx, $3C4
    mov ax, $0102
    out dx, ax
    mov di, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    mov dx, $3C4
    mov ax, $0202
    out dx, ax
    mov di, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    pop ds
  end;
  Src := segscr[17];
  asm
    push ds
    mov es, SegA000
    mov ds, Src
    xor si, si
    cld
    mov dx, $3C4
    mov ax, $0402
    out dx, ax
    mov di, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    mov dx, $3C4
    mov ax, $0802
    out dx, ax
    mov di, SpriteVideo
    mov cx, SavedBytes
    rep movsb
    pop ds
  end;
end;

{ Display start at FirstPage, pixel pan 0, video rows of RowBytes, and a split after 167 picture rows: below it the
  display continues with the status panel at offset 0, which does not scroll (pan reset at the split). }
procedure SetSplitScreen;
var
  LineCmp: Word;
begin
  asm
    mov dx, $3DA
  @1:
    in al, dx
    test al, 8
    jne @1
    mov dx, $3D4
    mov bx, FirstPage
    mov ah, bh
    mov al, $0C
    out dx, ax
    mov ah, bl
    mov al, $0D
    out dx, ax
    mov dx, $3DA
  @2:
    in al, dx
    test al, 8
    je @2
    mov dx, $3C0
    mov al, $33
    out dx, al
    mov al, 0
    out dx, al
  end;
  Mem[Seg0040:$4A] := RowBytes div 2;
  PortW[$3D4] := $2A13;   { CRTC offset: RowBytes / 2 words }
  LineCmp := $4D18;       { line compare 14Dh, bit 8 in register 7 and bit 9 (cleared) in register 9 }
  asm
    mov dx, $3D4
    mov al, 7
    out dx, al
    inc dx
    in al, dx
    or al, $10
    out dx, al
    dec dx
    mov al, 9
    out dx, al
    inc dx
    in al, dx
    and al, $3F
    out dx, al
    dec dx
    mov ax, LineCmp
    out dx, ax
    mov dx, $3DA
    in al, dx
    mov dx, $3C0
    mov al, $30
    out dx, al
    mov al, $61
    out dx, al
  end;
end;

{ Loads and compiles the sprites of world N: MAINCHAR.000 (frames of all worlds), then SPRITES.nnn, then the glyphs of
  FONTS.000 and of the status font FONTMN2.

  SPRITES.nnn: word FrameOffCount; FrameOffX and FrameOffY, one byte per frame; then the frames.  MAINCHAR.000: word
  count; then the frames; those with FrameOffX = FrameOffY = $FF are replaced by a frame of SPRITES.nnn and skipped.

  A frame is the word $FFFF (no such frame) or
      word  width in groups of 4 pixels
      word  height
      word  Size: bytes of a plane or of the mask table
      word  RowTabSize
      word  PlaneSize, which selects the form:
        0      Size bytes of data (FrameInfo 0; not used by the shipped files)
        $FFFF  drawn by the CPU: 4 planes of Size = width * height bytes, $FE = transparent.  In memory one byte is
               left free after each plane (FrameInfo 1)
        else   drawn by latch copies: RowTabSize bytes, a word per row = index of its first group; Size bytes, plane
               mask of each group; 4 planes of PlaneSize bytes, the groups that are not empty, which go into video
               memory (FrameInfo = their offset)

  FONTS.000: word count; per glyph width, height, Size and an unused word, and 4 planes of Size bytes.  Only the
  compiled code of the glyphs is kept (FrameInfo 3). }
procedure LoadSprites(N: Integer);
var
  I: Integer;
  FontCount: Word;
  Size: Word;
  LastGlyph: Word;
  Cols: Word;
  Height: Word;
  VOfs: Word;
  PlaneSize: Word;
  RowTabSize: Word;
  DataSeg: Word;
  DataOfs: Word;
  Unused18: Word; { keeps frame size }
  F: File;
  Unused118: File; { keeps frame size }
  Ext: string[3];
  TempSeg: Word;
  Count: Word;
  VTotal: Longint;
  EndOfs: Longint;
  GlyphW: Word;
  GlyphH: Word;
  Unused130: Pointer; { keeps frame size }
  Glyph: Pointer;
begin
  VOfs := SpriteVideo;
  VTotal := VOfs;
  VideoSpriteBytes := 0;
  UnusedSpriteCount := 0;
  SpriteBytes := 0;
  LoadSegIdx := FirstSpriteSeg;
  LoadSegSel := segscr[LoadSegIdx];
  LoadSegOfs := 0;
  FillBytes(FrameInfo, SizeOf(FrameInfo), 0);
  FillBytes(FrameData, SizeOf(FrameData), 0);
  FillBytes(FrameRowTab, SizeOf(FrameRowTab), 0);
  FillBytes(FrameCode, SizeOf(FrameCode), 0);
  Str(N, Ext);
  if Length(Ext) = 1 then
    Ext := '00' + Ext
  else if Length(Ext) = 2 then
    Ext := '0' + Ext;
  OpenFile('SPRITES.' + Ext, F);
  ReadBlock(F, FrameOffCount, 2);
  ReadBlock(F, FrameOffX, FrameOffCount);
  ReadBlock(F, FrameOffY, FrameOffCount);
  Close(F);
  TempSeg := segscr[1];
  OpenFile('MAINCHAR.000', F);
  ReadBlock(F, Count, 2);
  for I := 0 to Count - 1 do
  begin
    ReadBlock(F, Cols, 2);
    if Cols <> $FFFF then
    begin
      FrameWidth[I] := Cols;
      ReadBlock(F, Height, 2);
      ReadBlock(F, Size, 2);
      ReadBlock(F, RowTabSize, 2);
      ReadBlock(F, PlaneSize, 2);
      FrameHeight[I] := Height;
      if PlaneSize = $FFFF then
      begin
        if (FrameOffX[I] = $FF) and (FrameOffY[I] = $FF) then
        begin
          FrameRowTab[I] := nil;
          SeekPos(F, FilePos(F) + Size * 4);
          Continue;
        end;
          FrameRowTab[I] := nil;
          EndOfs := LoadSegOfs;
          Inc(EndOfs, (Size + 1) * 4);
          if EndOfs >= SpriteSegLimit then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, (Size + 1) * 4);
          Inc(LoadSegOfs, (Size + 1) * 4);
          DataSeg := Seg(FrameData[I]^);
          DataOfs := Ofs(FrameData[I]^);
          ReadBlock(F, Mem[DataSeg:DataOfs], Size);
          Inc(DataOfs, Size + 1);
          ReadBlock(F, Mem[DataSeg:DataOfs], Size);
          Inc(DataOfs, Size + 1);
          ReadBlock(F, Mem[DataSeg:DataOfs], Size);
          Inc(DataOfs, Size + 1);
          ReadBlock(F, Mem[DataSeg:DataOfs], Size);
          FrameInfo[I] := 1;
      end
      else
      begin
        if (FrameOffX[I] = $FF) and (FrameOffY[I] = $FF) then
        begin
          SeekPos(F, FilePos(F) + RowTabSize + Size + PlaneSize * 4);
          Continue;
        end;
          EndOfs := LoadSegOfs;
          Inc(EndOfs, RowTabSize);
          if EndOfs >= SpriteSegLimit then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          FrameRowTab[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, RowTabSize);
          Inc(LoadSegOfs, RowTabSize);
          ReadBlock(F, FrameRowTab[I]^, RowTabSize);
          EndOfs := LoadSegOfs;
          Inc(EndOfs, Size);
          if EndOfs >= SpriteSegLimit then
          begin
            Inc(LoadSegIdx);
            if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
            LoadSegSel := segscr[LoadSegIdx];
            LoadSegOfs := 0;
          end;
          FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
          Inc(SpriteBytes, Size);
          Inc(LoadSegOfs, Size);
          ReadBlock(F, FrameData[I]^, Size);
          SelectPlane(0);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(1);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(2);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          SelectPlane(3);
          ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
          FrameInfo[I] := VOfs;
          Inc(VideoSpriteBytes, PlaneSize);
          Inc(VOfs, PlaneSize);
          Inc(VTotal, PlaneSize);
      end;
    end;
  end;
  Close(F);
  if IOResult <> 0 then Fatal(8, 'MAINCHAR.000');
  Str(N, Ext);
  if Length(Ext) = 1 then
    Ext := '00' + Ext
  else if Length(Ext) = 2 then
    Ext := '0' + Ext;
  OpenFile('SPRITES.' + Ext, F);
  ReadBlock(F, FrameOffCount, 2);
  ReadBlock(F, FrameOffX, FrameOffCount);
  ReadBlock(F, FrameOffY, FrameOffCount);
  for I := 0 to FrameOffCount - 1 do
  begin
    ReadBlock(F, Cols, 2);
    if Cols <> $FFFF then
    begin
      FrameWidth[I] := Cols;
      ReadBlock(F, Height, 2);
      FrameHeight[I] := Height;
      ReadBlock(F, Size, 2);
      ReadBlock(F, RowTabSize, 2);
      ReadBlock(F, PlaneSize, 2);
      if PlaneSize = 0 then
      begin
        FrameRowTab[I] := nil;
        EndOfs := LoadSegOfs;
        Inc(EndOfs, Size);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, Size);
        Inc(LoadSegOfs, Size);
        ReadBlock(F, FrameData[I]^, Size);
        FrameInfo[I] := 0;
      end
      else if PlaneSize = $FFFF then
      begin
        FrameRowTab[I] := nil;
        EndOfs := LoadSegOfs;
        Inc(EndOfs, (Size + 1) * 4);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, (Size + 1) * 4);
        Inc(LoadSegOfs, (Size + 1) * 4);
        DataSeg := Seg(FrameData[I]^);
        DataOfs := Ofs(FrameData[I]^);
        ReadBlock(F, Mem[DataSeg:DataOfs], Size);
        Inc(DataOfs, Size + 1);
        ReadBlock(F, Mem[DataSeg:DataOfs], Size);
        Inc(DataOfs, Size + 1);
        ReadBlock(F, Mem[DataSeg:DataOfs], Size);
        Inc(DataOfs, Size + 1);
        ReadBlock(F, Mem[DataSeg:DataOfs], Size);
        FrameInfo[I] := 1;
      end
      else
      begin
        EndOfs := LoadSegOfs;
        Inc(EndOfs, RowTabSize);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameRowTab[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, RowTabSize);
        Inc(LoadSegOfs, RowTabSize);
        ReadBlock(F, FrameRowTab[I]^, RowTabSize);
        EndOfs := LoadSegOfs;
        Inc(EndOfs, Size);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameData[I] := Ptr(LoadSegSel, LoadSegOfs);
        Inc(SpriteBytes, Size);
        Inc(LoadSegOfs, Size);
        ReadBlock(F, FrameData[I]^, Size);
        SelectPlane(0);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(1);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(2);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        SelectPlane(3);
        ReadBlock(F, Mem[SegA000:VOfs], PlaneSize);
        FrameInfo[I] := VOfs;
        Inc(VideoSpriteBytes, PlaneSize);
        Inc(VOfs, PlaneSize);
        Inc(VTotal, PlaneSize);
      end;
    end;
  end;
  {$I+}
  Close(F);
  {$I-}
  if IOResult <> 0 then Fatal(8, 'SPRITES.' + Ext);
  if VTotal > PanelGlyphVideo then Fatal(7, '');
  if FrameOffCount > $FE then Fatal(0, '');
  CodeBytes := 0;
  { compile every frame into segment 1 and append the code to the sprite segments }
  for I := 0 to MaxFrame do
    if FrameData[I] <> nil then
    begin
      if FrameInfo[I] >= SpriteVideo then
      begin
        Size := CompileLatchSprite(I, segscr[1], 0);
        EndOfs := LoadSegOfs;
        Inc(EndOfs, Size);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
        MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
        Inc(LoadSegOfs, Size);
        Inc(CodeBytes, Size);
      end
      else if FrameInfo[I] in [1, 3] then
      begin
        Size := CompileStoreSprite(I, segscr[1], 0);
        EndOfs := LoadSegOfs;
        Inc(EndOfs, Size);
        if EndOfs >= SpriteSegLimit then
        begin
          Inc(LoadSegIdx);
          if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
          LoadSegSel := segscr[LoadSegIdx];
          LoadSegOfs := 0;
        end;
        FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
        MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
        Inc(LoadSegOfs, Size);
        Inc(CodeBytes, Size);
      end
      else
        FrameCode[I] := nil;
    end
    else
      FrameCode[I] := nil;
  { font of the bonus level }
  OpenFile('FONTS.000', F);
  ReadBlock(F, FontCount, 2);
  BonusFontBase := FontFrames;
  TempSeg := segscr[16];
  LastGlyph := FontCount + FontFrames - 1;
  if LastGlyph > MaxFrame then LastGlyph := MaxFrame;
  for I := FontFrames to LastGlyph do
  begin
    ReadBlock(F, Cols, 2);
    FrameWidth[I] := Cols;
    ReadBlock(F, Height, 2);
    FrameHeight[I] := Height;
    ReadBlock(F, Size, 2);
    ReadBlock(F, RowTabSize, 2);
    FrameRowTab[I] := nil;
    DataOfs := 0;
    ReadBlock(F, Mem[TempSeg:DataOfs], Size);
    Inc(DataOfs, Size + 1);
    ReadBlock(F, Mem[TempSeg:DataOfs], Size);
    Inc(DataOfs, Size + 1);
    ReadBlock(F, Mem[TempSeg:DataOfs], Size);
    Inc(DataOfs, Size + 1);
    ReadBlock(F, Mem[TempSeg:DataOfs], Size);
    FrameInfo[I] := 3;
    FrameData[I] := Ptr(TempSeg, 0);
    Size := CompileStoreSprite(I, segscr[1], 0);
    EndOfs := LoadSegOfs;
    Inc(EndOfs, Size);
    if EndOfs >= SpriteSegLimit then
    begin
      Inc(LoadSegIdx);
      if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
      LoadSegSel := segscr[LoadSegIdx];
      LoadSegOfs := 0;
    end;
    FrameCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
    MoveBytes(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
    Inc(LoadSegOfs, Size);
    Inc(CodeBytes, Size);
  end;
  Close(F);
  if IOResult <> 0 then Fatal(8, 'FONTS.000');
  ScratchSeg := segscr[1];
  FontFree := Ptr(segscr[16], $7D00);
  asm
    mov ax, ds
    mov es, ax
    mov di, offset XlatTab   { font colours: F0h..F7h to the greys 0Fh..00h, all others transparent }
    mov cx, $80
    mov ax, $FFFF
    cld
    rep stosw
    mov di, offset XlatTab
    mov byte ptr es:[di + $F0], $0F
    mov byte ptr es:[di + $F1], $0D
    mov byte ptr es:[di + $F2], $0B
    mov byte ptr es:[di + $F3], $09
    mov byte ptr es:[di + $F4], $06
    mov byte ptr es:[di + $F5], $04
    mov byte ptr es:[di + $F6], $02
    mov byte ptr es:[di + $F7], $00
  end;
  { status font }
  GlyphBytes := 0;
  ClearFont(0);
  LoadFont('FONTMN2', 0);
  GlyphWidth[0] := 8;
  GlyphCode[0] := nil;
  GlyphOfs[0, 0] := $FFFF;
  for I := 1 to 62 do
    if GlyphOfs[0, I] <> $FFFF then
    begin
      Glyph := Ptr(FontDataSeg[0], GlyphOfs[0, I] + 4);
      asm
        les di, Glyph
        sub di, 4
        mov ax, es:[di]
        mov GlyphW, ax
        mov ax, es:[di + 2]
        mov GlyphH, ax
      end;
      Size := GlyphW * GlyphH;
      GlyphWidth[I] := GlyphW + 1;
      asm
        les di, Glyph
        mov cx, Size
        cld
        mov bx, offset XlatTab
      @1:
        mov al, es:[di]
        xlat
        stosb
        dec cx
        jne @1
      end;
      Size := CompileBitmap(Glyph^, GlyphW, GlyphH, $FF, $80, segscr[1]);
      EndOfs := LoadSegOfs;
      Inc(EndOfs, Size);
      if EndOfs >= SpriteSegLimit then
      begin
        Inc(LoadSegIdx);
        if LoadSegIdx > LastSpriteSeg then Fatal(0, '');
        LoadSegSel := segscr[LoadSegIdx];
        LoadSegOfs := 0;
      end;
      GlyphCode[I] := Ptr(SegCodeAlias[LoadSegIdx], LoadSegOfs);
      Move(Mem[segscr[1]:0], Mem[LoadSegSel:LoadSegOfs], Size);
      Inc(GlyphBytes, Size);
      Inc(LoadSegOfs, Size);
      Inc(CodeBytes, Size);
    end;
end;

{ Loads LEVELn.eee: level n of world eee.  File layout (sizes in hex; * = run-length chunk, unpacked size):

      0013  header: text; at 13h the signature 'gamepackage v 3.00' (14 bytes read)
      8000* LevelTiles: map words by columns: block in bits 0..7, event in bits 8..14, bit 15 = no sky here
      0100* BlockFlags
      0800* BlockMask
      2000* Paths
      0FE0* EventDefs        07F0* event names (editor)
      2000* AnimDefs         0800* animation names (editor)
      0099  not used
      0040  SfxRate
      0120  SfxName
      000D  song             000D  scene before the level       000D  scene after it
      0027  not used
      000F  start column and row (tiles), next level and world, jump power, time limit (not used: PlayLevel sets
            it from the difficulty), water line, idle limit, shot type of the bird
      0160* HeroAnimSets
      0004  animation numbers: spark, boss bar, two not used
      0280* ShotTypes        02A0* shot names (editor)
      0019  theme, level kind, sky orb block, kind of death fade, sounds, animations of the hero, slippery ground
      0020* not used
      0013  three bytes not used; level number check; enemies in the level for each difficulty; items; block file }
procedure LoadLevel(Episode, Level: Integer);
var
  Unused2, Unused4, Unused6: Word; { keep frame size }
  Name: string;
  EpisodeStr: string;
  LevelStr: string;
  Unused30A: Longint; { keeps frame size }
  Check: Integer;
  Unused30E: Word; { keeps frame size }
begin
  Str(Episode, EpisodeStr);
  if Length(EpisodeStr) = 1 then
    EpisodeStr := '00' + EpisodeStr
  else if Length(EpisodeStr) = 2 then
    EpisodeStr := '0' + EpisodeStr;
  Str(Level, LevelStr);
  LevelStr[0] := #1;
  Name := 'LEVEL' + LevelStr + '.' + EpisodeStr;
  OpenFile(Name, LevelFile);
  SeekPos(LevelFile, $13);
  ReadBlock(LevelFile, LevelSignature[1], 20);
  LevelSignature[0] := #18;
  if Package <> LevelSignature then Fatal(5, Name);
  ReadRleChunk(LevelFile, LevelTiles^, $8000);
  ReadRleChunk(LevelFile, BlockFlags, $100);
  ReadRleChunk(LevelFile, BlockMask, $800);
  FillBytes(BlockMask[254], 8, 0);    { an empty and a solid block }
  FillBytes(BlockMask[255], 8, $FF);
  ReadRleChunk(LevelFile, Paths, $2000);
  ReadRleChunk(LevelFile, EventDefs, $FE0);
  SkipRleChunk(LevelFile, $7F0);
  ReadRleChunk(LevelFile, AnimDefs^, $2000);
  SkipRleChunk(LevelFile, $800);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $24 + $6C + 9);
  {$I-}
  ReadBlock(LevelFile, SfxRate, $40);
  ReadBlock(LevelFile, SfxName, $120);
  ReadBlock(LevelFile, LevelSongName, 13);
  ReadBlock(LevelFile, LevelScreenName, 13);
  ReadBlock(LevelFile, EndScreenName, 13);
  {$I+}
  SeekPos(LevelFile, FilePos(LevelFile) + $27);
  {$I-}
  ReadBlock(LevelFile, Mem[ScratchSeg:0], 15);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsw
    shl ax, 3                { tiles to byte columns }
    mov PlayerStartX, ax
    seges lodsw
    shl ax, 5                { tiles to pixels }
    mov PlayerStartY, ax
    seges lodsb
    mov NextLevel, al
    seges lodsb
    mov NextPlanet, al
    seges lodsw
    mov JumpPower, ax
    seges lodsw
    mov TimeLimit, ax
    seges lodsw
    mov WaterLevel, ax
    seges lodsw
    mov IdleLimit, ax
    seges lodsb
    mov BirdShotKind, al
  end;
  ReadRleChunk(LevelFile, HeroAnimSets, $160);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], 4);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsb
    mov LevelSparkAnim, al
    seges lodsb
    mov BossBarAnim, al
    seges lodsb
    mov Explosion2Anim, al
    seges lodsb
    mov Explosion3Anim, al
  end;
  SparkFirstFrame := AnimDefs^[LevelSparkAnim].Frames[0];
  ReadRleChunk(LevelFile, ShotTypes, $280);
  SkipRleChunk(LevelFile, $2A0);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], $19);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    seges lodsb
    mov LevelTheme, al
    seges lodsb
    mov LevelKind, al
    seges lodsb
    mov SkyOrbBlock, al
    seges lodsb
    mov DeathFadeKind, al
    seges lodsb
    mov SfxJump, al
    seges lodsb
    mov SfxHurt, al
    seges lodsb
    mov SfxBored, al
    seges lodsb
    mov SfxBored2, al
    seges lodsb
    mov SfxPush, al
    seges lodsb
    mov SfxTally, al
    seges lodsb
    mov SfxLevelDone, al
    seges lodsb
    mov SfxUnused1, al
    seges lodsb
    mov SfxShieldBreak, al
    seges lodsb
    mov SfxBonusWarp, al
    seges lodsb
    mov SfxUnused2, al
    seges lodsb
    mov SfxUnused3, al
    seges lodsb
    mov Weapon4Shot, al
    seges lodsb
    mov ShieldAnim, al
    seges lodsb
    mov FlyAnimLeft, al
    seges lodsb
    mov FlyAnimRight, al
    seges lodsb
    mov BirdAnimLeft, al
    seges lodsb
    mov BirdAnimRight, al
    seges lodsb
    mov UnusedLevelAnim, al
    seges lodsb
    mov SlideMode, al
    seges lodsb
    mov ShieldOneHitAnim, al
  end;
  if LevelCheat and (LevelKind = 2) then LevelKind := 0;
  ReadRleChunk(LevelFile, EditorData, $20);
  ReadBlock(LevelFile, Mem[ScratchSeg:0], $13);
  asm
    mov ax, ScratchSeg
    mov es, ax
    xor si, si
    cld
    seges lodsw
    mov word ptr LevelSpare, ax
    seges lodsb
    mov byte ptr LevelSpare[2], al
    seges lodsw
    mov Check, ax
    seges lodsw
    and ax, ax
    jns @1
    mov ax, 100
  @1:
    mov EnemiesTotal0, ax
    seges lodsw
    and ax, ax
    jns @2
    mov ax, 100
  @2:
    mov EnemiesTotal1, ax
    seges lodsw
    and ax, ax
    jns @3
    mov ax, 100
  @3:
    mov EnemiesTotal2, ax
    seges lodsw
    mov ItemsTotal, ax
    mov ax, es:[si]
    mov word ptr TileSetNo, ax
    mov ax, es:[si + 2]
    mov word ptr TileSetNo[2], ax
    mov ax, es:[si + 4]
    mov word ptr TileSetNo[4], ax
  end;
  Check := Check xor 1234;
  if ((Check and $FF) <> Level) or (Check div 256 <> Episode) then Fatal(8, Name);
  if TileSetNo = '9.999' then TileSetNo := '999';
  {$I+}
  Close(LevelFile);
  {$I-}
  if IOResult <> 0 then Fatal(8, Name);
  MoveBytes(HeroAnimSets, HeroAnimTab, $58);
  asm
    { shot class of ShotTypes: 0..3 to bits 6..7; 4 (start an actor) stays }
    mov si, offset ShotTypes
    add si, ShotType.Mode
    mov cx, 32
  @Row:
    mov al, [si]
    cmp al, 4
    je @A
    and al, 3
    shl al, 6
    mov [si], al
  @A:
    inc si
    mov al, [si]
    cmp al, 4
    je @B
    and al, 3
    shl al, 6
    mov [si], al
  @B:
    inc si
    mov al, [si]
    cmp al, 4
    je @C
    and al, 3
    shl al, 6
    mov [si], al
  @C:
    inc si
    mov al, [si]
    cmp al, 4
    je @D
    and al, 3
    shl al, 6
    mov [si], al
  @D:
    add si, 17
    dec cx
    jne @Row
    { event definitions 1..126 }
    mov si, offset EventDefs
    add si, 32
    mov cx, 126
    mov dx, 1
    cld
  @Ev: { a boss has 20, 30 or 40 more hit points on difficulties 1..3 }
    mov ah, byte ptr DifficultyLevel
    and ah, ah
    je @E3
    mov al, [si].EventRec.Modifier
    cmp al, mdBoss
    jne @E3
    mov al, [si].EventRec.Hitpoints
    cmp ah, 1
    jne @E1
    add al, 20
    mov [si].EventRec.Hitpoints, al
    jmp @E3
  @E1:
    cmp ah, 2
    jne @E2
    add al, 30
    mov [si].EventRec.Hitpoints, al
    jmp @E3
  @E2:
    cmp ah, 3
    jne @E3
    add al, 40
    mov [si].EventRec.Hitpoints, al
  @E3: { Facing 0 becomes -1 (left), except for wind tiles and the two push-tube tiles }
    mov al, [si].EventRec.Modifier
    cmp al, mdWind
    je @E4
    mov al, [si].EventRec.IntelType
    cmp al, itTubeOpen
    je @E4
    cmp al, itTubeClosed
    je @E4
    mov al, [si].EventRec.Facing
    and al, al
    jne @E4
    dec al
    mov [si].EventRec.Facing, al
  @E4: { enemies: one more hit point on the highest difficulty }
    mov al, byte ptr DifficultyLevel
    cmp al, 3
    jne @E5
    mov al, [si].EventRec.Modifier
    and al, al
    jne @E5
    mov al, [si].EventRec.Hitpoints
    and al, al
    jle @E5
    inc al
    mov [si].EventRec.Hitpoints, al
  @E5: { clear the run-time fields, number the event, make InFront 0 or 80h }
    xor al, al
    mov [si].EventRec.AnimFrame, al
    mov [si].EventRec.AnimTimer, al
    mov [si].EventRec.MoveTimer, al
    mov [si].EventRec.EventNo, dl
    mov al, [si].EventRec.InFront
    and al, al
    je @E6
    mov al, $80
    mov [si].EventRec.InFront, al
  @E6: { itScenery, a block that can be destroyed: animation 128, the size of a block and not visible }
    mov al, [si].EventRec.IntelType
    cmp al, itScenery
    jne @E7
    mov ax, $8080
    mov word ptr [si].EventRec.WalkL, ax
  @E7:
    add si, 32
    inc dl
    dec cx
    je @Done
    jmp @Ev
  @Done:
  end;
end;

{ Loads PANEL.000, a run-length picture 320 pixels wide, into segment 2: rows 0..1Fh the status panel, 28h..2Fh and
  30h..36h digits and letters, from 44C0h on the portraits and weapon pictures. }
procedure LoadPanel;
var
  Unused2: Word; { keeps frame size }
  I, J, Cnt, SegV, OfsV, K: Word; { unused here; keep frame size }
  F: File;
  S: string[3]; { keeps frame size }
begin
  OpenFile('PANEL.000', F);
  ReadRleChunk(F, Mem[segscr[2]:0], $B4C0);
  WeaponIconBank := Ptr(segscr[2], $44C0);
  Close(F);
  if IOResult <> 0 then Fatal(8, 'PANEL.000');
end;

{ Loads the block pictures BLOCKS.nnn of the level's own tile set or else of world N.  The file holds the level palette
  and two sky palettes (run-length chunks of 300h bytes), then four groups of up to 60 blocks: 'ok' and 60 chunks of
  400h bytes, or another two bytes when the group is missing.

  Blocks with BlockFlags 0 are prepared for background drawing: in each group of four pixels, those equal to pixel 0
  become SameAs0.  Blocks with BlockFlags 1 keep all pixels: they are also drawn over or behind sprites, one plane at a
  time.  Blocks 240..255 have no picture of their own; they are the slots of SavedBlockPtr. }
procedure LoadBlocks(N: Integer);
var
  Unused2: Word; { keeps frame size }
  Group, J, Repeats, SegV, OfsV, Block: Word;
  F: File;
  Num: string[3];
  Name: string[12];
begin
  if TileSetNo <> '999' then
    Name := 'BLOCKS.' + TileSetNo
  else
  begin
    Str(N, Num);
    if Length(Num) = 1 then
      Num := '00' + Num
    else if Length(Num) = 2 then
      Num := '0' + Num;
    Name := 'BLOCKS.' + Num;
  end;
  OpenFile(Name, F);
  ReadRleChunk(F, LevelPal, $300);
  ReadRleChunk(F, SkyPal[0], $300);
  ReadRleChunk(F, SkyPal[1], $300);
  Block := 0;
  for Group := 0 to 3 do
  begin
    ReadBlock(F, Num[1], 2);
    Num[0] := #2;
    if Num = 'ok' then
      for J := 0 to 59 do
      begin
        SegV := segscr[Group + 3];
        OfsV := J shl 10;
        BlockPtrs[Block] := Ptr(SegV, OfsV);
        ReadRleChunk(F, BlockPtrs[Block]^, BlockBytes);
        if BlockFlags[Block] = 0 then
        begin
          asm
            push ds
            mov ax, SegV
            mov ds, ax
            mov di, OfsV
            mov cx, $100
            mov dx, 0
          @1:
            mov ah, [di]
            cmp [di + 1], ah
            jne @2
            mov byte ptr [di + 1], SameAs0
            inc dx
          @2:
            cmp [di + 2], ah
            jne @3
            mov byte ptr [di + 2], SameAs0
            inc dx
          @3:
            cmp [di + 3], ah
            jne @4
            mov byte ptr [di + 3], SameAs0
            inc dx
          @4:
            add di, 4
            dec cx
            jne @1
            mov Repeats, dx
            pop ds
          end;
          if Repeats = 0 then BlockFlags[Block] := 1;
        end;
        Inc(Block);
      end;
  end;
  Close(F);
  for Block := $F0 to $FF do
    BlockPtrs[Block] := Ptr(segscr[3], 0);
  if IOResult <> 0 then Fatal(8, Name);
end;

{ True when the video BIOS reports a VGA as the active display. }
function IsVGA: Boolean;
var
  Regs: Registers;
  Ok: Boolean;
begin
  Regs.AH := $1A;
  Regs.AL := 0;
  Intr($10, Regs);
  Ok := False;
  if (Regs.AL = $1A) and (Regs.BL in [7..8]) then Ok := True;
  IsVGA := Ok;
end;

{ Exit procedure: gives back keyboard, timer, sound and memory, and shows the message of a fatal error. }
procedure JazzExit; far;
begin
  NoSound;
  StopTimer;
  RemoveKeys;
  if SoundReady then ShutdownSound;
  SetTextMode;
  for ExitIdx := 1 to 17 do
  begin
    if ExitIdx <= 2 then
      GlobalDosFree(Word(Screens[ExitIdx]))
    else
      GlobalFreePtr(Screens[ExitIdx]);
    FreeSelector(SegCodeAlias[ExitIdx]);
  end;
  if (ExitCode <> 0) and (ErrorAddr <> nil) then
  begin
    ExitProc := SaveExit;
    Fatal(13, '');
  end;
  if FatalHalt then
  begin
    {$I+}
    Writeln;
    Writeln('Press any key to exit.');
    {$I-}
    ReadKey;
  end;
  ExitProc := SaveExit;
end;

{ Heap error handler: every failure is fatal. }
function HeapFunc(Size: Word): Integer; far;
begin
  if Size <> 0 then Fatal(6, '');
end;

{ Loads everything for a level and adjusts the animations to its sprites. Every animation 0..127 gets: FootOfs 31 when 0, at
  most 19 frames, Next 0 when above 127; a frame number above FrameOffCount (no such frame in the files) becomes $FF (nothing
  drawn), otherwise the placement bytes FrameOffX/FrameOffY of that frame are added to the animation's OffX/OffY of the frame
  (columns and pixels, as the draw queue wants them). Animation 128 is one invisible frame ($FE, 8 x 32 pixels, as large as a
  block); the animations of spring events get $FE for their empty frames, so that they can be touched in every frame. }
procedure LoadWorld(Episode, Level: Integer);
var
  Unused2: Word; { keeps frame size }
  I, J: Integer;
  Unused106: string; { keeps frame size }
begin
  WorldNo := Episode;
  if (WorldNo < 0) or (WorldNo > 99) then Fatal(10, 'World');
  LevelNo := Level;
  LoadLevel(WorldNo, LevelNo);
  LoadPanel;
  LoadBlocks(WorldNo);
  FillBytes(FrameWidth, SizeOf(FrameWidth), 0);
  FillBytes(FrameHeight, SizeOf(FrameHeight), 0);
  LoadSprites(WorldNo);
  { frame 254 is as large as a block and not visible; animation 128 shows it }
  FrameWidth[254] := 8;
  FrameHeight[254] := 32;
  with AnimDefs^[128] do
  begin
    Count := 1;
    Frames[0] := $FE;
    Frames[2] := $FE;
    OffX[0] := 0;
    OffY[0] := 0;
    Next := 0;
  end;
  for I := 0 to 127 do
    with AnimDefs^[I] do
    begin
      if FootOfs = 0 then FootOfs := 31;
      if Count > 19 then Count := 19;
      if Next > 127 then Next := 0;
      for J := 0 to 18 do
        if Frames[J] > FrameOffCount then
          Frames[J] := $FF
        else
        begin
          Inc(OffX[J], FrameOffX[Frames[J]]);
          Inc(OffY[J], FrameOffY[Frames[J]]);
        end;
    end;
  { these events can be touched in all frames: empty frames become the invisible one }
  for I := 1 to 126 do
    with EventDefs[I] do
      if (IntelType = itSpring) and (Modifier = mdSpring) then
      begin
        for J := 0 to 18 do
          with AnimDefs^[EventDefs[I].WalkL] do
            if Frames[J] = $FF then Frames[J] := $FE;
        for J := 0 to 18 do
          with AnimDefs^[EventDefs[I].WalkR] do
            if Frames[J] = $FF then Frames[J] := $FE;
      end;
end;

{ State of the hero at the start of a game. }
procedure ResetPlayer;
begin
  CheatUsed := 0;
  FillBytes(WeaponAmmo, $10, 0);
  FastFire := False;
  FireInterval := 10;
  Weapon := 0;
  PlayerScore := 0;
  LivesLeft := 3;
  MaxEnergy := 32;
  PlayerEnergy := 32;
  EnergyShown := 0;
  SpeedBoostTime := 0;
  ShieldOneHit := 0;
  ShieldHits := 0;
  BirdState := 0;
  FlyMode := 0;
end;

{ Program start: hardware checks, command line, memory, keyboard and timer. Command line (a leading - / : \ is ignored,
  case does not matter): PATH=dir (where the configuration files are), VGA, CONFIG / SETUP / C (SetupRequested), the
  debug word LAMEPLAY followed by "w l [m]" (world w, level l; m = MacroMark: missing = ordinary menu, 0 = start the
  level at once on difficulty 1, m > 0 = ask the difficulty, play and record the macro m; see MainMenuLoop) or "B n"
  (bonus stage n, as BonusStart); anything else prints the usage and halts. }
procedure InitJazz;
var
  Unused2: array[1..$AC] of Byte; { keeps frame size }
  I, J: Integer;
  Unused3: array[1..3] of Word; { keeps frame size }
  Year, Month, Day, DayOfWeek: Word;
  L: Longint;
  S: string[80];
  Unused4: Registers; { keeps frame size }
begin
  DirectVideo := True;
  TextAttr := 7;
  {$I+}
  Writeln('Welcome to Jazz Jackrabbit. version 1.3');
  Writeln;
  Writeln('If you have any problems, please run HELPME.EXE for more information.');
  Writeln;
  Writeln('Type JAZZ /? for commandline options.');
  Writeln;
  if not IsVGA or (Test8086 <= 1) then
  begin
    Writeln('To gain the highest speeds possible on the current generation of PC''s');
    Writeln('a standard, register compatible VGA graphics card and at least a 80386');
    Writeln('processor is needed. Sorry');
    Halt(1);
  end;
  UnderWindows := False;
  for J := 1 to EnvCount do
    if Copy(EnvStr(J), 1, 6) = 'windir' then
    begin
      UnderWindows := True;
      Break;
    end;
  if not UnderWindows and (GetWinFlags and $80000000 = 0) then UnderWindows := True;
  if UnderWindows then
  begin
    Writeln('Running under Windows.');
    Writeln('You might experience problems when running Jazz Jackrabbit under Windows');
    Writeln('including slow movement, lower sound or music quality or lockups.');
    Writeln('We strongly recommend loading the game directly from DOS!');
    Writeln;
    Writeln(#7'Press any key to continue');
    ReadKey;
  end
  else if GetWinFlags and $80000000 <> 0 then
    Writeln('Running under DOS protected mode. windows not detected.');
  if GetWinFlags and wf_CPU486 <> 0 then
  begin
    Test8086 := 3;
    if GetWinFlags and wf_80x87 <> 0 then CpuName := '486DX' else CpuName := '486SX';
  end
  else CpuName := '386';
  Writeln(CpuName + ' processor found');
  if not (FileExist('ORDER.0SC') and FileExist('CONTINUE.0SC') and FileExist('STARTUP.0SC') and
    FileExist('INSTRUCT.0SC') and FileExist('MENU.000') and FileExist('ENDING.000') and
    FileExist('MAINCHAR.000') and FileExist('FONTS.000') and FileExist('PANEL.000') and
    FileExist('END.0SC')) then
  begin
    Writeln;
    Writeln('Error! Essential files missing. Please re-install Jazz');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1);
  end;
  GetDate(Year, Month, Day, DayOfWeek);
  if (Month >= 11) or (Month = 1) and (Day < 15) then HolidaySeason := True else HolidaySeason := False;
  DebugMode := False;
  DebugLevel := 0;
  WorldNo := 0;
  LevelNo := 0;
  BonusStart := False;
  SetupRequested := False;
  if ParamCount > 0 then
  begin
    I := 1;
    repeat
      S := ParamStr(I);
      if S[1] in ['-', '/', ':', '\'] then Delete(S, 1, 1);
      for J := 1 to Length(S) do S[J] := UpCase(S[J]);
      if Copy(S, 1, 5) = 'PATH=' then
      begin
        ConfigDir := Copy(S, 6, Length(S));
        if ConfigDir[Length(ConfigDir)] <> '\' then ConfigDir := ConfigDir + '\';
        Writeln('Configuration loaded from : ', ConfigDir);
      end
      else if S = 'VGA' then
      begin
        Writeln('Compatible VGA mode init.');
        UseAltRegs := True;
      end
      else if (S = 'CONFIG') or (S = 'SETUP') or (S = 'C') then
        SetupRequested := True
      else
      begin
        for J := 1 to 8 do S[J] := Chr(Ord(S[J]) - $60 + $20);
        if S = DebugCode then
        begin
          DebugLevel := 2;
          DebugMode := True;
          Writeln('Debug mode on');
          S := ParamStr(I + 1);
          if S[1] in ['B', 'b'] then
          begin
            Val(ParamStr(I + 2), BonusMapNo, J);
            BonusStart := True;
          end
          else
          begin
            Val(ParamStr(I + 1), WorldNo, J);
            Val(ParamStr(I + 2), LevelNo, J);
            BonusMapNo := 0;
          end;
          MacroMark := -1;
          if I + 3 <= ParamCount then Val(ParamStr(I + 3), MacroMark, J);
          I := ParamCount + 1;
        end
        else
        begin
          Writeln('Commandline options:');
          Writeln('/VGA      use different VGA mode');
          Writeln('/PATH=    sets configuration path for CD-rom drives');
          Writeln('/CONFIG   overrides configuration files');
          Writeln('Press any key to return to dos');
          ReadKey;
          Halt(0);
        end;
      end;
      Inc(I);
    until I > ParamCount;
  end;
  Writeln;
  Writeln('Memory available: ', MaxAvail);
  if MaxAvail < 2200000 then
  begin
    Writeln('This program needs at least 2.5 Megabytes of total free memory.');
    Writeln('Please run HELPME.EXE for more information.');
    Writeln;
    Writeln('Please press any key to exit.');
    ReadKey;
    Halt(1);
  end;
  DirectVideo := True;
  Unread01B0 := 0;
  HeapError := @HeapFunc;
  for J := 1 to 17 do
  begin
    if J <= 2 then
    begin
      L := GlobalDosAlloc($10000);
      Screens[J] := Ptr(Word(L), 0);
      Inc(MemAllocated, $10000);
    end
    else if J <= 5 then
    begin
      Screens[J] := GlobalAllocPtr(0, $10000);
      Inc(MemAllocated, $10000);
    end
    else
    begin
      Screens[J] := GlobalAllocPtr(0, $FA00);
      Inc(MemAllocated, $FA00);
    end;
    segscr[J] := Seg(Screens[J]^);
    SegCodeAlias[J] := AllocDStoCSAlias(segscr[J]);
  end;
  EventSpawned := Ptr(segscr[2], $BA00);
  ScratchSeg := segscr[1];
  FirstBlockSeg := segscr[3];
  Writeln(MemAllocated div 1024, ' Kb memory alloc= OK');
  Writeln;
  {$I-}
  InstallKeys;
  SaveExit := ExitProc;
  ExitProc := @JazzExit;
  ResetPlayer;
  LevelResult := 0;
  StartTimer($46);
end;

{ Level start: loads the world, derives the palettes of the theme (LevelTheme) and the colour-cycling tables, reloads
  the music and sounds of the level, clears the actor, shot and effect lists, shows the approach to a new planet, sets
  up the split screen and the panel, places hero and window and starts the fade-in. }
procedure StartLevel;
var
  Unused2, Unused4, Unused6: Word; { keep frame size }
  J, I: Integer;
begin
  LoadWorld(WorldNo, LevelNo);
  if (ColorAnimOn = 0) and (LevelTheme = ThemeSkyGradient) then
    for I := 0 to 50 do { fixed gradient }
    begin
      LevelPal[I + FirstShade] := SkyPal[0][I * 2];
      LevelPal[$FF - I] := SkyPal[0][I * 2 + 1];
    end;
  { sky table: each of the three parts ends with the first colour of the next }
  SkyPal[0][255] := SkyPal[1][0];
  SkyPal[1][255] := SkyPal[0][0];
  SkyPal[2] := SkyPal[0];
  { no water (9999 in the file): a line below the level; WaterShadeRow = first ScrollY that shows water }
  if WaterLevel > $7FF then WaterLevel := $8A6;
  if WaterLevel > ViewRows then WaterShadeRow := WaterLevel - ViewRows else WaterShadeRow := 0;
  WaterBase := WaterLevel;
  WaterBaseInit := WaterLevel;
  BasePal := LevelPal;
  FillBytes(RowShade, $7FF, SkyColor);
  if LevelTheme = ThemePlain then
    asm { clear bit 15 of the MapCells words at TileMapRaw^ }
      les di, TileMapRaw
      mov cx, MapCells
    @1:
      mov ax, es:[di]
      and ah, $7F
      mov es:[di], ax
      add di, 2
      dec cx
      jne @1
    end
  else if LevelTheme = ThemeSkyGradient then
    for I := 0 to $7FF do RowShade[I] := I shr 1 mod ShadeCount + FirstShade
  else if LevelTheme in [ThemeBlueWater..ThemeYellowWater, ThemeDeepWater] then
  begin
    for I := 0 to WaterShadeRow do RowShade[I] := I shr 1 mod ShadeCount + FirstShade;
    for I := WaterShadeRow to $7FF do RowShade[I] := SkyColor;
    { sky table below the water line: one colour, as that of SkyColor }
    if WaterShadeRow div 3 > $1FF then
    begin
      LevelPal[127] := SkyPal[2][WaterShadeRow div 3 - $1FF];
      for I := WaterShadeRow div 3 - $1FF to $FF do SkyPal[2][I] := LevelPal[127];
    end
    else if WaterShadeRow div 3 > $FF then
    begin
      LevelPal[127] := SkyPal[1][WaterShadeRow div 3 - $FF];
      for I := WaterShadeRow div 3 - $FF to $FF do SkyPal[1][I] := LevelPal[127];
      for I := 0 to $FF do SkyPal[1][I] := LevelPal[127]; { SkyPal[1] again, as in the original }
    end
    else
    begin
      LevelPal[127] := SkyPal[0][WaterShadeRow div 3 and $FF];
      for I := WaterShadeRow div 3 to $FF do SkyPal[0][I] := LevelPal[127];
      for I := 0 to $FF do SkyPal[1][I] := LevelPal[127];
      for I := 0 to $FF do SkyPal[2][I] := LevelPal[127];
    end;
    { colours 80h..FFh: 0..7Fh as seen under water }
    if LevelTheme = ThemeBlueWater then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := BasePal[I].R shr 1;
          G := BasePal[I].G shr 1 + 8;
          B := BasePal[I].B - BasePal[I].B shr 2;
          if B > $3F then B := $3F;
        end
    else if LevelTheme = ThemeDeepWater then
    begin
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := BasePal[I].R shr 1;
          G := BasePal[I].G shr 1 + 8;
          B := BasePal[I].B - BasePal[I].B shr 2;
          if B > $3F then B := $3F;
        end;
      LevelPal[255].R := 0;
      LevelPal[255].G := 0;
      LevelPal[255].B := $3F;
    end
    else if LevelTheme = ThemeGreenWater then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := BasePal[I].R shr 2 + 0;
        LevelPal[I + $80].G := BasePal[I].G * 2 shr 2 + 30;
        LevelPal[I + $80].B := BasePal[I].B * 2 shr 2 + 10;
      end
    else if LevelTheme = ThemeNegativeWater then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := $17 - BasePal[I].R shr 2;
        LevelPal[I + $80].G := $2B - BasePal[I].G shr 1;
        LevelPal[I + $80].B := $21 - BasePal[I].B shr 1;
      end
    else if LevelTheme = ThemeVioletWater then
      for I := 0 to $7F do
      begin
        LevelPal[I + $80].R := BasePal[I].R * 3 shr 2 + $0F;
        LevelPal[I + $80].G := BasePal[I].G * 2 div 3;
        LevelPal[I + $80].B := BasePal[I].B * 3 shr 2 + $0F;
      end
    else if LevelTheme = ThemeYellowWater then
      for I := 0 to $7F do
        with LevelPal[I + $80] do
        begin
          R := BasePal[I].R + BasePal[I].R shr 2;
          if R > $3F then R := $3F;
          G := BasePal[I].G + BasePal[I].G shr 2;
          if G > $3F then G := $3F;
          B := BasePal[I].B shr 2;
        end
    else if LevelTheme = ThemePatternSky then { never true here: clears bit 15 as for ThemePlain }
      asm
        les di, TileMapRaw
        mov cx, MapCells
      @1:
        mov ax, es:[di]
        and ah, $7F
        mov es:[di], ax
        add di, 2
        dec cx
        jne @1
      end;
  end;
  { colour cycling: step I of the rings 70h..73h, 74h..7Bh and 7Ch..7Eh; in water themes also of F0h..FEh }
  for I := 0 to 7 do
    for J := 0 to 3 do
      CyclePal[I * 16 + J] := LevelPal[(I + 4 - J) and 3 + $70];
  for I := 0 to 7 do
    for J := 0 to 7 do
      CyclePal[I * 16 + 4 + J] := LevelPal[$7B - (I + 8 - J) and 7];
  for I := 0 to 7 do
    for J := 0 to 2 do
      CyclePal[I * 16 + $0C + J] := LevelPal[(I + 3 - J) mod 3 + $7C];
  if LevelTheme in [ThemeBlueWater..ThemeYellowWater, ThemeDeepWater] then
  begin
    for I := 0 to 7 do
      for J := 0 to 3 do
        CyclePal[I * 16 + $80 + J] := LevelPal[(I + 4 - J) and 3 + $F0];
    for I := 0 to 7 do
      for J := 0 to 7 do
        CyclePal[I * 16 + $80 + 4 + J] := LevelPal[$FB - (I + 8 - J) and 7];
    for I := 0 to 7 do
      for J := 0 to 2 do
        CyclePal[I * 16 + $80 + $0C + J] := LevelPal[(I + 3 - J) mod 3 + $FC];
  end;
  if SoundReady then
  begin
    if SongPlaying then
    begin
      StopSound;
      SongPlaying := False;
    end;
    FreeSfx;
    FreeSong;
    if GetDriverMode = 2 then
    begin
      LoadSong(LevelSongName);
      LoadSfx;
    end
    else
    begin
      LoadSfx;
      LoadSong(LevelSongName);
    end;
  end;
  FillBytes(ActorUsed, SizeOf(ActorUsed), 0);
  SpanLast0 := -1;
  SpanLast1 := -1;
  FillBytes(DrawQueue, SizeOf(DrawQueue), 0);
  FillBytes(EventSpawned^, MapCells, 0);
  FillBytes(ShotTab, SizeOf(ShotTab), 0);
  FillBytes(SparkAnim, SizeOf(SparkAnim), 0);
  FillBytes(SparkFrame, SizeOf(SparkFrame), 0);
  FillBytes(SavedBlockUsed, SizeOf(SavedBlockUsed), 0);
  FillBytes(FxSlots, SizeOf(FxSlots), 0);
  DrawQueueLen := 0;
  DeathTimer := 0;
  PlayerEnergy := 32;
  EnergyShown := 0;
  InvincibleTime := 0;
  SpeedBoostTime := 0;
  FlyMode := 0;
  if (LastWorld <> WorldNo) and (not DebugMode) and (MacroNo = 0) then
  begin
    Inc(WorldCount);
    SaveSpriteVideo;
    ShowApproach(WorldNo);
    SetModeX;
    FillBytes(FadePal, $300, $3F);
    RestoreSpriteVideo;
  end
  else
  begin
    if LastWorld <> WorldNo then Inc(WorldCount);
    WaitRetrace;
    FillBytes(FadePal, $300, 0);
    Palette(FadePal[0]);
  end;
  MoveBytes(LevelPal, CurPal, $300);
  StartFade(@CurPal, @FadePal, $3F);
  SetSplitScreen;
  PageBaseOfs := FirstPage;
  SetPage(2);
  SelectAllPlanes;
  I := BlitToPlanes(sseg, 0, 0, 4 * RowBytes, $1F, 0);
  SelectAllPlanes;
  { one-byte constants for the draw code, in the unseen columns 80..83 of the panel, and its last row }
  Mem[SegA000:$50] := 2;
  Mem[SegA000:$51] := $1F;
  Mem[SegA000:$52] := $20;
  Mem[SegA000:$53] := $30;
  Mem[SegA000:$A4] := $80;
  FillBytes(Mem[SegA000:32 * RowBytes], RowBytes, $1F1F);
  for J := 0 to $27 do
    I := BlitToPlanes(sseg, J * 8, $28, J * 8 + 8, $2F, J * 16 + PanelGlyphVideo);
  for J := 0 to 11 do
    I := BlitToPlanes(sseg, J * 8 + 8, $30, J * 8 + $10, $36, J * 16 + (PanelGlyphVideo + 40 * 16));
  UnusedGameWord := 0;
  ShieldOneHit := 0;
  ScrollCol := PlayerStartX;
  ScrollX := PlayerStartX * 4;
  if PlayerStartY < $4E then ScrollY := 0 else ScrollY := PlayerStartY - $4E;
  PlayerCol := PlayerStartX;
  PlayerX := PlayerCol * 4;
  PlayerY := PlayerStartY;
  CheckpointCamX := ScrollX;
  CheckpointCamY := ScrollY;
  CheckpointX := PlayerX;
  CheckpointY := PlayerY;
  TimeLeft := TimeLimit;
  RedrawBackground(True);
  ScrollDirty := True;
  AnimateLevelPalette;
  StartFade(@CurPal, @FadePal, $1F);
end;

end.
