# 6. Compiler and toolchain evidence

Legend: **PROVEN** = demonstrated byte-level; **STRONG** = several independent
indications; **HYPOTHESIS** = consistent but untested; **UNKNOWN**.

## 6.1 JAZZ.EXE (the game)

| Claim | Status | Evidence (reproducible) |
|---|---|---|
| Linked by Borland Pascal 7.x `BPC -CP` (16-bit DPMI target, NE run by RTM) | **PROVEN** | Probe `research/probes/p1/P1.PAS` compiled with `C:\tools\bp70\BIN\BPC.EXE -CP -GD` produces the identical 3,646-byte `16STUB` (same CS:IP 000D:0901, NE at 0xE3E) — Jazz differs in exactly 11 bytes (loader filenames). NE header fields identical: linker 6.1, flags 0x030A, exetype 1, winver 3.00, align 8, CRC 0, `KERNEL`/`RTM` ordinal imports. Every code segment starts with a word equal to its own segment number (BPC -CP signature, see t602 notes). |
| Main program is a separate tiny module whose body starts the code image | **PROVEN** | Entry 1:0002 = InitTask (KERNEL.91), then 11 far calls to unit initialisers + System init, then body `push bp; mov bp,sp; call 1:236B; call 2:6063; leave`, then Halt(0). |
| Module description directive `{$D Game System by Digital Dimensions tel: +31-10-4679962}` | **PROVEN** | Non-resident name table; reproduced verbatim by the probe (directive must follow the `program` header). |
| Crt = stock BP 7.0 Crt | **PROVEN** | Jazz 9:3997–9:3FD2 (0x63B bytes) vs probe Crt (0x63B bytes): 174 differing bytes, all of them DS operand addresses or in-segment offsets of Crt's own routines; zero instruction differences. |
| System in v1.0 / v1.1 / HH94 = BP 7.0 System **plus two changes**: DPMI exception-10h save/restore, and 32-bit `LongShr`/`LongShl` replacing 7.0's `SHRD AX,DX,CL`/`SHLD DX,AX,CL` | **PROVEN: = BP 7.01 RTL** (§6.5) | `python tools/sysdiff.py assets/dos_v1.0_registered/JAZZ.EXE 10 research/probes/p2/P2.EXE 2` (P2 = broad System-coverage probe built with local BPC 7.0). Startup 10:0072 inserts `mov ax,0202h; mov bl,10h; int 31h; mov [SaveExc10],dx/cx`; exit 10:013D restores it via 0203h. The long-shift change replaces code from `RTL\LONG.ASM:169,190`. Neither is in BP 7.0's RTL source. |
| System in **HH95 v1.3 = stock BP 7.0** | **PROVEN** (instruction level) | `python tools/sysdiff.py assets/dos_v1.3_hh95/JAZZ.EXE 10 research/probes/p2/P2.EXE 2`: no instruction differences other than smart-linked routine selection/order (3177 of 3198 instructions equal; the rest are the segment header word, data-table bytes and an omitted routine). HH95 code segs 3-9 are byte-identical to HH94's, so only the RTL changed in the Oct 1995 relink. |
| Compiler patch level | **RTL = 7.01 PROVEN (1994 builds) / 7.0 (HH95); compiler: 7.0 and 7.01 generate identical code on the probe (STRONG)** | BP 7.01 acquired (§6.5). Its `TPP.TPL` reproduces the 1994 System; its RTM/DPMI are byte-identical to Jazz's `RTM.000`/`DPMI.000`; BPC 7.0 and 7.01 produced byte-identical output for the code-generation probe. |
| `{$G+}` (286 code generation) for game units | **STRONG** | 249 of ~500 detected procedure entries begin with `ENTER n,0` (BP7 `$G+` frame); `$G-` never emits ENTER. Others use `55 89 E5` (BP's encoding for frames without locals). |
| Code-segment attribute directives `{$C …}` | **PROVEN (values)** | Segments 5 and 6: NE flags 0x0D50 = MOVEABLE PRELOAD PERMANENT; segments 1-4,7-9: 0x1D10 = MOVEABLE DEMANDLOAD DISCARDABLE (default); System 0x0D40. So units in segs 5 and 6 carry `{$C MOVEABLE PRELOAD PERMANENT}`. |
| Default `{$S 16384}` packing | **STRONG** | Segments containing several units are all just under 16,384 bytes (16,307 / 16,233 / 15,584 / 14,823 / 16,338); segments 2,3,5,8 (>16 KiB) each hold one unit with ≤1 initialiser. Matches t602's first-fit model. Unit init order (from main) vs. placement inside seg 6 (inits at 0x08F5 < 0x2C0D < 0x3C88 called in reverse order) agrees with "link order = reverse init order". |
| Hand-written code inside Pascal (BASM `asm` blocks / `assembler` procs) | **STRONG** | 32-bit instructions (`rep movsd`, `mov eax,…`) appear inside frames produced by the compiler (`ENTER`), which BASM can only emit via `db 66h` prefixes. 18 entries use TASM's `55 8B EC` encoding outside System (seg 7: 6, seg 9: some) → linked `.OBJ` modules. |
| MASI 1.14a is a separately assembled object linked with `{$L}` | **STRONG** | Seg 9 after the MASI unit's Pascal initialiser (9:340F) contains NUL-terminated strings "Generic MASI Interface Routines v1.14a", "Copyright 1992,93,94 Joshua C. Jensen", "Compiled on: 07/13/94 19:16:02" — `MM/DD/YY HH:MM:SS` is TASM's `??date`/`??time` format (a C compiler's `__DATE__` would read "Jul 13 1994"). The same library is in SETUP.EXE (Borland C++ 1993 program). Code uses `ENTER`/386 registers → TASM with `.386`/`ARG`. Origin of its source: **UNKNOWN**. |
| TASM version for linked objects | **UNKNOWN** | Locally: TASM 1.0-5.0 (`C:\tools\tasm-*`, bp70\TASM = 3.2). Determined only by matching an OBJ. |
| Floating point | **HYPOTHESIS** `{$N-}` | Only one x87 instruction pattern in game code; no `InitEM86` call in the startup chain. |
| Stub filename patch | **PROVEN** | The only difference from BPC's stub. A documented post-link step (like packing in other projects), not compiler output. |

## 6.2 Data segment model (from t602, consistent with Jazz)

16-byte prefix, then typed constants of every module in link order (System's at
the end: Jazz 0x1562-0x15B4 holds HInstance…Seg0040 etc. and the
"Runtime error 000 at 0000:0000." text), then variables in the same order
(System's `Input` at 0xE932, `Output` 0xEA32, saved vectors 0xEB32…).
Game typed constants ≈ 5,458 bytes, game variables ≈ 54.6 KiB.

One far-pointer relocation exists in DGROUP (a typed constant holding a code address).

## 6.3 Running the toolchain

* `C:\tools\nmlgcdos\msdos.exe -e BPC.EXE -CP -GD X.PAS` with `RTM.EXE`,
  `DPMI16BI.OVL`, `TPP.TPL` beside it compiles in ~0.06 s; output identical to
  DOSBox-X (`C:\tools\dos-backends\REPORT.md`). Stage inputs with even-second
  mtimes for reproducible `.TPP`/`.OBJ` metadata.
* `D:\Prog\t602_recon\tools\bpc.py` wraps this (hash-pinned, DOSBox-X fallback,
  TASM 3.2 support) — reuse rather than rewrite.
* Only BP **7.0** (BPC 7.0, TPP.TPL `258ad8ee…`, RTL source) exists under `C:\tools`;
  every BPC/TPP copy on the machine is the same 7.0 build.

## 6.4 1993 UGE executables (supporting evidence only)

| File | Compiler | Notes |
|---|---|---|
| G_MAIN.EXE, G_EDIT.EXE | Turbo Pascal **4.0**, real mode | 97 % shape match against a TP 4.0 probe; TP 5.0 80 %, 5.5 78 %, 6.0 55 %, 7.0 42 %. "Runtime error" text with no interrupt-save table (TP 4.0 System layout). |
| LBM.EXE | Turbo Pascal **7.0**, real mode, `{$D+,L+}` symbols linked (`TPC /V`) | 90 % match vs TP 7.0; 6,596-byte TDInfo trailer (magic 0x52FB, v2.8). Module `VGA29.PAS`. |
| HELPME.EXE (Jazz) | Turbo Pascal 5.5 | Generic Epic viewer, not engine code. |
| SETUP.EXE (Jazz) | Borland C++ (1993 RTL) + MASI | Sound setup, not engine code. |

So between March 1993 (TP 4.0, real mode) and July 1994 (BP 7.x, DPMI) the
engine moved compilers and memory model; 1993 compiled code cannot match Jazz
instruction-for-instruction, but hand-written assembly and algorithms can be
compared (see [07](07_structure_and_feasibility.md)).

## 6.5 Borland Pascal 7.01 (acquired 2026-12-09)

Source and hashes: `C:\tools\bp701\provenance.json` and `SHA256SUMS` (install tree `C:\tools\bp701`, original media `C:\tools\pascal-disks\bp701*`) (WinWorld
"Borland Pascal With Objects 7.01 (3.5)", 10 install disks dated 1993-03-09
plus the Run-time Library Source Code disk dated 1993-03-04). Unpacked only.

| Finding | Status | Evidence |
|---|---|---|
| Package is genuine 7.01-era Borland material | **STRONG** | Its `RTM.EXE` (108,846 B) and `DPMI16BI.OVL` (65,376 B) are byte-identical to `RTM.000`/`DPMI.000` in every Jazz release (independent source); the RTL source differs from 7.0's exactly where Jazz differs (next row). BPC banner still reads "Version 7.0" (as 7.01 is known to). |
| 7.01 RTL source contains both Jazz System changes | **PROVEN** | `diff` of `RTLSYS\DAPP.ASM`: 7.01 adds `SaveInt10`, `dpmiGetExcept`/`dpmiSetExcept` for exception 10h, and `PUBLIC ExceptHalt`. `RTLSYS\LONG.ASM`: 7.01 `LongShr`/`LongShl` use `SHL EDX,16 / MOV DX,AX / SHR(SHL) EDX,CL / MOV AX,DX / SHR EDX,16` instead of 7.0's `SHRD`/`SHLD` (the 7.0 code is wrong for counts ≥ 16). |
| 7.01 `TPP.TPL` produces the 1994 Jazz System | **PROVEN** (instruction level) | Probe `research/probes/p3_tpl701` = P2.PAS built by local BPC 7.0 with 7.01's `TPP.TPL`: `python tools/sysdiff.py assets/dos_v1.0_registered/JAZZ.EXE 10 research/probes/p3_tpl701/P2.EXE 2` — the exception-10h and long-shift differences disappear; the remaining differences (segment number word, smart-link routine selection/order, emulator-table data bytes) are the same as between HH95 and the 7.0 probe. |
| Crt is identical in 7.0 and 7.01 and equals Jazz's | **PROVEN** | All 668 instructions of Jazz's Crt (v1.0 9:3997-3FD2) match in order in both the 7.0 probe (p1) and the 7.01-library probe (p4_bpc70). |
| 16STUB identical in BPC 7.0 and 7.01 | **PROVEN** | The 3,582-byte stub body of BPC output is found at offset 64 in both `BPC.EXE` files; Jazz headers+stubs are identical in v1.0, HH94 and HH95. |
| BPC.EXE 7.0 vs 7.01 code generation | **STRONG: identical** (one broad probe) | Both 125,002 B, 52,280 differing bytes (mostly a 1-3 byte code shift). `CG.PAS` (`$G+` frames, nested procedures, objects/VMTs, open arrays, `case`, sets, `with`, inline, assembler procedures, Crt/Dos calls) built with 7.01 BPC (run by the user, 2026-12-09) and with 7.0 BPC, both with 7.01 `TPP.TPL`: **byte-identical** `CG.EXE` (12,544 B, SHA-256 `dcc8e509…475f`). Not exhaustive: constructs absent from CG.PAS (e.g. `Real` arithmetic, `{$N+}`, string-heavy expressions) are untested; any mismatch in a real Jazz unit would reopen this. |
| Add-ons in the package | Not relevant so far | `Addons/BPL 1.6` (third-party replacement TPP/TPW/TURBO.TPL), `Addons/SPO 1.20` (post-compile optimiser), `Addons/Bpc79h.exe`. Jazz's System equals stock 7.01, not BPL; SPO would show as non-BPC code patterns — none seen so far. |

The downloaded `BPC.EXE` 7.01 was not executed by the agent (unofficial
archive); the user ran the prepared build on 2026-12-09. Test setup:

* `research/probes/p4_bpc70/` — `CG.PAS` built with local BPC 7.0 + 7.01
  `TPP.TPL` (done: `CG.EXE`, 12,544 B).
* `research/probes/p4_bpc701/` — same `CG.PAS` with 7.01 `BPC.EXE`,
  `TPP.TPL`, `RTM.EXE`, `DPMI16BI.OVL`, ready to build. `CG.PAS`
  exercises `$G+` frames, nested procedures, objects/VMTs, open arrays,
  `case`, sets, `with`, inline, assembler procedures, Crt/Dos calls.

Result: `fc /b` and `cmp` report the two `CG.EXE` byte-identical (SHA-256
`dcc8e509bd07605c7d52c523c3942535ad7a27c82635f240136ba245cd33475f`).
Consequence: the build harness can use the local, trusted BPC 7.0 together with
BP 7.01's `TPP.TPL`; the 7.01 `BPC.EXE` is kept as a cross-check if a real
unit ever fails to match for no source-level reason. This also explains HH95:
a 7.0 installation recompiling or relinking the 1994 sources yields the same
game code, and only the library differs.

## Distribution packaging (post-link step)

`python tools/build_full.py` compiles the whole program from `src/` into `build/full/bpc/JAZZ.EXE` (raw compiler
output, never modified). `tools/package.py RAW OUT` then reproduces the original distribution's rename of the
DPMI runtime files into a separate `build/full/package/JAZZ.EXE`: the MZ stub's NUL-terminated fields at file
offsets 0BA4 (`rtm.exe` -> `rtm.000`) and 0BAC (`dpmi16bi.ovl` -> `dpmi.000`, NUL-padded), 11 changed bytes. The
game ships the runtime as RTM.000/DPMI.000 next to its .000 data files; every Jazz release carries these names,
and no pinned toolchain file contains them (STRONG: the developers' post-link step). `tools/verify.py` requires
the raw build to differ from the oracle in exactly those 11 bytes, both field values to be exactly as documented,
the step to change nothing else, and the packaged file to equal the oracle byte for byte (SHA-256). Decided by
the owner 2026-12-09: a packaging step outside `src/`, distinct from compiler output.
