"""Generate kb/import/comm_terms.csv (COMM tier) from hand-checked community data.

Run: python -I gen_terms.py <project_root>
Reads Format-events.txt only to pick up line numbers and the FE wording.
"""
import csv
import re
import sys
import os

ROOT = sys.argv[1]
FE_PATH = os.path.join(ROOT, 'research', 'reference', 'community_docs', 'Format-events.txt')

LL = 'S15:src/jj1/level/jj1levelload.cpp:'
LH = 'S15:src/jj1/level/jj1level.h:'
SEV = 'S15:src/jj1/level/event/jj1standardevent.cpp:'
LP = 'S15:src/jj1/level/jj1levelplayer.cpp:'
LF = 'S15:src/jj1/level/jj1levelframe.cpp:'
JS = 'S16:jazzed_editor/raw/event_semantics.py:'
JC = 'S16:jazzed_editor/raw/constants.py:'
JM = 'S16:jazzed_editor/raw/models.py:'
JP = 'S16:jazzed_editor/raw/parser.py:'
FE = 'S17:Format-events.txt:'
FL = 'S17:Format-levels.txt:'
MWMAP = 'S18:Jazz_Jackrabbit_Map_Format.txt:'
MWMAIN = 'S18:Jazz_Jackrabbit.txt:'

rows = []


def t(domain, key, term, evidence, note='', link=''):
    rows.append({'domain': domain, 'key': str(key), 'term': term, 'tier': 'COMM',
                 'evidence': evidence, 'link': link, 'note': note})


def clip(s, n=300):
    s = ' '.join(s.split())
    return s if len(s) <= n else s[:n - 3].rstrip() + '...'


# ---------------------------------------------------------------- Format-events parse
fe_beh, fe_mod = {}, {}
with open(FE_PATH, encoding='ascii', errors='replace') as f:
    for no, line in enumerate(f, 1):
        line = line.rstrip('\r\n')
        m = re.match(r'^(\d+): (.*)$', line)
        if not m:
            continue
        n, text = int(m.group(1)), m.group(2)
        mm = re.match(r"^([A-Z0-9+_\\/\- ]*[A-Z0-9])(?::\s*|\s+(?=[A-Z][a-z])|\s*$)(.*)$", text)
        if mm:
            name, desc = mm.group(1).strip(), mm.group(2).strip()
        else:
            name, desc = '', text
        (fe_beh if no < 150 else fe_mod)[n] = (no, name, desc)


def fe(table, n):
    """Return (evidence, name, desc) for a Format-events entry."""
    no, name, desc = table[n]
    return FE + str(no), name, desc


# ---------------------------------------------------------------- movement
# (id, OJ term or None, OJ evidence list, jazzed MOVEMENT_FIELD_MEANINGS (term,line) or None,
#  jazzed movement_name heuristic (term,line) or None, extra note)
MOV = {
    0: ('Static', [SEV + '540'], ('Static', 73), ('static', 450), ''),
    1: ('Sink down', [SEV + '145'], ('Sink down', 74), None, ''),
    2: ('Walk from side to side', [SEV + '66', SEV + '152'], ('Walk side-to-side', 75), ('walker/platform-like', 450), ''),
    3: ('Seek jazz', [SEV + '161'], ('Seek Jazz horizontally', 76), None, ''),
    4: ('Walk from side to side and down hills', [SEV + '67', SEV + '170'], ('Walk side-to-side and fall/down hills', 77), ('fall/drop', 450), ''),
    5: (None, [SEV + '192'], None, None, 'S15: @todo Find out what behaviour 5 is'),
    6: ('Use the path from the level file', [SEV + '74', SEV + '201'], ('Use level path', 78), ('fly/hover', 450), 'path index = multiA (S16); S17: reads special behaviour block at multi-purpose x 512'),
    7: ('Flying snake behavior', [SEV + '75', SEV + '690'], ('Use level path / flying snake', 79), None, 'S15 also: Move back and forth horizontally with tail (jj1standardevent.cpp:690)'),
    8: (None, [SEV + '214'], None, None, 'S15: @todo Bird-esque following (guessed)'),
    9: (None, [SEV + '220'], None, None, 'S15: @todo Find out what behaviour 9 is'),
    10: (None, [SEV + '226'], None, None, 'S15: @todo Find out what behaviour 10 is'),
    11: ('Sink to ground', [SEV + '232'], ('Sink to ground', 80), None, ''),
    12: ('Move back and forth horizontally', [SEV + '240'], ('Slow horizontal patrol', 81), ('fly right', 450), ''),
    13: ('Move up and down', [SEV + '249'], ('Slow vertical patrol', 82), None, ''),
    14: (None, [SEV + '258'], None, None, 'S15: @todo Move back and forth rapidly (guessed)'),
    15: (None, [SEV + '264'], None, None, 'S15: @todo Rise or lower to meet jazz (guessed)'),
    16: ('Move across level to the left or right', [SEV + '270'], ('Move across level', 83), ('fly left', 450), ''),
    17: (None, [SEV + '278'], None, None, 'S15: @todo Find out what behaviour 17 is'),
    18: (None, [SEV + '284'], None, None, 'S15: @todo Find out what behaviour 18 is'),
    19: (None, [SEV + '290'], None, None, 'S15: @todo Find out what behaviour 19 is'),
    20: (None, [SEV + '296'], None, None, 'S15: @todo Find out what behaviour 20 is'),
    21: ('Destructible block', [SEV + '82', SEV + '302'], ('Destructible block', 84), ('shoot/destructible block', 451), 'multiA = replacement tile (S16, S17)'),
    22: (None, [SEV + '310'], None, None, 'S15: @todo Fall down in random spot and repeat (guessed)'),
    23: (None, [SEV + '316'], None, ('water/ambient mover', 451), 'S15: @todo Find out what behaviour 23 is'),
    24: (None, [SEV + '322'], None, None, 'S15: @todo Crawl along ground and go downstairs (guessed)'),
    25: ('Float up / Belt', [SEV + '83', SEV + '541'], ('Float up / belt visual', 85), None, 'S15 does nothing for this movement'),
    26: ('Flip animation', [SEV + '96', SEV + '742'], ('Flip animation on overlap', 86), ('spring/bouncer', 451), ''),
    27: (None, [SEV + '328'], None, None, 'S15: @todo Face jazz (guessed)'),
    28: (None, [LF + '93'], None, ('bridge', 451), 'S15 creates JJ1Bridge for movement 28'),
    29: ('Rotate', [SEV + '334'], ('Rotate', 87), ('swinger', 452), 'uses pieceSize/pieces/angle; magnitude = speed'),
    30: ('Swing', [SEV + '351'], ('Swing', 88), ('spike/particle', 452), 'uses pieceSize/pieces/angle; magnitude = speed'),
    31: ('Move horizontally', [SEV + '369', SEV + '753'], ('Fast horizontal platform', 89), ('ledge mover', 452), 'S15 second comment: Moving platform'),
    32: ('Move horizontally', [SEV + '369', SEV + '771'], ('Horizontal platform with range', 90), None, 'S15 second comment: Moving platform'),
    33: ('Sparks-esque following', [SEV + '377'], ('Sparks-like follower', 91), ('spark', 452), ''),
    34: ('Launching event', [SEV + '406'], ('Launching event', 92), ('bouncer/hazard', 452), ''),
    35: ('Non-floating Sparks-esque following', [SEV + '430'], None, None, ''),
    36: ('Walk from side to side and down hills, staying on-screen', [SEV + '454'], None, None, ''),
    37: ('Sucker tubes', [SEV + '84', SEV + '543', LP + '684'], ('Repel / sucker tube', 93), ('push/force', 453), 'S15: repel on touch; tile drawn as foreground (jj1levelframe.cpp:387); movements 37-44 do not hurt on touch (jj1levelplayer.cpp:723)'),
    38: ('Sucker tubes', [SEV + '85', LP + '684'], ('Repel / sucker tube variant', 94), ('particle/debris', 453), 'S15: same handling as 37'),
    39: (None, [SEV + '477'], ('Collapsing floor', 95), None, 'S15: @todo Collapsing floor (guessed)'),
    40: ('Monochrome', [SEV + '86', SEV + '483'], ('Monochrome effect', 96), None, 'S15 second switch: @todo Find out what behaviour 40 is'),
    41: (None, [SEV + '489', LF + '99'], None, None, 'S15: @todo Switch left & right anim periodically (guessed); but jj1levelframe.cpp:99 instantiates MedGuardian (Medivo boss) for movement 41 - CONFLICT inside S15'),
    42: ('Reflection', [SEV + '87', SEV + '495'], ('Reflection effect', 97), None, 'S15 second switch: @todo Find out what behaviour 42 is'),
    43: (None, [SEV + '501'], None, None, 'S15: @todo Find out what behaviour 43 is'),
    44: (None, [SEV + '507'], None, None, 'S15: @todo Leap to greet Jazz very quickly (guessed)'),
    45: ('Semitransparency', [SEV + '88', SEV + '513'], ('Semitransparency effect', 98), None, ''),
    46: (None, [SEV + '519'], None, None, 'S15: @todo "Final" boss (guessed)'),
    49: (None, [], None, ('boss', 453), ''),
    53: ('Dreempipes turtles', [SEV + '525'], ('Water-aware slow turtle movement', 99), None, ''),
    57: ('Bubbles', [SEV + '89'], ('Bubbles', 100), None, ''),
    60: (None, [LF + '105'], None, None, 'S15 instantiates DeckGuardian (Deckstar boss) for movement 60'),
}
# FE-vs-OJ meaning conflicts worth flagging explicitly
MOV_CONFLICT = {
    0: 'S17 FACE JAZZ (event faces Jazz) vs S15/S16 Static',
    4: 'S16 movement_name heuristic says fall/drop',
    6: 'S16 movement_name heuristic says fly/hover',
    10: 'S17 SAVE POINT vs S15 unknown',
    12: 'S16 movement_name heuristic says fly right',
    16: 'S16 movement_name heuristic says fly left',
    23: 'S17 FLIP TILES vs S16 heuristic water/ambient mover',
    26: 'S16 movement_name heuristic says spring/bouncer',
    27: 'S17 FLOAT ON WATER vs S15 @todo Face jazz',
    30: 'S16 movement_name heuristic says spike/particle',
    34: 'S17 BOUNCE vs S15/S16 Launching event (compatible?)',
    38: 'S16 movement_name heuristic says particle/debris',
    39: 'S17 FALL ON JAZZ vs S15/S16 collapsing floor',
    41: 'S17 TURN RANDOM vs S15 MedGuardian',
    49: 'S17 MOVE 2 vs S16 movement_name heuristic boss',
    57: 'S17 RANDOM SHOT vs S15/S16 Bubbles (S17 58 is BUBBLE)',
}

