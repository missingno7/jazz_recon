unit U6_3CD7;
{ Global game state, the sine table, checked file helpers (open, read, write, seek) and the fatal error exit
  (provisional unit name). }

{$A+,B-,F-,G+,I-,Q-,R-,S-,V+,X+}
{$C MOVEABLE PRELOAD PERMANENT}

interface

type
  AnimDef = record
    SprX, SprY: ShortInt;
    Next: Byte;
    DX, DY: ShortInt;
    Unk5: ShortInt;
    Count: Byte;
    Frames: array[0..18] of Byte;
    OffX: array[0..18] of ShortInt;
    OffY: array[0..18] of ShortInt;
  end;
  AnimArr = array[0..128] of AnimDef;
  DrawRec = record
    PosX, PosY, SprNo: Integer;
    Tag1, Tag2: Byte;
  end;
  SpanRec = record
    B0, B1: Byte;
    W2, W4: Integer;
    W6, W8: Word;
  end;
  SinArr = array[0..1023] of Integer;
  EventRec = record
    E0: array[0..3] of Byte;
    Kind: Byte;
    Anim1, Anim2: Byte;
    E7: array[7..9] of Byte;
    Code: Byte;
    E11: array[11..31] of Byte;
  end;
  Buf32K = array[0..$7FFF] of Byte;
  FxRec = record
    X, Y: Integer;
    B4, B5: ShortInt;
    B6, B7, B8: Byte;
  end;
  ActRec = record
    B0, B1: Byte;
    B2, B3: Byte;
    B4, B5, B6, B7: Byte;
    B8, B9: ShortInt;
    BA, BB: Byte;
    BC, B0D, BE, BF, B10, B11: Byte;
    B12: Byte;
    U13: Byte;
    Idx, B15, B16, B17: Byte;
    B18: Byte;
    B19, B1A, B1B, B1C, B1D: Byte;
    B1E, B1F: Byte;
    B20, B21: Byte;
    W22, W24: Word;
    W26, W28: Integer;
  end;
  ShotRec = record
    SX, SY: Integer;
    Vx, Vy: ShortInt;
    Timer, State, Kind, Tag: Byte;
  end;
  ShotType = record
    B0, B1, B2, B3: Byte;
    S4, S5, S6, S7: ShortInt;
    S8, S9, SA, SB: ShortInt;
    BC, BD, BE, BF: Byte;
    B10, B11, B12, B13: Byte;
  end;
  TileMap = array[0..255] of array[0..63] of Word;
  ByteMap = array[0..255] of array[0..63] of Byte;

