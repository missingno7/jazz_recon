# 12. MASI: three-way correspondence and matching-pilot plan

Status: pre-reconstruction analysis, 2026-12-09. No source was written yet.
Target remains **Jazz HH94 v1.3 `JAZZ.EXE`** (doc 08). EPICTEST `PLAY2.EXE` is a
**secondary matching witness**: it shows which bytes are library code and how the
same source compiles in real mode. It is not a target.

Raw outputs: `research/data/masi_correspondence.md|csv` (graded per-routine table),
`research/data/masi_routinemap*.txt|csv`, `research/data/masi_map.md`.
Tools (new): `tools/routinemap.py` (routine discovery for NE and real-mode MZ,
cross-binary match), `tools/masimap.py` (MASI-specific matching with call-form
canonicalisation and call-site propagation), `tools/masipairs.py` (curated pairs and
instruction-level difference classes), `tools/sidebyside.py` (aligned two-routine
listing).

Evidence grades as in the other docs: **PROVEN**, **STRONG**, **HYPOTHESIS**, **UNKNOWN**.

## 12.1 Witnesses

| Program | Build | Role |
|---|---|---|
| Jazz HH94 `JAZZ.EXE` seg 9 | BPC 7.0x `-CP` (DPMI16, NE) | **target** |
| EPICTEST `PLAY2.EXE` seg `0126` (paragraph) | Turbo Pascal 7 real mode, MZ; README 1994-06-18 | secondary witness for the MASI Pascal unit and the MASI object |
| EPICTEST `CONVERT.EXE` | TP 7 real mode | **not a MASI code witness** (no routine matches better than PARTIAL; it has its own PSM code). It only confirms the PSM chunk-ID constants. Its 8-gram hits are Crt. This corrects doc 11 §11.1. |
| EPICTEST `SETUP.EXE` | Borland C++ | witness for `9:31EC-346D` only (doc 11), C build of the object |

## 12.2 Layout (PROVEN)

| Jazz seg 9 | PLAY2 `0126:` | Content |
|---|---|---|
| `0000-21DA` | — | other Jazz unit(s); 0 % PLAY2 coverage |
| `21DB-31D6` | `0000-0FAC` | MASI Pascal unit, 20 routines (PLAY2: 21) |
| `31D7-31E8` | `0FAD-0FBE` | MASI unit initialisation, last routine of the unit (identical apart from DS addresses) |
| `31E9-3254` | — | object: banner `Generic MASI Interface Routines v1.14a` / `Copyright 1992,93,94 Joshua C. Jensen` / `Compiled on: 07/13/94 19:16:02` (Jazz only) |
| `3255-3274` | `0FBF-0FDC` | object: code-segment variables (Jazz has one more word, `3273` = code-alias selector) |
| `3275-375E` | `0FDD-143F` | object: 39 routines (PLAY2: 37) |
| `375F-` | `026A` segment | Crt |

In Jazz the object directly follows the unit's initialisation, inside the same
segment, as TP/BP places `{$L}` code after the unit's own code. In PLAY2 every unit
has its own segment; in Jazz several units share seg 9 (packing, see doc 07).

## 12.3 Routine correspondence

63 rows (Pascal 22, object data 2, object routines 39): every Jazz routine in
`21DB-375E` has a PLAY2 counterpart except three Jazz-only object items, and one PLAY2
routine has no Jazz counterpart. Pairing evidence: instruction shape, aligned call
sites in already-paired callers, identical parameter-byte counts, and for the object
the driver function number (`MOV BX,n` before `CALL FAR [drv]`) together with routine
order. The object stubs carry functions 0-28 in the **same order** in both programs.

Grades (`tools/masipairs.py`; full table in `research/data/masi_correspondence.md`):

| Grade | Meaning | Count | Examples |
|---|---|---:|---|
| EXACT | raw bytes identical | 3 | `2787`, `279E`, `34FA` |
| RELOC | identical outside relocation fields | 5 | `225B`, `22A1`, `22B2`, `22D0`, `22E7` |
| LAYOUT | + only link-layout operands: absolute DS/CS addresses, near-branch displacements | 10 | `2304`, `27B2`, init `31D7`, getters `3380-33A7`, `33C8`, `33EA`, `375A` |
| MODEL | + only memory-model differences (below) | 27 | 23 driver stubs `3503-374A`, `3171`, `2696` |
| FIELD/CONST | same instructions, different record-field offsets or constants | 3 | `2FF1` (PSM unload), `338F`, `21DB` |
| IMPL | genuinely different code in at least one run | 11 | `2208`, `2235`, `23AC`, `248F`, `2625`, `2686`, `280E`, `3288`, `32BD`, `33FC`, object variables |
| ONLY-JAZZ / ONLY-PLAY2 | no counterpart | 3 / 1 | Jazz `31E9` banner, `3275`, `339D`; PLAY2 `00DF` |

