# Engine notes (index)

Short pages on the parts of the original game that `src/` alone does not make obvious: algorithms, units and
coordinate systems, state machines, update order, invariants and historical quirks. The source is the authority;
these pages do not repeat it.

| Page | Covers | Units |
|---|---|---|
| [player.md](player.md) | main loop and update order, timing, player physics, input, camera | U5 U1C U1B U4C |
| [exactness.md](exactness.md) | for exact reimplementation: clocks, arithmetic rules, random numbers, state carried between levels, MACRO.n replay, open points | all |
| [symmap.md](symmap.md) | original addresses of every variable, field and routine (tools/symmap.py); finding them in a running game | all |
| [actors.md](actors.md) | level events, live actors, movement kinds, bosses, pickups' effects | U8 |
| [shots.md](shots.md) | shots, effects, sparks, sprite compilation and drawing | U9 U4D U4A U6A |
| [world.md](world.md) | level files, tiles, collision, palettes, scrolling and rendering | U1A U6_0994 U6_2CB1 |
| [bonus.md](bonus.md) | bonus stage | U3 |
| [ui.md](ui.md) | menus, configuration, saves, demos, scenes, fonts, keyboard and joystick | U2 U4 U4B U7A U7_3530 U7_38A2 |
| [visual.md](visual.md) | what the visual effects compute: fades, plasma and snow, cross-fades, scenes, approach screen, asset pixels, palette animation | U2 U4 U7A U6_2CB1 U6_0994 U1A U4A |
| [sound.md](sound.md) | sound drivers, music, effects, PC speaker; video mode switch | MASI U6B U7B U4E |

Start with player.md (units, timing, order of one frame); the other pages use its terms. The Pascal arithmetic conventions
(`div` and `mod` truncate toward 0, `shr` is logical, Byte and ShortInt fields wrap) are in exactness.md section 2.
