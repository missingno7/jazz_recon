# Menus, configuration, saves, demos, scenes and input (Menus, Approach, InGame, Scenes, Keyboard, MacroJoy)

Labels: PROVEN = parsed against every shipped file or decided by complete data flow; STRONG = consistent code and data,
no second witness; HYPOTHESIS = open. The source (`src/`) is the authority for flow; this page keeps formats and quirks.

## Screen flow
`MainMenuLoop` (Menus): `StartupSetup` (config, sound card) -> optional command-line demo (`MacroRecordNo`) -> `STARTUP.0SC` ->
main menu. Items: 0 NEW GAME (`SelectDifficulty`, `EpisodeMenu`, `RunGameSession`, `EnterHiScore` unless `LevelResult = 1`
or bonus-only), 1 LOAD GAME (`SelectSavedGame`, `ReadSaveFile`, `RunGameSession`), 2 `INSTRUCT.0SC`, 3 options
(`OptionsMenu`, `SaveConfig`), 4 `ORDER.0SC`, 5 quit (`END.0SC`, `ExitScreen`). Esc in the main menu also quits.
Menus return events as integers. RunMenu (Menus) moves `Cur` itself and returns -11/11 left/right, 1111 ($457) select,
-111 Esc, 3006 ($BBE) idle time-out; MenuInput (InGame, in-game menus) returns 1/-1 down/up, 11/-11, 1111 select,
-1111 back. PROVEN.
Attract cycle (701 idle menu loops, 10.0 s): demo 1, hi-scores + demo 2, demo 3, hi-scores + demo 4, `STARTUP.0SC`, repeat; the
demos run with `JoyOn` forced on and difficulty 1. v1.3 ships no MACRO.n files, so `LoadMacro` fails (N = -1) and its
demo steps show nothing there; v0.9, v1.0 and v1.1 ship MACRO.1..4. Bug: the failed load leaves `MacroNo` at -1, so after one
idle time-out games skip the planet approaches and, with the joystick on, record a MACRO.1 (exactness.md, section 5).
PROVEN (MainMenuLoop, asset listing).

`RunGameSession` per level: scene `LevelScreenName`, loading banner (`ShowLevelTitle`), `StartLevel`, `PlayLevel`; then by
`LevelResult`: 1 ESC-menu quit (back to the menu, no hi-score), 2 finished (end scene `EndScreenName`), 5 secret exit,
6 level skipped (event LAMER), 9 finished by a bonus warp (end scene, bonus level, `BONUS.0SC`, +1 life), 0 lost.
`LevelResult = 4` is tested but no code sets it (dead branch). After a level's bonus warp only the
bonus result 0 (gem goal reached) gives the extra life and the next bonus map; 2 (object kind 7), 3 (time out) and 8
(quit) just go on to the next level.
Out of lives: `CONTINUE.0SC`; yes = `ResetPlayer` and the same level again, no = `DEAD.0SC` (a file no version ships: nothing is shown), level 0 of world 0, menu.
After 5 and 6 `LastWorld` becomes the new world, so no planet approach is shown. `CHEAT.0SC`, `ENDE1` and `ORDER.0SC` follow
only result 2 in world 18 with next level 99/99 (on the CD `ORDER.0SC` is left out, LEVEL0.004 being there); every other ending is that level's `EndScreenName`.
Episode "BONUS LEVELS" is `EpisodeNo` 999 (`BonusStats`; a failed stage, result 2 or 3, is played again).
PROVEN by grep of all `LevelResult` writers.
Cheat: F10+F11+F12 held together on the episode menu plays that episode's ending (`ENDE<n>`, `ENDEX`, `BONUS`). PROVEN.

## Menu drawing
Menus draw into page `segscr[6]` and copy to the screen; `DrawTitleFx` (called by every loop, paced by `SubSecond`) animates
the colours 0..15 of the picture with a sine-sum plasma texture (`DrawPlasma`, `segscr[5]`): every frame sums two shifted
256-wide windows of the texture and writes colour (a+b) and 15 into the pixels whose menu picture pixel is below 16; one
parity of scan lines per frame. In the holiday season (`HolidaySeason`: month >= 11 or 1..14 Jan, from the DOS date) 512
snow flakes fall over the menu (`StepDrops`), settle as colour $F7 and are removed again (`RestoreDrops`) before a page
is redrawn. `MENU.000` holds both menu variants; the holiday one is chosen by that flag. PROVEN (code), file layout STRONG.
Dialog text goes through Scenes `DrawText` with `TextAdd` 8 as the highlight (palette shift); in-game boxes (InGame) draw
glyph routines straight into the mode X page.

