"""Generate kb/import/comm_types.csv (COMM tier). Run: python -I gen_types.py <project_root>"""
import csv
import os
import sys
import collections

ROOT = sys.argv[1]

LL = 'S15:src/jj1/level/jj1levelload.cpp:'
LH = 'S15:src/jj1/level/jj1level.h:'
FC = 'S15:src/io/file.cpp:'
JC = 'S16:jazzed_editor/raw/constants.py:'
JM = 'S16:jazzed_editor/raw/models.py:'
JP = 'S16:jazzed_editor/raw/parser.py:'
FE = 'S17:Format-events.txt:'
FL = 'S17:Format-levels.txt:'
MW = 'S18:Jazz_Jackrabbit_Map_Format.txt:'

rows = []


def H(typ, size, ptype, ev, note):
    rows.append(dict(type=typ, member='', offset='', size=str(size), ptype=ptype, name=typ, tier='COMM',
                     evidence=' ; '.join(ev), link='', note=note))


def F(typ, member, offset, size, ptype, ev, note='', name=None, link=''):
    rows.append(dict(type=typ, member=member, offset='' if offset is None else str(offset), size='' if size is None else str(size),
                     ptype=ptype, name=name or member, tier='COMM', evidence=' ; '.join(ev), link=link, note=note))


# ======================================================================= RLE block
H('RleBlock_file', '', 'format', ['S18:Jazz_Jackrabbit_RLE_compression.txt:13', FC + '419', 'S16:jazzed_editor/raw/codecs.py:30'],
  'Jazz RLE block: word compressed length (excluding itself) then code stream; codes in comm_terms domain rle-code; uncompressed size is implied by the container')
F('RleBlock_file', 'size', 0, 2, 'word', [FC + '424', 'S18:Jazz_Jackrabbit_RLE_compression.txt:13'], 'length of compressed data that follows; S15 seeks to start+size after decoding')
F('RleBlock_file', 'data', 2, None, 'array[0..size-1] of byte', ['S18:Jazz_Jackrabbit_RLE_compression.txt:22'], 'code stream; ends with code 0 + one literal byte')

# ======================================================================= Level file
H('LevelFile_file', '', 'format', [MW + '9', LL + '546', JP + '52', FL + '19'],
  'LEVELx.yyy block sequence (S18 numbering 0-16; S17 overview has 15 blocks); offsets are sequential, RLE blocks have variable length; size column = decoded size')
LB = [
    ('block0', 39, 'LevelHeader_file', [MW + '11', LL + '546'], 'block 0, uncompressed'),
    ('grid', 32768, 'array[0..255] of array[0..63] of LevelGridCell_file', [MW + '15', LL + '626', JP + '80'], 'block 1, RLE; column-major: cell (x,y) at (y + x*64)*2'),
    ('transparency', 256, 'array[0..255] of byte', [MW + '19', LL + '647', FL + '59', JP + '84'], 'block 2, RLE; one byte per tile (S18); S15 skips it; S17 16 x 16 bytes unknown; CONFLICT: S16 decodes it as LW*LH=16384 bytes'),
    ('masks', 2048, 'array[0..255] of TileMask_file', [MW + '25', LL + '652', LH + '57'], 'block 3, RLE; MASKS = (TNUM*TSETS+16)<<3; S15 @todo: the 16 extra masks'),
    ('paths', 8192, 'array[0..15] of LevelPath_file', [MW + '31', LL + '685', FL + '81'], 'block 4, RLE; special behaviour / event paths'),
    ('events', 4064, 'array[0..126] of LevelEvent_file', [MW + '45', LL + '707'], 'block 5, RLE; 127 event types; grid event 0 means none'),
    ('event_names', 2032, 'array[0..126] of string[15]', [MW + '121', LL + '765', FL + '147'], 'block 6, RLE; length byte + 15 chars; not read by game (S18)'),
    ('animations', 8192, 'array[0..127] of LevelAnim_file', [MW + '125', LL + '784'], 'block 7, RLE'),
    ('animation_names', 2048, 'array[0..127] of string[15]', [MW + '153', LL + '813', FL + '180'], 'block 8, RLE; editor names'),
    ('block9', 598, 'LevelProps1_file', [MW + '157', LL + '555'], 'block 9, uncompressed'),
    ('player_anims', 76, 'array[0..37] of word', [MW + '199', LL + '913', JP + '155'], 'block 10, RLE; JJ1PANIMS*2; S15 uses only the low byte of each word (index = PA_* in comm_terms player-anim); CONFLICT: S18 says usually 352 bytes, S17 block 10 ~256 bytes'),
    ('miscAnims', 4, 'array[0..3] of byte', [MW + '213', LL + '940'], 'block 11, uncompressed; MA_* (comm_terms misc-anim)'),
    ('bullets', 640, 'array[0..31] of LevelBullet_file', [MW + '221', LL + '946'], 'block 12, RLE'),
    ('attack_names', 672, 'array[0..31] of string[20]', [MW + '263', LL + '958', FL + '310'], 'block 13, RLE; attack names, length byte + 20 chars (S15, S16, S17); S18 text says 32-byte entries - CONFLICT'),
    ('block14', 25, 'LevelProps2_file', [MW + '267', LL + '560'], 'block 14, uncompressed'),
    ('block15', 32, 'array[0..15] of word', [MW + '337', LL + '561'], 'block 15, RLE; used by Epic editor to load level blocks (S18); S15 skips it'),
    ('block16', 17, 'LevelTrailer_file', [MW + '341', LL + '562'], 'block 16, uncompressed; checksums, 100% counts, tileset extension'),
]
for i, (m, size, pt, ev, note) in enumerate(LB):
    F('LevelFile_file', 'block%d' % i, None, size, pt, ev, note, name=m, link=pt.split()[-1] if pt.endswith('_file') else '')

H('LevelHeader_file', 39, 'record', [LL + '534', MW + '13', FL + '43', JP + '48'], 'level file header (block 0)')
F('LevelHeader_file', 'identifier1', 0, 2, 'char[2]', [LL + '534', JP + '48'], "'DD'; S18: always 44 44 1A")
F('LevelHeader_file', 'identifier2', 2, 1, 'byte', [LL + '535'], '$1A')
F('LevelHeader_file', 'unk3', 3, 36, 'array[0..35] of byte', [MW + '13', FL + '43'], "not read by S15; S18: level title used by Epic's editor, usually 'Digital Dimensions Gamepackage'; S17: 'DD ital Dimensions gamepackage v 3.00'", name='title')

H('LevelGridCell_file', 2, 'record', [LL + '633', LH + '147', MW + '17', JP + '180'], 'one map cell of block 1')
F('LevelGridCell_file', 'tile', 0, 1, 'byte', [LL + '633', LH + '149'], 'tile index (0-239 in practice, S18)')
F('LevelGridCell_file', 'event', 1, 1, 'byte', [LL + '634', LL + '635', LH + '150', MW + '17'], 'bits 0-6 = event index (S15 event = b & 127); bit 7 = bg (S15: 0 effect background, 1 black background; S18: event values > 127 are background enabled, transparent parts drawn black)')

H('TileMask_file', 8, 'record', [LL + '655', MW + '29', FL + '76', JM + '273'], 'collision mask of one tile, 8 x 8 cells of 4 x 4 pixels')
F('TileMask_file', 'mask', 0, 8, 'array[0..7] of byte', [LL + '658', MW + '29'], 'byte y = cell row y; bit x = cell column x (bit 0 = left, S15 (b >> x) & 1); 1 = solid')

