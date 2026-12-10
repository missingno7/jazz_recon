# 1. Asset and executable inventory

Reproduce: `python tools/inventory.py assets --csv research/data/assets_inventory.csv`
(full listing with SHA-256 for every file: `research/data/assets_inventory.txt` / `.csv`).
`assets/` is treated as immutable; nothing in it was modified. Game packages downloaded
during research were added as new folders (provenance: `assets/PROVENANCE.json`); every
extracted file was checked byte-identical to its zip. The ARJ archives
were listed but not extracted (they are password-garbled, see below).

## 1.1 What is in `assets/`

| Directory | Content | Identity |
|---|---|---|
| `assets/dos_v1.0_registered/` | Jazz Jackrabbit **v1.0** (Aug 1994) DOS game: `JAZZ.EXE`, `RTM.000`, `DPMI.000`, `SETUP.EXE`, `HELPME.EXE`, all six episodes of data (`LEVEL{0,1,2,3}.0nn`, `BLOCKS/SPRITES/PLANET.000-023`, `*.0SC`, `*.PSM`, MASI `MDRV*.MUS`), v1.0 shareware docs (`VENDOR.DOC` "Version 1.0", `HELPME.DOC` "Version 1.0", `ORDER*.DOC`, `SYSOP.DOC`), `FILE_ID.DIZ` ("Jazzy The Jack-Rabbit 5/5", a scene-style 5-disk label). | Game files dated 1994-05..1994-08-01; JAZZ.EXE 1994-07-30 14:24:52. |
| same dir, non-original | `README.txt`, `COPYING.txt`=`gpl.txt`, `SDL.dll`, `SDL2.dll`, `modplug.dll`, `zlib.dll`, `stderr.txt`, `stdout.txt` (OpenJazz Windows build leftovers); `CONFIG.000`, `SOUNDCRD.INF`, `MDRV004D.MUS` dated 2014 (user configuration written by SETUP/the game); `JAZZ.zip` (2026, contains only `JAZZ.EXE`, byte-identical to the loose one, zip timestamp 1994-07-30 13:24:52). | Not research material, except the config files as runtime samples. |
| `assets/dos_v1.0_registered/jazzjrabbit/` | empty | — |
| `assets/dos_v0.9_reviewer/` | *Added.* 0.9 pre-release review copy: `jj1-reviewer-copy.zip` + 68 members (incl. `MACRO.1-4`). | jazz2online download 9507; original member dates (JAZZ.EXE 1994-07-10). "Not for distribution" text; keep local. |
| `assets/dos_v1.3_shareware/` | *Added.* `1jazz13.zip` only (self-extractor `JAZZ1X.EXE`); its JAZZ.EXE is the HH94 exe, all other contents duplicate other folders, so it is not unpacked. | classicdosgames.com; JAZZ1X.EXE 1995-06-23. |
| `assets/universal game editor/` | Arjan Brussee's 1993 "VGA game system beta, Epic megagames internal version" + "Universal Game Editor": `G_MAIN.EXE`, `G_EDIT.EXE`, `LBM.EXE`, `DIET.OVL`, `G_HELP.TXT`, levels, sprites, blocks, LBM/BBM art, `GAMEPACK.ARJ`, `GAMEUPD1.ARJ`. | Loose files have 2026 mtimes (copied); ARJ member dates 1990-12..1993-03-12. |
| `assets/dos_v1.0_shareware/` | *Added 2026-12-09.* v1.0 shareware (episode 1): `jazz-sw.zip` + its members extracted next to it. | archive.org `ayers-software-repair-jazz-jackrabbit`; original member dates (JAZZ.EXE 1994-07-30); JAZZ.EXE byte-identical to `dos_v1.0_registered`. |
| `assets/dos_v1.1/` | *Added.* **Registered v1.1**, all six episodes (LEVEL0.000-023); `Jazz_Jackrabbit_1994.zip` + members. Game data identical to `dos_v1.0_registered` except `LEVEL0.019` (2 bytes) and `LEVEL0.020` (16,580 B vs 7,643 B); includes save games `SAVE.0-3`. | archive.org `msdos_Jazz_Jackrabbit_1994`; repacked dates (1996-12-24); licence text says commercial, keep local only. |
| `assets/dos_v1.3_hh94/` | *Added.* Holiday Hare 1994 / Christmas Edition shareware, v1.3: `msdos_jazzxmas_shareware.zip` + members. **Contains the canonical JAZZ.EXE** (doc 08). | archive.org `msdos_jazzxmas_shareware`; original member dates (JAZZ.EXE 1994-12-03 01:31:26). |
| `assets/dos_v1.3_hh94_repack/` | *Added.* Second copy of Holiday Hare 1994; same JAZZ.EXE and game data, but different shareware documents (its HELPME.DOC says "Version 1.1"), plus `CONFIG.000`, `OMBUDSMN.ASP`, `ORDER_DE.DOC`, `.INI`. | archive.org `msdos_Jazz_Jackrabbit_-_Holiday_Hare_1994_1994`; repacked dates. Kept because its non-exe contents differ. |
| `assets/dos_cd/JCD.ISO`, `assets/dos_v1.3_cd/` | *Added 2026-12-10 by the owner.* A v1.3 CD image (volume JAZZCD, 1997-02-06) and its 335 Jazz files. **`FILE0001.EXE` (1995-01-20) is byte-identical to the canonical JAZZ.EXE**; the CD's own `JAZZ.EXE` (3,680 B) is a launcher. Complete data for this executable: worlds 0-23, the CD worlds 30-41 and Holiday Hare 50-52. Level, block and sprite data equal v1.1's and HH94's, except `LEVEL0.017` and `LEVEL1.017` (1994-10-15); `BONUS.PSM`, `ENDING.000` and the ORDER, INSTRUCT and STARTUP scenes differ from HH94's; MACRO.1-4 are v1.1's. `LEVEL7.030` cannot be loaded: it is the editor's copy of LEVEL0.000, with the original event, animation and shot names. Other products on the CD were not extracted. | owner's CD image. |
| `assets/dos_v1.3_hh95/` | *Added.* Holiday Hare 1995 shareware, v1.3 relink (exe 1995-09-28 per external index). | archive.org `msdos_Jazz_Jackrabbit_-_Holiday_Hare_1995_1995`; repacked dates. |

