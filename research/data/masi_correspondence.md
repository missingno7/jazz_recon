| Jazz | B | PLAY2 0126: | B | grade | ratio | via | differences (instr. counts) | role |
|---|---:|---|---:|---|---:|---|---|---|
| 9:21DB | 45 | 0000 | 50 | FIELD/CONST | 0.216 | call+sig | dpmi:7 field:2 realmode:11 | conventional-memory alloc (Size: Longint): Pointer |
| 9:2208 | 45 | 0032 | 29 | IMPL | 0.414 | call+sig | dpmi:6 impl:2 realmode:5 | free (var P: Pointer) |
| 9:2235 | 38 | 004F | 144 | IMPL | 0.290 | call+sig | dpmi:18 field:3 impl:4 realmode:18 | pointer + longint offset |
| - |  | 00DF | 30 | ONLY-PLAY2 |  |  |  | alloc wrapper (8 param bytes), real-mode build only |
| 9:225B | 70 | 00FD | 70 | RELOC | 1.000 | shape | reloc:3 |  |
| 9:22A1 | 17 | 0143 | 17 | RELOC | 1.000 | shape | reloc:1 |  |
| 9:22B2 | 30 | 0154 | 30 | RELOC | 1.000 | shape | reloc:1 |  |
| 9:22D0 | 23 | 0172 | 23 | RELOC | 1.000 | shape | reloc:1 |  |
| 9:22E7 | 29 | 0189 | 29 | RELOC | 1.000 | shape | reloc:1 |  |
| 9:2304 | 168 | 01A6 | 166 | LAYOUT | 1.000 | shape | branch:5 callform:2 reloc:2 |  |
| 9:23AC | 227 | 024C | 186 | IMPL | 0.886 | shape | branch:7 callform:1 impl:16 reloc:1 | uses DOS memory (GlobalDosAlloc in Jazz) |
| 9:248F | 406 | 0306 | 250 | IMPL | 0.488 | call | branch:4 callform:10 dpmi:27 dsaddr:4 field:17 impl:64 reloc:8 | driver load/initialise (calls stub f0) |
| 9:2625 | 97 | 0400 | 54 | IMPL | 0.431 | call+sig | callform:6 dpmi:13 impl:9 reloc:6 | driver unload/free |
| 9:2686 | 16 | 0436 | 16 | IMPL | 0.667 | sig | callform:1 impl:3 reloc:1 | free DOS block (P: Pointer) |
| 9:2696 | 241 | 0446 | 276 | MODEL | 0.910 | shape | branch:10 callform:4 dsaddr:4 realmode:13 reloc:4 | sample/upload path |
| 9:2787 | 23 | 055A | 23 | EXACT | 1.000 | shape |  |  |
| 9:279E | 20 | 0571 | 20 | EXACT | 1.000 | shape |  |  |
| 9:27B2 | 92 | 0585 | 90 | LAYOUT | 1.000 | shape | branch:2 callform:2 reloc:2 |  |
| 9:280E | 2019 | 05DF | 1996 | IMPL | 0.992 | shape | branch:49 callform:8 const:15 dsaddr:8 field:12 impl:8 reloc:50 | PSM loader |
| 9:2FF1 | 384 | 0DAB | 371 | FIELD/CONST | 1.000 | shape | branch:10 callform:13 const:4 field:8 reloc:13 | PSM unload |
| 9:3171 | 102 | 0F1E | 143 | MODEL | 0.816 | shape | branch:4 callform:2 dsaddr:1 realmode:14 reloc:2 |  |
| 9:31D7 | 18 | 0FAD | 18 | LAYOUT | 1.000 | shape+init | dsaddr:3 | unit initialisation (called from program startup) |
| 9:31E9 | 108 | - |  | ONLY-JAZZ |  | object |  | OBJECT DATA: banner "Generic MASI Interface Routines v1.14a ..." (Jazz only) |
| 9:3255 | 32 | 0FBF | 30 | IMPL | 0.968 | object | impl:1 | OBJECT DATA: code-segment variables (Jazz +1 word: 3273 code alias) |
| 9:3275 | 19 | - |  | ONLY-JAZZ |  | order+fn |  | Jazz only: set code-alias selector (called from driver load) |
| 9:3288 | 53 | 0FDD | 57 | IMPL | 0.706 | order+fn | branch:1 impl:10 |  |
| 9:32BD | 179 | 1016 | 129 | IMPL | 0.562 | order+fn | csalias:1 dsaddr:16 field:1 impl:30 |  |
| 9:3370 | 16 | 1097 | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:3380 | 5 | 10A5 | 5 | LAYOUT | 1.000 | order+fn | csaddr:1 |  |
| 9:3385 | 10 | 10AA | 10 | LAYOUT | 1.000 | order+fn | csaddr:2 |  |
| 9:338F | 4 | 10B4 | 4 | FIELD/CONST | 1.000 | order+fn | const:1 |  |
| 9:3393 | 10 | 10B8 | 10 | LAYOUT | 1.000 | order+fn | csaddr:2 |  |
| 9:339D | 10 | - |  | ONLY-JAZZ |  | order+fn |  | Jazz only: extra getter (cs:[3259]) |
| 9:33A7 | 33 | 10C2 | 33 | LAYOUT | 1.000 | order+fn | csaddr:3 |  |
| 9:33C8 | 34 | 10E3 | 34 | LAYOUT | 1.000 | order+fn | dsaddr:2 |  |
| 9:33EA | 18 | 1105 | 18 | LAYOUT | 1.000 | order+fn | dsaddr:1 |  |
| 9:33FC | 254 | 1117 | 229 | IMPL | 0.833 | order+fn | branch:1 csaddr:1 csalias:2 dsaddr:4 field:19 impl:8 |  |
| 9:34FA | 9 | 11FC | 9 | EXACT | 1.000 | order+fn |  |  |
| 9:3503 | 16 | 1205 | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:3513 | 26 | 1213 | 24 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:352D | 16 | 122B | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:353D | 31 | 1239 | 29 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:355C | 35 | 1256 | 33 | MODEL | 0.923 | order+fn | csalias:1 dsaddr:1 |  |
| 9:357F | 30 | 1277 | 28 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:359D | 26 | 1293 | 24 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:35B7 | 29 | 12AB | 27 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:35D4 | 29 | 12C6 | 27 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:35F1 | 28 | 12E1 | 26 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:360D | 29 | 12FB | 27 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:362A | 16 | 1316 | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:363A | 16 | 1324 | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:364A | 20 | 1332 | 18 | MODEL | 0.889 | order+fn | csalias:1 dsaddr:1 |  |
| 9:365E | 29 | 1344 | 27 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:367B | 26 | 135F | 24 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:3695 | 16 | 1377 | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:36A5 | 24 | 1385 | 22 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:36BD | 34 | 139B | 32 | MODEL | 0.917 | order+fn | csalias:1 dsaddr:1 |  |
| 9:36DF | 31 | 13BB | 29 | MODEL | 0.909 | order+fn | csalias:1 dsaddr:1 |  |
| 9:36FE | 24 | 13D8 | 22 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:3716 | 26 | 13EE | 24 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:3730 | 26 | 1406 | 24 | MODEL | 0.900 | order+fn | csalias:1 dsaddr:1 |  |
| 9:374A | 16 | 141E | 14 | MODEL | 0.857 | order+fn | csalias:1 dsaddr:1 |  |
| 9:375A | 5 | 142C | 5 | LAYOUT | 1.000 | order+fn | csaddr:1 |  |

