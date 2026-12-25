# How to make one more

One short way for each kind of thing. The chapters behind the links have the rules.

## A place

1. Look at the [map](map.md) for room. Nothing may stand on a way or in the home of a creature.
2. Ground and things to see are data: `SceneryLayout` for the town and the forest, `FarmsLayout` for the farms.
3. Whatever happens there is a feature, see below. A room or a clearing of its own is drawn
   in `src/world/interiors/`.
4. Add it to the map chapter, and a walk to it in `tests/test_world_walks.gd`.

## A feature

A feature is one thing that happens in the world, in one file: the clinic, the pool, the milliner.

1. Write `src/world/features/<name>.gd`. It extends `WorldFeature` and is found by itself.
2. Keep the rules apart from the drawing, in a class without nodes in `src/game/`. Then a test can ask them alone.
3. What has to last is a fact: `session.world_state.set_fact(...)`. Name it in the list of
   [facts](engine.md).
4. If it answers to a key, give it a mark overhead with `mark_over` for every place where
   `interact` takes the key: nobody without a mark is asked.

[Features of the world](features.md)

## A creature

A data file, its pictures and a call, without code. The workbench names what is missing:
[A new creature](new-creature.md).

## A picture

1. Draw it in Pixelsrc, in `art/pxl/`, and name it in `pxl.toml`.
2. `pxl validate --strict`, then `python3 scripts/build_pixel_assets.py`.
3. Commit the source together with the picture in `assets/gen/`.

[Art](art.md) · [the tools](pictures.md#palette-assets)

## A sound

1. Write a function in `scripts/make_sounds.py` and add a line to `SOUNDS`.
2. `python3 scripts/make_sounds.py`, then `python3 tests/test_sounds.py`.
3. Play it with `Sound.play(&"world/<name>")`. Show the same thing on the screen as well.

[Sound](sound.md)

## A line of narration

1. The words stand where the game shows them, never in a second place. `Narration` (`src/audio/narration.gd`) gives them a name.
2. Write the list again:

   ```sh
   godot --headless --path . --script res://scripts/sound_pack.gd -- lines docs/book/src/making/narration.md
   ```

3. A line with a name that the player gave cannot be spoken. A changed line needs a new recording.

[The voice of the story](sound.md#the-voice-of-the-story) · [all lines](narration.md)

## A test

1. A file `tests/test_<name>.gd`, or `.py` when it needs no game. `scripts/run_godot_tests.sh` finds both.
2. A test that lets the game run begins with `SteadyClock.start_again(self)`.
3. It never touches the save of a player.
4. What one has to see also gets pictures from the running game, in `design/verification/<name>/`.

[Proof](proof.md) · [run the tests](build.md#run-the-tests)