for n in range(0, 66):
    fev, fname, fdesc = fe(fe_beh, n)
    oj = MOV.get(n)
    ev = []
    notes = []
    term = None
    if oj:
        ojterm, ojev, jz, jzh, extra = oj
        if ojterm:
            term = ojterm
            ev += ojev
        else:
            ev += ojev
        if extra:
            notes.append(extra)
        if jz:
            ev.append(JS + str(jz[1]))
            notes.append('S16: ' + jz[0])
        if jzh:
            ev.append(JS + str(jzh[1]))
            notes.append('S16 movement_name heuristic: ' + jzh[0])
    if n == 50 and not fname:
        fname = 'jump at Jazz and destroy itself'
        fe_note = 'S17 (no name): ' + clip(fdesc, 200)
    else:
        fe_note = 'S17: ' + fname + (' - ' + clip(fdesc, 260) if fdesc else '')
    if term is None:
        term = fname if fname else clip(fdesc, 60)
        ev = [fev] + ev
        notes.insert(0, 'S17 description: ' + clip(fdesc, 260) if fdesc else 'S17: ' + fname)
    else:
        ev.append(fev)
        notes.append(fe_note)
    if n in MOV_CONFLICT:
        notes.append('CONFLICT: ' + MOV_CONFLICT[n])
    t('movement', n, term, ' ; '.join(ev), '; '.join(notes), 'LevelEvent_file.movement')

