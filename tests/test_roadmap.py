#!/usr/bin/env python3
"""The roadmap links only to what exists, and its timeline is current and complete in itself."""
from contextlib import nullcontext
from html import unescape
from pathlib import Path
import re
import sys
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import build_roadmap_timeline as timeline  # noqa: E402

TEXT = (ROOT / "ROADMAP.md").read_text()
WALKERS = ("player/player", "familiar/familiar")


def resource(sheet):
    return (ROOT / f"assets/gen/{sheet}_frames.tres").read_text()


def played(text, name):
    """The boxes in the sheet of an animation, in the order that the game plays them, and its seconds."""
    boxes = {}
    for part in text.split("[sub_resource ")[1:]:
        boxes[re.search(r'id="(\w+)"', part)[1]] = tuple(map(int, re.search(r"Rect2\(([\d, ]+)\)", part)[1].split(", ")))
    shown, speed = re.search(r'"frames": \[([^]]*)\], "loop": \w+, "name": &"' + name + r'", "speed": ([\d.]+)', text).groups()
    frames = re.findall(r'"duration": ([\d.]+), "texture": SubResource\("(\w+)"\)', shown)
    return [boxes[texture] for _, texture in frames], sum(float(duration) for duration, _ in frames) / float(speed)


def grown(text):
    """The same sheet after one more animation that comes before all others: every frame moves one to the right."""
    text = re.sub(r"Rect2\((\d+), ", lambda m: f"Rect2({int(m[1]) + 24}, ", text)
    text = text.replace("[resource]", '[sub_resource type="AtlasTexture" id="new"]\natlas = ExtResource("1")\n'
                        "region = Rect2(0, 0, 24, 24)\n\n[resource]")
    return text.replace("animations = [", 'animations = [{"frames": [{"duration": 1.0, "texture": SubResource("new")}], '
                        '"loop": true, "name": &"amble_right", "speed": 8.0},\n')


def shown(svg, sheet, width):
    """The parts of a sheet in a picture at one size, in the order in which they stand."""
    found = re.findall(rf'<svg x="[-\d.]+" y="[-\d.]+" width="{width}" height="{width}" viewBox="(\d+) (\d+) (\d+) (\d+)">'
                       rf'<use href="#{sheet.replace("/", "-")}"/></svg>', svg)
    return [tuple(map(int, box)) for box in found]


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

    def test_walkers_walk_to_the_right_by_name(self):
        """What each walker shows is its walk_right, then its idle_right, read by name, even on a sheet that grew."""
        for sheets in ({}, {sheet: grown(resource(sheet)) for sheet in WALKERS}):
            texts = {sheet: sheets.get(sheet) or resource(sheet) for sheet in WALKERS}
            growing = mock.patch.object(timeline, "resource", texts.__getitem__) if sheets else nullcontext()
            with self.subTest(grown=bool(sheets)), growing:
                svg = timeline.build(False)
                # Each walker is in each of the three parts.
                self.assertEqual({sheet: shown(svg, sheet, 48) for sheet in WALKERS},
                                 {sheet: (played(texts[sheet], "walk_right")[0] + played(texts[sheet], "idle_right")[0]) * 3
                                  for sheet in WALKERS})
                # The familiar in the panel stands as it stands in the game, looking to the right.
                self.assertEqual(shown(svg, "familiar/familiar", 24), played(texts["familiar/familiar"], "idle_right")[0])
                # A step takes as long as in the game.
                for sheet in WALKERS:
                    self.assertIn(f"{played(texts[sheet], 'walk_right')[1]:g}s infinite step-end", svg)

    def test_without_motion_the_walkers_stand(self):
        """Without animation only idle_right is seen; the steps are hidden."""
        svg = timeline.build(False)
        still = svg.partition("@media")[0]
        self.assertIn(".steps,", still)
        self.assertNotRegex(still, r"\.idle[,{]")

    def test_timeline_needs_nothing_from_outside(self):
        for name in timeline.FILES:
            with self.subTest(file=name):
                svg = (timeline.OUT / name).read_text()
                self.assertNotRegex(svg, r"<script|<foreignObject|@import|url\(")
                self.assertEqual(re.findall(r'href="(?!#|data:image/png;base64,)[^"]*"', svg), [])
                self.assertEqual(svg.count("animation:"), svg.partition("(prefers-reduced-motion:no-preference){")[2].count("animation:"))


if __name__ == "__main__":
    unittest.main()
