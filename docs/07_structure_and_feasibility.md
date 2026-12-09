# 7. Preliminary executable structure and matching feasibility

Build analysed: `assets/dos_v1.0_registered/JAZZ.EXE` (v1.0, SHA-256 `5318de18…5224`), the only
build available when this analysis was made. The canonical target chosen later
(doc 08) is v1.3 HH95; it has the same 12-segment layout and module
structure (v1.3 summary: `research/data/jazz_hh95_v13_ne.txt` — 2,991 relocations,
204,401 code bytes, 16 KiB stack), so the findings below carry over.
Raw outputs: `research/data/jazz_v100_ne.txt|json`, `jazz_v100_procscan.txt`,
`jazz_v100_procs.csv`.

## 7.1 Module / unit structure (evidence-derived)

Main program (1:0002) calls initialisers in this order (= unit initialisation
order; BPC link order is the reverse):

| # | Init entry | Segment content | Identification |
|---:|---|---|---|
| 0 | 10:0007 | System | BP7 RTL (modified, see 06) |
| 1 | 9:39A4 | Crt (9:3997-3FD2) | stock BP 7.0 Crt — PROVEN |
| 2 | 6:3C88 | unit in seg 6 | — |
| 3 | 9:340F | MASI interface unit + `{$L}` MASI 1.14a object | strings |
| 4 | 6:2C0D | unit in seg 6 | sound/music (SOUNDS.000, MENUSNG.PSM) |
| 5 | 7:368D | unit in seg 7 | VGA / Mode-X, MACRO (demo) files |
| 6 | 4:3CFC | unit in seg 4 | keyboard ISR 4:3A65, SOUNDCRD.INF / MDRV driver load |
| 7 | 6:08F5 | unit in seg 6 | — |
| 8 | 5:94BE | seg 5 (38 KiB, PRELOAD) | main game loop, cheats, HUD |
| 9 | 4:0E07 | unit in seg 4 | planet screen, in-game menu, save/load |
| 10 | 2:63A2 | seg 2 (25 KiB) | menus/options/episodes |
| main | 1:003E | `begin X; Y; end.` | calls 1:236B (startup unit in seg 1) and 2:6063 |

Units with no initialisation part are not visible in this list: at least the
units in segments 1 (after the main body), 3 and 8, and probably more inside
the packed segments. **Lower bound: 13 game modules + MASI object + Crt + System.**
Unit boundaries are recoverable only up to the ambiguity noted by t602
(different splits can link identically).

Procedure census (recursive descent from relocation-proven far targets only,
lower bound): 253 far + 261 near entries; 249 `ENTER` frames, 121 `55 89 E5`,
18 TASM-style `55 8B EC`, 126 frameless. Pascal `interrupt` procedures exist
(timer ISR 1:3E47, keyboard ISR 4:3A65, 4:3ABA) — compiler-generated
`push ax…es; enter/push bp; mov ds,DGROUP` prologues, i.e. Pascal source.

Hidden development switch (no symbols): segment 1 compares the first
command-line argument, de-obfuscated by −0x60 per character, against the
typed constant at DS:00C0 → **`coolplay`**; on match it sets two flags
(DS:D6C2=2, DS:D6F6=1) and prints "Debug mode on.". Also present:
`SCREEN-0.LBM` screenshot name, "!try figure diz out! greetz, arjan" and a
greetings list in data/code — personal developer text, not debug records.

## 7.2 What makes this target tractable

* **Pure BPC output, no packer, no overlay, no debug trailer, no padding
  residue** — every byte between segments and at the tail is zero.
* Code is fully relocated: every far call/pointer carries an NE relocation
  with its exact target (2,727 records) → procedure entries, inter-unit call
  graph and segment assignment are given by the file itself.
* System and Crt are Borland library code: Crt is byte-equivalent to BP 7.0,
  System nearly so; they need not be reconstructed, only the right TPP.TPL.
* A directly comparable project exists: **t602_recon** (BP 7.0 `-CP`) with an
  NE comparator, BPC runner, unit placement harness, DS map and a proven
  first-fit linker model (see [05](05_prior_projects.md)).
* Game code is small: ≈186 KiB of game code + ≈5.4 KiB typed constants
  (cf. sam_recon, comparable size, matched).

## 7.3 Risks

| Risk | Severity | Notes |
|---|---|---|
| Compiler patch level (7.0 vs 7.01) unknown; System differs from 7.0 | **High** (blocks byte identity) | Needs BP 7.01 (or proof that System was rebuilt). Every other unit could still be proven with 7.0 if 7.01's code generator is identical for them — unknown. |
| MASI 1.14a object (third-party, TASM) — no source known | Medium | Must be reconstructed as TASM source to reproduce the OBJ, unless the original MASI library/OBJ surfaces. TASM version must be identified. |
| Linked TASM modules in seg 7 / seg 9 | Medium | Assembler version and OBJ ordering. |
| Run-time-generated ("compiled") sprite code | Low for matching | The generator is ordinary code; the generated code lives in memory only. The UGE README (Mar 1993) already describes it: "compiles sprites to special code to display sprites FAST". |
| `{$C}` attributes, `$G+`, `$S`, `$D` must be reproduced per unit | Low | Directly visible in NE flags/code. |
| Inline `db 66h` 386 sequences inside BASM | Low | Must be written as the same `db` bytes. |
| Unit-split ambiguity | Low | Choose readable split consistent with packing; document. |

## 7.4 Cross-version / pre-history evidence available now

* **UGE 1993 (TP 4.0, real mode)**: algorithmic ancestors, not byte ancestors.
  Instruction-shape overlap with Jazz is small (≤2 % per segment outside the
  RTL) but real hand-written VGA code is shared: the unchained-VGA/60 Hz
  tweak sequence (`3C4:0604, 0100, 0300; 3D4 reg 11 unlock; 0D06, 3E07 …`)
  at Jazz 7:3743 equals G_MAIN 0x7481. Interrupt handlers (timer, keyboard)
  have the same structure. Editor terminology (`world`, `level`, `event`,
  `Intel. type`, walk/fire animation ranges, hitpoints, fire type/speed,
  score, moving/animation speed, pattern, horizon toggle, sample, 240 blocks
  per world, 4×4 solidity sub-blocks, constant 60 fps tweaked mode) is the
  vocabulary of the later level format — see [03](03_symbols_and_dev_material.md)
  for the comparison with OpenJazz's event layout.
* **LBM.EXE symbols** (TP 7.0, `VGA29.PAS`): Arjan's real identifiers for his
  VGA helper code (`SetUpMode`, `SetPage`, `LoadLBM`, `ReadLBMTest`, `ytab`,
  `crtc`, `segscr`, `vgadump`, `fontfile`, `palettefile`, `BMHDtype`, Dutch
  `Eind`…) — naming-style evidence and candidate names for Jazz's VGA unit,
  to be confirmed by code correspondence (`research/data/lbm_tdinfo_names.txt`).
