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

## For future units
capsule.py prints a `source form` line per routine; workers follow docs/workers/COMMON.md "Source form".
U6_0994's 386 object (FS prefixes) must be TASM ({$L}): BP7 BASM has no 386 instructions.
