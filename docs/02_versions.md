# 2. Version history and cross-version relationships

## 2.1 Primary-source version history

From Epic's own `HELPME.DOC` (HH95 package, "VERSION HISTORY"):

| Version | Date | Epic's description |
|---|---|---|
| 1.0 | 8/1/94 | First public release |
| 1.1 | 8/15/94 | "Fixed a problem that made some computers freeze in the 'Loading' screen. Renamed many secret cheat codes." |
| 1.2 | (Oct 1994) | "First CD-ROM version. New video drivers/switches" |
| 1.3 | (Dec 1994) | "Jazz Jackrabbit Special Christmas Edition" (Holiday Hare 1994; reused for HH95) |

External sources (lixgame versions page, MobyGames, TASVideos, OpenJazz,
jazz-recomp) are summarised in `research/notes/versions_and_sources.md`
and §2.4.

## 2.2 Executables in hand (all distinct builds found so far)

Acquisition provenance: `assets/PROVENANCE.json` (URL, SHA-1/SHA-256
of every package, licence status). Packages were only unpacked and parsed;
nothing was executed.

| Build | Package(s) | JAZZ.EXE size | SHA-256 | Welcome / `{$D}` | System variant |
|---|---|---:|---|---|---|
| **v1.0** (exe 1994-07-30) | `assets/dos_v1.0_registered` (registered data, 6 episodes); `assets/dos_v1.0_shareware` (shareware, original 1994 dates) — **byte-identical exe** | 226,304 | `5318de18bb0869060dd14454e616dfd151055f9755eec77dbe4504e8cbbb5224` | "Welcome to Jazz Jackrabbit." / "…tel: +31-10-4679962" | BP 7.01 RTL |
| **v1.1** (8/15/94) | `assets/dos_v1.1` (registered, all 6 episodes; commercial licence text) | 227,328 | `b4468a872bcd9e57769276fa53e63b6b7356879e78e8fa87fffbbd365e688a70` | same | BP 7.01 RTL |
| **v1.3 HH94** (exe 1994-12-03 01:31:26) | `assets/dos_v1.3_hh94` (original dates), `assets/dos_v1.3_hh94_repack` (repack), `assets/dos_v1.3_cd` (CD, as `FILE0001.EXE`) — identical exe | 239,872 | `928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078` | "…version 1.3", `/?` options / "…fax:+31-10-4667327, cserve:74101,1577" | BP 7.01 RTL |
| **v1.3 HH95** (README 1995-10-17) | `assets/dos_v1.3_hh95` (shareware) | 239,616 | `7f622a30e504af3fb0149a11bc72a1e54a07c844b99646902835c14241c8e895` | same as HH94 | **stock BP 7.0** |
| v1.2 CD (1994-10-17 per jazz-recomp) | not acquired (commercial) | 234,752 (`FILE0001.EXE`, CRC32 74CAD44D) | — | — | unknown |
| **0.9 reviewer copy** (exe 1994-07-10 21:12:38) | `assets/dos_v0.9_reviewer` (jazz2online) | 226,560 | `75070b7f338bd2cae463e344e64f56ff69266e5b7dfeb268df9df56bde895ae4` | none / "…tel: +31-10-4679962" | BP 7.01 RTL |

Not executables of the game but shipped alongside: `RTM.000` and
`DPMI.000` are byte-identical in v1.0, v1.1, HH94 and HH95; `HELPME.EXE`
identical in all; `SETUP.EXE` 76,472 B (v1.0, v1.1) → 141,859 B (HH94, HH95).