## Files written by the game (all in `ConfigDir`, the directory of CONFIG; default current)
**CONFIG.000** (32 bytes, `SaveConfig`): `JoyOn`(1), `GravisPad`(1), keys in the order left, right, up, down, jump, fire,
special, `KeyCfg[7]` (= KeyCfg[2,3,0,1,6,4,5,7], 1 byte each), `JoyMinX`, `JoyMaxX`, `JoyMinY`, `JoyMaxY` (Integer each),
`ColorAnimMode`, `ColorAnimOn`, `ColorAnimSlow` (1 each), `MusicVolume`, `SfxVolume` (1 each), `SpeakerSfxOn`(2),
`DetailLevel`(2), `Test8086`(1; CPU class, 3 = 486, stored so a config from another machine class is discarded), trailer
Longint = offset of the trailer (28). `LoadConfig` accepts only if file size = trailer + 4 and the check byte matches;
`SetupRequested` (command line CONFIG/SETUP/C) forces defaults. After defaults the options menu runs once. PROVEN.
Defaults: music $8C, effects $B4, no joystick, detail 2, fast colour animation.
**HISCORES** (120 bytes): 10 x (`string[7]` as 8 bytes, Longint score), one per episode 0..9 (PROVEN against the shipped
file; the shipped table lists CLIFFY for episode 9, the built-in default says JAMES). Default score 10000. The table
stores `PlayerScore * 10` (the main menu multiplies before `EnterHiScore`). A negative score prints as HACKED.
**SAVE.0..3**: bytes 0..15 title (space padded, A-Z 0-9 space), byte 16 = $1A (a file without it, or with other
characters in the title, is listed EMPTY); bytes 17..20 `RandSeed` of the writer (it called `Randomize`), then
`Random(2000)` filler bytes, then `RandSeed` again, then nine words each XOR `Random(256)` drawn in file order: level,
world, difficulty, start X, start Y, episode, world count, bonus map (the 9th, the cheat flag, is stored plain),
then `Random(1000)` more filler bytes and the 34-byte string `try figure diz out! greetz, arjan`. The reader sets the
seed from byte 17, skips `Random(2000)` bytes, reads the second seed and unmasks with the same stream, so the file
is only valid if the filler length is reproduced (PROVEN by data flow; no shipped save to test). The fillers and the XOR
are obfuscation against editing. Restored: level, world, difficulty, episode, world count, bonus map, cheat flag. The saved
start position has no effect: `LoadLevel` overwrites `PlayerStartX/Y` from the level file, so a loaded game starts at the
level's start. `UseUnchain` (the 70 Hz mode of Turbo) is not restored either. Everything else is a new game (3 lives, full energy, score 0, no ammunition or shields,
`EventSpawned` cleared). The slot menu checks that LEVEL0.<world> and SPRITES.<world> exist. PROVEN.
**MACRO.n** (demo recording; 1032 bytes): four words `BonusMapNo` ($FFFF in a level demo, which makes
`PlayDemo` play a level instead of a bonus map), `LevelNo`, `WorldNo`, difficulty, then 1024 input bytes, one per
4th game tick (level: `GameTick and 3 = 1`, bonus stage: `= 0`): bits 0-1 `JoyDirX + 1`, bits 2-3
`JoyDirY + 1`, $10 fire, $20 next weapon, $40 jump, $80 last sample (level ends, demo stops). Recording (`MacroNo < 0`, started by
the third command-line number after world and level, `MacroRecordNo`) appends one byte per sample and writes
MACRO.<-MacroNo> when the level ends or `MacroPos` reaches $3FF; playback (`MacroNo > 0`) feeds the bytes into the joystick variables, so keys are not
recorded. `MacroKeyInt` replaces INT 9 during a demo: any key aborts it. PROVEN (Bonus, Game reader and writer).

