# Try one part alone

For each part of the game: what it is, the tests that hold it, and the command that takes pictures of it. A `<folder>` is any
folder for the pictures.

## Battles

`src/battle/engine/` decides everything that happens in a battle.
`src/battle/battle_screen.gd` asks the player what to do and plays the engine's
events back one by one; holding the confirm key, a mouse button or a finger
hurries them, and each new press skips one. Arrows, WASD, stick, D-pad, mouse and touch all move the same
focus. Every battle starts with `await world.battle(opponents, kind)`.

![Moving picture: a wild battle in which a tired Cindervole takes a treat and becomes a friend](https://scbrown.github.io/nokomon/shown/befriend.gif)

[Pictures of each state](../../../../design/verification/battle-screen) when the screen was made, also at 640×360.

Every creature winds up, strikes, is hit, uses its Instinct and is spent in a pose of
its own. The two hand-drawn creatures get theirs by moving the picture that exists.
[All poses, and the time of each turn before and after](../../../../design/verification/battle-poses/README.md).

![Five creatures striking and being hit, from left to right](https://scbrown.github.io/nokomon/shown/strikes.png)

```sh
godot --headless --path . --script tests/test_battle_screen.gd
godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- wild <folder>
godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- rival <folder>
godot --headless --path . --script tests/test_battle_poses.gd
godot --headless --path . --script tests/test_battle_weight.gd
godot --headless --fixed-fps 60 --path . --script tests/tools/measure_turns.gd
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> blows_1 blows_2 blows_3 others_1 others_2 others_3 dressed dressed_farmland weights arrivals
```

## The clinic

Walk up to the clinic door in Brassleaf, or interact with it, to go inside. The
doctor at the desk heals the whole party for free. The green back door leads to the
sanctuary, where friends live for whom the party has no room; talk to them there.
After a lost battle the party wakes beside a bed, healed. A game saved inside
continues in front of the door.

![The doctor heals two creatures in the nests](https://scbrown.github.io/nokomon/shown/nests.png)
![Friends in the sanctuary](https://scbrown.github.io/nokomon/shown/sanctuary.png)

![Waking at the clinic after a lost battle](https://scbrown.github.io/nokomon/shown/wake.png)

```sh
godot --headless --path . --script tests/test_clinic.gd
godot --headless --path . --script tests/test_clinic_inside.gd
godot --path . --resolution 640x360 --script res://tests/tools/capture_clinic.gd -- <folder>
godot --path . --resolution 1280x720 --script res://tests/tools/capture_clinic_walk.gd -- <folder>
```

## Saving

The game keeps one local save, `user://save.json` (browser storage on the web):
the party and the sanctuary with given names, level, HP, moves, status and
cosmetics, the satchel, facts about the world, and the
player's region and position. It saves by itself after an encounter ends, after
a satchel change and when the clinic heals someone, never during a battle, and
continues from the save at start. A walk is saved where the player stops, every ten
seconds, and when the window closes.

- `src/save/save_data.gd` is the format: a schema version and stable content
  IDs, which are the names of the files in `src/data/`. Never rename one.
- `src/save/save_store.gd` writes a temporary file and then replaces the save.
  A damaged, newer or unknown-content save is renamed to
  `save.aside-1.json` and so on, and the start menu says so.
- New Game keeps the present save as `save.backup-1.json` and so on. To go back to
  it, rename it to `save.json`.
- `src/save/save_migrations.gd` is the table of upgrades between versions.

To start over, delete `save.json`. Tests and tools that add the main scene
themselves have no save file unless they set `Main.save_store`.

```sh
godot --headless --path . --script tests/test_save_store.gd
godot --headless --path . --script tests/test_save_continue.gd
```

## Start menu, pause menu and the guide

The game starts in `src/ui/start/start_menu.tscn`, over a picture of Brassleaf in
the evening made from the scenery art. It opens `Main` with the save. `Main` also
runs on its own, as in most tests. Escape or Start opens the pause menu while the
player can walk, and it opens by itself when the window loses the focus. Both menus
are a `MenuList`, which takes keys, gamepad, mouse and touch. Shaking and flashes can be
turned off in both. Such choices, the volume and the full screen are kept beside
the save, for every game. *Settings* in the start menu also has the list of packs, changes that
others have made, see `src/packs/` and [the chapter about them](live.md#packs-changes-that-others-can-play).

`StoryGuide` turns the party and the facts of the world into one hint for the next
step: what to do, and where. It shows for six seconds when it changes, and in the
satchel and the pause menu. After the water decision a short closing scene looks at
the town and the pool and thanks the party; then play goes on.

![The start menu with a saved game](https://scbrown.github.io/nokomon/shown/start-continue.png)

```sh
godot --headless --path . --script tests/test_menus.gd
godot --headless --path . --script tests/test_packs.gd           # changes from a file, and files that deceive
godot --headless --path . --script tests/test_packs_menu.gd
godot --headless --path . --script tests/test_story_guide.gd
godot --headless --path . --script tests/test_closing.gd
godot --headless --path . --script tests/test_handheld.gd        # letters, focus and settings at 1280 x 800
godot --headless --path . --script tests/test_gamepad_story.gd   # the whole story with a gamepad alone
godot --path . --script res://tests/tools/capture_menus.gd -- <folder>
```

## Sound

Every sound is made by `scripts/make_sounds.py`, which needs only Python: 15 calls,
eleven strikes, battles, steps, doors, menus, ten places and two melodies. The files
are committed in `assets/sound/`, the long ones packed as the game holds them, and `tests/test_sounds.py` fails when one differs
from what the script makes. `Sound` (`src/audio/sound.gd`) plays them; the volumes are
in the start and pause menus. See "Sound" in `docs/book/src/making/sound.md`.

A sound pack, a folder with other files for the same names, can take the place of these
sounds and add a voice that tells the story. No pack is in this repository, and the game
is complete without one:

```sh
NOKOMON_SOUND_PACK=/a/folder scripts/build_game.sh web linux
tests/tools/tone_pack.py /a/folder        # a pack of plain tones, to try it; needs ffmpeg
tests/tools/smoke_build.py --tones        # hear them in the web and Linux builds
tests/tools/hear_web.py                   # clicks, scraps and a hidden page in the web build; needs numpy
godot --headless --path . --script tests/test_sound_pack.gd
godot --headless --path . --script tests/test_storyteller.gd
godot --headless --path . --script res://tests/tools/count_sounds.gd -- <file.md>  # how often each is heard
godot --path . --script res://tests/tools/capture_narration.gd -- <folder>
```

[What a voice may speak](narration.md),
[what was checked](../../../../design/verification/narration/README.md)

Nobody has judged by ear yet how it sounds. What was measured, a list of what is heard
during a walk and a battle, and a recording of it are in
[`design/verification/sound/`](../../../../design/verification/sound).

![The spectra of all calls](../../../../design/verification/sound/calls.png)

```sh
python3 scripts/make_sounds.py            # make them all again
python3 tests/test_sounds.py
godot --headless --path . --script tests/test_sound.gd
tests/tools/measure_sounds.py <folder>    # needs numpy and Pillow
tests/tools/compare_sounds.py <before> <after> <folder>  # what two builds play; see hear_sounds.gd
godot --headless --path . --script res://tests/tools/record_sound.gd -- <folder>
```

## Town and forest scenery

`src/world/scenery/scenery_layout.gd` says where the ground and every house, tree
and bench of Brassleaf and Fernwood are. It holds only data: one letter for every
place where four ground tiles meet, and one line for every thing. `WorldScenery`
beside it draws them at `ExplorationWorld.PIXEL`, picks the ground tile that fits
its four corners, grows small plants where nothing else is, and knows which things
are solid at their base. The pictures come from `art/pxl/world/scenery.pxl`.

To move or add something, change its line in the layout, then run

```sh
godot --headless --path . --script tests/test_world_scenery.gd   # ground, pixel size, clearings
godot --headless --path . --script tests/test_world_walks.gd     # walks to every place of the map
godot --path . --script tests/tools/capture_world.gd -- FOLDER map
```

![Brassleaf, Fernwood and the dark Hollow from above](https://scbrown.github.io/nokomon/shown/map.png)

Before they were drawn like this the town and the forest looked
[here](../../../../design/verification/town/before.png) and
[here](../../../../design/verification/fernwood/before.png).

## Time and weather

`src/game/world_clock.gd` holds the rules of the hours and the rain, `daylight.gd` and
`weather.gd` in `src/world/features/` show them, and each file in `src/data/spawns/` says
who sleeps or comes when. The
[design](time-and-weather.md) has the reasons.

```sh
godot --headless --path . --script tests/test_time_and_weather.gd
godot --path . --script res://tests/tools/capture_weather.gd -- <folder>
```

The pictures and the times of the web build are in
[`design/verification/time-and-weather/`](../../../../design/verification/time-and-weather/README.md).

## Creatures of the farmland

Sparchin (Electric, evolves into Levinback), Lambcap (Fungus, evolves into Ringram) and
the bird Galewit live at the farms west of Brassleaf: walk out of the town along the path
or the rails on its west edge. [The place](farms.md),
[who they are](farm-creatures.md) and pictures of
[both](../../../../design/verification/farms) [of them](../../../../design/verification/farm-creatures).

```sh
godot --headless --path . --script tests/test_farms.gd
godot --headless --path . --script tests/test_farm_creatures.gd
godot --headless --path . --script tests/test_move_balance_farm.gd
godot --headless --path . --script tests/test_move_balance_fungus.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_farm_creatures.gd -- <folder>
godot --path . --resolution 1280x720 --script res://tests/tools/capture_farms.gd -- <folder>
```

## The workbench: make and try a creature

Shows any creature in every pose, with everything it can wear, its numbers beside those of
the others, its moves and its call, says what is wrong or missing, and starts a battle at
once. It also writes a new creature from a name, an affinity and a picture. It is not in
the exported game. [How to add a creature](new-creature.md);
[pictures](../../../../design/verification/workbench/README.md).

```sh
godot --path . res://workbench/workbench.tscn
godot --headless --path . --script res://workbench/new_creature.gd -- <name> <affinity> <picture.png>
godot --headless --path . --script tests/test_workbench.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_workbench.gd -- <folder>
```

## The icehouse

A mound with a thick door at the south edge of Brassleaf, below the clinic. Frazel, the first
creature of Ice, lives in it. [How to meet it, and why it is so](icehouse.md)
gives the answer away; [pictures](../../../../design/verification/icehouse/README.md).

```sh
godot --headless --path . --script tests/test_icehouse.gd
godot --headless --path . --script tests/test_icehouse_changes.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_icehouse.gd -- <folder> outside meeting light night battle journal
```

## Drovewyrm, the first Dragon

It walks last in the row, and no hint leads to it. Who it is and how it is met stands in
[the design](drovewyrm.md); there are
[pictures of the place, the meeting and a battle](../../../../design/verification/drovewyrm). The test
finds it from a new game, with keys alone.

```sh
godot --headless --path . --script tests/test_drovewyrm.gd
godot --headless --path . --script tests/test_move_balance_drovewyrm.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_drovewyrm.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> drovewyrm
```

## The Tarrier, the first Beast

A small dog waits by the cold locomotive every evening, and no hint speaks of it. Who it
waits for, how it is won over and how it can end otherwise stands in
[the design](tarrier.md); there are
[pictures of the place, both ends and a battle](../../../../design/verification/tarrier). The test
befriends it from a new game, with keys alone, and then plays the other end.

```sh
godot --headless --path . --script tests/test_tarrier.gd
godot --headless --path . --script tests/test_move_balance_tarrier.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_tarrier.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> tarrier
```

## Hodmadross, the first of Poison

It lives at the farms by the slag heap, and no hint leads to it. Who it is and what becomes
of the water there stands in [the design](hodmadross.md);
there are [pictures of the place, the meeting and a battle](../../../../design/verification/hodmadross).
The test finds it from a new game, with keys alone.

```sh
godot --headless --path . --script tests/test_hodmadross.gd
godot --headless --path . --script tests/test_move_balance_hodmadross.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_slag.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> hodmadross
```
