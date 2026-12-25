#!/usr/bin/env python3
"""The pictures of the game in the README and the book are taken anew for every public page (standard library only)."""
from pathlib import Path
import re
import sys
import tempfile
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "scripts"))
import shown  # noqa: E402

README = ROOT / "README.md"
PAGES = [README, ROOT / "ROADMAP.md", *sorted((ROOT / "docs/book/src").rglob("*.md"))]


class ShownTests(unittest.TestCase):
    def test_every_picture_that_a_page_shows_is_taken(self):
        used = set()
        for page in PAGES:
            for name in re.findall(re.escape(shown.ADDRESS) + r"([\w-]+\.\w+)", page.read_text()):
                with self.subTest(page=page.relative_to(ROOT).as_posix(), picture=name):
                    self.assertIn(name, shown.names())
                used.add(name)
        self.assertEqual(sorted(used), sorted(shown.names()), "no page shows one of them")

    def test_the_readme_has_no_picture_that_grows_old(self):
        """It shows what is filmed, the book's sprites, which tests/test_book.py keeps current, and badges."""
        found = re.findall(r'<img[^>]* src="([^"]+)"', README.read_text()) + re.findall(r"!\[[^\]]*\]\(([^)]+)\)", README.read_text())
        self.assertGreater(len(found), 5)
        for picture in found:
            with self.subTest(picture=picture):
                self.assertRegex(picture, rf"^({re.escape(shown.ADDRESS)}|docs/book/src/pictures/|https://img\.shields\.io/|.*/badge\.svg$)")

    def test_no_page_has_a_picture_of_another_time(self):
        """What lies in design/verification/ shows the game as it was then. A page that says so may link to it."""
        for page in PAGES[1:]:
            text = page.read_text()
            for picture in re.findall(r'<img[^>]* src="([^"]+)"', text) + re.findall(r"!\[[^\]]*\]\(([^)]+)\)", text):
                with self.subTest(page=page.relative_to(ROOT).as_posix(), picture=picture):
                    if not picture.endswith("sound/calls.png"):  # A picture of sounds, and not of the game.
                        self.assertNotIn("design/verification/", picture)

    def test_every_moving_picture_says_what_it_shows(self):
        for page in PAGES[1:]:
            text = page.read_text()
            for words in re.findall(r"!\[([^\]]*)\]\([^)]+\.gif\)", text) + re.findall(r'<img src="[^"]+\.gif"[^>]* alt="([^"]*)"', text):
                with self.subTest(page=page.relative_to(ROOT).as_posix(), words=words):
                    self.assertTrue(words.startswith("Moving picture: "))
                    self.assertGreater(len(words), 60)

    def test_links_into_the_book_exist(self):
        book = shown.ADDRESS.removesuffix("shown/") + "book/"
        pages = [page.relative_to(ROOT / "docs/book/src").as_posix() for page in PAGES[2:]]
        found = re.findall(re.escape(book) + r'([\w/.-]*)', README.read_text())
        self.assertGreater(len(found), 5)
        for link in filter(None, found):
            with self.subTest(link=link):
                self.assertIn(link.replace(".html", ".md"), pages)

    def test_every_tool_and_moment_exists(self):
        moments = re.findall(r'^\t\t"(\w+)":$', (ROOT / "tests/tools/record_moments.gd").read_text(), re.MULTILINE)
        self.assertEqual(sorted(moments), sorted(shown.MOMENTS))
        for (tool, *_told), files in shown.STILLS.items():
            with self.subTest(tool=tool):
                self.assertIn("DrawSeldom.start(self)", (ROOT / f"tests/tools/{tool}.gd").read_text())
                self.assertTrue(files)
        stills = [name for files in shown.STILLS.values() for name in files]
        self.assertEqual(len(stills), len(set(stills)), "two pictures have the same name")
        for sheet, needed in shown.SHEETS.items():
            with self.subTest(sheet=sheet):
                self.assertEqual(set(needed) - set(stills), set())
        self.assertEqual(set(shown.PARTS) - {part for needed in shown.SHEETS.values() for part in needed}, set())

    def test_no_page_with_old_pictures(self):
        with tempfile.TemporaryDirectory() as folder:
            made = Path(folder) / "shown.json"
            with mock.patch.object(shown, "MADE_FROM", made):
                with self.assertRaises(shown.Failed):
                    shown.for_the_page()
                made.write_text('"another version"')
                with self.assertRaises(shown.Failed):
                    shown.for_the_page()


if __name__ == "__main__":
    unittest.main()
