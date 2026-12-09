# Prior reconstruction projects: methodology and reusable tooling for JAZZ.EXE

Date: 2026-12-09. This is a read-only survey; no prior repo was modified. Labels used below:
**[F]** means I read it in a file or measured it myself. **[I]** means it is my inference or a recommendation.

## 0. Headline findings

| Project | Target / toolchain | Final state | Relevance to Jazz |
|---|---|---|---|
| `D:\Prog\t602_recon` | Text602 3.1. **BP 7.0 `BPC -CP`, DPMI16 NE**, Turbo Vision, Graph, Crt | Partial (ledger: ~5 KB app code plus 131 library routines proven); 22 commits | **Closest precedent.** Has the NE parser, BPC runner, NE strict compare, linker model, harness generator and library-signature tool |
| `D:\Prog\m602_recon` | M602 2.00. TP 6.01 real mode with FBOV overlays, TV | Early (1 commit) | The best write-up of a compiler/RTL *patch-level* discrimination (TP6.0 vs 6.01) |
| `D:\Prog\cervii_recon` | TP 6.0 real-mode MZ, unpacked | Complete, whole-file byte-identical | Method for data layout, globals and directives; strict MZ gate |
| `missingno7/arabela_recon` (cloned to the scratchpad) | TP 6.0 real-mode MZ, LZEXE 0.90 | Complete, packed file byte-identical | `{$L}` data-only OBJ; packer round trip |
| `D:\Prog\sam_recon` | TP 5.0 + TASM OBJs, real mode, LZEXE | Complete. "All defined load-image content equal", with residue in OBJ `DB ?` holes | Mixed Pascal/asm, the residue policy, harness/sentinel, worker workflow |
| `duke1`, `pre2`, `pop2`, `aladdin` | C/asm (TC, MSC, RTLink, Genesis) | various | Generic: oracle lock, proof model, worker discipline. No NE/Pascal code |

