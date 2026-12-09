unit Backgrnd;
{ Level background: palette animation, full redraw and (BACKGRND.OBJ) the strips drawn at the edges of the window when
  it scrolls (provisional unit name).

  Window and ring.  The playfield is a window of 81 byte columns by 167 rows.  Its top left corner, level pixel
  (ScrollX, ScrollY), is at PageBaseOfs, which runs from FirstPage to RingLast; scrolling moves PageBaseOfs, so only
  the strip that comes into view is drawn.  Three pages of PageBytes follow each other in a ring: the two display
  pages (PageBaseOfs and PageBaseOfs + PageBytes, shown alternately) and a clean copy of the background without
  sprites (PageBaseOfs + 2 * PageBytes).  The background is always drawn into all three.

  Blocks.  A block is 32 x 32 pixels stored row by row.  Pixel 0 of each group of four is written to all planes, and
  LoadBlocks has replaced pixels 1..3 of the same colour by SameAs0, which is skipped.  Pixel SkyColor is the sky;
  bit 15 of the map word turns it into BlackColor. }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

const
  { LevelTheme.  The shipped levels use 0, 2, 6, 8, 9 and 10. }
  ThemePlain = 0;
  ThemeDarkBlocks = 1;       { map words with bit 15: no sky }
  ThemeSkyGradient = 2;      { sky of 100 colours, loaded from a table of 768 as the window scrolls }
  ThemeBlueWater = 3;        { 3..7, 11: colours 80h..FFh are the under-water version of 0..7Fh }
  ThemeGreenWater = 4;
  ThemeNegativeWater = 5;
  ThemeVioletWater = 6;
  ThemeYellowWater = 7;
  ThemePatternSky = 8;       { 8..10: backgrounds made of colour cycling }
  ThemeDiagonalSky = 9;
  ThemeCyclingSky = 10;
  ThemeDeepWater = 11;       { as ThemeBlueWater, darker with depth }

  SameAs0 = $FF;             { block pixels: see above }
  SkyColor = $7F;
  BlackColor = $1F;
  FirstShade = $9C;          { sky gradient: colours 9Ch..FFh }
  ShadeCount = 100;

procedure AnimateLevelPalette;
procedure RedrawBackground(PalBefore: Boolean);
procedure RightStripDark;
procedure LeftStripDark;
procedure TopStripDark;
procedure BottomStripDark;
procedure RightStripPlain;
procedure LeftStripPlain;
procedure TopStripPlain;
procedure BottomStripPlain;
procedure RightStripGradient;
procedure LeftStripGradient;
procedure TopStripGradient;
procedure BottomStripGradient;
procedure RightStripWater;
procedure LeftStripWater;
procedure TopStripWater;
procedure BottomStripWater;

var
  CycleStep: Byte;
  { work variables of the strip code }
  StripBlockX, StripMapCol, StripPixelOfs, StripMapRowOfs: Word;
  StripPass, StripDest, StripShadeRow, StripWaterRows, StripWaterStart: Word;
  StripLeft: Byte;

implementation

uses Vga, Globals, Scenes;

