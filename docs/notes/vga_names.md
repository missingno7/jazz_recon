# LBM.EXE VGA29 names transferred to JAZZ.EXE (worker vga_names)

Source: `assets/universal game editor/LBM.EXE` (TP 7.0 real mode, TDInfo symbols, unit VGA29: Palette 0087:0000,
SetPage 0087:0030, FileExist 0087:004F, SetUpMode 0087:00D6; load image offset = paragraph*16 after the 0x1A0-byte
header). Target: `JAZZ.EXE` (all code segments scanned for port 3C4/3C8/3C9/3CE/3D4/3DA, INT 10h, `mov ax,13h`,
Assign/Reset/IOResult/Close sequences). Table: `research/data/lbm_jazz_pairs.csv`. Similarity = difflib ratio over
instructions with immediates/displacements/memory operands zeroed (`build/workers/vga_names/pairs.py`).

## Result

| LBM routine | Jazz | Grade | Evidence |
|---|---|---|---|
| Palette(var) | 6:2766 | XBIN, STRONG | prologue `push bp; mov bp,sp; push ds`, `lds si,[bp+6]`, wait `in al,dx; test al,8; je` (same polarity), `mov dl,0C8h; xor al,al; out dx,al`, `inc dl`, `pop ds; leave; retf 4`; Jazz: port 3DAh literal (LBM reads [crtc]+6), 768-iteration `lodsb/out` (LBM 256 x 3 unrolled), plus copy of 0x180 words to the shadow palette at [DS:62F8]. ratio 0.61 |
| SetPage(Byte) | 6:2794 | XBIN, STRONG | `mov al,[bp+6]; xor ah,ah; mov di,ax; shl di,1; mov ax,[di+tab]` + store + `leave; retf 2`, ratio 0.80. LBM stores page (Word) first then sseg; Jazz stores sseg then page (Byte). The two routines are adjacent in both binaries (Palette, SetPage) |
| FileExist(name) | 6:3C84 | PROV | Assign, Reset(f,1), Close, IOResult on a local 128-byte file record, Boolean in AL, retf 4; differs (const string by reference, FileMode:=0 at DS:1652, `Name<>''` test, no LoadResult, Close unconditional), ratio 0.43. No `enter 184h` twin exists anywhere in Jazz (searched `enter 0x182/0x184`) |
| SetUpMode(num) | 1:2D70..2E3F inside 1:2500 | PROV (fragment) | `for t:=1 to n do begin screen[t]:=alloc; segscr[t]:=Seg(screen[t]^) end`: LBM 0087:0144-0175 vs Jazz 1:2D78-2E3F, body `mov di,i; shl di,2; store ax,dx; ...; les di,[di+screen]; mov ax,es; mov di,i; shl di,1; mov [di+segscr],ax` shape-identical (Jazz uses GlobalAlloc via KERNEL.@184 / 1:3F30 and 17 pages; LBM clamps num to 0..6). INT 10h AX=13h exists in Jazz only at 7:3919 (WEAK, motif only) |
| LoadLBM, Help | none | ABSENT | LBM tool code |

No Mode-X routine of Jazz (seg 3/4/5/7 3C4h/3CEh sequences) has an LBM counterpart: LBM VGA29 is mode 13h only
(no 3C4h/3CEh/3D4h writes at all). The Jazz unit holding Palette/SetPage (seg 6 about 2380-2CDC, init 6:2CB1) is a
different, much larger VGA unit; no `unit` is set on the rows.

## Variables (same role by code, DS offsets)

| LBM (seg 0206) | Jazz DS | Evidence |
|---|---|---|
| page 2808 (Word) | 5AF6 (Byte) | only written by SetPage |
| sseg 2810 | 5AF4 | written by SetPage from segscr[page]; also 3:0519; loaded into ES as destination segment |
| segscr 1B74 | 5ACA | table read by SetPage; Jazz fills it at 1:2E1B exactly like LBM 0087:016F |
| screen 1B5C (elem 1; base 1B58) | 5A78 base | pointer table written at 1:2DF5 etc. (elem i at base+4i) |
| crtc 0002 | none | Jazz hard-codes 3DAh/3D4h |

Observation (HYPOTHESIS): after the palette loop Jazz Palette executes `mov si,6; mov cx,180h; rep movsw` which copies
from DS:0006 of the caller's segment into [62F8]; likely an author slip (source offset should be the pointer
offset); not needed for naming.

Type: both Palette versions consume 768 bytes (256 RGB triples, 6-bit DAC); Jazz row `PaletteType` is PROV (name
by analogy, LBM.PaletteType layout itself undecoded; RGBpal likely the triple).

## Limits
Equal-ratio scores are low (0.43-0.8) because Jazz was evolved from LBM's library code; name transfer rests on
the idiom-level identity (prologue/epilogue, retf sizes, port constants, table/loop shape), not byte identity.