H('LevelPath_file', 512, 'record', [LL + '685', LH + '182', MW + '37', FE + '30', FL + '87', JP + '217'],
  'special behaviour path (S15 JJ1EventPath); one per 512 bytes of block 4; movement 6 selects path multiA (S16) - S17 says multi-purpose x 512; S18 says a behaviour may span several 512-byte slots')
F('LevelPath_file', 'length', 0, 2, 'word', [LL + '689', LH + '186', MW + '39', FL + '88'], 'number of nodes; S15 stores it in an unsigned char and forces >= 1; S16 clamps to 240')
F('LevelPath_file', 'nodes', 2, 510, 'array[0..254] of LevelPathNode_file', [LL + '694'], 'one node per step; S17 each step 1/32 s, S18 about 1/128 s - CONFLICT', link='LevelPathNode_file')
H('LevelPathNode_file', 2, 'record', [LL + '696', LL + '697', JP + '230'], 'one path node (signed offsets relative to the event spawn point)')
F('LevelPathNode_file', 'y', 0, 1, 'shortint', [LL + '697', LH + '185', FE + '30'], 'S15 y offset in pixels (no scaling); S17: v first, units of 8 pixels; CONFLICT: S18 lists x before y and units of 4 pixels')
F('LevelPathNode_file', 'x', 1, 1, 'shortint', [LL + '696', LH + '184'], 'S15 x offset = value << 2 (4-pixel units); S16 same; S17 says units of 8 pixels - CONFLICT')

# ======================================================================= Event record
EV = 'S15:src/jj1/level/jj1levelload.cpp:'
H('LevelEvent_file', 32, 'record', [LL + '707', LH + '158', MW + '53', FL + '104', JC + '24'],
  "level event type record (block 5); S15 runtime mirror JJ1EventType; S17 Format-levels/Format-events number bytes from 1 (S17 byte n = offset n-1)")
EVF = [
    # off, member, ptype, ojline, hline, note, extra ev
    (0, 'difficulty', 'byte', 712, 161, 'minimum difficulty 0-3 (comm_terms difficulty); S18 Difficulty; S17 byte 1', [MW + '58', FE + '250', FL + '105']),
    (1, 'unk1', 'byte', None, None, 'Blank (S17, S18); S16 unused_01', [MW + '60', FL + '106']),
    (2, 'reflection', 'shortint', 713, 162, 'S15 whether to show a reflection; S18 Reflect, 0 or 63, must be 63 in Technoir; S17 byte 3 REFLECT', [MW + '62', FE + '258']),
    (3, 'unk3', 'byte', None, None, 'Blank (S17, S18); S16 unused_03', [MW + '64']),
    (4, 'movement', 'shortint', 714, 163, 'behaviour (comm_terms movement); S18 Behavior; S17 byte 5 Behaviour', [MW + '66', FL + '109']),
    (5, 'left_anim', 'byte', 715, 160, 'S15 anims[E_LEFTANIM]; animation used when left of Jazz / facing left; S16 masks with 0x7F', [MW + '68', FE + '266', JC + '25']),
    (6, 'right_anim', 'byte', 716, 160, 'S15 anims[E_RIGHTANIM]', [MW + '70', JC + '25']),
    (7, 'unk7', 'byte', None, None, 'Blank (S17, S18); S16 unused_07', [MW + '72']),
    (8, 'magnitude', 'shortint', 717, 164, 'usage depends on event type (S15); signed: >127 negative (up/left); usually 255 when no effect (S18); S17 byte 9', [MW + '74', FE + '276']),
    (9, 'strength', 'shortint', 718, 165, 'hits to destroy; 0 = cannot be shot/killed; S15 turbo adds 1 for modifier 0; S18 Health (says +1 in harder difficulties); S17 byte 10', [MW + '76', FE + '288']),
    (10, 'modifier', 'shortint', 719, 166, 'comm_terms modifier; S18 Type; S17 byte 11 Event type', [MW + '78', FL + '115']),
    (11, 'points', 'byte', 720, 167, 'score = value x 10', [MW + '80', FE + '296']),
    (12, 'bullet', 'byte', 721, 168, 'bullet (attack) index 0-31 (comm_terms bullet-index); S18 Attack; S17 byte 13 ATTACK', [MW + '82', FE + '304']),
    (13, 'bulletPeriod', 'byte', 722, 169, 'time between shots; S18 Attack fr (32ths of a second); S17 byte 14', [MW + '84', FE + '314']),
    (14, 'unk14', 'byte', None, None, 'Blank (S17, S18); S16 unused_14', [MW + '86']),
    (15, 'speed', 'byte', 723, 170, 'movement speed; value +1 (S15 speed = b + 1; S16 speed_minus_1); S17 byte 16', [MW + '88', FE + '322', JC + '26']),
    (16, 'unk16', 'byte', None, None, 'Blank (S17, S18); S16 unused_16', [MW + '90']),
    (17, 'animSpeed', 'byte', 724, 171, 'animation speed; value +1 (S15; S16 anim_speed_minus_1); S17 byte 18', [MW + '92', FE + '330', JC + '27']),
    (18, 'unk18', 'array[0..1] of byte', None, None, 'Blank (S17, S18); S16 unused_18/unused_19', [MW + '94']),
    (20, 'unk20', 'byte', None, None, 'event number, usually equal to the event index (S17 byte 21, S18 Number); S17: HOCUS cheat uses it; S15/S16 ignore it (S16 unused_20)', [MW + '96', FE + '338', FL + '125']),
    (21, 'sound', 'byte', 725, 172, 'level sound slot 1-32, 0 = none (S15 SE::Type, S16 sound_slot uses id-1); played when destroyed/touched', [MW + '98', FE + '346', JM + '248']),
    (22, 'multiA', 'shortint', 732, 173, 'multi-purpose (warp x, replacement tile, path index, durations); S17 byte 23 MULTI_PURPOSE; S18 Multi 1', [MW + '100', FE + '354']),
    (23, 'multiB', 'shortint', 733, 174, 'second multi-purpose (warp y, bridge sink, vertical flag); S17 byte 24 Y-AXIS; S18 Multi 2', [MW + '102', FE + '362']),
    (24, 'pieceSize', 'shortint', 734, 175, 'S15: size of pieces in bridges, swinging ball chains; CONFLICT: S17 byte 25 BRIDGE LENGTH = number of pieces / bridge length in tiles / 2, S18 Bridge len', [MW + '104', FE + '372']),
    (25, 'pieces', 'shortint', 735, 176, 'S15: number of pieces; CONFLICT: S17 byte 26 MEDIVO BALL LENGTH = separation between pieces in 1/8 tile, S18 Medivo len = chain length', [MW + '106', FE + '380']),
    (26, 'angle', 'shortint', 736, 177, 'initial angle of swinging balls (x/256 of a circle); S17 byte 27 from 3 o\'clock vs S18 from 12 o\'clock - CONFLICT', [MW + '108', FE + '388']),
    (27, 'unk27', 'byte', None, None, 'S17 byte 28 UNUSED: TNT has 9 here and in the previous five bytes; S18 Blank; S16 unused_27', [MW + '110', FE + '398']),
    (28, 'left_finish_anim', 'byte', 737, 160, 'S15 anims[E_LFINISHANIM]; death/killed animation; S17: add 128 for splatter effect', [MW + '112', FE + '406', FL + '133']),
    (29, 'right_finish_anim', 'byte', 738, 160, 'S15 anims[E_RFINISHANIM]; usually equal to previous', [MW + '114']),
    (30, 'left_shoot_anim', 'byte', 739, 160, 'S15 anims[E_LSHOOTANIM]; attack animation', [MW + '116', FE + '414']),
    (31, 'right_shoot_anim', 'byte', 740, 160, 'S15 anims[E_RSHOOTANIM]', [MW + '118']),
]
for off, m, pt, ojl, hl, note, extra in EVF:
    ev = ([LL + str(ojl)] if ojl else []) + ([LH + str(hl)] if hl else []) + extra
    size = 2 if m == 'unk18' else 1
    F('LevelEvent_file', m, off, size, pt, ev, note)

