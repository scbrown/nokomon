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
The existing procedural world rendering retains its current colors; these palette
sources establish the shared colors for future authored art.
