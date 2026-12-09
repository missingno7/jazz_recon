# Unit map of HH94 JAZZ.EXE, code segments 1-9

**Unit names.** The original file names are not known. The address-based working names used until 2026-12-09 (and still
used below, in the numbered docs, and as lowercase proof ids such as `tools/prove_u5.py`) were replaced by names of ours
that state the responsibility (tier IMPL, never evidence of the original spelling):

| Working name | Unit now | Responsibility |
|---|---|---|
| U1A | Loader | program start and exit plus loading of level, blocks, sprites, fonts and panel; StartLevel |
| U1B | Snapshot | writes the screen as SCREEN-n.LBM; one routine |
| U1C | Clock | INT 8 handler: tick counters, clock of the level, music polling |
| U2 | Menus | title and menus, options, high scores, episode flow, demos, endings |
| U3 | Bonus | the bonus stage, complete and self-contained |
| U4 | Approach | planet approach screen (ShowApproach) |
| U4A | SprComp | compilers that turn sprites and glyphs into machine code; bitmap scaler |
| U4B | InGame | in-game menu and save / load slots |
| U4C | Panel | status panel: digits, energy bar, weapon picture |
| U4D | Anims | animation chains: queueing them and overlap tests |
| U4E | DrvLoad | finds and loads the sound card driver (SOUNDCRD.INF, MDRV*.MUS) |
| U5 | Game | the level: main loop, hero, pickups, frame drawing, results, cheats |
| U6A | U6A | RLE chunk reader and planar rectangle copy |
| U6B | Audio | sound effects and songs, music calls |
| U6_0994 | Backgrnd | background: palette animation, full redraw, edge strips on scrolling; its .ASM takes the same name |
| U6_2CB1 | Vga | VGA helpers: retrace, planes, page start, palette, fades |
| U6_3CD7 | Globals | shared types, constants and variables, checked file access, Fatal |
| U7A | Scenes | .0SC scene player with the fonts, text and picture decoding it is made of |
| U7B | VMode | video mode switching |
| U7_3530 | Keyboard | INT 9 handler, key table, key assignment |
| U7_38A2 | MacroJoy | MACRO.n demo recording / playback and joystick polling |
| U8 | Actors | per-frame update of enemies, pickups, platforms, bosses; start of the level end |
| U9 | ShotFx | shots, hero damage, effects and sparks, actor spawning |

Worker unitmap, 2026-12-09. Data: `research/data/unitmap.csv` (one row per unit or object range, all bytes of
segs 1-9 including the 2-byte segment headers), `research/data/routines.csv` (492 routines; a routine's start
includes the string-literal pool BP7 emits in front of it). Tools (in `research/unitmap/`): `analyze.py`
(routine discovery: PTR32 and SEL16 `@Proc` targets, near calls, CS jump tables), `atoms.py`/`autoatoms.py`
(near-call blocks merged by backward far calls; `JAZZ_EXE=` selects another build), `xmatch.py` (routine
correspondence to another build), `units.py` (the map in link order + checks), `dsblocks.py` (DS partition),
`asm_dos.py` (assembles the 7.01 Dos objects for `tools/rtlobj.py`), `make_outputs.py`, probes in `probe/`.

## Result

28 units (incl. main program, MASI, WinAPI, Dos, Crt; System is seg 10). Link (= visitation) order and placement:

