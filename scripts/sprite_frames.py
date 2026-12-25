"""Read an animation of a SpriteFrames .tres by its name, as the game plays it.

    animation(path, "walk_right")   [Frame(picture, box, seconds), ...] in the order of the game

`path` may also be the text of such a file. `picture` is the res:// path of the picture the frame is cut from, `box` the part of it
(left, top, width, height), or None for the whole picture, and `seconds` how long the
frame is shown at the animation's speed. A name that the file does not have is an error
that says which names it has. Nothing outside the exporters counts frames in a sheet:
a sheet grows, and only the names stay where they are.
"""
from collections import namedtuple
from pathlib import Path
import re

Frame = namedtuple("Frame", "picture box seconds")
Animation = namedtuple("Animation", "frames speed loop")

ENTRY = re.compile(r'\{"frames": \[([^]]*)\], "loop": (true|false), "name": &"([^"]+)", "speed": ([\d.]+)\}')
SHOWN = re.compile(r'\{"duration": ([\d.]+), "texture": (Sub|Ext)Resource\("([^"]+)"\)\}')


class NoAnimation(LookupError):
    def __str__(self):
        return self.args[0]


def text_of(source):
    return source if isinstance(source, str) and source.startswith("[gd_resource") else Path(source).read_text()


def animations(source):
    """Every animation of the file: name -> Animation, with the seconds of each frame."""
    text = text_of(source)
    pictures = dict((id_, where) for where, id_ in re.findall(r'\[ext_resource [^]]*path="([^"]+)" id="([^"]+)"\]', text))
    parts = {}
    for part in text.split("[sub_resource ")[1:]:
        id_ = re.search(r'id="([^"]+)"', part)[1]
        atlas = re.search(r'atlas = ExtResource\("([^"]+)"\)', part)
        region = re.search(r"region = Rect2\(([\d., -]+)\)", part)
        if atlas and region:
            parts[id_] = (pictures[atlas[1]], tuple(int(float(n)) for n in region[1].split(",")))
    result = {}
    for shown, loop, name, speed in ENTRY.findall(text):
        frames = []
        for duration, kind, id_ in SHOWN.findall(shown):
            picture, box = parts[id_] if kind == "Sub" else (pictures[id_], None)
            frames.append(Frame(picture, box, float(duration) / float(speed)))
        result[name] = Animation(frames, float(speed), loop == "true")
    return result


def animation(source, name, called=None):
    """The frames of one animation by its name, or an error that says what is there. `called` names the file."""
    found = animations(source)
    if name not in found:
        called = called or (Path(source).name if isinstance(source, Path) or not source.startswith("[") else "this SpriteFrames")
        raise NoAnimation(f"{called} has no animation {name!r}; it has {', '.join(sorted(found)) or 'none'}")
    return found[name].frames