The local `dos_v1.0_registered` set is a **registered-content v1.0 distribution** (all 6 episodes'
levels present) packaged with the v1.0 shareware documents. Which retail/shareware
package it corresponds to exactly is discussed in [02_versions.md](02_versions.md).
Folder renamed from `dos_v1` to `dos_v1.0_registered` on 2026-12-09 after comparison with
the downloaded packages: it is **not a duplicate**. All its game data equals the registered v1.1
package except `LEVEL0.019` (2 bytes differ) and `LEVEL0.020` (7,643 B here, 1994-07-28, vs
16,580 B in v1.1); its JAZZ.EXE is the v1.0 exe. So it is the only copy of a v1.0-era registered
data set (whether `LEVEL0.020` is an earlier level or a damaged file is unverified). Its
non-original files (OpenJazz DLLs, `stdout/stderr.txt`, `JAZZ.zip`, user `CONFIG.000`) were left in place.

## 1.2 Executables (unique by SHA-256)

| File | Size | SHA-256 | Format | Toolchain / identity (evidence) |
|---|---:|---|---|---|
| `dos_v1.0_registered/JAZZ.EXE` | 226,304 | `5318de18bb0869060dd14454e616dfd151055f9755eec77dbe4504e8cbbb5224` | MZ stub + **NE** (16-bit DPMI, Borland RTM) | Borland Pascal 7.x `BPC -CP` (see [06](06_toolchain.md)) |
| `dos_v1.0_registered/RTM.000` | 108,846 | `bf42b4a18cdc5793…` | MZ | Borland "RTM loader version 1.1 (c) 1990-93", file date 1994-02-05; renamed RTM.EXE. Byte-identical to Borland Pascal **7.01**'s `RTM.EXE` (`C:\tools\bp701\BIN\RTM.EXE`, acquired 2026-12-09); BP 7.0 has RTM 1.0, 85,998 B; TASM 4.0 has a different RTM 1.1, 109,022 B. |
| `dos_v1.0_registered/DPMI.000` | 65,376 | `d6dddcdbcc7a14f6…` | MZ | "Borland DPMI (286)" host, 1994-02-05; renamed DPMI16BI.OVL. Byte-identical to BP **7.01**'s `DPMI16BI.OVL`; not BP 7.0's (63,504 B). |
| `dos_v1.0_registered/SETUP.EXE` | 76,472 | `1603fdf75d79183b…` | MZ | "Borland C++ - Copyright 1993" runtime + "Generic MASI Interface Routines v1.14a" (MASI sound setup). |
| `dos_v1.0_registered/HELPME.EXE` | 15,360 | `39faa46dd6027211…` | MZ | Epic's generic doc viewer; Turbo Pascal 5.5 System (90.6 % instruction-shape match vs TP 5.5 probe, 87 % TP 5.0, 58 % TP 6.0). |
| `uge/G_MAIN.EXE` | 40,816 | `dc250d4fb47dd954…` | MZ | 1993 engine. **Turbo Pascal 4.0** (97.2 % shape match vs TP 4.0 probe; 80 % TP 5.0, 55 % TP 6.0, 42 % TP 7.0). Real mode. |
| `uge/G_EDIT.EXE` | 55,696 | `fac1f39877baee16…` | MZ | 1993 editor. **Turbo Pascal 4.0** (96.2 %). |
| `uge/LBM.EXE` | 15,876 | `ecf8bff5eb99215e…` | MZ + 6,596 B trailer | "Digital Dimensions: Fast-o-DP-o-viewer". **Turbo Pascal 7.0** real mode (90.4 %), **with appended Turbo Debugger symbol table** (magic `FB 52`, version 0x0208): source `VGA29.PAS`. |
| `uge/DIET.OVL` | 10,448 | `d2c31315718fd3bf…` | MZ | DIET 1.x compressor (T. Matsumoto) used by G_EDIT to pack block data; Turbo C. Third-party. |

