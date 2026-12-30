# The rights of every part of the game

What goes into Nokomon, where it comes from, under which terms, and what those terms allow. It
is a reading of published terms, not legal advice. [`NOTICES.txt`](../NOTICES.txt) is what the
game itself says about the work of others: the start menu shows it under **Settings, Credits**,
followed by every licence text that the engine carries, and `scripts/licences.gd` writes the same
text beside the public page. `tests/test_credits.gd` checks that the page shows all of it.

## In the game

The web, Linux and Windows builds hold the same files (`tests/test_export_presets.gd`).

| Part | Source | Terms | What they allow |
| --- | --- | --- | --- |
| Godot Engine 4.7.1 and its export templates | godotengine.org, the version pinned in `scripts/build_game.sh` | MIT License; the engine's parts by others (FreeType, HarfBuzz, zlib and more) under their own licences, listed by `Engine.get_copyright_info()` | any use, also commercial, if the copyright notice and the licence go with every copy; the credits page shows them |
| The Godot logo, in the picture while the game starts and in the icon | built into the engine: `project.godot` sets no boot image and no icon | CC BY 4.0 | copying and changing for any purpose, also commercial, with credit, a link to the licence and a note of changes; `NOTICES.txt` gives them. The Godot guidelines also ask that it stand for Godot, not for the game |
| Galmuri 2.40.4, the letters (`assets/fonts/`) | github.com/quiple/galmuri, cut down by `scripts/export_fonts.py` | SIL Open Font License 1.1, no Reserved Font Name | use, change and pass on, also in a game that is sold, with the licence beside it; the font may not be sold by itself |
| The fonts inside the engine | Godot Engine | SIL Open Font License 1.1, in the engine's list | as for Galmuri |
| Pixel art (`art/pxl/`, built to `assets/gen/` by `pxl.toml`), pictures made by `scripts/export_*.py`, the owner's drawings | made for the game (`tests/test_picture_sources.py`) | the project's own | whatever the owner decides |
| Sounds and music (`assets/sound/`) | synthesised by `scripts/make_sounds.py`; nothing recorded or downloaded | the project's own | whatever the owner decides |
| Code: `src/`, the scenes and the data | written for the game | the project's own; no licence is chosen yet | reading the public repository; no reuse until a licence is chosen |

There are no plug-ins (`addons/`) and no voices in the game.

`python3 scripts/asset_origins.py > origins.json` lists every tracked picture and font with its
declared origin and whether it is exported; it ends with an error if an exported one has no origin
or more than one. Stage new files first, and compare with an earlier list with `--check origins.json`.

## Not in the game

Pixelsrc 0.14.1 (`pxl`), which draws `art/pxl/`, is MIT and only a tool. The Python tools of the
workshop, the sound packs that players bring, and the files under `design/` are not exported.
Sounds asked for by hand from other services stay out of the repository and out of the game
(`tools/sound/README.md`).

## Terms read

| Terms | Link | Read |
| --- | --- | --- |
| Godot licence page | <https://godotengine.org/license/> | 2026-12-25 |
| Godot press kit, the use of the logo | <https://godotengine.org/press/> | 2026-12-25 |
| Creative Commons Attribution 4.0 | <https://creativecommons.org/licenses/by/4.0/> | 2026-12-25 |
| MIT License of Godot 4.7.1, as the engine carries it (`Engine.get_license_text()`) | <https://github.com/godotengine/godot/blob/4.7.1-stable/LICENSE.txt> | 2026-12-25 |
| SIL Open Font License 1.1, as Galmuri ships it ([`OFL.txt`](../assets/fonts/OFL.txt)) | <https://openfontlicense.org> | 2026-12-25 |
| Pixelsrc licence | the MIT licence in its release | 2026-12-24 |
