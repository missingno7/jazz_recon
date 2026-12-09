# 13. Semantic recovery: knowledge base and naming workflow

The goal is a strictly matching reconstruction that is also readable as a game codebase and
historically faithful. That makes naming and typing part of every reconstruction step from
the start, not a cleanup pass. This doc defines how evidence about names, types and terms is
collected, ranked and used. The knowledge base (KB) itself lives in `kb/`; its format and
rules are in `kb/README.md`.

## 13.1 Principles

1. **Primary evidence decides.** The binaries, their strings and data files, debug symbols,
   the original editor, Borland's library sources and Jensen's own material outrank every
   modern project. OpenJazz, jazzed, ModdingWiki and similar sources are semantic help:
   - they suggest meanings and names;
   - when they disagree with the binaries, the binaries win, and the community reading is
     kept as an alternative.
2. **Every name carries its provenance tier**:
   - `ORIG` — original material about this entity;
   - `XBIN` — original material carried over through proven correspondence;
   - `IMPL` — our name, checked against the implementation;
   - `COMM` — from a community project;
   - `PROV` — provisional or unknown.

   The tier describes where the name comes from, not how sure we are of its meaning. Whether a
   `COMM` name's meaning has been checked against the code goes in `note` (`verified: …`).
   An inferred name is never presented as an original symbol.
3. **Names are free; types are not.** BP writes no identifiers into the executable, so a name
   can never break matching. Type choices can (§13.4). Pick the most meaningful
   representation that still compiles to the oracle bytes.
4. **Low overhead.** Provenance lives in the KB, not in source comments. One CSV row per
   entity, filled in when the entity is reconstructed. Bulk extractions stay as raw tables
   in `research/data/` and are cited, not copied.

## 13.2 Sources and what each yields

| Source (`kb/sources.csv`) | Yields | Tier | State |
|---|---|---|---|
| S01 JAZZ.EXE HH94 | strings: file names, messages, MASI banner, module description; import ordinals; code structure | ORIG / IMPL | file names and imports seeded |
| S02 other Jazz builds | version-specific strings; the 0.9 developer screen (`vidmem`, `spritecode`, `Compiled on`, `seg:`, `ofs:`); diffs that localise features | ORIG | to extract |
| S03 G_EDIT (1993 editor) | enum tables: intelligence types 0-25, items, backgrounds, weapons | ORIG → XBIN for Jazz | seeded |
| S04 G_MAIN (1993 engine) | ancestor engine code (e.g. G_MAIN `7481` ≡ Jazz `7:3743`), error-message table | XBIN | correspondence to build |
| S05 LBM.EXE TDInfo | Arjan's identifiers: VGA29 unit (`SetPage`, `SetUpMode`, `Palette`, `FileExist`), BMHD fields, 35 type names, locals | ORIG; XBIN after matching to Jazz seg 7 | seeded (229 symbols, 35 types) |
| S06 UGE docs | editor terminology (G_HELP, README, PLAYGUID, BUG) | ORIG | to extract |
| S07/S08 data files | level-file **name blocks written by the designers**: event names (137 distinct), animation names (267), bullet names (27), level-block names (57), 31 sample names, 24 music files (`tools/levelnames.py` → `research/data/level_names.csv`, 6,200 rows) | ORIG | extracted; samples and music seeded |
| S09 BP 7.01 RTL/WinAPI source | names of library code: System, Crt, WinAPI and the KERNEL/RTM imports | ORIG | imports seeded; System routine map to build |
| S10/S11 EPICTEST | MASI correspondence (doc 12); PSM command names (`PlayPatt`, `JumpLoop`, …); `SetupMASI` | ORIG / XBIN | seeded |
| S12-S14 Jensen sources | coding style and switches; PS16 header field names (`Sig`, `SongName`, `TypeOfFile`, `CommentOfs`, …) for the **predecessor** of PSM | ORIG; names transfer only with structural proof | conventions recorded (doc 12) |
| S15 OpenJazz, S16 jazzed, S17 Format-*.txt, S18 ModdingWiki | event/anim/bullet record fields, behaviour and modifier ids, file formats, player-anim and level-sound slots | COMM | imported: 436 terms in 36 domains, 43 types (28 records, 15 file formats); 60 rows flag CONFLICT between the community sources |
| S19 jazz-recomp | runtime facts for a different build (CD 1.2) | COMM | cited in doc 04 |

