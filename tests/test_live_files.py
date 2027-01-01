#!/usr/bin/env python3
"""What tools/live/game/add_to_build.py adds to a finished build: the link comes before
everything of the game, and the code of the game comes with it as text."""

import io
import subprocess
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

    def test_the_name_of_the_workshop(self):
        self.assertFalse([line for line in add_to_build.override(address="wss://workshop.example.home/live").splitlines() if line.startswith("host")])
        lines = add_to_build.override(host="Workshop.example.home").splitlines()
        self.assertEqual(lines.index("[live]"), max(lines.index(line) for line in lines[:lines.index('host="workshop.example.home"')] if line.startswith("[")))
        self.assertIn('address=""', lines)
        for wrong in ("workshop", "203.0.113.9", "workshop.example.home:443", "workshop.example.home/live", "wss://workshop.example.home", "*.example.home",
                      "workshop.example.home\n", "workshop..home", ".example.home", "-workshop.home", " ", "a" * 29 + ".example.home"):
            with self.subTest(wrong), self.assertRaises(ValueError):
                add_to_build.override(host=wrong)
        with self.assertRaises(ValueError):
            add_to_build.override(address="wss://workshop.example.home/live", host="workshop.example.home")

    def test_from_a_shell(self):
        def settings(*arguments):
            with tempfile.TemporaryDirectory() as folder:
                done = subprocess.run([sys.executable, ROOT / "tools/live/game/add_to_build.py", folder, *arguments], capture_output=True, text=True)
                place = Path(folder) / "override.cfg"
                return done.returncode, place.read_text().splitlines() if place.exists() else []

        code, lines = settings("workshop.example.home")
        self.assertEqual(code, 0)
        self.assertTrue({'host="workshop.example.home"', 'address=""'} <= set(lines))
        self.assertNotIn("reports=true", lines)
        code, lines = settings("ws://127.0.0.1:1/live", "4711", "2")
        self.assertEqual(code, 0)
        self.assertTrue({'address="ws://127.0.0.1:1/live"', 'code="4711"', 'config/custom_user_dir_name="Nokomon live 2"'} <= set(lines))
        self.assertFalse([line for line in lines if line.startswith("host")])
        # Without either the game would have no workshop at all, and nobody would be told.
        for arguments in ((), ("127.0.0.1:1/live",)):
            code, lines = settings(*arguments)
            self.assertNotEqual(code, 0)
            self.assertEqual(lines, [])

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