# ======================================================================= Anim record
H('LevelAnim_file', 64, 'record', [LL + '789', 'S15:src/io/gfx/anim.h:58', MW + '133', FL + '160', JP + '194'],
  'animation record (block 7; also bonusmap block 1); S15 Anim::setData(length=b6, sX=b0, sY=b1, aX=b3, aY=b4, a=b2, y=b5)')
AN = [(0, 'shootX', 1, 'shortint', 'bullet generation x (S15); S18 Spawn x,y (2 bytes at 0)', [MW + '136', 'S15:src/io/gfx/anim.h:41']),
      (1, 'shootY', 1, 'shortint', 'bullet generation y', ['S15:src/io/gfx/anim.h:42']),
      (2, 'accessory', 1, 'byte', 'index of accessory animation, mostly guardians (S15); S18 Acc anim', [MW + '138', 'S15:src/io/gfx/anim.h:48']),
      (3, 'accessoryX', 1, 'shortint', 'accessory position x; S18 Acc spawn (2 bytes at 3)', [MW + '140', 'S15:src/io/gfx/anim.h:43']),
      (4, 'accessoryY', 1, 'shortint', 'accessory position y', ['S15:src/io/gfx/anim.h:44']),
      (5, 'yOffset', 1, 'shortint', 'vertical offset; S18 Start y; S17 byte 6 start v position; S18 bonusmap page calls it Blank', [MW + '142', FL + '163', 'S15:src/io/gfx/anim.h:45']),
      (6, 'frames', 1, 'byte', 'number of frames 0-19; S17 animation steps', [MW + '144', FL + '164', 'S15:src/io/gfx/anim.h:46']),
      (7, 'sprites', 19, 'array[0..18] of byte', 'sprite index per frame; S15 clamps > sprites to the blank sprite; S18: 255 = blank', [LL + '797', MW + '146', FL + '165']),
      (26, 'xOffsets', 19, 'array[0..18] of shortint', 'per-frame horizontal offset in pixels; S17 bytes 27-45 obscure, contains the h position', [LL + '803', MW + '148', FL + '166', 'S15:src/io/gfx/anim.h:39']),
      (45, 'yOffsets', 19, 'array[0..18] of shortint', 'per-frame vertical offset in pixels', [LL + '803', MW + '150', FL + '167', 'S15:src/io/gfx/anim.h:40'])]
for off, m, size, pt, note, ev in AN:
    F('LevelAnim_file', m, off, size, pt, [LL + '789'] + ev if off < 7 else ev, note)

# ======================================================================= Bullet record
BH = 'S15:src/jj1/level/jj1bullet.h:'
H('LevelBullet_file', 20, 'record', [LL + '946', BH + '35', MW + '233', FL + '287', JM + '148'],
  "bullet/attack record (block 12); S15 bulletSet[32][20] of signed char indexed with B_* constants; 4-element arrays are indexed by direction 0 L, 1 R, 2 L lower, 3 R lower (second shot)")
BL = [('B_SPRITE', 0, 4, 'array[0..3] of byte', 'sprite', 'sprite per direction; S15: if gravity = 4 the bullet spawns event number sprite instead (jj1level.cpp:623); S18 Sprite 1 / Sprite 2', [BH + '36', MW + '238', FL + '289', JM + '150']),
      ('B_XSPEED', 4, 4, 'array[0..3] of shortint', 'xSpeed', 'S15 dx = value << 18 (fixed point); S18 Speed x 1/2 (blaster = 1); second shot created only if x speed for direction|2 is non-zero', [BH + '37', MW + '242', FL + '291', JM + '154']),
      ('B_YSPEED', 8, 4, 'array[0..3] of shortint', 'ySpeed', 'S15 dy = value << 16', [BH + '38', MW + '246', FL + '293', JM + '158']),
      ('B_GRAVITY', 12, 4, 'array[0..3] of shortint', 'gravity', 'S18: only useful for types 2-4; value 4+ makes the attack a spawned event (S15 tests == 4); S17: gravity, separate for l/r', [BH + '39', MW + '250', FL + '294', JM + '162']),
      ('B_FINISHANIM', 16, 1, 'byte', 'finishAnim', 'animation shown when destroyed (usually 9 explosion, S17)', [BH + '40', MW + '254', FL + '296', JM + '166']),
      ('B_FINISHSOUND', 17, 1, 'byte', 'finishSound', 'sound when hitting scenery (level sound slot)', [BH + '41', MW + '256', FL + '297', JM + '170']),
      ('B_BEHAVIOUR', 18, 1, 'byte', 'behaviour', 'comm_terms bullet-behaviour; S15 also defines B_BEHAVIOR', [BH + '42', MW + '258', FL + '298', JM + '174']),
      ('B_STARTSOUND', 19, 1, 'byte', 'startSound', 'shooting sound (level sound slot)', [BH + '44', MW + '260', FL + '299', JM + '178'])]
for m, off, size, pt, name, note, ev in BL:
    F('LevelBullet_file', m, off, size, pt, ev, note, name=name)

# ======================================================================= Level properties 1 (block 9)
H('LevelProps1_file', 598, 'record', [LL + '555', MW + '159', FL + '189', JP + '121'],
  "uncompressed block 9 ('tail' start); S15 reads it field by field; S17 offsets are about +3 to +4 larger than S15/S16 (S17 likely counted from another origin); several S18 offsets disagree, noted per field")
