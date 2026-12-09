# 4. Existing reverse-engineering projects

Detailed notes with file:line citations: `research/notes/existing_re_projects.md`
(clones in the session scratchpad; nothing executed).

**Bottom line: no public disassembly, IDA/Ghidra database, symbol map or
decompilation of any DOS Jazz Jackrabbit executable exists** (unsuccessful
search across GitHub/web — not proof of absence). Everything public is either
a behavioural reimplementation (OpenJazz), a static recompilation of a
*different* build (jazz-recomp), or file-format documentation/editors.

## 4.1 OpenJazz (AlisterT/openjazz) — behavioural reimplementation

Use as a **map of data formats and vocabulary**, not as evidence of the
original algorithms.

* Reliable for what it loads: RLE scheme, plane-ordered (Mode-X) pixel data,
  level-file block order (level/world bytes XOR 210 / 4), 32-byte event
  record, 64-byte animation record, 20-byte bullet record, movement and
  modifier ID tables, BLOCKS/SPRITES/MAINCHAR/PANEL/fonts/`.0SC`/SOUNDS/
  PLANET/MACRO/BONUSMAP/MENU decoders.
* Explicitly unknown or fitted by eye: many movement IDs (5, 9, 10, 17-20,
  23, 40, 42, 43, 45), event bytes 1, 3, 7, 14, 16, 18-20, 27, 16 tile
  masks, several level-trailer words, physics/timing constants, palette
  cycling, demo rate.
* Never inspects the executable; distinguishes versions from data files only
  (MENU.000 > 200,000 B ⇒ Holiday Hare; episodes available if
  `LEVEL0.<world>` exists for worlds 0,3,6,9,12,15,30,33,36,50; worlds 50-52 =
  Christmas; `BONUSMAP.000` ⇒ bonus stage; `MACRO.1-4` demos; saves ending in
  "arjan" written by the original).
* One verified anchor: its savegame cipher uses Borland's
  `RandSeed := RandSeed * $08088405 + 1` (`Random`/`Randomize`), checked by a
  contributor against the original in DOSBox-X/Ghidra. In our exe the
  constant occurs once, inside System (file 0x35AD4), i.e. stock RTL `Random`.

## 4.2 jazz-recomp (sp00nznet/jazz-recomp, with its `pcrecomp` toolkit)

* **Target: "Jazz Jackrabbit CD (USA)" `FILE0001.EXE`, 234,752 bytes,
  1994-10-17** (CD v1.2; its `JAZZ.EXE` is a launcher). **Not our build.** No hash
  recorded; all addresses (`seg004_3D31`, `DS:E9A2`, …) apply to that build only.
* Structural numbers it reports are consistent with ours: 10 code segments,
  imports from `KERNEL` and `RTM` by ordinal (RTM 5 alloc, 6 free, 21 max free
  block; KERNEL Global*, GetWinFlags, InitTask, selector services,
  `__A000H/__B800H/__0040H/__AHINCR/__AHSHIFT`). Our v1.0 imports the same
  RTM ordinals 5, 6, 21.
* Code discovery: recursive descent + relocation targets + prologue
  heuristics + 9 hand seeds; 644 functions / 71,757 instruction heads; lifter
  output (7,147 C functions) is an artefact of splitting at branch targets.
* **No Borland RTL signature identification** — RTL routines were named from
  runtime behaviour. It attributes Crt/Dos routines at offsets 0x37DC-0x3BD7
  of segments 9 and 7; in our v1.0 Crt is exactly 9:3997-3FD2, consistent with
  BPC packing several units per segment (their attribution is plausible for
  Crt, unverified for "Dos.Intr" in seg 7).
* Independently supported by binary evidence: run-time compiled sprites
  (generated `mov [si+d],imm` runs, `add si,imm` per row, per-plane
  `rol al,1; adc di,0; mov si,di; out dx,al`, `retf`); Mode X with CRTC
  page flipping, pel panning and line-compare split for the panel; INT 8/9
  handlers installed via INT 21h/25h; ~70 Hz PIT; MASI driver chosen via
  `SOUNDCRD.INF` (`NOSNDCRD`, `PCSPEAKR`).
* Architecture assumptions, **not** facts about the original: paragraph
  selectors, `__AHINCR=1`, non-freeing heap, forced `DelayCnt`, skipped music
  calls, stubbed DPMI services.
* Value for us: a second NE parser to cross-check ours, a list of runtime
  facts, and a ready reference for the v1.2 CD build once we acquire it.

## 4.3 Other references evaluated

| Project | What it is | Useful to us? |
|---|---|---|
| ashdnazg/socher | Matching decompilation of a Turbo Pascal 3.01A program, CI validator masking machine-dependent bytes | Methodology template only (compiler unrelated). |
| ramikg/tdinfo-parser | IDA script for Turbo Debugger info in **MZ** files | Not for NE; has an address bug. Could read LBM.EXE's TDInfo (MZ). |
| game-frame `re-ghidra` skill (tanepiper) | Notes + tools: `tdinfo.py` (TD symbols in NE, segment N → selector 0x1000+8(N−1)), `nedis.py` NE disassembler with relocations, NE protected-mode emulator handling RTM 5/6/21 | Useful utilities and pitfalls (Ghidra + RTM.EXE crash, INT 34h-3Dh FPU emulation); not Jazz-specific. |
| ModdingWiki, J1E, JJ1MOD, JCS'94 | File-format docs and level/sprite editors | Data-format cross-checks. |
| TASVideos JJ1 resources | Gameplay/RNG/TAS notes | Behaviour checks later. |

Unfollowed leads: CYBERDEViL's JJSave (Codeberg; savegame RE from
assembly), reports of a 0.9 reviewer build and 1993 engine betas
(see [02](02_versions.md)).

> Note: one fetched page (TCRF's Jazz Jackrabbit page) contained text
> addressed to AI agents asking for unrelated actions; it was ignored and
> nothing from it was acted on. Worth a manual look if TCRF content is needed.
