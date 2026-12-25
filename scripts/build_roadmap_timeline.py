#!/usr/bin/env python3
"""Draw the timeline of ROADMAP.md from the game's own sprites.

Writes docs/assets/roadmap/timeline.svg (three parts side by side) and
timeline-narrow.svg (the same three parts below each other, for a phone). GitHub
shows an SVG as a picture, without scripts and outside files, so every sprite is
inside as data and CSS moves it. Without animation the picture is complete: all
that moves is only added for readers who have not asked for less motion.

Change what stands here and in ROADMAP.md together, then run this script.
tests/test_roadmap.py fails while the committed pictures are older than that.
"""
import base64
import json
from pathlib import Path
import re
import struct
from xml.sax.saxutils import escape, quoteattr

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/assets/roadmap"
GEN = "assets/gen/"
ELSEWHERE = {"fields": OUT / "fields.png"}

PIXEL = 2                      # picture units for each pixel of a sprite
WIDTH, SCENE = 400, 264        # one part, and the scene at its top
ROW, HEADING = 31, 46          # a line of text, and the title above the lines
SECONDS = 24
WALK_END, HOLD_END = 0.80, 0.97  # shares of the time: arriving, starting over
FEET = 107                     # where the walkers' feet are, in sprite pixels

COLORS = json.JSONDecoder().raw_decode((ROOT / "art/pxl/palettes/earthy.pxl").read_text().lstrip())[0]["colors"]

ALT = (
    "Animated timeline, December 2026 to May 2027, drawn with the game's own pixel art. "
    "The player and the familiar walk along a path from month to month. "
    "Now, December and January, between a barley field, stones and prints on an older path, a Lambcap and an apple "
    "tree at the farms west of the town: the first story, played by hand. "
    "Next, February, past tracks that lead through the forest into a rainy night, to a Kilnvole: more for the "
    "familiar to learn. "
    "Later, March to May, past a signpost, trees and a Mossbarrow to a house further on: more settlements and regions, "
    "and people who take sides."
)

# The familiar with all that it can learn so far: its sheet, and the marks over it.
LEARNED = ("familiar/familiar", *(f"familiar/mark_{mark}" for mark in ("glow", "burrow", "track", "swim", "move", "reveal", "glide", "listen")))
# Title, months, and each line with its picture: file, and an animation of the first sheet's _frames.tres if it is a sheet.
PARTS = [
    ("NOW", "December 2026 to January 2027", ["DEC", "JAN"], [
        ("item_field_journal", None, "The first story, played by hand"),
    ]),
    ("NEXT", "February 2027", ["FEB"], [
        (LEARNED, "idle_right", "More for the familiar to learn"),
    ]),
    ("LATER", "March to May 2027", ["MAR", "APR", "MAY"], [
        ("item_railway_pass", None, "More settlements and regions"),
        ("scenery_signpost", None, "People who take sides"),
    ]),
]

# Who walks along the path, and their left edge. Sheets grow with each new animation, so their
# frames are read by name from their _frames.tres, as the game plays them.
WALKERS = (("player/player", -20), ("familiar/familiar", -66))

# What stands in each scene: sprite, left edge and lower edge in sprite pixels, in drawing order.
# A pair of names is one creature with two frames, three names are a turning wheel.
SCENES = [
    [("farm/prints", 116, 34), ("farm/prints_b", 116, 72), ("farm/waystone_spiral", 88, 44),
     ("farm/poppies", 8, 80), ("farm/tall_grass", 34, 70), ("farm/cornflowers", 98, 82),
     ("farm/tree_apple", 142, 66), (("lambcap_idle_0", "lambcap_idle_1"), 62, 78), ("farm/basket", 156, 86),
     ("farm/tall_grass", 4, 131), ("farm/poppies", 176, 131)],
    [("scenery_flowers_gold", 66, 20), ("scenery_grass", 108, 22), ("scenery_tree_oak", 2, 70),
     ("scenery_tree_fir", 82, 60), ("scenery_shrub_berry", 60, 82),
     ("newt_tracks", 24, 88), ("newt_tracks", 62, 108), ("newt_tracks", 98, 98), ("newt_tracks", 126, 88),
     ("scenery_ferns", 8, 131), ("scenery_ferns", 176, 131)],
    [("scenery_tree_birch", 78, 78), ("scenery_tree_oak", 32, 84), ("scenery_house_ochre_lit", 134, 90),
     ("scenery_signpost", 6, 88), (("mossbarrow_idle_0", "mossbarrow_idle_1"), 84, 90),
     ("scenery_flowers_pale", 62, 131), ("scenery_grass", 128, 131)],
]