| # | Unit | Range | Init | $C | DS consts | DS vars | Conf. | Content (from strings, ports, callers) |
|--:|---|---|---|---|---|---|---|---|
| 1 | MAIN | 1:0002-0052 | — | D | — | — | PROVEN | program body only (no program procedures) |
| 2 | U2 | 2:0002-7ABA | 2:7AB3 | D | 0010.. | 1678-284F | PROVEN | menus, episodes, endings |
| 3 | U3 | 3:0002-550B | — | D | 0184.. | 2850-2F67 | PROVEN | bonus level |
| 4 | U1A | 1:0053-3BED | — | D | 01B0.. | 2F68-2FEF | PROVEN | startup/loader, banner, ExitProc/HeapError (1:2500) |
| 5 | U4A | 4:0002-0512 | — | D | — | — | STRONG | 4 pure routines (no DS) for U3/U1A |
| 6 | U4 | 4:0513-12CD | 4:129C | D | 02B2.. | 2FF0-2FFF | PROVEN | planet screen |
| 7 | U4B | 4:12CE-2BFE | — | D | 02B5.. | 3000-3005 | STRONG | in-game menu, save/load, greetings |
| 8 | U5 | 5:0002-8FDE | 5:8F79 | P | 02D8.. | 3006-369B | PROVEN | main game loop, HUD, cheats |
| 9 | U6_0994 | 6:0002-09AE + obj 09AF-2221 | 6:0994 | P | ? | 369C-39CB | PROVEN / obj STRONG | sprite drawing; 386 assembler object |
| 10 | U7A | 7:0002-324F | — | D | 0702-0767 | 39CC-3B85 | PROVEN | text pages (NPAGE, CPAGE, SCORE) |
| 11 | U4C | 4:2BFF-3755 | — | D | 0768.. | 3B86-3B8B | STRONG | ? |
| 12 | U8 | 8:0002-6CCB | — | D | — | 3B8C-3DCB | STRONG | event/actor logic (jump table 8:4885) |
| 13 | U9 | 9:0002-21DA | — | D | — | — | STRONG | actor/sprite helpers for U5, U8 |
| 14 | U1B | 1:3BEE-3DF6 | — | D | — | — | PROVEN | CMAP loader |
| 15 | U4D | 4:3756-3D23 | — | D | — | 3DCC-3DD3 | STRONG | three draw-routine pairs |
| 16 | U7_3530 | 7:3250-353E | 7:3530 | D | 0796-0799 | 3DD4-3E41 | PROVEN | keyboard (INT 9 ISRs) |
| 17 | U1C | 1:3DF7-3F2F | — | D | 079A.. | 3E42-3E5B | STRONG | timer (INT 8 ISR) |
| 18 | U7_38A2 | 7:353F-38C5 | 7:38A2 | D | — | 3E5C-4279 | STRONG | MACRO record/playback |
| 19 | U6A | 6:2222-23DA | — | P | 079C? | — | HYPOTHESIS | RLE/file decode helpers |
| 20 | U6_2CB1 | 6:23DB-2CDC | 6:2CB1 | P | — | 427A-6911 | STRONG | VGA register/palette utilities |
| 21 | U6B | 6:2CDD-39EF | — | P | 0A4C-0A5B | 6912-78A7 | STRONG (end HYP.) | sound/music, MASI user |
| 22 | U4E | 4:3D24-3F81 | — | D | 0A5C? | 78A8-78C1 | STRONG | sound driver (SOUNDCRD.INF, MDRV) |
| 23 | MASI | 9:21DB-31E8 + obj 31E9-375E | 9:31D7 | D | 0AAE-0AEF | 78C2-78D3 | PROVEN | doc 12 |
| 24 | U6_3CD7 | 6:39F0-3D2E | 6:3CD7 | P | 0AF0?-161D | 78D4-F46D | STRONG (start HYP.) | global state, file helpers, fatal error |
| 25 | U7B | 7:38C6-3A77 | — | D | 161E-1625 | — | STRONG | video mode switch (asm procs) |
| 26 | WinAPI | 1:3F30-3F65 | — | D | — | — | PROVEN | GlobalAllocPtr, GlobalFreePtr |
| 27 | Dos | 7:3A78-3CBA | — | D | — | F46E-F46F | PROVEN | TIME FIND VECT SPLT ENVS INTR.OBP |
| 28 | Crt | 9:375F-3D99 | 9:376C | D | — | F470-F483 | PROVEN | doc 14 |
| 29 | System | seg 10 | 10:0007 | fixed | 1626-1677 | F484-F70F | PROVEN | doc 14 |

$C classes: D = default `{$C MOVEABLE DEMANDLOAD DISCARDABLE}` (NE 0x1D10), P = `{$C MOVEABLE PRELOAD PERMANENT}`
(NE 0x0D50). Units with the P attribute: U5, U6_0994, U6A, U6_2CB1, U6B, U6_3CD7. DS "?" or ".." = only the
first referenced address is known. Link positions that the evidence leaves free: U9 anywhere between U8 and
MASI; WinAPI anywhere after U1C and after MASI; U6A anywhere before U6_2CB1 after the timer.

## Checks (all reproducible with `python research/unitmap/units.py`)

1. **First fit reproduces every segment.** Packing the 28 units in the order above (segment-number header 2 bytes,
   per $C class, new segment when nothing fits) puts every unit at its oracle offset and ends every segment at
   its oracle length (1:3F66 ... 9:3D9A). Limits 0x3F82..0x4012 reproduce the layout; 0x4000 (default `$S`
   16384) is inside. Segments 2, 3, 5, 8 (up to 36 KB) are single oversized units.