Grades: EXACT 3, FIELD/CONST 3, IMPL 11, LAYOUT 10, MODEL 27, ONLY-JAZZ 3, ONLY-PLAY2 1, RELOC 5

Unaligned runs classified `impl` (genuine differences), first 3 per routine:
- 9:2208 / 0032:
    - J: `enter 4, 0`  W: `push bp; mov bp, sp`
- 9:2235 / 004F:
    - J: `enter 4, 0`  W: `enter 8, 0`
    - J: `mov dx, ax`  W: `adc dx, word ptr [bp + 8]; mov word ptr [bp - 8], ax; mov word ptr [bp - 6], dx`
- 9:23AC / 024C:
    - J: ``  W: `les di, ptr [bp + 0xe]; push es; push di`
    - J: `mov word ptr [bp - 0x18c], ax; mov word ptr [bp - 0x18a], dx; mov ax, word ptr [bp - 0x18c]; mov dx, word ptr [bp - 0x18a]; and ax, 0xffff`  W: ``
- 9:248F / 0306:
    - J: `mov dx, word ptr es:[di + 0x3e]`  W: `add ax, word ptr es:[di + 0x1c]; add ax, word ptr es:[di + 0x20]; xor dx, dx`
    - J: ``  W: `mov di, 0x3c4; push ds; push di`
    - J: `mov word ptr [bp - 6], ax; mov word ptr [bp - 4], dx; mov ax, word ptr [bp - 6]; or ax, word ptr [bp - 4]`  W: `mov word ptr [0x3c4], ax; mov word ptr [0x3c6], dx; mov ax, word ptr [0x3c4]; or ax, word ptr [0x3c6]`
