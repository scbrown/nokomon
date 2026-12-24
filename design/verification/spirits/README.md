# Who was here before

The lesson at the old graves, the way over the fen and everybody who can be seen in the
valley, in the running game at 1280 x 720.

| Picture | What it shows |
| --- | --- |
| [before](before-fernwood.png), [00](00-a-gap-in-the-trees.png) | The north of Fernwood before this change, and now with a gap in the trees and a stone |
| [01](01-six-stones.png), [02](02-it-counts.png) | Six stones at the edge of a fen, and an Ampust that counts them |
| [03](03-seven.png), [04](04-there-is-somebody.png), [05](05-the-seventh.png) | It has counted seven. Whoever stands still sees whom, and the familiar has learned to show them |
| [06](06-a-stone-small-enough.png), [07](07-laid.png) | A stone for the seventh |
| [08](08-at-dusk.png) | At dusk the first in the row comes for the small one |
| [09](09-only-where-she-walked.png), [10](10-by-night.png) | The moss bears only where she has walked, in the evening and at night |
| [11](11-both-hollows.png), [12](12-four-rows-of-ten.png) | The far bank, two hollows and the stone |
| [over.mp4](over.mp4) | The whole way over, from dusk into the night |
| [13](13-by-day-over-there.png), [14](14-she-brings-everybody-back.png) | It has become day meanwhile, and she brings the player back all the same |
| 20, 21, 22 | The mill, the cold engine and the farms: [by day](20-the-dry-race-by-day.png) with nobody there, [told](20-the-dry-race-told.png), and [afterwards](20-the-dry-race.png) |
| 23, 24 | The old wader once the water goes [to the town](23-with-the-water.png), and [to the pool](24-home-again.png) |
| [30](30-journal-before.png), [31](31-journal-three.png), [32](32-journal-all.png), [33](33-party-screen.png) | The last page of the Field Journal, empty, with three and with everybody, and the party screen |
| [40](40-upright-graves.png), [41](41-upright-she-comes.png), [42](42-upright-on-the-fen.png) | The same in an upright window |

Taken with, for each of the parts `lesson`, `over`, `valley`, `town`, `pool`, `looks` and `upright`,

    godot --path . --fixed-fps 60 --script res://tests/tools/capture_spirits.gd -- <folder> <part>

What there is and why is in `docs/book/src/making/spirits.md`. `tests/test_fen.gd` and
`tests/test_spirits.gd` play the same with a temporary save, with restarts between and after every
answer about the water, and `tests/play/play_story.py --way spirits` plays it from a new game with
keys alone.
