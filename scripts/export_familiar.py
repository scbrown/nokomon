"""Export the familiar's sheets and SpriteFrames, one for each look, with Pixelsrc 0.14.1.

All looks come from the same drawings: what it has learned only swaps the palette.
The SpriteFrames therefore share their animation names, and showing something
learned is one assignment to `sprite_frames`. The portraits are built by `pxl build`.
"""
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
# Output name and the palette swap that draws it.
STATES = {"familiar": []} | {
    look: ["--palette", f"familiar={look}"]
    for look in (
        "familiar_glow", "familiar_burrow", "familiar_glow_burrow",
        "familiar_track", "familiar_glow_track", "familiar_burrow_track", "familiar_glow_burrow_track",
    )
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
        layout = Path(directory) / "sheet.pxl"
        layout.write_text(json.dumps(sheet))
        subprocess.run([pxl, "validate", "--strict", str(SOURCE)], check=True)
        for state, swap in STATES.items():
            subprocess.run([pxl, "render", "--strict", "--no-project", *swap, str(SOURCE), str(layout),
                            "--composition", "familiar_sheet", "-o", str(OUT / f"{state}.png")], check=True)
            (OUT / f"{state}_frames.tres").write_text(sprite_frames(state, names, animations))


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
