# Bootstrap sources for the JJ1 reconstruction (web research, 2026-12-09)

Labels: **CONFIRMED** = read directly in the primary source; **STRONG** = good secondary source or a clear inference from
primary data; **searched-not-found** = looked for and found nothing (this does NOT mean the thing does not exist).
**Confirmed absent** is used only where a source says so directly.
Method: web search, GitHub API, archive.org metadata, remote zip central-directory listing, and discmaster.textfiles.com
(index of about 1.77 billion files on old CD-ROMs, BBS and FTP sets, with full-text search over text files). Nothing was downloaded or run.

---

## 1. MASI (Music And Sound Interface), Joshua C. Jensen

### 1a. What MASI is and who wrote it
| Claim | Label | Source |
|---|---|---|
| EPICTEST README.1ST (1994-06-18) has "Joshua C. Jensen, Author of Epic's sound system", JJENSEN@cc.usu.edu, CIS 75013,2640. "The Music And Sound Interface, MASI, is the basis behind all new Epic games", with its own PSM format and CONVERT.EXE | CONFIRMED | https://discmaster.textfiles.com/view/4556/Programmers%20Heaven%202.iso/files/sound/program/epictest.zip/README.1ST |
| EPICTEST INFO note signed "Joshua Jensen": PLAY error codes 4 = file not found, 6 = not a PSM file | CONFIRMED | same zip, `/INFO` |
| x2ftp index line: "epictest.zip  Epic's sound system for testing (Joshua Jensen's MASI)" | CONFIRMED | http://ftp.lanet.lv/ftp/mirror/x2ftp/msdos/programming/mxinfo/00index.txt |
| EPICTEST.ZIP contents (remote central directory): MDRV000R–005R.MUS (1994-06-17), PLAY.EXE 26668, PLAY1.EXE 26604, **PLAY2.EXE 17072**, CONVERT.EXE 35968 (1994-05-11), SETUP.EXE 35307, SETUP.ITS, README.1ST, INFO. No source, no .OBJ/.TPU/.LIB | CONFIRMED | http://ftp.lanet.lv/ftp/mirror/x2ftp/msdos/programming/mxinfo/epictest.zip |
| MDRV header: `FE "REAL16" FE`, a 12-char driver name (`MASISBSERIES`, `MASIULTRASND`, `MASIPASERIES`), dword entry offset at +28h, settings-block offset at +30h (40h bytes: port +19h, IRQ +1Dh, DMA +2Dh); MDRV000R is the mixer ("MASI Line Processing Routines"); drivers carry "Licensed to: Epic MegaGames" | CONFIRMED (in their docs and code) | https://github.com/superrob/epicpinball docs/architecture.md, docs/lifting.md, src/audio.c |
| Two driver families. **"D" drivers (MDRV000D…005D.MUS) ship with Jazz / Holiday Hare** (jazzxmas.zip MDRV000D 4694 B, 1994-08-01). **"R" (real-mode) drivers** ship with Epic Pinball, Extreme Pinball (xpsw1.zip), OMF 2097 (omfsw_2.zip) and EPICTEST. D is probably the DPMI/protected-mode build | CONFIRMED (file names) / STRONG (D = DPMI) | discmaster filename search `MDRV000D.MUS`, `MDRV000R.MUS` |
| PSM (new format) is used by Jazz, Epic Pinball, Extreme Pinball, One Must Fall 2097 and Sinaria (a variant). Silverball uses the older PSM16. The PSM16 doc "appears to be an official document from the MASI developer" | STRONG | https://moddingwiki.shikadi.net/wiki/ProTracker_Studio_Module |
| Fandom wiki says Jensen made a "Cybersound Music System" for Jazz | unverified, probably wrong (CyberSound was InVision's 1995 Saturn middleware) | https://jazzjackrabbit.fandom.com/wiki/Jazz_Jackrabbit_(1994) |

### 1b. Jensen's published source code (best style and lineage evidence for the MASI interface)
All of it is TASM in **IDEAL mode**, the same toolchain family as Jazz's "Generic MASI Interface Routines".

| Package | What is in it | Label | Where |
|---|---|---|---|
| **PPS v1.10 "Protracker Playing Source"** (1992-07-27, shareware with full source, (C) 1992 Joshua C. Jensen, Hyde Park UT, SL8NL@cc.usu.edu) | PPSSRC.ZIP: PPS.ASM 27.9K, PPSLOAD.ASM, PPSTRACK.ASM 35.7K, PPSINS.ASM, PPSDET.ASM, PPSCMD.ASM, PPS.INC, GLOBALS.INC, KEYTASK.ASM/.INC, FILES.ASM, MEM.ASM, ENV.ASM, DISPLAY.ASM, ITOA.ASM, ALTSCRN.ASM, SPP.ASM, STDLIB.INC, PPS.MAK, MAKEALL.BAT. README: "written using Borland's TASM 2.01 and TLINK in IDEAL mode… I have personally used the player in C and Pascal programs by writing external procedures" | CONFIRMED | https://discmaster.textfiles.com/view/7504/freedom.zip/freedom/CODE/SOUND/PPS110.LZH/readme.doc ; also Programmers Heaven 2 `files/sound/modplay/proplays.zip` (earlier 1992-04 build, PPS.ASM 72K) and Power DOS 1995-07 `demo/source/pps110.zip` |
| **GUSMOD 2.11 / GTSR 1.11 source** (GMSRC211.ZIP, 1993-1994), Gravis UltraSound MOD player and TSR by Joshua Jensen | GUSMOD.ASM 40.9K, MUSGUS.ASM 67.7K, S.ASM 54K, GMODFILE.ASM, MODLOAD.ASM, PERIOD.ASM, SETUP.ASM, CONFIG.ASM, GTSR.ASM, GUSMOD.INC ("Converted to IBM structure by Joshua C. Jensen"), **CPER.PAS**, FORMAT.DOC, batch files | CONFIRMED | Gravis SDK 2.22 `EXAMPLES/GMSRC211.ZIP`: https://discmaster.textfiles.com/view/4555/Programmer's%20Heaven%20(InfoMagic)(March%201997).BIN/files/sound/gravis/gusdk222.zip/EXAMPLES/GMSRC211.ZIP/GUSMOD.INC ; Hornet `code/audio/players/gsrc211.lzh` |
| **PS16FORM.LZH** (1993-04-26): "Protracker Studio 16 (PS16)" header spec (FORMAT.DOC, 358 lines) plus CTOP16.ASM converter, MODLOAD.ASM, MUSIC.INC. This is the PSM16 / MASI ancestor format | CONFIRMED (contents) / STRONG (Jensen authorship: full-text hit on "Joshua C. Jensen") | https://discmaster.textfiles.com/view/32345/Freedom.zip/Freedom/Data%20Disk/CODE/SOUND/PS16FORM.LZH/FORMAT.DOC |
| **UltraDox v2.0** (GUS hardware doc) by "CyberStrike of Renaissance" and Tran. Adrenalin MOD player credits "Tran & Joshua C. Jensen for releasing ultradox", so **Jensen = CyberStrike of Renaissance** (Tran = PMODE author; Renaissance made Zone 66 for Epic) | STRONG | http://textfiles.com/music/ultra ; http://sources.ru/pascal/sound/adnmod02.htm |
| GitHub **jjensen** (Josh Jensen, EverRush Entertainment): 25 repos (LuaPlus, Workspace Whiz, Lua libs). The LuaPlus headers carry the name "Joshua C. Jensen", so it is very likely the same person. **No MASI or DOS code** in the repos | CONFIRMED (repo list) / STRONG (identity) | https://github.com/jjensen ; https://api.github.com/users/jjensen/repos |

### 1c. MASI source, SDK or interface unit itself
| Item | Label | Notes |
|---|---|---|
| MASI source / OBJ / TPU / LIB / headers / Pascal unit (MASI.PAS/.TPU/.OBJ/.ASM/.INC/.H/.LIB/.DOC) | **searched-not-found** | discmaster filename search returned 0 for each name. Full-text search for "MASI" in .ASM and .PAS returned 0, and the same search finds Jensen's PPS/GUSMOD sources, so the method works. The phrase "Generic MASI" is found nowhere on the web or in discmaster. Only EPICTEST matches "Music And Sound Interface" |
| A public API doc for MASI (function names, calling convention) | searched-not-found | Only the user-level EPICTEST README exists. The Epic Pinball recomp shows the host calls the drivers through header entry offsets and `call/jmp [bx+table]` dispatch |
| Jensen's PPS README offered C and Pascal interfaces "if demand"; no such interface package found | searched-not-found | — |

### 1d. Games that shipped MASI and the status of their source
| Game | MASI evidence | Source released? |
|---|---|---|
| Jazz Jackrabbit 1994 (+ Holiday Hare 94/95, CD) | MDRV*D.MUS; PSM | No (known) |
| Epic Pinball (1993; MASI in v2.0+) | MDRV000R/004R; EPICTEST "drivers also work with Epic Pinball 2.0" | searched-not-found. Game is pure x86 asm (https://en.wikipedia.org/wiki/Epic_Pinball). Static recomps exist: superrob/epicpinball, sp00nznet/epicpinball (no MASI symbol names; generated code not committed) |
| Silverball / Plus 2 | old PSM16 and "older/original MASI drivers" | searched-not-found (STRONG for MASI, per Vogons via the superrob README and moddingwiki) |
| Extreme Pinball | xpsw1.zip contains MDRV000R.MUS | searched-not-found |
| One Must Fall 2097 | omfsw_2.zip contains MDRV000R.MUS; PSM music | searched-not-found. OpenOMF is a clean reimplementation (https://github.com/omf2097/openomf) |
| Sinaria | PSM variant | searched-not-found |
| **Tyrian (Eclipse/Epic 1995)** | **Not MASI.** Uses the Loudness Sound System (LDS OPL music + LOUDNESS digital library "built into FILE0001.EXE"). OpenTyrian has loudness.c, lds_play.c, nortsong.c, sndmast.c and no MDRV/PSM | STRONG: https://www.vogons.org/viewtopic.php?p=959583 ; https://github.com/opentyrian/opentyrian/tree/master/src . The earlier note claiming MASI is wrong |

---

## 2. Symbols, debug builds and other JJ1 builds
| Item | Facts | Label | Source |
|---|---|---|---|
| **0.9 Reviewer Copy** (J2O download 9507, uploaded 2026-01-17 by Violet CLM, found by Ian Nemec) | jj1-reviewer-copy.zip 1.39 MB, 68 files: **JAZZ.EXE 221.25 kB**, SETUP.EXE 34.31 kB, SETUP.ITS, **RTM.000, DPMI.000** (renamed RTM/DPMI16BI), MDRV*.MUS, MACRO.1-4, LEVEL files for Diamondus 1/2/secret, Tubelectric 1/2, Medivo 1/2, Guardian 1, BLOCKS.000-002, PLANET, PSM songs (BONUS, BOSS, ENDLEVEL, MENUSNG, SONG0/3/17), .0SC scripts (BONUS, CHEAT, CONTINUE, ENDE1, ENDLEVEL, ORDER (corrupt), STARTUP), BONUS*.000, SPRITES.000-002/.018, fonts. EXE date: not shown | CONFIRMED | https://www.jazz2online.com/downloads/9507/-/ ; https://www.jazz2online.com/news/archive/2026/1/ |
| 0.9 vs 1.0 differences | F8 = pause plus free camera "through nearby memory"; F9 = pause; FPS counter; older cheat set (APOGE, ARJ, DOM, HOKRE, JOS, HOCU…); "REVIEW COPY NOT FOR DISTRIBUTION"; **"All the level files define names for events and animations"** (an internal naming source); "Similar to pressing Esc in debug mode in G_MAIN" (G_MAIN = the UGE runtime, see below) | CONFIRMED (forum) | https://www.jazz2online.com/jcf/showthread.php?t=20855 |
| archive.org copy of the reviewer floppy | item `jazz_20250509_20250509` holds only INSTALL.EXE (8998 B) + INSTALL.BIN (4000 B) + photo, so it is incomplete; use the J2O zip | CONFIRMED | https://archive.org/metadata/jazz_20250509_20250509 |
| UGE item: **G_MAIN.EXE** 40816 B (1993-03-12), G_EDIT.EXE 55696, LBM.EXE 15876, nested **GAMEPACK.ARJ 417760 + GAMEUPD1.ARJ 58960** (1993-03-13, contents not listed), DIET.OVL | CONFIRMED (remote zip listing) | https://archive.org/download/universal-game-editor/ |
| Other builds for differential analysis: 1.0, 1.1 (rare), 1.2 good = 1.2 bad (same EXE), 1.3 = GOG patch 1 (same EXE); Holiday Hare 94/95 shareware; CD FILE0001.EXE 234,752 B dated 1994-10-17 (jazz-recomp); CD FILE0001.EXE **239,872 B dated 1996-12-24**, md5 aef49c04… (rte200 patch, CRT Delay div at file offset 0x368EF) | CONFIRMED | https://www.lixgame.com/jazz/versions.html ; https://github.com/sp00nznet/jazz-recomp ; https://github.com/xphileby/jazz-jackrabbit-rte200-fix |
| Builds with TD debug info, .MAP files, .TPU leaks, dev builds | **searched-not-found** | discmaster `JAZZ.MAP` gives only unrelated hits; nothing on J2O, TCRF search snippets or archive.org |
| Magazine "preview" demos | searched-not-found as separate builds. The TCRF prerelease page lists dates and screenshots only (search snippet). J2O "seven new beta JJ1 screenshots" covers images only | https://tcrf.net/Prerelease:Jazz_Jackrabbit_(DOS) (fetch returned non-article content, read it in a browser) ; https://www.jazz2online.com/news/1701/seven-new-beta-jj1-screenshots-discovered |
| Unreleased level data: "Abandoned third Diamondus map" (Epic), listed on Violet CLM's JJ1 mod index | STRONG | https://violetclm.com/static/jj1/ |

---

## 3. Community RE artifacts with names
| Artifact | Naming value | Label | Source |
|---|---|---|---|
| jazz-recomp (sp00nznet) | **No symbol list.** 7,147 functions lifted with pcrecomp's own code map (first IDA). Generated C is not committed. Documents: NE has 10 code segments; KERNEL imports and RTM exports 5/6/21 = BP heap alloc/free/maxavail; `__A000H`-style selector constants; CRT Delay; `Dos.Intr` self-patching `int 00` via code alias + VERR; INT 8/9 handlers; run-time compiled sprites; sound off | CONFIRMED | https://github.com/sp00nznet/jazz-recomp (README.md, docs/lifting.md, tools/entry_seeds.json) |
| OpenJazz `src/jj1/**` | Field names for the level event record (anims[6], difficulty, reflection, movement, magnitude, strength, modifier, points, bullet, bulletPeriod, speed, animSpeed, sound, multiA/B, pieceSize, pieces, angle), grid element, player/level animation and sound constants, behaviour `case` IDs (2 walk, 6 path, 7 flying snake, 21 destructible, 25 float/belt, 37/38 sucker tubes, …), jj1levelload.cpp parser. moddingwiki warns it works "with flawed information" | CONFIRMED | https://github.com/AlisterT/openjazz/blob/master/src/jj1/level/jj1level.h ; .../event/jj1standardevent.cpp |
| Format-events.txt (in "Jazz Graphics Pack", Doubble Dutch) | Behaviours 0-65 (57 named, e.g. "0: FACE JAZZ", "39: FALL ON JAZZ"), modifiers 0-43, meanings of event bytes | CONFIRMED | https://www.jazz2online.com/downloads/files/12641/formateventstxt/info |
| Format-levels.txt (J2O file 12642) | JJ1 level/event field layout | STRONG | https://www.jazz2online.com/downloads/files/12642/formatlevelstxt/info/ |
| missingno7/jazzed (2026 Python JJ1 editor) | `raw/event_semantics.py` (event names, categories), `raw/constants.py` | CONFIRMED (repo layout) | https://github.com/missingno7/jazzed |
| Violet CLM "Jazz1Enemies" (JJ2 AngelScript re-creation of JJ1 enemies) | enum of JJ1 enemy IDs and behaviour parameters | CONFIRMED | https://www.jazz2online.com/downloads/files/45878/jazz1enemies-v05asc/info/ |
| moddingwiki JJ1 formats | 15 format pages (map, tile, sprite, sound, cutscene .0SC, demo MACRO, font, menu, panel, planet, save, score, bonus, bonusmap, RLE) | CONFIRMED | https://moddingwiki.shikadi.net/wiki/Jazz_Jackrabbit |
| TASVideos JJ1 resources | movement speeds, frame rules, boss HP; **no RAM addresses** | CONFIRMED | https://tasvideos.org/GameResources/DOS/JazzJackrabbit |
| Ghidra/IDA DBs, memory map, trainer addresses for JJ1 | **searched-not-found** (a JJ2 address list and a JJ2 Ghidra project exist, both irrelevant) | — | https://github.com/Mustafa1177/jazzjackrabbit2-decompiled |
| JCF threads on JJ1 EXE internals | searched-not-found beyond TPPATCH (the Runtime-200 fix) | — | https://www.jazz2online.com/articles/17/6 |

---

## 4. Related code from the same people and era
| Item | Label | Source / notes |
|---|---|---|
| Arjan Brussee: member of Ultra Force ("VectorDemo", Oct 1991, 3D coding); only he moved on to Epic | STRONG | https://en.wikipedia.org/wiki/Arjan_Brussee ; TCRF prerelease page (search snippet) |
| Arjan Brussee public code (GitHub, demo sources, Ultra Force source releases) | searched-not-found (GitHub user search: no Arjan account; `brussee` is a different person) | — |
| "VGA29.PAS" (unit name in UGE LBM.EXE) | searched-not-found (web, GitHub, discmaster filename) | — |
| The UGE nested ARJs (GAMEPACK/GAMEUPD1) may hold more 1993 binaries; their TP debug info could name more units | lead (not inspected) | archive.org universal-game-editor |
| **Reconstruction of ZZT** (asie): byte-identical Turbo Pascal 5.5 rebuild of an Epic game, with method write-ups. Same kind of project, older compiler | CONFIRMED | https://github.com/asiekierka/reconstruction-of-zzt ; https://github.com/asiekierka/reconstruction-of-super-zzt |
| Tyrian original Turbo Pascal source: given to the OpenTyrian devs for porting, **not redistributable**. OpenTyrian is the C conversion (structure and names derived from the Pascal) | STRONG | https://en.wikipedia.org/wiki/Tyrian_(video_game) ; https://github.com/opentyrian/opentyrian |
| Zone 66 (Renaissance/Epic 1993, Jensen's group): only a community decompilation exists | CONFIRMED (repo exists) | https://github.com/jpablotoledom/zone66 |
| Epic Pinball / Silverball: written in asm (no Pascal overlap) | STRONG | Wikipedia Epic Pinball |
| Jill / Xargon (C), ZZT (TP 5.5) | known | — |

## 5. Third-party BP7 library sources (for candidates linked besides the RTL)
| Library | Status | Source |
|---|---|---|
| TurboPower Object Professional (TP5.5–BP7, DOS text mode), source under MPL 1.1 | CONFIRMED released | https://sourceforge.net/projects/tpopro/ |
| TurboPower Turbo Professional | source sold commercially. Open release searched-not-found | https://winworldpc.com/product/turbo-power-turbo-professional |
| SWAG archive: KEYBOARD (INT 9 handlers, e.g. 0004/0095/0122), TIMING (PIT/IRQ0 units), EGAVGA (Mode X) | CONFIRMED available. Mostly short snippets, but a 1994 game coder could have pasted one verbatim | https://swag.bttr-software.de/ |
| GAMES.TPU (keyboard and timer rework unit for games) | STRONG (doc only) | https://discmaster.textfiles.com/view/15568/Pascal%20Super%20Library%20(CW%20International)(1997).bin/GAME_UTL/GAMEKIT/GAMES.TXT |
| Pascal Mode X: skoelle/turbopascal-xlib-unit, tuomount/vgaUnit (modern uploads of era code) | CONFIRMED exist. Link to Jazz not shown | GitHub |

---

## Ranked leads (most promising first)
1. **Jensen's own TASM IDEAL sources: PPS 1.10 (1992), GUSMOD/GTSR 2.11 (1993-94, in the Gravis SDK 2.22), PS16FORM (1993).**
   *What it gives:* the coding style, macro and segment conventions, naming (`mt_*` and ProTracker-derived fields), loader and
   period/volume tables, and probably verbatim shared routines (command-line parsing, file I/O, period tables, environment
   lookup) for the linked "Generic MASI Interface Routines v1.14a". Diff its code idioms against Jazz's MASI segment to
   recover labels and structure, and use it to pin the TASM version and switches (PPS says TASM 2.01; Jazz likely uses TASM 3.x).
2. **The EPICTEST kit (PLAY.EXE, PLAY1.EXE, PLAY2.EXE 17 KB, CONVERT.EXE, SETUP.EXE; June 1994) and the other MASI-linked EXEs (Epic Pinball 2.x, Extreme Pinball, OMF 2097).**
   *What it gives:* other link instances of the same MASI interface layer, built for real mode. Aligning them with Jazz's copy
   separates the library code (bytes shared across games) from game glue. That gives the exact extent of the TASM object to rebuild, plus its
   public entry points and data layout. Signature check: `strings` for "Generic MASI Interface Routines" (not yet verified in these EXEs).
3. **The 0.9 Reviewer Copy (JAZZ.EXE 221 KB, about 3 weeks before 1.0), plus the full version ladder 1.0 / 1.1 / 1.2 / 1.3 / HH94 / HH95 / CD-1996.**
   *What it gives:* differential builds of the same BP7 code. Shifts in function boundaries and code motion show
   unit and procedure boundaries. 0.9 also contains debug features (F8 memory-camera, FPS counter) whose code is still present in later builds and dead there.
   Level files with **embedded event/animation names** give original designer names to tie to the behaviour switch.
4. **OpenJazz JJ1 sources + Format-events.txt + jazzed `event_semantics.py`.**
   *What it gives:* a ready-made table of behaviour/modifier IDs and event-record field names, which maps straight onto the
   game's event record type and the big behaviour `case` statement. It is the fastest way to name Pascal record fields and dispatch arms.
5. **The UGE 1993 archive internals (GAMEPACK.ARJ, GAMEUPD1.ARJ, G_MAIN.EXE) and the "VGA29" unit lead.**
   *What it gives:* more TP-era binaries by Brussee, possibly with TP debug info (unit and procedure names) for the VGA,
   LBM and tile code the Jazz engine grew from. G_MAIN is the "debug mode" ancestor cited by the J2O 0.9 analysis.
   (Lower: Tyrian's Pascal source is not public, and its sound system is LDS, not MASI.)

## Open questions / not done
- No ARJ or ZIP member contents were read (except remote directory listings and text files viewed as web pages). The TCRF prerelease page returned
  non-article content when fetched and should be read manually in a browser.
- Usenet (comp.sys.ibm.pc.soundcard, 1993-95) posts by JJENSEN@cc.usu.edu about MASI or Epic's sound system were not searched exhaustively.