{ Palette animation, once per frame (nothing when ColorAnimOn is 0, or when Test8086 = 2 at detail level 0): first the colours
  of the theme, then in every second frame (FrameParity <> 0) the cycling colours 70h..7Eh and, in water themes with water in
  the window, F0h..FEh. Colours go to CurPal and, unless a fade is running, which loads the DAC itself, straight to the DAC.
  The two loops of each load (ColorAnimSlow) write the same values. T = GameTick (+1 per frame), BasePal = the level palette
  as loaded, all colours are 6-bit DAC values:
  ThemeDeepWater: with d = ScrollY - WaterLevel >= 0 (nothing otherwise): Light = 255 - d div 2 (0 when d > 510); colours
  80h..EFh := BasePal * Light / 256, colour FFh := (0, 0, 63 * Light / 256) (a blue that darkens with depth).
  ThemeSkyGradient (only when ScrollDirty or a fade is on): colours 9Ch..FFh (100) := entries Row div 3 .. + 99 of the sky
  table SkyPal[0], Row = max(0, ScrollY - 10), starting at colour RowShade[Row] and wrapping from FFh to 9Ch. A pixel row r of
  the level has the colour 9Ch + (r div 2) mod 100 (RowShade), so the sky entry at window row d is Row div 3 + d div 2: the
  sky moves 2 rows when the level moves 3, a parallax of 2/3.
  ThemePatternSky: colours 80h..BFh, an 8 x 8 pattern: CurPal[80h + 8 ((n + ScrollY div 4) and 7) + ((m + ScrollX div 4) and
  7)] := BasePal[80h + m + 8 n] (the pattern shifts by one colour per 4 pixels of scrolling, torus-like); colours C0h..DFh
  (32) cycle: CurPal[C0h + k] := BasePal[C0h + (T + k) and 1Fh].
  ThemeDiagonalSky: colours 80h..9Fh: CurPal[80h + ((ScrollX div 2 + k + ScrollY) and 1Fh)] := BasePal[80h + k] (diagonal
  bands, one colour per 2 pixels of horizontal and 1 of vertical scrolling); colours A0h..BFh and C0h..DFh cycle like the C0h
  ring above (A0h + (T + k) and 1Fh in its own range), one colour per frame.
  ThemeCyclingSky: the same two cycles, and colours 80h..9Fh cycle as well: CurPal[80h + k] := BasePal[80h + (T + k) and 1Fh].
  The other themes have no animation of their own.
  Cycling rings, every second frame: CycleStep advances by $10 (colours of CyclePal) and wraps from $70 to 0 (8 phases, so a
  ring moves once per 2 frames). The phase table (built by LoadLevel) rotates the 4 colours 70h..73h, the 8 colours 74h..7Bh
  and the 3 colours 7Ch..7Eh by one place per phase, the 3-ring too (8 phases are not a multiple of 3, so it jumps back at the
  wrap from phase 7 to 0). F0h..FEh the same, from the same CyclePal rows + 80h, when ScrollY + 167 >= WaterLevel. }
procedure AnimateLevelPalette;
type
  PalBytes = array[0..767] of Byte;
var
  PalOfs, CycleOfs: Word;
  Color: Byte;
  M, N: Word; { sky gradient: sizes of the two parts in bytes; else counters and byte offset in CurPal }
  Row, Light: Integer;
  Spare: Word; { keeps frame size }
  FromOfs, ToOfs: Word;
