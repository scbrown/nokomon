# The familiar learns to glide

The lesson and all three gaps, in the running game at 1280 x 720.

![One flight over the cleft in the evening, and the way over the line](flight.gif)

| Picture | What it shows |
| --- | --- |
| [1](1-bank-without.png), [2](2-pit-without.png), [3](3-cleft-without.png) | The three gaps for somebody whose familiar has not learned it: the rod says what is missing |
| [4](4-the-birds-wait.png), [5](5-too-early.png) | The old Galewit and its young wait on the railway bank. Too early, the familiar rolls down through the grass |
| [6](6-the-grass-bows.png), [7](7-it-carries.png) | The grass bows, and the gust carries it |
| [8](8-learned.png), [9](9-they-fly-off.png) | It is explained, once, and the birds fly off |
| [10](10-bank-with.png), [11](11-bank-the-line-goes-over.png), [12](12-bank-on-the-line.png), [13](13-bank-over.png) | Over the railway bank |
| [14](14-pit-with.png), [15](15-pit-the-line-goes-over.png), [16](16-pit-on-the-line.png) | Over the sand pit |
| [17](17-the-shelf.png), [18](18-down-the-sand.png) | The shelf with the birds, and the way back down |
| [19](19-cleft-by-day.png), [20](20-cleft-the-air-goes-down.png), [21](21-cleft-where-it-stood.png) | The cleft by day: leaves are drawn in, the familiar turns round, and nobody has moved |
| [22](22-cleft-in-the-evening-from-the-path.png), [23](23-cleft-in-the-evening.png) | In the evening glowing spores rise, which can be seen from the path |
| [24](24-cleft-the-line-goes-over.png), [25](25-cleft-on-the-line.png), [26](26-the-valley-from-above.png) | Over the cleft, and the stone on the ledge |
| [27](27-party-screen.png), [28](28-journal.png) | The party screen and the Field Journal afterwards |
| [29](29-upright-the-lesson.png), [30](30-upright-bank.png), [31](31-upright-pit.png), [32](32-upright-cleft.png) | The same in an upright window |

Taken with, for each of the parts `before`, `lesson`, `bank`, `sand`, `cleft`, `looks` and `upright`,

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_gliding.gd -- <folder> <part> [frames folder]

The rules and the reasons for them are in `docs/book/src/making/skills.md`.
`tests/test_gliding.gd` plays the same with a temporary save, with keys, a gamepad and touch,
and looks for a way back on foot from everywhere.