# In front of the dark in February.
IN_THE_DARK = [(("kilnvole_idle_0", "kilnvole_idle_1"), 146, 78), ("scenery_shrub_fern", 138, 84)]

# Tiles of scenery_ground.png: the plain ones, the path's upper edge and its lower edge.
FOREST = [(2, 0), (3, 0)], (0, 3), (2, 3)
# The farms by the corners of their tiles, as in FarmGround: B barley, M meadow, P path.
FARM = ["BBBMPMMM", "BBBMPMMM", "MMMMPMMM", "MMMMPMMM", "PPPPPPPP", "MMMMMMMM"]
FIELD_ROWS = {"M": 0, "B": 1}  # in fields.png, see tests/tools/roadmap_pictures.py
GROUNDS = [FARM, FOREST, FOREST]


class Pictures:
    """The sprites in use, each of them once in the file."""

    def __init__(self):
        self.sizes = {}
        self.data = []

    def size(self, name):
        if name not in self.sizes:
            path = ELSEWHERE.get(name, ROOT / f"{GEN}{name}.png")
            content = path.read_bytes()
            self.sizes[name] = struct.unpack(">II", content[16:24])
            w, h = self.sizes[name]
            text = base64.b64encode(content).decode()
            self.data.append(f'<image id="{key(name)}" width="{w}" height="{h}" href="data:image/png;base64,{text}"/>')
        return self.sizes[name]

    def draw(self, name, x, y, scale=PIXEL, css=""):
        self.size(name)
        return f'<use href="#{key(name)}"{css} transform="translate({x:g} {y:g}) scale({scale:g})"/>'

    def crop(self, name, box, x, y, scale=PIXEL):
        """A part of a sheet: box is left, top, width and height in it."""
        self.size(name)
        left, top, w, h = box
        return (f'<svg x="{x:g}" y="{y:g}" width="{w * scale:g}" height="{h * scale:g}" '
                f'viewBox="{left} {top} {w} {h}"><use href="#{key(name)}"/></svg>')


def resource(sheet):
    return (ROOT / f"{GEN}{sheet}_frames.tres").read_text()


def animation(sheet, name):
    """The frames of an animation by its name: each its box in the sheet and its seconds, in the order of the game."""
    text = resource(sheet)
    boxes = {}
    for part in text.split("[sub_resource ")[1:]:
        boxes[re.search(r'id="(\w+)"', part)[1]] = tuple(map(int, re.search(r"Rect2\(([\d, ]+)\)", part)[1].split(", ")))
    found = re.search(r'"frames": \[([^]]*)\], "loop": \w+, "name": &"' + re.escape(name) + r'", "speed": ([\d.]+)', text)
    if not found:
        raise KeyError(f"{sheet} has no animation {name}")
    shown, speed = found.groups()
    return [(boxes[texture], float(duration) / float(speed))
            for duration, texture in re.findall(r'"duration": ([\d.]+), "texture": SubResource\("(\w+)"\)', shown)]


def key(name):
    return name.replace("/", "-")


def text(x, y, size, color, content, more=""):
    return f'<text x="{x:g}" y="{y:g}" font-size="{size}" fill="{COLORS[color]}"{more}>{escape(content)}</text>'


