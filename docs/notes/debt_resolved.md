# Resolved or stale debt rows (w10_debt triage, 2026-12-09)


| # | Row (short) | Status | Evidence |
|---|---|---|---|
| 1 | U_XXXX byte placeholders between known vars | RESOLVED | no U_xxxx arrays remain; the 59 neutral `U_`/`B_` fillers of src/U6_3CD7.PAS are single/short bytes (28 alignment-only, 31 needed: see new rows) |
| 2 | DrawQueue size vs direct refs EA6A-EA76 | RESOLVED | `DrawQueue: array[0..127] of DrawRec` + SpanLast0/1 + `SpanPages: array[0..255] of SpanRec` (src/U6_3CD7.PAS) |
| 6 (part) | unused parameter Pad of ScaleBitmap | RESOLVED | signature `(var Src, Dest; SrcW, SrcH: Byte; DstW, DstH: Word)` fills the 16-byte argument block; only local Unused remains |
| 7 | FrameData/FrameInfo extents, U_9780/U_8DFE | RESOLVED | all five frame tables are `[0..292]` (293 entries, one count); U_8DFE/U_9780 gone |
| 10, 39, 57 | WeaponAmmo extent guessed [0..3] / widened [0..7] | RESOLVED | `array[0..7] of Word` = 16 bytes = the FillChar/FillBytes size `$10` in U1A:1118, U4B:144, U5:3501; index 6 used by U5 (Inc(WeaponAmmo[6])); STRONG |
| 11 | harness stub names P6_3B77/P6_3BD3 | STALE | src/U6_2CB1.PAS calls ReadBlock/SeekPos; remaining stub scaffolding is the "harness" row above |
| 14, 17, 22 | U6_3CD7 placeholders VisPageOfs, ScrollX, SongPlaying, KeysInstalled, SavedSfxVolume, SavedMusicVolume, LevelEndTimer, U_E1D8 split | RESOLVED | all are named variables in src/U6_3CD7.PAS |
| 15 | LbmHeader raw Byte array | RESOLVED | `LbmHeader: IffPbmHeader` record with Be16/Be32 fields (w10_types), `WriteBlock(F, LbmHeader, SizeOf(LbmHeader))` |
| 21 | harness stub B_6D94 before L_6D95 | STALE | B_6D94/L_6D95 occur nowhere in src/ or probes/ |
| 31 | SfxRate DD6C, SfxName E4B2, SongSpeed | RESOLVED | `SfxRate: array[1..32] of Word`, `SfxName: array[1..32] of string[8]`, `SongSpeed: array[0..2] of Byte` declared in src/U6_3CD7.PAS |
| 32 | NameBuf and MenuSongOn from outside references | RESOLVED | NameBuf (U7A:377 string buffer), MenuSongOn (U2 876-895, U7A 332-343) are used in src/; no longer outside-only |
| 38 | Integer(WorldNo)/Integer(LevelNo)/Integer(WorldCount)/Byte(DifficultyLevel) casts | RESOLVED | w10_types: WorldNo, LevelNo, WorldCount Integer, DifficultyLevel Byte (+ U_E41D); casts gone from U4B |
| 40 | DetailLevel retyped Word | RESOLVED | typed const `DetailLevel: Word = 2` with unsigned compare (jbe) - the Word reading is the evidence, not an open choice |
| 43 | U_36B2 filler DS 36B2-39CB in U6_0994 | STALE | no such variable in src/U6_0994.PAS (var block holds CycleStep, Strip* only) |
| 44 | RowShade, P_89E6 extents | RESOLVED | `RowShade: array[0..2047] of Byte`; P_89E6 does not exist any more |
| 46, 63 | BlockMask 288 x 8 B, BlockPtrs 258, B+$F0 overrun | RESOLVED | `BlockMask 0..255 of 8 B`, `BlockFlags 0..255`, `BlockPtrs 0..255` (Pointer); the B+$F0 indices are `SavedBlockPtr` slots 0..15 (U5:3566-3567 `I + $F0`, B1B < 16), so indices stay <= 255: no overrun |
| 50, 106, 123, 125, 126, 132, 141 | shared U6_3CD7 type edits (LoopIdx, I_E1DC, Unk5, LevelTiles ^TileMap, Paths, HurtTimer/CamMode/FireInterval Integer, HeroAnimTab Word, BossDeathTimer/PlatformActor/ActorsPrevFrame, SparkTab/PhaseTab/CircleTab, NewFx1/NewFx2 params) | RESOLVED | all present in src/U6_3CD7.PAS, U9.PAS (NewFx1 P4/P6 Integer, NewFx2 Life Integer) and U5.PAS; only the neutral names I_E1DC and NewFx P4/P5/P6 remain (naming workers) |
| 54, 56 | DEV block / {$IFDEF DEV} in U7A init | STALE | no `IFDEF`/`DEV` in src/; probes/harness/u7a.json retains an `options` key only |
| 55 | U7A typed const bytes 0748-0766 not reconstructed | RESOLVED | `Tag_11 .. Tag_ST` typed consts at the head of the U7A implementation |
| 58 | placeholder body P1_2ED3 | STALE | P1_2ED3 does not exist; 1:2ED3 is StartLevel in src/U1A.PAS (#128 rows its unused locals) |
| 61 | BlockPtrs Longint with Longint(Ptr(..)) casts | RESOLVED | `BlockPtrs: array[0..255] of Pointer`, `BlockPtrs[K] := Ptr(SegV, OfsV)` (w10_types) |
| 71 | TDialog fields B10..B14, U3D | STALE | no TDialog; the dialog is `Dlg: TMenu` (U2:47); open question moved to the TMenu Unk/Tail row |
| 73 (part), 84, 95 | `{$I-}` header, no InOutCheck after Close in LoadMenuPicture / EpisodeMenu; one 05AF call at 2:3D97 | RESOLVED | unit header is `{$I-}`; the single InOutCheck comes from `{$I+}` around EnterHiScore (src/U2.PAS:2081-2203), explaining the oracle's one 16:05AF call; no per-routine `{$I-}` left |
| 74 | Integer(WorldNo) in Str() | RESOLVED | `Str(WorldNo, Num)` (U2:720); WorldNo is Integer |
| 76 | P2_13D3 / P2_0634 renames | STALE | StartMenuSong / DrawTitleFx are the only names in src/ |
| 100 | U3 HarnessKeep in prove_u3 | STALE | tools/prove_u3.py has no HarnessKeep; the same mechanism survives in tools/prove_u8.py (harness row above) |
| 102 | U3 neutral names, U_xxxx fillers | RESOLVED | U3 var block carries named variables; remaining unreferenced bytes are in the filler rows |
| 105 | U_E41E blob indexed U_E41E[$E41E], Crouching split | RESOLVED | `Crouching: Boolean` is a plain variable; U_E41E is gone |
| 108 | DrawQueue narrowed, SpanPages replaces U_EE6A | RESOLVED | as #2 |
| 114, 122 | MacroState Integer -> Word, Word(MacroState) cast | RESOLVED | `MacroState: Word` in src/U7_38A2.PAS:25 and no cast at any use (U3 5503, U5 4759) |
| 127 | PhaseTab harness-only spec row | RESOLVED (scaffolding) | PhaseTab/CircleTab are regular typed consts in src/U5.PAS:50-66 |
| 140 | MsgX/MsgY Word with Integer() casts | RESOLVED | `MsgX, MsgY: Integer`, negative literals (U5 2928, 3497, 3916-3928) after w10_types |
| - | NEW. 30 unreferenced fillers that must stay: U_8DF4(4 B) U_9D10(256 B) U_9E50(4 B) U_C539 B_C53B U_E197 B_E1FF... | RESOLVED | 23 were padding before a new var section (BP-VARSEC); the rest are named or Unused1..5 |
| - | NEW. 40 referenced variables still carry neutral names (B_E1F0 B_E1F2 B_E410 LevelKind SkyOrbBlock B_E470-E474... | RESOLVED | all named; the remaining ones are Unused*/Unread* (no reader in any version) |
| - | non-removable unreferenced fillers B_39D3, U_39EB, U_39EE (128 B), U_3AF9 (#52, #130)... | RESOLVED | three were padding before a var section; the 128 bytes are an unused File variable |
| - | HG_ gap variables still present: U2 HG_1D4E 1D52 1D59 281E 2820 2832 284C, U5 HG_3616 361C 361F 3624 3641 3648... | RESOLVED | padding rows replaced by var sections; the rest renamed Unused<offset> |
| - | U_E41D filler byte after DifficultyLevel (now Byte): LoadMacro/SaveMacro still read/write the 2-byte macro hea... | RESOLVED | padding before a var section |
| - | GravisPad and CheatUsed kept Byte although all stored values are 0/1 and tests are boolean: both are written t... | RESOLVED | GravisPad is Boolean; CheatUsed has its own row |
| - | Color $35 of DrawEntry (hurt blink, speed boost, bird flash) sets the graphics controller to XOR with set/rese... | RESOLVED | recolours into palette bank $20 (shots.md) |
| - | one-byte fillers at odd addresses in front of an even one (U2 U_1D59; U5 Unused361F Unused3641 Unused364F Unus... | RESOLVED | done: replaced by var sections in U2, U5, U7A |
