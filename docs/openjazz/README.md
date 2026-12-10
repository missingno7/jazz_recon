# OpenJazz versus the original

A checklist for an accuracy-focused OpenJazz fork: where OpenJazz (commit a1626f4edd, 2026-09-01) behaves differently from
the DOS game (v1.3, Holiday Hare 1994), and what the original does instead. OpenJazz itself is not changed here.

| Page | Covers |
|---|---|
| [player.md](player.md) | running, jumping, collision, springs, wind, water, airboard, bird, being hurt, weapons, shots |
| [actors.md](actors.md) | enemies, movement kinds, bosses, platforms, bridges, pickups, the event record byte by byte |
| [level.md](level.md) | end-of-level tally, time, level file, palettes, sky, water, drawing, camera, status bar, sound |
| [bonus.md](bonus.md) | the bonus stage |
| [shell.md](shell.md) | menus, episodes, saves, demos, scenes, planet approach, keys, cheats |
| [issues.md](issues.md) | OpenJazz's own issue list, answered from the source |

**Grades**: 1 = changes play, 2 = seen or heard, 3 = data fields or rare. The right-hand column names the routine in `src/`
(`Game.PlayLevel` = `src/GAME.PAS`). Each page ends with what is confirmed equal and what is unsure.

**How far to trust it**: every row comes from reading both programs' code (and, where said, the level files). OpenJazz was
not run for it; of the original, bosses, springs, wind, water, ice, moving platforms, weapons and the end of a level were.
The claims listed below were checked a second time, as was a sample of the others; heights and distances worked out from code are the least certain. Tile counts cover all levels of v1.3: episodes 1-6, A-C (CD) and
Holiday Hare 1994. A difference may also be a v1.3 change that OpenJazz, made for all versions, never saw.

**To test a fork**: [research/reference_runs](../../research/reference_runs/README.md) holds what the original did pass by pass in every level, to be
compared with the fork's own state. Many rows here are also confirmed by running the original (marked RUN in the engine notes).

## Before anything else: the step

Most differences in timing go away with two decisions, and no exact comparison is possible without them:

1. **One simulation step = one original pass (1/59.7 s), whole numbers only.** OpenJazz steps at 60 Hz but times many things in
   milliseconds (reactions, animations, shooting, flashes). The original counts passes. A row that says "32 ms instead of 16.75 ms"
   (enemy firing, every animation) is a pass that was taken for two.
2. **The order inside a pass** is the order of `Game.PlayLevel`; see [exactness.md](../engine/exactness.md) section 1, which also covers
   the random numbers, 16-bit arithmetic and `FrameParity`.

## Small fixes with a large effect

Constants, conditions or a few lines each.

| What | OpenJazz | Original | Page |
|---|---|---|---|
| Enemy firing, animations | `* 32` ms per unit | 1 pass (16.75 ms) per unit | actors 1 |
| Rapid fire, 1st / 2nd / 3rd pickup | a shot per 1 / 0.5 / 0.33 s | per 16 / 15 / 14 passes (0.27 s and less), down to 7 | player 9 |
| Boss hit points | as in the file | + 20 / 30 / 40 on Normal / Hard / Turbo | actors 6 |
| Touching a boss with a shield | kills it and ends the level | an ordinary hit | actors 2, player 7 |
| Which protection goes first | shield, then bird | bird, then shield | player 7 |
| Safe time after a hit | 1 s | 120 passes (2 s), also after a death or warp | player 7 |
| Invincibility, fast feet | 10 s, 25 s | event byte 22 (`Par16`) in seconds: 15 or 20, and 20 | player 1, 7 |
| Enemy immunity after a hit | 100 ms | none | actors 2 |
| Empty sprites | a 32 x 32 hit box: invisible things hurt, hidden hands can be shot | no box at all (springs excepted) | actors 2 |
| Spikes | hurt on their solid sides | hurt only through their open cells; the top of a solid one is a floor | player 3 |
| Running against a wall | speed builds up | speed 0 | player 3 |
| Holding jump while rising through a platform | jumps again | no jump while rising | player 2 |
| Springs | 3 px too low, some never work | placed by the left animation's FootOfs | actors 3 |
| TNT | events nearby | every started actor | player 9 |
| Sand timer | + 120 s | + 60 s | level 2 |
| Game over | 3rd death | 4th death, then "continue?" | level 2 |
| Items counted | everything that scores | modifier 11 only | level 1 |
| Enemy totals (3 words) | Easy + Normal, Hard, Turbo | Easy, Normal, Hard + Turbo | level 1 |
| Perfect bonus | never paid | 10000 points for each 100 % | level 1 |
| Water valves | work by touch | 18 of 40 must be shot | actors 5 |
| Path flyers (kind $06) | one path entry per step | one per `MoveDelay` + 1 passes | actors 4 |
| Kinds $0C, $10 | 1.25 px per move | 4 px per move | actors 4 |
| Bonus map | `BONUSMAP.<episode>`, missing for HH94 | a counter: 3 maps per episode, + 1 per win | bonus 1 |
| Sky | first sky palette, 1 entry per 4 px | palettes 1, 2, 1, one entry per 3 px | level 6 |
| Colour rings 132/8 and 224/16 | rotate | do not exist | level 6 |
| Reading saves | 1.6 % of them misread | full 32-bit product in `Random` | shell 2 |
| Demos | a sample per 76 ms, Easy | per 4 passes (67 ms), Medium | shell 3 |
| Default keys | Space jumps, Alt fires | Space fires, Alt jumps | shell 9 |