# ---------------------------------------------------------------- modifier
# id: (OJ term, OJ evidence, extra note)
MOD_OJ = {
    0: ('Enemy', [LP + '470', LP + '720'], 'S15 touchEvent comment: Hurt; counted as enemy when strength > 0 (jj1levelload.cpp:755)'),
    1: ('Invincibility', [LP + '474'], 'S15 duration fixed PRT_INVINCIBLE=10000 ms (jj1levelplayer.h:62)'),
    2: ('Health', [LP + '483'], ''),
    3: ('Full Health', [LP + '491'], ''),
    4: ('Extra life', [LP + '499'], ''),
    5: ('High-jump feet', [LP + '505'], ''),
    6: (None, [SEV + '952'], 'S15 has no case comment; jj1standardevent.cpp:952 tests modifier == 6 then "Player is on a platform"'),
    7: ('Used with destructible blocks', [LP + '511', LP + '739'], 'S15: should not destroy on contact'),
    8: ('Boss', [LP + '459', LP + '721', 'S15:src/jj1/level/event/jj1event.cpp:316'], 'S15 draws energy bar for modifier 8; ends level when taken'),
    9: ('Sand timer', [LP + '515'], 'S15 adds 2*60 s (jj1levelplayer.cpp:517)'),
    10: ('Checkpoint', [LP + '521'], ''),
    11: ('Item', [LP + '527'], ''),
    12: ('Rapid fire', [LP + '531'], ''),
    13: ('Warp', [LP + '743'], 'multiA/multiB = target x/y'),
    15: ('Ammo', [LP + '538'], 'S15 addAmmo(0, 15)'),
    16: ('Ammo', [LP + '544'], 'S15 addAmmo(1, 15)'),
    17: ('Ammo', [LP + '550'], 'S15 addAmmo(2, 15)'),
    18: ('Ammo', [LP + '556'], 'S15 addAmmo(0, 2)'),
    19: ('Ammo', [LP + '562'], 'S15 addAmmo(1, 2)'),
    20: ('Ammo', [LP + '568'], 'S15 addAmmo(2, 2)'),
    26: ('Fast feet box', [LP + '574'], 'S15: speed for T_FASTFEET=25000 ms, sky blue flash, music tempo FAST'),
    27: ('End of level', [LP + '460'], ''),
    28: ('Belt', [LP + '758'], 'S15: x += magnitude*64 per touch'),
    29: ('Upwards spring', [LP + '774'], 'S15: targetY = gridY tile + magnitude*21 px; plays event sound'),
    30: ('TNT', [LP + '587'], 'S15 addAmmo(4, 1)'),
    31: ('Water level', [LP + '593', LP + '785'], 'S15 setWaterLevel(gridY + 1)'),
    32: ('Float up / sideways', [LP + '791'], 'S15: multiB != 0 vertical float to multiA*17 px above, else horizontal'),
    33: ('1-hit shield', [LP + '599'], 'S15 shield = 1'),
    34: ('Bird', [LP + '606'], ''),
    35: ('Airboard, etc.', [LP + '614'], 'S15 flying = true'),
    36: ('4-hit shield', [LP + '622'], 'S15 shield = 5'),
    37: ('Diamond', [LP + '630'], 'S15 gem = true, yellow flash'),
    38: ('Airboard, etc. off', [LP + '810'], ''),
    39: ('Ammo', [LP + '641'], 'S15 addAmmo(3, 15)'),
    40: ('Ammo', [LP + '647'], 'S15 addAmmo(3, 2)'),
    41: ('Bonus level', [LP + '453'], 'S15 setNext(multiA, multiB) then end of level'),
}
MOD_JZ = {  # id: (term, line)
    0: ('Enemy / hurt on touch', 49), 1: ('Invincibility', 19), 2: ('Health / carrot-like', 20),
    3: ('Full health', 21), 4: ('Extra life', 22), 5: ('High-jump feet', 23),
    7: ('Destructible / no touch pickup', 50), 8: ('Boss / guardian', 51), 9: ('Sand timer', 24),
    10: ('Checkpoint', 25), 11: ('Generic score item', 26), 12: ('Rapid fire', 27),
    13: ('Warp', 52), 15: ('Ammo weapon 0 x15', 28), 16: ('Ammo weapon 1 x15', 29),
    17: ('Ammo weapon 2 x15', 30), 18: ('Ammo weapon 0 x2', 31), 19: ('Ammo weapon 1 x2', 32),
    20: ('Ammo weapon 2 x2', 33), 26: ('Fast feet box', 34), 27: ('End of level', 35),
    28: ('Conveyor belt', 53), 29: ('Upwards spring', 54), 30: ('TNT ammo x1', 36),
    31: ('Water level trigger', 37), 32: ('Float / side float', 56), 33: ('1-hit shield', 38),
    34: ('Bird companion', 39), 35: ('Airboard / flight', 40), 36: ('4-hit shield', 41),
    37: ('Diamond', 42), 38: ('Airboard off', 57), 39: ('Ammo weapon 3 x15', 43),
    40: ('Ammo weapon 3 x2', 44), 41: ('Bonus level / end trigger', 45),
}
MOD_CONFLICT = {
    1: 'S17 duration from multi-purpose byte vs S15 fixed duration',
    3: 'S17 says repeat of HEALTH (+1) vs S15/S16 full health',
    9: 'S17 one minute vs S15 two minutes',
    15: 'ammo slot names: S17 calls weapons TOASTER/RF/LAUNCHER/ODD for S15 ammo 0/1/2/3',
}
for n in range(0, 44):
    fev, fname, fdesc = fe(fe_mod, n)
    ev, notes = [], []
    oj = MOD_OJ.get(n)
    if oj:
        term = oj[0] or fname
        ev += oj[1]
        if oj[2]:
            notes.append(oj[2])
        if n in MOD_JZ:
            ev.append(JS + str(MOD_JZ[n][1]))
            notes.append('S16: ' + MOD_JZ[n][0])
        ev.append(fev)
        notes.append('S17: ' + fname + (' - ' + clip(fdesc, 220) if fdesc else ''))
        # Ammo rows: the S17 name is more specific than the S15 comment
        if term == 'Ammo':
            term = fname
            notes.insert(0, 'S15 comment: Ammo')
    else:
        term = fname or clip(fdesc, 60)
        ev.append(fev)
        if fdesc:
            notes.append('S17 description: ' + clip(fdesc, 260))
        if n in MOD_JZ:
            ev.append(JS + str(MOD_JZ[n][1]))
            notes.append('S16: ' + MOD_JZ[n][0])
        notes.append('not handled by S15')
    if n in MOD_CONFLICT:
        notes.append('CONFLICT: ' + MOD_CONFLICT[n])
    t('modifier', n, term, ' ; '.join(ev), '; '.join(notes), 'LevelEvent_file.modifier')

# ---------------------------------------------------------------- difficulty
DIFF = [(0, 'Easy', 'Easy+', 65), (1, 'Normal', 'Medium+', 66), (2, 'Hard', 'Hard+', 67), (3, 'Turbo', 'Turbo only', 68)]
for k, oj, jz, jl in DIFF:
    note = 'S16: %s; event appears at this difficulty and above (S16, S17, S18)' % jz
    if k == 1:
        note += '; S16 calls it Medium'
    if k == 3:
        note += '; CONFLICT: S17 Format-events says event difficulty ranges 0 (easy) to 4 (Turbo), S18 demo page says 0-4 easy to turbo; S15/S16/S17 Format-levels/S18 map page use 0-3. S15: turbo enemies (modifier 0) take one extra hit (jj1standardevent.cpp:886)'
    t('difficulty', k, oj, 'S15:src/types.h:%d ; %s%d ; %s ; %s ; %s' % (91 + k, JS, jl, FE + '253', FL + '105', MWMAP + '58'), note, 'LevelEvent_file.difficulty')

# ---------------------------------------------------------------- player animations
PA = ['PA_LWALK', 'PA_RWALK', 'PA_LJUMP', 'PA_RJUMP', 'PA_LSPIN', 'PA_RSPIN', 'PA_LSHOOT', 'PA_RSHOOT',
      'PA_LCROUCH', 'PA_RCROUCH', 'PA_LFALL', 'PA_RFALL', 'PA_LHURT', 'PA_RHURT', 'PA_LLEAN', 'PA_RLEAN',
      'PA_LBOARD', 'PA_RBOARD', 'PA_LSTAND', 'PA_RSTAND', 'PA_LBORED', 'PA_RBORED', 'PA_LEDGE', 'PA_REDGE',
      'PA_LOOKUP', 'PA_LOOKDOWN', 'PA_LSWIM', 'PA_RSWIM', 'PA_LRUN', 'PA_RRUN', 'PA_LDIE', 'PA_RDIE',
      'PA_LSUCK', 'PA_RSUCK', 'PA_LSTOP', 'PA_RSTOP', 'PA_RSPRING', 'PA_LSPRING']
FLPA = ['Walk l', 'Walk r', 'Jump l', 'Jump r', 'Airspin l', 'Airspin r', 'Shoot l', 'Shoot r', 'Duck l', 'Duck r',
        'Fall l', 'Fall r', 'Hurt l', 'Hurt r', 'Lean l', 'Leanr r', 'Hover l', 'Hover r', 'Face l', 'Face r',
        'Bored l', 'Bored r', 'On edge l', 'On edge r', 'Look up', 'Look down', 'Swim l', 'Swim r', 'Run l', 'Run r',
        'Hover-die l', 'Hover-die r', 'Sucked l', 'Sucked r', 'Stop l', 'Stop r', 'Springing r', 'Springing l']
FLPA_LINE = [237] * 4 + [238] * 4 + [239] * 4 + [240] * 4 + [241] * 4 + [242] * 4 + [243] * 4 + [244] * 4 + [245] * 4 + [246] * 2
MWPA = ['J Walk', 'J Jump', 'J Airspin', 'J Shoot', 'J Duck', 'J Fall', 'J Hurt', 'J Lean on wall', 'J Hover', 'J Stand',
        'J Bored', 'J Balance on edge', "J Look u/d", 'J Swim', 'J Run', 'J Die on hoverboard', 'J Sucked', 'J Stop', 'J Spring up']
MWPA_LINE = [205] * 4 + [206] * 4 + [207] * 4 + [208] * 4 + [209] * 3
for i, sym in enumerate(PA):
    pair = i // 2
    side = 'first (left) value' if i % 2 == 0 else 'second (right) value'
    if pair == 12:
        side = 'first value = look up' if i % 2 == 0 else 'second value = look down'
    note = 'S17 entry %02d: %s; S18 pair %02d %s, %s' % (i + 1, FLPA[i], pair + 1, MWPA[pair], side)
    if i == 34:
        note += '; S15: SUCK and STOP refer almost always to the same animation'
    if i in (36, 37):
        note += '; S15 comment: Surely these are the wrong way round? S17 agrees R before L; CONFLICT with S18 generic left-then-right rule'
    t('player-anim', i, sym, '%s%d ; %s%d ; %s%d ; %s913' % (LH, 60 + i if i < 36 else (96 if i == 36 else 97), FL, FLPA_LINE[i], MWMAP, MWPA_LINE[pair], LL),
      note, 'LevelFile_file.block10')

