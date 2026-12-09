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
| BP-LONGCONST | `Longint(A) * 65536 div W` emits `xor cx,cx; mov bx,1; LongMul` (constant high word in bx); `* 1` emits `mov cx,1; xor bx,bx`: the oracle's `xor cx,cx; mov bx,1` means `* 65536` | contrast t1 (w4_u4) | PROVEN |
| BP-LOOPFORM | `repeat until X <> 0` gives `or; je back`; `while X = 0 do ;` gives `jne; jmp`. `if (not A) or B then Exit;` shares one `jmp end`; an `and` condition around a long body gives `jne +3; jmp` pairs | w4_u4, w4_u6b | PROVEN |
| BP-BYTECMP | On a Byte, `if B <= 0` gives `cmp; ja`, `B = 0` gives `jne`. `Byte(BoolExpr)` gives `xor ah,ah`, `Ord(BoolExpr)` to an Integer gives `cwde` | w4_u4, w4_u4b | PROVEN |
| BP-VARPARAM | A far pointer pushed as `les di,[p]; push es; push di` is an untyped `var` parameter called with `P^`; a `Pointer` value parameter pushes two words. Interface routines are far implicitly; do not repeat `far` on an interface `assembler` routine | w4_u4, w4_u7a | PROVEN |
| BP-SHRSAR | Pascal `shr` on an Integer never gives `sar` (gives `shr` or LongShr); `sar r,cl` means an asm statement | w4_u6b trial 7 | PROVEN |
| BP-FILLFF | `FillChar(X, N, $FF)` pushes `6A FF`; `-1` there is Error 76. A for-loop limit temp sits below the loop variable; a value-string parameter adds a 256-byte copy below the result slot | w4_u6b | PROVEN |
| BP-ANDMEM | `X := X and $7F` always compiles mov/and/mov (Integer/Word, local/global/field); `and word [bp-n],imm` (81 /4) is BASM `and X, 7Fh` | w4_u4b probe | PROVEN |
| BP-LONGZERO | `L := 0` on a Longint gives one `xor ax,ax` and two stores: identifies a Longint (no separate high word variable) | w4_u4b | PROVEN |
| BP-SETCHAIN | `if not (c in [' ','0'..'9','A'..'Z'])` gives a shared `jbe ok` chain; a `case` with the same labels differs; `case c of` loads al once and compares (`mov al; cmp al`); `S[1] in ['B','b']` loads al, `(S[1]='B') or (S[1]='b')` compares memory twice | w4_u4b, w4_u7a, w4_u1a | PROVEN |
| BP-INDEX3 | 3-byte elements `A[i]` (array of array[0..2]) compile to `mov di,ax; mov si,di; shl di,1; add di,si; add di,base`; a flat `Bytes(A)[i*3]` to `mov si,ax; shl ax,1; add ax,si; mov di,ax`: mixed `x*3+k` indices mean a flat typecast | w4_u6_0994 | PROVEN |
| BP-LONGMIX | `Integer + Word` is Longint arithmetic (cwd, LongMul/LongShl/LongShr); `Word and 7` operand is zero-extended; `if (a<=x) and (x<=b)` on a byte loaded once is `case B of a..b:`; `mov dx, seg @Data` is the BASM DGROUP form | w4_u6_0994 | PROVEN |
| BP-CALLFIRST | A function call in a comparison is evaluated first (`I+3 <= ParamCount`: call, then I); `Size := Hi shl 8 + Lo` evaluates Lo first, `Lo + Hi shl 8` the shift first | w4_u1a, w4_u7a | PROVEN |
| BP-STRTEMP | A string temp stays allocated for the whole if/else-if chain whose condition created it; nested statements get the next temp. Locals end where the first temp begins | w4_u1a | PROVEN |
| BP-NESTORDER | Nested procedures precede their parent in code; a nested routine's literal pool precedes it and the parent's pool sits between the nested routine and the parent; the parent frame is reached through `[bp+4]` | w4_u9, skel_opus | PROVEN |
| BP-ASMNEST | `assembler` routines cannot contain nested routines (Error 36). Stub sizes: parameterless non-nested `assembler` = body + `ret`; with parameters or static link 7 bytes overhead (`55 89 E5`..`C9 C2 n`); Pascal `begin asm..end end` 5 (7 with parameters, 9 for a Boolean function) | skel_opus probes | PROVEN |
| BP-BASMCALL | BASM `call X` to a Pascal routine assembles to E8 and counts as a smart-link reference (also forward and nested targets). BASM encodes `xor r,r`/`mov r,r` as `31`/`89` like BPC (TASM: `33`/`8B`); `db 66h; rep stosw` gives `66 F3 AB` | skel_opus | PROVEN |
| BP-PERMSEG | A unit with `{$C MOVEABLE PRELOAD PERMANENT}` does not share a code segment with units without it (placement in another segment) | w5_u6a | PROVEN |
| BP-INITORD | Unit init calls in the program block follow depth-first postorder over `uses`; a unit gets a call only if its init part has a statement (a bare `end.` gets none). The program body compiles to InitTask, System init, unit inits, `push bp; mov bp,sp`, the calls, `leave; xor ax,ax; HaltTurbo` ({$G+,S-}). The current src/ uses lists put MASI before U6_3CD7 unless the program lists the initialising units in oracle order | w8_small (src/JAZZ.PAS) | PROVEN |
| BP-SETORDER | `c in ['0'..'9','a'..'z','A'..'Z']` compiles its ranges sorted by value; an oracle chain in source order with al loaded once is `case c of` with those labels | w6_u2c contrast (+17 B) | PROVEN |
| BP-EXITJMP | `Proc; Exit;` gives `call; jmp epilogue`; an if/else instead chains jumps (4 B smaller). A dead `jmp` after Exit is the enclosing if-else's skip jump. `if X then begin ..; Break end;` gives `jmp exit` with no dead jump, if/else with Break adds one | w6_u2c, w6_u2b | PROVEN |
| BP-IOSWITCH | InOutCheck (System 05AF) after file I/O exists only under `{$I+}`; `{$I}` may change between routines of one unit. Whole U2 is `{$I-}` except P2_3D6F | w6_u2c, w6_u2a, w6_u2e, w7_u7a | PROVEN |
| BP-RECSTR | Fields inside a record are never aligned (a string field at an odd offset is a record field); a standalone `string[n]` var is word aligned under $A+; an unused local `array[1..5] of Byte` is padded to 6, Longint+Byte fill 5; a 6-byte frame hole fits an unused Real | w6_u2c, w6_u2a | PROVEN |
| BP-RECPARAM | A large record value parameter is copied by `lds si,[bp+n]; rep movsb` into a frame slot at the top of the frame. A `case`/`for` over a ShortInt field loads `mov al; cwde`, a Byte field `xor ah,ah`; Integer bounds keep `Y*320+M.Right` 16-bit where Word forces Longint | w6_u2b | PROVEN |
| BP-RIGHTFIRST | In mixed Integer/Word/Longint and Real sums the right operand is evaluated first (into cx:bx); write the later-evaluated term on the left (`W_283C + W_2844`, `SubY shl 5 + (Tile shl 10 + SubX)`) | w5_u3, w6_u2a, w6_u2d | PROVEN |
| BP-CODETAB | A table read as `cs:[bx+n]` is a parameterless `assembler` procedure holding only `db`/`dd`: BPC appends `C3`; it is placed by source order and smart-linked away unless referenced (`offset Tab`). `jmp word ptr cs:[bx+offset @T]` with `dw offset @L` entries needs no relocation | w5_u3, w6_u5a | PROVEN |
| BP-RANDNEG | `Random(n) + (-k)` compiles the Longint form (`xor dx,dx; add ax,-k; adc dx,-1`); `Random(n) - k` gives dec/sub | w5_u8 | PROVEN |
| BP-WITHTEMP2 | `with A[i] do` allocates a 4-byte with-temp only when the body clobbers ES (a single-store body gets none); over a DS array element it proves the element type is a record; the temp can reuse another statement's for-limit slot | w5_u8, w7_u1a, w6_u2e | PROVEN |
| BP-BLOCKMOVE | Assigning a record element or a whole array compiles to `push src; push dst; push n; call System 0D2E` (BlockMove); `Move(a, b, n)` calls 1BCE (MoveMem). Run-time copies in actor code are U6_2CB1.MoveBytes (6:2683). A typecast to another size is Error 61; an `absolute` alias works | w7_u1a probes T1/T2, TC.PAS; w5_u8 | PROVEN |
| BP-INCADD | `Inc(Y, 2)` gives `add [mem],2`; `Y := Y + 2` gives mov/inc/inc/mov. `Continue` jumps straight to the loop test. Word loop variables compare with `jbe/ja`, Integer with `jle/jg`. `Str(Integer(W), S)` gives `cwd`, a Word `xor dx,dx` | w6_u2a | PROVEN |
| BP-MULSIGN | Integer*Integer compiles to `mul` like Word*Word: `mul` is no evidence for Word; `A * 320` gives `imul ax,[A],140h`. capstone prints `99` (cwd) as cdq in 16-bit code | w7_u7a probe MULP.PAS | PROVEN |
| BP-STATLINK | A nested routine's static link is the last pushed argument (`push bp` from the parent, `mov di,[bp+4]; push di` from a sibling); a second-level nested routine reaches its grandparent with `mov di,[bp+4]; mov di,ss:[di+4]`; a nested `assembler` routine reads the parent frame through a raw `[bp+8]`; a nested routine can assign the enclosing function's result | w6_u2e, w7_u7a, w6_u2d, w6_u2c | PROVEN |
| BP-PORTW | `PortW[$3CE] := v` builds ax before dx; the oracle's `mov dx; mov ax; out dx,ax` is an asm statement. BASM: `byte ptr es:[bx+offset Tab]` for a typed const array (not `es:Tab[bx]`, Error 155); FS/GS overrides and loads are `db 64h`/`db 65h`, `db 8Eh,0E0h`/`db 8Eh,0E8h` (BASM rejects FS); `mov ebx,1` is `db 66h; mov bx,1; dw 0` | w6_u5a, w6_u2e, w6_u2a | PROVEN |

