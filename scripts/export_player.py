"""Export a deterministic player atlas and SpriteFrames with Pixelsrc 0.14.1.

Each frame keeps its place in the sheet: player_order.txt beside it says where, and a new
frame goes to the end (scripts/sheet_order.py). The game asks for animations by name.
"""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # keep the import below from leaving a cache folder
import sheet_order

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/gen/player"
ORDER = OUT / "player_order.txt"


def objects(text):
    decoder = json.JSONDecoder()
    while text.strip():
        obj, end = decoder.raw_decode(text.lstrip())
        yield obj
        text = text.lstrip()[end:]


def sheet(content, order=ORDER):
    """The frames in their places (None where one was taken out), and the animations by name."""
    names = sheet_order.places(order, sorted(obj["name"] for obj in content if obj["type"] == "sprite"), "player.png")
    return names, sorted((obj for obj in content if obj["type"] == "animation"), key=lambda o: o["name"])


def sprite_frames(names, animations):
    # The CLI atlas export omits SpriteFrames, also in 0.14.1; emit Godot's text resource directly.
    lines = [f'[gd_resource type="SpriteFrames" load_steps={sum(map(bool, names)) + 2} format=3]',
             '', '[ext_resource type="Texture2D" path="res://assets/gen/player/player.png" id="1"]', '']
    ids = {}
    for index, name in enumerate(names):
        if name is None:
            continue
        ids[name] = str(index + 1)
        lines += [f'[sub_resource type="AtlasTexture" id="{index + 1}"]', 'atlas = ExtResource("1")',
                  f'region = Rect2({index * 24}, 0, 24, 24)', '']
    entries = []
    for anim in animations:
        frames = ', '.join('{"duration": 1.0, "texture": SubResource("' + ids[name] + '")}' for name in anim["frames"])
        entries.append('{"frames": [' + frames + '], "loop": true, "name": &"' + anim["name"] + '", "speed": ' + str(1000.0 / anim["duration"]) + '}')
    lines += ['[resource]', 'animations = [' + ',\n'.join(entries) + ']']
    return '\n'.join(lines) + '\n'


def export(pxl="pxl"):
    palette = next(objects((ROOT / "art/pxl/palettes/earthy.pxl").read_text()))
    content = list(objects((ROOT / "art/pxl/characters/player.pxl").read_text()))
    used = {key for obj in content for key in obj.get("regions", {})}
    palette["colors"] = {k: v for k, v in palette["colors"].items() if k in used}
    names, animations = sheet(content)
    whole = {"type": "composition", "name": "player_sheet", "size": [24 * len(names), 24],
             "layers": [{"sprite": name, "x": i * 24, "y": 0} for i, name in enumerate(names) if name]}
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "player.pxl"
        source.write_text(json.dumps(palette) + "\n" + "\n".join(json.dumps(o) for o in content + [whole]))
        subprocess.run([pxl, "validate", "--strict", str(source)], check=True)
        OUT.mkdir(parents=True, exist_ok=True)
        subprocess.run([pxl, "render", "--strict", "--no-project", str(source), "--composition", "player_sheet",
                        "-o", str(OUT / "player.png")], check=True)
    (OUT / "player_frames.tres").write_text(sprite_frames(names, animations))


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