P1 = [
    ('unk0', 0, 144, 'array[0..15] of string[8]', 'Names', '16 level block names used when compiling levels (S18 Names; S15 DEBUG_LOAD prints them as level block names)', [LL + '827', MW + '164']),
    ('unk144', 144, 9, 'array[0..8] of byte', 'Misc', "S15 'compression info' (skipped); S18 Misc: once used to load compressed level blocks", [LL + '836', MW + '166']),
    ('soundRates', 153, 64, 'array[0..31] of word', 'soundRates', 'per-slot playback rate/pitch (S15 resampleSound rate); S18 Snd pitch; S17 157-219 sound pitch; S16 sound_rates', [LL + '846', MW + '168', FL + '196']),
    ('sound_names', 217, 288, 'array[0..31] of string[8]', 'sound_names', 'level sound list; names must match SOUNDS file entries; slot i = event sound i+1 (S16 sound_slot); S18 Snd name; S17 220-507', [LL + '851', MW + '170', FL + '202', JP + '124']),
    ('musicFile', 505, 13, 'string[12]', 'musicFile', 'background music file (.PSM); S18 Music name; S17 508-555 music and movie 2 x 24 bytes - CONFLICT', [LL + '857', MW + '172', FL + '207']),
    ('unk518', 518, 13, 'string[12]', 'unk518', "level start cutscene, skipped by S15 ('usually empty'); S18 Start nam at 519 - CONFLICT (off by one)", [LL + '865', MW + '174', JP + '130']),
    ('sceneFile', 531, 13, 'string[12]', 'sceneFile', 'end-of-level/episode cutscene (e.g. ENDLEVEL.0SC); S18 End name at 532 - CONFLICT (off by one)', [LL + '868', MW + '176']),
    ('unk544', 544, 39, 'array[0..38] of byte', 'unk544', "S15 'level editor tileset files' (skipped); S18 Blank 24 bytes at 558; S17 556-585 blank - CONFLICT on extent", [LL + '876', MW + '178', JP + '132']),
    ('startX', 583, 2, 'word', 'startX', 'player start x in tiles; S18 Jazz x; S17 586', [LL + '879', MW + '180', FL + '212']),
    ('startY', 585, 2, 'word', 'startY', 'player start y in tiles; value +1 (S15 adds 1; S16 stores y-1); S18 Jazz y; S17 588', [LL + '880', MW + '182', JP + '137']),
    ('nextLevelNum', 587, 1, 'byte', 'nextLevelNum', 'next level (S15 setNext(l, w)); S18 Next lev (.000 etc) - naming of level/world differs between sources; S17 590', [LL + '883', MW + '184', FL + '215']),
    ('nextWorldNum', 588, 1, 'byte', 'nextWorldNum', 'next world; S18 Next world (LEVEL0 etc); S17 591', [LL + '884', MW + '186', FL + '216']),
    ('jumpHeight', 589, 2, 'word', 'jumpHeight', 'S15 jumpHeight = (value - $FFFF) / 2, default $FFF5 = -5 (5 tiles); S18 Jazz jump; S17 592', [LL + '888', MW + '188', FL + '218']),
    ('unk591', 591, 2, 'word', 'unk591', "S15 'skip some unknown level'; S18: unknown, always negative, probably a level like the water; S17 594-596 usually $FF", [LL + '893', MW + '190', FL + '220']),
    ('waterLevel', 593, 2, 'word', 'waterLevel', 'water height in pixels from level top; S15 waterLevelTarget = ITOF(value + 17) (credit Doubble Dutch); CONFLICT: S18 Water at 594, S17 597 single byte x 7', [LL + '896', MW + '192', FL + '222']),
    ('animSpeed', 595, 1, 'byte', 'animSpeed', 'Jazz animation speed, default 119 (S15, S18); S17 598', [LL + '901', MW + '194', FL + '225']),
    ('unk596', 596, 2, 'word', 'unk596', "S15 'Skip an unknown value (end marker?)'; S18 always $01 $1E; S17 599 usually $01 $1E", [LL + '906', MW + '196', FL + '226']),
]
for m, off, size, pt, name, note, ev in P1:
    F('LevelProps1_file', m, off, size, pt, ev, note, name=name)

# ======================================================================= Level properties 2 (block 14)
H('LevelProps2_file', 25, 'record', [LL + '978', MW + '269', FL + '318', JP + '165'], 'uncompressed block 14')
P2 = [('background_effect', 0, 1, 'byte', 'background palette effect / mode 0-15 (comm_terms palette-effect); S15 local type; S18 Background mode; S17 byte 1 Background modifier', [LL + '978', MW + '274', FL + '320', JP + '166']),
      ('sky_orb_flag', 1, 1, 'byte', 'non-zero = sun/star/planet tile used (S15 skyOrb flag); S18 Sun?; S16 sky_orb_flag', [LL + '1050', MW + '276', FL + '342', JP + '167']),
      ('skyOrb', 2, 1, 'byte', 'sky orb tile (this and next 3 tiles, S18); read only when flag set but always consumed', [LL + '1053', MW + '278', FL + '343', LH + '224']),
      ('levelSounds', 3, 11, 'array[0..10] of byte', 'LSND_* slots (comm_terms level-sound); S18 Jazz snd (11 bytes at 3); S17 4-13 used for something', [LL + '1058', MW + '280', FL + '344', LH + '218']),
      ('levelAnims', 14, 11, 'array[0..10] of byte', 'LA_* slots (comm_terms level-anim); CONFLICT: S18 places Anims at 13; S17 14-25 second animation list', [LL + '1069', MW + '282', FL + '345', LH + '215'])]
for m, off, size, pt, note, ev in P2:
    F('LevelProps2_file', m, off, size, pt, ev, note)

# ======================================================================= Trailer (block 16)
H('LevelTrailer_file', 17, 'record', [LL + '562', MW + '343', FL + '353', JP + '71'],
  "uncompressed block 16 (S18 Level properties 3); preceded by block 15 RLE; S17 counts it inside its block 14 (S17 '26: always 159' and '28: must be 210' are read here as RLE byte $9F of block 15 and the XOR byte - our reading)")
F('LevelTrailer_file', 'unk0', 0, 3, 'array[0..2] of byte', [LL + '562', MW + '348'], 'skipped by S15; S18 Blank')
F('LevelTrailer_file', 'levelNum', 3, 1, 'byte', [LL + '565', MW + '350', FL + '355', JP + '73'], "XOR 210 (S15 levelNum = b xor 210); S17: vital, must be 210; CONFLICT: S18 calls it World check (208+world +/-2 = 210,211,208,209,214...), i.e. S18 swaps level/world naming")
F('LevelTrailer_file', 'worldNum', 4, 1, 'byte', [LL + '568', MW + '352', FL + '356', JP + '74'], 'XOR 4 (S15 worldNum = b xor 4; world = file extension); S17: LEVEL.XXX + 4; S18 Level check (extension +/-4)')
F('LevelTrailer_file', 'nEnemies', 5, 6, 'array[0..2] of word', [LL + '571', MW + '354', FL + '357'], 'enemies for 100%: easy (also medium), hard, turbo (S15 nEnemies[0],[2],[3])')
F('LevelTrailer_file', 'nItems', 11, 2, 'word', [LL + '575', MW + '360', FL + '359'], 'items for 100%')
F('LevelTrailer_file', 'ext', 13, 4, 'string[3]', [LL + '580', MW + '362', FL + '361', JP + '76'], "BLOCKS.xxx extension; '999' = same as world (S15 createFileName BLOCKS worldNum); S17: may be followed by extra 9s/zeros")

# ======================================================================= Tileset
TS = 'S18:Jazz_Jackrabbit_Tile_Format.txt:'
H('TilesetFile_file', '', 'format', [LL + '324', TS + '27', JP + '243'], 'BLOCKS.xxx tileset file')
F('TilesetFile_file', 'palette', None, 768, 'RLE array[0..255] of array[0..2] of byte', [LL + '339', TS + '27'], '6-bit VGA palette for tiles (S16 expands x4 + x>>4)')
F('TilesetFile_file', 'skyPalette', None, 768, 'RLE array[0..255] of array[0..2] of byte', [LL + '342', TS + '27'], 'background (sky) palette')
F('TilesetFile_file', 'unk2', None, 768, 'RLE array[0..255] of array[0..2] of byte', [LL + '346', TS + '27'], "S15: second, sometimes identical, background palette (skipped; FIXME: actually alternating); S18: two alternating sky blocks")
F('TilesetFile_file', 'tilesets', None, None, 'array[0..3] of TilesetBank_file', [LL + '352', TS + '29'], 'TSETS = 4 banks of TNUM = 60 tiles (max 240 tiles)', link='TilesetBank_file')
H('TilesetBank_file', '', 'format', [LL + '354', TS + '31'], 'one tileset bank inside BLOCKS.xxx')
F('TilesetBank_file', 'marker', 0, 2, 'char[2]', [LL + '355', LL + '362', JP + '254'], "'ok' = 60 tiles follow; '  ' (2 spaces) = empty bank; CONFLICT: S18 says an empty bank is the single byte $20")
F('TilesetBank_file', 'tiles', 2, None, 'array[0..59] of RLE array[0..1023] of byte', [LL + '358', TS + '29'], '32x32 pixels per tile, colour 127 (TKEY) transparent')

