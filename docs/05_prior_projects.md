# 5. Findings from our previous reconstruction projects

Full survey: `research/notes/prior_projects.md` (paths, commands, facts vs
inferences). Repos were only read.

## 5.1 Which project is the real precedent

| Project | Target | Relevance to Jazz |
|---|---|---|
| cervii_recon, arabela_recon | TP 6.0 real mode, full byte-identical builds | Version identification, whole-file gate discipline |
| sam_recon | TP 5.0 + TASM objects, all defined load-image content equal | Mixed Pascal/asm, `{$L}` placement, residue policy, cross-version alignment (`atlas.py`, tag `matching-archive`) |
| duke1, pre2, pop2, aladdin | C/asm | General oracle/verifier practice |
| **t602_recon** (not in the given list) | **Text602 3.1, BP 7.0 `BPC -CP`, DPMI16 NE** | **Direct precedent**: same compiler family, target and file format |
| m602_recon | TP 6.01 | Best worked example of telling RTL patch levels apart |

None of the seven listed repos targets BP7 protected mode; t602 does, and it
installed `C:\tools\bp70`.

## 5.2 Reuse directly (from `D:\Prog\t602_recon\tools\`)

* `ne.py` (NE parser, all relocation kinds), `oracle.py SEG:OFF --relocs`
  (disassembly with relocation targets, asset hash verification).
* `bpc.py` — hash-pinned BPC/TASM runner under MS-DOS Player
  (`msdos.exe -e BPC.EXE -CP -M -GD`, ~0.08 s) with DOSBox-X fallback, flat
  staging, even-second mtime normalisation.
* `compare.py` + `proofkit.py` — strict NE range comparison graded STRICT
  EXACT / RELOCATION EQUIVALENT / PARTIAL; `verify.py` + ledger JSON gate.
* `harness.py` — per-unit placement harness (pads code/DS with generated units, checks against MAP).
* `libsig.py`, `prove_library.py` — stock BP7 library routine identification from `C:\tools\bp70\RTL`.
* `census.py`, `dsmap.py`, `vmt.py`, `units.py`, `hist_unitmap.py` — routine census, DS map, VMTs, unit map, cross-version unit mapping.
* Linker probes `probes/linker/run.py`, `probes/packing/`.

The small tools written here (`tools/neinfo.py`, `segmatch.py`,
`codesim.py`, `procscan.py`, `inventory.py`) are research-phase helpers and
should be retired in favour of the t602 tools once the pipeline is set up,
except `codesim.py` (instruction-shape similarity incl. real-mode MZ), which
has no t602 equivalent.

## 5.3 BP7 `-CP` linker model established in t602 (and consistent with Jazz)

* `{$S 16384}` default: whole units packed first-fit into code segments of
  ≤0x4000 bytes incl. a 2-byte header word = segment number; units never
  split; no inter-unit padding. (Jazz: every segment starts with its number;
  multi-unit segments are 14.8-16.3 KiB; >16 KiB segments hold one unit.)
* Unit order: reverse depth-first post-order of first use (not simply
  reversed `uses`); only smart-linked code participates.
* Only compatible `$C` attribute classes share a segment.
* DS: 16-byte prefix, all typed constants/VMTs in unit order, then all
  variables in the same order, System last. (Jazz: System typed consts at
  0x1562-0x15B3, System vars from 0xE932.)
* DS relocation table order is BPC's emission order, not sorted.
* `$W`, `$O` invisible under `-CP`; `InitEM86` call ⇔ `{$N+,E+}`.
* Different unit splits can produce identical EXEs — boundaries are not
  always recoverable.

## 5.4 Methodology to carry over

* Identify compiler patch level from **System startup/exit code and
  maintenance-changed routines**, not banners or small Crt/Dos routines
  (cervii, m602, sam) — exactly how the Jazz System difference was found.
* BP emits `55 89 E5` / `31 C0`; TASM/MASM `55 8B EC` / `33 C0`.
  `{$L}` object code follows the unit's Pascal code and initialisation.
* `assets/` immutable and hash-pinned; no original bytes committed or linked.
* Masked comparisons are diagnostics only; the gate is strict whole-file
  equality (cervii found 12 bytes only the whole-file compare caught).
* Undefined/residue bytes (sam `docs/object-holes.md`): report, never patch,
  never steer the compiler with dummy code. Jazz has no such bytes in the file
  (all gaps zero) — residue may still appear in the compiler-filled parts of
  segments if BPC leaves uninitialised buffers; none observed yet.
* Practicalities: `-X` option style (Git Bash mangles `/X`), delete stale
  outputs before compiling, one writer per shared file, stop after three
  same-family hypotheses yield identical output.