Classes of difference found, with the evidence for each:

1. **Exact / relocation-normalised.** NE far calls (fixup fields) vs MZ far calls
   (segment fixup + absolute offset) compare equal after masking. 8 routines.
2. **Link layout (not source).**
   - DS addresses differ by fixed amounts: MASI variables Jazz = PLAY2 + `7500h`
     (`78C2/78C4/78C6` vs `3C2/3C4/3C6`), MASI typed constants + `9D2h`.
   - Object-internal addresses shift uniformly by `2296h`/`22E5h` (object position, banner).
   - In BP these are link-time constants, not relocations. A reconstruction must
     reproduce them through declaration order and link order, not by patching.
3. **Compiler/linker-generated.**
   - TP real mode turns a far call to the same segment into `PUSH CS; CALL near`, while BPC
     `-CP` keeps `CALL FAR` with a relocation (55 sites).
   - Jump size: a short jump in one build is a near jump in the other, because the target distance differs.
4. **Memory model** (protected vs real mode; mechanical in the object, per routine in the unit):
   - Object: `MOV AX,CS:[3273h]` (Jazz, code-alias selector) instead of `MOV AX,CS`
     before `MOV DS,AX`, in every stub that addresses its own variables. That is 26 routines,
     each 2 bytes longer.
   - Unit: Jazz calls KERNEL `GlobalDosAlloc`(184), `GlobalDosFree`(185),
     `AllocSelector`(175), `FreeSelector`(176), `PrestoChangoSelector`(177) and
     `AllocDStoCSAlias`(171). All 15 call sites are in the Pascal part (`23AC`, `248F`, `2625`, `2686`),
     **none in the object**.
   - Jazz `21DB`/`2208` call `1:3F30`/`1:3F4B`. These are **BP 7.01 `WinAPI.GlobalAllocPtr` /
     `GlobalFreePtr`** (body = `GlobalAlloc`+`GlobalLock` and
     `GlobalHandle`+`GlobalUnlock`+`GlobalFree`, `RTL/WINAPI.PAS`), PROVEN. The PLAY2
     counterparts `0000`/`0032` are `assembler` functions (`55 89 E5` BP prologue) using `INT 21h` AH=48h/49h.
   - `2235` (pointer + longint): Jazz uses `System.SelectorInc`; PLAY2 normalises a linear address with
     `LongShl/LongShr` calls into System.
   - Jazz-only object routines `3275` (sets the code alias, called from `248F`) and `339D`
     (getter), and the variable `3273`.
5. **Genuine implementation/version differences** (not explained by mode):
   - PSM loader `280E`/`05DF` (0.992 similar):
     - a record allocation size `2Ch` vs `26h`;
     - three counters `ADD [..],1 / ADC [..+2],0` (longint) vs `INC [..]` (word);
     - different field offsets. A record type changed between versions.
   - `2FF1` and `33FC`: field offsets and widths differ (`dword` vs `word` fields).
   - `3288` (copy loop), `32BD` (driver setup) and `248F` (driver load) contain other code changes.
   - The banner is present only in Jazz.

   Conclusion: **PLAY2 carries an earlier MASI version than Jazz's 1.14a** (STRONG; the
   README date 1994-06-18 precedes the 07/13/94 stamp, and the record layouts changed).

## 12.4 Unit boundaries, initialisation, interface (PROVEN unless marked)

- **Unit start `9:21DB`, end `9:31E8`, init `9:31D7`** (called from the program startup at
  `1:0017`). The init body clears three MASI variables in both programs.