# ======================================================================= Sprites
SP = 'S18:Jazz_Jackrabbit_Sprite_Format.txt:'
H('SpritesFile_file', '', 'format', [LL + '204', SP + '29', JP + '281'], 'SPRITES.xxx; MAINCHAR.000 has no offset tables (S18) but S15 skips its first 2 bytes (jj1levelload.cpp:248)')
F('SpritesFile_file', 'sprites', 0, 2, 'word', [LL + '232', SP + '29', JP + '286'], 'number of sprite slots (S15 max 256)')
F('SpritesFile_file', 'xoffs', 2, None, 'array[0..sprites-1] of byte', [LL + '242', SP + '29', JP + '291'], 'per-sprite x offset; S15 value << 2')
F('SpritesFile_file', 'yoffs', None, None, 'array[0..sprites-1] of byte', [LL + '242', SP + '29', JP + '292'], 'per-sprite y offset (pixels)')
F('SpritesFile_file', 'entries', None, None, 'array of SpriteEntry_file', [LL + '252', SP + '35'], 'one entry per slot read in parallel with MAINCHAR.000; SPRITES entry wins when both exist; $FF $FF = blank entry', link='SpriteEntry_file')
SJ = 'S16:jazzed_editor/raw/sprites.py:'
H('SpriteEntry_file', 10, 'record', [LL + '145', SP + '39', SJ + '36'], 'sprite entry header in SPRITES.xxx / MAINCHAR.000, followed by data; S18 uses 1-based offsets; first byte $FF = blank entry of 2 bytes')
F('SpriteEntry_file', 'width', 0, 2, 'word', [LL + '152', SP + '41', SJ + '36'], 'width / 4 (S15 width = value << 2)')
F('SpriteEntry_file', 'height', 2, 2, 'word', [LL + '153', SP + '42', SJ + '37'], 'height; masked sprites get +1 (S15 height++)')
F('SpriteEntry_file', 'unk4', 4, 2, 'word', [LL + '155', SP + '43', SP + '56'], 'skipped by S15; S18 unmasked: image size; masked: mask size (extra height when larger than height*width)')
F('SpriteEntry_file', 'maskOffset', 6, 2, 'word', [LL + '157', SP + '44', SP + '58', SJ + '38'], '0 = unmasked; otherwise bytes to skip to the mask (S18 size of mask data segment)')
F('SpriteEntry_file', 'pos', 8, 2, 'word', [LL + '159', SP + '45', SP + '59', SJ + '39'], 'S15 value << 2 = pixel data size used to find the end; S18 unmasked: $FFFF mask size, masked: pixel data size / 4')

# ======================================================================= Sounds
SO = 'S15:src/io/sound.cpp:'
SW = 'S18:Jazz_Jackrabbit_Sound_Format.txt:'
SJS = 'S16:jazzed_editor/raw/sounds.py:'
H('SoundsFile_file', '', 'format', [SO + '478', SW + '14', SJS + '33'], "SOUNDS.00x: header, raw signed 8-bit PCM clips, entry table, trailer")
F('SoundsFile_file', 'header', 0, 4, 'SoundsHeader_file', [SO + '488'], '', link='SoundsHeader_file')
F('SoundsFile_file', 'entries', None, None, 'array of SoundsEntry_file', [SO + '513', SW + '28'], 'from headerOffset to filesize-4; count = (size - headerOffset) / 18 (S15 includes the trailer in the division); max 32 (S18)', link='SoundsEntry_file')
F('SoundsFile_file', 'headerOffset', None, 4, 'longint', [SO + '499', SO + '500', SW + '14', SJS + '38'], 'last 4 bytes of the file: offset of the entry table')
H('SoundsHeader_file', 4, 'record', [SO + '488', SW + '14', SJS + '35'], 'SOUNDS file signature')
F('SoundsHeader_file', 'identifier1', 0, 3, 'char[3]', [SO + '488'], "'sfx' (S15 compares only 2 chars)")
F('SoundsHeader_file', 'identifier2', 3, 1, 'byte', [SO + '489'], '$1A')
H('SoundsEntry_file', 18, 'record', [SO + '513', SW + '28', SJS + '46'], 'sound table entry')
F('SoundsEntry_file', 'name', 0, 12, 'char[12]', [SO + '516', SW + '30', SJS + '47'], 'null padded; referenced by level sound lists')
F('SoundsEntry_file', 'offset', 12, 4, 'longint', [SO + '519', SW + '32', SJS + '49'], "clip offset; S18: values > $7FFFFFFF are negated offsets into SOUNDS.000 (first SOUNDS.00X entry usually $FFFFFFFC); S18 notes a 346-byte discrepancy for entries > 15")
F('SoundsEntry_file', 'length', 16, 2, 'word', [SO + '522', SW + '35', SJS + '50'], 'clip length in bytes')
H('SoundSampleHeader_file', 80, 'record', [SW + '16'], "optional sample header found inside some clip data (treated as sound data by the game, S18); S18 lists offsets 1 and 2 for the first two fields but the remaining offsets imply 0 and 1 (guessed)")
for m, off, size, pt, note, line in [('unk0', 0, 1, 'byte', '$01, start of header', 18), ('name', 1, 13, 'char[13]', 'sample name', 19),
                                     ('unk14', 14, 2, 'word', '$0005', 20), ('size', 16, 2, 'word', 'size of sample after header', 21),
                                     ('unk18', 18, 10, 'array[0..9] of byte', 'blank', 22), ('volume', 28, 4, 'longint', 'sample volume', 23),
                                     ('rate', 32, 4, 'longint', 'sample rate in Hz', 24), ('unk36', 36, 40, 'array[0..39] of byte', 'blank', 25),
                                     ('unk76', 76, 4, 'char[4]', "header end 'SCRS'", 26)]:
    F('SoundSampleHeader_file', m, off, size, pt, [SW + str(line)], note)

# ======================================================================= Panel / menu / planet
PA = 'S18:Jazz_Jackrabbit_Panel_Format.txt:'
H('PanelFile_file', '', 'format', [LL + '56', PA + '18'], 'PANEL.000: one RLE block, 46272 bytes decoded (S15 loadRLE(46272))')
F('PanelFile_file', 'panel', 0, 17600, 'array[0..54] of array[0..319] of byte', [LL + '73', PA + '20'], '320x55 panel incl. panel font; S15 shows the top 320x32')
F('PanelFile_file', 'ammo', 17600, None, 'array[0..5] of array of byte', [LL + '82', PA + '20'], 'six ammo pictures, columns interleaved 0,4,8..; S15 reads 64x26 from a 64*32 (2048-byte) stride; CONFLICT: S18 says six 64x31 pictures of 1984 bytes')
ME = 'S18:Jazz_Jackrabbit_Menu_Format.txt:'
H('MenuFile_file', '', 'format', ['S15:src/menu/mainmenu.cpp:74', ME + '21'], 'MENU.000: sequence of RLE blocks (13 shareware/full, 21 Holiday Hare 94/95, 17 CD per S18)')
for i, (m, note, line) in enumerate([('palette', 'normal menu palette', 24), ('background', '320x200 menu screen', 25), ('highlight', '320x200 highlighted menu options', 26),
                                     ('xmasPalette', 'christmas palette (HH94/95 only)', 27), ('xmasBackground', '320x200 christmas screen (HH only)', 28),
                                     ('xmasHighlight', 'christmas highlighted options (HH only)', 29), ('difficultyPalette', 'palette for difficulty screens', 30),
                                     ('difficultyImage', '320x200 image divided into four difficulty images', 31), ('episodePalette', 'episode selection palette', 32),
                                     ('episodeImages', '134x110 episode images (11 HH, 10 CD, 6 others)', 33)]):
    F('MenuFile_file', 'block%d' % (i + 1), None, None, 'RLE block', [ME + str(line)], 'S18 block %s: %s' % (str(i + 1) if i < 9 else '10-21', note))
