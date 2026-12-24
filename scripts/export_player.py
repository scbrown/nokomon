"""Export a deterministic player atlas and SpriteFrames with Pixelsrc 0.14.1."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/gen/player"


def objects(text):
    decoder = json.JSONDecoder()
    while text.strip():
        obj, end = decoder.raw_decode(text.lstrip())
        yield obj
        text = text.lstrip()[end:]


def export(pxl="pxl"):
    palette = next(objects((ROOT / "art/pxl/palettes/earthy.pxl").read_text()))
    content = list(objects((ROOT / "art/pxl/characters/player.pxl").read_text()))
    used = {key for obj in content for key in obj.get("regions", {})}
    palette["colors"] = {k: v for k, v in palette["colors"].items() if k in used}
    sprites = sorted((obj for obj in content if obj["type"] == "sprite"), key=lambda o: o["name"])
    animations = sorted((obj for obj in content if obj["type"] == "animation"), key=lambda o: o["name"])
    sheet = {"type": "composition", "name": "player_sheet", "size": [24 * len(sprites), 24],
             "layers": [{"sprite": obj["name"], "x": i * 24, "y": 0} for i, obj in enumerate(sprites)]}
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / "player.pxl"
        source.write_text(json.dumps(palette) + "\n" + "\n".join(json.dumps(o) for o in content + [sheet]))
        subprocess.run([pxl, "validate", "--strict", str(source)], check=True)
        OUT.mkdir(parents=True, exist_ok=True)
        subprocess.run([pxl, "render", "--strict", "--no-project", str(source), "--composition", "player_sheet",
                        "-o", str(OUT / "player.png")], check=True)
    # The CLI atlas export omits SpriteFrames, also in 0.14.1; emit Godot's text resource directly.
    lines = [f'[gd_resource type="SpriteFrames" load_steps={len(sprites) + 2} format=3]',
             '', '[ext_resource type="Texture2D" path="res://assets/gen/player/player.png" id="1"]', '']
    ids = {}
    for index, sprite in enumerate(sprites):
        ids[sprite["name"]] = str(index + 1)
        lines += [f'[sub_resource type="AtlasTexture" id="{index + 1}"]', 'atlas = ExtResource("1")',
                  f'region = Rect2({index * 24}, 0, 24, 24)', '']
    entries = []
    for anim in animations:
        frames = ', '.join('{"duration": 1.0, "texture": SubResource("' + ids[name] + '")}' for name in anim["frames"])
        entries.append('{"frames": [' + frames + '], "loop": true, "name": &"' + anim["name"] + '", "speed": ' + str(1000.0 / anim["duration"]) + '}')
    lines += ['[resource]', 'animations = [' + ',\n'.join(entries) + ']']
    (OUT / "player_frames.tres").write_text('\n'.join(lines) + '\n')


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
