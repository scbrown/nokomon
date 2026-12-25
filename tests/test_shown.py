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
                self.assertTrue((ROOT / f"tests/tools/{tool}.gd").is_file())
                self.assertTrue(files)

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