PL = 'S18:Jazz_Jackrabbit_Planet_Format.txt:'
PJ = 'S15:src/jj1/planet/jj1planet.cpp:'
H('PlanetFile_file', '', 'format', [PJ + '61', PL + '16'], 'PLANET.xxx approach screen')
F('PlanetFile_file', 'id', 0, 2, 'word', [PJ + '61', PL + '19'], 'planet number (close to file extension)')
F('PlanetFile_file', 'name', 2, None, 'string', [PJ + '74', PL + '21'], 'length byte + chars, not null terminated (Pascal string of variable length)')
F('PlanetFile_file', 'palette', None, 768, 'array[0..255] of array[0..2] of byte', [PJ + '84', PL + '25'], 'uncompressed 6-bit VGA palette')
F('PlanetFile_file', 'pixels', None, 3520, 'array[0..54] of array[0..63] of byte', [PJ + '87', PL + '27'], '64x55 image')

# ======================================================================= Demo macro
DM = 'S15:src/jj1/level/jj1demolevel.cpp:'
DW = 'S18:Jazz_Jackrabbit_Demo_Format.txt:'
H('MacroFile_file', 1032, 'record', [DM + '68', DW + '9'], 'MACRO.x demo file')
F('MacroFile_file', 'type', 0, 2, 'word', [DM + '68', DW + '12'], '$FFFF normal level, $0000 3D bonus stage (S18); S15 rejects 0')
F('MacroFile_file', 'lNum', 2, 2, 'word', [DM + '76', DW + '14'], 'level number (S15 max 9); S18 calls it level extension - naming conflict, see LevelTrailer_file')
F('MacroFile_file', 'wNum', 4, 2, 'word', [DM + '77', DW + '16'], 'world number; S18 episode')
F('MacroFile_file', 'difficulty', 6, 2, 'word', [DM + '81', DW + '18'], 'ignored by S15; S18 0-4 easy to turbo')
F('MacroFile_file', 'macro', 8, 1024, 'array[0..1023] of byte', [DM + '83', DW + '21'], 'control bytes (comm_terms demo-control-bit); CONFLICT: S18 says 1023 bytes')

# ======================================================================= Fonts
FO = 'S15:src/io/gfx/font.cpp:'
FW = 'S18:Jazz_Jackrabbit_Font_Format.txt:'
H('FontHeader_file', 23, 'record', [FO + '68', FW + '22'], '.0FN compressed font header (S18 23 bytes; S15 reads 21 and treats the zero word as an empty first symbol)')
F('FontHeader_file', 'identifier1', 0, 18, 'char[18]', [FO + '68', FW + '27'], "'Digital Dimensions'; S18 table says Char[12] but next field is at 0x12 - internal inconsistency")
F('FontHeader_file', 'identifier2', 18, 1, 'byte', [FO + '69', FW + '29'], '$1A')
F('FontHeader_file', 'spaceWidth', 19, 1, 'byte', [FO + '77', FW + '31'], 'space width')
F('FontHeader_file', 'lineHeight', 20, 1, 'byte', [FO + '78', FW + '33'], 'line height')
F('FontHeader_file', 'unk21', 21, 2, 'word', [FW + '35'], 'S18 Unknown3, always 0')
H('FontSymbol_file', '', 'format', [FO + '94', FW + '46'], '.0FN symbol: word uncompressed size, then RLE block decoding to width word, height word, pixels; size 0 = missing symbol (no RLE block)')
F('FontSymbol_file', 'size', 0, 2, 'word', [FO + '94', FW + '51'], 'uncompressed length; S15 loads only when > 4')
F('FontSymbol_file', 'data', 2, None, 'RLE (width: word; height: word; pixels)', [FO + '99', FW + '67'], 'palette index 0 transparent (S18); symbol order in S18 Font page')
H('FontsSymbol_file', '', 'format', [FO + '295', FW + '140'], 'FONTS.000 (uncompressed): word symbol count (37) then symbols; four interleaved column slices; colour 254 transparent (S18)')
F('FontsSymbol_file', 'width', 0, 2, 'word', [FO + '325', FW + '151'], 'slice width = width / 4 (S15 width <<= 2)')
F('FontsSymbol_file', 'height', 2, 2, 'word', [FO + '326', FW + '153'], 'height')
F('FontsSymbol_file', 'unk4', 4, 2, 'word', [FO + '332', FW + '155'], 'S18 SliceSize = SliceWidth*Height then slices at 0x06; CONFLICT: S15 skips 4 bytes so pixels start at 8')
H('BonusHeader_file', 4, 'record', [FO + '295', 'S18:Jazz_Jackrabbit_Bonus_Format.txt:20'], 'BONUS.000 header: sprites then font entries follow (S18 Bonus page)')
F('BonusHeader_file', 'nCharacters', 0, 2, 'word', [FO + '295', 'S18:Jazz_Jackrabbit_Bonus_Format.txt:20'], 'total entries (S15 subtracts sprite count to get characters)')
F('BonusHeader_file', 'nSprites', 2, 2, 'word', [FO + '298', 'S18:Jazz_Jackrabbit_Bonus_Format.txt:20'], 'number of sprite entries')

# ======================================================================= Save game
SV = 'S15:src/jj1/save/jj1save.cpp:'
SVW = 'S18:Jazz_Jackrabbit_Saved_Game_Format.txt:'
H('SaveHeader_file', 21, 'record', [SV + '148', SVW + '10'], "SAVE.x fixed prefix; S18: 17-byte name at start, rest is variable-length 'gibberish' with hidden data; contains 'Figure diz out, greetz arjan' (S18)")
F('SaveHeader_file', 'name', 0, 16, 'char[16]', [SV + '148', SVW + '10'], 'save name, S15 writes upper case padded with spaces')
F('SaveHeader_file', 'unk16', 16, 1, 'byte', [SV + '152'], "$1A, S15 uses it as magic ('termination marker')")
F('SaveHeader_file', 'key', 17, 4, 'longint', [SV + '160'], 'creation time used as key seed: S15 h=(k>>8)&255, m=k&255, s=k>>24, hundredths=(k>>16)&255; garbage of keyed length follows')
H('SaveData_file', '', 'format', [SV + '171', SVW + '10'], 'S15: at offset 21 + key-derived garbage length (valueWithSalt(2000)) a longint data key, then words XORed with key stream (valueWithSalt(256)); S15 TODO: find out about the 5 unknown fields')
for m, size, pt, line, note in [('key', 4, 'longint', 174, 'data section key (re-seeds generator)'), ('level', 2, 'word', 185, 'XOR keystream'),
                                ('planet', 2, 'word', 186, 'XOR keystream; world/planet number'), ('difficulty', 2, 'word', 187, 'XOR keystream'),
                                ('unknown0', 2, 'word', 191, 'S15 unknown[0], XOR keystream; S18 mentions the bonus level to go to among the hidden data'), ('unknown1', 2, 'word', 192, 'S15 unknown[1]'), ('unknown2', 2, 'word', 193, 'S15 unknown[2]'),
                                ('worldDisplay', 2, 'word', 194, 'XOR keystream; level number shown in panel (S15 FIXME calculation not 100%)'),
                                ('unknown3', 2, 'word', 195, 'S15 unknown[3]'), ('unknown4', 2, 'word', 196, 'S15 unknown[4]')]:
    F('SaveData_file', m, None, size, pt, [SV + str(line)], note)