def farm_ground(pictures):
    """Path everywhere, and the meadow and then the barley over it."""
    result = [f'<path d="M0 0h{WIDTH}v{SCENE}h-{WIDTH}z" fill="{COLORS["soil_light"]}"/>']
    for row in range(5):
        for column in range(7):
            place = column * 32 * PIXEL, (row * 32 - 28) * PIXEL
            corners = FARM[row][column:column + 2] + FARM[row + 1][column:column + 2]
            if "P" in corners:
                result.append(pictures.crop("scenery_ground", (128 + 32 * (column % 2), 0, 32, 32), *place))
            for letter, line in FIELD_ROWS.items():
                # Barley grows out of meadow, so the meadow goes on below it.
                mask = sum(1 << n for n, corner in enumerate(corners) if corner == letter or corner + letter == "BM")
                if mask:
                    result.append(pictures.crop("fields", (mask * 32, line * 32, 32, 32), *place))
    return result


def ground(pictures, kind):
    if kind is FARM:
        return farm_ground(pictures)
    plain, upper, lower = kind
    # Plain colors below, so that no light shows between two tiles at an odd size.
    result = [f'<path d="M0 0h{WIDTH}v{SCENE}h-{WIDTH}z" fill="{COLORS["clinic_green"]}"/>',
              f'<path d="M0 {84 * PIXEL}h{WIDTH}v{32 * PIXEL}h-{WIDTH}z" fill="{COLORS["soil_light"]}"/>']
    for row in range(5):
        for column in range(7):
            tile = upper if row == 3 else lower if row == 4 else plain[1 if (row * 3 + column) % 5 == 0 else 0]
            box = (tile[0] * 32, tile[1] * 32, 32, 32)
            result.append(pictures.crop("scenery_ground", box, column * 32 * PIXEL, (row * 32 - 28) * PIXEL))
    return result


def things(pictures, scene):
    result = []
    for name, left, feet in scene:
        frames = (name,) if isinstance(name, str) else name
        for index, frame in enumerate(frames):
            _, height = pictures.size(frame)
            css = f' class="f{len(frames)}{index}"' if len(frames) > 1 else ""
            result.append(pictures.draw(frame, left * PIXEL, (feet - height) * PIXEL, css=css))
    return result


def rainy_night(pictures):
    """February: it gets dark in steps, and it rains."""
    left = WIDTH / 2
    result = [f'<rect x="{left + step * 16:g}" width="{WIDTH - left - step * 16:g}" height="{SCENE}" '
              f'fill="{COLORS["outline"]}" opacity=".17"/>' for step in range(4)]
    drops = "".join(f'M{(n * 47) % 200 + 200} {n * 53 % 264 - 264 * lap}v10'
                    for n in range(26) for lap in (0, 1))
    result.append(f'<svg width="{WIDTH}" height="{SCENE}"><path class="rain" d="{drops}" '
                  f'stroke="{COLORS["eye_light"]}" stroke-width="2" opacity=".45"/></svg>')
    return result + things(pictures, IN_THE_DARK)


def month_places(part):
    months = PARTS[part][2]
    return [WIDTH * (n + 0.5) / len(months) for n in range(len(months))]


WALK_FROM = -70
WALK_TO = 2 * WIDTH + month_places(2)[-1]


def moment(x):
    """The share of the time at which the walkers pass x, counted along all three parts."""
    return WALK_END * (x - WALK_FROM) / (WALK_TO - WALK_FROM)


def walkers(pictures, part):
    """Everybody walks through all three parts at the same time, but each part shows only its own stretch."""
    result = [f'<svg width="{WIDTH}" height="{SCENE}"><g transform="translate({month_places(0)[0] - part * WIDTH:g} 0)"><g class="walk">']
    top = (FEET - 24) * PIXEL
    # Walking to the right while they walk, then standing and looking to the right.
    for walker, (name, x) in enumerate(WALKERS):
        result.append(f'<path d="M{x + 10} {top + 46}h28v4h-28z" fill="{COLORS["rail_tie"]}" opacity=".5"/>')
        steps = "".join(f'<g class="w{walker}s{index}">{pictures.crop(name, box, x, top)}</g>'
                        for index, (box, _) in enumerate(animation(name, "walk_right")))
        (box, _), *_ = animation(name, "idle_right")
        result.append(f'<g class="steps">{steps}</g><g class="idle">{pictures.crop(name, box, x, top)}</g>')
    return result + ["</g></g></svg>"]


