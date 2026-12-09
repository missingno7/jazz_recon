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