- 9:2625 / 0400:
    - J: `les di, ptr es:[di + 0x54]`  W: `add di, 0x3e`
    - J: ``  W: `push di`
    - J: `push word ptr [0x78d2]`  W: ``
- 9:2686 / 0436:
    - J: `les di, ptr [bp + 6]; push es`  W: `lea di, [bp + 6]; push ss; push di`
- 9:280E / 05DF:
    - J: `push 0x2c`  W: `push 0x26`
    - J: `add word ptr es:[di + 8], 1; adc word ptr es:[di + 0xa], 0`  W: `inc word ptr es:[di]`
    - J: `add word ptr es:[di + 0xc], 1; adc word ptr es:[di + 0xe], 0`  W: `inc word ptr es:[di + 2]`
- 9:3255 / 0FBF:
    - J: `add byte ptr [bx + si], al`  W: ``
- 9:3288 / 0FDD:
    - J: ``  W: `mov ecx, dword ptr [bp + 8]`
    - J: `mov ecx, dword ptr [bp + 8]`  W: ``
    - J: `mov byte ptr es:[di], al; add di, 1; jae 0x32b3; mov bx, es; add bx, word ptr [bp + 6]`  W: `stosb byte ptr es:[di], al; dec bx; jne 0x100c; mov bx, ds; add bx, 0x800`
- 9:32BD / 1016:
    - J: `mov ax, word ptr [bp + 0xa]; mov es, ax`  W: `les di, ptr [bp + 0xa]`
    - J: ``  W: `mov di, word ptr es:[di]`
    - J: `mov ax, word ptr [bp + 0xc]; mov word ptr [0x325b], ax; mov word ptr es:[0x48], ax; mov ax, word ptr [bp + 0xa]; mov word ptr es:[0x4c], ax`  W: `mov word ptr [0xfc5], es; mov eax, dword ptr [bp + 0xe]`
- 9:33FC / 1117:
    - J: `mov dword ptr es:[di + 0x48], 0`  W: `mov word ptr es:[di + 0x3a], 0`
    - J: `mov dword ptr es:[di + 0x20], 0xffffffff; mov dword ptr es:[di + 0x24], 0`  W: `mov word ptr es:[di + 0x20], 0xffff; mov word ptr es:[di + 0x22], 0`
    - J: `mov dword ptr es:[di + 0x3c], 0`  W: `mov word ptr es:[di + 0x31], 0`
