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

Commit regenerated PNGs under `assets/gen/` with palette changes. The accompanying
Godot `AtlasTexture` resources expose the full swatch strips; update their region
widths if colors are added or removed (four pixels per color). Named image targets
are used because Pixelsrc 0.11.3 reports successful atlas/export targets without
writing their files. The Godot export settings are ready for future atlas builds.
Godot and browser builds consume those committed assets without running Pixelsrc.
The existing procedural world rendering retains its current colors; these palette
sources establish the shared colors for future authored art.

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

Verify with Godot 4.7 or newer (the existing player drawing uses `draw_ellipse`):

```sh
pxl validate --strict art/pxl/creatures/mossling.pxl
pxl build
godot --headless --path . --script tests/test_creature_portrait.gd
```
