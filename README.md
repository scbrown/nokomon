# Nokomon

A top-down pixel art game about collecting creatures, set around 1900.
Railways, mills and farms spread over the old paths of the creatures.
You make friends by understanding who lives there, and battle in turns.
A familiar travels with you and learns as you go.
Your decisions change the towns and the wild, and none of them is free.

Nokomon is made for adults, for players 18 and over.

<img src="design/verification/time-and-weather/brassleaf-night-with-water.png" width="640" alt="Brassleaf at night: lamps light the path beside a locomotive, the clinic's windows shine, the mill wheel turns, and a small green creature sleeps at the edge of the forest.">

**[Play it in the browser](https://scbrown.github.io/nokomon/)**: an unfinished preview, about 13 MB,
with keys, a gamepad or touch.
**[Roadmap](ROADMAP.md)**: what is already here, and what comes next.
**[Vision](VISION.md)**: the whole idea.
**[The book](docs/book/src/README.md)**: how it is played, everything that is in it, and how it is made.

It is built with Godot 4 and typed GDScript, for the desktop and the browser, and uses
Godot's Compatibility renderer.

## Open the project

Import `project.godot` in Godot 4.7.1, then run the project. The game is laid out for
1280 x 720 and draws whole pixels at every usual window size;
[the design](docs/book/src/making/art.md) has the table.

## Run the tests

Run every `tests/test_*.gd` script headlessly, the same way CI does:

```sh
scripts/run_godot_tests.sh path/to/godot
```

The script imports the project first, so it works on a fresh checkout. Last it runs
`tests/test_*.py`, which need only Python. CI runs
it on every pull request with the official Godot 4.7.1 Linux build.

A test that lets the game run begins with `SteadyClock.start_again(self)`, from
`tests/fixtures/steady_clock.gd`. The game then takes exactly one step of a sixtieth of
a second for each frame, so a busy computer changes nothing, and nothing waits for the
clock on the wall. `tests/test_steady_clock.gd` finds a test that forgets it.

## Build the game

```sh
scripts/build_game.sh web linux windows   # or only one of them
tests/tools/smoke_build.py                # start and play the web and Linux builds
tests/tools/play_web.py                   # play the web build by touch in Chrome, with keys in Firefox
tests/tools/live_build.py                 # change both builds while they run, as docs/book/src/making/live.md describes
```

The builds go to `build/web/`, `build/linux/` and `build/windows/`, which stay out
of git. The script downloads Godot 4.7.1 and its export templates once (1.3 GB,
330 MB kept in `build/tools/`), checks them against pinned checksums and ignores
any installed Godot. The same source gives the same game files each time, except
for the scene node IDs and the order of two index files, which Godot does not fix.

The smoke run loads every resource, and lists every resource folder, from inside
the exported games. Then it plays them with key presses: choose New Game, name the familiar, walk, open the satchel,
save, restart, and compare the state. It uses headless Chrome, and a virtual
display for Linux.

The Windows build holds the same game files. A [check](.github/workflows/windows-build.yml)
builds it on GitHub's Windows Server and lets the smoke run play it there, with real key
presses in a real window: it starts, saves, closes, starts again and reads the save. That
machine has no graphics card, so Microsoft's software renderer draws the game, through
Direct3D. Started by hand, the check can also let a program play the
[whole story](tests/play/README.md#on-windows) there, from a new game to the end
([how that went](design/verification/play-through/windows.md)). **No person has played the Windows build yet, and nobody has tried it on an
ordinary PC, with a real graphics card or its OpenGL driver, with sound, with a gamepad, or
against SmartScreen and virus scanners.** The check starts when the build script, the export
presets, the project settings, the smoke run or the check itself change, and by hand.

On Windows, the same commands work in Git Bash with Python:
`scripts/build_game.sh windows`, then `python tests/tools/smoke_build.py windows`.

The web build is 42.2 MB, of which the engine is 39.5 MB and the game 2.4 MB; a
host that compresses sends 12.0 MB. Sound is 1.0 MB of the game, 0.9 MB compressed. An earlier build, half a megabyte
smaller, showed its first frame after about 3.3 s from the same machine and 7.7 s at
20 Mbit/s, on a busy machine with software rendering.
Pictures from the smoke run are in `design/verification/builds/`.

`tests/tools/browser_saves.py` plays the web build in two tabs with one save, and in a
browser that forbids storage or has no room.

### The public page

<https://scbrown.github.io/nokomon/> is a front page with the game behind it. It does not
follow `main` by itself: somebody who may write to the repository renews it by hand.

```sh
scripts/build_game.sh web
scripts/public_page.py       # make the page in build/page/, with the licences of what others made
tests/tools/play_page.py     # play it as a phone: upright, sideways, on a slow line, and with trouble
tests/tools/play_page.py upright --url https://scbrown.github.io/nokomon/   # the page that is up
```

That is Chrome. `tests/tools/play_engines.py` plays the page in the engines of Safari and
Firefox; it needs Playwright, and says how to get it.
[What it asks, and what only a real iPhone can answer](design/verification/public-page/engines.md).

Then the contents of `build/page/` replace the branch `gh-pages`, as one commit without the
older ones, so that nothing of an old page stays in it. Saved games stay, and whoever has the
old page open is told that there is a newer one.

`scripts/public_page.py` refuses a game with any sound that `scripts/make_sounds.py` has not
made: what is recorded belongs to somebody. Only whoever may publish a sound pack names its
folder, with `--sound-pack`. A pack is never in the repository, so no workflow can make that
page. Nothing on the page comes from another host, and every file but `index.html` has the
version in its name, so a browser never mixes an old one with a new one. The front page is
`scripts/public_page.html`, and `tests/tools/capture_front.gd` takes its picture.
[How it looks](design/verification/public-page/README.md).

### Draw only what has changed

An exported game draws a new picture only when something in it has changed
(`application/run/low_processor_mode.template` in `project.godot`). Setting a value on
a node or a shader counts as a change even if the value is the same, so code that runs
in every step first looks whether anything is new: `WorldArt.play()` starts an animation
that way, and `WorldCamera` rests once the view has arrived.
`tests/test_drawing.gd` finds what is drawn anew for nothing while the player stands still.

```sh
tests/tools/measure_web.py    # processor time of the web build for each minute of play
```

`tests/tools/capture_drawing.gd` notes a checksum of every picture of the same minute of
play, to show that a change costs no pixel. The figures and pictures are in
[design/verification/drawing](design/verification/drawing/figures.md).

### The scripts of one frame

```sh
godot --headless --path . --fixed-fps 60 --script res://tests/tools/measure_frame.gd
```

prints how long each part of the world takes in one frame, in town, in Fernwood and at the
farms at three hours. `tests/tools/compare_walks.gd` walks through all of them and writes down
every frame, to show that a change changes nothing that the player sees. The figures are in
[design/verification/frame-time](design/verification/frame-time/README.md).
`tests/test_same_moment.gd` holds that nothing answers a frame later.

## Palette assets

[Pixelsrc](https://github.com/scbrown/pixelsrc) 0.14.1 authors the palettes in
`art/pxl/palettes/`. `earthy.pxl` preserves every hex color in `src/world/*.gd`;
`battle_ui.pxl` preserves the battle screen colors and adds emerald and mint
swatches from the visual direction in `VISION.md`. Each file includes a four-pixel
swatch per color so the palettes can be inspected in Godot as textures.

From the repository root:

```sh
pxl validate --strict art/pxl/palettes/*.pxl
pxl build --dry-run
python3 scripts/build_pixel_assets.py
```

Commit regenerated PNGs under `assets/gen/` with palette changes. The
GitHub Actions check rebuilds with Pixelsrc 0.14.1 and rejects stale or untracked
generated assets on pull requests and pushes to `main`. The accompanying
Godot `AtlasTexture` resources expose the full swatch strips; update their region
widths if colors are added or removed (four pixels per color). Named image targets preserve the existing individual sprite outputs.
Godot and browser builds consume those committed assets without running Pixelsrc.
The world sprites and ground tiles reuse these palette colors.

## Mossling prototype art

`art/pxl/creatures/mossling.pxl` authors Mossling, a Plant creature that is curious about
whoever walks by, just east of the town (world position 1180, 430).
Its two 32×32 idle frames keep the feet planted while the body breathes and the
leaf crown sways. `pxl build` regenerates both PNGs in `assets/gen/`.
The creature resource supplies a looping `SpriteFrames` idle at two frames per
second; at 1280 x 720 the battle screen draws it at four screen pixels for each of its
own, with nearest-neighbor filtering. Creatures without an idle retain their static art.
The overworld uses the first frame. How it lives and what it eats is a proposal, in
`src/data/creatures/mossling.tres`.

```sh
pxl validate --strict art/pxl/creatures/mossling.pxl
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_creature_portrait.gd
```

## Player sprite

The 24×24 explorer in `art/pxl/characters/player.pxl` uses the shared earthy
palette. It has a resting pose and two stepping poses per direction; walk cycles
alternate rest/step/rest/opposite step at eight frames per second. Stopping
retains the last facing direction, including when encounter input is disabled.

Regenerate the committed atlas and `SpriteFrames` resource with:

```sh
python3 scripts/export_player.py /path/to/pxl
```

The exporter loads colors from `earthy.pxl`, validates the combined source, uses
Pixelsrc to render a composition with stable frame placement, and writes the
Godot resource. Pixelsrc's own atlas export did not emit `SpriteFrames` when this was made,
so this small standard-library adapter supplies the resource. No runtime tool or
plugin is required. Generated assets belong under `assets/gen/player/`.

With Godot 4.7.1 and its matching export templates installed:

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_player_animation.gd
godot --headless --path . --export-release Web build/web/index.html
```

Serve `build/web/` over HTTP and move with WASD. Check all four directions,
release a direction to idle, and enter an encounter to check the input lock.
The Web preset uses Compatibility rendering without threads.

[Before](design/verification/player/before.png) and
[after](design/verification/player/after.png) capture the same opening scene
at 1280×720 in Chromium using a Godot 4.5.1 web release export. The baseline
needed an equivalent scaled-circle shadow because its original `draw_ellipse`
call does not exist in that engine version. Browser checks exercised WASD in
all directions; the Godot test checks frame advancement, idle facing, texture
sizes and input locking.

## Cindervole and Gloamoth prototype art

Two more creatures of Fernwood have authored resources and pixel art: Fire-affinity
**Cindervole**, a warm clay-brown burrower with ember-red paws, and Ghost-affinity **Gloamoth**, a dusk moth with pale wing eyespots. How
they live and how they are befriended is a proposal, in `src/data/creatures/`.
Their `.pxl` sources live beside Mossling in `art/pxl/creatures/`. Each has two
32×32 frames at two frames per second: Cindervole breathes above planted paws,
while Gloamoth raises its wings around a steady body. Resting frames also appear
in their existing overworld locations. No new runtime dependencies are needed.

```sh
pxl validate --strict art/pxl/creatures/*.pxl
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_pixel_creatures.gd
```

The test loads the main scene and verifies resource identity, affinities, native
resolution, arena bounds, distinct frames, looping, pause and reset behavior.
With a display available, append `-- --screenshots` to regenerate both idle
poses in the actual battle layout at 1280×720:

- [Cindervole resting](design/screenshots/cindervole-battle-0.png) and
  [breathing](design/screenshots/cindervole-battle-1.png)
- [Gloamoth resting](design/screenshots/gloamoth-battle-0.png) and
  [wings raised](design/screenshots/gloamoth-battle-1.png)

The four screenshots are from the first version of the battle screen.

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

The pictures in `design/verification/world/` were taken with the last command.
[The whole world](design/verification/world/map.png), before it
[here](design/verification/town/before.png) and
[here](design/verification/fernwood/before.png).

## Time and weather

`src/game/world_clock.gd` holds the rules of the hours and the rain, `daylight.gd` and
`weather.gd` in `src/world/features/` show them, and each file in `src/data/spawns/` says
who sleeps or comes when. The
[design](docs/book/src/making/time-and-weather.md) has the reasons.

```sh
godot --headless --path . --script tests/test_time_and_weather.gd
godot --path . --script res://tests/tools/capture_weather.gd -- <folder>
```

The pictures and the times of the web build are in
[`design/verification/time-and-weather/`](design/verification/time-and-weather/README.md).

## Creatures of the farmland

Sparchin (Electric, evolves into Levinback), Lambcap (Fungus, evolves into Ringram) and
the bird Galewit live at the farms west of Brassleaf: walk out of the town along the path
or the rails on its west edge. [The place](docs/book/src/making/farms.md),
[who they are](docs/book/src/making/farm-creatures.md) and pictures of
[both](design/verification/farms) [of them](design/verification/farm-creatures).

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
the exported game. [How to add a creature](docs/book/src/making/new-creature.md);
[pictures](design/verification/workbench/README.md).

```sh
godot --path . res://workbench/workbench.tscn
godot --headless --path . --script res://workbench/new_creature.gd -- <name> <affinity> <picture.png>
godot --headless --path . --script tests/test_workbench.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_workbench.gd -- <folder>
```

## The icehouse

A mound with a thick door at the south edge of Brassleaf, below the clinic. Frazel, the first
creature of Ice, lives in it. [How to meet it, and why it is so](docs/book/src/making/icehouse.md)
gives the answer away; [pictures](design/verification/icehouse/README.md).

```sh
godot --headless --path . --script tests/test_icehouse.gd
godot --headless --path . --script tests/test_icehouse_changes.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_icehouse.gd -- <folder> outside meeting light night battle journal
```

## Drovewyrm, the first Dragon

It walks last in the row, and no hint leads to it. Who it is and how it is met stands in
[the design](docs/book/src/making/drovewyrm.md); there are
[pictures of the place, the meeting and a battle](design/verification/drovewyrm). The test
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
[the design](docs/book/src/making/tarrier.md); there are
[pictures of the place, both ends and a battle](design/verification/tarrier). The test
befriends it from a new game, with keys alone, and then plays the other end.

```sh
godot --headless --path . --script tests/test_tarrier.gd
godot --headless --path . --script tests/test_move_balance_tarrier.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_tarrier.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> tarrier
```

## Hodmadross, the first of Poison

It lives at the farms by the slag heap, and no hint leads to it. Who it is and what becomes
of the water there stands in [the design](docs/book/src/making/hodmadross.md);
there are [pictures of the place, the meeting and a battle](design/verification/hodmadross).
The test finds it from a new game, with keys alone.

```sh
godot --headless --path . --script tests/test_hodmadross.gd
godot --headless --path . --script tests/test_move_balance_hodmadross.gd
godot --path . --resolution 1280x720 --script res://tests/tools/capture_slag.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> hodmadross
```

## Brackenewt prototype

**Brackenewt** is a Water-affinity woodland newt. Its fern-shaped tail and
pale throat use only colors from the shared earthy palette. It waits warily in eastern Fernwood at
world position (1650, 650), where it is befriended at its pool without a battle.
The resting overworld pose and two-frame battle idle are authored in
`art/pxl/creatures/brackenewt.pxl`. At two frames per second, the throat expands
and the tail tip lifts while the feet stay planted. How it lives is
a proposal, in `src/data/creatures/brackenewt.tres`.

```sh
cat art/pxl/palettes/earthy.pxl art/pxl/creatures/brackenewt.pxl > /tmp/brackenewt.pxl
pxl validate --strict /tmp/brackenewt.pxl
python3 scripts/build_pixel_assets.py
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_brackenewt.gd
```

The focused test checks the battle opened by the world, resource identity, Water
affinity, shared resting art, frame dimensions, visible pose differences,
looping, pause, and reset. With a display, append `-- --screenshots` to capture
the [resting](design/screenshots/brackenewt-battle-0.png) and
[breathing](design/screenshots/brackenewt-battle-1.png) battle poses; these two are from
the first version of the battle screen.
The [before](design/screenshots/brackenewt-before.png) and
[after](design/screenshots/brackenewt-after.png) route views use the same camera
center (1570, 610), with smoothing disabled and player movement locked.

## Attachment points for cosmetics

Every creature idle frame names a `head` and a `neck` point in its Pixelsrc
metadata (`"metadata": {"points": {...}}`): `head` is the top of the head at its
center, and `neck` is where the head meets the body. The familiar has both on each
of its frames, in all four directions; what it has learned only swaps the palette, so
all looks share them. The cosmetic sprites in
`art/pxl/accessories/` set an `origin`, the pixel that sits on the point. A second
sprite with `_back` behind the name shows a cosmetic from behind, for the familiar
when it turns its back.

`scripts/build_pixel_assets.py` renders a Pixelsrc atlas of the sources and
writes `assets/gen/creature_points.json`: one per-frame track per point for each
animation of a creature or the familiar, and each accessory's origin and point. `AttachmentPoints`
(`src/data/attachment_points.gd`) reads it, so an accessory follows a creature
through its animation without a combined sprite for every pairing. Only round
creatures have their own cuts of what is worn at the neck, in
`art/pxl/accessories/neckwear_cuts.pxl`. Ampust and Srmimilghel, which the owner drew
on a finer grid, have their points in `assets/creatures/<id>/points.json`, in the
pixels of their pictures, and their cuts in `hand_drawn_cuts.pxl`. Their pictures are
never changed. Spectacles have a cut for every creature, because everybody has eyes
somewhere else; it follows the head point like the rest:

```gdscript
var at = AttachmentPoints.accessory_position(&"brackenewt", &"idle", frame, &"copper_goggles")
```

```sh
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_attachment_points.gd
```

The test checks that every frame has both points inside its canvas and on the
creature, and that every accessory lands on every frame.

### Wearing a cosmetic

Use a cosmetic from the satchel, or OUTFIT in the party screen, to dress a friend
or the familiar, which has its own card there. Each point holds one cosmetic, and
cosmetics do not change stats. They are drawn in the party screen, in battle, in the
sanctuary and on the familiar at the player's side. A wild creature wears nothing,
whatever a friend of its species wears.

![A dressed Mossling and a bare wild one in battle](design/verification/cosmetics/friend-and-wild-battle-1280.png)

Ampust and Srmimilghel in every cosmetic, cut out of the running game:

![Ampust and Srmimilghel in six cosmetics in battle](design/verification/four-promises/battle-1280.png)

[The familiar](design/verification/cosmetics/familiar-dark.png) with each cosmetic,
standing, walking and resting in each direction, and
[the same when it glows](design/verification/cosmetics/familiar-glowing.png).

```sh
godot --headless --path . --script tests/test_cosmetics.gd
godot --path . --script res://tests/tools/capture_cosmetics.gd -- <folder> 1280 720
```

### The milliner

In front of the red house in Brassleaf somebody makes spectacles, a wreath, a ribbon and a
badge from what the player finds. [Who, what and why](docs/book/src/making/milliner.md) gives the
places away; [pictures](design/verification/milliner/README.md) show every piece on
everybody.

```sh
godot --headless --path . --script tests/test_milliner.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_milliner.gd -- <folder> town finds upright worn
```

## Battles

`src/battle/engine/` decides everything that happens in a battle.
`src/battle/battle_screen.gd` asks the player what to do and plays the engine's
events back one by one; holding the confirm key, a mouse button or a finger
hurries them, and each new press skips one. Arrows, WASD, stick, D-pad, mouse and touch all move the same
focus. Every battle starts with `await world.battle(opponents, kind)`.

![A whole wild battle, from refused food to a new friend](design/verification/battle-screen/battle.gif)

[Pictures of each state](design/verification/battle-screen), also at 640×360.

Every creature winds up, strikes, is hit, uses its Instinct and is spent in a pose of
its own. The two hand-drawn creatures get theirs by moving the picture that exists.
[All poses, and the time of each turn before and after](design/verification/battle-poses/README.md).

![Five creatures striking and being hit, from left to right](design/verification/battle-poses/strikes-and-is-hit-1.png)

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

![The doctor heals two creatures in the nests](design/verification/clinic-walk-in/1280x720/2-nests.png)
![Friends in the sanctuary](design/verification/clinic-walk-in/1280x720/4-sanctuary.png)

![Waking at the clinic after a lost battle](design/verification/clinic/2-wake-at-clinic.png)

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
others have made, see `src/packs/` and [the chapter in the book](docs/book/src/making/live.md#packs-changes-that-others-can-play).

`StoryGuide` turns the party and the facts of the world into one hint for the next
step: what to do, and where. It shows for six seconds when it changes, and in the
satchel and the pause menu. After the water decision a short closing scene looks at
the town and the pool and thanks the party; then play goes on.

![The start menu with a saved game](design/verification/menus/2-start-continue.png)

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

[What a voice may speak](docs/book/src/making/narration.md),
[what was checked](design/verification/narration/README.md)

Nobody has judged by ear yet how it sounds. What was measured, a list of what is heard
during a walk and a battle, and a recording of it are in
[`design/verification/sound/`](design/verification/sound).

![The spectra of all calls](design/verification/sound/calls.png)

```sh
python3 scripts/make_sounds.py            # make them all again
python3 tests/test_sounds.py
godot --headless --path . --script tests/test_sound.gd
tests/tools/measure_sounds.py <folder>    # needs numpy and Pillow
tests/tools/compare_sounds.py <before> <after> <folder>  # what two builds play; see hear_sounds.gd
godot --headless --path . --script res://tests/tools/record_sound.gd -- <folder>
```

## Where the pictures come from

Every picture in the game has a recorded source. Nearly all are built from `art/pxl/` as
`pxl.toml` says; the player, the familiar and the letters are made by the `export_*.py`
scripts in `scripts/`. `tests/test_picture_sources.py` names every picture in the export that
has neither, and holds the short list of those drawn by hand:

- **Ampust** and **Srmimilghel** are the owner's own drawings. [`VISION.md`](VISION.md) says
  of Srmimilghel: "Its initial player-authored sprite is stored with the game".
- **The forest floor of Fernwood**, where Srmimilghel lives, was added by the owner too. The
  same page calls it "an authored forest-floor clearing".

```sh
python3 tests/test_picture_sources.py
```

### Hand-drawn art sources

Ampust's battle art is drawn in Aseprite: `assets/creatures/ampust/battle.png`
is exported from `source.aseprite` in the same folder. `scripts/check_art_sources.sh`
imports both into Pixelsrc and compares the renders, and CI runs it, so the
shipped PNG cannot drift from its source. After editing either file, update the
other to match before committing:

```sh
scripts/check_art_sources.sh
```

## The guardian and the Hollow

`art/pxl/creatures/antlermoth_guardian.pxl` draws Antlermoth at 64×64 from the
concept in `art/pxl/concepts/`. The shell, hem, face, eyes, mouth, antlers and
arms are separate named sprites, and each frame is a composition of them:
`antlermoth_guardian_idle_0`, `_idle_1`, `_roused` and `_calmed`. The frames have
no Pixelsrc `animation`, because the build gives every creature animation cosmetic
points and the guardian cannot be befriended.

`art/pxl/world/hollow.pxl` draws eleven 32×32 tiles: two floors, roots with an
end piece, mushrooms, and a trunk two tiles wide in top, middle and foot pairs.
Each is drawn once and built in two palettes: the packed atlas with
`assets/gen/godot/hollow_dark_tileset.tres`, and `assets/gen/hollow_lit.png` with
the hand-kept `assets/world/hollow_lit_tileset.tres`. Every tile has the same
atlas place in both, so a `TileMapLayer` is lit by changing its `tile_set`. After
adding a tile, add it to `hollow_sheet` in the source and to the lit tile set; the
test fails until all of them agree.

```sh
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_guardian_art.gd
godot --path . --script tests/tools/capture_guardian.gd -- /tmp/guardian.png
```

[The capture](design/verification/guardian/world.png) lays a patch of the Hollow
in the running world, dark on the left and lit on the right, with the four frames
beside existing creatures and the player, one source pixel being three world units
for all of them.
