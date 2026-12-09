# 11. Bootstrap material: library sources, symbols and other clues

What exists that can seed the reconstruction beyond the executables themselves.
Labels: **PROVEN / STRONG / HYPOTHESIS / UNKNOWN**; "searched, not found" ≠ "confirmed absent".

## 11.1 Sources we have (directly usable)

| Material | Covers | Status / use |
|---|---|---|
| BP 7.01 RTL source (`C:\tools\bp701\RTL`, from the "Run-time Library Source Code" disk) | System, Crt, Dos, … as linked into Jazz (seg 10 System; Crt at the end of seg 9) | **PROVEN** match at instruction level (doc 06 §6.5). Not reconstructed: linked from 7.01 `TPP.TPL` as-is. |
| BP 7.01 `TPP.TPL` + compiler | the library units and code generation | **PROVEN** (library), **STRONG** (compiler = 7.0 on probe). |
| Same-source MASI copy in `SETUP.EXE` (Borland C++ 1993 program shipped with every Jazz release) | the "Generic MASI Interface Routines v1.14a" object | **PROVEN** same source: banner strings identical, "Compiled on: 07/13/94 19:16:02" (Jazz) vs "19:15:35" (SETUP) — assembled 27 s apart, i.e. one source built twice (Pascal and C variants). Jazz's MASI object starts at `9:31E9` (strings, data words at `9:3255-3274`, then 386 `ENTER` routines) and ends before Crt (~`9:375E`). 8-instruction windows match SETUP only in `9:31EC-9:346D`; the rest (`9:346D-375E`) appears only in Jazz → probably Epic's own TASM code or Pascal-only entry points. Use: second witness for the MASI part when writing the TASM source; the calling-convention differences between the two copies show which parts are conditional. The stamp `07/13/94 19:16:02` is identical in v1.0, v1.1, HH94 and HH95 (object never reassembled after 13 July 1994); the 0.9 reviewer build (exe 1994-07-10) has **no** MASI banner (only "Sound System: Joshua Jensen"), so the v1.14a object postdates it. |

