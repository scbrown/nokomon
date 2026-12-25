#!/usr/bin/env python3
"""The book is whole: every page is listed, whatever it links to exists, and what it says
about the data is current. Links of all other pages in the repository are read, too."""
import os
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import book_links  # noqa: E402
import build_book  # noqa: E402

BOOK = ROOT / "docs/book"
SRC = BOOK / "src"
SUMMARY = SRC / "SUMMARY.md"
PAGES = sorted(page for page in SRC.rglob("*.md") if page != SUMMARY)
OTHERS = [ROOT / "README.md", ROOT / "ROADMAP.md", ROOT / "VISION.md"] + sorted(
    page for folder in ("art", "assets", "design", "docs/design", "tests", "tools") for page in (ROOT / folder).rglob("*.md")
)


def without_code(text):
    return re.sub(r"^```.*?^```$", "", text, flags=re.MULTILINE | re.DOTALL)


def links(page):
    """Where the links and pictures of a page lead, apart from other hosts."""
    text = re.sub(r"`[^`\n]*`", "`code`", without_code(page.read_text()))
    found = re.findall(r"\]\(([^)\s]+)\)", text) + re.findall(r'(?:src|srcset|href)="([^"]+)"', text)
    return [link for link in found if not re.match(r"[a-z]+:", link)]


def headings(page):
    """The anchors of the headings of a page; GitHub and mdBook make the same."""
    result = set()
    for heading in re.findall(r"^#+ (.+)$", without_code(page.read_text()), re.MULTILINE):
        name = build_book.anchor(re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", heading).strip())
        count = 1
        while name in result:
            name = f"{name.removesuffix(f'-{count - 1}')}-{count}"
            count += 1
        result.add(name)
    return result


class BookTests(unittest.TestCase):
    def test_every_page_is_listed_once(self):
        listed = re.findall(r"\]\(([^)]+)\)", SUMMARY.read_text())
        self.assertEqual(sorted(listed), sorted(page.relative_to(SRC).as_posix() for page in PAGES))

    def test_links_and_pictures_exist(self):
        known, count = {}, 0
        for page in PAGES + [SUMMARY] + OTHERS:
            for link in links(page):
                count += 1
                path, _, place = link.partition("#")
                file = Path(os.path.normpath(page.parent / path)) if path else page
                with self.subTest(page=page.relative_to(ROOT).as_posix(), link=link):
                    self.assertTrue(file.exists(), "this does not exist")
                    if place and file.suffix == ".md":
                        known[file] = known.get(file) or headings(file)
                        self.assertIn(place, known[file], "there is no such heading")
        self.assertGreater(count, 1000)

    def test_tables_and_pictures_are_current(self):
        self.assertEqual(build_book.out_of_date(), [], "run python3 scripts/build_book.py and commit what it writes")

    def test_every_table_is_shown_and_every_picture_used(self):
        text = "".join(page.read_text() for page in PAGES)
        self.assertEqual(sorted(re.findall(r"<!-- table: ([\w-]+) -->", text)), sorted(build_book.TABLES))
        self.assertEqual(text.count("<!-- table: "), text.count("<!-- end of table -->"))
        for picture in build_book.PICTURES.glob("*.png"):
            with self.subTest(picture=picture.name):
                self.assertTrue(f"pictures/{picture.name})" in text, "no page shows it")

    def test_whoever_builds_it_gets_everything(self):
        """What mdBook does before it builds, which CI does not have."""
        self.assertIn('command = "python3 ../../scripts/book_links.py"', (BOOK / "book.toml").read_text())
        for page in PAGES:
            with self.subTest(page=page.name):
                name = page.relative_to(SRC).as_posix()
                built = without_code(book_links.corrected(name, page.read_text()))
                for target in re.findall(r"\]\(([^)\s]+)\)", built):
                    if target.removeprefix("../" * len(Path(name).parts)).startswith("shown/"):
                        continue  # It lies beside the book; tests/test_shown.py knows these.
                    if not re.match(r"https?:|data:image/|#", target):
                        file = Path(os.path.normpath(page.parent / target.partition("#")[0]))
                        self.assertTrue(file.is_relative_to(SRC), f"{target} is not in the built book")

    def test_the_design_has_one_place(self):
        """A branch from before may bring a page back; scripts/split_design.py moves it again."""
        again = "run python3 scripts/split_design.py, and then python3 scripts/build_book.py"
        self.assertEqual([page.name for page in (ROOT / "docs/design").iterdir()], ["mechanics.md"], again)
        self.assertIn("(../book/src/making/README.md)", (ROOT / "docs/design/mechanics.md").read_text(), again)
        for folder in ("src", "tests", "workbench", "scripts", "tools", "design"):
            for file in (ROOT / folder).rglob("*"):
                if file.suffix in (".gd", ".py", ".sh", ".md", ".json") and file.name not in ("split_design.py", "test_book.py"):
                    self.assertNotIn("docs/design/", file.read_text(), f"{file.relative_to(ROOT)}: {again}")


if __name__ == "__main__":
    unittest.main()