- **Interface vs implementation.** In TP/BP, routines declared in the implementation part are near
  unless `{$F+}` is set, and interface routines are far.
  - Far (interface): `21DB 2208 2235 23AC 248F 2625 2686 2696 280E 2FF1 3171` (+ init).
  - Near (private): `225B 22A1 22B2 22D0 22E7 2304 2787 279E 27B2`.
  - The 11 far pairs have **identical parameter-byte counts** (`RETF n`) in both builds.
    So the interface is the same in both modes, and the mode differences are confined to implementation bodies.
- **Typed constants.** 68 bytes are byte-identical in both data segments: a 9-byte flag array (`01`×9), then the PSM
  chunk IDs `PSM FILE CMNT DSMP PBOD SDFT SONG TITL DATE DSAM OPLH NCHN PATT TITL`.
- **Variables.**
  - Common variables keep their relative layout (uniform `+7500h`).
  - The Jazz-only variables `78C8`, `78CC` and `78D2` hold the DPMI selectors and are freed in `2625`.
  - HYPOTHESIS: they come from a `{$IFDEF DPMI}` declaration placed after the common ones.
- **Calling conventions.**
  - Pascal convention throughout: left-to-right arguments, callee pops with `RET(F) n`,
    results in AX / DX:AX.
  - Compiler options: `{$G+}` (ENTER/LEAVE frames), no stack-check calls (`{$S-}`).
  - The object has two routine shapes:
    - frameless driver stubs: `PUSH DS; MOV AX,CS|CS:[alias]; MOV DS,AX; MOV BX,fn; CALL FAR [drv]; POP DS; RETF`;
    - argument-taking routines with `ENTER 0,0 … LEAVE; RETF n`.
  - It uses 386 instructions (32-bit registers, 32 uses).
  - There is no JUMPS NOP padding, which fits TASM multi-pass `/m` or no out-of-range jumps.

## 12.5 Smart-linking behaviour

- **The `{$L}` object is linked whole — PROVEN for Jazz.**
  - 17 of Jazz's 39 object routines have no reference anywhere: no NE relocation and no near call or jump.
    NE relocations list every far reference, so this is complete.
  - In PLAY2, 16 of 37 have none.
  - TP/BP does not smart-link inside an `.OBJ`, so the full object has to be reconstructed,
    including routines Jazz never calls.
- **The Pascal unit.**
  - Every Jazz unit routine is reachable, and descent covers the code except an 8-byte table at `2FE2`, which is also in PLAY2 at `0D9C`.
  - Apart from PLAY2 `00DF`, the routine sets are identical.
  - `00DF` is called only from the real-mode body of `23AC`/`024C`, so its absence from Jazz fits
    either conditional compilation or smart linking (UNKNOWN which).
- **Data.** PLAY2's `string[8]` command-name table at DS:`0002` (`#EOS`, `PlayPatt`,
  `PlayRang`, `JumpLoop`, …) is referenced only from PLAY2's main program (`0000:021F`).
  It is **not MASI data**; doc 11 wrongly attributed it to the unit.
- **Answer.** PLAY2 exposes **no MASI routine or data that Jazz's linker dropped**. The only
  PLAY2-only item (`00DF`) is mode-specific.

## 12.6 Jensen's released sources: what they do and do not show

- **Used as evidence for conventions only, with no shared code claimed** (none of their routines occurs in
  Jazz):
  - TASM IDEAL mode, `P286` in every file, `model Small,Pascal` / `model MDL,pascal`, `jumps`;
  - switches `/ml /m2 /zi /x` (GUSMOD) and `/mx /zi /m` (PPS);
  - TASM 2.01 named in the PPS 1.10 readme (1992).
- MASI needs `P386` or higher.
- **No `ARG` in any released file.** The object's `ENTER 0,0` frames must therefore come from
  `ARG`/`PROC` frame generation in some TASM version, or from explicit `ENTER`. This is
  HYPOTHESIS and must be settled by assembling, not by more reading.
  **Settled 2026-12-09 (PROVEN, `tools/prove_masiasm.py`):** `PROC`+`ARG` under P386 with `/ml /m`; `USES`
  pushes after ENTER. TASM 2.0-5.0 all give identical bytes, so the author's version is not determinable.
- The banner fields `07/13/94` and `19:16:02` have the format of TASM's `??date` and `??time` (STRONG).
  SETUP.EXE's copy is stamped 19:15:35, 27 s earlier, so the same source was assembled twice for C and Pascal.
  To match, the assembly must run with a controlled clock (DOSBox or MS-DOS Player date and time).
  **PROVEN:** DOSBox-X with `DATE 07/13/1994`, `TIME 19:16:02` reproduces it (MS-DOS Player uses the host date
  format and does not).