| **EPICTEST `PLAY2.EXE`** (Jensen's MASI test player, Turbo Pascal 7 real mode, 1994; `research/reference/epictest`) | Jazz's **MASI Pascal unit `9:21DB`-`9:31E8`** and the MASI object `9:31E9`-`375E` | **PROVEN** common source, routine by routine (doc 12): every Jazz routine in the range has a counterpart except 3 Jazz-only object items, and the object's driver stubs carry functions 0-28 in the same order. 0 % coverage of seg 9 before `9:21DB`. PLAY2 is an **earlier MASI version** in **real mode**: record layouts differ, it has no banner, and it lacks the DPMI code. It is a **secondary matching witness, not a target**. ~5.5 KiB of seg 9 is third-party (Jensen) code. |
| `CONVERT.EXE` (EPICTEST, TP 7) | PSM chunk-ID constants, Crt | **not** a MASI code witness: no routine matches better than PARTIAL (doc 12 §12.1). |
| Jensen's TASM sources: PPS 1.10 (1992), GUSMOD/GTSR 2.11 (1993-94), PS16FORM (1993) (`research/reference/jensen_*`) | style and conventions of the MASI asm object | **PROVEN** author conventions: TASM **IDEAL** mode, `model Small,Pascal` / `model MDL,pascal`, `jumps`, build switches `/ml /m2 /zi /x` (GUSMOD), `/mx /zi /m` (PPS makefile); PPS readme names TASM 2.01. `JUMPS` + multi-pass may leave NOP padding after short jumps — check in Jazz's object to pin the switches. No MASI routine found verbatim yet. |

## 11.2 Symbol material

| Material | Status |
|---|---|
| TDInfo / MAP / TDS for any Jazz build | **searched, not found** in all 7 builds now in hand (0.9, 1.0, 1.1, 1.3-94, 1.3-95 and the 1.3 shareware copy): no `FB 52` or `NBxx` signature, all padding zero. |
| `LBM.EXE` (UGE 1993) TDInfo 2.8 | **PROVEN** — parsed with the new `tools/tdinfo.py`: modules `ReadLBMTest`, `VGA29`, `Dos`, `Crt`, `System`; named procedures `LoadLBM`, `Help` (main), `Palette`, `SetPage`, `FileExist`, `SetUpMode` (VGA29), + 257 variable/type names. Searching Jazz for these six bodies: only `FileExist` has a plausible counterpart (30 of 44 instructions in runs ≥ 4, around `6:30CB`); the others do not carry over. So the 1993 symbols give **vocabulary and style, not addresses**. |
| UGE `G_EDIT.EXE` enum tables | **PROVEN** names for Jazz event/movement IDs (doc 03). Best naming source for the event code. |
| UGE `GAMEPACK.ARJ` / `GAMEUPD1.ARJ` | Password-protected ("garbled") ARJ archives; header listing only (no password known, not opened). Contents per headers: older `G_MAIN.EXE` (21,856 B), `G_EDIT.EXE` (29,069 B), `LBM.EXE` (14,017 B), `DIET.OVL`, levels, palettes, `README`, `PLAYGUID.TXT`; `GAMEUPD1` holds the same-size `G_MAIN/G_EDIT/LBM` as the loose files plus an unprotected `BUG.TXT`. Only useful if the uploader can supply the password. |
| 0.9 reviewer debug text | Strings `vidmem`, `spritecode`, `Compiled on`, ` seg:`, ` ofs:`, `memavail` next to each other — a developer info screen (build date, memory and code-size readouts) that the release builds drop. Useful names for the matching debug routines in seg 1/2 of the 0.9 build. |
| Debug strings in the game | `coolplay` (v1.0) / `lameplay` (v1.1) debug switch, "Debug mode on." message; the 0.9 reviewer build has F8 debug camera / FPS counter per external sources — feature names only. |

## 11.3 New builds acquired in this pass

| Build | Folder | JAZZ.EXE | Notes |
|---|---|---|---|
| 0.9 reviewer copy (1994-07-10) | `assets/dos_v0.9_reviewer` | 226,560 B, `75070b7f…5ae4` | Same toolchain as the 1994 releases (7.01 System, identical stub, 12 segments, `{$D … tel: +31-10-4679962}`), no symbols. 85–99.8 % per-segment similarity to v1.0 (`research/data/verdiff_v09_v100.txt`). Ships `MACRO.1-4` (probably recorded demo input) — useful later as deterministic test input. Text: "REVIEW COPY ONLY - NOT FOR DISTRIBUTION". |
| Shareware 1.3 (`1jazz13.zip`, 1995-06-23) | `assets/dos_v1.3_shareware` (zip only) | inner `JAZZ.EXE` = `928d2623…8078` | Self-extractor read with 7-Zip, never executed. **Independent original copy of the canonical target**, with the original 1994-12-03 01:31:26 date. |

## 11.4 Third-party tools seen in the BP 7.01 package (not used by Jazz, but relevant risks)

* **SPO 1.20** ("Sally Tpu Peephole Optimizer", Morten Welinder 1993-94) rewrites compiled
  `.TPU/.TPP` code. If Epic had used it, plain BPC output would not match. No evidence so far
  (System/Crt are stock 7.01; the code-generation probe matched); keep in mind if a unit shows
  peephole-style differences.
* **BPL 1.6** (fast replacement `TPP.TPL`, Aug 1994) — not used: Jazz's System equals stock 7.01.
* `Bpc79h.exe` — Borland Pascal "7.9h" beta (1994-09-26, Delphi precursor); irrelevant.

## 11.5 Web search results

Full notes with URLs: `research/notes/bootstrap_sources.md` (nothing downloaded or run).

| Lead | Status | Value |
|---|---|---|
| MASI source / SDK / Pascal unit / API doc | **searched, not found** (discmaster: no MASI.PAS/TPU/OBJ/ASM/INC/H/LIB/DOC; "Generic MASI" appears nowhere public) | — |
| Joshua C. Jensen's own released TASM sources: **PPS v1.10** "Protracker Playing Source" (1992, TASM 2.01 IDEAL mode; README says he linked it into C and Pascal as external procedures), **GUSMOD/GTSR 2.11** (`GMSRC211.ZIP`, 1993-94, in the Gravis SDK 2.22 examples, incl. `CPER.PAS`), **PS16FORM.LZH** (1993, Protracker Studio 16 = PSM ancestor, with `MODLOAD.ASM`, `MUSIC.INC`) | **CONFIRMED** to exist (discmaster) | **Best lead**: same author, assembler and era as the MASI object — style, naming, `ARG`/`IDEAL` conventions, possibly shared routines; helps pick the TASM version. |
| MASI driver format (`MDRV*.MUS`: `FE "REAL16" FE`, 12-char name, entry +28h, settings +30h), documented by Epic Pinball static recomps | **CONFIRMED** | Explains the runtime interface the MASI object calls. Jazz ships the `MDRV*D` family (D = DPMI build? unverified); Epic Pinball/OMF/EPICTEST ship `MDRV*R`. |
| Other MASI-linked programs: EPICTEST `PLAY*.EXE`, Epic Pinball 2.x, Extreme Pinball, OMF 2097, Silverball | exist; not checked for the "Generic MASI" object | Cross-witnesses to separate library bytes from game code. |
| Tyrian | uses Loudness Sound System, **not MASI** (STRONG; corrects an earlier note) | none for MASI. |
| jazz-recomp symbols | **CONFIRMED none** (automatic code map, no names) | runtime/interrupt notes only. |
| Naming sources: OpenJazz `jj1level.h` / `jj1standardevent.cpp`, `Format-events.txt` (behaviours 0-65, modifiers 0-43), missingno7/jazzed `event_semantics.py`, moddingwiki JJ1 format pages | **CONFIRMED** | field and behaviour names for the event code and level records. |
| JJ1 Ghidra/IDA databases, memory maps, trainer address lists, magazine preview builds, MAP/TDS files | **searched, not found** | — |
| Arjan Brussee public code; `VGA29.PAS` | **searched, not found** (he came from the demo group Ultra Force) | — |
| asiekierka **Reconstruction of ZZT** (byte-identical TP 5.5 rebuild of an Epic game) | **CONFIRMED** | closest methodological precedent. |
| Third-party Pascal libraries (TurboPower Object Professional, SWAG keyboard/timer/Mode-X snippets) | available | only if a Jazz routine turns out to be pasted verbatim. |
| A 1996-12-24 CD exe of 239,872 B (from an `rte200-fix` repo) | unverified | same size as HH94; 1996-12-24 is the archive repack date seen elsewhere, so probably the HH94/CD 1.3 exe again. |

Another injected page: `tcrf.net/Prerelease:Jazz_Jackrabbit_(DOS)` returned text addressed to AI
agents (instructions unrelated to the article). It was ignored; read it manually in a browser.

## 11.6 Acquired for reference (2026-12-09)

`research/reference/` (provenance: `research/reference/PROVENANCE.json`; archives extracted with
7-Zip, nothing executed): `jensen_pps110` (PPS110.LZH), `jensen_gmsrc211` (GMSRC211.ZIP from the
Gravis SDK 2.22), `jensen_ps16form` (PS16FORM.LZH), `epictest` (EPICTEST.ZIP, x2ftp mirror).
Not acquired: Epic Pinball 2.x, Extreme Pinball, OMF 2097 (further MASI witnesses; only worth
it if PLAY2 leaves gaps in the MASI asm object).