## Scene files (.0SC), used by PlayScene (Scenes)
Decoders, animation timing, text layout and transitions in detail: [visual.md](visual.md).
Header: `Digital Dimensions` + $1A (19 bytes), Longint `TablePos`, Word `PageCount`, then `PageCount` Longint page
offsets (from byte 25). At `TablePos`: Word `Count` and `Count + 1` Longint chunk offsets (index 0..Count). A chunk is a
Word packed size and an RLE stream (palette 768 bytes, or bitmap = word width, word height, pixels). Each page is a
command stream ending with `E`; every command letter and argument size below parses all shipped .0SC files of
v0.9, v1.0 and v1.3 without remainder (PROVEN, script run on the files).

| Cmd | Args | Meaning |
|---|---|---|
| P | W page, W chunk | palette from chunk (the page word is stored in `CurPage`) |
| L | W x, W y, W chunk | blit bitmap chunk (opaque, clipped) |
| T | W chunk | tile the bitmap over the screen |
| S | - | reveal the built page (never used in shipped files) |
| E | - | end of page; reveals the page if not yet shown |
| Q | - | scene ends after this page |
| F, X | W font ; W font + string | select a font slot / load a .0FN font into it |
| R | W font | unload a font and shift the rest (unused) |
| G, W | W x, W y ; 4 W left, top, right, bottom | text cursor / text window (also moves the cursor) |
| @ , ^ | string | draw a text line (^ first expands @NPAGE @CPAGE @SCORE @PICKn macros) |
| A, _ | W value | `TextAdd` (palette shift) / extra line spacing |
| J, H | B ; B | text alignment 0 left, 1 right, 2 centre / upper-case flag |
| $DB | B on, B colour | text shadow |
| ? | B | transition: 0 and 3 fade in, 1 dissolve, 2 circle wipe, 4 cut; leaving: 3 scroll clear, 4 none, else fade out |
| ] | B time, B keys | page time-out (time x 18 `ChainCount` ticks, 0 = none) / whether keys change pages |
| > , # | - | hold page / yes-no page (Y or Z yes, N or Esc no) |
| $A6 | B slot, W x, W y, B rate, W chunk | animation image into `AnimSlots[slot]` ((70 div rate) + 1 ticks per frame) |
| $A7 | B slot | start that animation |
| $B1 | W | remap the colours of the window through a table made by `MapPalette` from the parameter |
| space | B colour | fill the window with a colour |
| * , ( , - | string ; string ; - | start a song / start a named song / stop the music |
| \| , " | W chunk ; W x, W y | show a DOS text screen chunk / set its cursor (unused) |

Not used by the shipped files (HYPOTHESIS: leftovers of the tool): S, R, `|`, `"`, `(`, T, H. The `(` handler reads its
name into `MusicName` but then starts `Text` (stale string): a bug of the original, harmless as unused. Animation
chunks (tags `11 1L FF RB RC RL RR PB RN ][ _E 00`, plus `MX SL ST AN`, each a 4-byte header of 2-letter tag and 16-bit
size) are interpreted by `LoadPage`/`PlaySlot`; the tags with fixed meaning are the three image kinds (RLE, RLE with
copy-from-above, delta with copy-from-above). RB, RC and RL each show a frame (decoded as PB, FF and 1L) and then seek back to
`LoopPos`, i.e. they loop; RR seeks to `ImagePos` and goes on at once (PROVEN, `PlaySlot`).
Pages: Esc ends the scene; forward keys (Space, Enter, Down, Right, PgDn) next page, back keys (Up, Left, PgUp) previous.

## Fonts (.0FN)
`Digital Dimensions`+$1A, byte advance (width of undefined glyphs), byte height, then per glyph a Word decoded size
(0 = glyph absent) and a packed RLE chunk; the decoded glyph is word width, word height, pixels (0 transparent),
drawn width + 1 apart. Glyph index = `DecodeMacros` code - 1: A-Z 0-25, a-z 26-51 (only upper case with `UpCaseText`),
0-9 52-61, `[ ] < >` 62-65, accented codes $80..$A5 66-99, `, . ? - + = ! # % & ( ) ; : ' "` 100-115, other 126. PROVEN
(FONTBIG.0FN parsed). Three slots; fonts are packed one after another in the font segment (`FontFree`).

## Input
Keyboard: `KeyInt` (INT 9) keeps `Keys[scancode]` = 1 while held and `KeyPressed`; the extended prefix $E0 is dropped so
cursor keys of the grey block act like the numeric keypad. `ChainOld` makes it chain to the BIOS for `ReadKey` text entry.
`KeyCfg` order: up, down, left, right, fire, next weapon ("SPECIAL"), jump, one more (default right Shift) that
nothing reads. Hotkeys in `VolumeKeys`: `-` `=` music volume, `[` `]` effects volume (4 per step, 0..$F0), `M` music
toggle. Joystick: `PollJoystick` times the RC one-shots of port $201 in a counting loop with interrupts off
(`JoyX`, `JoyY` = loop counts, `JoyCount` the loop count at the end; > 32767 = no stick). Calibration (circle the stick,
keep the maxima) puts the dead zone at the middle third. Button bits $10..$80 are active low; with `GravisPad = 0`
(Game) fire + stick up also means next weapon, since a two-button stick has no third button. A stick is detected when
both axes read above 0. PROVEN.

## Planet approach (PLANET.nnn, Approach)
Word (the artists' planet number, not the world: 50 in 050-052, 18 for every boss; read and not used), `string` planet name, 768-byte palette, 3520 bytes = 64 x 55 bitmap of which 51 rows
are drawn (PROVEN against PLANET.050: 4300 bytes). 512 stars exist twice (draw and erase slot, one step apart);
`StarLive` grows and `StarCap` follows. Phases by the frame counter Y (-140..900): stars only up to -20; from -20 the two banner lines zoom in (zoom 2..64 of
64, the first line sinking to row 187); from 0 the planet grows from 2 to 64 pixels wide; above 350 it accelerates
to 200 pixels wide (sound effect 1), ending the screen. Effect 9 plays at Y = 7 (planet width 8); timeline and star arithmetic in [visual.md](visual.md).

## Episode menu (EpisodeMenu, Menus)
Eleven entries: episodes 0..9 and BONUS LEVELS (entry 10, `EpisodeNo` is then set to 999). Direct keys: 1-6 = entries 0-5,
A, B, C, X, Z = 6, 7, 8, 9, 10 (`EpisodeChars`, scan codes in `Keyboard`); Home and End act like 1 and C. A direct pick
returns the action code $AF with `Dir - 1` as the entry; arrows move by one with wrap-around. `EpisodeAvailable` maps the
episode to `WorldNo` 0, 3, 6, 9, 12, 15, 30, 33, 36, 50 and `BonusMapNo` 0, 3, 6, 9, 12, 15, 18, 21, 24, 27, and the entry is
available only if LEVEL0.<world> and SPRITES.<world> exist (BONUS.000 for entry 10); others are drawn dim and refused with
the "episode not available" box. The picture changes with a cross-fade through a grey palette (`Blend`: output pixel =
`XlatTab[b] + ScratchTab[a]` for the pixels a, b of the old and new picture, tables of grey level * weight / 128: weight 2I (0..$7E)
and offset $10 for the new picture b, weight $80 - 2I (falling to 2) for the old picture a; details in [visual.md](visual.md)); a key or button during the fade cuts it short. Quirk: after the Z key
the code clears `Keys[$0B]` (the 0 key) instead of `Keys[$2C]`; harmless because the pick ends the loop. PROVEN (code).

## Units Menus and Scenes
Both are one original unit each: one oversized code segment with a single near-call block and a single initialisation
(unitmap rows), Menus interface = `MainMenuLoop` plus the menu types, Scenes = text and scene player. Menus reads as several themes
(title effect and snow, level flow, menus, configuration, save slots, difficulty and episode screens) because it is the
program's menu unit; the `Bevel`/`FillRect` helpers it shares in name with InGame are separate implementations of one
idea (different forms, different segments). STRONG (structure), not provable from the bytes. `Unread1D58` and `Unread1D5A`
(set to $1F and $FF by `MoveCursor` and `RunMenu`) are written and never read anywhere in the binary: dead stores.

## Open for runtime checks
None.
