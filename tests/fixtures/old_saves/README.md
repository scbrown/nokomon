# Saves of older versions

A game that somebody has saved in an older version has to go on in the present one. These saves
were made by the older versions themselves: a player script walked through that version of the
game with its keys, and the game saved with its own code. Nobody has written or changed one by hand.

| Folder | Version |
| --- | --- |
| `ef2a50cc/` | commit `ef2a50cc` (#93), with the farms and the old path, but before moving, gliding, showing and listening |
| `37f21e93/` | commit `37f21e93` (#60), from the middle of the history, before the farms |

A save is named after what has just happened, or after where it was made: `in_the_…` and
`over_the_pond` in a room or behind a door, `edge_…` at the edge of the world, `built_…` where
something solid stands today. `farms_done.json` has the story, the farms, the old path and every
skill of its version behind it, but not the stone in the ice pond and the evening there. That
game, `path_through.json` and `before_the_old_path.json` began in `37f21e93`, were taken over by
`ef2a50cc` after the water decision, and went on there.
`ground.json` is no save: it lists the open ground of that version.

`tests/test_old_saves.gd`, `test_old_farms.gd`, `test_old_places.gd`, `test_old_ground.gd` and
`test_old_lessons.gd` use them. Never bring a save up to date. If a test fails, repair the game.

## Adding a version

    git worktree add ../old COMMIT
    cp tests/fixtures/old_saves/write_saves.gd tests/fixtures/old_saves/places.gd tests/fixtures/old_saves/ground.gd ../old/tests/
    godot --headless --path ../old --import
    godot --headless --fixed-fps 60 --path ../old --script res://tests/write_saves.gd -- FOLDER menu,familiar,mossling
    godot --headless --fixed-fps 60 --path ../old --script res://tests/write_saves.gd -- FOLDER open,heal,brackenewt SAVE
    godot --headless --path ../old --script res://tests/ground.gd -- SAVE ground.json

The steps are those of `tests/play/story.gd` in that version, and those of `places.gd`, which was
written for `ef2a50cc`; leave it out for a version that lacks those rooms. FOLDER and SAVE are
whole paths. Then add the save and what the guide should say to one of the tests.
