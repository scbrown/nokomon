#!/usr/bin/env python3
"""What tools/live/game/add_to_build.py adds to a finished build: the link comes before
everything of the game, and the code of the game comes with it as text."""

import io
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/live/game"))

import add_to_build  # noqa: E402


class LiveFiles(unittest.TestCase):
    def test_the_link_is_the_first_autoload(self):
        lines = add_to_build.override(code="12\"34").splitlines()
        own = add_to_build.autoloads()
        self.assertGreaterEqual(len(own), 2)
        added = lines.index('LiveLink="*/live_link.gd"')
        for name, value in own:
            self.assertLess(lines.index(f"{name}=null"), added)
            self.assertGreater(lines.index(f"{name}={value}"), added)
        self.assertIn('code="12\\"34"', lines)

    def test_every_script_comes_as_text(self):
        with zipfile.ZipFile(io.BytesIO(add_to_build.sources())) as files:
            for path in (ROOT / "src").rglob("*.gd"):
                name = path.relative_to(ROOT).as_posix()
                self.assertEqual(files.read(name), path.read_bytes())
                self.assertIn(f'path="res://{name}"', files.read(name + ".remap").decode())
            self.assertIn("PixelView", files.read(add_to_build.CLASSES).decode().splitlines())

    def test_no_code_and_no_address_by_itself(self):
        lines = add_to_build.override().splitlines()
        self.assertIn('address=""', lines)
        self.assertIn('code=""', lines)

    def test_each_player_has_an_own_save(self):
        folders = [line for player in (1, 2) for line in add_to_build.override(player=player, room=f"{player}.home").splitlines()
                   if line.startswith(("config/custom_user_dir_name", "room="))]
        self.assertEqual(folders, ['room="1.home"', 'config/custom_user_dir_name="Nokomon live"',
                                   'room="2.home"', 'config/custom_user_dir_name="Nokomon live 2"'])

    def test_the_page_hands_over_the_files(self):
        build = 'const GODOT_CONFIG = {"args":[]};\nconst engine = new Engine(GODOT_CONFIG);\nrun();'
        page = add_to_build.page(build, ["live_link.gd"], "/live-files/")
        self.assertIn('engine.preloadFile("/live-files/live_link.gd", "/live_link.gd");', page)
        with self.assertRaises(ValueError):
            add_to_build.page("another page", [])

    def test_the_project_itself_is_left_alone(self):
        with self.assertRaises(ValueError):
            add_to_build.beside(ROOT)
        with tempfile.TemporaryDirectory() as folder:
            add_to_build.beside(folder, address="ws://127.0.0.1:1/live")
            self.assertIn(f'LiveLink="*{Path(folder).resolve()}/live_link.gd"', (Path(folder) / "override.cfg").read_text())


if __name__ == "__main__":
    unittest.main()