begin
  if (ColorAnimOn = 0) or ((Test8086 = 2) and (DetailLevel = 0)) then Exit;
  if LevelTheme = ThemeDeepWater then
  begin { below the water line: colours 80h..EFh times Light / 256; FFh blue, darkening likewise }
    Light := ScrollY - WaterLevel;
    if Light >= 0 then
    begin
      if Light > 510 then Light := 0 else Light := 255 - Light shr 1;
      FromOfs := Ofs(LevelPal[128]);
      ToOfs := Ofs(CurPal[128]);
      if not FadeOn then
        asm
          cld
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dx
          mov di, FromOfs
          mov si, ToOfs
          mov cx, 150h
          xor ah, ah
        @loop:
          mov al, [di]
          mul byte ptr Light
          shr ax, 8
          mov [si], al
          out dx, al
          inc si
          inc di
          dec cx
          jne @loop
          mov dx, 3C8h
          mov al, 0FFh
          out dx, al
          inc dx
          xor ax, ax
          out dx, al
          mov si, ToOfs
          xor ax, ax
          out dx, al
          mov al, 3Fh
          mul byte ptr Light
          shr ax, 8
          mov [si + 2FFh], al    { colour FFh of CurPal would be at +17Fh }
          out dx, al
        end
      else
        asm
          cld
          mov di, FromOfs
          mov si, ToOfs
          mov cx, 150h
          xor ah, ah
        @loop:
          mov al, [di]
          mul byte ptr Light
          shr ax, 8
          mov [si], al
          inc si
          inc di
          dec cx
          jne @loop
          mov al, 3Fh
          mul byte ptr Light
          shr ax, 8
          mov si, ToOfs
          mov [si + 2FFh], al
        end;
    end;
  end
  else if (ScrollDirty or FadeOn) and (LevelTheme = ThemeSkyGradient) then
  begin
    { Colours 9Ch..FFh := 100 entries of the sky table from entry Row / 3 on, rotated so that the first one is the
      colour with which row Row of the level is drawn (RowShade). }
    Row := ScrollY - 10;
    if Row < 0 then Row := 0;
    PalOfs := Ofs(SkyPal[0][Row div 3]);
    Color := RowShade[Row];
    M := 256 * 3 - Color * 2 - Color;
    N := ShadeCount * 3 - M;
    if not FadeOn then
      asm
        cld
        mov cx, M
        mov si, PalOfs
        mov dx, 3C8h
        mov al, Color
        out dx, al
        inc dl
        jcxz @mid
        cmp ColorAnimSlow, 1
        jne @fast1
      @slow1:
        lodsb
        out dx, al
        loop @slow1
        jmp @mid
      @fast1:
        outsb
        loop @fast1
      @mid:
        mov cx, N
        dec dl
        mov al, FirstShade
        out dx, al
        inc dl
        jcxz @done
        cmp ColorAnimSlow, 1
        jne @fast2
      @slow2:
        lodsb
        out dx, al
        loop @slow2
        jmp @done
      @fast2:
        outsb
        loop @fast2
      @done:
      end;
    MoveBytes(Mem[DSeg:PalOfs], PalBytes(CurPal)[Color * 3], M);
    MoveBytes(Mem[DSeg:PalOfs + M], CurPal[FirstShade], N);
  end
  else
  begin
    if LevelTheme = ThemePatternSky then
    begin { colours 80h..BFh: an 8 x 8 pattern that moves with the window; C0h..DFh cycle }
      PalOfs := Ofs(CurPal[128]);
      for M := 0 to 7 do
        for N := 0 to 7 do
          Move(BasePal[M + $80 + N shl 3],
            PalBytes(CurPal)[(((N + ScrollY shr 2) and 7) * 8 + ((ScrollX shr 2 + M) and 7)) * 3 + $180], 3);
      Color := (GameTick and $1F) + $C0;
      N := $240;
      for M := 0 to 31 do
      begin
        Move(BasePal[Color], PalBytes(CurPal)[N], 3);
        Inc(Color);
        Inc(N, 3);
        if Color > $DF then Color := $C0;
      end;
      if not FadeOn then
        asm
          mov si, PalOfs
          mov cx, 120h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @fast
        @slow:
          lodsb
          out dx, al
          loop @slow
          jmp @done
        @fast:
          outsb
          loop @fast
        @done:
        end;
    end;
    if LevelTheme = ThemeDiagonalSky then
    begin { colours 80h..9Fh: diagonal bands that move with the window }
      PalOfs := Ofs(CurPal[128]);
      for M := 0 to 31 do
        Move(BasePal[M + $80], PalBytes(CurPal)[((ScrollX shr 1 + M + ScrollY) and $1F) * 3 + $180], 3);
      if not FadeOn then
        asm
          mov si, PalOfs
          mov cx, 60h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @fast
        @slow:
          lodsb
          out dx, al
          loop @slow
          jmp @done
        @fast:
          outsb
          loop @fast
        @done:
        end;
    end;
    case LevelTheme of
      ThemeDiagonalSky..ThemeCyclingSky:
    begin { colours A0h..BFh and C0h..DFh cycle }
      PalOfs := Ofs(CurPal[160]);
      Color := (GameTick and $1F) + $C0;
      N := $240;
      for M := 0 to 31 do
      begin
        Move(BasePal[Color], PalBytes(CurPal)[N], 3);
        Inc(Color);
        Inc(N, 3);
        if Color > $DF then Color := $C0;
      end;
      Color := (GameTick and $1F) + $A0;
      N := $1E0;
      for M := 0 to 31 do
      begin
        Move(BasePal[Color], PalBytes(CurPal)[N], 3);
        Inc(Color);
        Inc(N, 3);
        if Color > $BF then Color := $A0;
      end;
      if not FadeOn then
        asm
          mov si, PalOfs
          mov cx, 0C0h
          mov dx, 3C8h
          mov al, 0A0h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @fast
        @slow:
          lodsb
          out dx, al
          loop @slow
          jmp @done
        @fast:
          outsb
          loop @fast
        @done:
        end;
    end;
    end;
    if LevelTheme = ThemeCyclingSky then
    begin { colours 80h..9Fh cycle }
      PalOfs := Ofs(CurPal[128]);
      Color := (GameTick and $1F) + $80;
      N := $180;
      for M := 0 to 31 do
      begin
        Move(BasePal[Color], PalBytes(CurPal)[N], 3);
        Inc(Color);
        Inc(N, 3);
        if Color > $9F then Color := $80;
      end;
      if not FadeOn then
        asm
          mov si, PalOfs
          mov cx, 60h
          mov dx, 3C8h
          mov al, 80h
          out dx, al
          inc dl
          cmp ColorAnimSlow, 1
          jne @fast
        @slow:
          lodsb
          out dx, al
          loop @slow
          jmp @done
        @fast:
          outsb
          loop @fast
        @done:
        end;
    end;
  end;
  if FrameParity <> 0 then
  begin
    Inc(CycleStep, $10);
    if CycleStep > $70 then CycleStep := 0;
    CycleOfs := Ofs(CyclePal[CycleStep]);
    if not FadeOn then
      asm
        mov dx, 3C8h
        mov cx, 2Dh
        mov si, CycleOfs
        mov al, 70h
        out dx, al
        inc dx
        cmp ColorAnimSlow, 1
        jne @fast
      @slow:
        lodsb
        out dx, al
        loop @slow
        jmp @done
      @fast:
        outsb
        loop @fast
      @done:
      end;
    MoveBytes(Mem[DSeg:CycleOfs], CurPal[112], $2D);
    if ((LevelTheme >= ThemeBlueWater) and (LevelTheme < ThemePatternSky)) or (LevelTheme = ThemeDeepWater) then
      if ScrollY + $A7 >= WaterLevel then
      begin
        CycleOfs := Ofs(CyclePal[CycleStep + $80]);
        if not FadeOn then
          asm
            mov dx, 3C8h
            mov cx, 2Dh
            mov si, CycleOfs
            mov al, 0F0h
            out dx, al
            inc dx
            cmp ColorAnimSlow, 1
            jne @fast
          @slow:
            lodsb
            out dx, al
            loop @slow
            jmp @done
          @fast:
            outsb
            loop @fast
          @done:
          end;
        MoveBytes(Mem[DSeg:CycleOfs], CurPal[240], $2D);
      end;
  end;