# ---------------------------------------------------------------- misc anims
MA = [('MA_SPARKLE', 'invincibility sparkles that surround Jazz'), ('MA_DEVHEAD', "'Devan head' that appears in boss fights ($09 normal, $7E bosses)"),
      ('MA_EXPLOSION1', 'some sort of explosion (unknown)'), ('MA_EXPLOSION2', 'some sort of explosion (unknown)')]
for i, (sym, mw) in enumerate(MA):
    t('misc-anim', i, sym, '%s%d ; %s941 ; %s215' % (LH, 102 + i, LL, MWMAP), 'S18 Block11 entry %d: %s; values are animation indices; S18: a random frame of the animation is used' % (i + 1, mw))

# ---------------------------------------------------------------- level sounds
LS = ['LSND_NOTHING1', 'LSND_JUMP', 'LSND_HURT', 'LSND_BORED1', 'LSND_BORED2', 'LSND_UNKNOWN6', 'LSND_ENDCOUNT',
      'LSND_DONE', 'LSND_UNKNOWN9', 'LSND_LOOSEBIRD', 'LSND_UPLOOP']
MWLS = ['Nothing', 'Jazz jump', 'Jazz hurt', 'Jazz bored', 'Bored???', 'Nothing???', 'Levend count', 'Level done',
        'Nothing???', 'J lose bird', 'Uploop?']
