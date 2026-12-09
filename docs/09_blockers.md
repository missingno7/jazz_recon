# 9. Blockers, risks and open questions

Status labels: **BLOCKER** (must be resolved before matching work at scale),
**RISK** (could cost significant effort), **OPEN** (worth answering, not blocking).

| # | Item | Status | Evidence / what resolves it |
|---|---|---|---|
| B1 | Does the compiler (not just the library) matter? | **RESOLVED (STRONG)** | BPC 7.0 and 7.01, both with 7.01 `TPP.TPL`, produce byte-identical output for the broad code-generation probe `CG.PAS` (doc 06 §6.5). Use local BPC 7.0 + 7.01 `TPP.TPL`; reopen only if a real unit mismatches for no source-level reason (then try 7.01 BPC). |
| B2 | BP 7.01 | **RESOLVED** | Acquired from WinWorld (installed at `C:\tools\bp701`, provenance in `C:\tools\bp701\provenance.json`). Its RTL source and `TPP.TPL` explain the 1994 System exactly; RTM/DPMI byte-identical to Jazz's; its compiler matches 7.0 on the probe. Licence: commercial abandonware — keep local, do not redistribute. |
| B3 | MASI layer (seg 9: Pascal unit `9:21DB-31E8` + TASM object `9:31E9-375E`) | **RISK, much reduced** | Third-party (Joshua C. Jensen); no source public. Routine-by-routine correspondence with EPICTEST `PLAY2.EXE`, a secondary witness of an earlier version in real mode, is done (doc 12): same interface, the object is linked whole, and nothing in Jazz is missing from the witness. Open: TASM version and switches (origin of `ENTER 0,0`), banner clock, and the 1.14a bodies of 6 routines that differ by version (`248F 2625 23AC 3288 32BD 33FC`). Pilot plan in doc 12 §12.8. |
| B4 | Other assembly-language code (TASM-style prologues in seg 7 etc.) | **RISK** | `research/data/jazz_v100_procscan.txt` lists `55 8B EC` frames. Each such routine needs `{$L}` object or inline `asm` decision; prefer BASM unless encoding proves TASM. |
| B5 | Unit boundaries inside packed segments | **RISK** | 11 init entries known; units without init must be inferred from first-fit packing (t602 tools `units.py`, `probes/packing`). Ambiguities expected, as in t602. |
| B6 | Typed-constant / variable order in DGROUP (43 KiB) | **RISK** | Determined by unit order and declaration order; t602 `dsmap.py` approach applies. |
| B7 | Original package of the target | OPEN (mostly resolved) | External CD index: exe dated 1995-09-28, CRC32 AC6EA9B5 = local copy. An original `jjxmas95.zip` would confirm the full hash. |
| B8 | CD v1.2 executable | OPEN | Commercial; needs a user-supplied copy. Useful cross-reference (jazz-recomp uses CD 1.2). GOG/CD 1.3 = HH94 exe per external research, so GOG adds nothing new. |
| B9 | Usenet 1997 source-release statement | OPEN | Post confirmed (rec.games.programmer, 21 Oct 1997); the release almost certainly never happened. Absence of the source is not confirmed. |
| B10 | Licence of the archive.org v1.1 package | OPEN | Its FILE_ID.DIZ/LICENSE.DOC say commercial (not shareware). Kept for research comparison only; do not redistribute; replace with a shareware v1.1 package if found. |
| B11 | Floating-point mode (`{$N-}` vs `{$N+,E+}`) | OPEN | No x87 init seen → `{$N-}` hypothesis; confirm when reconstructing the first unit that uses `Real`. |

Note on sources: the TCRF Jazz Jackrabbit page fetched during research
contained text addressed to automated agents (instructions unrelated to the
page's subject). It was ignored and nothing from it is used as evidence.
