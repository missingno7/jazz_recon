# 10. Next steps (start of the reconstruction phase)

Ordered so that each step can fail cheaply before larger work begins.

**Applies to every step from 5 on:** the semantic workflow of doc 13 §13.5. Consult `kb/`
before naming or typing anything, use typed records/enums/constants within the limits of §13.4,
and record names, signatures, tiers and evidence in `kb/` in the same change as the source.
The extraction backlog (§13.6) runs in parallel and feeds each unit before its reconstruction starts.

0. ~~Decide B1 (compiler).~~ Done 2026-12-09: 7.0 and 7.01 `BPC.EXE` give
   byte-identical output on the probe. Harness toolchain = local
   `C:\tools\bp70\BIN\BPC.EXE` + BP 7.01 `TPP.TPL`
   (`C:\tools\bp701\BIN\TPP.TPL`, SHA-256 in `C:\tools\bp701\SHA256SUMS`).
1. ~~**Pin the oracle.**~~ Done: config/assets.sha256 + tools/oracle.py (no copy needed; `assets/` is immutable).
   Was: Copy `assets/dos_v1.3_hh94/JAZZ.EXE`
   (Holiday Hare 1994 / CD 1.3 / GOG, v1.3) to `oracle/JAZZ.EXE`, make it
   read-only, record SHA-256 `928d2623…8078` in a manifest checked by every build.
2. ~~**Build/verify harness.**~~ Done 2026-12-09: t602_recon's bpc/compare/harness/proofkit/verify/ne/oracle
   ported (docs/LEDGER.md), workers via docs/workers/ and tools/integrate.py, queue in docs/QUEUE.md. Was: Port t602_recon's `bpc.py` (MS-DOS Player
   driver), `verify.py`/`compare.py` (per-segment byte + relocation compare)
   and `ne.py` onto `tools/neinfo.py`/`segmatch.py`. Add a post-link step that
   reproduces only the documented stub patch (`rtm.exe→rtm.000`,
   `dpmi16bi.ovl→dpmi.000`) — the only non-linker bytes.
3. **Skeleton link.** A program with 11 empty units + Crt + MASI stub,
   `{$D Game System by Digital Dimensions fax:+31-10-4667327, cserve:74101,1577}`,
   BP 7.01 `TPP.TPL`,
   `{$G+}`, `{$S 16384}`-style packing, per-unit `{$C}` attributes and a 16 KiB
   stack, to reproduce the NE header, segment count/flags and stub exactly.
4. ~~**System + Crt proof.**~~ Done: `tools/prove_library.py` (ledger `library`): System 10:0002 and Crt
   9:375F RELOCATION EQUIVALENT. Was: Confirm the chosen BPC with 7.01 `TPP.TPL` links a byte-identical seg 10 and
   the Crt part of seg 9 once the program uses the same RTL routines (the
   routine set is visible from relocations into seg 10).
5. **Pilot: MASI** (doc 12 §12.8). Object first (TASM version and switches, clock for the
   banner), then the Pascal unit with BPC `-CP` against Jazz, then a real-mode witness
   build against PLAY2 for the routines graded EXACT/RELOC/LAYOUT/MODEL. This validates
   compiler, assembler, linker, unit reconstruction and relocation handling on code
   with a second witness. A small Jazz-own unit (seg-3 or seg-8 helper) follows as the
   second pilot.
6. **Unit map.** Use far-entry tables, init entries and packing rules to
   assign every procedure to a unit; record in `research/data/unitmap.csv`.
   Cross-check names with UGE G_EDIT terminology, OpenJazz and jazz-recomp.
7. **MASI to seg-9 exactness.** Place the pilot unit and object in the real seg 9 (after
   the preceding unit(s), before Crt), reproducing DS addresses `78C2…`/`0AAE…` and the
   object at `9:31E9`. Jazz is the only target; PLAY2 stays a witness.
8. **Scale out** unit by unit (leaf units first), keeping each unit
   byte-exact before moving on.
9. Later and optional: secondary oracles from the same sources —
   HH95 (same code, BP 7.0 `TPP.TPL`, 1995 text edits) and v1.0/v1.1
   (conditional defines; doc 02 shows they share most code).

Reusable tools from this phase (`tools/`): `inventory.py`, `neinfo.py`,
`segmatch.py`, `codesim.py`, `procscan.py`, `verdiff.py`, `sysdiff.py`, `tdinfo.py`,
`routinemap.py`, `masimap.py`, `masipairs.py`, `sidebyside.py`, `kb.py`, `kb_bootstrap.py`,
`levelnames.py`, `rtlasm.py` + `rtlobj.py` + `rtlcalls.py` (library code, doc 14).