F('SaveData_file', 'creator', None, 5, 'char[5]', [SV + '213', SV + '214'], "5 bytes before the last byte of the file: 'arjan' = original engine (S15)")

# ======================================================================= High score
SCW = 'S18:Jazz_Jackrabbit_Score_Format.txt:'
H('HiscoreEntry_file', 13, 'record', [SCW + '8'], 'HISCORE(S) entry, 10 per file; CONFLICT: S18 says 12-byte entries / 120-byte file but its fields total 13')
F('HiscoreEntry_file', 'len', 0, 1, 'byte', [SCW + '13'], 'name length')
F('HiscoreEntry_file', 'name', 1, 8, 'char[8]', [SCW + '15'], 'extra characters not read (junk left behind)')
F('HiscoreEntry_file', 'score', 9, 4, 'longint', [SCW + '17'], 'high score')

# ======================================================================= Bonus map
BM = 'S18:Jazz_Jackrabbit_Bonusmap_Format.txt:'
BJ = 'S15:src/jj1/bonuslevel/jj1bonuslevel.cpp:'
BJH = 'S15:src/jj1/bonuslevel/jj1bonuslevel.h:'
H('BonusmapFile_file', '', 'format', [BJ + '241', BM + '17'], 'BONUSMAP.xxx block sequence; 256x256 wrapping map')
for m, off, size, pt, ev, note in [
        ('header', 0, 134, 'BonusmapHeader_file', [BM + '21', BJ + '241'], 'uncompressed'),
        ('anims', 134, 2048, 'array[0..31] of LevelAnim_file', [BM + '25', BJ + '262', BJH + '33'], 'uncompressed, BANIMS = 32'),
        ('animNames', 2182, 512, 'array[0..31] of string[15]', [BM + '55', BJ + '304'], 'uncompressed'),
        ('tiles', 2694, 65536, 'RLE array[0..255] of array[0..255] of byte', [BM + '61', BJ + '309'], 'S18: stored column by column; S15 indexes x + y*256 (row-major) - CONFLICT; S15 clips tiles > 59'),
        ('events', None, 256, 'RLE array[0..15] of BonusmapEvent_file', [BM + '64', BJ + '327', BJH + '34'], 'BEVENTS = 16'),
        ('eventMap', None, 65536, 'RLE array[0..255] of array[0..255] of byte', [BM + '93', BJ + '357'], 'event per cell'),
        ('props', None, 198, 'BonusmapProps_file', [BM + '97', BJ + '371'], 'uncompressed')]:
    F('BonusmapFile_file', m, off, size, pt, ev, note, link=pt.split()[-1] if pt.endswith('_file') else '')
H('BonusmapHeader_file', 134, 'record', [BJ + '241', BM + '21'], '14 length-prefixed names: S18 12 x 9 bytes + 2 x 13 bytes')
F('BonusmapHeader_file', 'unk0', 0, 90, 'array[0..9] of string[8]', [BJ + '241', BM + '21'], "S15 'Skip Editor data files' (10 x 9)")
F('BonusmapHeader_file', 'tileset', 90, 9, 'string[8]', [BJ + '244', BM + '21'], 'tileset file base name (S15 appends .000); CONFLICT: S18 says entry 13 (a 13-byte entry at 108) is the tileset')
F('BonusmapHeader_file', 'unk99', 99, 22, 'array[0..21] of byte', [BJ + '253'], "S15 'Skip Editor tileset files' (9 + 13)")
F('BonusmapHeader_file', 'music', 121, 13, 'string[12]', [BJ + '256', BM + '21'], 'background music file (entry 14)')
H('BonusmapEvent_file', 16, 'record', [BJ + '327', BM + '66'], 'bonus level event type; S18 offsets are 1-based')
for m, off, size, pt, ev, note in [
        ('unk0', 0, 5, 'array[0..4] of byte', [BM + '70'], 'S18 obscure and apparently unused'),
        ('anim', 5, 1, 'byte', [BJ + '329', BM + '72'], 'animation sequence'),
        ('unk6', 6, 1, 'byte', [BM + '74'], 'S18 Blank?'),
        ('type', 7, 1, 'byte', [BJ + '330', BM + '76'], 'comm_terms bonus-event-type'),
        ('passable', 8, 1, 'byte', [BJ + '331', BM + '78'], 'S18: unknown, either 0 or 1'),
        ('used', 9, 1, 'byte', [BJ + '332', BM + '80'], 'S18: unknown, is 3 for all useful events'),
        ('unk10', 10, 3, 'array[0..2] of byte', [BM + '82'], 'S18 bytes 11-14 blank'),
        ('sound', 13, 1, 'byte', [BJ + '334', BM + '84'], 'sound when hit; CONFLICT: S18 says byte 15 (offset 14)'),
        ('unk14', 14, 2, 'array[0..1] of byte', [BM + '86'], 'S18 byte 16 blank')]:
    F('BonusmapEvent_file', m, off, size, pt, ev, note)
H('BonusmapProps_file', 198, 'record', [BJ + '371', BM + '99'], 'bonusmap level properties (S18 1-based offsets)')
for m, off, size, pt, ev, note in [
        ('soundRates', 0, 32, 'array[0..15] of word', [BJ + '372', BM + '102'], 'BSOUNDS = 16 sound pitches'),
        ('soundNames', 32, 144, 'array[0..15] of string[8]', [BJ + '375', BM + '104'], 'sound names'),
        ('unk176', 176, 2, 'word', [BJ + '381', BM + '106'], "$FFFF; S15 'Unknown marker' rejects other values; S18: otherwise Jazz immediately wins"),
        ('endTime', 178, 2, 'word', [BJ + '387', BM + '108'], 'time limit in seconds (max 599 displayable)'),
        ('items', 180, 2, 'word', [BJ + '391', BM + '110'], 'gems needed'),
        ('x', 182, 2, 'word', [BJ + '395', BM + '112'], 'start x per S15; CONFLICT: S18 says start y here'),
        ('y', 184, 2, 'word', [BJ + '396', BM + '114'], 'start y per S15; CONFLICT: S18 says start x here'),
        ('unk186', 186, 12, 'array[0..11] of byte', [BM + '116'], 'S18: 12 blank spaces pad the footer to 198 bytes')]:
    F('BonusmapProps_file', m, off, size, pt, ev, note)

