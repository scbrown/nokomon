# A new creature, from an empty file to a friend

A creature is one data file, its pictures and its call. No code is needed. The workbench
shows it, tells what is still wrong or missing, and lets you battle with it at once.

It is a tool for the desktop, made for a window of 1280 x 720. It never reads or writes a
saved game, and the exported game does not contain it.

## Open the workbench

```sh
godot --path . res://workbench/workbench.tscn              # everybody
godot --path . res://workbench/workbench.tscn -- frazel    # opens Frazel first
```

In the editor, open `workbench/workbench.tscn` and press F6. A new clone has to be opened in
the editor once (or `godot --headless --path . --editor --import --quit`), so that its
pictures are imported.

![Frazel at rest and in every pose](https://scbrown.github.io/nokomon/shown/bench-looks.png)

At the left is everybody in `src/data/creatures/`, with the number of problems. At the
bottom the list says what is wrong or missing. The pages:

| Page | Shows |
| --- | --- |
| LOOKS | at rest and in the five poses, on both sides, as large as in a battle and as small as in the smallest window. "(moved)" means that a pose has no picture of its own, and the resting one is moved instead |
| OUTFITS | the points for the head and the neck, each cosmetic on it, and a hat and a scarf in every pose |
| NUMBERS | health, attack, defense and speed from level 1 to 20 against all others, everybody's numbers at the level you point at, and its growth, which you can change and write into its file |
| MOVES | what hurts it, what it resists, its trait, its moves by level, and its call |
| BATTLE | against whom, at which levels and where; then the game's own battle screen |

## 1. Try it within a minute

You need a name, an affinity and one picture: a `.png` with a clear background that looks
to the left. Pixel art is 32 x 32 pixels, or 64 x 64 for the great ones. Anything higher
counts as drawn by hand.

Press NEW CREATURE and drop the picture on the window, or write where it is:

![The form for a new creature](https://scbrown.github.io/nokomon/shown/bench-form.png)

Or by a command:

```sh
godot --headless --path . --script res://workbench/new_creature.gd -- Thistlekin Plant ~/drawings/thistlekin.png
```

Both write `src/data/creatures/thistlekin.tres` with numbers in the middle of the others
and moves of its affinity. A picture from outside of the project is copied to
`assets/creatures/thistlekin/`, with a first guess at its points. No file is ever written
over: if one is there, nothing is written.

It can battle at once. The list says what is left to do:

![What a new creature still needs](https://scbrown.github.io/nokomon/shown/bench-missing.png)

![Its first battle](https://scbrown.github.io/nokomon/shown/bench-battle.png)

To give it up again, delete the files that were named.

## 2. Draw it

Pixel art is written in Pixelsrc, one file for the resting frames and one for the poses,
like `art/pxl/creatures/mossling.pxl` and `mossling_poses.pxl`. What the pictures have to
look like is under [Art](art.md). With these names the workbench finds them:

| Picture | File |
| --- | --- |
| two resting frames | `assets/gen/<id>_idle_0.png` and `_idle_1.png` |
| five poses | `assets/gen/poses/<id>_windup.png`, `_strike`, `_hit`, `_instinct`, `_spent` |

1. Name each picture in `pxl.toml`, as the others are.
2. Give each frame the points `head` and `neck` in its `metadata`. A hat stands on the
   head, a scarf goes around the neck.
3. `pxl validate --strict art/pxl/creatures/<id>*.pxl`, then
   `python3 scripts/build_pixel_assets.py`. It also writes `creature_points.json`.

Draw first and press NEW CREATURE afterwards, with `assets/gen/<id>_idle_0.png` as the
picture: then the second frame, the poses and the call are put into the file for you. If the
file is there already, write them in as `mossling.tres` has them (`battle_idle`,
`battle_poses`), or choose them in the editor.

A creature drawn by hand needs one picture, `assets/creatures/<id>/battle.png`, and
`points.json` beside it. Its poses are moved by the game. After a change in `points.json`,
run `scripts/build_pixel_assets.py`; until then OUTFITS shows it bare.

## 3. Write its data

Open `src/data/creatures/<id>.tres` in the editor or as text. The file's name is its ID, and
it never changes, because saved games name it.

| Field | What to write |
| --- | --- |
| `species_text`, `habits`, `diet` | for the Field Journal, a sentence or two each |
| `face` | the pixel between its eyes, for small pictures |
| `affinity`, `second_affinity` | names of files in `src/data/affinities/` |
| `habitat` | the kinds of place where it lives, the first one that has a leaf chooses the one on its page in the journal: `LEAVES` in `src/ui/journal/journal_screen.gd`. Words for a new one go into `HABITATS` in `src/game/field_journal.gd` |
| `rarity` | common, uncommon or rare; only the journal says it |
| `base_max_hp`, `attack`, `defense`, `speed` | compare them on NUMBERS |
| `hp_growth`, `attack_growth`, `defense_growth`, `speed_growth` | what each gains in ten levels. Together 50, like everybody's: give its shape by taking from one what you give another, on NUMBERS. A form it grows into grows the same way, only more so |
| `trait_id` | a file in `src/data/traits/` |
| `learnset` | moves and the level at which each comes. At level 1 it needs three techniques and an Instinct |
| `behavior` | `curious` comes closer, `wary` runs away, `aggressive` chases |
| `temper` | how it battles when it is the opponent, a file in `src/data/tempers/`: `careful`, `fierce`, `stubborn` or `playful`, see [Tempers](battle-rules.md#tempers) |
| `recruitment` | how it becomes a friend, a file in `src/data/recruitment/` |
| `evolves_to`, `evolution_level` | who it grows into |

Moves, traits and ways to befriend are files, too. Copy one, and its name is its ID.

## 4. Give it a call

Write a function with its name in `scripts/make_sounds.py`, list it there under `calls/`,
and run `python3 scripts/make_sounds.py`. Then set `voice` to
`assets/sound/calls/<id>.wav`. HEAR ITS CALL on MOVES plays it.

## 5. Let it be met, and become a friend

Copy a file in `src/data/spawns/`, for example `mossling.tres`, and change:

- `id` to the file's name, and `creature`,
- `position` and `home`, the area that its feet never leave,
- `whereabouts`, which goes on from its name: "just east of town",
- `lowest_level` and `highest_level`.

Give it a place of its own, away from everybody else's `home`. Hints name whoever is nearest
to the town. If that can be the new one, write a line for it in `FRIEND_LINES` in
`src/game/story_guide.gd`; without one the hint stays general.

Now start the game, walk there and give it a treat. An evolved form needs no place of its
own when its young form can be met. Who is met only in the story stands in
`src/data/encounters/`.

## 6. Until nothing is wrong or missing

![Mistakes are named](https://scbrown.github.io/nokomon/shown/bench-mistakes.png)

The tests use the same rules, in `workbench/creature_checks.gd`, so an empty list means that
they pass. A new rule belongs there and nowhere else.

```sh
for test in content battle_poses attachment_points sound reach workbench; do
	godot --headless --path . --script tests/test_$test.gd
done
```

Some tests also hold a list of creatures, because somebody has to decide:

| File | What to add |
| --- | --- |
| `tests/test_art_style.gd` | its pictures, for pixel art |
| `tests/test_encounter_balance.gd` | whom the player may bring to the rival and the guardian |
| `tests/test_move_balance_farm.gd` | whose moves are looked at, or a file of its own like `test_move_balance_drovewyrm.gd`. [What it proves](battle-rules.md#what-the-tests-prove) |
| `tests/test_picture_sources.py` | who drew it, for a picture in `assets/creatures/`. Pixel art needs only `pxl.toml` |
| `tests/test_content.gd`, `tests/test_sounds.py` | who evolves into whom |
| `tests/test_item_use.gd`, `tests/test_story_guide.gd` | whom the hints name, and in which order, when it takes food |

All tests run for every pull request. Then add the creature to [Making it](README.md).
