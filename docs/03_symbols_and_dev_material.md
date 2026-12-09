# 3. Symbols and original development material

## 3.1 Inside the executables we have (direct inspection)

| Item | Result | Status |
|---|---|---|
| Turbo Debugger info (`FB 52` TDInfo) or CodeView `NBxx` trailer in JAZZ.EXE | none: NE layout accounts for every byte up to 0x373BE; all gaps and the tail are zero; no `FB 52`/`NB0x` signature anywhere | **Confirmed absent** (this build) |
| External `.MAP`/`.TDS`/`.TPU/.TPP`/`.PAS`/`.OBJ` in the distribution | none in `assets/dos_v1.0_registered` | Confirmed absent (this distribution) |
| Residual source text / compiler memory residue in padding | none (all padding zero) | Confirmed absent |
| Procedure/variable names | none; only string literals | — |
| Module description | `{$D Game System by Digital Dimensions tel: +31-10-4679962}` | Proven |
| Internal debug switch | argument `coolplay` (stored obfuscated, chars −0x60, DS:00C0) → "Debug mode on." | Proven (code at 1:2940-29A6) |
| Developer text | "arjan greetz: SILENTS PC ID LORD C MICHIEL FC WITAN OC SP PU WREAM MR BROWN DEATH JAMES LARS DCE TRAN FAKER MRF FUQ THIS" (seg 4), "!try figure diz out! greetz, arjan" (DS) — demoscene greetings | Proven |
| Engine identity strings | "Digital Dimensions", "gamepackage v 3.00", error table (Too much sprite mem alloc, File not found, Error in script/font/sprite, Wrong file format, Out of memory heap, Too much video mem alloc, read error, writing error, gamelogic, PSM load error) | Proven (DS 0x13DD-0x1529) |
| Third-party library identity | "Generic MASI Interface Routines v1.14a / Copyright 1992,93,94 Joshua C. Jensen / Compiled on: 07/13/94 19:16:02" | Proven |
| **LBM.EXE (UGE package) TDInfo** | 6,596-byte Turbo Debugger symbol table (magic 0x52FB, version word 0x0208) appended to Arjan's own TP 7.0 tool; module `VGA29.PAS`; ~260 names incl. Arjan's `SetUpMode`, `SetPage`, `LoadLBM`, `ReadLBMTest`, `ytab`, `crtc`, `segscr`, `vgadump`, `BMHD`/`BMHDtype` fields, Dutch `Eind`, plus full System/Dos/Crt symbols | **Proven** — the only original symbol table found; it describes a 1993 utility, not Jazz (`research/data/lbm_tdinfo_names.txt`). A full parse (procedure addresses, types, line numbers) can be done with game-frame's `tools/dos/tdinfo.py` (reviewed, not yet run). |

## 3.2 The 1993 VGA Game System / Universal Game Editor (local copy)

What it is (from its own files): "VGA game system beta, Epic megagames
internal version — Copyright Arjan R. Brussee / The Netherlands / 1991-1993"
(G_MAIN.EXE) and "Universal Game-Editor … Digital Dimensions"
(G_EDIT.EXE), README dated "arjan March 12 93". Built with **Turbo Pascal
4.0, real mode** (see 06); the editor shells to `G_MAIN.EXE` to play-test.
No symbols in G_MAIN/G_EDIT.

### Correspondence with the final Jazz engine (evidence, not assumption)

