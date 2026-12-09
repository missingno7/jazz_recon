# Reconstruction debt (integrator-maintained)

Matching-specific or unexplained constructs that remain in src/ (docs/workers/COMMON.md "Natural source and
reconstruction debt"). Each is provisional: byte equality does not show the declaration is right. Close an item by
replacing it with a better-supported natural form (proof unchanged) or by evidence that it is genuine.

| Unit | What | Where | Evidence / question | Impact |
|---|---|---|---|---|
| U6_3CD7 | `U_XXXX` byte placeholders between known vars (16 + const U_14C6) | DS 78D4-F46D | layout fixed by anchors; real names/types unknown, probably vars of units not yet matched | shared-layout |
| U6_3CD7 | `A_E66A` size: direct refs at EA6A-EA76 fall inside its 2048 B | DS E66A | array may be [0..127] with other vars after it | shared-layout |
| U6_2CB1 | Gap arrays for unreferenced typed consts / vars | DS 092C-0A4B (288 B), 427A-6911 | owned by U6A/U6_2CB1 per layout, unused by either: data of another unit or dead | shared-layout |
| U6_2CB1 | unused locals (`J`, `U`, ...) kept for frame size | several routines | may be genuine leftovers | low |
| U6_2CB1 | unit cut: U6A + U6_2CB1 landed as one unit | 6:2222-2CDC | two-unit variant also matches; link order and RowOfs use favour two units (HYPOTHESIS) | layout |
| U6_3CD7 | unit start 39F0 vs own unit at 39F0-3A33 | 6:39F0 | builds cannot decide | layout |
| U4A | unused local `Unused` and unused parameter `Pad` in ScaleBitmap | src/U4A.PAS | frame `enter 0x10` with [bp-2] never read; `retf 0x10` with [bp+0x12] unused - possibly a genuine leftover | low |
| U6_3CD7 | tables `P_92E8: array[0..293] of Pointer`, `W_9E54: array[0..292] of Word` and filler `U_9780` split out of `U_8DFE` | DS 92E8-A09D | U4A reads both tables (4:00A9, 4:0284); lengths fill the gap to the next known var, no bounds evidence | shared-layout |
| U4C | unused locals keeping frame size (Spare in 4 asm routines; J1..J4 in UpdateStatus, J1 in InitStatus) | src/U4C.PAS | enter n,0 frames in the oracle with no [bp-k] reference to the slot (w4_u4c) | low |
| U4C | W_3B8A unreferenced word and C_0768 as the only typed constant: extent of the U4C DS blocks 0768-076D (three words of 213 in the file image) and 3B86-3B8B taken from the unit map | src/U4C.PAS | DS image 0768: d5 00 d5 00 d5 00; unitmap gap (w4_u4c) | shared-layout |
| U4C | A_E234 extent array[0..3] of Word guessed; foreign variables of U6_3CD7 split out of opaque U_ arrays (odd-offset Byte fillers U_E201/U_E42D required by BP-ALIGNLOC) | src/U6_3CD7.PAS | indexed access [E234+2*B_E42C] only; prove_u6_3cd7/u4d/u7_38a2 unchanged (w4_u4c) | shared-layout |
| U4C | proof harness declares U6_3CD7 variables in a harness-only stub because landed U6_2CB1 still calls stub names P6_3B77/P6_3BD3 (real U6_3CD7 names them ReadBlock/SeekPos); U6B/U1C/MASI stubs too | probes/harness/u4c.json | U6_2CB1.PAS line 94 (w4_u4c) | low |
| U4C | UpdateStatus tests L_E45C+10 > L_E18C inside L_E45C > L_E18C (always true), as the oracle compiles | src/U4C.PAS | oracle 4:329D+0103 (w4_u4c) | low |
| U1C | unused local Dummy: Integer in TimerInt | src/U1C.PAS TimerInt | oracle ENTER 2,0 frame; no access to [bp-2] in the routine (d_u1c) | low |
| U1B | U6_3CD7 variable placeholders split: W_8E52, W_C544 (word reads by U1B; neighbours stay filler arrays) | src/U6_3CD7.PAS | DS refs in 1:3C1B; arrays split at even addresses (d_u1b) | shared-layout |
| U1B | LbmHeader declared as raw Byte array (IFF FORM/PBM + BMHD bytes) | src/U1B.PAS | bytes at DS:076E-0795 read from the oracle; owner unit by position (before U7_3530 consts) (d_u1b) | type |
| U7_3530 | B_0797 unreferenced Boolean const between KeyPressed and ChainOld | src/U7_3530.PAS | DS:0796-0798 bytes; 0797 not referenced by any routine (d_u7_3530) | low |
| U7_3530 | U6_3CD7 variable placeholders split into B_E1FE B_E218 B_E21A B_E21B B_E666 (+filler arrays) | src/U6_3CD7.PAS | DS refs in 7:33BE/7:3364/7:32F5/1:3DF7; owner is U6_3CD7 by unit map (d_u7_3530) | shared-layout |
| U4 | unused local Spare: Integer in InitStar | src/U4.PAS InitStar | oracle frame is enter 2,0 with no [bp-2] reference (w4_u4) | low |
| U4 | Spare local in UpdateStars (bp-4 unreferenced) | src/U4.PAS UpdateStars | locals at bp-2,-6..-10h; bp-4 never used (w4_u4) | low |
| U4 | Spare: array[0..7] of Byte local in ShowApproach | src/U4.PAS ShowApproach | frame bytes bp-6..-0Dh unreferenced between Pos and Dt; BannerX (bp-3D2h) is assigned but never read (w4_u4) | low |
| U4 | harness stub U6B declares B_6D94 Byte before L_6D95 (odd DS offset 6D95 needs a preceding byte) | probes/harness/u4.json | unit var sections start word-aligned; real U6B layout unknown (maybe A- or packed record) (w4_u4) | shared-layout |
| U4 | U6_3CD7 split of U_E1D8 into B_E1FE/B_E1FF/B_E218/B_E219 pieces; U6_2CB1 calls renamed P6_3B77/P6_3BD3 -> ReadBlock/SeekPos | src/U6_3CD7.PAS, src/U6_2CB1.PAS, probes/harness/u6_2cb1.json | proofs u6_3cd7 and u6_2cb1 unchanged with the edited copies (w4_u4) | shared-layout |
| U6B | unused local Longint in LoadSfxFile | src/U6B.PAS LoadSfxFile (6:2F30 frame: [bp-0x106..-0x103] never referenced) | enter 3BA frame; locals after the value-string copy start at [bp-0x108]; four bytes above are unreferenced in the oracle (w4_u6b) | low |
| U6B | unused Word local in SpeakerSfx, PlaySfx, PlaySfxPan | src/U6B.PAS (enter 6 / enter 2 / enter 2; [bp-2] never referenced) | oracle frames are 2 bytes larger than the referenced locals/with-temp (w4_u6b) | low |
| U6B | eight separate const sections for B_0A4C..B_0A5A | src/U6B.PAS interface (DS:0A4C-0A5B) | BP-CONSTSEC: Byte consts in one section pack; the oracle has them at even offsets 0A4C,0A4E,..,0A5A (value A0, F0, then 0) (w4_u6b) | shared-layout |
| U6B | db 66h, 31h, 0C0h / 31h, 0DBh for xor eax,eax / xor ebx,ebx in FindEntry | src/U6B.PAS LoadSfxFile.FindEntry | oracle bytes 66 31 C0 and 66 31 DB; BASM encodes xor r,r as 33h (COMPILER.md TA-ASSUME) (w4_u6b) | low |
| U6B | explicit jne/jmp pairs and unrolled name compare in FindEntry asm | src/U6B.PAS LoadSfxFile.FindEntry | BASM does not lengthen conditional jumps (BP-BASMJMP); oracle has jne+5/jmp pairs at +C0..+E2 and +134..+169 (w4_u6b) | low |
| U6B | TMasiSample.Unknown42 split into Unknown42 Byte + Mode Byte; Unknown45 cast to Longint for the rate | src/MASI.PAS TMasiSample (proposed change), src/U6B.PAS | LoadSfxFile stores a byte at +0x43 and a Longint at +0x45; kb/types has Unknown42 Word at +0x42 and Rate at +0x49 (w4_u6b) | type |
| U6B | DrvFn12 result Word (kb: Byte); DrvFn17 second parameter Integer (kb: Word) | src/MASI.PAS (proposed change) | 6:3364 stores ax into a Word array without xor ah,ah; 6:33CF pushes -0x7F (BPC Error 76 for a Word parameter) (w4_u6b) | type |
| U6B | Sfx[0] and VoiceA are the two voice samples (two vars instead of one array [-1..32]) | src/U6B.PAS | DS:6990 sample at array base-0x60: code addresses element I at 69F0+I*60h and FreeSample at 6990 and 69F0 (w4_u6b) | shared-layout |
| U6B | SfxRate DS:DD6C, SfxName DS:E4B2, Rgb_E47A (U6_3CD7 filler arrays split) | src/U6_3CD7.PAS (proposed change) | 6:3696 reads [2*I-0x2296] and 9*I+0xE4A9; 6:376B writes bytes at DS:E47A and E47C; index base 1 is chosen for even alignment of the Word / string[8] arrays (w4_u6b) | shared-layout |
| U6B | NameBuf (DS:7694) and B_7798 are declared from outside references only | src/U6B.PAS interface | no U6B routine uses them; linear-sweep references: seg 7 reads/writes DS:7694 as a string, seg 2 tests DS:7798 as a flag; names and roles are PROV (w4_u6b) | shared-layout |
| U4B | five unused Integer locals (Unused1..5) in ReadSaveFile | src/U4B.PAS ReadSaveFile | frame 0x2A8 and local offsets -0x8E..-0x95 and -0xA8 unreferenced in the oracle; no use found (w4_u4b) | low |
| U4B | unused Longint local Pad in WriteSaveFile | src/U4B.PAS WriteSaveFile | 4 bytes at bp-0x188..-0x185 never accessed (w4_u4b) | low |
| U4B | unused Integer local after Phase in SlotMenu | src/U4B.PAS SlotMenu | temps start at bp-0x314, two bytes below Phase (bp-0x212..), nothing accesses them (w4_u4b) | low |
| U4B | asm statement 'and Idx, 7Fh' in DrawText | src/U4B.PAS DrawText | Pascal Idx := Idx and $7F compiles to mov/and/mov (probe P1 and trials 7-9); oracle has and word [bp-0e],7Fh with imm16 (w4_u4b) | low |
| U4B | Hi := Byte(Sel = n) instead of Ord(Sel = n) | src/U4B.PAS GameMenu, SlotMenu | Ord(Boolean) gives cwde, oracle has xor ah,ah (trial 14/15) (w4_u4b) | low |
| U4B | typecasts Integer(W_E1D4), Integer(W_E1D6), Integer(W_E1DA), Byte(W_E41C) on U6_3CD7 Word variables | src/U4B.PAS WriteSaveFile/ReadSaveFile | cdq sign extension before xor with Random(256) in WriteSaveFile means Integer variables; E41C is accessed as a byte; owner declares Word (U4C also casts Byte(W_E41C)) (w4_u4b) | type |
| U4B | A_E234 declared array[0..3] of Word but FillChar clears 16 bytes | src/U4B.PAS ReadSaveFile; src/U6_3CD7.PAS | push 0xE234; push 0x10; FillMem in 4:1663 +0390 (w4_u4b) | shared-layout |
| U4B | C_148A retyped Integer -> Word in src/U6_3CD7.PAS | src/U6_3CD7.PAS | GameMenu compares it with jbe (cmp [148A],2; jbe) (w4_u4b) | type |
| U4B | Greeting string[33] at DS:02B4 owned by U4B by assumption | src/U4B.PAS | unitmap says U4B consts start at 02B5?; the bytes at 02B4 are a length byte 0x21 and 33 characters, 4:1663-12D6 references 02B5 with count 34 (w4_u4b) | shared-layout |
| U6_0994 | unused local Spare: Word in P6_0002 (frame slot [bp-10h]) | src/U6_0994.PAS P6_0002 | enter 14h; locals at bp-0Eh and bp-12h with nothing at bp-10h (w4_u6_0994) | low |
| U6_0994 | U_36B2 filler array DS:36B2-39CB (unreferenced by this unit) | src/U6_0994.PAS | unit map vars 369C-39CB; only 369C-36B0 referenced by the unit (w4_u6_0994) | shared-layout |
| U6_0994 | Gap1/Gap1b/Gap1c fillers around the palette tables in U6_2CB1 (split of the former Gap1) | src/U6_2CB1.PAS | tables 43FC/487C/517C/547C referenced by U6_0994; sizes of the tables beyond the referenced extent are guesses (w4_u6_0994) | shared-layout |
| U6_0994 | B_78E6 (2048 bytes), P_89E6 (256 pointers) extents guessed from the owner array bounds | src/U6_3CD7.PAS | only element accesses by U6_0994 seen (w4_u6_0994) | shared-layout |
| U6_0994 | unit init is `asm jmp @1; db 'fucking rejects'; @1: end` (text jumped over in code) | src/U6_0994.PAS init 6:0994 | oracle bytes at the init are a short jmp over 15 ASCII bytes; a Pascal-only init cannot place them (trial 11); an authors' signature in an asm statement is plausible but unproven (w4_u6_0994) | low |
| U6_0994 | A_80E6 (288 x 8-byte records) and A_89E6 (258 Longints, used by U6_0994 asm as far pointers) - extents chosen to fill 80E6-8DED | src/U6_3CD7.PAS | U9 copies records/Longints by index B+$F0; U6_0994 asm loads dx:bx from A_89E6[i]; Longint (not Pointer) because U9 moves elements through ax/dx (w4_u6_0994) | shared-layout |
| U9 | unused locals J (UpdateFx, UpdateSparks, FireShot), U1/U2 (UpdateShots), Dx/Dy2/Unused* (ShotAim) kept for frame layout | src/U9.PAS | removing them shifts bp offsets; oracle frames contain the slots (w4_u9) | low |
| U9 | CellFree written as BASM assembler | src/U9.PAS CellFree | trial 1: Pascal Mem[] form did not match (w4_u9) | low |
| U9 | literal 'SX + 0 < W_C546' kept | src/U9.PAS UpdateShots | oracle emits the add of 0 (w4_u9) | low |
| U9 | shared U6_3CD7 type edits: W_78D6->I_78D6, W_E1DC->I_E1DC Integer, AnimDef.Unk5 ShortInt, P_78D8 ^TileMap, B_80E6 -> A_80E6 record array | src/U6_3CD7.PAS | signed compares/cwde in oracle (w4_u9) | shared-layout |
| U7A | unreferenced locals (U1, U5, Spare, Pal 768 B PaletteType) keep frame sizes | LoadPage, PlaySlot, EncodeText, ShiftFont | frames enter 0x318/0x316 in oracle (w4_u7a) | low |
| U7A | B_39D3/B_39D5 single-byte fillers and U_xxxx gap arrays in the var block | src/U7A.PAS var block | oracle DS layout 369C-3B85 (w4_u7a) | shared-layout |
| U7A | {$V-} so string[n] locals pass to var S: string | unit header | Error 26 otherwise (w4_u7a) | low |
| U7A | DEV block in unit initialization (if Ofs(X)=0) with harness option -DDEV keeps unreferenced routines linked until the unreconstructed callers (LoadFont, 301E) land | unit init and probes/harness/u7a.json | smart linking (w4_u7a) | low |
| U7A | typed-const bytes 0748-0766 not yet reconstructed (used by 223D) | U7A consts | unwritten routine (w4_u7a) | shared-layout |
| U7A | {$IFDEF DEV} block in the unit init referencing near routines (harness compiled with -DDEV) so smart linking keeps EncodeText/ShiftFont and others before their callers exist | src/U7A.PAS init | harness-only scaffolding; no code without DEV; remove with the -DDEV option when LoadFont, 7:223D and 7:301E land (w4_u7a) | low |
| U7A | A_E234 widened to array[0..7] of Word | src/U6_3CD7.PAS DS E234-E243 | U7A ExpandText indexes word 4; U4B ReadSaveFile clears 16 bytes at E234; upper bound unproven (w4_u7a) | shared-layout |
| U1A | placeholder body P1_2ED3 (routine 1:2ED3-3BED not reconstructed; body only links the near loaders) | src/U1A.PAS P1_2ED3 | no ledger entry for 1:2ED3 (w4_u1a) | low |
| U1A | unused locals keep frame sizes (LoadSprites Unused18/Unused118/Unused130, LoadLevel Unused2..Unused30E, LoadWorld Unused106, InitJazz Unused2/3/4) | src/U1A.PAS | enter sizes and local offsets (w4_u1a) | low |
| U1A | W_2FE8 unreferenced DS:2FE8 | src/U1A.PAS interface var | no code refs (w4_u1a) | shared-layout |
| U1A | A_89E6 typed Longint (U9 assigns Longints) but holds far pointers; U1A casts Longint(Ptr(..)) / Pointer(A_89E6[K])^ | src/U6_3CD7.PAS, src/U1A.PAS LoadBlocks | U9.PAS:786 type mismatch with Pointer (w4_u1a) | type |
| U1A | A_C54C kept as array of array[0..31] of Byte for U9; U1A reads it through EventRec(A_C54C[I]) | src/U1A.PAS LoadWorld | U9 indexes bytes (w4_u1a) | type |
| U1A | A_80E6 is 256 eight-byte records, but U9 indexes it (and A_89E6) with B+$F0 up to 287, i.e. into B_88E6 and A_89E6/S_8DE6 | src/U6_3CD7.PAS DS 80E6-8DEF; src/U9.PAS | U1A sees separate direct references to B_88E6 and S_8DE6 (string[9]); U9 index arithmetic compiles identically under $R-; either the arrays are longer or the U9 index is a genuine overrun (w4_u1a) | shared-layout |
| ? | unused locals Unused1, Unused2 (two Integer slots) | P2_2F58 (2:2F58) | frame 0x30E: slots bp-30A/bp-30C never referenced (w6_u2c) | low |
| ? | unused local Unused: Integer | P2_383A (2:383A) | F sits at bp-82; removing it shifts the frame (measured, 4 bytes) (w6_u2c) | low |
| ? | unused local Unused: Integer | P2_3D6F (2:3D6F) | Higher/Enter/Esc sit at bp-3..bp-5; removing it shifts the frame (measured) (w6_u2c) | low |
| ? | unused locals Unused1, Unused2, Unused3 (assigned 0, never read) | P2_428D (2:428D) | frame 0xC: slots bp-2, bp-4 unreferenced; bp-6 only written (xor ax,ax) (w6_u2c) | low |
| ? | unused local Unused (Integer slot) | DrawJoyGrid (2:407D) | frame 0x14: slot bp-4 unreferenced (w6_u2c) | low |
| ? | unused local Unused: Real (6 bytes) and write-only Sig string | P2_4473 (2:4473) | Sig at bp-18E needs 6 bytes between Check and Sig; Sig := "END.0SC" is never read (w6_u2c) | low |
| ? | unused local Unused: Longint next to Pos | P2_481D (2:481D) | R at bp-8A, Pos at bp-84: 4 bytes between never referenced (w6_u2c) | low |
| ? | TDialog fields B10..B14 and U3D (roles unknown) at DS:1B08 | src/U2.PAS spec data | fields not word aligned => record; layout 128 bytes (w6_u2c) | shared-layout |
