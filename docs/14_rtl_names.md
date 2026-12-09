# 14. Library code: System and Crt named from the BP 7.01 RTL

**Status (2026-12-09).** Done for HH94.
- Segment 10 (System) is placed byte-exactly against the 7.01 RTL objects, apart from fixups.
- So is the Crt part of segment 9.
- Every label is in `kb/symbols.csv` as `ORIG` (source S09), 207 rows.
- All 59 RTL entry points referenced by game code are named.

## 14.1 Method

| Step | Tool | What it does |
|---|---|---|
| Assemble | `python -P tools/rtlasm.py` | Copies the 7.01 RTL `.ASM` sources to `build/rtlasm`. Assembles the objects `SYSTEM.PAS` links for DPMI, plus `CRT.OBP`, with BP 7.0's TASM 3.2 under MS-DOS Player. Options are those of the RTL makefile: `tasm -t -w- -z -e`, plus `-d_DPMI_` for `.OBP` objects. Produces `.OBJ` + `.LST` files. |
| Place | `python -P tools/rtlobj.py build/rtlasm 10 --csv research/data/rtl_system_labels.csv` (and `9 --objs CRT`) | Takes the CODE image of each object from its OMF LEDATA records, with every FIXUPP location masked. Searches for it in the segment. Each object found has exactly **one** hit with all unmasked bytes equal. Each listing label (public or local, code or data) then gets its exact address. |
| Name | `python -P tools/kb_import/gen_rtl.py` | Writes the labels to the KB. Labels sharing an address become one row with the others in `alt`. The note holds the source comment and the count of far references from game code. |
| Uses | `python -P tools/rtlcalls.py --md research/data/rtl_calls.md` | Lists every RTL entry point that code outside System and Crt references, by name, with the segments it is called from. |

`tools/rtlmap.py` (mnemonic-sequence anchoring with no assembler) was the first attempt. It is kept only as a fallback for libraries whose objects cannot be rebuilt.

## 14.2 Segment 10 = stock System, objects in `{$L}` order

The segment holds 24 objects, contiguous from 10:0002 (after the segment-number word) to the segment end at 10:1C18. Each one is byte-exact apart from fixups.

| Object | Range | | Object | Range |
|---|---|---|---|---|
| DAPP | 0002-028A | | STRH | 0E6F-1085 |
| DEND | 028B-035B | | TFIO | 1086-116C |
| WMEM | 035C-05A7 | | FP48 | 116D-1481 |
| ERRC | 05A8-060E | | F48H | 1482-14CD |
| TCTL | 060F-07C2 | | F48F | 14CE-1940 |
| TGPC | 07C3-095E | | RAND | 1941-19E2 |
| TCHR | 095F-09EF | | DINT | 19E3-1AC5 |
| TSTR | 09F0-0A56 | | SINT | 1AC6-1B41 |
| TINT | 0A57-0AE6 | | FFUN | 1B42-1BCD |
| FCTL | 0AE7-0CA5 | | MEMH | 1BCE-1C05 |
| PARS | 0CA6-0D2D | | CHAR | 1C06-1C18 |
| VARH | 0D2E-0D45 | | | |
| LONG | 0D46-0E6E | | | |

What this shows:
- **System contributes no Pascal code** to the program.
- **Smart linking works per object.** An object is linked whole (unreferenced labels are present) or not at all. This is the same behaviour doc 12 proved for MASI's `{$L}` object.
- **Not linked:** DLIB, EI86, EI87, F87H, OBJH, DF87, TPCH, TBOL, TF48, TF87, TFUN, FDIR, CINT, CF48, CF87, DIRH, LOVF, SETH, DF48, SF48, SF87, DMTH.

## 14.3 Crt

| Part | Range | Contents |
|---|---|---|
| `CRT.PAS` code | 9:375F-379B | `Break` (375F: `Halt(255)` via `HaltTurbo`), then the unit initialisation (376C). The KB name for the initialisation, `CrtUnitInit`, is `IMPL` because it has no name in the source. |
| `CRT.OBP` | 9:379C-3D99 | Byte-exact, with 168 fixup bytes masked. It is the end of segment 9. |

The initialisation runs `Initialize; AssignCrt(Input); Reset(Input); AssignCrt(Output); Rewrite(Output)`. This places System's `Input` at `DS:F484` and `Output` at `DS:F584`; both are in the KB.