const
  SinTab: SinArr = (
    0, 201, 402, 603, 804, 1005, 1206, 1407, 1608, 1809, 2009, 2210,
    2410, 2611, 2811, 3012, 3212, 3412, 3612, 3811, 4011, 4210, 4410, 4609,
    4808, 5007, 5205, 5404, 5602, 5800, 5998, 6195, 6393, 6590, 6786, 6983,
    7179, 7375, 7571, 7767, 7962, 8157, 8351, 8545, 8739, 8933, 9126, 9319,
    9512, 9704, 9896, 10087, 10278, 10469, 10659, 10849, 11039, 11228, 11417, 11605,
    11793, 11980, 12167, 12353, 12539, 12725, 12910, 13094, 13279, 13462, 13645, 13828,
    14010, 14191, 14372, 14553, 14732, 14912, 15090, 15269, 15446, 15623, 15800, 15976,
    16151, 16325, 16499, 16673, 16846, 17018, 17189, 17360, 17530, 17700, 17869, 18037,
    18204, 18371, 18537, 18703, 18868, 19032, 19195, 19357, 19519, 19680, 19841, 20000,
    20159, 20317, 20475, 20631, 20787, 20942, 21096, 21250, 21403, 21554, 21705, 21856,
    22005, 22154, 22301, 22448, 22594, 22739, 22884, 23027, 23170, 23311, 23452, 23592,
    23731, 23870, 24007, 24143, 24279, 24413, 24547, 24680, 24811, 24942, 25072, 25201,
    25329, 25456, 25582, 25708, 25832, 25955, 26077, 26198, 26319, 26438, 26556, 26674,
    26790, 26905, 27019, 27133, 27245, 27356, 27466, 27575, 27683, 27790, 27896, 28001,
    28105, 28208, 28310, 28411, 28510, 28609, 28706, 28803, 28898, 28992, 29085, 29177,
    29268, 29358, 29447, 29534, 29621, 29706, 29791, 29874, 29956, 30037, 30117, 30195,
    30273, 30349, 30424, 30498, 30571, 30643, 30714, 30783, 30852, 30919, 30985, 31050,
    31113, 31176, 31237, 31297, 31356, 31414, 31470, 31526, 31580, 31633, 31685, 31736,
    31785, 31833, 31880, 31926, 31971, 32014, 32057, 32098, 32137, 32176, 32213, 32250,
    32285, 32318, 32351, 32382, 32412, 32441, 32469, 32495, 32521, 32545, 32567, 32589,
    32609, 32628, 32646, 32663, 32678, 32692, 32705, 32717, 32728, 32737, 32745, 32752,
    32757, 32761, 32765, 32766, 32767, 32766, 32765, 32761, 32757, 32752, 32745, 32737,
    32728, 32717, 32705, 32692, 32678, 32663, 32646, 32628, 32609, 32589, 32567, 32545,
    32521, 32495, 32469, 32441, 32412, 32382, 32351, 32318, 32285, 32250, 32213, 32176,
    32137, 32098, 32057, 32014, 31971, 31926, 31880, 31833, 31785, 31736, 31685, 31633,
    31580, 31526, 31470, 31414, 31356, 31297, 31237, 31176, 31113, 31050, 30985, 30919,
    30852, 30783, 30714, 30643, 30571, 30498, 30424, 30349, 30273, 30195, 30117, 30037,
    29956, 29874, 29791, 29706, 29621, 29534, 29447, 29358, 29268, 29177, 29085, 28992,
    28898, 28803, 28706, 28609, 28510, 28411, 28310, 28208, 28105, 28001, 27896, 27790,
    27683, 27575, 27466, 27356, 27245, 27133, 27019, 26905, 26790, 26674, 26556, 26438,
    26319, 26198, 26077, 25955, 25832, 25708, 25582, 25456, 25329, 25201, 25072, 24942,
    24811, 24680, 24547, 24413, 24279, 24143, 24007, 23870, 23731, 23592, 23452, 23311,
    23170, 23027, 22884, 22739, 22594, 22448, 22301, 22154, 22005, 21856, 21705, 21554,
    21403, 21250, 21096, 20942, 20787, 20631, 20475, 20317, 20159, 20000, 19841, 19680,
    19519, 19357, 19195, 19032, 18868, 18703, 18537, 18371, 18204, 18037, 17869, 17700,
    17530, 17360, 17189, 17018, 16846, 16673, 16499, 16325, 16151, 15976, 15800, 15623,
    15446, 15269, 15090, 14912, 14732, 14553, 14372, 14191, 14010, 13828, 13645, 13462,
    13279, 13094, 12910, 12725, 12539, 12353, 12167, 11980, 11793, 11605, 11417, 11228,
    11039, 10849, 10659, 10469, 10278, 10087, 9896, 9704, 9512, 9319, 9126, 8933,
    8739, 8545, 8351, 8157, 7962, 7767, 7571, 7375, 7179, 6983, 6786, 6590,
    6393, 6195, 5998, 5800, 5602, 5404, 5205, 5007, 4808, 4609, 4410, 4210,
    4011, 3811, 3612, 3412, 3212, 3012, 2811, 2611, 2410, 2210, 2009, 1809,
    1608, 1407, 1206, 1005, 804, 603, 402, 201, 0, -201, -402, -603,
    -804, -1005, -1206, -1407, -1608, -1809, -2009, -2210, -2410, -2611, -2811, -3012,
    -3212, -3412, -3612, -3811, -4011, -4210, -4410, -4609, -4808, -5007, -5205, -5404,
    -5602, -5800, -5998, -6195, -6393, -6590, -6786, -6983, -7179, -7375, -7571, -7767,
    -7962, -8157, -8351, -8545, -8739, -8933, -9126, -9319, -9512, -9704, -9896, -10087,
    -10278, -10469, -10659, -10849, -11039, -11228, -11417, -11605, -11793, -11980, -12167, -12353,
    -12539, -12725, -12910, -13094, -13279, -13462, -13645, -13828, -14010, -14191, -14372, -14553,
    -14732, -14912, -15090, -15269, -15446, -15623, -15800, -15976, -16151, -16325, -16499, -16673,
    -16846, -17018, -17189, -17360, -17530, -17700, -17869, -18037, -18204, -18371, -18537, -18703,
    -18868, -19032, -19195, -19357, -19519, -19680, -19841, -20000, -20159, -20317, -20475, -20631,
    -20787, -20942, -21096, -21250, -21403, -21554, -21705, -21856, -22005, -22154, -22301, -22448,
    -22594, -22739, -22884, -23027, -23170, -23311, -23452, -23592, -23731, -23870, -24007, -24143,
    -24279, -24413, -24547, -24680, -24811, -24942, -25072, -25201, -25329, -25456, -25582, -25708,
    -25832, -25955, -26077, -26198, -26319, -26438, -26556, -26674, -26790, -26905, -27019, -27133,
    -27245, -27356, -27466, -27575, -27683, -27790, -27896, -28001, -28105, -28208, -28310, -28411,
    -28510, -28609, -28706, -28803, -28898, -28992, -29085, -29177, -29268, -29358, -29447, -29534,
    -29621, -29706, -29791, -29874, -29956, -30037, -30117, -30195, -30273, -30349, -30424, -30498,
    -30571, -30643, -30714, -30783, -30852, -30919, -30985, -31050, -31113, -31176, -31237, -31297,
    -31356, -31414, -31470, -31526, -31580, -31633, -31685, -31736, -31785, -31833, -31880, -31926,
    -31971, -32014, -32057, -32098, -32137, -32176, -32213, -32250, -32285, -32318, -32351, -32382,
    -32412, -32441, -32469, -32495, -32521, -32545, -32567, -32589, -32609, -32628, -32646, -32663,
    -32678, -32692, -32705, -32717, -32728, -32737, -32745, -32752, -32757, -32761, -32765, -32766,
    -32767, -32766, -32765, -32761, -32757, -32752, -32745, -32737, -32728, -32717, -32705, -32692,
    -32678, -32663, -32646, -32628, -32609, -32589, -32567, -32545, -32521, -32495, -32469, -32441,
    -32412, -32382, -32351, -32318, -32285, -32250, -32213, -32176, -32137, -32098, -32057, -32014,
    -31971, -31926, -31880, -31833, -31785, -31736, -31685, -31633, -31580, -31526, -31470, -31414,
    -31356, -31297, -31237, -31176, -31113, -31050, -30985, -30919, -30852, -30783, -30714, -30643,
    -30571, -30498, -30424, -30349, -30273, -30195, -30117, -30037, -29956, -29874, -29791, -29706,
    -29621, -29534, -29447, -29358, -29268, -29177, -29085, -28992, -28898, -28803, -28706, -28609,
    -28510, -28411, -28310, -28208, -28105, -28001, -27896, -27790, -27683, -27575, -27466, -27356,
    -27245, -27133, -27019, -26905, -26790, -26674, -26556, -26438, -26319, -26198, -26077, -25955,
    -25832, -25708, -25582, -25456, -25329, -25201, -25072, -24942, -24811, -24680, -24547, -24413,
    -24279, -24143, -24007, -23870, -23731, -23592, -23452, -23311, -23170, -23027, -22884, -22739,
    -22594, -22448, -22301, -22154, -22005, -21856, -21705, -21554, -21403, -21250, -21096, -20942,
    -20787, -20631, -20475, -20317, -20159, -20000, -19841, -19680, -19519, -19357, -19195, -19032,
    -18868, -18703, -18537, -18371, -18204, -18037, -17869, -17700, -17530, -17360, -17189, -17018,
    -16846, -16673, -16499, -16325, -16151, -15976, -15800, -15623, -15446, -15269, -15090, -14912,
    -14732, -14553, -14372, -14191, -14010, -13828, -13645, -13462, -13279, -13094, -12910, -12725,
    -12539, -12353, -12167, -11980, -11793, -11605, -11417, -11228, -11039, -10849, -10659, -10469,
    -10278, -10087, -9896, -9704, -9512, -9319, -9126, -8933, -8739, -8545, -8351, -8157,
    -7962, -7767, -7571, -7375, -7179, -6983, -6786, -6590, -6393, -6195, -5998, -5800,
    -5602, -5404, -5205, -5007, -4808, -4609, -4410, -4210, -4011, -3811, -3612, -3412,
    -3212, -3012, -2811, -2611, -2410, -2210, -2009, -1809, -1608, -1407, -1206, -1005,
    -804, -603, -402, -201);
  SinPtr: ^SinArr = @SinTab;
  Mul84: array[0..199] of Word = (
    0, 84, 168, 252, 336, 420, 504, 588, 672, 756, 840, 924, 1008, 1092, 1176, 1260,
    1344, 1428, 1512, 1596, 1680, 1764, 1848, 1932, 2016, 2100, 2184, 2268, 2352, 2436, 2520, 2604,
    2688, 2772, 2856, 2940, 3024, 3108, 3192, 3276, 3360, 3444, 3528, 3612, 3696, 3780, 3864, 3948,
    4032, 4116, 4200, 4284, 4368, 4452, 4536, 4620, 4704, 4788, 4872, 4956, 5040, 5124, 5208, 5292,
    5376, 5460, 5544, 5628, 5712, 5796, 5880, 5964, 6048, 6132, 6216, 6300, 6384, 6468, 6552, 6636,
    6720, 6804, 6888, 6972, 7056, 7140, 7224, 7308, 7392, 7476, 7560, 7644, 7728, 7812, 7896, 7980,
    8064, 8148, 8232, 8316, 8400, 8484, 8568, 8652, 8736, 8820, 8904, 8988, 9072, 9156, 9240, 9324,
    9408, 9492, 9576, 9660, 9744, 9828, 9912, 9996, 10080, 10164, 10248, 10332, 10416, 10500, 10584, 10668,
    10752, 10836, 10920, 11004, 11088, 11172, 11256, 11340, 11424, 11508, 11592, 11676, 11760, 11844, 11928, 12012,
    12096, 12180, 12264, 12348, 12432, 12516, 12600, 12684, 12768, 12852, 12936, 13020, 13104, 13188, 13272, 13356,
    13440, 13524, 13608, 13692, 13776, 13860, 13944, 14028, 14112, 14196, 14280, 14364, 14448, 14532, 14616, 14700,
    14784, 14868, 14952, 15036, 15120, 15204, 15288, 15372, 15456, 15540, 15624, 15708, 15792, 15876, 15960, 16044,
    16128, 16212, 16296, 16380, 16464, 16548, 16632, 16716);
  C_1484: Word = $79;
  C_1486: Word = 0;
  FatalHalt: Boolean = False;
  C_148A: Word = 2;
