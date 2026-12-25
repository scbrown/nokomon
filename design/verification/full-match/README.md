# The full match

After the water, the old path and the caps in the Hollow are decided, Corin asks once in a day for all
of his against all of the player's: as many as the player has fit to battle, at least four and at most
six, at the level of the player's party. Before, no battle had six on each side: Corin brought three,
or four against a full party.

The pictures come from the running game, played by the story player (`tests/play/play_story.py
--way full`, here run from the project with the same `override.cfg`), in three ways:

| | Keys, 1280×720 | Gamepad, 1280×800 | Touch, 390×844 |
| --- | --- | --- | --- |
| He asks | ![](asked-1280x720-keys.png) | ![](asked-1280x800-pad.png) | ![](asked-390x844-touch.png) |
| The first change of places: Corin calls Lantern back for Offset | ![](first-switch-1280x720-keys.png) | ![](first-switch-1280x800-pad.png) | ![](first-switch-390x844-touch.png) |
| The last change of places: Cindervole comes in against Plumb | ![](last-switch-1280x720-keys.png) | ![](last-switch-1280x800-pad.png) | ![](last-switch-390x844-touch.png) |

`begins-1280x720-keys.png` is the opening of the battle. The row of marks on each card shows how many of
its side can still battle: six of six at the first change, three of his and five of the player's at the last.

What the story player did, from a save after all three decisions (pool, lane, by its sleep) with six
friends at level 10: it heard him ask, said "Not today", talked to him again on the same day and was not
asked, slept in the clinic until the next morning, said yes, and played six against six. It lost after
67 turns and about six minutes of play with reading, and woke at the clinic. The same steps follow the
last answer to the old path in `--way all` and `--way paths`; there it played four against four.

A win, with the line about the valley and the spectacles, is played in `tests/test_encounters.gd`.
How often a fair party wins is measured in `tests/test_full_match.gd`: about 54 in a hundred for six
sensible friends at the same level.
