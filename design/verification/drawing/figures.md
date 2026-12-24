# Drawing only what has changed, and tests that a busy computer cannot upset

## What was wasteful

The game drew the whole window sixty times a second, also when nothing in it moved.
Hiding one part of the world after the other showed no single shader or layer that
costs much more than the rest: the ground and the scenery are the picture. So what counts is
how often it is drawn. These asked for a new picture in every step for nothing:

- the view (`Camera2D` sets it in every frame),
- the light of the Hollow, even in town, and the signs of the familiar's lesson,
- the resting player, familiar and people, whose animations have one picture,
- the start menu's fireflies and the pictures in a battle.

These asked for one although nobody could see them: creatures far away, the stove in the
clinic, the guardian in the Hollow and the turning wheel of the mill.

## Pictures drawn while the player stands still

Of 600 frames, ten seconds. `tests/tools/capture_drawing.gd ... count`; other work of
the computer does not change these.

| Scene | Window | before | after |
| --- | --- | --- | --- |
| start menu | 640 x 360 | 599 | 101 |
| town | 640 x 360 | 600 | 0 |
| Fernwood | 640 x 360 | 600 | 56 |
| Hollow | 640 x 360 | 600 | 310 |
| pause menu | 640 x 360 | 600 | 0 |
| start menu | 1280 x 720 | 599 | 100 |
| town | 1280 x 720 | 600 | 465 |
| Fernwood | 1280 x 720 | 600 | 266 |
| Hollow | 1280 x 720 | 600 | 446 |
| pause menu | 1280 x 720 | 600 | 0 |

What is left are creatures that walk about in view or right beside it. The larger window
shows more of the world, so from town it reaches the first of them.

## Processor seconds for each minute of play

The exported web build in Chrome without a graphics card, `tests/tools/measure_web.py`,
15 seconds for each figure, before and after directly one after the other. The computer
was very busy with other work, on six shared cores: the game before could draw only 8 to 18
pictures a second instead of 60, so on a free computer the difference should be larger. One
figure can be a third off and more; the count above is the reliable one. These were measured
before the last step, which leaves alone what is just outside the view, too.

| Scene | Window | before | after | pictures a second before | after |
| --- | --- | --- | --- | --- | --- |
| town | 640 x 360 | 80 | 13 | 16 | 1 |
| town, walking | 640 x 360 | 91 | 88 | 18 | 17 |
| fernwood | 640 x 360 | 84 | 45 | 14 | 8 |
| hollow | 640 x 360 | 39 | 34 | 8 | 6 |
| start menu | 640 x 360 | 37 | 28 | 16 | 10 |
| pause menu | 640 x 360 | 41 | 8 | 9 | 0 |
| town | 1280 x 720 | 45 | 53 | 8 | 7 |
| town, walking | 1280 x 720 | 49 | 58 | 8 | 8 |
| fernwood | 1280 x 720 | 158 | 37 | 12 | 5 |
| hollow | 1280 x 720 | 86 | 66 | 8 | 8 |
| start menu | 1280 x 720 | 56 | 59 | 9 | 9 |
| pause menu | 1280 x 720 | 44 | 7 | 8 | 0 |

Walking costs what it did, because then every picture is a new one.

## The same pictures

`tests/tools/capture_drawing.gd` plays the same minute before and after and notes a
checksum of every picture. In town, Fernwood, the Hollow (dark and lit), the clinic, the
pause menu and a battle all 2720 pictures are equal in every pixel, at 640 x 360 and at
1280 x 720. The pairs in this folder are some of them.

Only the start menu differs: its fireflies now take ten steps a second. In 50 of
60 pictures at most 48 of 230,400 pixels differ (153 of 921,600 in the larger window).

## Tests on a busy computer

Real load failed too seldom to measure: on two or three cores with other work,
`test_clinic_inside` failed in 1 of 4 runs and then in 0 of 20, `test_familiar` in 1 of 20.
So one frame in twenty slept for 30 to 250 ms instead. The tests then failed with the
same messages, only more often. "Before" is the state before the steady clock.

| Test | failed before | failed after |
| --- | --- | --- |
| `test_clinic_inside` | 7 of 20 | 0 of 20 |
| `test_familiar` | 4 of 20 | 0 of 20 |
| `test_clinic` | 0 of 20 | 0 of 20 |
| `test_pool` | 0 of 20 | 0 of 20 |

After the change alone, 20 runs each and no failure: `test_view`, `test_item_use`,
`test_drawing`, `test_wild_creatures`, and, with three sleeping frames in a hundred,
`test_controls`, `test_lettering`, `test_closing`, `test_water_decision`,
`test_world_features`, `test_party_screen`, `test_battle_look` and `test_battle_screen`.
The other tests have the same clock and were not repeated 20 times.
`test_clinic_inside` and `test_familiar` were repeated once more at the end, on top of the
newest main: again 0 of 20 each.

After the last merge of the main branch the pictures at 640 x 360 were compared once more
with that main: again all 2720 in play are equal.
