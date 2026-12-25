"""Export how a creature moves in battle, with Pixelsrc 0.14.1: one sheet of its frames and
the SpriteFrames that play them.

The source is art/pxl/creatures/<creature>_poses.pxl. Every animation there whose name ends
in "_motion" is taken over with the milliseconds of each frame, and is named in the game
after what lies between: "mossling_strike_motion" is "strike". A creature without such an
animation is left out. docs/book/src/making/battle-animation.md tells which there are.

The guardian is put together from parts that lie in its other file, so that file is read
with it. A part that is moved is cut off at the edge, which strict mode takes for an error
even where nothing is drawn, so only its sheet is not rendered strictly.

Each frame keeps its place in the sheet: <creature>_order.txt beside it says where, and a
new frame goes to the end (scripts/sheet_order.py), wherever its motion stands in the source.
"""
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True  # keep the import below from leaving a cache folder
import sheet_order

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets/gen/battle_motion"
COLUMNS = 8
ANIMATION = re.compile(
    r"\{type:'animation',name:'(\w+)_motion',frames:\[([^\]]*)\],\s*frame_durations:\[([^\]]*)\],loop:(true|false)\}"
)


def animations(creature, text):
    """[[name, [[frame, milliseconds], ...], whether it begins again], ...]"""
    result = []
    for name, frames, durations, loops in ANIMATION.findall(text):
        names = re.findall(r"'(\w+)'", frames)
        times = [int(time) for time in durations.split(",")]
        if len(names) != len(times):
            sys.exit(f"{name}_motion has {len(names)} frames and {len(times)} durations")
        result.append([name.removeprefix(f"{creature}_"), list(zip(names, times)), loops == "true"])
    if len(result) != len(re.findall(r"name:'\w+_motion'", text)):
        sys.exit(f"{creature}: write each motion as the others are written, or it is not found")
    return result


def sprite_frames(creature, names, size, motions):
    lines = [f'[gd_resource type="SpriteFrames" load_steps={sum(map(bool, names)) + 2} format=3]', '',
             f'[ext_resource type="Texture2D" path="res://assets/gen/battle_motion/{creature}.png" id="1"]', '']
    for index, name in enumerate(names):
        if name is None:
            continue
        x, y = index % COLUMNS * size[0], index // COLUMNS * size[1]
        lines += [f'[sub_resource type="AtlasTexture" id="{index + 1}"]', 'atlas = ExtResource("1")',
                  f'region = Rect2({x}, {y}, {size[0]}, {size[1]})', '']
    entries = []
    for name, frames, loops in motions:
        # At a speed of 1 a duration is in seconds.
        shown = ', '.join(f'{{"duration": {time / 1000}, "texture": SubResource("{names.index(frame) + 1}")}}'
                          for frame, time in frames)
        entries.append(f'{{"frames": [{shown}], "loop": {str(loops).lower()}, "name": &"{name}", "speed": 1.0}}')
    lines += ['[resource]', 'animations = [' + ',\n'.join(entries) + ']']
    return '\n'.join(lines) + '\n'


def sheet(creature, text, order=None):
    """The frames in their places (None where one was taken out), the size of one, and the motions."""
    motions = animations(creature, text)
    drawn = dict.fromkeys(frame for _, frames, _ in motions for frame, _ in frames)
    names = sheet_order.places(order or OUT / f"{creature}_order.txt", drawn, f"{creature}.png") if motions else []
    size = tuple(map(int, re.search(r"type: ?'sprite'.*?size: ?\[(\d+),\s*(\d+)\]", text, re.DOTALL).groups()))
    return names, size, motions


def export(pxl="pxl"):
    OUT.mkdir(parents=True, exist_ok=True)
    for source in sorted((ROOT / "art/pxl/creatures").glob("*_poses.pxl")):
        creature = source.name.removesuffix("_poses.pxl")
        text = source.read_text()
        if not animations(creature, text):
            continue
        names, (width, height), motions = sheet(creature, text)
        layers = ",".join(f"{{sprite:'{name}',x:{i % COLUMNS * width},y:{i // COLUMNS * height}}}"
                          for i, name in enumerate(names) if name)
        area = [COLUMNS * width, math.ceil(len(names) / COLUMNS) * height]
        in_parts = "type: 'composition'" in text
        if in_parts:
            text = source.with_name(f"{creature}.pxl").read_text() + text
        with tempfile.TemporaryDirectory() as directory:
            whole = Path(directory) / source.name
            whole.write_text(f"{text}\n{{type:'composition',name:'sheet',size:{area},layers:[{layers}]}}\n")
            command = [pxl, "render", *([] if in_parts else ["--strict"]), "--no-project", str(whole),
                       "--composition", "sheet", "-o", str(OUT / f"{creature}.png")]
            done = subprocess.run(command, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True)
            if done.returncode:
                sys.exit(f"{creature}: {done.stderr}")
        (OUT / f"{creature}_frames.tres").write_text(sprite_frames(creature, names, (width, height), motions))


if __name__ == "__main__":
    export(sys.argv[1] if len(sys.argv) > 1 else "pxl")
