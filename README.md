# Nokomon

A top-down pixel-art creature-collecting RPG built with Godot 4 and typed
GDScript. The project targets desktop and browser play through Godot's
Compatibility renderer.

## Open the project

Import `project.godot` in Godot 4, then run the main scene. The current project
foundation opens at a 16:9 reference resolution and scales its 2D interface with
the window.

## Run the tests

Run every `tests/test_*.gd` script headlessly, the same way CI does:

```sh
scripts/run_godot_tests.sh path/to/godot
```

The script imports the project first, so it works on a fresh checkout. CI runs
it on every pull request with the official Godot 4.7.1 Linux build.

## Build the game

```sh
scripts/build_game.sh web linux windows   # or only one of them
tests/tools/smoke_build.py                # start and play the web and Linux builds
```

The builds go to `build/web/`, `build/linux/` and `build/windows/`, which stay out
of git. The script downloads Godot 4.7.1 and its export templates once (1.3 GB,
330 MB kept in `build/tools/`), checks them against pinned checksums and ignores
any installed Godot. The same source gives the same game files each time, except
for the scene node IDs and the order of two index files, which Godot does not fix.

The smoke run loads every resource, and lists every resource folder, from inside
the exported games. Then it plays them with key presses: choose New Game, name the familiar, walk, open the satchel,
save, restart, and compare the state. It uses headless Chrome, and a virtual
display for Linux. **The Windows build is only built; nobody has run it yet.** It
holds the same game files as the Linux build.

The web build is 40.3 MB, of which the engine is 39.5 MB and the game 0.5 MB; a
host that compresses sends 10.5 MB. The first frame came after about 3.3 s from the
same machine and 7.7 s at 20 Mbit/s, on a busy machine with software rendering.
Pictures from the smoke run are in `design/verification/builds/`.

Nokomon is a top-down, creature-collecting RPG about exploration, companionship,
and the difficult balance between human prosperity and the needs of the natural
world.

The current product vision is documented in [VISION.md](VISION.md).

## Palette assets

