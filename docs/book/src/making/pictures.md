# Where every picture comes from

Nearly every picture in the game is text: a [Pixelsrc](https://github.com/scbrown/pixelsrc) file in
`art/pxl/`, from which `pxl` makes the PNG. This page says which file makes what, and how to make it again.

## Where the pictures come from

Every picture in the game has a recorded source. Nearly all are built from `art/pxl/` as
`pxl.toml` says; the player, the familiar and the letters are made by the `export_*.py`
scripts in `scripts/`. `tests/test_picture_sources.py` names every picture in the export that
has neither, and holds the short list of those drawn by hand:

- **Ampust** and **Srmimilghel** are the owner's own drawings. [`VISION.md`](../../../../VISION.md) says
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

[Before](../../../../design/verification/player/before.png) and
[after](../../../../design/verification/player/after.png) capture the same opening scene
at 1280×720 in Chromium using a Godot 4.5.1 web release export. The baseline
needed an equivalent scaled-circle shadow because its original `draw_ellipse`
call does not exist in that engine version. Browser checks exercised WASD in
all directions; the Godot test checks frame advancement, idle facing, texture
sizes and input locking.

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

- [Cindervole resting](../../../../design/screenshots/cindervole-battle-0.png) and
  [breathing](../../../../design/screenshots/cindervole-battle-1.png)
- [Gloamoth resting](../../../../design/screenshots/gloamoth-battle-0.png) and
  [wings raised](../../../../design/screenshots/gloamoth-battle-1.png)

The four screenshots are from the first version of the battle screen.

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
the [resting](../../../../design/screenshots/brackenewt-battle-0.png) and
[breathing](../../../../design/screenshots/brackenewt-battle-1.png) battle poses; these two are from
the first version of the battle screen.
The [before](../../../../design/screenshots/brackenewt-before.png) and
[after](../../../../design/screenshots/brackenewt-after.png) route views use the same camera
center (1570, 610), with smoothing disabled and player movement locked.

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

[The capture](../../../../design/verification/guardian/world.png) lays a patch of the Hollow
in the running world, dark on the left and lit on the right, with the four frames
beside existing creatures and the player, one source pixel being three world units
for all of them.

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

![A dressed Mossling and a bare wild one in battle](https://scbrown.github.io/nokomon/shown/dressed.png)

Ampust and Srmimilghel in every cosmetic, cut out of the running game:

![Ampust and Srmimilghel in battle ten times, each time with another hat, scarf or collar](https://scbrown.github.io/nokomon/shown/worn.png)

[The familiar](../../../../design/verification/cosmetics/familiar-dark.png) with each cosmetic,
standing, walking and resting in each direction, and
[the same when it glows](../../../../design/verification/cosmetics/familiar-glowing.png).

```sh
godot --headless --path . --script tests/test_cosmetics.gd
godot --path . --script res://tests/tools/capture_cosmetics.gd -- <folder> 1280 720
```

### The milliner

In front of the red house in Brassleaf somebody makes spectacles, a wreath, a ribbon and a
badge from what the player finds. [Who, what and why](milliner.md) gives the
places away; [pictures](../../../../design/verification/milliner/README.md) show every piece on
everybody.

```sh
godot --headless --path . --script tests/test_milliner.gd
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_milliner.gd -- <folder> town finds upright worn
```
