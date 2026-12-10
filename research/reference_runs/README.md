# Reference runs

What the original v1.3 game does, pass by pass, while it plays a fixed input. Another engine that plays the same input can be checked
against it: `python tools/refrun.py compare REF.csv.gz OTHER.csv` prints the first pass that differs. Made by `tools/refrun.py` with the
pinned JAZZ.EXE in DOSBox-X; no game data is in here.

`wNNlM` = level M of world NN (worlds 0-41 with the CD's files, 50-52 with Holiday Hare 1994's); `bonusNNN` = bonus map NNN. There is one for each of
the 78 levels and for bonus maps 0, 3, 7, 12 and 28, some 60 to 80 seconds of play each. A run is two files:

- `.json`: world, level or bonus map, the number of rows, and the input (`macro`).
- `.csv.gz`: one row per pass.

## The input

A demo macro as MACRO.n holds it ([exactness.md](../../docs/engine/exactness.md) section 5); one sample lasts 4 passes. In `macro` a word is keys + number
of samples: `L R U D` directions, `J` jump, `F` fire, `W` next weapon, `.` nothing, `E` end. `RJ12` = right and jump for 12 samples.

To reproduce a run, an engine must start like the game does in demo mode: difficulty Normal, a new player (`ResetPlayer`), `RandSeed` 0, and
**"left" held in pass 0 only** (the game polls a joystick that is not there). `MacroPos` is the sample in use; it stands still while the hero is thrown back or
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

Missing rows: rows 0 to 3 always (level start); others, at most 2 in 100, where the reader came too late or two recordings did not agree. A row is
kept only when two separate runs of the game showed exactly the same. `TimeLeft` is left out on purpose: the clock follows real time, not passes.
