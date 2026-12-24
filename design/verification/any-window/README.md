# Playing in any window

The town, a talk, a battle, the party and the journal, each in five windows: 390 x 800
(an upright phone), 480 x 270, 640 x 360, 1000 x 700 and 1280 x 720. The size is in the
name of each picture. It answers finding 10 of [a first play](../first-play/README.md).

| Pictures | What to look for |
| --- | --- |
| `battle-390x800.png`, [techniques](battle-techniques-390x800.png), [a turn](battle-turn-390x800.png) | The field once, with plain dark above and below it. The commands stand under it, two and two. Before, the backdrop went on upside down with the creatures in it. |
| `party-`, `journal-`, [`satchel-`](satchel-390x800.png), [`name-390x800.png`](name-390x800.png) | What stands side by side in a wide window is one above the other here. The journal has its tabs in two rows. In [the party](party-390x800.png) the chosen friend stands large above its words; at 360 x 640 there is no room for that. |
| `talk-390x800.png` | The portrait stands above the words, so that a line is as wide as the box |
| [`touch/`](touch/town-390x800.png) | With the controls on the screen: the line with the keys stands above them, the notice beside the two bars, and a talk or battle has none of them |
| [`battle-farms-390x800.png`](battle-farms-390x800.png) | A battle at the farms |
| [`battle-night-390x800.png`](battle-night-390x800.png) | The light of the hour, and the bright ground around both creatures where they stand upright |
| `battle-1000x700.png` | Neither wide nor upright: dark above and below the view, no mirror image |

The letters at 390 x 800 have whole pixels: the lowest capital is 7 screen pixels high,
where it was about five with strokes missing. `tests/test_upright.gd` measures every
screen at 390 x 800, 360 x 640, 1170 x 2532 and 700 x 1000: nothing is cut off, covered or
outside the window. It also turns the window in the middle of a battle and of the party.

**480 x 270 is smaller than the game allows itself.** Its own window goes down to
640 x 360, or 360 x 640 upright, but a browser can be smaller. There a pixel of a letter
gets three quarters of a screen pixel, and a letter that is one pixel wide, such as `I`,
can be missing.

Made with

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_upright.gd -- <folder> [390x800 ...] [--touch]

on a virtual screen with software rendering. Not shown by any of this: a real phone.
