# The familiar listens to the very old ones

From the running game at 1280 x 720, with a temporary save. Everybody here is alive and very old,
and nobody says a sentence: what the familiar hears is shown as pictures, with one plain word at the end.

| Picture | What it shows |
| --- | --- |
| [1](1-its-turn.png), [2](2-your-turn.png), [3](3-learned.png) | Antlermoth lowers its crown and lifts it again, and the familiar has learned to leave it time |
| [4](4-offers.png) | From then on the key beside it asks first |
| [5](5-asks.png), [6](6-answers.png) | Where the water went, its crown, snow, and an empty place: a question. The player shows a picture in return, or stays silent |
| [7](7-the-stone.png) | The answer stays, on a stone beside its roots |
| [8](8-the-shell.png), [9](9-which-year.png), [10](10-what-came-after.png) | The years in Hodmadross's shell, which of them was like the player's own answer, and what came after it |
| [11](11-around.png), [12](12-through.png), [13](13-lane.png) | What is left of that year in the ground at the farms, after each of the three answers |
| [14](14-clue.png), [15](15-the-pictures.png) | What Drovewyrm shows to somebody it does not know yet, and to a friend |
| [16](16-they-come.png), [17](17-they-pass.png) | Early in the morning, with the sun behind: the old row walks behind the player, and goes past at the stone |
| [18](18-around-few.png) | The same after the herd was led around and after some battles in Fernwood: fewer, and a gap for the young one |
| [21](21-evening.png) | At another time nobody comes, and the light says why |
| [19](19-journal.png), [20](20-decisions.png) | The journal: what they have shown, and the year beside the decision that it was like |
| [22](22-upright-asks.png), [23](23-upright-which-year.png), [24](24-upright-the-row.png), [25](25-upright-journal.png) | The same in an upright window |

| Before | After |
| --- | --- |
| [Beside the calm Antlermoth](before-antlermoth.png) had nothing more to show | [4](4-offers.png) |
| [The decisions](before-decisions.png) ran off the page once there were four | [20](20-decisions.png) |

Taken with

    godot --path . --resolution 1280x720 --script res://tests/tools/capture_listening.gd -- <folder> [upright] [names]

The rules and the reasons for them are in `docs/book/src/making/old-ones.md`, "What the very old ones show".
`tests/test_listening.gd` plays all of it with a temporary save.