const
  C_148C: Byte = 80;
const
  C_148E: Byte = 80;
const
  ScreenName: string[12] = 'SCREEN-0.LBM';
  Company: string[19] = 'Digital Dimensions'#26;
  Package: string[18] = 'gamepackage v 3.00';
  U_14C6: Word = 0;
  C_14C8: Integer = 12;
  C_14CA: Integer = 8;
  ErrorMsgs: array[0..12] of string[25] = (
    'Too much sprite mem alloc',
    'File not found:',
    'Error in script',
    'Error in font',
    'Error in sprite',
    'Wrong file format',
    'Out of memory heap',
    'Too much video mem alloc',
    'read error',
    'writing error',
    'gamelogic',
    'PSM load error',
    '');

var
  W_78D4: Word;
  I_78D6: Integer;
  P_78D8: ^TileMap;
  P_78DC: ^AnimArr;
  P_78E0: ^ByteMap;
  W_78E4: Word;
  B_78E6: array[0..2047] of Byte;
  A_80E6: array[0..255] of array[0..7] of Byte;
  B_88E6: array[0..255] of Byte;
  A_89E6: array[0..255] of Longint;
  S_8DE6: string[9];
  P_8DF0: Pointer;
  U_8DF4: array[$8DF4..$8DF7] of Byte;
  P_8DF8: Pointer;
  W_8DFC: Word;
  W_8DFE: Word;
  B_8E00: array[0..15] of Byte;
  A_8E10: array[0..15] of Longint;
  W_8E50: Word;
  W_8E52: Word;
  P_8E54: array[0..292] of Pointer;
  P_92E8: array[0..292] of Pointer;
  P_977C: array[0..292] of Pointer;
  P_9C10: array[0..63] of Pointer;
  U_9D10: array[$9D10..$9E0F] of Byte;
  B_9E10: array[0..63] of Byte;
  U_9E50: array[$9E50..$9E53] of Byte;
  W_9E54: array[0..292] of Word;
  B_A09E: array[0..292] of Byte;
  U_A1C3: Byte;
  B_A1C4: array[0..292] of Byte;
  U_A2E9: Byte;
  B_A2EA: array[0..292] of Byte;
  U_A40F: Byte;
  B_A410: array[0..292] of Byte;
  U_A535: Byte;
  Paths: array[0..15, 0..255] of Word;
  W_C536: Word;
  B_C538: Byte;
  U_C539: Byte;
  B_C53A: Byte;
  B_C53B: Byte;
  B_C53C: Boolean;
  B_C53D: Byte;
  W_C53E: Word;
  W_C540: Word;
  B_C542: Byte;
  U_C543: Byte;
  W_C544: Word;
  W_C546: Word;
  I_C548: Integer;
  W_C54A: Word;
  A_C54C: array[0..126] of array[0..31] of Byte;
  B_D52C: array[0..47] of Byte;
  A_D55C: array[0..47] of ActRec;
  B_DD3C: array[0..47] of Byte;
  SfxRate: array[1..32] of Word;
  A_DDAC: array[0..15] of ShotRec;
  A_DE4C: array[0..31] of ShotType;
  A_E0CC: array[0..7] of FxRec;
  A_E114: array[0..15] of Integer;
  A_E134: array[0..15] of Integer;
  B_E154: array[0..15] of Byte;
  B_E164: array[0..15] of Byte;
  W_E174: Word;
  W_E176: Word;
  W_E178: Word;
  W_E17A: Word;
  W_E17C: Integer;
  I_E17E: Integer;
  W_E180: Integer;
  W_E182: Integer;
  I_E184: Integer;
  I_E186: Integer;
  I_E188: Integer;
  W_E18A: Word;
  L_E18C: Longint;
  I_E190: Integer;
  I_E192: Integer;
  W_E194: Word;
  B_E196: Byte;
  U_E197: Byte;
  B_E198: Byte;
  U_E199: Byte;
  W_E19A: Word;
  I_E19C: Integer;
  I_E19E: Integer;
  I_E1A0: Integer;
  I_E1A2: Integer;
  I_E1A4: Integer;
  I_E1A6: Integer;
  I_E1A8: Integer;
  U_E1AA: array[$E1AA..$E1AB] of Byte;
  I_E1AC: Integer;
  L_E1AE: Longint;
  L_E1B2: Longint;
  L_E1B6: Longint;
  I_E1BA: Integer;
  I_E1BC: Integer;
  I_E1BE: Integer;
  I_E1C0: Integer;
  B_E1C2: Byte;
  U_E1C3: Byte;
  I_E1C4: Integer;
  I_E1C6: Integer;
  I_E1C8: Integer;
  I_E1CA: Integer;
  I_E1CC: Integer;
  I_E1CE: Integer;
  I_E1D0: Integer;
  I_E1D2: Integer;
  I_E1D4: Integer;
  W_E1D6: Word;
  I_E1D8: Integer;
  W_E1DA: Word;
  I_E1DC: Integer;
  B_E1DE: Boolean;
  U_E1DF: Byte;
  I_E1E0: Integer;
  I_E1E2: Integer;
  I_E1E4: Integer;
  I_E1E6: Integer;
  I_E1E8: Integer;
  B_E1EA: Byte;
  U_E1EB: Byte;
  W_E1EC: Word;
  W_E1EE: Word;
  B_E1F0: Byte;
  B_E1F1: Byte;
  B_E1F2: Byte;
  B_E1F3: Byte;
  I_E1F4: Integer;
  W_E1F6: Word;
  I_E1F8: Integer;
  I_E1FA: Integer;
  I_E1FC: Integer;
  B_E1FE: Byte;
  B_E1FF: Byte;
  B_E200: Byte;
  U_E201: Byte;
  B_E202: Byte;
  U_E203: Byte;
  W_E204: Word;
  W_E206: Word;
  I_E208: Integer;
  W_E20A: Word;
  W_E20C: Word;
  B_E20E: Byte;
  U_E20F: Byte;
  B_E210: Byte;
  U_E211: Byte;
  I_E212: Integer;
  B_E214: Byte;
  U_E215: Byte;
  B_E216: Byte;
  U_E217: Byte;
  B_E218: Boolean;
  B_E219: Byte;
  B_E21A: Byte;
  B_E21B: Byte;
  W_E21C: Word;
  L_E21E: Longint;
  I_E222: Integer;
  I_E224: Integer;
  W_E226: Word;
  I_E228: Integer;
  W_E22A: Word;
  W_E22C: Word;
  W_E22E: Word;
  B_E230: Boolean;
  B_E231: Boolean;
  B_E232: Boolean;
  U_E233: Byte;
  A_E234: array[0..7] of Word;
  B_E244: Byte;
  B_E245: Byte;
  B_E246: Boolean;
  U_E247: Byte;
  B_E248: Byte;
  U_E249: Byte;
  W_E24A: Word;
  W_E24C: Word;
  W_E24E: Word;
  W_E250: Word;
  B_E252: Byte;
  B_E253: Byte;
  B_E254: array[0..43] of Word;
  B_E2AC: array[0..3, 0..43] of Word;
  W_E40C: Word;
  B_E40E: Byte;
  U_E40F: Byte;
  B_E410: Byte;
  B_E411: Byte;
  B_E412: Byte;
  U_E413: Byte;
  B_E414: Byte;
  U_E415: Byte;
  I_E416: Integer;
  W_E418: Word;
  B_E41A: Byte;
  U_E41B: Byte;
  W_E41C: Word;
  B_E41E: Byte;
  U_E41F: Byte;
  U_E420: array[$E420..$E421] of Byte;
  B_E422: Byte;
  U_E423: Byte;
  W_E424: Word;
  B_E426: Byte;
  U_E427: Byte;
  B_E428: Byte;
  B_E429: Byte;
  B_E42A: Byte;
  U_E42B: Byte;
  B_E42C: Byte;
  U_E42D: Byte;
  B_E42E: Byte;
  U_E42F: Byte;
  B_E430: Byte;
  B_E431: Byte;
  W_E432: Word;
  I_E434: Integer;
  I_E436: Integer;
  W_E438: Word;
  W_E43A: Word;
  B_E43C: Byte;
  B_E43D: Byte;
  B_E43E: Byte;
  B_E43F: Byte;
  B_E440: Byte;
  B_E441: Byte;
  B_E442: Byte;
  B_E443: Byte;
  B_E444: Byte;
  B_E445: Byte;
  B_E446: Byte;
  B_E447: Byte;
  B_E448: Byte;
  U_E449: Byte;
  W_E44A: Word;
  B_E44C: Byte;
  U_E44D: Byte;
  B_E44E: Byte;
  U_E44F: Byte;
  B_E450: Byte;
  U_E451: Byte;
  I_E452: Integer;
  B_E454: Byte;
  U_E455: Byte;
  I_E456: Integer;
  U_E458: array[$E458..$E459] of Byte;
  W_E45A: Word;
  L_E45C: Longint;
  W_E460: Word;
  I_E462: Integer;
  I_E464: Integer;
  I_E466: Integer;
  I_E468: Integer;
  I_E46A: Integer;
  I_E46C: Integer;
  I_E46E: Integer;
  B_E470: Byte;
  B_E471: Byte;
  B_E472: Byte;
  B_E473: Byte;
  B_E474: Byte;
  U_E475: Byte;
  B_E476: Byte;
  U_E477: Byte;
  B_E478: Byte;
  U_E479: Byte;
  Rgb_E47A: array[0..2] of Byte;
  U_E47D: Byte;
  B_E47E: array[0..$1F] of Byte;
  P_E49E: procedure;
  P_E4A2: procedure;
  P_E4A6: procedure;
  P_E4AA: procedure;
  I_E4AE: Integer;
  I_E4B0: Integer;
  SfxName: array[1..32] of string[8];
  S_E5D2: string[12];
  U_E5DF: Byte;
  S_E5E0: string[12];
  U_E5ED: Byte;
  W_E5EE: Word;
  B_E5F0: Byte;
  U_E5F1: Byte;
  U_E5F2: array[$E5F2..$E5FB] of Byte;
  S_E5FC: string[12];
  U_E609: Byte;
  W_E60A: array[0..15] of Word;
  U_E62A: array[$E62A..$E633] of Byte;
  S_E634: string[17];
  S_E646: string[5];
  S_E64C: string[21];
  B_E662: Byte;
  U_E663: Byte;
  U_E664: array[$E664..$E665] of Byte;
  B_E666: Byte;
  B_E667: Byte;
  B_E668: Boolean;
  B_E669: Byte;
  A_E66A: array[0..127] of DrawRec;
  I_EA6A: Integer;
  I_EA6C: Integer;
  A_EA6E: array[0..255] of SpanRec;

