# Symbol map (`research/data/symmap.json`, `tools/symmap.py`)

Every global, typed constant, routine (with parameter and local frame offsets), record layout, code-resident table and
constant group of `src/`, keyed to its address in the original `JAZZ.EXE` (hash in the file header). Lookup:
`python tools/symmap.py 'ActorTab[3].ActX'` (global, field path, `Unit.Name`, routine, constant, type), `DS:E600`
(offset to path), `5:0098` (code address to routine and offset from its entry); `--init` adds a typed constant's initial
bytes. `--generate` rebuilds the file from `src/`, the full build's `JAZZ.MAP`, the ledger and the original EXE;
`--check` (about 1 s, no build) fails when `src/` no longer agrees; `--validate` re-proves the facts against the EXE.

**Addresses.** `SEG:OFF` is the NE segment number and the offset inside it. The build is identical to the original in
every segment (PROVEN, `build_full --strict`), so the MAP's publics are original addresses. Segments 1..10 are code
(units listed in `units`), 11 is DGROUP (`mem_len` 0xF710 bytes; only the first 0x1678 bytes `file_len` come from the
file, the rest is zero at load), 12 is the 16 KB stack (separate selector: locals are passed as `SS:offset`). File
offset of any byte = `segments[n].file_off + off`; far pointers inside the image are relocated at load (selector words
change per run), which the signature windows avoid. Routine `start` is the ledger range start, `entry` the call target:
Pascal string literals precede the prologue (`pool` bytes, PROVEN against 116 map publics); `length` is from `start`.

**Frames (STRONG, `--validate`: 10274 of 10279 bp-relative operands fit; the rest are inline data decoded as code).**
Parameters are pushed left to right: the last one is at `bp+4` (near) or `bp+6` (far), `+2` more for a nested routine's
static link; var/const-structured/string parameters take 4 bytes, others their size rounded up to even. Locals go down
from `bp` in declaration order, objects over one byte word-aligned; temporaries (for limits, with-pointers) lie below
them inside `frame` (the `enter` operand). A function whose result is kept in the frame (9 of them, chosen by fit
against the code, field `result_slot`) has it as first local. `locals_partial` marks routines with an unsized type.

**Finding DGROUP in a running game (HYPOTHESIS, not run).** The DPMI host assigns selectors and addresses per run;
nothing but the NE order of segments is fixed. Scan emulated physical (or the process's linear) memory for the 32-byte
runs in `signature.windows` (all three; each avoids relocated words and covers typed constants the source never
writes, e.g. `123456ABCXZ.ARJAN.CLIFF.NIC` at DS:0014); a window must match exactly once. DGROUP base = match address
minus the window's `off`; any global is then at base + `off`, a field at + the field offset (`symmap.py` prints it).
Check a second window at its own offset before trusting the base. Reading through the DPMI LDT instead (selector in DS)
gives the same base.

**Dynamic memory (not in the map).** `Screens[1..17]`/`segscr[1..17]` (`U6_2CB1`) hold 17 pages allocated at start:
1..2 = `GlobalDosAlloc($10000)`, 3..5 = `GlobalAllocPtr($10000)`, 6..17 = `GlobalAllocPtr($FA00)`; the values are
selectors valid only in this run, their base addresses are in the LDT. `SegCodeAlias` are code-alias selectors of the
same pages (compiled sprites). Pointer variables (`BlockPtrs`, `FramePtr`, `FontFree`) hold such
selector:offset pairs, to be translated through the LDT; the Pascal heap (System heap manager) grows via `HeapFunc` and
GlobalAlloc. Stack variables live at `SS:bp+offset` of the routine's frame; use `entry` breakpoints to find `bp`.