## Parts to rewrite from our source

Too different to patch; each is a self-contained job. In the order in which they matter:

1. **Hero movement and collision** (`Game.PlayLevel`, `Game.CheckPlayerTiles`): whole-pixel speeds up to 6, falling that speeds up, walls
   tested at two heights, the hit box of the current sprite, ice, springs, wind, water. All of player.md sections 1 to 5.
2. **Actor bookkeeping** (`Game.UpdateTileWindow`, `Actors.UpdateActors`): 48 slots, started when a tile scrolls into a window of 17 x 11 tiles,
   hit points in the slot and not in the map.
3. **Platforms and moving kinds** $1B, $1D, $1E, $1F, $22, $24, $27, $35 and the snake $07.
4. **Bosses** $2C, $2E, $30, $31, $34, $3B, $3E, which in OpenJazz stand still (some shoot), and $3C, with what they throw ($2F, $32, $33, $3D, $3F); and the death scene of all bosses.
5. **Bonus stage**: speeds (OpenJazz walks at half speed), jump pads, bounce-back poles, pickup test, object placement.
6. **Bridges** (`Actors.UpdateBridge`).
7. **Drawing**: actors in front of the foreground, X-ray, mirror and tinting tiles, the water tint.
8. **Sound**: position on the screen, four voices.

## Questions in OpenJazz's comments that our source answers

| OpenJazz asks | Answer |
|---|---|
| two unknown bytes after the jump height | time limit, unused: the difficulty decides |
| "Jazz animation speed" (119) and the byte after it | passes until the bored animation (a word, 375), then the bird's shot type |
| what the 16 extra masks are for | copies of destructible tiles made during play, blocks 240 to 255 |
| ammo type 3 | the level's own weapon; the level file says which shot ("misc anim" 2) |
| level sound 0 | not a sound: 1 = the death fade is red |
| sound 5 | pushing a wall (0 in every level we have) |
| event byte 2, "reflection" | drawn in front of the foreground |
| spring animations "the wrong way round?" | right as they are: 36 right, 37 left |
| the second sky palette | follows the first down the level; they do not alternate |
| does a secret exit skip the end scene? (the "next level is 2" test) | yes, and the tally; no such test exists |
| is there a perfect score with no enemies or items? | no |
| the unknown fields of a save | start x, start y, episode; world count; bonus map; cheat flag (not masked) |
| movement kinds marked "todo" | actors.md section 4; $05 $09 $0A $11 to $14 and $17 have no code in the original either |
| movement 40, 42, 43, 45 | X-ray, mirror, second mirror, tinting tile |

Leave alone: wide screens, multiplayer, several birds and the other extras listed at the end of each page are OpenJazz's own.