[Pixelsrc](https://github.com/scbrown/pixelsrc) 0.12.0 authors the palettes in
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
widths if colors are added or removed (four pixels per color). Named image targets preserve the existing individual sprite outputs. The Fernwood
atlas also exports a native Godot TileSet.
Godot and browser builds consume those committed assets without running Pixelsrc.
The world sprites reuse these palette colors alongside the remaining terrain drawing.

## Mossling prototype art

`art/pxl/creatures/mossling.pxl` authors a provisional Plant creature for the
existing curious Mossling encounter in Fernwood (near world position 1180, 430).
Its two 32×32 idle frames keep the feet planted while the body breathes and the
leaf crown sways. `pxl build` regenerates both PNGs in `assets/gen/`.
The creature resource supplies a looping `SpriteFrames` idle at two frames per
second; the battle screen draws it at four screen pixels for each of its own,
with nearest-neighbor filtering. Creatures without an idle retain their static art.
The overworld uses the first frame. Ecology, recruitment details, and final
species design remain open.

Verify with Godot 4.5.1 or newer:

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
Godot resource. Pixelsrc 0.12.0's CLI atlas export does not emit `SpriteFrames`,
so this small standard-library adapter supplies the resource. No runtime tool or
plugin is required. Generated assets belong under `assets/gen/player/`.

With Godot 4.5.1 and its matching export templates installed:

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

The existing Fernwood encounters now use authored creature resources and pixel
art: Fire-affinity **Cindervole**, a warm clay-brown burrower with ember-red paws,
and Ghost-affinity **Gloamoth**, a dusk moth with pale wing eyespots. These are
provisional visual designs; detailed ecology and recruitment remain open.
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

Verification used Godot 4.5.1 with Compatibility rendering. All five GDScript
suites and both Python palette checks passed. The Web release exported and loaded
in Chromium with no JavaScript or console errors; walking to Cindervole and
interacting displayed its animated battle portrait. The screenshots above were
captured from the main scene with deterministic idle advancement.

## Town sprite art

`art/pxl/world/town.pxl` authors the timber cottage, clinic, repeating rail section,
and path fence with the shared earthy palette. `pxl build` regenerates their
committed PNGs. The world places three cottages, one clinic, sixteen rail sections,
and four fences as nearest-filtered `Sprite2D` nodes; buildings and railway no
longer use procedural drawing. Ground tints, paths, and labels retain their
existing drawing, and the remaining vendor scenery is still temporary.

Validate the sources together so Pixelsrc can resolve the shared palette:

```sh
cat art/pxl/palettes/earthy.pxl art/pxl/world/town.pxl > /tmp/town.pxl
pxl validate --strict /tmp/town.pxl
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_town_sprites.gd
godot --headless --path . --export-release Web build/web/index.html
```

[Before](design/verification/town/before.png) and
[after](design/verification/town/after.png) show the same town overview in Godot
4.5.1 Compatibility rendering at 1280×1088. Reproduce the overview with
`godot --path . --script tests/tools/capture_town.gd -- /tmp/town.png`.
The capture disables movement and centers the camera to show all four buildings.
The sprite test checks node counts, source margins, integer placement, and
nearest filtering. The web release export includes the committed sprite textures.

[Web smoke capture](design/verification/town/web.png) shows the release export
running in Chromium at 1280×720 after moving right. The browser reported no
JavaScript or console errors.

## Fernwood terrain

`art/pxl/world/fernwood.pxl` authors five 32×32 tiles using the shared earthy
palette: grass, moss, settlement soil, worn path, and a layered shrub. Pixelsrc
0.12.0 packs them into `assets/gen/fernwood.png` and exports the native Godot
TileSet at `assets/gen/godot/fernwood_tileset.tres`. The build wrapper sorts JSON
metadata keys because the exporter emits frame keys in varying order; it leaves
pixel and Godot resource output untouched.

The world fills its 60×34 grid through a `Terrain` TileMapLayer and replaces
nine vendor atlas shrubs through `FernwoodShrubs`. Both use nearest filtering
and native 32 px cells. The authored creature clearing remains above the ground;
remaining vendor trees and town props are still temporary. Tile placement uses
atlas coordinates from the generated metadata; update those coordinates if the
atlas sprite names or packing change.

```sh
python3 scripts/build_pixel_assets.py --force
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_fernwood_tiles.gd
godot --headless --path . --export-release Web build/web/index.html
```

[Before](design/verification/fernwood/before.png) and
[after](design/verification/fernwood/after.png) show the same route east from the
opening scene in Chromium at 1280×720. Verification used Godot 4.5.1 Compatibility
web release exports without threads. Both browser runs loaded and moved east
without JavaScript or console errors. All seven Godot suites and both Python
palette checks passed. The tile test checks full world coverage, the town/path
selection, shrub count, valid tile data, filtering, and layer order.

## Brackenewt prototype

**Brackenewt** is a provisional Water-affinity woodland newt, bringing the
prototype roster to six species. Its fern-shaped tail and pale throat use only
colors from the shared earthy palette. It waits warily in eastern Fernwood at
world position (1650, 650), where it is befriended at its pool without a battle.
The resting overworld pose and two-frame battle idle are authored in
`art/pxl/creatures/brackenewt.pxl`. At two frames per second, the throat expands
and the tail tip lifts while the feet stay planted. Detailed ecology and
recruitment conditions remain proposals for later design work.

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
[breathing](design/screenshots/brackenewt-battle-1.png) battle poses.
The [before](design/screenshots/brackenewt-before.png) and
[after](design/screenshots/brackenewt-after.png) route views use the same camera
center (1570, 610), with smoothing disabled and player movement locked.

## Attachment points for cosmetics

Every creature idle frame names a `head` and a `neck` point in its Pixelsrc
metadata (`"metadata": {"points": {...}}`): `head` is the top of the head at its
center, and `neck` is where the head meets the body. The cosmetic sprites in
`art/pxl/accessories/` set an `origin`, the pixel that sits on the point.

`scripts/build_pixel_assets.py` renders a Pixelsrc atlas of the sources and
writes `assets/gen/creature_points.json`: one per-frame track per point for each
creature animation, and each accessory's origin and point. `AttachmentPoints`
(`src/data/attachment_points.gd`) reads it, so an accessory follows a creature
through its animation without a combined sprite for every pairing:

```gdscript
var at = AttachmentPoints.accessory_position(&"brackenewt", &"idle", frame, &"copper_goggles")
```

Wearing cosmetics in battle or the world is not wired up yet.

```sh
python3 scripts/build_pixel_assets.py
godot --headless --path . --script tests/test_attachment_points.gd
```

The test checks that every creature frame has both points inside its canvas
and on the creature, and that both accessories land on every creature frame.

### Wearing a cosmetic

Use a cosmetic from the satchel and your most recently befriended companion
that has the accessory's point wears it. Each point holds one cosmetic, and
cosmetics do not change stats. A worn cosmetic is drawn on that species in the
world and on its battle portrait, where it follows the idle animation. Ampust
has no attachment points, so it wears nothing; with no companion the satchel
says so.

![A Cindervole wearing goggles and a neckerchief, in the world and in battle](design/screenshots/cosmetics-worn.png)

```sh
godot --headless --path . --script tests/test_cosmetics.gd
godot --path . --script tests/tools/capture_cosmetics.gd -- world.png battle.png
```

## Battles

`src/battle/engine/` decides everything that happens in a battle.
`src/battle/battle_screen.gd` asks the player what to do and plays the engine's
events back one by one; holding the confirm key, a mouse button or a finger
hurries them. Arrows, WASD, stick, D-pad, mouse and touch all move the same
focus. Every battle starts with `await world.battle(opponents, kind)`.

![A whole wild battle, from refused food to a new friend](design/verification/battle-screen/battle.gif)

[Pictures of each state](design/verification/battle-screen), also at 640×360.

```sh
godot --headless --path . --script tests/test_battle_screen.gd
godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- wild <folder>
godot --path . --resolution 1280x720 --script tests/tools/capture_battle.gd -- rival <folder>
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
continues from the save at start. Walking alone does not save, but leaving
through the pause menu does.

- `src/save/save_data.gd` is the format: a schema version and stable content
  IDs. New creatures and items must be added to `src/data/content_catalog.gd`.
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
player can walk. Both menus are a `MenuList`, which takes keys, gamepad, mouse and
touch.

`StoryGuide` turns the party and the facts of the world into one hint for the next
step. It shows for six seconds when it changes, and in the satchel and the pause
menu. After the water decision a short closing scene looks at the town and the pool
and thanks the party; then play goes on.

![The start menu with a saved game](design/verification/menus/2-start-continue.png)

```sh
godot --headless --path . --script tests/test_menus.gd
godot --headless --path . --script tests/test_story_guide.gd
godot --headless --path . --script tests/test_closing.gd
godot --path . --script res://tests/tools/capture_menus.gd -- <folder>
```

## Hand-drawn art sources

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
