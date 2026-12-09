# Compiler, assembler and linker facts (read before any matching work)

One row per fact, so workers stop rediscovering them. **PROVEN** = reproduced in a landed ledger proof or a
recorded probe contrast; **STRONG** = several consistent observations; **OBSERVED** = seen in trials/original bytes
only. Add a row only from a landed proof or a fresh contrast (two builds differing in one thing), with the
command or file that shows it. Workers propose rows in their final answer ("three most useful facts"); the
integrator adds them here. Measured dead ends go to "Do not try". Background: docs 06, 12, 14; cross-project BP
facts `D:\Prog\ai_decomp\skills\matching-decompilation\references\compilers\borland-pascal.md`.

## Triage order for a mismatch (check outside causes before reshaping a body)
1. **Layout/neighbour** — code bytes equal but near calls/jumps/self references differ: an earlier routine's size,
   a missing routine, literal placement. Fix that routine, not this one.
2. **Binding** — a DS operand or far call differs: wrong DS anchor, wrong `--bind`, wrong KB location/type width.
3. **Declaration** — caller-side differences (argument pushes, `retf n`, near/far, var/const/value parameter):
   fix the callee's declaration.
4. Only then the body: types and widths, signedness, operand order, `with`, statement order, loop form.

## BPC 7.0 / 7.01 (`-CP`, DPMI16 NE)
| ID | Fact | Evidence | Status |
|---|---|---|---|
| BP-TPL | BPC 7.0 + 7.01 `TPP.TPL` reproduces the 1994 System (7.01 RTL: SaveInt10, 32-bit LongShl/LongShr); HH95 v1.3 = stock 7.0 System | doc 06 §6.5, `tools/prove_library.py` | PROVEN |
| BP-CG701 | BPC.EXE 7.0 and 7.01 generate identical code on the broad probe `CG.PAS` | doc 06, research/probes/p4_* | STRONG |
| BP-G | `{$G+}` frames are `ENTER n,0 … LEAVE`; `$G-` never emits ENTER; `55 89 E5` frames also occur under `$G+` (zero-size frames) | doc 06 | STRONG |
| BP-SW | Linked library implies `{$S-,R-,Q-,N-}`; `$I` mixed per unit (InOutCheck 54 refs, IOResult 28); 6-byte Real only in seg 2 | doc 14 §14.4 | PROVEN (library), per unit OPEN |
| BP-C | NE flags 0x1D10 = default `{$C MOVEABLE DEMANDLOAD DISCARDABLE}` (segs 1-4, 7-9); 0x0D50 = `{$C MOVEABLE PRELOAD PERMANENT}` (5-6); 0x0D40 FIXED (System) | doc 06 | PROVEN |
| BP-PACK | Units are packed first-fit into code segments of at most `{$S n}` bytes (default 16384, incl. 2-byte header) in visitation order = reverse depth-first postorder of first-use deps; only equal `$C` classes share a segment; no padding between units | t602 linker.md; Jazz: first-fit in research/data/unitmap.csv link order reproduces the segment of all 28 units and all 9 segment lengths (any limit 0x3F82-0x4012, default 16384 fits); units larger than the limit get their own segment | PROVEN (segment assignment). Cuts *inside* a segment are not tested by packing |
| BP-DS | DS: 16-byte prefix, every unit's typed constants in visitation order, then every unit's variables in the same order | t602 linker.md; library harness | PROVEN |
| BP-ORDER | Bodies in implementation order; unused routines vanish (smart link); a routine's short-string literals precede it in CS; nested routines precede the parent | ai_decomp borland-pascal.md (TP5/6), BP7 STRONG | STRONG |
| BP-POOL | A unit can begin with a string-literal pool (literals precede the routine using them): U4B 4:12CE, U7_38A2 7:353F, U4E 4:3D24. Unit cuts at routine entries are off by these bytes | research/data/unitmap.csv, routines.csv | STRONG |
| BP-INITEND | A unit's Pascal code ends with its init block; its `{$L}` object code follows the init (MASI 9:31D7 then 31E9; U6_0994 object 6:09AF-2221) | MASI proofs; unitmap | PROVEN (MASI) |
| BP-USESORD | The caller unit is linked before the callee whether the callee is used in interface or implementation; in a uses cycle, the unit whose implementation uses the other comes first | unitmap probes a-c, e | PROVEN (probes); Jazz U4B/U5 cycle HYPOTHESIS |
| BP-OBJ | A `{$L}` object is linked whole or not at all | doc 12, doc 14 (System object list) | PROVEN |
| BP-D | `{$D text}` must follow the `program` header to land in the non-resident name table | doc 06 | PROVEN |
| BP-LADD | Longint `A + B` with RTL helper calls on both sides: BPC evaluates and pushes the **right** operand first, then the left, then `pop cx; pop bx; add/adc`. To get LongShr before LongShl write `((L and $FFFF) shl 16) + (L shr 16)` | masi_unit trials.jsonl, InitDriver 9:248F (2 builds) | PROVEN |
| BP-STRTMP | String temporaries live for the whole statement: an `if/else if` chain of packed-string compares keeps every condition's temps (frame 0x15BE); separate `if C then begin ...; Continue end` statements reuse them (0x5BE, as LoadPsm); temps of an enclosing `if` stay allocated in its body | LoadPsm 9:280E contrast | PROVEN |
| BP-WHILE | `while True do` emits no test and `Continue` jumps to the loop top; `repeat ... until False` gives different bytes | LoadPsm trial 3 | PROVEN |
| BP-DEAD | Code after `Exit` is still emitted (LoadPsm's dead `LoadPsm := Res`) | src/MASI.PAS (matched) | STRONG |
| BP-OBS | Seen in matched code, not contrasted: loaded ES:DI reused across statements for var-parameter access but not for a local pointer's `P^`; `Seg(VarParam)` as value argument pushes ES; Word compared with `-1` as 32-bit; `F(x)^`/`F^.Field` on function results need no temp | src/MASI.PAS | OBSERVED |
| BP-DIR-MASI | MASI unit directives `{$A+,B-,G+,I-,S-,R-,Q-}` (typed-const `$A+` gap byte before PsmIds at DS:0AB8) | tools/prove_masi.py | PROVEN |

## TASM (objects linked with `{$L}`)
| ID | Fact | Evidence | Status |
|---|---|---|---|
| TA-RTL | RTL objects: `tasm -t -w- -z -e` (+ `-d_DPMI_` for `.OBP`) with TASM 3.2 from BP 7.0 reproduces 7.01 System/Crt | `tools/rtlasm.py`, doc 14 | PROVEN |
| TA-ENTER | `ENTER 0,0 … LEAVE; RETF n` comes from `PROC` + `ARG` under P286/P386; `USES` registers are pushed after ENTER and popped before LEAVE at every `RET` (so a second `ret` inside a proc is not a new routine) | `tools/prove_masiasm.py` | PROVEN |
| TA-M | `/m` (multi-pass) required: one pass under P386 turns a forward Jcc into `73 0B 90 90` (short jump + 2 NOPs), with or without `JUMPS` (TASM 2.01, 3.2, 4.0) | masi_obj contrast | PROVEN |
| TA-ASSUME | `assume ds:@code` plus explicit `[cs:x]` reproduces the prefixes; without it TASM adds `2E` to every code-variable access. Prefix order `66` then segment override; reg,reg `XOR`/`MOV` encode as `33`/`8B`; `ADD DI,1` = `83 C7 01` | `src/MASIASM.ASM` | PROVEN |
| TA-DATE | `??date`/`??time` follow the DOS clock and country: MS-DOS Player gives the host locale (dd/mm/yy); DOSBox-X default US mm/dd/yy (`DATE` takes `MM/DD/YYYY`). Date banners need DOSBox-X with the clock set; check the OBJ for the requested stamp | `tools/prove_masiasm.py` | PROVEN |
| TA-VER | TASM 2.0-5.0 give identical bytes for MASIASM (author's version unknown); TASM 3.0 makes USE32 segments if `P386` precedes `MODEL`, so write `model` then `P386` | masi_obj | PROVEN |

## Harness (tools/harness.py)
| ID | Fact | Status |
|---|---|---|
| H-ATTR | Set `main_attributes`/`pad_attributes` to `discardable` when the target unit is not FIXED: FIXED harness units pack into System's segment and shift it | PROVEN (library harness) |
| H-ORDER | `ds_order` must follow the visitation order; a helper unit used by the harness main lands before the target if visited first — make its variables local | PROVEN |
| H-DGROUP | Bind the built auto-DS to oracle seg 11 (`--seg B=11` in rdiff, auto binding in proofkit) or DGROUP selectors show as differences | PROVEN |

## Do not try (measured dead ends)
- Permutation grids over statement/declaration orders: other projects measured ~1 win per thousands of compiles
  (rayman CENSUS.md, jng). Form one hypothesis from the diff instead.
- Masking/normalising a comparison to get a better class (AGENTS.md hard rule).