Segment 9 is therefore: game code 0000-21DA, MASI 21DB-375E (doc 12), Crt 375F-3D99.

## 14.4 What the linked library says about the game source

These facts come from which objects and entry points are referenced (`research/data/rtl_calls.md`). They constrain how the source is reconstructed.

| Evidence | Consequence for the source |
|---|---|
| No reference to `StackCheck`, `RangeCheck`/`RangeError` or `Overflow` from any segment, MASI included. LOVF is not linked. | The units were compiled `{$S-}`, `{$R-}`, `{$Q-}`. `$S+` is BP's default, so `$S-` was set explicitly, on the command line or in every unit. |
| `InOutCheck` is referenced 54 times (segs 1, 2, 4, 7). `GetIORes`/`IOResult` is referenced 28 times (MASI, segs 1, 2, 4, 6, 7, 9). | `{$I+}` and `{$I-}` both occur. Which one is active is visible per call site, which fixes the directive placement. |
| F87H, EM86/87 and the 80x87 Str/Val objects are not linked. FP48, F48H and F48F are linked. `RAdd`, `RSub`, `RMul`, `RDiv`, `RFloat`, `RRound`, `RSin` and `RCos` are called **only from seg 2**. | `{$N-}`: 6-byte `Real` is used in one unit, probably to build a sine or cosine table. Real arithmetic was **not** covered by the BPC 7.0/7.01 code-generation probe (doc 06), so it needs a probe before that unit is matched. |
| OBJH and DMTH are not linked. | No constructors, destructors, virtual or dynamic methods. Plain `object` types without a VMT are still possible. |
| SETH is not linked. | No set operations that need the library: no large sets and no set constructors with variable bounds. Small-set code is inline. |
| These string helpers are linked: `SStore` (224 references), `SConcat`, `SLoad`, `SCompare`, `SCopy`, `SDelete`, `SPos`, `SChar`, `SPacked`, plus `StrInt` and `ValInt`. | Heavy use of `string` (menus, file names, text). There are no `Real` `Str`/`Val` calls (SF48 is not linked). |
| These file helpers are linked: `AssignFile`, `ResetFile`, `RewriteFile`, `ReadBlock`, `WriteBlock`, `SeekFile`, `CloseFile`, `GetFPos`, `GetFSize`, `GetFEof`. | Untyped `file` with `BlockRead`/`BlockWrite` is the data path. There is no typed `file of` record I/O, because typed I/O would use `ReadFile`/`WriteFile`. |
| Text I/O: `WriteStr`, `WriteChar`, `WriteInt` and `WriteLine` are called from segs 1, 2, 5 and 6. `ReadText`/`ReadLine` are never called. | `Write`/`WriteLn` to text files only, probably console output or logs; no `ReadLn`. `ReadEnd` and `WriteEnd` share address 10:0928, so the KB row is `ReadEnd` with alt `WriteEnd`. In context these calls are `WriteEnd`. |
| `GetParCnt`/`GetParStr` from seg 1; `InitRand` from seg 4; `RandInt` 103 times; `NewPtr` 5 times; `GetFreMax` 3 times. | `ParamCount`/`ParamStr` in the main program. `Randomize` and `Random(n)`. `New`/`GetMem` are used rarely; most memory is allocated through `GlobalAllocPtr` (doc 12). There is a `MaxAvail` check. |
| `BlockMove` (VARH) is called 21 times, from seg 1 only. | Compiler-generated copies of large values (record or array assignment), all in seg 1. |
| `UpperCase` (`UpCase`) is called 7 times. Crt's `Sound`/`NoSound`, `ReadKey`/`KeyPressed`, `GotoXY` and `WhereY` are used. | PC-speaker sound and Crt keyboard and cursor use. |

## 14.5 Corrections to earlier KB rows

- `10:0007` was seeded as `SystemInit` (`ORIG`). Borland's name is **`InitTurbo`** (`DAPP.ASM`): the first call of any program.
- `9:376C` was seeded as `CrtInit` (`ORIG`). It is the unnamed initialisation section, now **`CrtUnitInit` (`IMPL`)**. `CrtInit` is a different, original label inside `CRT.ASM`, at 9:3810.
- `kb_bootstrap.py` no longer seeds either row.
