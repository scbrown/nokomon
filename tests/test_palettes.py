"""Palette coverage and committed Godot asset checks (standard library only)."""
import json
from pathlib import Path
import re
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]


def objects(path):
    source = path.read_text()
    decoder = json.JSONDecoder()
    while source.strip():
        value, end = decoder.raw_decode(source.lstrip())
        yield value
        source = source.lstrip()[end:]


class PaletteTests(unittest.TestCase):
    def test_world_colors_are_preserved(self):
        colors = set()
        for path in (ROOT / "art/pxl/palettes").glob("*.pxl"):
            for obj in objects(path):
                if obj["type"] == "palette":
                    colors.update(value.lower() for value in obj["colors"].values())
        world_files = list((ROOT / "src/world").glob("*.gd"))
        self.assertTrue(world_files)
        for path in world_files:
            with self.subTest(file=path.name):
                used = set(re.findall(r"#[0-9a-fA-F]{6,8}", path.read_text()))
                self.assertLessEqual({value.lower() for value in used}, colors)

    def test_committed_swatches_match_source_dimensions_and_resource_paths(self):
        for name in ("earthy", "battle_ui"):
            with self.subTest(palette=name):
                palette, sprite = objects(ROOT / f"art/pxl/palettes/{name}.pxl")
                expected = (len(palette["colors"]) * 4, 4)
                self.assertEqual(tuple(sprite["size"]), expected)
                self.assertEqual(set(sprite["regions"]), set(palette["colors"]))
                png = (ROOT / f"assets/gen/{name}_swatches.png").read_bytes()
                self.assertEqual(png[:8], b"\x89PNG\r\n\x1a\n")
                self.assertEqual(struct.unpack(">II", png[16:24]), expected)
                resource = (ROOT / f"assets/gen/{name}_swatches.tres").read_text()
                self.assertIn(f'path="res://assets/gen/{name}_swatches.png"', resource)
                self.assertIn(f"region = Rect2(0, 0, {expected[0]}, 4)", resource)


if __name__ == "__main__":
    unittest.main()
