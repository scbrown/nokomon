"""Export the familiar's sheets, SpriteFrames and portraits, one for each look, with Pixelsrc 0.14.1.

All looks come from the same drawings: what it has learned only swaps the palette. The
source has one full palette and, for each thing learned, a palette with only the colors
that its mark changes. The marks change different colors, so every combination of them is
put together here and none is written down by hand. A new mark is one more name in MARKS.
The SpriteFrames share their animation names, so showing something learned is one
assignment to `sprite_frames`.
"""
from itertools import combinations
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # keep the import below from leaving a cache folder
from export_player import ROOT, objects

SOURCE = ROOT / "art/pxl/characters/familiar.pxl"
OUT = ROOT / "assets/gen/familiar"
SIZE = 24
# What it can learn, in the order in which a look names them: familiar_glow_track.
MARKS = ("glow", "burrow", "track", "swim")


def looks(content):
    """The palette of every look, by its name."""
    palettes = {o["name"]: o["colors"] for o in content if o["type"] == "palette"}
    marks = {mark: palettes[f"familiar_{mark}"] for mark in MARKS}
    for one, other in combinations(MARKS, 2):
        shared = marks[one].keys() & marks[other].keys()
        if shared:
            sys.exit(f"{one} and {other} both change {sorted(shared)}, so one would hide the other")
    return {
        "_".join(["familiar", *learned]): palettes["familiar"] | {k: v for mark in learned for k, v in marks[mark].items()}
        for count in range(len(MARKS) + 1) for learned in combinations(MARKS, count)
    }


def sprite_frames(texture, names, animations):
    lines = [f'[gd_resource type="SpriteFrames" load_steps={len(names) + 2} format=3]', '',
             f'[ext_resource type="Texture2D" path="res://assets/gen/familiar/{texture}.png" id="1"]', '']
    for index in range(len(names)):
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
    names = sorted(o["name"] for o in content if o["type"] == "sprite" and o["size"] == [SIZE, SIZE])
    animations = sorted((o for o in content if o["type"] == "animation"), key=lambda o: o["name"])
    sheet = {"type": "composition", "name": "familiar_sheet", "size": [SIZE * len(names), SIZE],
             "layers": [{"sprite": name, "x": i * SIZE, "y": 0} for i, name in enumerate(names)]}
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as directory:
        subprocess.run([pxl, "validate", "--strict", str(SOURCE)], check=True)
        for look, colors in looks(content).items():
            # The same drawings behind the palette of this look.
            drawing = [o for o in content if o["type"] != "palette"]
            source = Path(directory) / f"{look}.pxl"
            source.write_text("\n".join(map(json.dumps, [{"type": "palette", "name": "familiar", "colors": colors}, *drawing, sheet])))
            render = [pxl, "render", "--strict", "--no-project", str(source)]
            subprocess.run([*render, "--composition", "familiar_sheet", "-o", str(OUT / f"{look}.png")], check=True)
            portrait = look.replace("familiar", "familiar_portrait", 1)
            subprocess.run([*render, "--sprite", "familiar_portrait", "-o", str(OUT.parent / f"{portrait}.png")], check=True)
            (OUT / f"{look}_frames.tres").write_text(sprite_frames(look, names, animations))


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