def sign(part, index, css):
    x, y = round(month_places(part)[index]) - 32, 224
    return [f'<path d="M{x + 28} {y + 28}h8v12h-8z" fill="{COLORS["timber_dark"]}"/>',
            f'<path d="M{x} {y}h64v30h-64z" fill="{COLORS["timber_dark"]}"/>',
            f'<path d="M{x + 2} {y + 2}h60v26h-60z" fill="{COLORS["rail_brass"]}"/>',
            f'<path class="{css}" d="M{x + 2} {y + 2}h60v26h-60z" fill="{COLORS["flower_gold"]}"/>',
            text(x + 32, y + 22, 19, "eye", PARTS[part][2][index], ' text-anchor="middle" font-weight="800"')]


def panel(pictures, part, height, styles):
    title, when, _, lines = PARTS[part]
    result = [f'<path d="M0 {SCENE}h{WIDTH}v{height}h-{WIDTH}z" fill="{COLORS["timber_dark"]}"/>',
              f'<path d="M0 {SCENE}h{WIDTH}v4h-{WIDTH}z" fill="{COLORS["rail_brass"]}"/>',
              f'<path d="M7 {SCENE + 11}h{WIDTH - 14}v{height - 18}h-{WIDTH - 14}z" fill="none" '
              f'stroke="{COLORS["roof"]}" stroke-width="2" stroke-dasharray="6 4"/>',
              text(20, SCENE + 38, 22, "flower_gold", title, ' font-weight="800" letter-spacing="1"'),
              text(WIDTH - 20, SCENE + 37, 17, "clinic_text", when, ' text-anchor="end"')]
    for index, (name, frame, content) in enumerate(lines):
        y = SCENE + HEADING + 6 + index * ROW
        css = f"l{part}{index}"
        at = moment(part * WIDTH + WIDTH * (index + 0.5) / len(lines) * 0.9)
        styles.append(lights_up(css, at, 0.6))
        if frame is not None:
            sheets = (name,) if isinstance(name, str) else name
            # Marks are drawn on sheets of the same order as the first.
            (box, _), *_ = animation(sheets[0], frame)
            picture = "".join(pictures.crop(sheet, box, 18, y, 1) for sheet in sheets)
        else:
            w, h = pictures.size(name)
            scale = 1.5 if max(w, h) == 16 else min(1, 24 / max(w, h))
            picture = pictures.draw(name, 18 + (24 - w * scale) / 2, y + (24 - h * scale) / 2, scale)
        result.append(f'<g class="{css}">{picture}{text(54, y + 18, 18, "clinic_text", content)}</g>')
    return result


def lights_up(css, at, dim):
    """From dim to full when the walkers come by; full again before everything starts over."""
    return (f"@keyframes {css}{{0%,{at:.1%}{{opacity:{dim}}}{at + 0.02:.1%},{HOLD_END:.1%}{{opacity:1}}100%{{opacity:{dim}}}}}"
            f".{css}{{animation:{css} {SECONDS}s linear infinite}}")