Duplicates: `JAZZ.zip!JAZZ.EXE` = `JAZZ.EXE`; `SPRITES.000`=`SPRITES.001` (UGE);
`PLANET.018..023` identical; `SOUNDS.001..003` identical.

**There is exactly one Jazz Jackrabbit game executable available locally.**
All cross-version work therefore depends on acquiring further builds
(see [02_versions.md](02_versions.md)).

## 1.3 UGE archives

`GAMEPACK.ARJ` (45 members, 1990-12-28..1993-03-11) and `GAMEUPD1.ARJ`
(4 members, 1993-03-12) are ARJ-garbled (password) archives. The loose files are
their decrypted contents: `GAMEUPD1` supplied the loose `G_MAIN.EXE` (40,816),
`G_EDIT.EXE` (55,696), `LBM.EXE` (15,876) and `BUG.TXT`; everything else matches
`GAMEPACK` member sizes. Only three members are therefore not available in
plain form: the 11-Mar-1993 **compressed** builds `G_MAIN.EXE` (21,856),
`G_EDIT.EXE` (29,069), `LBM.EXE` (14,017) inside `GAMEPACK.ARJ`
(README.NEW: "here is a un-compressed-exe file"). They are one day older and
compressed; low research value unless the password turns up.

## 1.4 JAZZ.EXE layout summary

Reproduce: `python tools/neinfo.py assets/dos_v1.0_registered/JAZZ.EXE` (saved in
`research/data/jazz_v100_ne.txt`, `.json`).

* MZ stub 0x0000-0x0E3D: Borland `16STUB`, byte-identical to the stub BPC 7.0
  writes, except the loader file names `rtm.exe`→`rtm.000`, `dpmi16bi.ovl`→`dpmi.000`
  (11 bytes at 0xBA8-0xBB7, zero-filled). Post-link patch.
* NE header at 0x0E3E: linker 6.1, flags 0x030A, exetype 1, expected Windows
  version 3.00, alignment shift 8, CRC 0, CS:IP = 1:0002, SS:SP = 12:2000,
  autodata = segment 11, heap 0, stack 0 (stack is segment 12, 8 KiB).
* Module name `JAZZ`; non-resident description (from `{$D …}`):
  **"Game System by Digital Dimensions tel: +31-10-4679962"**.
* Module references: `KERNEL`, `KERNEL`, `RTM` (two distinct KERNEL entries),
  imports by ordinal only (KERNEL 15,17,18,19,21,91,114,132,171,174-177,181,182,184,185,193; RTM 5,6,21). No entry table, no exports, no resources.
* 12 segments: 10 code (193,681 bytes), 1 data (5,556 initialised / 60,350 in memory), 1 stack (8,192, no file data). 2,727 relocation records.
* Every gap between segments and the 66-byte tail are zero; the file ends at
  0x373BE, padded to 0x37400. **No overlay, no appended debug information,
  no residue.**

| Seg | Type | File off | Size | NE flags | Relocs | Content (evidence) |
|---:|---|---:|---:|---|---:|---|
| 1 | CODE | 0x01000 | 16,307 | 0x1D10 | 464 | main program body at 1:0002 + packed units (startup, memory/CPU checks, "Debug mode on.") |
| 2 | CODE | 0x05F00 | 25,514 | 0x1D10 | 573 | one unit (menus, options, key setup, load/save, episodes) |
| 3 | CODE | 0x0D500 | 22,083 | 0x1D10 | 204 | one unit (bonus levels: BONUSMAP, GEMS, TIME UP) |
| 4 | CODE | 0x13200 | 16,233 | 0x1D10 | 282 | ≥2 units (planet intro, in-game menu, save/load, anim, sound-card init) |
| 5 | CODE | 0x17B00 | 38,180 | 0x0D50 | 345 | one unit, PRELOAD/non-discardable (main game loop, cheats, score screen) |
| 6 | CODE | 0x21B00 | 15,584 | 0x0D50 | 181 | ≥3 units, PRELOAD (sound/samples, music, fatal error) |
| 7 | CODE | 0x25E00 | 14,823 | 0x1D10 | 313 | ≥1 unit (VGA/Mode-X, macros/demo playback) |
| 8 | CODE | 0x2A200 | 21,426 | 0x1D10 | 167 | one unit (event/object behaviour code, little text) |
| 9 | CODE | 0x2FB00 | 16,338 | 0x1D10 | 176 | MASI interface unit + linked MASI 1.14a object code (13-Jul-1994) + **Crt** |
| 10 | CODE | 0x34100 | 7,193 | 0x0D40 | 21 | **System** (BP7 protected-mode RTL) |
| 11 | DATA | 0x35E00 | 5,556 / 60,350 | 0x0D41 | 1 | DGROUP: typed constants (System's last, at 0x1562), then variables |
| 12 | DATA | — | 0 / 8,192 | 0x0C41 | 0 | STACK |