A first cross-check of primary sources against each other is already in the KB:
- Joining each level's event names with the behaviour byte of the same event record (byte 4)
  shows that the designers' labels fit G_EDIT's 1993 intelligence types:
  - 2 "Ledge walker" ↔ `toytlelittle`, `armordillowalk`;
  - 6 "Fly: flies pattern" ↔ `fly`, `swordfly…`;
  - 16 "horizontal mover: 1 time" ↔ `swordleft/right`;
  - 21 "destructable scenery" ↔ `shoot wall`, `shootblox`.
- Behaviour ids above 25 did not exist in 1993. Their terms come from designer labels
  (`IMPL`): 26 springs, 28 bridges, 30 swinging platforms, 37/38 push/bouncer, …
- Byte 4 of the event record is therefore the behaviour id. This supports the community
  field name `movement` with primary evidence.

## 13.3 The knowledge base

`kb/sources.csv`, `symbols.csv` (located entities), `types.csv` (record fields, enum values,
file layouts), `terms.csv` (vocabulary not yet tied to one entity), `xref.csv` (correspondences
between binaries), `import/` (staged bulk rows). Tools:

| Command | Purpose |
|---|---|
| `python -P tools/kb.py check` | schema, tiers, source ids, locations, duplicates, record gaps and overlaps |
| `python -P tools/kb.py loc 9:21DB` | everything known about a location, including correspondences |
| `python -P tools/kb.py find spring` | search names, alternatives and terms |
| `python -P tools/kb.py pascal TYPE` | draft Pascal declaration of a type from `types.csv` |
| `tools/kb_bootstrap.py` | one-time seeding from primary evidence (refuses to overwrite) |
| `tools/levelnames.py` | designer name blocks from level files |
| `tools/sidebyside.py` | listings annotated with KB names (`<GlobalDosFree ORIG>`) |

After the community merge the KB holds 1,318 rows (`kb.py stats`). The seeded primary content covers:
- the HH94 unit-initialisation order (11 inits; System, Crt and MASI identified, the others PROV);
- the MASI unit: 60 routines with names and tiers, plus 59 PLAY2 correspondences;
- all 21 KERNEL/RTM imports with Borland's names;
- `GlobalAllocPtr`/`GlobalFreePtr` and `LongShl`;
- the LBM.EXE symbols;
- G_EDIT enums, behaviour ids 0-53, PSM chunk ids and command names, samples, music and file names.

## 13.4 Representation rules that keep matching

BP's code generation depends on types in these ways. Within these limits, always choose the typed form.

| Free (identical code either way) | Constrained (changes bytes; pick to match the oracle) |
|---|---|
| any identifier | signedness: `Integer`/`ShortInt` give `IMUL`/`IDIV`/`CWD`/`CBW`/`SAR`/`JL`; `Word`/`Byte` give `MUL`/`DIV`/zero-extend/`SHR`/`JB` |
| untyped `const` names for immediates | typed constants: they live in DS and change data layout |
| enumerations instead of byte codes, if the range fits a byte and `$R-` | element size and index base of arrays (`[1..n]` vs `[0..n-1]` changes displacements; element size changes `SHL`/`MUL` patterns) |
| records instead of offset arithmetic: field access is the same `[base+disp]` | record size and field order. BP never pads record fields; `$A` aligns only variables and typed constants |
| sets and subranges whose storage size matches | `with` blocks (one `LES DI` kept) vs repeated designators; temporaries |
| `var` parameter names, local variable names | parameter kind (`var`/value/`const`), parameter order and size, near vs far (interface vs implementation, `$F`) |