# ======================================================================= Cutscene
SC = 'S15:src/jj1/scene/jj1scene.cpp:'
CW = 'S18:Jazz_Jackrabbit_Cutscene_Format.txt:'
H('SceneHeader_file', '', 'format', [SC + '223', CW + '14'], '.0SC cutscene file header; page script commands in comm_terms scene-command')
F('SceneHeader_file', 'identifier1', 0, 18, 'char[18]', [SC + '223', CW + '16'], "'Digital Dimensions'")
F('SceneHeader_file', 'identifier2', 18, 1, 'byte', [SC + '224', CW + '16'], '$1A')
F('SceneHeader_file', 'dataOffset', 19, 4, 'longint', [SC + '232', CW + '17'], 'offset of the image/data header')
F('SceneHeader_file', 'scriptItems', 23, 2, 'word', [SC + '234', CW + '23'], 'number of pages')
F('SceneHeader_file', 'scriptStarts', 25, None, 'array[0..scriptItems-1] of longint', [SC + '239', CW + '24'], 'page (script) offsets')
F('SceneHeader_file', 'dataItems', None, 2, 'word', [SC + '245', CW + '23'], 'at dataOffset; S15 uses value +1 as the count')
F('SceneHeader_file', 'dataOffsets', None, None, 'array[0..dataItems] of longint', [SC + '249', CW + '24'], 'offsets of palettes, screens, animations')
H('SceneAniHeader_file', 778, 'record', ['S15:src/jj1/scene/jj1sceneload.cpp:264', CW + '213'], "animated screen header (S18); followed by start image and frames ending with '_E'")
for m, off, size, pt, line, note in [('sig1', 0, 2, 'char[2]', 215, "'AN'"), ('sig2', 2, 2, 'word', 216, '$02 (S15 logs it as DataLen, should be 0x02)'),
                                     ('frames', 4, 2, 'word', 217, 'number of frames excluding end frame'), ('palSig', 6, 2, 'char[2]', 218, "'PL'"),
                                     ('palSize', 8, 2, 'word', 219, 'always $300'), ('palette', 10, 768, 'array[0..767] of byte', 220, 'unused(?) uncompressed palette')]:
    F('SceneAniHeader_file', m, off, size, pt, [CW + str(line)] + (['S15:src/jj1/scene/jj1sceneload.cpp:265'] if m == 'frames' else []), note)

# ======================================================================= PSM (new format)
PS = 'S18:ProTracker_Studio_Module.txt:'
H('PsmHeader_file', 12, 'record', [PS + '39'], 'PSM new-format file header (S18: format used by Jazz Jackrabbit); IFF-style chunks follow')
F('PsmHeader_file', 'id', 0, 4, 'char[4]', [PS + '42'], "'PSM '")
F('PsmHeader_file', 'size', 4, 4, 'longint', [PS + '43'], 'file size - 12')
F('PsmHeader_file', 'id2', 8, 4, 'char[4]', [PS + '44'], "'FILE'")
H('PsmChunk_file', 8, 'record', [PS + '46'], 'chunk header; size excludes id and size; ids in comm_terms psm-chunk')
F('PsmChunk_file', 'id', 0, 4, 'char[4]', [PS + '46'], 'chunk id')
F('PsmChunk_file', 'size', 4, 4, 'longint', [PS + '46'], 'content size')
H('PsmSongChunk_file', 19, 'record', [PS + '165'], "'SONG' chunk header, sub-chunks follow")
for m, off, size, pt, line, note in [('id', 0, 4, 'char[4]', 166, "'SONG'"), ('size', 4, 4, 'longint', 167, 'size incl. sub-segments'),
                                     ('type', 8, 9, 'char[9]', 168, "'MAINSONG '"), ('comp', 17, 1, 'byte', 169, 'compression, 1 = uncompressed'),
                                     ('chan', 18, 1, 'byte', 170, 'number of channels, usually 4')]:
    F('PsmSongChunk_file', m, off, size, pt, [PS + str(line)], note)
H('PsmSampleChunk_file', 105, 'record', [PS + '236'], "'DSMP' sample chunk header (regular format), delta-encoded 8-bit data follows at 105; S18 header parameter bytes are 1-based within the 51-byte block at 54; member names of that block are taken from S18's descriptions")
for m, off, size, pt, line, note in [('id', 0, 4, 'char[4]', 236, "'DSMP'"), ('size', 4, 4, 'longint', 237, 'chunk size'),
                                     ('flags', 8, 1, 'byte', 238, 'bit 7 = looped; S18 lists size 9 but next field is at 9'),
                                     ('songName', 9, 8, 'char[8]', 239, 'original module file name'), ('insName', 17, 4, 'char[4]', 240, "'INSx'"),
                                     ('name', 21, 33, 'char[33]', 242, 'instrument name or file'),
                                     ('unk54', 54, 6, 'array[0..5] of byte', 244, 'apparently always 00 00 00 00 00 FF'),
                                     ('instrument', 60, 2, 'word', 245, 'instrument number'), ('length', 62, 4, 'longint', 246, 'sample length'),
                                     ('loopStart', 66, 4, 'longint', 247, 'loop start'), ('loopEnd', 70, 4, 'longint', 248, 'loop end, all $FF = end of sample'),
                                     ('unk74', 74, 2, 'word', 249, 'unknown'), ('volume', 76, 1, 'byte', 250, 'default volume'),
                                     ('unk77', 77, 4, 'array[0..3] of byte', 251, 'unknown'), ('rate', 81, 4, 'longint', 252, 'sample rate; MASI ignores the upper 16 bits'),
                                     ('unk85', 85, 20, 'array[0..19] of byte', 253, 'zero padding; S18 says 19 bytes but the 51-byte header leaves 20')]:
    F('PsmSampleChunk_file', m, off, size, pt, [PS + str(line)], note)
H('PsmPatternEntry_file', '', 'format', [PS + '83'], 'pattern row channel entry (3-7 bytes); row = word size incl. itself + entries')
for m, off, size, pt, line, note in [('flags', 0, 1, 'byte', 84, '$80 note, $40 instrument, $20 volume, $10 effect+param follow'),
                                     ('chan', 1, 1, 'byte', 85, 'channel, 0-based'), ('note', None, 1, 'byte', 86, 'if flag $80; octaves aligned by 16'),
                                     ('ins', None, 1, 'byte', 88, 'if flag $40; 0-based'), ('vol', None, 1, 'byte', 89, 'if flag $20; 0-127'),
                                     ('effect', None, 1, 'byte', 90, 'if flag $10; comm_terms psm-effect'), ('param', None, None, 'byte', 91, 'if flag $10; length depends on effect')]:
    F('PsmPatternEntry_file', m, off, size, pt, [PS + str(line)], note)

# ======================================================================= write
out = os.path.join(ROOT, 'kb', 'import', 'comm_types.csv')
seen = set()
for r in rows:
    k = (r['type'], r['member'])
    assert k not in seen, k
    seen.add(k)
with open(out, 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=['type', 'member', 'offset', 'size', 'ptype', 'name', 'tier', 'evidence', 'link', 'note'], lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
# self-check record layouts
types = collections.OrderedDict()
for r in rows:
    types.setdefault(r['type'], []).append(r)
for tname, rs in types.items():
    h = [x for x in rs if not x['member']][0]
    if h['ptype'] != 'record':
        continue
    end = 0
    for x in sorted((x for x in rs if x['member'] and x['offset'] != ''), key=lambda x: int(x['offset'])):
        off, size = int(x['offset']), int(x['size'] or 0)
        if off != end:
            print('GAP/OVERLAP', tname, x['member'], off, end)
        end = off + size
    if h['size'] and end != int(h['size']):
        print('SIZE', tname, end, h['size'])
print(len(rows), 'rows,', len(types), 'types')
