# Jazz Jackrabbit (DOS) — pre-reconstruction research

Goal of the project: a readable source reconstruction of DOS Jazz Jackrabbit
that rebuilds the original executable byte-for-byte with its original
toolchain. This folder records the research phase only; no large-scale
reconstruction has started.

Labels used throughout: **PROVEN** (reproducible from a command or byte
comparison), **STRONG**, **HYPOTHESIS**, **UNKNOWN**.

## Summary

* **Toolchain:** Borland Pascal 7 `BPC -CP` (16-bit protected mode, NE under
  RTM/DPMI16), `{$G+}`, per-unit `{$C}` attributes, Crt, plus a TASM-built
  MASI 1.14a sound library and some other assembly. Stub = BP 7.0's 16STUB with the
  loader filenames patched to `rtm.000`/`dpmi.000`. (doc 06)
* **Builds found:** v1.0 (local; shareware copy identical), v1.1, v1.3 Holiday
  Hare 1994 (= CD 1.3 = GOG exe) and v1.3 Holiday Hare 1995 — one continuous code
  base with the same 12-segment layout. Known but not acquired: 0.9 reviewer
  copy, CD 1.2. (docs 01, 02)
* **Key finding:** the 1994 builds link **Borland Pascal 7.01's** runtime
  library (PROVEN against the acquired 7.01 RTL source and `TPP.TPL`); the
  runtime files shipped with Jazz are 7.01's, byte for byte. The Oct 1995
  relink (HH95) used BP 7.0's library with otherwise identical game code. (doc 02 §2.3, doc 06 §6.5)
* **Canonical target:** `JAZZ.EXE` v1.3, Holiday Hare 1994 (= CD 1.3 = GOG exe),
  239,872 B, SHA-256 `928d2623282f7ddecb61946600dcdcc9e128beecb734233e8d38940992298078`. (doc 08, revision 2)
* **Symbols/source:** no symbol table, MAP or source for JAZZ.EXE found
  (search was unsuccessful; absence is not confirmed). The 1993 Universal Game
  Editor gives terminology and enum names matching Jazz's event and movement IDs; LBM.EXE carries
  TDInfo names. (doc 03)
* **Toolchain for the build harness:** local BPC 7.0 + BP 7.01 `TPP.TPL`. BPC
  7.0 and 7.01 produced byte-identical output on a broad code-generation probe.
  Main remaining risks: MASI/TASM objects and unit boundaries. (docs 06 §6.5, 09, 10)

## Documents

| Doc | Contents |
|---|---|
| [01_inventory.md](01_inventory.md) | `assets/` inventory, hashes, formats, duplicates |
| [02_versions.md](02_versions.md) | version history, builds in hand, cross-version comparison |
| [03_symbols_and_dev_material.md](03_symbols_and_dev_material.md) | symbols, dev material, UGE, Usenet statement, negative findings |
| [04_existing_re_projects.md](04_existing_re_projects.md) | OpenJazz, jazz-recomp, socher, tdinfo-parser, wikis |
| [05_prior_projects.md](05_prior_projects.md) | lessons and reusable tools from earlier matching projects |
| [06_toolchain.md](06_toolchain.md) | compiler/linker/RTL evidence and probes |
| [07_structure_and_feasibility.md](07_structure_and_feasibility.md) | segment/unit structure, code shape, feasibility |
| [08_canonical_target.md](08_canonical_target.md) | the chosen oracle, reasons, rejected candidates |
| [09_blockers.md](09_blockers.md) | blockers, risks, open questions |
| [10_next_steps.md](10_next_steps.md) | ordered plan for the reconstruction phase |
| [11_bootstrap_clues.md](11_bootstrap_clues.md) | library sources, symbols, related code and other bootstrap material |
| [12_masi_pilot.md](12_masi_pilot.md) | MASI routine correspondence Jazz / PLAY2 / CONVERT, difference classes, smart linking, pilot plan |
| [13_semantic_recovery.md](13_semantic_recovery.md) | knowledge base (`kb/`), name tiers, typing rules that keep matching, workflow, extraction backlog |
| [LEDGER.md](LEDGER.md) | match classes and ledger format; `python tools/verify.py` is the gate |
| [notes/workflow_review.md](notes/workflow_review.md) | which workflow ideas from other projects were adopted/rejected, with evidence |
| [COMPILER.md](COMPILER.md) | proven BPC/TASM/harness facts, mismatch triage order, measured dead ends (read before matching) |
| [QUEUE.md](QUEUE.md) / [PARKED.md](PARKED.md) | integrator's work queue / parked lines with reopen conditions |
| [workers/](workers/COMMON.md) | worker contract and brief template (see also ../AGENTS.md) |
| [14_rtl_names.md](14_rtl_names.md) | System/Crt placed byte-exactly from assembled BP 7.01 RTL objects; library names; compiler directives implied by the linked library |

Supporting data: `research/data/`, notes: `research/notes/`, probes:
`research/probes/`, game packages: `assets/` (provenance in
`assets/PROVENANCE.json`); BP 7.01: `C:\tools\bp701`, tools: `tools/`.

## Reproducing the main results

```
python tools/inventory.py assets
python tools/neinfo.py assets/dos_v1.3_hh95/JAZZ.EXE
python tools/verdiff.py assets/dos_v1.3_hh94_repack/JAZZ.EXE assets/dos_v1.3_hh95/JAZZ.EXE
python tools/sysdiff.py assets/dos_v1.3_hh95/JAZZ.EXE 10 research/probes/p2/P2.EXE 2
python tools/sysdiff.py assets/dos_v1.3_hh94/JAZZ.EXE 10 research/probes/p3_tpl701/P2.EXE 2
```

Probes are built with `C:\tools\nmlgcdos\msdos.exe -e BPC.EXE -CP -GD X.PAS`
inside the probe directory (BP 7.0 files copied in).
