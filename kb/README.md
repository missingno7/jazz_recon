# Semantic knowledge base

Shared, machine-checked record of what the original game's identifiers, types and
terms were — or are best believed to be — with provenance. Consult it **before**
naming any routine, variable, type, field or constant in reconstructed source, and
add to it whenever a reconstruction step establishes something new.
Checked by `python -P tools/kb.py check`; queried by `python -P tools/kb.py find TEXT|LOC`.

## Tiers (strongest first)

| Tier | Meaning | Example |
|---|---|---|
| `ORIG` | Name or term taken directly from historical material about **this** entity: debug symbols, original editor tables and docs, strings in the binaries, level-file name blocks, Borland RTL/WinAPI sources for library code | `GlobalAllocPtr` at `1:3F30`; G_EDIT intelligence type 9 "Vertical sweeper" |
| `XBIN` | Original name carried over from **another** binary or source through proven code/structure correspondence | LBM.EXE `SetPage` → the matching Jazz routine; PLAY2's PSM command names → Jazz's PSM dispatcher |
| `IMPL` | Name inferred by us and verified against the implementation (what the code does, how data are used) | `MasiDosAlloc` for `9:21DB` |
| `COMM` | Name from a modern community project or document (OpenJazz, jazzed, ModdingWiki, Format-*.txt, J1E) | OpenJazz `bulletPeriod` |
| `PROV` | Provisional or unknown; address-derived names (`P9_21DB`, `V78C2`, `f0E`) are always `PROV` | |

Rules
- One chosen name per entity (`name`); competing names go to `alt` as `Name(TIER src)`.
  The chosen name takes the strongest tier available; any exception is explained in `note`
  (e.g. the original term is not a valid identifier, or is ambiguous).
- The tier records where the **name** comes from, not how sure we are of the meaning. When the
  implementation confirms a `COMM` name's meaning, keep `COMM` and write `verified: <evidence>` in `note`.
- Never upgrade a tier by repetition: three community projects agreeing is still `COMM`.
- Community material is semantic help, never authority: conflicts are settled by the
  binaries and other primary evidence; the losing reading stays in `alt`/`note`.
- Identifier spelling follows the original author's style where it is attested
  (LBM.EXE symbols: procedures `SetPage`, `LoadLBM`, `FileExist`; types `PaletteType`,
  `PointType`; short lower-case variables `pal`, `page`, Dutch words such as `Eind`).
  Do not "modernise" attested names.
- Identifiers do not reach the executable, so names never affect matching. Types do:
  choose record/enum/array representations that compile to the oracle bytes (see doc 13).
- Source files carry no per-identifier provenance comments; the KB is the record.
  Exception: a one-line comment where an `ORIG` term was adapted to be a legal identifier.

## Files

| File | One row per | Key |
|---|---|---|
| `sources.csv` | evidence source | `id` (`S01`…) |
| `symbols.csv` | located entity: unit, procedure, variable, typed constant, import, table | `loc` + `kind` |
| `types.csv` | type member: record field, enum value, array/format layout; header row per type has empty `member` | `type` + `member` |
| `terms.csv` | term/vocabulary item not (yet) tied to one code entity: event behaviours, items, sounds, file names, messages, cheats | `domain` + `key` |
| `xref.csv` | correspondence between locations in different binaries | `a` + `b` |
| `import/` | staged rows from bulk extraction (`tools/kb_import/` generators), merged with `tools/kb_merge.py` (curated rows win; imported readings go to `note`) | — |

`loc` syntax: `9:21DB` (HH94 code), `DS:78C2` (HH94 DGROUP), `KERNEL.184` (import),
`<BIN>:seg:off` for another binary (`PLAY2:0126:0000`, `LBM:0087:0030`,
`G_MAIN:…`, `V100:…`), `-` when not located yet.
`evidence`: ` ; `-separated `Sxx[:detail]` references into `sources.csv`.