def motion(styles):
    start = month_places(0)[0]
    step = "infinite step-end"
    frames = [f"@keyframes walk{{0%{{transform:translateX({WALK_FROM - start:g}px)}}"
              f"{WALK_END:.1%},100%{{transform:translateX({WALK_TO - start:g}px)}}}}",
              f".walk{{animation:walk {SECONDS}s linear infinite,again {SECONDS}s linear infinite}}",
              f"@keyframes again{{0%{{opacity:0}}2%,{HOLD_END:.1%}{{opacity:1}}100%{{opacity:0}}}}",
              f"@keyframes idle{{0%{{opacity:0}}{WALK_END:.1%},100%{{opacity:1}}}}.idle{{animation:idle {SECONDS}s {step}}}",
              f"@keyframes steps{{0%{{opacity:1}}{WALK_END:.1%},100%{{opacity:0}}}}.steps{{animation:steps {SECONDS}s {step}}}"]
    # Each step as long as in the game, over and over while they walk. Walking ends in the last sign's month.
    for walker, (name, _) in enumerate(WALKERS):
        shown = animation(name, "walk_right")
        cycle, start = sum(seconds for _, seconds in shown), 0
        for n, (_, seconds) in enumerate(shown):
            a, b = 100 * start / cycle, 100 * (start + seconds) / cycle
            before = "0%{opacity:0}" if n else ""
            after = "" if n == len(shown) - 1 else "100%{opacity:0}"
            css = f"w{walker}s{n}"
            frames.append(f"@keyframes {css}{{{before}{a:g}%{{opacity:1}}{b:g}%{{opacity:0}}{after}}}"
                          f".{css}{{animation:{css} {cycle:g}s {step}}}")
            start += seconds
    for count, seconds in ((2, 1), (3, 0.6)):
        for n in range(count):
            a, b = 100 * n / count, 100 * (n + 1) / count
            before = "0%{opacity:0}" if n else ""
            after = "" if n == count - 1 else "100%{opacity:0}"
            frames.append(f"@keyframes f{count}{n}{{{before}{a:g}%{{opacity:1}}{b:g}%{{opacity:0}}{after}}}"
                          f".f{count}{n}{{animation:f{count}{n} {seconds}s {step}}}")
    frames.append(f"@keyframes rain{{to{{transform:translateY({SCENE}px)}}}}.rain{{animation:rain 1.1s linear infinite}}")
    return "".join(frames + styles)


def build(narrow):
    pictures, styles, body = Pictures(), [], []
    most = max(len(part[3]) for part in PARTS)
    y = 0
    for part, (_, _, months, lines) in enumerate(PARTS):
        height = HEADING + (len(lines) if narrow else most) * ROW + 18
        inside = ground(pictures, GROUNDS[part]) + things(pictures, SCENES[part])
        if part == 1:
            inside += rainy_night(pictures)
        for index in range(len(months)):
            css = f"m{part}{index}"
            styles.append(lights_up(css, moment(part * WIDTH + month_places(part)[index]) - 0.02, 0))
            inside += sign(part, index, css)
        inside += walkers(pictures, part) + panel(pictures, part, height, styles)
        x = 0 if narrow else part * WIDTH
        body.append(f'<svg x="{x}" y="{y}" width="{WIDTH}" height="{SCENE + height}">{"".join(inside)}</svg>')
        if narrow:
            y += SCENE + height
        elif part:
            body.append(f'<path d="M{x - 2} 0h4v{SCENE + height}h-4z" fill="{COLORS["rail_brass"]}"/>')
    total = (WIDTH, y) if narrow else (WIDTH * len(PARTS), SCENE + HEADING + most * ROW + 18)
    css = (
        'text{font-family:"Open Sans","Noto Sans",system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;font-weight:600}'
        "image{image-rendering:pixelated}"
        ".steps,.f21,.f31,.f32{opacity:0}"
        "@media (prefers-reduced-motion:no-preference){" + motion(styles) + "}"
    )
    return "\n".join([
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {total[0]} {total[1]}" role="img" aria-label={quoteattr(ALT)}>',
        f"<style>{css}</style>", "<defs>", *pictures.data, "</defs>", *body, "</svg>", ""])


FILES = {"timeline.svg": False, "timeline-narrow.svg": True}

if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for file_name, is_narrow in FILES.items():
        (OUT / file_name).write_text(build(is_narrow))
        print(f"{file_name}: {(OUT / file_name).stat().st_size / 1000:.0f} kB")
