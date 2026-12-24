#!/usr/bin/env python3
"""Put pictures from design/verification/ side by side for ROADMAP.md.

    tests/tools/roadmap_pictures.py    # needs Pillow

Writes docs/assets/roadmap/hours.png (one place at four times) and poses.png (three
creatures that strike and are hit). Everything in them is cut out of the running
game and not scaled. Take the pictures again first when the game looks different.
Also writes fields.png, the meadow and the barley of the farms' ground, which
scripts/build_roadmap_timeline.py puts into the timeline; run that afterwards.
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
FROM = ROOT / "design/verification"
TO = ROOT / "docs/assets/roadmap"
GAP = 4


def side_by_side(name, rows):
    width, height = rows[0][0].size
    sheet = Image.new("RGB", (len(rows[0]) * (width + GAP) - GAP, len(rows) * (height + GAP) - GAP), "#172422")
    for y, row in enumerate(rows):
        for x, picture in enumerate(row):
            sheet.paste(picture, (x * (width + GAP), y * (height + GAP)))
    sheet.save(TO / name, optimize=True)
    print(name, sheet.size, (TO / name).stat().st_size // 1000, "kB")


def hour(name):
    return Image.open(FROM / f"time-and-weather/brassleaf-{name}.png").convert("RGB").crop((420, 80, 1060, 560))


def blow(sheet, row, moment):
    """One cell of a sheet by capture_battle_poses.gd: 464 x 184, with 4 between them."""
    left, top = moment * 468, row * 188
    return Image.open(FROM / f"battle-poses/strikes-and-is-hit-{sheet}.png").convert("RGB").crop((left, top, left + 464, top + 184))


side_by_side("hours.png", [[hour("day"), hour("evening")], [hour("night"), hour("night-rain")]])
side_by_side("poses.png", [[blow(sheet, row, moment) for moment in (2, 5)] for sheet, row in ((1, 4), (3, 1), (3, 4))])

ground = Image.open(ROOT / "assets/gen/farm/ground.png")
fields = Image.new(ground.mode, (512, 64))
fields.paste(ground.crop((0, 0, 512, 32)), (0, 0))
fields.paste(ground.crop((0, 96, 512, 128)), (0, 32))
fields.save(TO / "fields.png", optimize=True)
