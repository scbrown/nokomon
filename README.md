# Nokomon

A top-down pixel-art creature-collecting RPG built with Godot 4 and typed
GDScript. The project targets desktop and browser play through Godot's
Compatibility renderer.

## Open the project

Import `project.godot` in Godot 4, then run the main scene. The current project
foundation opens at a 16:9 reference resolution and scales its 2D interface with
the window.

Nokomon is a top-down, creature-collecting RPG about exploration, companionship,
and the difficult balance between human prosperity and the needs of the natural
world.

The current product vision is documented in [VISION.md](VISION.md).

## Palette assets

[Pixelsrc](https://github.com/scbrown/pixelsrc) 0.11.3 authors the palettes in
`art/pxl/palettes/`. `earthy.pxl` preserves every hex color in `src/world/*.gd`;
`battle_ui.pxl` preserves the battle screen colors and adds emerald and mint
swatches from the visual direction in `VISION.md`. Each file includes a four-pixel
swatch per color so the palettes can be inspected in Godot as textures.

From the repository root:

```sh
pxl validate --strict art/pxl/palettes/*.pxl
pxl build --dry-run
pxl build
```

Commit regenerated PNGs under `assets/gen/` with palette changes. The
GitHub Actions check rebuilds with Pixelsrc 0.11.3 and rejects stale or untracked
generated assets on pull requests and pushes to `main`. The accompanying
Godot `AtlasTexture` resources expose the full swatch strips; update their region
widths if colors are added or removed (four pixels per color). Named image targets
are used because Pixelsrc 0.11.3 reports successful atlas/export targets without
writing their files. The Godot export settings are ready for future atlas builds.
Godot and browser builds consume those committed assets without running Pixelsrc.
The world sprites reuse these palette colors alongside the remaining terrain drawing.

## Mossling prototype art

`art/pxl/creatures/mossling.pxl` authors a provisional Plant creature for the
existing curious Mossling encounter in Fernwood (near world position 1180, 430).
Its two 32×32 idle frames keep the feet planted while the body breathes and the
leaf crown sways. `pxl build` regenerates both PNGs in `assets/gen/`.
The creature resource supplies a looping `SpriteFrames` idle at two frames per
second; battle portraits fit it inside the existing 220×145 enemy area with
nearest-neighbor filtering. Creatures without an idle retain their static art.
The overworld uses the first frame. Ecology, recruitment details, and final
species design remain open.

Verify with Godot 4.5.1 or newer:

```sh
pxl validate --strict art/pxl/creatures/mossling.pxl
pxl build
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
Godot resource. Pixelsrc 0.11.3's CLI atlas export does not emit `SpriteFrames`,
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
pxl build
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