1. **Event "intelligence types" = Jazz movement IDs.** G_EDIT holds a
   typed-constant `array[0..24] of string[30]` (file offset 0xCD39,
   `research/data/uge_event_enums.txt`). Aligned with OpenJazz's movement
   table (`jj1standardevent.cpp`):

   | ID | UGE 1993 name | OpenJazz (Jazz 1994) | Agreement |
   |---:|---|---|---|
   | 0 | Not moving | — | |
   | 1 | Falling : moves downward 1 time | sink | yes |
   | 2 | Ledge walker : stays on ledge | walk side to side | yes |
   | 3 | Ledge walker : follows man | seek Jazz | yes |
   | 4 | Walker : walks to man, no jump | walk and go down hills | close |
   | 5 | Walker : walks/jumps to man | **unknown** | new name |
   | 6 | Fly : flies pattern | path from level file | yes |
   | 7 | Segmented fly, fl pattern | flying snake (path + tail) | **exact** |
   | 8 | Homing fly: with nest | bird-like following (@todo) | yes |
   | 9 | Vertical sweeper | **unknown** | new name |
   | 10 | Horizontal sweeper | **unknown** | new name |
   | 11 | Vertical moving spikes | sink to ground | differs |
   | 12 | horizontal moving block | horizontal back and forth | yes |
   | 13 | vertical moving block | up and down | yes |
   | 14 | end of level snake 1 | rapid back and forth (@todo) | ? |
   | 15 | vertical mover : follows man | rise or lower to meet Jazz | **exact** |
   | 16 | horizontal mover : 1 time | move across level | yes |
   | 17 | no alien : play sample once | **unknown** | new name |
   | 18 | no alien : loop sample | **unknown** | new name |
   | 19 | no alien : end sample | **unknown** | new name |
   | 20 | slime drop | **unknown** | new name |
   | 21 | destructable scenery | destructible block | **exact** |
   | 22 | random falling stones | fall at random spot and repeat | **exact** |
   | 23 | bouncing objects | **unknown** | new name |
   | 24 | shoot-then rolling | crawl and go downstairs (@todo) | ? |

   Of the 16 IDs both sources name, 13 agree (1 differs, 2 uncertain), so the enumeration survived
   from 1993 into Jazz; the 1993 names are good **candidate** identifiers for
   IDs OpenJazz leaves unknown (5, 9, 10, 17-20, 23) — to be confirmed against
   the dispatcher in JAZZ.EXE (seg 8 is the prime suspect).
2. **"Treasure" table = Jazz modifier IDs.** `array of string[20]`:
   0 nothing, 1 invulnerability, 2 extra energy, 3 full energy, 4 extra live,
   5 extra jump power, 6 platform, 7 no energy loss, 8 end of level.
   OpenJazz modifiers 1-5 (invincibility, health, full health, extra life,
   high-jump feet) match exactly; end-of-level moved to 27 in Jazz.
3. **Event record fields** shown by the editor — Name, Intel. type,
   Left/Right Walk begin/end, Left/Right Fire begin/end, Start X/Y, Facing,
   Hitpoints, Fire speed, Fire type, Score-Money, Treasure, Moving speed,
   Animation spd, Pattern, Horizon toggle, Sample num — correspond to the
   Jazz 32-byte event record (movement, left/right anim, left/right shoot
   anim, strength, bulletPeriod, bullet, points, modifier, speed, animSpeed,
   path, sound). Fire types: no fire, small fire, blue fire, boll, laser,
   4-angles, ballistics. Backgrounds: sprite/black/horizon/none.
4. **Shared low-level code**: the tweaked unchained-VGA 60 Hz mode set-up
   (G_MAIN 0x7481 ≡ Jazz 7:3743); Pascal `interrupt` timer/keyboard handlers
   with the same structure (port 60h scancode table); compiled sprites
   ("compiles sprites to special code … 5000 32x32 p/s", README Mar 1993) —
   the mechanism jazz-recomp observed in the CD build.
5. **Vocabulary/limits**: world → levels, 240 blocks per world, 4×4 solidity
   sub-blocks per block, events with trigger areas, attack "patterns"
   (= Jazz event paths), 60 fps tweaked mode, sample table, filenames
   editor, "level compiling".

Not shared: compiled code (TP 4.0 real mode vs BP 7 `$G+` DPMI), level
geometry (UGE 512×32 blocks vs Jazz 256×64), file formats in detail.

**Assessment:** high value for *naming* and for understanding the event
system; low value as byte-level evidence. Simpler 1993 routines (event
movement types, sprite compiler, VGA set-up) are worth reading before
reconstructing their Jazz counterparts.

## 3.3 External search (web)

See [02_versions.md](02_versions.md) §2.4 for the Usenet 1997 source-code
statement, the 2024 UGE release history and other development material.