Data-only distribution differences: the local `dos_v1.0_registered` (registered v1.0 data
for six episodes) and the shareware v1.0 share the same exe — **the
registered/shareware distinction is data, not code** (episodes enabled by
the presence of `LEVEL0.<world>` files; message "episode not available —
read the order info").

## 2.3 How the builds relate (binary evidence)

Reproduce: `python tools/verdiff.py A.EXE B.EXE` (outputs in
`research/data/verdiff_*.txt`). Percentages = share of A's instructions found
in order in the corresponding B segment (instruction shape, immediates and
addresses normalised).

| Segment | v1.0→v1.1 | v1.0→HH94 | HH94→HH95 |
|---:|---:|---:|---:|
| 1 (main+startup) | 97.7 | 85.9 | 96.9 |
| 2 (menus) | 99.8 | 79.5 | 99.1 |
| 3 (bonus) | 100.0 | 94.2 | **identical bytes** |
| 4 | 96.2 | 73.4 | identical |
| 5 (game loop) | 98.6 | 80.9 | identical |
| 6 (sound) | 100.0 | 96.1 | identical |
| 7 (VGA) | 97.2 | 95.5 | identical |
| 8 (events) | 100.0 | 82.7 | identical |
| 9 (MASI, Crt) | 100.0 | 89.6 | identical |
| 10 (System) | 99.9 | 99.9 | 99.0 (different RTL) |

* All four are one continuous code base: same 12-segment layout, same
  imports (KERNEL ×2, RTM 5/6/21), same unit-initialisation structure
  (11 game initialisers + System), same stub patch, same MASI 1.14a object,
  same `{$C}` attributes per segment.
* **HH95 is HH94 relinked**: code segments 3-9 are byte-identical; the only
  differences are relocation targets into System (whose routines moved), plus
  edits in segments 1 and 2 (text/config) and the description string.
  System is the only toolchain-visible change.
* v1.1 vs v1.0: small edits in segs 1, 2, 4, 5, 7 consistent with the
  documented loading-screen freeze fix and renamed cheats (e.g. the
  `APOLOGY MODE` and `COOL MODE` messages disappear; the debug switch
  `coolplay` becomes `lameplay`).
* v1.0 → v1.3: substantial growth (menus +23 %, event code +30 %) — CD
  options (`/VGA`, `/PATH=`, `/CONFIG`), Holiday Hare episode, extra
  behaviours; one unit moved from seg 4 to seg 7 by first-fit packing.

### Toolchain change between HH94 and HH95

v1.0, v1.1 and HH94 link a System unit that differs from BP 7.0's in exactly
two places (`python tools/sysdiff.py A.EXE 10 research/probes/p2/P2.EXE 2`):

1. startup/exit save and restore the DPMI **exception 10h** (FPU error) handler;
2. `LongShr`/`LongShl` (386 path) use full 32-bit `shl/shr edx` sequences
   instead of BP 7.0's `SHRD AX,DX,CL` / `SHLD DX,AX,CL` (incorrect for
   counts ≥16 — the 7.0 code in `RTL\LONG.ASM:169,190`).

HH95's System shows **no instruction differences** from BP 7.0's (only
routine ordering from smart linking), measured against a broad probe
(`research/probes/p2`). **Both changes are exactly the BP 7.01 RTL** (PROVEN:
7.01 RTL source and `TPP.TPL`, doc 06 §6.5). So the 1994 builds were linked
with BP 7.01's library; HH95 (Oct 1995) was relinked on an installation with
BP 7.0's library. Because HH95's game code is byte-identical to HH94's,
either the 1994 compiled units were reused, or BPC 7.0 and 7.01 generate
identical code for them — the prepared probe in doc 06 §6.5 decides which.

## 2.4 External release history

Source: `research/notes/versions_and_sources.md` (web research; every claim
there carries a URL). CRC32s of the four local builds were checked and agree
with that table: v1.0 `35723429`, v1.1 `9CA953E4`, HH94 `6C91A6EC`, HH95 `AC6EA9B5`.

| Build | Exe date | Size | CRC32 | Notes |
|---|---|---:|---|---|
| 0.9 reviewer copy | Jul 1994 | ≈226,560 | ? | pre-release; F8 debug camera, FPS counter, cheats |
| 1.0 shareware | 1994-07-30 | 226,304 | 35723429 | ≈180 cover discs checked carry this exe |
| 1.1 shareware | 1994-08-10 | 227,328 | 9CA953E4 | |
| 1.0 registered floppies | 1994-08-10 | 227,328? | — | **STRONG** = 1.1 exe (one full-hash match); confirm from TGOD disk images |
| 1.2 CD ("good"/"bad" discs) | 1994-10-17 | 234,752 | 74CAD44D | `FILE0001.EXE`; CD `JAZZ.EXE` is a 3,680-byte launcher |
| 1.3 Holiday Hare '94 | 1994-12-03 | 239,872 | 6C91A6EC | |
| 1.3 CD re-pressings and **GOG** | 1995-01-20 | 239,872 | 6C91A6EC | **byte-identical to HH94** (full hash on discmaster); GOG patches touch data only |
| 1.3 shareware (`1jazz13.zip`, 1995-06-23) | 1994-12-03 | 239,872 | 6C91A6EC | inner exe **= HH94 exe** (checked 2026-12-09, `assets/dos_v1.3_shareware`) |
| 1.3 Holiday Hare '95 | 1995-09-28 | 239,616 | AC6EA9B5 | **canonical target** (doc 08) |

So there are six known distinct engine exes (0.9, 1.0, 1.1, 1.2, 1.3-1994,
1.3-1995). No other betas, OEM or language-specific exes were found
(languages are data on the CDs). A few unexplained variants (one 227,426-byte
1.1-era exe, three HH95-sized exes with other hashes) are probably patched or
cracked copies; unverified.

Toolchain statements from outside sources: none first-party (one forum post
says "Turbo Pascal"). RGB Classic Games' "LZEXE" label is wrong — the local
file has no packer (doc 01). `RTM.000`/`DPMI.000` sizes match Borland's
1993 `NEWRTM.ZIP` update (size only).

Arjan Brussee's 21 Oct 1997 rec.games.programmer post promising to release
the Jazz 1 source "in about a month" is **confirmed**; the release
**almost certainly never happened** (no download on archived orangegames.com
pages 1998-2001; later community statements say it is unavailable).
Details in doc 03 and the notes.
