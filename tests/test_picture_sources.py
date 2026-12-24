"""Every picture that goes into the game has a recorded source (standard library only).

It is built from art/pxl by pxl.toml, made by a script in scripts/, or drawn by hand and
then on the short list below with the reason. Any other picture is named here and fails.
"""
import configparser
from fnmatch import fnmatch
import os
from pathlib import Path
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[1]
# What Godot imports as a picture.
PICTURES = {".bmp", ".dds", ".exr", ".gif", ".hdr", ".ico", ".jpeg", ".jpg", ".ktx", ".png", ".svg", ".tga", ".webp"}
MADE_BY_SCRIPTS = {
    "scripts/export_battle.py": "assets/gen/battle_motion/*.png",
    "scripts/export_fonts.py": "assets/fonts/galmuri*.png",
    "scripts/export_familiar.py": "assets/gen/familiar*.png",
    "scripts/export_player.py": "assets/gen/player/player.png",
}
DRAWN_BY_HAND = {
    "assets/creatures/ampust/battle.png": "the owner's own drawing; scripts/check_art_sources.sh compares it with source.aseprite",
    "assets/creatures/srmimilghel/battle.png": "the owner's own drawing; VISION.md calls it player-authored",
    "assets/world/fernwood_floor.png": "added by the owner; VISION.md speaks of the authored forest-floor clearing",
}


def exported_pictures(root=ROOT):
    """All pictures below root that no export preset leaves out."""
    presets = configparser.ConfigParser()
    presets.read_string((ROOT / "export_presets.cfg").read_text())
    # A picture that one preset leaves out may still be in another.
    left_out = set.intersection(*(
        set(presets[name]["exclude_filter"].strip('"').split(","))
        for name in presets.sections() if "exclude_filter" in presets[name]
    ))
    for folder, folders, files in os.walk(root):
        here = Path(folder)
        # Godot does not look into these.
        folders[:] = [f for f in folders if not f.startswith(".") and not (here / f / ".gdignore").exists()]
        for file in files:
            path = (here / file).relative_to(root).as_posix()
            if Path(file).suffix.lower() in PICTURES and not any(fnmatch(path, pattern) for pattern in left_out):
                yield path


def built_by_pixelsrc():
    config = tomllib.loads((ROOT / "pxl.toml").read_text())
    atlases = {f"{config['project']['out']}/{name}.png" for name in config.get("atlases", {})}
    return atlases | {image["out"] for image in config["images"]}


def without_source(pictures):
    built = built_by_pixelsrc()
    return sorted(
        path for path in pictures
        if path not in built and path not in DRAWN_BY_HAND
        and not any(fnmatch(path, made) for made in MADE_BY_SCRIPTS.values())
    )


class PictureSourceTests(unittest.TestCase):
    def test_every_exported_picture_has_a_source(self):
        pictures = list(exported_pictures())
        self.assertGreater(len(pictures), 400)
        loose = without_source(pictures)
        self.assertEqual(loose, [], "pictures without a source: " + ", ".join(loose))

    def test_a_loose_picture_is_named(self):
        self.assertEqual(
            without_source(["assets/gen/mossling_idle_0.png", "assets/world/loose.png", "assets/gen/loose.png"]),
            ["assets/gen/loose.png", "assets/world/loose.png"],
        )

    def test_the_lists_are_true(self):
        pictures = set(exported_pictures())
        self.assertLessEqual(set(DRAWN_BY_HAND), pictures)
        self.assertLessEqual(built_by_pixelsrc(), pictures)
        for script, made in MADE_BY_SCRIPTS.items():
            with self.subTest(script=script):
                self.assertIn(str(Path(made).parent), (ROOT / script).read_text())
                self.assertTrue(any(fnmatch(path, made) for path in pictures))


if __name__ == "__main__":
    unittest.main()
