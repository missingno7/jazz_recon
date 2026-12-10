# Reference runs

What the original v1.3 game does, pass by pass, while it plays a fixed input. Another engine that plays the same input can be checked
against it (section "Comparing"). Made by `tools/refrun.py` with the
pinned JAZZ.EXE in DOSBox-X; no game data is in here.

`wNNlM` = level M of world NN (worlds 0-41 with the CD's files, 50-52 with Holiday Hare 1994's); `bonusNNN` = bonus map NNN. There is one for each of
the 78 levels and for bonus maps 0, 3, 7, 12 and 28, some 60 to 80 seconds of play each. A name with an ending is one situation:

| Run | Shows |
|---|---|
| `bonus000_demo1`, `w00l0_demo2`, `w01l0_demo3`, `w00l1_demo4` | **the game's own demos**, MACRO.1 to .4 of the CD: real play by a person. The first wins a bonus stage; the best tests of all |
| `w00l1_demo4easy` | MACRO.4 on Easy, as it was recorded; on Normal, as v1.3 plays it, it goes astray (the original does so too) |
| `w50l0_hard`, `w01l0_turbo` | difficulty Hard (2) and Turbo (3) |
| `w13l0_sidemover`, `w05l1_updown`, `w02l0_pendulum`, `w07l0_jumper`, `w14l0_floater`, `w09l0_drop` | the hero carried by a platform of that kind, with jumps off and on |
| `w00l0_bridge` | standing, walking and jumping on a bridge |
| `bonus012_pad`, `bonus012_soft`, `bonus012_turn` | bonus floor classes 4, 3 and 5 (jump pad, soft floor, turntable) |

Bosses are in the plain runs of worlds 19-23 and 39-41, level ends in those of w07l0, w12l1, w13l0, w16l1, w21l0, w30l1, w33l0, w34l0, w34l1 and w52l0,
the airboard in w00l2 and w17, the bird in w38l0, the shield in w32l1. A run is two files:

- `.json`: world, level or bonus map, `difficulty` (0 Easy to 3 Turbo; Normal, 1, where absent; the game plays demos on Normal only, so for the others the variable
  was set while the level loaded; Turbo changes the rules, not the 59.7 Hz), the input (`macro`, or `file`: one of the game's demo files, not kept here), the number of rows, the first and the last pass and those not
  seen. `start` (if not null) is the tile at which the hero starts in place of the one in the file: the level file's start position, or a bonus map's
  StartTileX/Y.
- `.csv.gz`: one row per pass.

## The input

A demo macro as MACRO.n holds it ([exactness.md](../../docs/engine/exactness.md) section 5); one sample lasts 4 passes. In `macro` a word is keys + number
of samples: `L R U D` directions, `J` jump, `F` fire, `W` next weapon, `.` nothing, `E` end. `RJ12` = right and jump for 12 samples.

To reproduce a run, an engine must start like the game does in demo mode: the run's difficulty, a new player (`ResetPlayer`), and
**"left" held in pass 0 only** (the game polls a joystick that is not there). `RandSeed` is `$F2DB0F9D` when the level's first actors are started
(`InitTileWindow`: what the snow of the December menu left) and 0 from pass 0 on; the former only decides the animation step (`frame` in `Actors`)
that those actors start with. The menu's colour animation option is off, which play does not notice. `MacroPos` is the sample in use; it stands still while the hero is thrown back or
dying. The input is the same on every run, so most runs end with the hero stuck, dead or wandering somewhere; they are not walk-throughs.

## The rows

`GameTick` = t is the state after t passes (the first pass is number 0). Columns are named after the variables of `src/` (Globals, Bonus), in the game's units:
`PlayerX`, `PlayerY` and the scroll are in pixels, `BossEnergy` etc. as they stand. Booleans are 0 and 1. `RandSeed` is the 32-bit seed *after* the pass:
if it differs, a random number was drawn too often or too rarely. Four columns hold lists:

| Column | Content |
|---|---|
| `Ammo` | the eight entries of `WeaponAmmo` |
| `Actors` | one `slot:kind:EventNo:x:y:hitpoints:facing:frame` per used slot (kind = `IntelType`; x in columns of 4 px, y in px; frame = `AnimFrame`) |
| `Shots` | one `slot:x:y:vx:vy:sprite:tag` per used slot of `ShotTab` |

A row is taken when the pass is complete and kept only when two separate runs of the game showed exactly the same. Rows 0 to 3 (level start) are always
missing, of the others at most 1 in 400, where the reader came too late; `not_seen` in the `.json` lists them. Runs with a name ending have
some more columns (`OnPlatform`, `PlatformActor`, ...). `TimeLeft` is left out on purpose: the clock follows real time, not passes. The values are read with the
address and Pascal type of the variable (research/data/symmap.json).

## Comparing

`python tools/refrun.py compare REF.csv.gz OTHER.csv[.gz] [--columns A,B] [--passes FROM-TO]`, where OTHER is the other engine's table: one row per pass, a
`GameTick` column and any of the columns above.

| Exit code | Meaning |
|---|---|
| 0 SAME | every asked column agrees in every pass of the reference |
| 1 DIFFERENT | a value differs; the first such pass is printed |
| 2 INCOMPLETE | nothing differs, but OTHER lacks columns or passes that the reference has: not a success. They are listed |

A pass that was not seen in the original is reported apart and is no fault of the tested engine. A column that another engine cannot supply has to be left out
by name, with `--columns`; the report then says what was not asked for.

`python tools/refrun.py macro NAME FILE` writes the input of a run as a MACRO.n file, for an engine that can play those. `recheck NAME` plays a run again in the
original and corrects its rows.