When the observed code needs an unstructured form, use the narrowest one, such as an
`absolute` overlay or a variant record, and record why in the type's `note`.

## 13.5 Workflow (applies to every routine and structure from the first pilot on)

1. **Consult.** Before writing a routine or type, run `kb.py loc <addr>` and `kb.py find` for
   the terms involved. Follow its `xref` rows to the witnesses (PLAY2, G_MAIN, LBM, other Jazz
   versions) and read their names, strings and data.
2. **Name.** Take the strongest tier available. If several sources compete, the primary
   evidence chooses; the others go to `alt`. Without evidence, use a meaningful `PROV` name if
   the role is clear, otherwise an address name (`P9_21DB`, `V78C2`, field `f0E`).
3. **Type.** Model data as records, enums, arrays and constants per §13.4. Link runtime
   records to their file layouts (`link` column) when a loader shows the correspondence.
4. **Match.** Compile and compare. A typing change that breaks matching is reverted; the
   rejected form is noted on the type.
5. **Record.** Update the KB in the same change as the source: name, signature, tier,
   evidence, and any new terms or fields. Upgrade a `PROV` name only with new evidence.
   Run `kb.py check`.

The source tree then reads as a game codebase. The KB keeps the provenance, so a later
native port or level editor can use the same names and record definitions and know how
far to trust each one.

## 13.6 Extraction backlog (ordered by value per effort)

1. ~~**Community import.**~~ Done: `kb/import/comm_*.csv` (generators in `tools/kb_import/`),
   merged with `tools/kb_merge.py`. Curated rows kept; 53 community readings attached to
   existing primary rows. Open conflicts to settle from code:
   - difficulty range 0..3 vs 0..4;
   - event bytes 24/25 (pieces vs bridge/chain length) and the reference direction of 26 (angle);
   - movement 23 (G_EDIT "bouncing objects" vs "flip tiles"), 27, 41, 57;
   - modifiers 3 and 9;
   - path node order and units.
2. **Event-record semantics from data** (started). Designer animation names confirm:
   - byte 4 is the behaviour;
   - bytes 5/6 are an animation pair, left/right for most events but up/down for springs;
   - 28/29 are the pickup/death animation;
   - 30/31 are the attack animation, left/right.

   To do: the remaining bytes against the `hard`/`easy` labels, bullet names and sample names.
3. ~~**Library names by code identity.**~~ Done (doc 14). System (seg 10) and Crt are placed
   byte-exactly from assembled 7.01 RTL objects; 207 `ORIG` labels are in the KB, and all 59
   RTL entry points that game code calls are named (`research/data/rtl_calls.md`). The
   linked-object set also fixes compiler directives: `{$S-,R-,Q-,N-}`, with `$I` mixed.
4. **LBM.EXE VGA29 → Jazz seg 7.** Find the Jazz counterparts of `SetPage`, `SetUpMode`,
   `Palette`, `FileExist`, … by code correspondence (same compiler family). This gives `XBIN`
   names for the video unit.
5. **G_MAIN/G_EDIT → Jazz.**
   - Shape-level correspondence (TP 4.0 vs BP 7), the error-message table, and the
     intelligence-type dispatcher.
   - G_HELP/README/PLAYGUID terminology into `terms.csv`.
6. **Other Jazz versions.** The 0.9 developer screen labels; version diffs that localise
   features such as cheats and demo code.
7. **PSM.**
   - Chunk layout from Jazz's loader `LoadPsm` (`9:280E`) and PLAY2.
   - PS16 field names apply only where the structures demonstrably carry over.

The backlog runs alongside the reconstruction. Each unit reconstruction first pulls whatever
these extractions have produced for its area.