- **[F]** None of the user-listed repos targets BP7 protected mode or NE; only t602 does.
- **[F]** The ready-made NE/BPC infrastructure lives in `D:\Prog\t602_recon\tools\`.
- **[F]** No Pascal FIDB exists. `C:\tools\ghidra-fidb-dos-win16\fidb\` has only Borland C++ 2.0/3.0/3.1 and MSC/MSVC databases. No matching repo used Ghidra.

### Jazz-specific facts measured during this survey
- **[F]** `JAZZ.EXE` (226,304 B):
  - NE header at 0xE3E, linker version 6.1, NE flags 0x030A, target OS 1, alignment shift 8, 12 segments.
  - Every value is identical to T602 3.1 and to a fresh BP 7.0 `BPC -CP` build.
- **[F]** The MZ stub was diffed against a fresh BP 7.0 `-CP` HELLO.EXE (`C:\tools\dos-backends\bench\out\reference\BPC\HELLO_CP\HELLO.EXE`, range 0..0xE3D):
  - **Exactly 11 bytes differ, all at 0xBA8..0xBB7.**
  - They are the two loader filenames: `rtm.exe\0dpmi16bi.ovl` became `rtm.000\0dpmi.000\0\0\0\0`, zero-filled.
  - The rest of the stub is the stock BP 7.0 stub.
  - [I] This looks like a post-link hex patch. Nobody rebuilt the stub. The rebuild pipeline needs an explicit, documented final "stub filename patch" step, treated like a packer step and not as source.
- **[F]** Shipped runtime files differ from BP 7.0's:
  - `RTM.000`: 108,846 B, "RTM loader version **1.1** Copyright (c) 1990-93".
  - `DPMI.000`: 65,376 B, "Borland DPMI (286)".
  - BP 7.0's own files (`C:\tools\bp70\BIN`) are RTM 1.0 (85,998 B, 1990-92) and DPMI16BI.OVL (63,504 B).
  - BC++ 4.5/4.52/5.0x ship RTM 1.5 (1990-94).
  - **No RTM 1.1 and no BP 7.01 toolchain exist anywhere under C:\tools.**
  - `C:\tools\bp7` and `C:\tools\tp7` hold the same files as bp70: BPC sha d85081bb…, TPC 970fa7aa…, TURBO.TPL 656ba42e….
- **[F]** JAZZ.EXE contains "Portions Copyright (c) 1983,92 Borland". This is byte-for-byte the BP 7.0 RTL string (`C:\tools\bp70\RTL\MAIN.ASM:411`, `DEND.ASM:149`).
- [I] The compiler is therefore **BP 7.0 or 7.01, still open**. t602 settled 7.0 partly because its shipped RTM was byte-identical to 7.0's (`t602 docs/notes/compiler_id.md`). For Jazz that argument points the other way: RTM 1.1 suggests a 1993 runtime from BP 7.01 or another Borland product.
  - The decisive test is the t602 method: compare System segment startup and RTL bodies raw against a fresh BP 7.0 build.
  - If anything differs other than DS operands, a BP 7.01 package is needed. Downloading it needs user approval.

## 1. Compiler version identification

- **t602, BP7 PM** (`docs/notes/compiler_id.md`) **[F]**:
  - Evidence used:
    - The shipped RTM/DPMI16BI hashes match DPMISYS.ZIP.
    - A fresh `BPC -CP` trivial program has a byte-identical MZ stub (0x000..0xE3D), NE header at 0xE3E, linker 6.1, flags 030A, OS byte 1.
    - The System segment startup matches raw except DS offsets of System variables.
  - Codegen fingerprints: `enter`/`leave` and `push imm` imply `{$G+}`. No stack-check call in the main body implies `{$S-}`.
  - FPU directives: the main body calls `InitEM86` (RTL `EI86.ASM`), which means `{$N+,E+}` code exists. `EI87.ASM` would mean E-. Probes `fpuN±E±` are in `docs/notes/linker.md`.
  - The per-switch probe table in `linker.md` ("Directive fingerprint") lists $B, $I, $R, $Q and $F as size-changing. **$W and $O are invisible under CP** (whole EXE byte-identical). $V, $P, $X and $T were not decided.
- **m602, TP6.0 vs TP6.01 maintenance** (`docs/notes/compiler_id.md`; tools `tpfp_build.py`, `tpfp601.py`, `tpfp_evidence.py`, `tpfp_scan.py`, `tpfp_directives.py`) **[F]**:
  - Built identical probes with each candidate compiler/TPL.
  - Found three RTL *code fixes* that discriminate: heap allocator exit arrangement, stack-checker carry guard, and Pos on an empty substring.
  - Counted raw exact runs ≥16 B over the whole System segment, e.g. "7,152 of 8,026 B, longest 1,743".
  - Rule: **the copyright year follows the stock maintenance fixes**, so check code, not banners.
  - Mixed library generations are possible: the TV Views in M602 were *older* than the pinned compiler's TPUs (CalcBounds).
- **cervii** (`scripts/fingerprint.py --matrix`, `docs/compiler-evidence.json`) **[F]**:
  - Small Dos/Crt routines (GetDate, GetTime, Get/SetIntVec, Sound, NoSound) are identical across TP5–BP7. **They do not discriminate.**
  - The 233-byte System startup does discriminate: TP5.x first differs at byte 43, TP7/BP7 at byte 11.
- **sam** (`docs/compiler.md`, tag `matching-archive`) **[F]**: discriminating whole routines (MemAvail, MaxAvail, Insert, Delete: 5.0 vs 5.5). Directives that cannot be recovered are left unproven.
- **t602 `docs/notes/history.md`** **[F]**: fingerprints other executables by "TP System probe covers N of M bytes in K exact runs; longest run L" across TP5.0/5.5/6/6.01/7. These are cheap version fingerprints.
- **[I] For Jazz:**
  1. Build `HELLO`- and RTL-exercising probes with `C:\tools\bp70` BPC `-CP -GD`.
  2. Compare Jazz's System and Crt/Dos segments raw.
  3. Use the RTL source `C:\tools\bp70\RTL\*.ASM` (SYSTEM, CRT, DOS, DAPP.ASM, EI86.ASM, …) to name routines and read the 7.0 code.
  4. Record any non-operand difference as 7.01 evidence.

## 2. Runtime library identification

- **[F]** No project rebuilt the RTL from source. All used the stock TPL/TPP/TPU at pinned hashes.
- **[F]** t602 `tools/libsig.py` (584 lines) parses each `C:\tools\bp70\RTL\<UNIT>.PAS` interface:
  - It generates a probe program that takes `@Routine` / `@TObj.Method` for every public routine, so the smart linker keeps them. It retries, dropping refs that fail to compile.
  - It builds with BPC and matches routine bytes plus relocation site/kind shape against the census.
  - Absolute DS operands are **not** normalized. Near-matches are PARTIAL only.
  - Output: `build/workers/B_inventory/libsig.json`. `tools/prove_library.py` re-proves the ledger ranges.
  - Units covered: System, Dos, Strings, WinDos, WinAPI, Crt, Graph, plus 15 TV units.
- **[F]** Stock unit extents in the oracle were found by:
  - MAP unit lengths from probes (e.g. Crt 063B, Memory 0214);
  - first/last routines in RTL source order;
  - unit init entries called from the main body.
  See the unit-map table in `t602 docs/notes/linker.md` and `config/units.json` plus `tools/units.py --validate`.
- **[F]** t602 found 14 System routines (SLoad, SCopy, set ops, RealDiv, FillChar, …) raw-identical between TP6 real mode and the BP7 PM System segment. They are useful anchors.

## 3. Calling conventions, nested procedures, typed constants, data layout

**Real-mode lessons** (sam, cervii, arabela) **[F]**:
- Code order: program first, then units in reverse dependency order, then System.
- Routine bodies come in implementation definition order.
- Routine-owned string literals sit in CS *immediately before* the routine. A public entry is not the start of the extent.
- Interface routines are far. A same-unit far call is `PUSH CS; CALL near`.
- Nested procedures take a hidden parent-BP link; an "unused argument" usually means a nested procedure.
  - Nested and private routines are missing from MAP publics. Use `/GD` line records, or `55 89 E5` scans.
  - Note: under `{$G+}` the BP7 prologue is `ENTER` / `C8`. [I]
- Typed constants, including procedure-local ones, go to initialized DS. All initialized blocks come before all BSS. System's initialized data is last.
- An unreferenced BSS block is dropped, but referencing one variable keeps the whole unit block.
- `$A` changes variable placement. Gaps are modelled with real declarations, never padding bytes.
- Word vs Integer, Round vs Trunc, Write vs WriteLn all change bytes; only the whole-file compare caught some of these (cervii `docs/STATUS.md`). Keep the original real literals.

**BP7 PM linker model** (`t602 docs/notes/linker.md`, probes `probes/linker/run.py`, `check_results.py`, `oracle_structure.py`, `probes/packing/`) **[F]**:
- **Code packing:**
  - Default `{$S 16384}`. Whole units are packed **first-fit** into segments of ≤0x4000 bytes, counting the 2-byte header.
  - A unit is never split. A unit larger than the limit gets its own segment.
  - Only compatible `$C` attribute classes share a segment.
  - There is no padding between units.
- **Segment header:** every code segment starts with a word equal to its own NE segment number, so routines start at offset 2.
- **Unit visitation order:** reverse depth-first postorder of first-use dependency discovery. Simply reversing `uses` is wrong. Only selected (smart-linked) code takes part.
- **`{$G UA,UB}`** grouping is accepted only after `uses`. Unit-local `{$S n}` does not override the program's setting.
- **NE flags:**
  - default `1C10` (movable, discardable);
  - `{$C FIXED PRELOAD PERMANENT}` gives `0C40`;
  - `{$C MOVEABLE PRELOAD DISCARDABLE}` gives `1C50`.
  - The 0x0100 bit is set when relocations are present.
- **DS layout:**
  - A 16-byte reserved prefix.
  - Then every unit's typed constants (including VMTs) in *visitation* order.
  - Then every unit's variables in the same order.
  - Code packing does not affect this: **sorting by code segment corrupts DS**.
  - System's typed constants come last among the initialized data.
  - The stack is a separate segment; `{$M 25000,…}` gave 0x61A8.
- **Objects:**
  - The VMT pointer in an instance is a 16-bit DS offset.
  - The VMT header is `[size, -size, DMT offset, reserved]` and slots start at +8. There is no parent pointer.
  - Each far slot is a PTR32 relocation. Tools: `tools/vmt.py`, `docs/notes/dsmap.md`.
- **Relocations:**
  - Far pointers hold `FFFF 0000` placeholders with one record per site (no chains).
  - Code tables are sorted ascending. **The DS relocation table is NOT sorted**: it follows compiler/VMT construction order (child override before inherited slots). Preserve it; never regenerate it sorted.
- **Unit cuts can be unrecoverable:** the `ambiguity` probe produced byte-identical whole EXEs from different unit boundaries.
- **Main body:** `InitTask`, System init, `InitEM86`, then unit inits in order, then the program. The probe that reproduced it is `probes/main`.
- **Appended data:** T602 has a TV `TResourceFile` stream after the NE image. It is reproduced by a Pascal writer program (`probes/linker/RESMAKE.PAS`), not by BPC.
  - [I] Check whether JAZZ.EXE has bytes past the NE end.

## 4. Mixed Pascal and assembly

- **sam** (`docs/assembly.md`, `docs/compiler.md`) **[F]**:
  - **Telling compiler output from assembler output:**
    - TP emits `55 89 E5`, `89 EC`, `31 C0`. TASM/MASM emit `8B EC`, `8B E5`, `33 C0`.
    - TASM 1.x/MASM forward unqualified `jmp` gives `EB xx 90`. TASM 2.0 `/m2` removes the NOP.
    - The NOP alone does **not** separate TASM 1.0–2.01 from MASM 4–5.1. The TASM version was "a working choice, not a proven fact".
  - **How `{$L}` OBJ code is placed:**
    - It is appended after the unit's Pascal bodies and init, regardless of where the `{$L}` appears.
    - Use segment `CODE SEGMENT BYTE PUBLIC` with no class; adding `'CODE'` gave Error 51.
    - `asmproof.py` (archive) checks OMF LEDATA/FIXUPP/PUBDEF directly.
  - Rule: no `inline()` byte blobs, and `inline` is allowed only for single instructions.
- **arabela** **[F]**: `{$L LOGODATA.OBJ}` is data only (NASM, `segment CODE … class=CODE`). `scripts/check_logo.py` permits only `db` lines.
- **t602** **[F]**: `tools/bpc.py:tasm()` runs `C:\tools\bp70\TASM\TASM.EXE` (Turbo Assembler **3.2**, the copy bundled with BP 7.0) under MS-DOS Player with `/ml`. Oracle segments 32/33 look like application assembly at offset 2, but that is not yet reconstructed.
- **Assemblers on disk** **[F]**:
  - TASM 1.0, 1.01, 2.0, 2.01, 4.0, 5.0 (`C:\tools\tasm-*`, `C:\tools\tasm-README*.md`), plus 3.2 in bp70.
  - No TASM 2.5, 3.0 or 3.1.
- **[I] For Jazz:** BP7 has BASM (`asm … end`, `assembler;` procedures), so most hand-written code may be BASM *inside* Pascal units.
  - BASM is emitted by the compiler, so it needs no TASM.
  - BASM `assembler` procedures get compiler frames; with `{$G+}` that means `ENTER`/`LEAVE`. Under TASM `PROC`/`ARG` frames you would see `8B EC`.
  - Only `{$L}` OBJ modules need a TASM version decision. Under BPC `-CP` they must be valid protected-mode OBJs (no segment arithmetic).

## 5. Build pipeline, oracle and verifiers

- **How to run BPC** (`C:\tools\dos-backends\REPORT.md`, 2026-10-21) **[F]**:
  - Command: `C:\tools\nmlgcdos\msdos.exe -e BPC.EXE -CP -GD X.PAS`.
  - Working directory: a scratch dir holding `BPC.EXE`, `TPP.TPL`, `RTM.EXE`, `DPMI16BI.OVL` and the needed `.TPP` files. Runs take about 0.075 s.
  - Output is byte-identical to DOSBox-X for EXE, MAP and TPP.
  - Without the OVL it fails with "Stub error (2003)".
  - **Round staged input mtimes down to an even second**, or TPP byte 0x1FF and TASM OBJ bytes 0x36/0x44 (timestamp and checksum) differ.
  - DOSBox-X fallback: `dosbox-x.exe -silent -nogui -nomenu -fastlaunch -defaultconf -set "cpu core=dynamic" -set "cpu cycles=max" -set "dos xms=true" -c "mount c WORK" -c c: -c GO.BAT -c exit`. The mount path must contain no spaces. It takes about 0.7 s, or 1.46 s for 20 compiles batched in one session.
  - MS-DOS Player cannot batch.
  - Scripts: `C:\tools\dos-backends\scripts\{bench,identity_sync,dpmi_probe,tune_dosbox}.py`.
- **`t602 tools/bpc.py`** (209 lines, directly reusable) **[F]**:
  - Hash-checks every tool against `config/toolchain.json`.
  - Stages files flat and uppercase into `build/tmp/<uuid>` or `--out`, normalizes mtimes, and copies BIN plus TV/BGI TPPs.
  - Runs `BPC -CP -M <opts>`. Falls back to DOSBox when the host fails with no compile error (env `T602_BPC_BACKEND=msdos|dosbox`).
  - Also provides `run_msdos()` and `tasm()`. Use `-X` option style, because Git Bash mangles `/X`.
- **Proof and gate stack in t602** (`docs/LEDGER.md`) **[F]**:
  - `tools/ne.py`: NE header, segments, relocations (all address and target types, chains followed), imports, entries; `NE.load()`.
  - `tools/oracle.py SEG:OFF --length N --relocs`: disassembly with relocation targets; `--verify` checks asset hashes against `config/assets.sha256`.
  - `tools/compare.py BUILT.EXE BSEG:OFF OSEG:OFF LEN [--bind]`:
    - Raw bytes must be equal over the whole range, including `FFFF 0000` placeholders.
    - Relocation sites, address types and target kinds must be equal; imports must be equal.
    - Equal targets give STRICT EXACT.
    - Targets equal through an explicit recorded `Binding` (built unit placement mapped to oracle placement), or through `content_bindings` and `same_routine` identity of the callee, give RELOCATION EQUIVALENT.
    - Otherwise PARTIAL. **Nothing is masked.**
  - `tools/proofkit.py` (`build` / `check` / `emit`) and `tools/prove_<area>.py` print `{"results":[…]}`.
  - Ledgers live in `config/ledger/<area>.json`.
  - `tools/verify.py` re-runs every proof, fails on any regression or overlap, prints a coverage summary (`--summary-md`), and compares a final `build/full/T602.EXE` sha against the oracle when present.
  - `tools/harness.py` (+ `docs/notes/harness.md`) generates a per-unit placement harness:
    - It pads code offset (empty procedures = 5 B, word arg = 7, each `Inc` = 3) and pads DS (empty strings / byte arrays, `absolute` aliases), all inside generated `HC*` units under `build/`.
    - It isolates the target with `$G` groups and `$S 65535`, iterates calibration passes against the MAP, and fails explicitly when it cannot converge.
- **Real-mode equivalents** **[F]**:
  - cervii `scripts/mz.py` / `compare_exe.py`: full file, header, load image, ordered relocation pairs.
  - sam `tools/verify.py`: allows only residue ranges, requires an equal relocation set, CS:IP, SS:SP and min/max alloc, and has `--dos` (BUILD.BAT in DOSBox-X as a second host).
  - sam `tpc.py`: content-addressed compile cache keyed by sha of inputs, argv and toolchain; O_EXCL in-flight marker.
- **Oracle hygiene** (all repos) **[F]**:
  - `assets/` is immutable and pinned by SHA-256 (`config/assets.sha256`).
  - Never commit original bytes, disassembly dumps or extracted code.
  - Generated files go to `build/` (git-ignored). Lock files are never rewritten from a candidate (duke1 `--write-lock` refuses).

## 6. Cross-version correspondence

- **[F]** sam `atlas.py` / `datalayout.py` / `datamap.py` (tag `matching-archive`): align routines across 3 episodes by instruction *shape* with immediates abstracted, and bind DS globals by pairing operands.
- **[F]** t602 `tools/hist_unitmap.py` (644 lines): TP6 FBOV overlay units of 3.0 mapped to 3.1 NE segments, 43 strong correspondences. `hist_unpack.py` is an installer LZSS unpacker. Shared DS strings/tables were matched raw (`docs/notes/history.md`).
- **[F]** pop2 aligned a leaked pre-1.0 build to v1.1 (1,654/1,683 targets) and then re-proved everything. Debug-symbol builds from other platforms were treated as leads only.
- **[I] For Jazz:** other Jazz builds may exist: the shareware vs registered episodes, the Holiday Hare '94/'95 and CD versions, and the "universal game editor" in `assets/`. Possibly they are compiled from the same units. A shape-alignment tool in the style of sam's atlas (or the existing `D:\Prog\jazz_recon\tools\segmatch.py` / `codesim.py`) would transfer names and units across them. BP7 debug info, if any build has it, would be gold.

## 7. Undefined bytes and compiler residue

- **[F]** sam (`docs/object-holes.md`, `config/residue.json`):
  - OBJ `DB ?` holes inherit stale bytes from TPC's growing code buffer, traced with a Unicorn shim (`trace_tpc.py`). SAM1/2/3 differ by 89/80/31 bytes in those holes only.
  - User decision: **compare and report, never fill or patch**. Dummy routines or seeded TPUs that steer the allocator were rejected.
  - The verifier allows differences only inside the declared residue ranges.
- **[F]** arabela and cervii: data files contain leaked memory images. They were kept as evidence. The BSS alignment bytes "do not imply uninitialized arrays start at zero".
- **[F]** arabela `docs/PACKING.md`: an unpacker can inflate header fields (minalloc/maxalloc). Compare the load image and relocations first, then require raw packed identity.
- **[I] For Jazz (NE):**
  - Uninitialized DS is not stored in the file: the NE segment minalloc exceeds the file length. Residue can only appear inside stored segment data, i.e. OBJ `DB ?` inside code/data, and in the 256-byte alignment padding between segments.
  - The BP7 linker is believed to zero-pad, and t602 saw zero padding before its resource. Verify that per segment.

## 8. NE / protected-mode infrastructure to reuse

| Need | Reuse | Notes |
|---|---|---|
| NE parsing | `t602 tools/ne.py` | Change `DEFAULT_EXE`. Covers PTR32/SEL16/OFF16 relocs, imports, entries |
| Oracle inspection | `t602 tools/oracle.py` | `SEG:OFF` uses NE 1-based segment numbers, as in BP7 MAP files |
| BPC runner | `t602 tools/bpc.py` + `config/toolchain.json` | Pins BPC/TPP.TPL/RTM/DPMI16BI/TASM 3.2/msdos.exe/dosbox-x hashes |
| Strict NE compare | `t602 tools/compare.py`, `proofkit.py` | Bindings JSON format: `[{bseg,bstart,length,oseg,ostart}]` |
| Gate | `t602 tools/verify.py` + `config/ledger/*.json` + `docs/LEDGER.md` | Add a whole-file sha step plus a post-link stub patch for Jazz |
| Placement harness | `t602 tools/harness.py` | Spec in `probes/harness/t6base.json` |
| Library signatures | `t602 tools/libsig.py`, `prove_library.py` | Uses `C:\tools\bp70\RTL` interfaces; drop the TV/Graph units if Jazz doesn't use them |
| Census / DS map / VMTs | `t602 tools/census.py`, `dsmap.py`, `vmt.py` | Jazz is probably not object-heavy [I] |
| Linker probes | `t602 probes/linker/run.py`, `probes/packing/*.PAS` | Re-run them to confirm the model on Jazz's segments |

- **[F]** TPP units: stock `.TPP` come from `C:\tools\bp70\{TV,BGI,UNITS}`. System, Crt and Dos are in `BIN\TPP.TPL`.
- **[F]** RTM/DPMI handling: only the build host needs RTM; the stub name strings live in the linked EXE (see section 0).

## 9. Pitfalls and lessons (with sources)

1. **Masked or "shape" comparisons hide real differences.** Keep them diagnostic only and keep a strict whole-file gate. Sources: cervii `docs/STATUS.md` (12 bytes found only at whole-file level); m602 `compiler_id.md`.
2. **Stale outputs:** delete old EXE/MAP before compiling, and reject empty or stale logs (cervii).
3. **Timestamps in TPP and OBJ files:** normalize staged mtimes (`dos-backends/REPORT.md`).
4. **Git Bash `/X` mangling:** use `-X` options (`t602 bpc.py`).
5. **MAP files are not extent oracles.** Use a Sentinel public after the target. Do not use "next public" or "first RET" as the end (sam `harness.cfg` rule, m602 `reference_projects.md`).
6. **Tiny RTL routines do not discriminate compiler versions.** Use the startup code and maintenance-fix routines (cervii, m602).
7. **Directive limits:**
   - Some directives are unobservable: CP `$W`/`$O`; real-mode A/D/L/N/O/V. Leave them unproven.
   - Never infer a project-wide directive from one routine (t602 `linker.md`, m602).
8. **DS order is visitation order, not code order.** Keep the DS relocation order as emitted (t602 `linker.md`).
9. **Unit cuts may be non-unique.** A whole-file match is still possible without knowing the true cuts (t602 `ambiguity` probe).
10. **No steering:**
    - No dummy variables, byte emission, `inline` blobs or masking.
    - Harness padding lives only in generated harness units under `build/`, never in `src/` (t602 AGENTS.md, sam archive AGENTS.md).
11. **Read anomalous original bytes carefully:** an entry one byte before a prologue, dead `RETF n`, far-jump continuations (sam `docs/assembly.md`).
12. **Worker discipline:**
    - Single-writer files: `ne.py`, `oracle.py`, `compare.py`, `bpc.py`, `verify.py`, the toolchain config and STATUS.
    - Workers write only `build/workers/<name>/`. One controlled change per attempt.
    - Stop after 3 same-emission hypotheses, or when the mechanism is named (t602/sam/duke1 AGENTS.md, duke1 `docs/workflow.md`).
13. **No leftover processes:** do not leave DOSBox-X or msdos.exe running.
14. **Test real-time behaviour** too, not only the gates (sam AGENTS.md rule 5).

## 10. Recommended Jazz pipeline [I]

1. **Bootstrap:** copy t602's tools (`ne.py`, `oracle.py`, `bpc.py`, `compare.py`, `proofkit.py`, `verify.py`, `harness.py`, `libsig.py`, `units.py`) into `D:\Prog\jazz_recon\tools\`, retargeting `DEFAULT_EXE` and the hashes.
   - Pin `assets/dos_v1.0_registered/*` in `config/assets.sha256`.
   - Pin `C:\tools\bp70` BIN files and `msdos.exe` in `config/toolchain.json`.
2. **Compiler question first:**
   - Build System/Crt/Dos probes with BP 7.0 `-CP -GD` and compare the Jazz System segment raw (startup and RTL helpers).
   - If any non-operand difference shows up, ask the user to source BP 7.01 and repeat.
   - Keep RTM.000/DPMI.000 as ORIGINAL DATA; they are not built.
3. **Map the image:**
   - Unit map: stock unit extents from MAP lengths and RTL order, then application ranges.
   - First-fit packing check under `{$S 16384}` on Jazz's 12 segments.
   - DS map: typed constants, then variables, in visitation order.
4. **Prove per unit** with the harness and ledger, keeping the STRICT / RELOC-EQUIV / PARTIAL classes.
5. **Full link:** `BPC -CP` of `JAZZ.PAS`. Then a documented post-link step patches the stub filenames at 0xBA8..0xBB7 to `rtm.000`/`dpmi.000`. Then the sha256 whole-file gate. Then any trailer handling, if bytes exist past the NE end.
