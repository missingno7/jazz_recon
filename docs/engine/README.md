# Engine notes (index)

Short pages on the parts of the original game that `src/` alone does not make obvious: algorithms, units and
coordinate systems, state machines, update order, invariants and historical quirks. The source is the authority;
these pages do not repeat it.

| Page | Covers | Units |
|---|---|---|
| [player.md](player.md) | main loop and update order, timing, player physics, input, camera | Game Clock Snapshot Panel |
| [exactness.md](exactness.md) | for exact reimplementation: clocks, arithmetic rules, random numbers, state carried between levels, MACRO.n replay, open points | all |
| [symmap.md](symmap.md) | original addresses of every variable, field and routine (tools/symmap.py); finding them in a running game | all |
| [actors.md](actors.md) | level events, live actors, movement kinds, bosses, pickups' effects | Actors |
| [shots.md](shots.md) | shots, effects, sparks, sprite compilation and drawing | ShotFx Anims SprComp U6A |
| [world.md](world.md) | level files, tiles, collision, palettes, scrolling and rendering | Loader Backgrnd Vga |
| [bonus.md](bonus.md) | bonus stage | Bonus |
| [ui.md](ui.md) | menus, configuration, saves, demos, scenes, fonts, keyboard and joystick | Menus Approach InGame Scenes Keyboard MacroJoy |
| [visual.md](visual.md) | what the visual effects compute: fades, plasma and snow, cross-fades, scenes, approach screen, asset pixels, palette animation | Menus Approach Scenes Vga Backgrnd Loader SprComp |
| [sound.md](sound.md) | sound drivers, music, effects, PC speaker; video mode switch | MASI Audio VMode DrvLoad |

Start with player.md (units, timing, order of one frame); the other pages use its terms. The Pascal arithmetic conventions
(`div` and `mod` truncate toward 0, `shr` is logical, Byte and ShortInt fields wrap) are in exactness.md section 2.
