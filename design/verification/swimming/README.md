# The familiar learns to swim

One run through the lesson, the way across and what lies there, in the running game at 1280 x 720.

| Picture | What it shows |
| --- | --- |
| [0](0-the-track-out-of-town.png), [1](1-the-ice-pond.png) | The track of the ice sledges leaves the town in the south and ends at the pond |
| [2](2-nobody-over-there.png) | Without the line nobody gets across, and the game says so |
| [3](3-the-reeds-have-eyes.png), [4](4-room-on-its-head.png), [5](5-it-paddles.png) | The player stands still. The old Mirewarden comes, takes the familiar out and sinks |
| [6](6-learned.png) | It is explained, once |
| [7](7-the-line-goes-over.png), [8](8-around-the-post.png), [9](9-pulling-over.png) | The familiar takes the line over, and the player pulls the raft across |
| [10](10-the-stone-in-the-water.png), [11](11-who-took-them-over.png) | The stone of the old route |
| [12](12-where-they-waited.png), [16](16-rain-in-the-hollows.png) | The hollows in the bank by day, and in the rain, when there are two more |
| [13](13-it-swims-beside.png) | On the way back the familiar swims beside the raft |
| [14](14-in-the-evening.png), [15](15-at-night.png) | Somebody small is taken over in the evening, and the pond at night |
| [17](17-party-screen.png), [18](18-journal.png) | The party screen and the Field Journal afterwards |
| [19](19-upright-the-line.png), [20](20-upright-the-stone.png), [21](21-upright-evening.png) | The same in an upright window |

Taken with, for each of the parts `lesson`, `across`, `evening`, `rain`, `looks` and `upright`,

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_swimming.gd -- <folder> <part>

The rules and the reasons for them are in `docs/book/src/making/skills.md`.
`tests/test_swimming.gd` plays the same with a temporary save, with restarts between, after both
answers of the sluice, and `tests/play/play_story.py --way water` plays it from a new game
with keys alone.