## TASM (objects linked with `{$L}`)
| ID | Fact | Evidence | Status |
|---|---|---|---|
| TA-RTL | RTL objects: `tasm -t -w- -z -e` (+ `-d_DPMI_` for `.OBP`) with TASM 3.2 from BP 7.0 reproduces 7.01 System/Crt | `tools/rtlasm.py`, doc 14 | PROVEN |
| TA-ENTER | `ENTER 0,0 … LEAVE; RETF n` comes from `PROC` + `ARG` under P286/P386; `USES` registers are pushed after ENTER and popped before LEAVE at every `RET` (so a second `ret` inside a proc is not a new routine) | `tools/prove_masiasm.py` | PROVEN |
| TA-M | `/m` (multi-pass) required: one pass under P386 turns a forward Jcc into `73 0B 90 90` (short jump + 2 NOPs), with or without `JUMPS` (TASM 2.01, 3.2, 4.0) | masi_obj contrast | PROVEN |
| TA-ASSUME | `assume ds:@code` plus explicit `[cs:x]` reproduces the prefixes; without it TASM adds `2E` to every code-variable access. Prefix order `66` then segment override; reg,reg `XOR`/`MOV` encode as `33`/`8B`; `ADD DI,1` = `83 C7 01` | `src/MASIASM.ASM` | PROVEN |
| TA-DATE | `??date`/`??time` follow the DOS clock and country: MS-DOS Player gives the host locale (dd/mm/yy); DOSBox-X default US mm/dd/yy (`DATE` takes `MM/DD/YYYY`). Date banners need DOSBox-X with the clock set; check the OBJ for the requested stamp | `tools/prove_masiasm.py` | PROVEN |
| TA-VER | TASM 2.0-5.0 give identical bytes for MASIASM (author's version unknown); TASM 3.0 makes USE32 segments if `P386` precedes `MODEL`, so write `model` then `P386` | masi_obj | PROVEN |
| TA-EXTRN | A `{$L}` object reaches Pascal variables through `dataseg` + `extrn Name:word` with `assume ds:@data`; with `assume ds:@code` TASM adds a stray `36` prefix. Intra-unit DS operands need no relocation; the harness needs `retain` or the object is smart-linked away | w4_u6_0994 | PROVEN |

## Harness (tools/harness.py)
| ID | Fact | Status |
|---|---|---|
| H-ATTR | Set `main_attributes`/`pad_attributes` to `discardable` when the target unit is not FIXED: FIXED harness units pack into System's segment and shift it | PROVEN (library harness) |
| H-ORDER | `ds_order` must follow the visitation order; a helper unit used by the harness main lands before the target if visited first — make its variables local | PROVEN |
| H-DGROUP | Bind the built auto-DS to oracle seg 11 (`--seg B=11` in rdiff, auto binding in proofkit) or DGROUP selectors show as differences | PROVEN |
| H-SYSANCHOR | System (and Crt) bind as a whole only when their DS data sits at the oracle offsets: anchor `System.HInstance` const 0x1626, `System.Input` var 0xF484, `Crt.CheckBreak` var 0xF470 (else 36 DS displacements differ and the binding is rejected). LibUse needs `"statements": ["LibUse.Exercise;"]` or System is too small | PROVEN (prove_masi, pilots) |
| H-PEERS | Calls between routines of the unit under proof are "identity unproven" unless the proof passes the other ranges as `peers=` to `proofkit.check` (tools/prove_u7_38a2.py) | PROVEN (comparator rule) |
| H-RETAIN | A harness spec unit whose routines are not referenced (statements / `retain`) is smart-linked away | STRONG (pilot_haiku) |
| H-ODDVAR | A unit's var section starts word-aligned: a stub variable at an odd DS address needs a preceding Byte | PROVEN (w4_u4) |
| H-RETAINDATA | `retain` must keep every routine that touches a stub's or foreign unit's data, or the data is smart-linked away and its anchor cannot be measured ("Cannot measure X"); an `absolute` alias is no reference | PROVEN (w5_u6a, U6A split) |
| H-STUBTYPES | A stub entry's `types` lines are emitted into the stub unit's interface (`["type", "T = record ... end;"]`), so a stub can carry the owner's record types | PROVEN (u7_3530 spec) |
| H-SKELETON | Big units: tools/skeleton.py builds every unmatched routine as a size-exact stub at its oracle offset; slices replace stubs; a call into a stub is "identity unproven" (docs/LEDGER.md near-transfer rule) | PROVEN (skel_opus, U2 demo) |
| H-CSCONST | A foreign routine whose code carries CS-relative operands (literal-pool addresses, MASI code variables) binds only at its oracle offset; callers in a harness that places only the target unit stay PARTIAL | PROVEN (U1A, U7A, U6B, U9) |
| H-SKELMERGE | `skeleton.py merge` of several slices: routine overrides with a `name` win over another slice's stub `decl`; neutral `P<seg>_<entry>` references are renamed to the slice names in every text before comparison; head lines (forward declarations) and spec `types` are unioned; `ds_order`/`sources` keep the slices' relative order; a unit a slice builds from real source loses its stub; conflicting data rows keep the base with a warning (the proof decides) | PROVEN (U2 A-E merge, b83396e) |
| H-TCONSTKEEP | A typed-const section no landed code references is smart-linked away and shifts later consts; keep it with a harness statement `if Ofs(Unit.C)=0 then;` plus an anchor | PROVEN (w7_u7a, Company at 149E) |

## Do not try (measured dead ends)
- Permutation grids over statement/declaration orders: other projects measured ~1 win per thousands of compiles
  (rayman CENSUS.md, jng). Form one hypothesis from the diff instead.
- Masking/normalising a comparison to get a better class (AGENTS.md hard rule).
