#!/usr/bin/env python3
"""Put pictures of the game side by side for ROADMAP.md.

    tests/tools/roadmap_pictures.py build/shown    # needs Pillow; scripts/shown.py calls it
    tests/tools/roadmap_pictures.py --fields

Takes what scripts/shown.py has made there, and writes hours.png (one place at four times)
and poses.png (three creatures that strike and are hit) beside it. Everything in them is cut
out of the running game and not scaled.

With --fields it writes docs/assets/roadmap/fields.png instead, the meadow and the barley of
the farms' ground, which scripts/build_roadmap_timeline.py puts into the timeline; run that
afterwards.
"""
from pathlib import Path
import sys

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GAP = 4


def side_by_side(file, rows):
    width, height = rows[0][0].size
    sheet = Image.new("RGB", (len(rows[0]) * (width + GAP) - GAP, len(rows) * (height + GAP) - GAP), "#172422")
    for y, row in enumerate(rows):
        for x, picture in enumerate(row):
            sheet.paste(picture, (x * (width + GAP), y * (height + GAP)))
    sheet.save(file, optimize=True)
    print(file.name, sheet.size, file.stat().st_size // 1000, "kB")


def sheets(folder):
    def hour(name):
        return Image.open(folder / f"town-{name}.png").convert("RGB").crop((420, 80, 1060, 560))

    def blow(sheet, row, moment):
        """One cell of a sheet by capture_battle_poses.gd: 464 x 184, with 4 between them."""
        left, top = moment * 468, row * 188
        return Image.open(folder / f"{sheet}.png").convert("RGB").crop((left, top, left + 464, top + 184))

    side_by_side(folder / "hours.png", [[hour("day"), hour("evening")], [hour("night"), hour("night-rain")]])
    side_by_side(folder / "poses.png", [
        [blow(sheet, row, moment) for moment in (2, 5)]
        for sheet, row in (("strikes", 4), ("strikes-farmland", 1), ("strikes-farmland", 4))
    ])


def fields():
    ground = Image.open(ROOT / "assets/gen/farm/ground.png")
    result = Image.new(ground.mode, (512, 64))
    result.paste(ground.crop((0, 0, 512, 32)), (0, 0))
    result.paste(ground.crop((0, 96, 512, 128)), (0, 32))
    result.save(ROOT / "docs/assets/roadmap/fields.png", optimize=True)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    if sys.argv[1] == "--fields":
        fields()
    else:
        sheets(Path(sys.argv[1]))