function SinMul(R, Angle: Integer): Integer;
function CosMul(R, Angle: Integer): Integer;
procedure Fatal(Code: Word; Msg: string);
procedure WriteBlock(var F: File; var Buf; Count: Word);
procedure ReadBlock(var F: File; var Buf; Count: Word);
procedure SeekPos(var F: File; Pos: Longint);
procedure OpenFile(Name: string; var F: File);
function FileExist(const Name: string): Boolean;

implementation

uses Dos, U7B;

function SinMul(R, Angle: Integer): Integer; assembler;
asm
  mov ax, R
  add ax, ax
  les di, SinPtr
  mov bx, Angle
  and bx, 3FFh
  add bx, bx
  mov bx, es:[bx+di]
  imul bx
  mov ax, dx
end;

function CosMul(R, Angle: Integer): Integer; assembler;
asm
  mov ax, R
  add ax, ax
  les di, SinPtr
  mov bx, Angle
  add bx, 0FFh
  and bx, 3FFh
  add bx, bx
  mov bx, es:[bx+di]
  imul bx
  mov ax, dx
end;

procedure Fatal(Code: Word; Msg: string);
begin
  SetTextMode;
  Writeln('Fatal error. Game halted.');
  if Code <= 12 then
    Writeln(ErrorMsgs[Code] + ' ' + Msg)
  else
    Writeln(Msg);
  Writeln('Please run HELPME.EXE for more information.');
  if ExitCode = 0 then
  begin
    FatalHalt := True;
    Halt(1);
  end;
