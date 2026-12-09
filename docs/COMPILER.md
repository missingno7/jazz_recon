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
| BP-FORM | Source form from bytes. Every Pascal procedure/function, also one without params/locals or holding only an `asm` statement, starts `push bp; mov bp,sp` or `enter` (program body excepted); a parameterless `assembler` procedure has no frame: frameless = never Pascal. Compiled Pascal never writes BP and never produced `cli sti int loop loopne jcxz pushf popf std stc rcl rcr js jo xlatb lodsw stosw scasw movsb movsw` nor any `rep stos`/`rep movsw`/`repe cmps`/`repne scas` (39k compiled vs 3.7k BASM instructions, Turbo Vision + PASPROBE; list in research/formcorpus/model.json). BPC itself emits `in`/`out` (Port[]), `xchg dx,ax` (mod), `cld; lodsb; rep movsb` (string value params), `cdq/cwde`: not evidence. Without hard evidence the form is decided by matching: Pascal first | probes/forms/FP.PAS; `python tools/formcensus.py train` | PROVEN |
| BP-HANDASM | Hand-asm shapes that Pascal attempts could not produce (each a failed Pascal trial): dx loaded once and kept or stepped (`inc dx`) across port accesses (Port[]/PortW[] reload dx per access, value first); al/ah set bytewise for an OUT word (PortW builds ax: `xor ah,ah; shl ax,8; add ax,n`); `test al,8; jne` retrace wait (`while Port[$3DA] and 8 ...` gives `and al,8; or al,al`); ds switched and held across a loop; values kept in registers across loop iterations; `imul r16; mov ax,dx` high-word product (Pascal goes through Longint helpers) | u6_2cb1 trials L9-L18, u6_3cd7 trials 18-22 | PROVEN |
| BP-CONSTSEC | Each separate `const` section starts word-aligned regardless of `{$A}`; inside one section Byte typed constants pack. Smart linking drops a whole typed-const section nothing references (an `absolute` alias is no reference); unused consts in a referenced section stay | u7b, u6_3cd7 contrasts | PROVEN |
| BP-ALIGNLOC | Under `$A+` locals and globals larger than 1 byte are word-aligned (also `array of Byte` fillers); a Byte may sit at an odd offset. `{$A-}` inside a unit before a routine: Error 17 | u4d, u6_2cb1, u6_3cd7 | PROVEN |
| BP-FUNCRES | A Pascal function with locals keeps its result at `[bp-2]` (first local slot); assigning through an own `Res` local adds a slot. Nested `for` variables are allocated in declaration order | u6_2cb1 | PROVEN |
| BP-EVALORD | `I * (256 div Steps)` evaluates the right operand first; write `(256 div Steps) * I` for the oracle order. `Inc(V, X)` gives `add [mem],ax`; `V := V + X` gives mov/add/mov. `P2 := @P1^` gives `les di; mov ax,di; mov dx,es`, `P2 := P1` gives two word moves | u6_2cb1, u6_3cd7 | PROVEN |
| BP-WITHTMP | `with P^[i] do` allocates a 4-byte with-temp local; nested procedures reach parent locals through the static link (`push bp; call Step`, `mov di,[bp+4]; ss:[di-n]`); exit tests `if (a<0) or (a>N) then Exit` | u4d | PROVEN |
| BP-DIR-MASI | MASI unit directives `{$A+,B-,G+,I-,S-,R-,Q-}` (typed-const `$A+` gap byte before PsmIds at DS:0AB8) | tools/prove_masi.py | PROVEN |
| BP-BOOLEQ | `if B = True then` (Boolean global) emits `cmp byte [B],1; je`; `if B then` emits `cmp byte [B],0; jne`. Long bodies: short `je +3` over a near `jmp` | contrast builds, 3 pilot workers on 7:37B6 | PROVEN |
| BP-ASMFN | `function F(M: Byte): Boolean; far; assembler;` gets `push bp; mov bp,sp ... leave; retf 2` from BPC and no result copy (do not write the frame yourself: it doubles); a Pascal function with `begin asm .. end end` gets `enter 2,0` and `mov al,[bp-1]` instead. A parameterless `assembler` procedure gets no frame at all (a body's own `push bp`/`pop bp` stays) | contrast, pilot on 7:379B / 7:3702 | PROVEN |
| BP-BASMJMP | In BASM a forward `jmp @label` beyond 127 bytes is emitted as near `E9`; conditional jumps are not lengthened (a `je +3; jmp` pair over a long body is Pascal output, not asm) | 7:3702, 7:37B6 | STRONG |
| BP-LITPOOL | A string literal used in a routine (`'MACRO.' + S[1]`) is emitted as a literal pool directly before that routine and duplicated per routine using it; `Str(N, S)` on Integer goes through the Longint path (`cwd`/`cdq` then Str) | 7:353F, 7:3636 | STRONG |
| BP-PUSHIMM | Integer argument `-128` is pushed as `6A 80` (imm8); `$80` as `68 80 00`; an Integer parameter rejects `$FF80` (Error 76) | contrast, pilot_haiku | PROVEN |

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
| H-SYSANCHOR | System (and Crt) bind as a whole only when their DS data sits at the oracle offsets: anchor `System.HInstance` const 0x1626, `System.Input` var 0xF484, `Crt.CheckBreak` var 0xF470 (else 36 DS displacements differ and the binding is rejected). LibUse needs `"statements": ["LibUse.Exercise;"]` or System is too small | PROVEN (prove_masi, pilots) |
| H-PEERS | Calls between routines of the unit under proof are "identity unproven" unless the proof passes the other ranges as `peers=` to `proofkit.check` (tools/prove_u7_38a2.py) | PROVEN (comparator rule) |
| H-RETAIN | A harness spec unit whose routines are not referenced (statements / `retain`) is smart-linked away | STRONG (pilot_haiku) |

## Do not try (measured dead ends)
- Permutation grids over statement/declaration orders: other projects measured ~1 win per thousands of compiles
  (rayman CENSUS.md, jng). Form one hypothesis from the diff instead.
- Masking/normalising a comparison to get a better class (AGENTS.md hard rule).