for i, sym in enumerate(LS):
    note = 'S18 entry %02d: %s' % (i + 1, MWLS[i])
    if i == 0:
        note += '; S15: usually empty'
    t('level-sound', i, sym, '%s%d ; %s1058 ; %s%d' % (LH, 109 + i, LL, MWMAP, 325 + i // 4),
      note + '; value = index into level sound list (LevelProps1_file.sound_names)', 'LevelProps2_file.levelSounds')

# ---------------------------------------------------------------- level anims
LA = ['LA_NOTHING1', 'LA_NOTHING2', 'LA_NOTHING3', 'LA_4SHIELD', 'LA_LBOARD', 'LA_RBOARD', 'LA_LBIRD', 'LA_RBIRD',
      'LA_UNKNOWN9', 'LA_ICY', 'LA_1SHIELD']
MWLA = ['Nothing', 'Nothing', 'Nothing', '4 shield gem', 'Hoverboard l', 'Hoverboard r', 'Bird l', 'Bird r', '???',
        "Nippious' (1 = shiver and slide/icy, 2+ = shiver only, 0 normal)", '1 shield gem']
FLLA = ['Nothing', 'Nothing', 'Nothing', '4 shield gem', 'Hoverboard l', 'Hoverboard r', 'Bird l', 'Bird r', '???',
        'Nothing', '1 shield gem']
for i, sym in enumerate(LA):
    note = 'S18 entry %02d: %s; S17 entry %02d: %s' % (i + 1, MWLA[i], i + 1, FLLA[i])
    if i in (0, 1, 2):
        note += '; S15: usually empty'
    if i == 8:
        note += '; S15: usually empty animation 31'
    if i == 9:
        note += '; S15: 0 = normal, 1 = shiver and slide, >1 only shiver; CONFLICT: S17 lists this slot as Nothing'
    t('level-anim', i, sym, '%s%d ; %s1069 ; %s%d ; %s%d' % (LH, 123 + i, LL, MWMAP, 331 + i // 4, FL, 348 + i // 4),
      note, 'LevelProps2_file.levelAnims')
t('level-anim', 11, 'End of data ($04)', FL + '350',
  'S17 lists a 12th entry End of data ($04); S15 reads only 11 bytes (JJ1LANIMS); the next byte in S15 layout is the RLE size word of the editor-data block (our reading: 04 00 = size 4)')

# ---------------------------------------------------------------- palette effects (level background mode)
MWBG = {0: 'No sky; no black bg; invisible water; parallax looks odd', 1: 'No sky; black bg; invisible water; no parallax',
        2: 'Sky (normal); black bg; invisible water; parallax', 3: 'Sky (odd start); black bg; dark green water; green-yellowish',
        4: 'Sky (odd start); black bg; green water; green tinge', 5: 'Sky (odd start); black bg; dark purple water; purple tinge',
        6: 'Sky (odd start); black bg; purple water; pink tinge', 7: 'Sky (odd start); black bg; yellow water; yellow tinge',
        8: 'No sky; no black bg; invisible water; parallax', 9: 'No sky; black bg; invisible water; parallax',
        10: 'Sky (odd start); black bg; invisible water; parallax', 11: 'Sky (odd start); black bg; Lagunicus blue water; green-yellowish',
        12: 'Sky (odd start); black bg; Lag Green water; green tinge', 13: 'Sky (odd start); black bg; Lag purple water; purple tinge',
        14: 'Sky (odd start); black bg; Lag pink water; pink tinge', 15: 'Sky (odd start); black bg; Lag yellow water; yellow tinge'}
OJPE = {2: ('PE_SKY', 'Transfers the appropriate section of the background palette to the main palette', 34, 982),
        8: ('PE_2D', 'Real parallaxing background', 36, 990), 9: ('PE_1D', 'Diagonal lines parallaxing background', 37, 996),
        11: ('PE_WATER', 'The deeper below water, the darker it gets', 38, 1002)}
for k in range(16):
    ev = []
    if k in OJPE:
        sym, desc, hl, ll = OJPE[k]
        term = sym
        ev += ['S15:src/io/gfx/paletteeffects.h:%d' % hl, LL + str(ll)]
        note = 'S15: %s; S18: %s' % (desc, MWBG[k])
    else:
        term = MWBG[k]
        note = 'S15: no effect (default branch, jj1levelload.cpp:1008)'
        if k in (0, 1):
            note += '; S15 PE_FADE=0/PE_ROTATE=1 are internal effect classes, not level values'
    ev.append(MWMAP + str(290 + 2 * k))
    if k <= 11:
        ev.append(FL + str(327 + k))
        note += '; S17 has a matching description for %d' % k
    t('palette-effect', k, term, ' ; '.join(ev), note, 'LevelProps2_file.background_effect')

ROT = [(112, 4, 'F32', 'In Diamondus: The red/yellow palette animation', 1022, 'always'),
       (116, 8, 'F16', 'In Diamondus: The waterfall palette animation', 1025, 'always'),
       (124, 3, 'F16', 'discovered by Unknown/Violet', 1029, 'always'),
       (132, 8, 'F16', 'discovered by Unknown/Violet', 1032, 'not with PE_1D/PE_2D'),
       (160, 32, '-F16', 'discovered by Unknown/Violet', 1035, 'not with PE_SKY/PE_2D'),
       (192, 32, '-F32', 'discovered by Unknown/Violet', 1039, 'not with PE_SKY'),
       (224, 16, 'F16', 'discovered by Unknown/Violet', 1040, 'not with PE_SKY')]
for first, cnt, spd, desc, line, cond in ROT:
    t('palette-rotation', first, 'RotatePaletteEffect(%d, %d, %s)' % (first, cnt, spd), LL + str(line),
      'S15: %s; colours %d..%d; applied %s; S15 says these are applied to every level so a few levels animate wrongly' % (desc, first, first + cnt - 1, cond))

# ---------------------------------------------------------------- level blocks (MW numbering)
MWB = 'S18:Jazz_Jackrabbit_Map_Format.txt:'
BLK = [
    (0, 'Level header', 11, 'uncompressed 39 bytes; S17 block0 Level header; S15 seek(39) jj1levelload.cpp:546', LL + '546', FL + '20', 'header'),
    (1, 'Mapping', 15, 'RLE 32768 bytes; S17 block1 Mapping; S16 span grid', LL + '626', FL + '21', 'grid'),
    (2, 'Tile transparency', 19, 'RLE 256 bytes (S18); S17 block2 Optimization???/Unknown 16x16 bytes; S15 skips it (transparency applied by event type); CONFLICT: S16 span transparency expects LW*LH=16384 bytes', LL + '647', FL + '22', 'transparency'),
    (3, 'Tile mask', 25, 'RLE 2048 bytes = (TNUM*TSETS+16)*8; S17 block3 Masking', LL + '652', FL + '23', 'masks'),
    (4, 'Special behaviour', 31, 'RLE 8192 bytes, 16 paths of 512; S15 calls them paths (PATHS); S17 block4 Special behaviour', LL + '685', FL + '24', 'paths'),
    (5, 'Event properties', 45, 'RLE 4064 = 127 x 32; S17 block5 Events', LL + '707', FL + '25', 'events'),
    (6, 'Event names', 121, 'RLE 2032 = 127 x 16 (length byte + 15 chars); not read by the game (S18); S17 block6', LL + '779', FL + '26', 'event_names'),
    (7, 'Animations', 125, 'RLE 8192 = 128 x 64; S17 block7 Animation', LL + '784', FL + '27', 'animations'),
    (8, 'Animation names', 153, 'RLE 2048 = 128 x 16; S17 block8', LL + '839', FL + '28', 'animation_names'),
    (9, 'Level properties 1 (Uncompressed)', 157, 'uncompressed 598 bytes (S15 seek 598, jj1levelload.cpp:555); S17 block9 Level parameters (S17 folds S18 block10 lists into it)', LL + '555', FL + '29', ''),
    (10, 'Jazz animation list', 199, 'RLE; S15 reads JJ1PANIMS*2 = 76 bytes (38 words, low byte used); CONFLICT: S18 says usually 352 bytes, S17 block10 Unknown ~256 bytes (128 x 2); S16 span player_anims', LL + '913', FL + '30', 'player_anims'),
    (11, "'Debris animation list' (Uncompressed)", 213, '4 bytes uncompressed = JJ1MANIMS misc animations; S17 block11 Unknown 4 bytes', LL + '940', FL + '31', ''),
    (12, 'Attacks', 221, 'RLE 640 = 32 x 20 bullets; S17 block12 Attack', LL + '946', FL + '32', 'bullets'),
    (13, 'Attack names', 263, 'RLE 672 = 32 x 21 (length byte + 20 chars); S17 block13 Attack names; S18 text says 32-byte entries - CONFLICT with its own 672 total', LL + '972', FL + '33', 'attack_names'),
    (14, 'Level properties 2 (Uncompressed)', 267, '25 bytes uncompressed (S15 seek 25, jj1levelload.cpp:560); S17 block14 Level properties covers S18 blocks 14-16', LL + '978', FL + '34', ''),
    (15, 'Editor data', 337, 'RLE 32 bytes (16 words) used by Epic editor; S15 skipRLE jj1levelload.cpp:561; not in S17 overview', LL + '561', '', 'prescan_11'),
    (16, 'Level properties 3 (Uncompressed)', 341, '17 bytes; checksums, 100% counters, BLOCKS extension (S15 jj1levelload.cpp:562-580)', LL + '565', '', ''),
]
for k, term, mwl, note, ojev, flev, jzs in BLK:
    JZL = {'grid': 81, 'transparency': 85, 'masks': 89, 'paths': 93, 'events': 97, 'event_names': 102, 'animations': 116, 'animation_names': 119, 'player_anims': 156, 'bullets': 160, 'attack_names': 163, 'prescan_11': 70}
    ev = [MWB + str(mwl), ojev] + ([flev] if flev else []) + ([JP + str(JZL[jzs])] if jzs in JZL else [])
    if jzs:
        note += '; S16 parser span: ' + jzs
    t('level-block', k, term, ' ; '.join(ev), note, 'LevelFile_file')

# ---------------------------------------------------------------- files
OJ = 'S15:src/'
FILES = [
    ('LEVEL?.???', 'Normal levels', [OJ + 'jj1/level/jj1demolevel.cpp:78', MWMAIN + '87', JP + '43'], 'LEVEL<level>.<world>; S15 createFileName("LEVEL", lNum, wNum); S18 calls the extension the level and the digit the world in places - see LevelTrailer_file', 'LevelFile_file'),
    ('BLOCKS.???', 'Level tileset (tiles and palettes)', [LL + '583', LL + '584', 'S18:Jazz_Jackrabbit_Tile_Format.txt:22'], "extension from level trailer; '999' = use world number", 'TilesetFile_file'),
    ('SPRITES.???', 'Level/world sprites', [LL + '604', 'S18:Jazz_Jackrabbit_Sprite_Format.txt:19'], 'extension = world number', 'SpritesFile_file'),
    ('MAINCHAR.000', 'Shared (main character) sprites', [LL + '223', 'S18:Jazz_Jackrabbit_Sprite_Format.txt:19'], 'merged with SPRITES.??? into one sprite array', ''),
    ('SOUNDS.000', 'Sound effects', [OJ + 'io/sound.cpp:278', 'S18:Jazz_Jackrabbit_Sound_Format.txt:12'], 'S18: SOUNDS.00X per episode add to SOUNDS.000 via negative offsets; S15 loads only SOUNDS.000', 'SoundsFile_file'),
    ('PANEL.000', 'In-level HUD panel', [LL + '61', 'S18:Jazz_Jackrabbit_Panel_Format.txt:18'], 'single RLE block', 'PanelFile_file'),
    ('PLANET.???', 'Planet approach image and name', [LL + '450', OJ + 'game/game.cpp:262', 'S18:Jazz_Jackrabbit_Planet_Format.txt:14'], '', 'PlanetFile_file'),
    ('MENU.000', 'Menu graphics', [OJ + 'menu/mainmenu.cpp:74', 'S18:Jazz_Jackrabbit_Menu_Format.txt:19'], '', 'MenuFile_file'),
    ('BONUSMAP.???', 'Bonus (3D) levels', [OJ + 'game/game.cpp:368', 'S18:Jazz_Jackrabbit_Bonusmap_Format.txt:11'], '', 'BonusmapFile_file'),
    ('BONUS.000', 'Bonus level font and sprites', [OJ + 'jj1/bonuslevel/jj1bonuslevel.cpp:55', OJ + 'io/gfx/font.cpp:292', 'S18:Jazz_Jackrabbit_Bonus_Format.txt:18'], '', 'BonusHeader_file'),
    ('BONUS?.000', 'Bonus level tileset', ['S18:Jazz_Jackrabbit_Tile_Format.txt:23', 'S18:Jazz_Jackrabbit.txt:135'], 'S15 builds the name from the bonusmap header tileset string + .000', ''),
    ('FONTS.000', 'Uncompressed font (panel/level)', [OJ + 'io/gfx/font.cpp:292', 'S18:Jazz_Jackrabbit_Font_Format.txt:134'], '', 'FontsSymbol_file'),
    ('FONT2.0FN', 'Compressed font', [OJ + 'main.cpp:312', 'S18:Jazz_Jackrabbit_Font_Format.txt:18'], '', 'FontHeader_file'),
    ('FONTBIG.0FN', 'Compressed font', [OJ + 'main.cpp:313', 'S18:Jazz_Jackrabbit_Font_Format.txt:18'], '', 'FontHeader_file'),
    ('FONTINY.0FN', 'Compressed font', [OJ + 'main.cpp:314', 'S18:Jazz_Jackrabbit_Font_Format.txt:18'], '', 'FontHeader_file'),
    ('FONTMN1.0FN', 'Compressed font (menu)', [OJ + 'main.cpp:315', 'S18:Jazz_Jackrabbit_Font_Format.txt:18'], '', 'FontHeader_file'),
    ('FONTMN2.0FN', 'Compressed font (menu)', [OJ + 'main.cpp:316', 'S18:Jazz_Jackrabbit_Font_Format.txt:18'], '', 'FontHeader_file'),
    ('MACRO.?', 'Demo macro', [OJ + 'menu/mainmenu.cpp:278', 'S18:Jazz_Jackrabbit_Demo_Format.txt:7'], 'S15 plays MACRO.1', 'MacroFile_file'),
    ('SAVE.?', 'Saved game', [OJ + 'jj1/save/jj1save.cpp:329', 'S18:Jazz_Jackrabbit.txt:111'], 'SAVE.0 + slot', 'SaveHeader_file'),
    ('HISCORE', 'High scores', ['S18:Jazz_Jackrabbit.txt:117', 'S18:Jazz_Jackrabbit_Score_Format.txt:8'], 'CONFLICT: S18 game page lists hiscore, score page says HISCORES (no extension); only some versions (CD, Holiday Hare) per S18', 'HiscoreEntry_file'),
    ('*.PSM', 'Background music (ProTracker Studio Module)', [MWMAIN + '141', 'S18:ProTracker_Studio_Module.txt:18'], 'name stored in level (musicFile) and bonusmap header', 'PsmHeader_file'),
    ('MENUSNG.PSM', 'Menu music', [OJ + 'main.cpp:408'], '', ''),
    ('*.0SC', 'Cutscenes', [MWMAIN + '69', 'S18:Jazz_Jackrabbit_Cutscene_Format.txt:8'], '', 'SceneHeader_file'),
    ('STARTUP.0SC', 'Startup cutscene', [OJ + 'main.cpp:437'], '', ''),
    ('END.0SC', 'End cutscene', [OJ + 'main.cpp:483'], '', ''),
    ('INSTRUCT.0SC', 'Instructions (main menu)', [OJ + 'menu/mainmenu.cpp:179', 'S18:Jazz_Jackrabbit_Font_Format.txt:38'], '', ''),
    ('ORDER.0SC', 'Order info (main menu)', [OJ + 'menu/mainmenu.cpp:211', 'S18:Jazz_Jackrabbit_Cutscene_Format.txt:141'], '', ''),
    ('BONUS.0SC', 'Bonus cutscene', [OJ + 'jj1/bonuslevel/jj1bonuslevel.cpp:766'], '', ''),
    ('ENDLEVEL.0SC', 'Level end movie', [MWMAP + '176'], 'usually played at the end of level 2 of a world (S18)', ''),
]
for key, term, ev, note, link in FILES:
    t('file', key, term, ' ; '.join(ev), note, '')

# ---------------------------------------------------------------- bullets
BB = [(0, 'Normal', ''), (1, 'Shoot l/r at same time', 'S18: max of four shots at once with RF-type attacks'),
      (2, 'Fall under gravity and smash', 'S17: 2-3 fall under gravity'), (3, 'Fall under gravity and smash', 'S17: 2-3 fall under gravity'),
      (4, 'Launcher (Fall and bounce)', 'S15: behaviour 4 adds shooter x speed, bounces off walls/floors, not destroyed by scenery (jj1bullet.cpp:73,185,197)')]
for k, term, note in BB:
    ev = [MWMAP + '258', FL + '298']
    if k == 4:
        ev = ['S15:src/jj1/level/jj1bullet.cpp:73', 'S15:src/jj1/level/jj1bullet.cpp:197'] + ev
    t('bullet-behaviour', k, term, ' ; '.join(ev), (note + '; ' if note else '') + 'S15 only distinguishes 4', 'LevelBullet_file.B_BEHAVIOUR')

BD = [(0, 'Left'), (1, 'Right'), (2, 'L (lower)'), (3, 'R (lower)')]
for k, term in BD:
    t('bullet-direction', k, term, 'S15:src/jj1/level/jj1bullet.h:66 ; ' + JM + '186',
      'index into the 4-element sprite/xspeed/yspeed/gravity arrays of a bullet record; directions 2/3 = second shot (S18 Sprite 2 / RF missile); S16: left, right, lower-left, lower-right', 'LevelBullet_file')

BI = [(0, 'Blaster', 'S15 player bullet = ammoType + 1 with ammoType -1 = blaster (player.cpp:91, jj1levelplayerframe.cpp:523); S16: Weapon 0 / blaster-like projectile; S18: Jazz uses the first four attacks (Blaster, etc)', [OJ + 'jj1/level/jj1levelplayerframe.cpp:523', OJ + 'player/player.cpp:91', JS + '375', MWMAP + '227']),
      (1, 'Ammo type 0 shot', 'S15 ammoType 0 (pickup modifiers 15/18; S17 calls them TOASTER); S16: Weapon 1 projectile', [OJ + 'jj1/level/jj1levelplayerframe.cpp:523', JS + '376']),
      (2, 'Ammo type 1 shot', 'S15 ammoType 1 (modifiers 16/19; S17 RF missile); S16: Weapon 2 projectile', [OJ + 'jj1/level/jj1levelplayerframe.cpp:523', JS + '377']),
      (3, 'Ammo type 2 shot', 'S15 ammoType 2 (modifiers 17/20; S17 LAUNCHER); S16: Weapon 3 projectile', [OJ + 'jj1/level/jj1levelplayerframe.cpp:523', JS + '378']),
      (4, 'Unknown weapon', "S18: The 'unknown weapon' is attack 4; S17: unknown weapon is #5 (1-based); S15 ammoType 3 (modifiers 39/40); CONFLICT: S16 says 4 = TNT / explosive, but S17 says TNT isn't a shot and S15 handles TNT (ammoType 4) without a bullet", [MWMAP + '227', FL + '285', JS + '379']),
      (30, 'Bird bullet', 'S15 JJ1Bird fires bullet 30; S17: the attack bird uses #31 (1-based = 30); CONFLICT: S18 says the bird uses the last one (31)', [OJ + 'jj1/level/jj1bird.cpp:271', FL + '285', MWMAP + '227'])]
for k, term, note, ev in BI:
    t('bullet-index', k, term, ' ; '.join(ev), note, 'LevelEvent_file.bullet')

# ---------------------------------------------------------------- sounds (S15 SE::Type)
SE = ['NONE', 'INVULN', 'MACHGUN', 'BOOM', 'OW', 'YUM', 'FIRE', 'UPLOOP', 'ONEUP', 'PHOTON', 'WAIT', 'ORB', 'JUMPA',
      'GODLIKE', 'YEAHOO', 'BIRDY', 'FLAMER', 'ELECTR', 'SPRING', 'ROCKET', 'STOP', 'BLOCK']
for i, name in enumerate(SE):
    note = 'S15 SE::Type enum; event sound byte / level sound slot i+1 maps to SE i+1 (jj1levelload.cpp:725,852; sound.cpp:540); default clip = SOUNDS.000 table entry i-1 (resampleSounds)'
    if i == 0:
        note = 'S15 SE::NONE: no sound (event sound byte 0)'
    if name == 'GODLIKE':
        note += "; S18 names the sample GODLIKE (used shorter/higher for item and shield sounds)"
    ev = 'S15:src/io/sound.h:%d' % (31 + i)
    if name == 'GODLIKE':
        ev += ' ; ' + MWMAP + '168'
    t('sound', i, name, ev, note + '; names are S15 identifiers, presumably the SOUNDS.000 sample names (not verified)')
t('sound', '22-32', 'CUSTOM_22..CUSTOM_32', 'S15:src/io/sound.h:53', 'S15 placeholders for level-defined sounds up to SOUNDS=32 slots')

# ---------------------------------------------------------------- cheat
t('cheat', 'HOCUS', 'HOCUS', FE + '341', 'S17: the HOCUS cheat uses event byte 21 (1-based; event number) to seek event 2 to teleport to')

# ---------------------------------------------------------------- reserved events
RES = [(122, 'One-way platform marker', 'JJ1Event 122 is one-way', 'S15:src/jj1/level/jj1level.cpp:178', 34, 'checkMaskUp ignores this cell'),
       (123, 'Animated foreground tile marker', 'animated foreground tile', LF + '369', 40, 'S16: uses multiA/multiB as alternating tile indices; S17: movement 23 FLIP TILES works with event 123 only; S17: enemies-for-100% = hurt events minus event 123 count'),
       (124, 'Foreground pass-through solid tile marker', 'foreground tile', LF + '386', 46, ''),
       (125, 'Foreground decoration marker', 'foreground tile', LF + '386', 52, ''),
       (126, 'Spike / hurt marker', 'JJ1Event 126 is spikes', 'S15:src/jj1/level/jj1level.cpp:225', 58, 'checkSpikes only hurts when cell event is 126')]
for k, term, oj, ojev, jl, note in RES:
    ev = [ojev, JC + str(jl)]
    if k == 123:
        ev.append(FE + '64')
    t('reserved-event', k, term, ' ; '.join(ev), 'S15: %s; %s; grid event ids 122-126 are hard-coded by number, not by event definition' % (oj, note) if note else 'S15: %s; grid event ids are hard-coded by number' % oj, 'LevelGridCell_file.event')

# ---------------------------------------------------------------- jazzed event categories / concepts
CAT = [('empty', 'event id 0', 126), ('pickup/touch item', 'modifier in pickup set and strength == 0, or points and no strength', 134),
       ('shootable pickup/container', 'modifier in pickup set and strength > 0', 136),
       ('destructible/level geometry', 'movement 21 or modifier 7', 138),
       ('touch trigger/mechanism', 'modifier in {28,29,31,32,38,13} or movement 37/38', 140),
       ('enemy/hazard', 'modifier 0 and strength > 0', 142),
       ('trampoline/spring', 'classify_event fallback: name keywords or movement 26 / modifier 29', 469),
       ('mechanism/destructible', 'classify_event fallback: name keywords, movement {21,28,31,37} or modifier {6,7,38,41}', 473),
       ('pickup/powerup', 'classify_event fallback: name keywords or points without strength', 477),
       ('trigger/other', 'classify_event fallback default', 486)]
for k, rule, line in CAT:
    t('event-category', k, k, JS + str(line), 'S16 semantic_event_category/classify_event: ' + rule + '; editor heuristic, not game data')
for k, cat, line in [('engine marker/collision', 'event 122', 35), ('engine marker/foreground', 'events 123-125', 41), ('engine marker/hazard', 'event 126', 59)]:
    t('event-category', k, k, JC + str(line), 'S16 category of reserved ' + cat)
CONC = ['Unused / empty', 'Auto / keep current', 'Enemy / hazard', 'Touch pickup / item', 'Shootable pickup / container',
        'Destructible block', 'Spring / bounce', 'Warp trigger', 'Conveyor belt', 'Float / blower', 'Repel / sucker tube',
        'Path-moving object', 'Foreground / engine marker', 'Raw / advanced']
for i, c in enumerate(CONC):
    t('event-concept', i, c, JS + str(389 + i), 'S16 EVENT_CONCEPTS editor list (UI concept, not stored in files)')

# ---------------------------------------------------------------- bonus level event types
MWBM = 'S18:Jazz_Jackrabbit_Bonusmap_Format.txt:'
BJ = 'S15:src/jj1/bonuslevel/jj1bonuslevel.cpp:'
BT = [(0, 'ignored', None, 'S18 default-event list only'),
      (1, 'Extra time', BJ + '566', 'S18: time'),
      (2, 'Gem', BJ + '573', 'S18: gem'),
      (3, 'bounce-back', None, 'S18 default-event list only'),
      (4, 'hand', None, 'S18 default-event list only'),
      (5, 'Hand', BJ + '588', 'S18 type list: pole-bounce; S18 default list: exit - CONFLICT (S18 internally inconsistent; S15 treats 5 and 8 alike as Hand)'),
      (6, 'pole', None, 'S18 default-event list only'),
      (7, 'Exit', BJ + '593', 'S18: exit; S15 forces passable=1 for type 7 (jj1bonuslevel.cpp:343)'),
      (8, 'Hand', BJ + '589', 'S18: hand-bounce')]
for k, term, ojev, note in BT:
    ev = ([ojev] if ojev else []) + [MWBM + ('89' if ojev is None else '76')]
    t('bonus-event-type', k, term, ' ; '.join(ev), note, 'BonusmapEvent_file.type')

# ---------------------------------------------------------------- demo macro bits
DM = 'S15:src/jj1/level/jj1demolevel.cpp:'
MWD = 'S18:Jazz_Jackrabbit_Demo_Format.txt:'
DB = [(0, 'look up / no move', DM + '142', 30, 'S15: if set, left/right released and up = not bit2; S18: If 0, move left, if 1, look up'),
      (1, 'move right', DM + '150', 32, 'S15: when bit0 clear, right = bit1 and left = not bit1'),
      (2, 'stand still (with bit 0)', DM + '146', 34, 'S18: If this and Bit 0 are both 1, stand still'),
      (3, 'look down', DM + '156', 36, 'S15 C_DOWN'),
      (4, 'shoot', DM + '157', 38, 'S15 C_FIRE'),
      (5, 'change gun', DM + '158', 40, 'S15 C_CHANGE'),
      (6, 'jump', DM + '159', 42, 'S15 C_JUMP and C_SWIM'),
      (7, 'end level', DM + '140', 44, 'S15: ends the demo')]
for bit, term, ojev, mwl, note in DB:
    t('demo-control-bit', bit, term, '%s ; %s%d' % (ojev, MWD, mwl), note + '; S15 reads macro[(ticks / 76) & 1023]; S18 says each entry is 1/8 s - CONFLICT (76 ms vs 125 ms)' if bit == 7 else note, 'MacroFile_file.macro')

# ---------------------------------------------------------------- cutscene page commands
SH = 'S15:src/jj1/scene/jj1scene.h:'
MWC = 'S18:Jazz_Jackrabbit_Cutscene_Format.txt:'
SC = [(0x23, 'ESceneYesNo', 58, 187, 'S18: Yes/no input segment'),
      (0x2A, 'ESceneMusic', 59, 49, 'S18: music string (len + name)'),
      (0x2D, 'ESceneStopMusic', 60, 184, 'S18: $2D after Q stops music on page transition'),
      (0x3E, None, None, 191, "S18: Signature '>'; apparently does something unknown"),
      (0x3F, 'ESceneTransitionType', 61, 175, 'S18: screen transition 0 none 1 speckle 2 circle'),
      (0x40, 'ESceneTextBlock', 62, 120, "S18: Sentence signature '@' (length + text)"),
      (0x41, 'ESceneTextColour', 63, 114, "S18: Palette zero value signature 'A'"),
      (0x45, 'ESceneFontFun', 64, 39, "S18: 'E' = end of page data - CONFLICT with S15 name"),
      (0x46, 'ESceneFontIndex', 65, 106, "S18: change font 'F'; CONFLICT: S18 also gives $46 as the IMAGE signature (line 67)"),
      (0x47, 'ESceneTextPosition', 66, None, ''),
      (0x4A, 'ESceneTextAlign', 67, 110, "S18: Justification 'J' 0 left 1 right"),
      (0x4B, 'ESceneTextAlign2', 68, None, ''),
      (0x4C, 'ESceneBackground', 69, None, 'S15 reads bgX, bgY, bgIndex words (jj1sceneload.cpp:589-591); matches S18 IMAGE layout'),
      (0x50, 'ESceneBreaker', 70, 32, "S18: page signature 'P'"),
      (0x51, 'ESceneMusicTransition', 71, 183, "S18: Music transition 'Q'"),
      (0x57, 'ESceneTextRect', 72, 91, "S18: Write signature 'W' (margins/position)"),
      (0x58, 'ESceneFontDefine', 73, 57, 'S18: font string (fontnum word, len, name)'),
      (0x5D, 'ESceneTime', 74, 179, "S18: page duration ']' seconds"),
      (0x5E, 'ESceneTextLine', 75, 126, "S18: special text '^' (page x of y)"),
      (0x5F, 'ESceneTextVAdjust', 76, 133, "S18: Move line '_'"),
      (0xA6, 'ESceneAnimation', 77, 73, 'S18: animation graphic signature'),
      (0xA7, 'ESceneAnimationPlayAndContinue', 78, 78, 'S18: play animation signature'),
      (0xB1, 'ESceneBackgroundFade', 79, None, ''),
      (0xD9, 'ESceneTextSomething', 80, None, 'S15 name says purpose unknown'),
      (0xDB, 'ESceneTextShadow', 81, 102, 'S18: $DB sets shadows')]
for code, sym, sl, ml, note in SC:
    ev = ([SH + str(sl)] if sl else []) + ([MWC + str(ml)] if ml else [])
    t('scene-command', '0x%02X' % code, sym or "'>' (unknown)", ' ; '.join(ev), note)

ANI = [("'AN'", 'EAniHeader', 37, 215, 'S18: animation sequence signature'), ("'11'", 'E11AniHeader', 38, 241, 'S15: Background/start image; S18: $3131 rle image'),
       ("'1L'", 'E1LAniHeader', 39, 242, "S18: $4c31 other compression (S18 writes it as 'L1' little-endian)"), ('0x0000', 'E00AniHeader', 40, None, ''),
       ("'PB'", 'EPBAniHeader', 41, None, ''), ("'FF'", 'EFullFrameAniHeader', 42, 243, "S15: Floodfill?; S18: $4646 leave as is"),
       ("'RN'", 'ERNAniHeader', 43, None, ''), ("'RB'", 'ERBAniHeader', 44, None, ''), ("'RC'", 'ERCAniHeader', 45, None, ''),
       ("'RL'", 'ERLAniHeader', 46, None, ''), ("'RR'", 'EReverseAniHeader', 47, None, 'S15: Reverse animation when end found'),
       ("'_E'", 'EEndAniHeader', 48, 226, 'S15: End of animation'), ("']['", 'ECompactedAniHeader', 49, None, 'S15: Full screen animation frame, does not clear the screen first'),
       ("'MX'", 'EMXAniHeader', 50, None, ''), ("'ST'", 'ESoundTagAniHeader', 51, None, 'S15: Sound tag'),
       ("'SL'", 'ESoundListAniHeader', 52, None, 'S15: Sound list'), ("'PL'", 'EPlayListAniHeader', 53, 218, 'S15: Playlist; S18: palette signature PL')]
for key, sym, sl, ml, note in ANI:
    ev = [SH + str(sl)] + ([MWC + str(ml)] if ml else [])
    t('scene-ani-header', key, sym, ' ; '.join(ev), ('word = first char | second char << 8 (MAKE_0SC_HEADER)' + ('; ' + note if note else '')))

# ---------------------------------------------------------------- RLE codes
RW = 'S18:Jazz_Jackrabbit_RLE_compression.txt:'
FC = 'S15:src/io/file.cpp:'
t('rle-code', '0x00', 'copy one byte and end', '%s27 ; %s447 ; S16:jazzed_editor/raw/codecs.py:108' % (RW, FC), 'S18: a 0-byte copies a single byte and ends the decompression; all blocks are expected to end this way (S16 encoder emits it)')
t('rle-code', '0x01-0x7F', 'copy n literal bytes', '%s28 ; %s442' % (RW, FC), 'n = code & 0x7F; S15 stops early when the copy would reach the target length')
t('rle-code', '0x81-0xFF', 'repeat next byte n times', '%s25 ; %s435' % (RW, FC), 'n = code & 0x7F')
t('rle-code', '0x80', 'zero-length repeat (error)', RW + '32', 'S18: always an error in the data; in-game it ends decompression like a 0-copy')

# ---------------------------------------------------------------- PSM (new format) chunk ids / order opcodes / effects
PS = 'S18:ProTracker_Studio_Module.txt:'
for key, line, term in [('PSM ', 42, 'file signature'), ('FILE', 44, 'start of file info'), ('TITL', 52, 'title'),
                        ('SDFT', 60, 'song info (MAINSONG)'), ('PBOD', 69, 'pattern body'), ('SONG', 166, 'song structure'),
                        ('DATE', 177, 'date YYMMDD'), ('OPLH', 188, 'order list (pattern placement)'), ('PATT', 210, 'pattern list'),
                        ('DSAM', 220, 'sample list'), ('DSMP', 236, 'sample')]:
    t('psm-chunk', key, term, PS + str(line), 'PSM new format (S18 says used by Jazz Jackrabbit)')
for code, line, term in [(0x00, 193, 'End'), (0x01, 194, 'Order list item'), (0x02, 195, 'Play Range'), (0x03, 196, 'Jump Loop'),
                         (0x04, 197, 'Jump Line'), (0x05, 198, 'Channel Flip'), (0x06, 199, 'Transpose'), (0x07, 200, 'set speed'),
                         (0x08, 201, 'set tempo'), (0x0C, 202, 'Sample map table'), (0x0D, 203, 'Channel panning index'), (0x0E, 204, 'Channel volume index')]:
    t('psm-order-opcode', '0x%02X' % code, term, PS + str(line), 'OPLH chunk opcode (S18)')
for code, line, term in [(0x01, 106, 'fine volslide up'), (0x02, 107, 'volslide up'), (0x03, 108, 'fine volslide down'), (0x04, 109, 'volslide down'),
                         (0x0B, 112, 'fine porta up'), (0x0C, 113, 'porta up'), (0x0D, 114, 'fine porta down'), (0x0E, 115, 'porta down'),
                         (0x0F, 116, 'portamento'), (0x10, 117, 'glissando control'), (0x11, 118, 'tone porta + volslide up'),
                         (0x12, 119, 'tone porta + volslide down'), (0x15, 122, 'vibrato'), (0x16, 123, 'vibrato waveform'),
                         (0x17, 124, 'vibrato + volslide up'), (0x18, 125, 'vibrato + volslide down'), (0x1F, 128, 'tremolo'),
                         (0x20, 129, 'tremolo waveform'), (0x29, 132, 'offset'), (0x2A, 133, 'retrigger'), (0x2B, 134, 'note cut'),
                         (0x2C, 135, 'note delay'), (0x33, 138, 'position jump'), (0x34, 139, 'break to row'), (0x35, 147, 'pattern loop'),
                         (0x36, 148, 'pattern delay'), (0x3D, 151, 'set speed'), (0x3E, 152, 'set tempo'), (0x47, 155, 'arpeggio'),
                         (0x48, 156, 'set finetune'), (0x49, 157, 'set balance')]:
    t('psm-effect', '0x%02X' % code, term, PS + str(line), 'PSM new-format effect code with S3M equivalent per S18 (S18 itself cautions on correctness)')

# ---------------------------------------------------------------- write
out = os.path.join(ROOT, 'kb', 'import', 'comm_terms.csv')
seen = set()
for r in rows:
    k = (r['domain'], r['key'])
    assert k not in seen, k
    seen.add(k)
with open(out, 'w', newline='', encoding='utf-8') as f:
    w = csv.DictWriter(f, fieldnames=['domain', 'key', 'term', 'tier', 'evidence', 'link', 'note'], lineterminator='\n')
    w.writeheader()
    w.writerows(rows)
import collections
c = collections.Counter(r['domain'] for r in rows)
print(len(rows), dict(c))
