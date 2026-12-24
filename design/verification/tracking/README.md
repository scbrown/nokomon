# The familiar learns to follow a track

One run through the lesson, a track and what lies at its end, in the running game at 1280 x 720.
[tracking.mp4](tracking.mp4) shows the way and the clearing in motion.

| Picture | What it shows |
| --- | --- |
| [0](0-steps-in-the-moss.png) | The moss keeps the steps of the player |
| [1](1-somebody-reads-them.png), [2](2-reading-along.png) | The player stands still. A Mossling goes from print to print, and the familiar puts its nose down as well |
| [3](3-learned.png) | It is explained, once |
| [4](4-prints-in-the-morning.png) | In the morning, prints of the night before the Hollow |
| [5](5-nose-down.png), [6](6-it-waits.png), [7](7-along-the-path.png) | The familiar has the scent, waits for the player and goes on along the path |
| [8](8-a-way-through.png), [9](9-the-gap.png) | The prints end at the bushes, and it finds the way through |
| [10](10-behind-the-leaves.png), [11](11-an-ear-moves.png) | Behind them somebody sleeps. Steps are loud there |
| [12](12-somebody-small.png), [13](13-asleep.png), [14](14-in-the-evening.png) | Whoever stands still long enough sees who else sleeps there |
| [15](15-too-loud.png) | Whoever runs finds an empty nest |
| [16](16-journal-kilnvole.png), [16](16-journal-mossling.png) | What the Field Journal says afterwards |
| [17](17-others-walk-too.png), [18](18-water-in-the-prints.png) | The tracks of others, and in the rain |
| [19](19-party-screen.png) | The adaptation on the party screen |
| [20](20-upright-gap.png), [21](21-upright-too-loud.png), [22](22-upright-asleep.png), [journal](16-journal-kilnvole-upright.png) | The same in an upright window |

Taken with, for each of the parts `lesson`, `way`, `clearing`, `journal`, `upright` and `others`,

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_tracking.gd -- <folder> <part> [frames folder]

The rules and the reasons for them are in `docs/book/src/making/skills.md`.
`tests/test_tracking.gd` plays the same with a temporary save, with a restart between, and
`tests/play/play_story.py --way tracks` plays it from a new game with keys alone.