end;

{ Draws the whole background window, row by row and in each row plane by plane.  Rows below the water line get the
  upper half of the palette (colour + 80h).  PalBefore is not used. }
procedure DrawBackgroundWater(PalBefore: Boolean);
var
  Row, MapRowOfs, PixelOfs, MapCol, BlockX, SavedBlockSeg: Word; { SavedBlockSeg is not used }
  Shade: Byte;
  SavedBase: Word;
  Map: Pointer;
  WaterBit: Byte;
begin
  SavedBlockSeg := FirstBlockSeg;
  SavedBase := PageBaseOfs;
  SetStartAddrSync(PageBaseOfs);
  ScrollDirty := True;
  Map := TileMapRaw;
  for Row := 0 to 166 do
  begin
    PixelOfs := ((ScrollY + Row) and 31) shl 5;
    MapRowOfs := ((ScrollY + Row) shr 5) shl 1;
    Shade := RowShade[ScrollY + Row];
    if WaterLevel <= ScrollY + Row then WaterBit := $80 else WaterBit := 0;
    for StripPlaneNo := 0 to 3 do
    begin
      if StripPlaneNo = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, StripPlaneNo
          shl al, cl
          out dx, al
        end;
      MapCol := ScrollCol shr 3;
      BlockX := (ScrollCol and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, PageBaseOfs
        mov ch, WaterBit
        mov cl, RowBytes
        lds si, Map
        mov ax, MapCol
        shl ax, 7
        add ax, MapRowOfs
        add si, ax
        lodsw                  { ax = map word }
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, BlockX
        add bx, PixelOfs
      @loop:
        cmp BlockX, 28         { next block? }
        jle @pix
        mov BlockX, 0
        inc MapCol
        pop ds
        lds si, Map
        mov ax, MapCol
        shl ax, 7
        add ax, MapRowOfs
        add si, ax
        lodsw                  { ax = map word }
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, PixelOfs
      @pix:
        mov al, [bx]
        cmp al, SameAs0
        je @skip
        cmp al, SkyColor
        jne @put
        test ah, 80h
        je @put
        mov al, BlackColor
      @put:
        add al, ch
        cmp di, RingLast
        jle @store
        sub di, PageBytes
      @store:
        mov es:[di], al
        mov es:[di + PageBytes], al
        mov es:[di + 2 * PageBytes], al
      @skip:
        add BlockX, 4
        add bx, 4
        inc di
        dec cl
        jne @loop
        pop ds
        pop ds
      end;
      Inc(PixelOfs);
    end;
    Inc(PageBaseOfs, RowBytes);
  end;
  PageBaseOfs := SavedBase;
end;

{ As DrawBackgroundWater, without water: sky pixels get the gradient colour of their level row (RowShade; SkyColor
  itself in themes without a gradient).  Animates the palette before (PalBefore) or after it. }
procedure DrawBackgroundGradient(PalBefore: Boolean);
var
  Row, MapRowOfs, PixelOfs, MapCol, BlockX, SavedBlockSeg: Word; { SavedBlockSeg is not used }
  Shade: Byte;
  SavedBase: Word;
  Map: Pointer;
  WaterBit: Byte;
begin
  Map := TileMapRaw;
  SavedBlockSeg := FirstBlockSeg;
  SavedBase := PageBaseOfs;
  SetStartAddrSync(PageBaseOfs);
  ScrollDirty := True;
  if PalBefore then AnimateLevelPalette;
  for Row := 0 to 166 do
  begin
    PixelOfs := ((ScrollY + Row) and 31) shl 5;
    MapRowOfs := ((ScrollY + Row) shr 5) shl 1;
    Shade := RowShade[ScrollY + Row];
    for StripPlaneNo := 0 to 3 do
    begin
      if StripPlaneNo = 0 then
        asm
          mov dx, 3C5h
          mov al, 0Fh
          out dx, al
        end
      else
        asm
          mov dx, 3C5h
          mov al, 1
          mov cx, StripPlaneNo
          shl al, cl
          out dx, al
        end;
      MapCol := ScrollCol shr 3;
      BlockX := (ScrollCol and 7) shl 2;
      asm
        push ds
        mov ax, SegA000
        mov es, ax
        mov di, PageBaseOfs
        mov ch, Shade
        mov cl, RowBytes
        lds si, Map
        mov ax, MapCol
        shl ax, 7
        add ax, MapRowOfs
        add si, ax
        lodsw                  { ax = map word }
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, BlockX
        add bx, PixelOfs
      @loop:
        cmp BlockX, 28         { next block? }
        jle @pix
        mov BlockX, 0
        inc MapCol
        pop ds
        lds si, Map
        mov ax, MapCol
        shl ax, 7
        add ax, MapRowOfs
        add si, ax
        lodsw                  { ax = map word }
        push ds
        xor bh, bh
        mov bl, al
        shl bx, 2
        mov dx, seg @Data
        mov ds, dx
        add bx, offset BlockPtrs
        mov dx, word ptr [bx + 2]
        mov bx, word ptr [bx]
        mov ds, dx
        add bx, PixelOfs
      @pix:
        mov al, [bx]
        cmp al, SameAs0
        je @skip
        cmp al, SkyColor
        jne @put
        mov al, ch
        test ah, 80h
        je @put
        mov al, BlackColor
      @put:
        cmp di, RingLast
        jle @store
        sub di, PageBytes
      @store:
        mov es:[di], al
        mov es:[di + PageBytes], al
        mov es:[di + 2 * PageBytes], al
      @skip:
        add BlockX, 4
        add bx, 4
        inc di
        dec cl
        jne @loop
        pop ds
        pop ds
      end;
      Inc(PixelOfs);
    end;
    Inc(PageBaseOfs, RowBytes);
  end;
  PageBaseOfs := SavedBase;
  if not PalBefore then AnimateLevelPalette;
end;

{ Draws the whole background; WaterShadeRow is the first ScrollY with water in the window. }
procedure RedrawBackground(PalBefore: Boolean);
begin
  if ScrollY >= WaterShadeRow then DrawBackgroundWater(PalBefore) else DrawBackgroundGradient(PalBefore);
end;

{$L BACKGRND.OBJ}
procedure RightStripDark; external;
procedure LeftStripDark; external;
procedure TopStripDark; external;
procedure BottomStripDark; external;
procedure RightStripPlain; external;
procedure LeftStripPlain; external;
procedure TopStripPlain; external;
procedure BottomStripPlain; external;
procedure RightStripGradient; external;
procedure LeftStripGradient; external;
procedure TopStripGradient; external;
procedure BottomStripGradient; external;
procedure RightStripWater; external;
procedure LeftStripWater; external;
procedure TopStripWater; external;
procedure BottomStripWater; external;

begin
  CycleStep := 0;
  asm
    jmp @1
    db 'fucking rejects'
  @1:
  end;
end.
