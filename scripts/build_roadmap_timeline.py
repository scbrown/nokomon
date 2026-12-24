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
import struct
from xml.sax.saxutils import escape, quoteattr

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs/assets/roadmap"
GEN = "assets/gen/"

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
    "Now, December, in front of the clinic in Brassleaf beside Srmimilghel: prompts for touch and gamepad, "
    "one lettering everywhere, sound, cosmetics for Ampust and Srmimilghel, healing between battles, "
    "and friends made by observing. "
    "Next, January and February, past a mill, garden beds and old tracks into a rainy night with a lamp and a "
    "Gloamoth: farmland with an old migration route, the first Electric and Fungus creatures, a familiar that "
    "learns to dig, day, night and rain, a field journal, and more poses and weight in battle. "
    "Later, March to May, past a signpost, trees and a Mossbarrow to a house further on: the choice between the farms and "
    "the migration route, what that choice changes, more for the familiar to learn, and more settlements and regions."
)

# Title, months, and each line with its picture: file, and a frame of 24 pixels if it is a sheet.
PARTS = [
    ("NOW", "December 2026", ["DEC"], [
        ("battle/command_techniques", None, "Prompts for touch and gamepad"),
        ("item_clinic_letter", None, "One lettering everywhere"),
        ("item_signal_whistle", None, "Sound"),
        ("item_bowler_hat", None, "Outfits for Ampust and Srmimilghel"),
        ("battle/command_instinct", None, "Healing between battles"),
        ("item_copper_goggles", None, "Friends made by observing"),
    ]),
    ("NEXT", "January and February 2027", ["JAN", "FEB"], [
        ("item_honeyed_seed", None, "Farms and an old migration route"),
        ("battle/affinity_electric", None, "Electric and Fungus creatures"),
        ("familiar/familiar", 9, "The familiar learns to dig"),
        ("battle/status_soaked", None, "Day, night and rain"),
        ("item_field_journal", None, "A field journal"),
        ("battle/intent_strike", None, "More poses and weight in battle"),
    ]),
    ("LATER", "March to May 2027", ["MAR", "APR", "MAY"], [
        ("scenery_signpost", None, "The farms or the migration route?"),
        ("battle/command_switch", None, "What that choice changes"),
        ("familiar/familiar_glow", 9, "More for the familiar to learn"),
        ("item_railway_pass", None, "More settlements and regions"),
    ]),
]

# What stands in each scene: sprite, left edge and lower edge in sprite pixels, in drawing order.
# A pair of names is one creature with two frames, three names are a turning wheel.
SCENES = [
    [("scenery_grass", 108, 30), ("scenery_stones", 178, 26), ("scenery_clinic", 6, 90),
     ("scenery_lamp_post", 108, 88), ("srmimilghel", 134, 90), ("scenery_grass", 28, 131), ("scenery_grass", 158, 131)],
    [("scenery_flowers_gold", 66, 20), ("scenery_grass", 108, 22), ("scenery_tree_fir", 148, 84),
     (("mill_turning_0", "mill_turning_1", "mill_turning_2"), 4, 82), ("garden_cabbage_green", 64, 58),
     ("garden_beans_green", 97, 58), ("scenery_fence", 64, 86), ("scenery_fence", 96, 86),
     ("newt_tracks", 60, 112), ("newt_tracks", 100, 108),
     ("scenery_ferns", 8, 131), ("scenery_ferns", 176, 131)],
    [("scenery_tree_birch", 78, 78), ("scenery_tree_oak", 32, 84), ("scenery_house_ochre_lit", 134, 90),
     ("scenery_signpost", 6, 88), (("mossbarrow_idle_0", "mossbarrow_idle_1"), 84, 90),
     ("scenery_flowers_pale", 62, 131), ("scenery_grass", 128, 131)],
]

# In front of the dark in February.
BY_LAMPLIGHT = [("lamp_light", 122, 106), ("scenery_lamp_post", 138, 92), (("gloamoth_idle_0", "gloamoth_idle_1"), 146, 50)]

# Tiles of scenery_ground.png: the plain ones, the path's upper edge and its lower edge.
TOWN = [(0, 0), (1, 0)], (2, 4), (0, 4)
FOREST = [(2, 0), (3, 0)], (0, 3), (2, 3)
GROUNDS = [TOWN, FOREST, FOREST]


class Pictures:
    """The sprites in use, each of them once in the file."""

    def __init__(self):
        self.sizes = {}
        self.data = []

    def size(self, name):
        if name not in self.sizes:
            path = ROOT / ("assets/creatures/srmimilghel/battle.png" if name == "srmimilghel" else f"{GEN}{name}.png")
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


def key(name):
    return name.replace("/", "-")


def text(x, y, size, color, content, more=""):
    return f'<text x="{x:g}" y="{y:g}" font-size="{size}" fill="{COLORS[color]}"{more}>{escape(content)}</text>'


def ground(pictures, kind):
    plain, upper, lower = kind
    # Plain colors below, so that no light shows between two tiles at an odd size.
    result = [f'<path d="M0 0h{WIDTH}v{SCENE}h-{WIDTH}z" fill="{COLORS["soil" if kind is TOWN else "clinic_green"]}"/>',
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
        if name == "srmimilghel":  # the owner's own picture has a finer grain
            _, height = pictures.size(name)
            result.append(pictures.draw(name, left * PIXEL, feet * PIXEL - height + 35, 1))
            continue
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
    return result + things(pictures, BY_LAMPLIGHT)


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
    # The frames of walking to the right in each sheet, standing or resting last.
    for name, x, order in (("player/player", -20, (6, 7, 6, 8, 6)), ("familiar/familiar", -66, (9, 10, 9, 11, 9))):
        result.append(f'<path d="M{x + 10} {top + 46}h28v4h-28z" fill="{COLORS["rail_tie"]}" opacity=".5"/>')
        for index, frame in enumerate(order):
            css = "idle" if index == 4 else f"s{index}"
            result.append(f'<g class="{css}">{pictures.crop(name, (frame * 24, 0, 24, 24), x, top)}</g>')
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
        w, h = pictures.size(name)
        if frame is not None:
            picture = pictures.crop(name, (frame * 24, 0, 24, 24), 18, y, 1)
        else:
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
              f"@keyframes idle{{0%{{opacity:0}}{WALK_END:.1%},100%{{opacity:1}}}}.idle{{animation:idle {SECONDS}s {step}}}"]
    # A step takes an eighth of a second in the game. Walking ends in the last sign's month.
    for n in range(4):
        shown = f"{n * 25}%{{opacity:1}}{(n + 1) * 25}%{{opacity:0}}"
        before = "0%{opacity:0}" if n else ""
        after = "" if n == 3 else "100%{opacity:0}"
        frames.append(f"@keyframes s{n}{{{before}{shown}{after}}}"
                      f".s{n}{{animation:s{n} .5s {step};animation-iteration-count:{int(SECONDS * WALK_END / 0.5)}}}")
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
        ".s0,.s1,.s2,.s3,.f21,.f31,.f32{opacity:0}"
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
