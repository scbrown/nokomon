# Poses and weight in battle

All pictures are from the running game at 640 x 360, taken with
`tests/tools/capture_battle_poses.gd`. Each row is one creature or case and is read from
left to right. The cards are left out.

![Two turns: Brackenewt strikes, then Ampust is called and is hit](turn.gif)

## Every creature strikes and is hit

Winding up, at the end of the dash, the blow, on the way back, the other one winding up,
being hit, pushed back.

![Mossling, Cindervole, Gloamoth, Brackenewt and Ampust](strikes-and-is-hit-1.png)
![Mossbarrow, Kilnvole, Mirewarden, Antlermoth and Srmimilghel](strikes-and-is-hit-2.png)
![Sparchin, Levinback, Lambcap, Ringram, Galewit and Frazel](strikes-and-is-hit-3.png)

The five creatures of the farmland each have their own way. Sparchin rolls at the other
one as a ball, Levinback charges with its quills alight, Lambcap butts with its cap,
Ringram lowers its horns and Galewit dives. Frazel, tall and thin at rest, strikes as one
long line.

Ampust and Srmimilghel are the pictures that were always there. The game squashes them,
stretches them and leans them over their feet by leaving out, repeating and moving
whole pixels. `tests/test_battle_poses.gd` checks that no pixel in a pose has a color
that the picture does not have.

What they wear goes with them:

![Ampust, Srmimilghel and Brackenewt with a bowler hat and a scarf](dressed.png)

On both sides, each creature of the farmland, and Frazel, against another one of its kind:

![Sparchin, Levinback, Lambcap, Ringram, Galewit and Frazel, both sides in a bowler hat and a scarf](dressed-on-both-sides.png)

## Every creature uses its Instinct and is spent

![The first five](instinct-and-spent-1.png)
![The next five](instinct-and-spent-2.png)
![The five of the farmland, and Frazel](instinct-and-spent-3.png)

Sparchin and Levinback set every quill on end, Lambcap puffs up its fleece, a third
mushroom comes up on Ringram's back, Galewit trails a wing that is quite sound, and Frazel
breathes frost along the ground.

## How well a hit works

From the top: at 2x, a usual hit, at half, and at 2x with shaking and flashes turned off.

![A ring of rays, nothing, a small arc with chips, and rays without light](strong-usual-weak-calm.png)

## Coming in

A friend leaps to where its brass tag lands, on both sides. A wild creature leaps out of
the wild. The guardian falls heavily.

![Ampust, Corin's Gloamoth, a wild Mossling and Antlermoth](arrivals.png)

## The setting

![The pause menu with the option Shaking and Flashes](setting.png)

## The time of a turn

Seconds from the choice until the player can choose again, measured with
`tests/tools/measure_turns.gd` at 60 frames a second and without pressing a key. All
creatures are at level 8. "Before" is the same script on the version before this change.

| Turn | Before | Now |
| --- | --- | --- |
| ampust strikes | 6.52 | 6.28 |
| srmimilghel strikes | 5.75 | 5.50 |
| mossling strikes | 8.23 | 8.00 |
| cindervole strikes | 5.67 | 5.43 |
| gloamoth strikes | 8.35 | 8.10 |
| brackenewt strikes | 5.93 | 5.70 |
| mossbarrow strikes | 8.30 | 8.07 |
| kilnvole strikes | 5.65 | 5.42 |
| mirewarden strikes | 5.93 | 5.70 |
| antlermoth strikes | 5.97 | 5.72 |
| ampust uses its Instinct | 5.80 | 5.43 |
| srmimilghel uses its Instinct | 6.05 | 5.70 |
| mossling uses its Instinct | 7.12 | 6.97 |
| cindervole uses its Instinct | 5.78 | 5.42 |
| gloamoth uses its Instinct | 3.95 | 3.92 |
| brackenewt uses its Instinct | 5.67 | 5.52 |
| mossbarrow uses its Instinct | 7.13 | 6.97 |
| kilnvole uses its Instinct | 5.70 | 5.35 |
| mirewarden uses its Instinct | 5.08 | 4.93 |
| antlermoth uses its Instinct | 6.93 | 6.82 |
| a hit that works very well | 5.43 | 5.08 |
| a hit that does not do much | 6.28 | 5.93 |
| a switch | 4.80 | 4.57 |
| a hit that ends the battle | 4.58 | 4.47 |
| together | 146.62 | 140.98 |

A press of a key ends the present event at once, and holding it still plays everything six
times as fast. `tests/test_battle_weight.gd` compares each kind of event with its time
before.
