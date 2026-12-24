#!/usr/bin/env python3
"""The roadmap links only to what exists, and its timeline is current and complete in itself."""
from html import unescape
from pathlib import Path
import re
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import build_roadmap_timeline as timeline  # noqa: E402

TEXT = (ROOT / "ROADMAP.md").read_text()


def anchors(path):
    """The anchors that GitHub gives to the headings of a file."""
    headings = re.findall(r"^#+ (.+)$", path.read_text(), re.MULTILINE)
    return {re.sub(r"[^\w\- ]", "", heading.lower()).replace(" ", "-") for heading in headings}


class RoadmapTests(unittest.TestCase):
    def test_links_and_pictures_exist(self):
        links = re.findall(r"\]\(([^)]+)\)", TEXT) + re.findall(r'(?:src|srcset)="([^"]+)"', TEXT)
        self.assertGreater(len(links), 20)
        for link in links:
            if link.startswith("https://"):
                continue
            with self.subTest(link=link):
                name, _, anchor = link.partition("#")
                self.assertTrue((ROOT / name).exists())
                if anchor:
                    self.assertIn(anchor, anchors(ROOT / name))

    def test_timeline_is_current(self):
        for name, narrow in timeline.FILES.items():
            with self.subTest(file=name):
                self.assertTrue((timeline.OUT / name).read_text() == timeline.build(narrow),
                                "run scripts/build_roadmap_timeline.py and commit the pictures")
        self.assertIn(timeline.ALT, unescape(TEXT))

    def test_timeline_needs_nothing_from_outside(self):
        for name in timeline.FILES:
            with self.subTest(file=name):
                svg = (timeline.OUT / name).read_text()
                self.assertNotRegex(svg, r"<script|<foreignObject|@import|url\(")
                self.assertEqual(re.findall(r'href="(?!#|data:image/png;base64,)[^"]*"', svg), [])
                self.assertEqual(svg.count("animation:"), svg.partition("(prefers-reduced-motion:no-preference){")[2].count("animation:"))


if __name__ == "__main__":
    unittest.main()
