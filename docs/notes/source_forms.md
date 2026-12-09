# Source forms: Pascal, BASM, inline asm statement, {$L} object (2026-12-09)

Question: is the asm in the reconstructed .PAS files genuine? Matching bytes with asm does not show the original
was asm, so each non-Pascal routine needs its own evidence (per-routine table: research/data/source_forms.csv).

## Original practice (historical evidence)
LBM.EXE (Universal Game Editor, same developers' toolchain) carries Turbo Debugger line tables for VGA29.PAS
(`python tools/tdinfo.py "assets/universal game editor/LBM.EXE" --lines`). One source line per instruction marks
BASM, several per line Pascal:
- `Palette` (lines 312-342): an `assembler` procedure written in VGA29.PAS - one instruction per line, frame from
  the procedure header.
- `SetPage`, `FileExist`: plain Pascal.
- `SetUpMode`: Pascal, with `mov ax,13h; int 10h` as a one-line `asm` statement (line 1908).
No .ASM module and no line-less object code in VGA29: the team wrote low-level VGA code as BASM inside Pascal units.

## Compiler fact (PROVEN, probes/forms/FP.PAS, COMPILER.md BP-FORM)
Pascal procedure without params or locals: `push bp; mov bp,sp; mov al,0; mov dx,3C8h; out dx,al; ...; leave;
retf`. Pascal + `asm` statement: the same frame around the asm. Parameterless `assembler` procedure: no frame.

## Landed routines
All 8 asm routines in Jazz units are genuinely asm: 7 frameless, ButtonDown the assembler-function shape; most use
instructions Pascal never emits. U7_38A2's two are BASM (PROVEN: they sit between Pascal routines, before the unit
init, where {$L} code cannot be). U7B's six are BASM by precedent (STRONG): the unit has no Pascal code to fix
their position against; the same frameless code exists in v0.9, v1.0, v1.1. No landed Pascal routine shows asm
evidence. MASI (third party): GetLong assembler (PROVEN), DisposeMem Pascal with an asm statement (STRONG),
PutLong assembler (HYPOTHESIS).

## Shape census (2026-12-09): what is compiled, what is not
The question is answered by bytes in two tiers (tools/formcensus.py, research/data/source_forms_census.csv):
- Hard evidence (PROVEN): frameless entry; BP written as data; an instruction compiled Pascal never produced.
  The never-set is derived, not guessed: Borland's Turbo Vision sources (Pascal, `assembler` routines, `asm`
  statements) plus research/formcorpus/PASPROBE.PAS (ports, Mem, shifts, Longint, nested procedures) built by the
  pinned BPC -CP with line numbers (research/formcorpus/build_tv.py); asm-block lines vs Pascal lines give
  39,211 compiled and 3,738 BASM instructions. My earlier hand list was wrong: BPC emits in/out (Port[]), xchg
  (mod), cld/lodsb/rep movsb (string value parameters).
- No hard evidence: the form is decided during matching, Pascal first; asm only after a recorded failed Pascal
  trial. A statistical shape score (naive Bayes on instruction bigrams) was tried and rejected: 98-99% on held-out
  Turbo Vision units, but it called byte-matched Jazz Pascal (U4D) asm, and with neutral unseen bigrams it missed
  most asm - Jazz idioms differ from Turbo Vision's, so a score is not evidence.

Census of the whole image (bytes; routine extents from research/data/routines.csv):

| kind | frameless asm | asm present (framed) | no hard evidence |
|---|---:|---:|---:|
| application | 1,491 | 56,846 | 124,997 |
| asm objects ({$L}) | 6,546 | 0 | 979 |
| rtl | 1,750 | 281 | 130 |
| MASI Pascal | 0 | 43 | 4,207 |

"Asm present" in a framed application routine is mostly one `asm` statement in compiled code (e.g. 3:4557
`out` + `cld; rep stosw` screen clear, 1:1277 `xlatb; stosb` translate loop): those routines are Pascal with
`asm` statements, the VGA29 practice, not assembler routines. The asm objects' 979 B without hard evidence are
framed TASM procedures - placement (after the unit init) decides those.

Applied to the wave-3 deliveries: 17 U6_2CB1 asm routines have hard evidence; 11 asm routines have none
(U6_2CB1 Dissolve, CircleWipe, SetBorderColor, SetGcRotate, SelectPlane, SetStartAddr, SetStartAddrSync,
MapPalette, RemapRect; U6_3CD7 SinMul, CosMul) and go back for Pascal-first matching before landing.

## For future units
capsule.py prints a `source form` line per routine; workers follow docs/workers/COMMON.md "Source form".
U6_0994's 386 object (FS prefixes) must be TASM ({$L}): BP7 BASM has no 386 instructions.
