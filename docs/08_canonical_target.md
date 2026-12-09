# 8. Canonical matching target

> Revision 2 (2026-12-09). The first version of this document chose the
> Holiday Hare 1995 build because it was the only one whose runtime library
> matched a toolchain we had. Borland Pascal 7.01 has since been acquired
> (doc 06 §6.5): its RTL accounts *exactly* for the System unit of the 1994
> builds. That removes the reason for the 1995 choice, and the choice was
> re-evaluated below.

## 8.1 Decision

**Canonical oracle: `JAZZ.EXE` version 1.3 as first released in Holiday
Hare 1994 (the "Christmas Edition"), byte-identical to the game executable
on the CD 1.3 re-pressings and in the GOG release.**

| Field | Value |
|---|---|
| Filename | `JAZZ.EXE` (same bytes ship as `FILE0001.EXE` on CD 1.3 / GOG) |
| Game version | 1.3 ("Welcome to Jazz Jackrabbit. version 1.3"; HELPME.DOC "Version 1.3"; HELPME version history: "1.3 Jazz Jackrabbit Special Christmas Edition") |
| Distribution | Jazz Jackrabbit Christmas Edition / Holiday Hare 1994, Epic MegaGames shareware (LICENSE.DOC permits shareware distribution) |
| Size | 239,872 bytes |
| SHA-256 | `928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078` (CRC32 `6C91A6EC`) |
| Original exe date | 1994-12-03 01:31:26 (zip member date in the original-dated package below) |
| Provenance | archive.org item `msdos_jazzxmas_shareware`, file `msdos_jazzxmas_shareware.zip` (1,446,421 B, SHA-1 `b2152914fa6b08264e99b63e3a9c634403993f26`, SHA-256 `09bc8991…46fc`), stored at `assets/dos_v1.3_hh94/`. A second, repacked copy (`msdos_Jazz_Jackrabbit_-_Holiday_Hare_1994_1994`, `assets/dos_v1.3_hh94_repack/`) contains the identical exe. External CD index: CD 1.3 `FILE0001.EXE` (1995-01-20) has the same full hash. Third independent copy with the original date: inside the shareware 1.3 self-extractor `1jazz13.zip` (`assets/dos_v1.3_shareware`). |
| Format | MZ `16STUB` (BPC's own stub, loader names patched to `rtm.000`/`dpmi.000`) + 16-bit NE, linker 6.1, 12 segments (10 code / DGROUP / STACK 16 KiB), 3,025 relocations, imports KERNEL & RTM by ordinal, `{$D Game System by Digital Dimensions fax:+31-10-4667327, cserve:74101,1577}`; no overlay, no debug info, all padding zero |
| Runtime dependencies | `RTM.000` (108,846 B, `bf42b4a1…`) and `DPMI.000` (65,376 B, `d6dddcdb…`) = BP 7.01's `RTM.EXE` and `DPMI16BI.OVL`, byte-identical; DPMI host, 386+ CPU, VGA |
| Toolchain | Borland Pascal **7.01**: RTL (`TPP.TPL` 1993-03-09) **PROVEN** — System and Crt match at instruction level; compiler: BPC 7.0 and 7.01 generate byte-identical code on a broad probe (STRONG, doc 06 §6.5), so either reproduces it. `BPC -CP`, `{$G+}`, per-unit `{$C}` attributes, MASI 1.14a TASM object |

Action for the next phase: copy this file into the project's immutable
oracle location (e.g. `oracle/JAZZ.EXE`, hash-pinned, read-only) — not done
in this phase so that the decision can be reviewed first.

## 8.2 Why this build

1. **One consistent toolchain.** Every part of this exe whose origin can be
   tested points to a single BP 7.01 installation: System and Crt equal 7.01's
   `TPP.TPL`, and the shipped RTM/DPMI files are 7.01's. A from-source
   build with one compiler is the natural historical build.
2. **HH95 is a mixed-toolchain relink of this build.** HH95's code segments
   3-9 are byte-identical to HH94's, but its System comes from BP 7.0's
   `TPP.TPL`. So in Oct 1995 the same code was linked on an installation with
   the older 7.0 library. Either the 1994 units were reused as compiled, or
   BPC 7.0 happens to generate identical code. In every case HH95 is at most
   as reproducible as HH94, never more, and it represents an atypical build state.
3. **Most widely distributed 1.3 executable.** The same bytes are the game exe
   of Holiday Hare 1994, the CD 1.3 re-pressings and the current GOG release.
4. **Most complete engine** (as before): contains the v1.1 fixes, the CD
   options (`/VGA`, `/PATH=`, `/CONFIG`), all six episodes plus the Holiday Hare
   episode. Best basis for a later native port.
5. **Original-dated, freely distributable package** with a public hash-identified
   copy; second independent copy agrees.
6. **No structural obstacles:** no packer, overlay, debug trailer or residue;
   the only post-link step is the documented stub filename patch.

## 8.3 Rejected candidates

| Candidate | Reason not chosen (kept as auxiliary reference) |
|---|---|
| v1.3 HH95 (239,616 B, `7f622a30…e895`, exe 1995-09-28) | Previous choice. Same game code as the target, relinked with BP 7.0's RTL (doc 02 §2.3). Becomes a cheap **secondary oracle**: same sources + 7.0 `TPP.TPL` + the 1995 text/config edits in segs 1-2. |
| v1.0 (`assets/dos_v1.0_registered/JAZZ.EXE`, 226,304 B, `5318de18…`) | First release, same 7.01 toolchain, but older engine (no CD options, Holiday Hare episode or later fixes; has the documented loading-screen freeze). Planned follow-up target via conditional compilation (73-99 % per-segment similarity to 1.3). |
| v1.1 (227,328 B, `b4468a87…`) | Superseded; only copy found carries commercial-licence text. |
| v1.2 CD (`FILE0001.EXE`, 234,752 B) | Not acquired (commercial); superseded by 1.3; jazz-recomp's target, useful for address cross-reference. |
| GOG release | Contains the target exe (and the HH95 exe) unchanged per external research; not separately needed. |
| 0.9 reviewer copy | Pre-release with debug features; naming/debug evidence only. |
| UGE G_MAIN/G_EDIT (1993) | Different compiler (TP 4.0) and engine generation; naming/algorithm evidence only. |

## 8.4 Remaining uncertainties and risks for this target

* **Compiler (B1, resolved on a probe).** BPC 7.0 and 7.01 produced
  byte-identical output for `CG.PAS`; constructs not covered by the probe
  remain a small residual risk.
* **MASI 1.14a object** (third-party TASM code in seg 9) — no source known;
  needs TASM reconstruction and assembler-version identification.
* **Other TASM objects** (TASM-encoded prologues) — assembler version unknown.
* **Unit boundaries** inside packed segments only partly determined.
* Shareware data contains only episode 1 + Holiday Hare levels; use
  `assets/dos_v1.0_registered` registered data for testing other episodes.