2. **Calls point forward.** Every inter-unit far call or `@Proc` reference goes from an earlier to a later unit in
   link order (callee visited first), with one exception: U5 -> U4B (5 calls). A probe (`probe/e`) shows that a
   uses cycle (one unit's implementation uses the other) produces exactly this pattern; so U4B probably uses U5
   (interface or implementation) and U5 uses U4B in its implementation. HYPOTHESIS.
3. **DS order.** A monotone partition of all direct DS references (`dsblocks.py`) gives unit blocks in exactly the
   link order above for both typed constants and variables; anchors from init order (U2 < U4 < U5 < U6_0994 <
   U7_3530 < U7_38A2 < U6_2CB1 < MASI < U6_3CD7 < Crt < System) all agree. U2 owns DS:0010 and DS:1678, so the
   program declares no typed constants or variables.

## Rules confirmed on Jazz (rows of docs/COMPILER.md)

| Row | Verdict on Jazz |
|---|---|
| BP-PACK first fit, `$S` 16384 incl. header | CONFIRMED: exact reproduction of all 9 segments (limit window 0x3F82-0x4012) |
| BP-PACK whole units, oversized unit alone | CONFIRMED: segs 2, 3, 5, 8 |
| BP-PACK visitation = reverse DFS postorder | CONFIRMED with init order and DS; one call against the order, explained by a uses cycle (probe e) |
| BP-PACK only equal $C classes share | CONFIRMED: P units only in segs 5-6, D units never there |
| BP-PACK no padding | CONFIRMED: units abut (boundaries at odd offsets, e.g. 4:12CE, 7:353F) |
| BP-DS order and 16-byte prefix | CONFIRMED: first const DS:0010 (U2); const and var blocks in link order |
| BP-C flags | CONFIRMED (two classes plus fixed System) |

Further rules used and verified on known units:
- A unit's Pascal code ends with its initialisation part; `{$L}` object code follows it (Crt, MASI, U6_0994, and
  Dos which has objects only).
- String literals are emitted immediately before the routine that uses them, so a unit can start with a literal
  pool: U4B at 4:12CE ('SAVE.'), U7_38A2 at 7:353F ('MACRO.'), U4E at 4:3D24 ('SOUNDCRD.INF').
- Near calls never cross units; a far call to an earlier routine of the same segment stays inside one unit unless
  uses are circular (true for every known unit).
- BPC -CP keeps `CALL FAR` + relocation for calls within a segment (doc 12), so every far entry is visible.
- Smart linking is per routine for Pascal code (WinAPI: only its two last implementations) and per object for `$L`.
- Probes a-d: caller unit precedes callee unit in link order whether the callee is used in the interface or the
  implementation, and with mutual implementation uses the program's first used unit comes first.

## Cross-version evidence (v0.9 reviewer, v1.0, v1.1, HH95 use the same compiler; units move between segments)

- v1.0 and v0.9: U4A's four routines lie in seg 1 between U1A and U1B; U4 is in seg 4 -> U4A, U1A, U1B are three
  units.
- v1.0: the keyboard unit is 4:3A1A-3CFB, same 12 routines in the same order as HH94 7:3250-352F
  (`xmatch.py`, ratios 0.82-1.00), so 7:3250 belongs to it and not to U7A.
- v1.0: the routines of U4D form one near/back-connected block 4:3379-3A19.
- v0.9: the timer is 4:3A56-3B92 including the 46-byte part (1:3F02 in HH94); alone it would have fitted seg 1.

## Linked objects

`$L` object code in segs 1-9: MASI 9:31E9-375E (doc 12), Crt CRT.OBP, the Dos objects, and
**U6_0994's sprite object 6:09AF-2221** (16 draw routines installed as procedure variables by U5 via SEL16
relocations, 386 code with FS prefixes, table at 09AF, uses the unit's variables 369E-36B0). Seg 7 has no Jazz
object: its TASM-framed code is the stock Dos unit. U7B (7:38C6-3A77) and some U6_2CB1 routines are parameterless
assembler procedures; they could be BASM or TASM (U7B has typed constants, so it is a Pascal unit either way).

## Open boundaries

| Boundary | Alternatives | Next experiment |
|---|---|---|
| U6A / U6_2CB1 (6:2222-23DA) | own unit (map) or head of U6_2CB1 | none from packing (only preload segment); decide by source convenience or a later harness DS check |
| U6B end / U6_3CD7 start | 39EF/39F0 (map), 3A33/3A34 (literal of 3A7C) or own no-init unit 39F0-3A33 | typed const 12F0 belongs to a post-MASI unit; matching U6_3CD7's DS block would settle it |
| U4B uses cycle | U5 -> U4B call runs against link order | reproduce with harness once U4B/U5 sources exist |
| U4A one unit | four routines (no DS) | first fit already requires >1042 bytes, so all four |
| DS block ends | most units' last variable address is an upper bound | per-unit harness DS anchors |

Unit names: none proven except Crt, Dos, WinAPI (stock) and MASI (library name). LBM.EXE's VGA29 unit (SetUpMode,
SetPage, Palette) is a candidate family for U6_2CB1/U7B but there is no code correspondence yet.