end;

procedure WriteBlock(var F: File; var Buf; Count: Word);
var
  Written: Word;
begin
  BlockWrite(F, Buf, Count, Written);
  if (Count <> Written) or (IOResult <> 0) then Fatal(9, '');
end;

procedure ReadBlock(var F: File; var Buf; Count: Word);
var
  Got: Word;
begin
  BlockRead(F, Buf, Count, Got);
  if (Count <> Got) or (IOResult <> 0) then Fatal(8, Copy(FileRec(F).Name, 1, 12));
end;

procedure SeekPos(var F: File; Pos: Longint);
begin
  Seek(F, Pos);
  if IOResult <> 0 then Fatal(8, Copy(FileRec(F).Name, 1, 12));
end;

procedure OpenFile(Name: string; var F: File);
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  if (IOResult <> 0) or (FileSize(F) = 0) then Fatal(1, Name);
end;

function FileExist(const Name: string): Boolean;
var
  F: File;
begin
  Assign(F, Name);
  FileMode := 0;
  Reset(F, 1);
  Close(F);
  FileExist := (IOResult = 0) and (Name <> '');
end;

begin
  New(P_78D8);
  P_8DF0 := @P_78D8^;
  New(P_78DC);
  W_8DFC := Ofs(A_80E6);
  L_E1B6 := $A000;
  FillChar(B_E2AC, SizeOf(B_E2AC), 0);
  B_C542 := 0;
end.