## 12.7 One reusable unit for both builds?

- **Feasible in structure.**
  - One interface.
  - `{$IFDEF DPMI}` bodies for 8 Pascal routines (`21DB 2208 2235 23AC 248F 2625 2686`, PLAY2 `00DF`) plus three variables.
  - One TASM source with an `IFDEF` for the code-alias load (a macro), the variable `3273`, and routines `3275`/`339D`.
- **Not sufficient for PLAY2.** PLAY2 carries an older MASI version with different record layouts and code.
  Reproducing it byte-exactly would need **version** conditionals that no binary evidence beyond
  PLAY2 supports.
- **Decision proposed:**
  - Reconstruct **one** source tree for MASI 1.14a with `DPMI` conditionals.
  - Require byte-exact output only for Jazz.
  - Build the real-mode variant as a **witness build** that must reproduce PLAY2 for the routines graded EXACT, RELOC, LAYOUT or MODEL (45 of 63 rows). Mismatches there point at compiler, assembler or linker settings.
  - The IMPL rows are expected to differ in the witness build and are recorded, not chased.

## 12.8 MASI as the early matching pilot

What each step validates is in brackets.

1. **Oracle extraction.** From `oracle/JAZZ.EXE` take seg 9 `21DB-375E` bytes and relocations, and from
   PLAY2 take `0126:0000-143F` plus its MZ relocations. [harness, relocation handling]
2. **Object first.**
   - Write `MASI.ASM` (IDEAL, P386, `model …,Pascal`): banner, code variables, 39 routines in the
     established order.
   - Assemble with each candidate TASM (2.01 … 4.0 in `C:\tools`) and switch set.
   - Pass criteria: the object bytes equal `31E9-375E`, with CS-relative constants accepted as a uniform delta until
     the seg-9 link, and the `??date/??time` clock set to 07/13/94 19:16:02.
   - [assembler version and switches, ENTER frame generation]
3. **Unit.**
   - Write `MASI.PAS`: interface (11 far routines + types), implementation with the 9 near helpers in
     address order, `{$IFDEF DPMI}` bodies, init, `{$L MASI.OBJ}`, `uses WinAPI` under DPMI.
   - Compile in a test program with BPC `-CP` (7.0 compiler + 7.01 `TPP.TPL`).
   - Pass: every routine's code is EXACT/RELOC against Jazz after DS-address normalisation.
   - [compiler options, frame and temporary allocation, near/far rules, relocation records to KERNEL ordinals, seg 1 (WinAPI) and seg 10 (System)]
4. **Witness build.**
   - Compile the same source with TPC 7.0 real mode.
   - Pass: the EXACT/RELOC/LAYOUT/MODEL rows of §12.3 reproduce PLAY2.
   - [mode independence of the reconstruction; shows which deltas are source and which are compiler]
5. **Layout.**
   - Reproduce the absolute DS addresses of the MASI variables (`78C2…`) and typed constants (`0AAE…`), and the object placement at `9:31E9`.
   - This needs the declaration and link order of the surrounding Jazz units, so the pass criterion is deferred to the seg-9 milestone.
   - [data layout and link order]

## 12.9 Remaining uncertainties and whether more witnesses would help

| Uncertainty | Resolved by | More witnesses? |
|---|---|---|
| ~~TASM version, switches, origin of `ENTER 0,0`~~ | **resolved**: `/ml /m`, PROC+ARG; any TASM 2.0-5.0 (docs/COMPILER.md TA-*) | no |
| ~~Banner timestamp~~ | **resolved**: DOSBox-X clock, object STRICT EXACT | no |
| Which differences are version-related vs DPMI-related in the IMPL routines `248F 2625 23AC 3288 32BD 33FC` | not needed for Jazz matching | **only if** the Jazz source of those routines cannot be inferred: a **real-mode MASI 1.14a** build (Epic Pinball 2.x, Extreme Pinball 1995; One Must Fall 2097 uses MASI too) would separate version from mode. Download only if pilot step 3 stalls on those routines. |
| `00DF`: conditional or smart-linked out | irrelevant to Jazz bytes | no |
| Order of the Jazz-only variables `78C8/78CC/78D2` | pilot step 5 | no |
