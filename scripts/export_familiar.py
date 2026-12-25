"""Export the familiar's sheet, SpriteFrames and portrait, and its marks, with Pixelsrc 0.14.1.

What it has learned only swaps colors: the source has one full palette and, for each thing
learned, a palette with only the colors that its mark changes. A mark is drawn as a sheet
of its own, on which only what it changes is not transparent. The game lays the marks of
the present look over the plain sheet (src/game/familiar.gd), so one more mark is one more
name in MARKS and two small pictures, and not twice as many looks.

Each frame keeps its place in the sheet: familiar_order.txt beside it says where, and a new
frame goes to the end (scripts/sheet_order.py). The game asks for animations by name.
"""
from itertools import combinations
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # keep the import below from leaving a cache folder
from export_player import ROOT, objects
import sheet_order

SOURCE = ROOT / "art/pxl/characters/familiar.pxl"
OUT = ROOT / "assets/gen/familiar"
ORDER = OUT / "familiar_order.txt"
SIZE = 24
# What it can learn, as in Familiar.MARKS.
MARKS = ("glow", "burrow", "track", "swim", "move", "reveal", "glide", "listen")


def marks(content):
    """For each mark the palette that shows nothing but what it changes."""
    palettes = {o["name"]: o["colors"] for o in content if o["type"] == "palette"}
    changes = {mark: palettes[f"familiar_{mark}"] for mark in MARKS}
    for one, other in combinations(MARKS, 2):
        shared = changes[one].keys() & changes[other].keys()
        if shared:
            sys.exit(f"{one} and {other} both change {sorted(shared)}, so one would hide the other")
    return {mark: dict.fromkeys(palettes["familiar"], "transparent") | changes[mark] for mark in MARKS}


def sheet(content, order=ORDER):
    """The frames in their places (None where one was taken out), and the animations by name."""
    drawn = sorted(o["name"] for o in content if o["type"] == "sprite" and o["size"] == [SIZE, SIZE])
    names = sheet_order.places(order, drawn, "familiar.png")
    return names, sorted((o for o in content if o["type"] == "animation"), key=lambda o: o["name"])


def sprite_frames(names, animations):
    lines = [f'[gd_resource type="SpriteFrames" load_steps={sum(map(bool, names)) + 2} format=3]', '',
             '[ext_resource type="Texture2D" path="res://assets/gen/familiar/familiar.png" id="1"]', '']
    for index, name in enumerate(names):
        if name is None:
            continue
        lines += [f'[sub_resource type="AtlasTexture" id="{index + 1}"]', 'atlas = ExtResource("1")',
                  f'region = Rect2({index * SIZE}, 0, {SIZE}, {SIZE})', '']
    entries = []
    for anim in animations:
        frames = ', '.join('{"duration": 1.0, "texture": SubResource("' + str(names.index(name) + 1) + '")}'
                           for name in anim["frames"])
        entries.append('{"frames": [' + frames + '], "loop": true, "name": &"' + anim["name"]
                       + '", "speed": ' + str(1000.0 / anim["duration"]) + '}')
    lines += ['[resource]', 'animations = [' + ',\n'.join(entries) + ']']
    return '\n'.join(lines) + '\n'


def export(pxl="pxl"):
    content = list(objects(SOURCE.read_text()))
    names, animations = sheet(content)
    whole = {"type": "composition", "name": "familiar_sheet", "size": [SIZE * len(names), SIZE],
             "layers": [{"sprite": name, "x": i * SIZE, "y": 0} for i, name in enumerate(names) if name]}
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as directory:
        subprocess.run([pxl, "validate", "--strict", str(SOURCE)], check=True)
        plain = next(o["colors"] for o in content if o["type"] == "palette" and o["name"] == "familiar")
        drawing = [o for o in content if o["type"] != "palette"]

        def render(name, colors, sheet_out, portrait_out):
            # The same drawings behind the palette of this picture.
            source = Path(directory) / f"{name}.pxl"
            source.write_text("\n".join(map(json.dumps, [{"type": "palette", "name": "familiar", "colors": colors}, *drawing, whole])))
            command = [pxl, "render", "--strict", "--no-project", str(source)]
            subprocess.run([*command, "--composition", "familiar_sheet", "-o", str(sheet_out)], check=True)
            subprocess.run([*command, "--sprite", "familiar_portrait", "-o", str(portrait_out)], check=True)

        render("familiar", plain, OUT / "familiar.png", OUT.parent / "familiar_portrait.png")
        for mark, colors in marks(content).items():
            render(mark, colors, OUT / f"mark_{mark}.png", OUT / f"portrait_mark_{mark}.png")
    (OUT / "familiar_frames.tres").write_text(sprite_frames(names, animations))


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
