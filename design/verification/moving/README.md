# The familiar moves what lies in the way

One run through the lesson and past the four things that can be moved, in the running game at
1280 x 720.

| Picture | What it shows |
| --- | --- |
| [0](0-before.png), [1](1-from-the-first-minutes.png) | The path out of town before this change, and now: the boulder in the only gap, with nests behind it |
| [2](2-too-heavy.png) | Without the familiar's glow nobody is there, and the boulder is too heavy |
| [3](3-somebody-leans-on-it.png) | Later a Mossbarrow leans on it, with three birds asleep on its back |
| [4](4-the-birds-are-up.png) | Whoever pushes while it rests wakes them |
| [5](5-together.png), [6](6-the-wrong-side.png), [7](7-the-right-side.png), [8](8-all-three.png) | At the same time and from the same side. The familiar looks on, pushes from the wrong side, and then from the right one |
| [9](9-learned.png), [10](10-the-way-is-open.png), [11](11-somebody-on-the-hat.png) | It is explained, once. The birds go home, and one sits down on whoever stands still |
| [12](12-the-dead-tree.png), [13](13-leaning-on-it.png) | A dead tree in the south of the Hollow |
| [14](14-light-in-the-hollow.png), [15](15-four-days-later.png), [16](16-the-moon-comes-in.png) | Light where it stood, what grows in it, and the same place at night |
| [17](17-a-stone-in-the-ditch.png), [18](18-out-with-it.png), [19](19-the-water-remembers.png), [20](20-frogs-in-the-evening.png) | The ditch at the farms: a stone, mud below it, the first wave, and frogs |
| [21](21-the-log-on-the-path.png), [22](22-better-left.png), [23](23-three-days-later.png) | The log with small Mosslings in its moss. The first answer leaves it there, and they grow |
| [24](24-only-a-straight-path.png) | What is left of it when somebody pushes all the same |
| [25](25-party-screen.png), [26](26-journal.png), [27](27-journal-decisions.png) | The party screen and the Field Journal afterwards |
| [28](28-upright-together.png), [29](29-party-screen-upright.png) | The boulder and the party screen in an upright window |

Taken with, for each of the parts `first`, `lesson`, `tree`, `ditch`, `log`, `broken`, `looks`
and `upright`,

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_moving.gd -- <folder> <part>

## What the fifth mark costs

Each mark used to double the exported pictures of the familiar. Now each is one sheet that is
laid over the plain one when a look is first needed. The Web pack was measured with
`--export-pack`, the texture memory after the start with every skill learned.

| | Web `.pck` | Texture memory |
| --- | --- | --- |
| 16 looks exported, before | 3,311,196 bytes | 14,505 KB |
| 32 looks exported | 3,625,804 bytes | 17,433 KB |
| 32 looks from five marks | 3,099,220 bytes | 12,664 KB |

Gliding came to the same way of drawing at the same time, so there are 64 looks from six marks now.
The sixteen looks that existed before were compared with the new ones: no pixel is different.
Putting one together takes about 7 ms, once.

The rules and the reasons for them are in `docs/design/mechanics.md`.
`tests/test_moving.gd` plays the same with a temporary save and restarts between.
