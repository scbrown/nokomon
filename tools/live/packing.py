"""The changes of a room as one file, a pack, which the finished game loads without a workshop.

It holds the messages that a game got, see docs/book/src/making/live.md. Two of the game's own
files are not taken over as they are, because the engine would run a script inside such a file:
an animation and the points for hats become plain lists. src/packs/ reads all this and
refuses whatever is not as it should be.
"""
import base64
import json
import re

import pixels
import resources

ENDING, FORMAT = ".nokopack", 1
# As in src/packs/pack_file.gd.
MOST_BYTES = 8 << 20
LONGEST_NAME, LONGEST_ABOUT, LONGEST_ID, LARGEST_PICTURE = 24, 120, 48, 512
POINTS = "assets/gen/creature_points.json"
NEVER = ("id", "is_instinct")
# First what is new, then what speaks of it.
ORDER = ("picture", "animation", "points", "sound", "set")
PART = re.compile(r'^\[sub_resource type="(\w+)" id="([^"]+)"\]\n((?:\w+ = [^\n]*\n)*)', re.MULTILINE)


class PackRefused(Exception):
    pass


def id_of(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:LONGEST_ID].strip("-")


def check_words(name, by, about):
    for what, words, longest in (("the name", name, LONGEST_NAME), ("the maker", by, LONGEST_NAME), ("--about", about, LONGEST_ABOUT)):
        if len(words) > longest:
            raise PackRefused(f"{what} has {len(words)} letters, and the list in the game has room for {longest}")
    if not id_of(name):
        raise PackRefused("a pack needs a name with letters from a to z or numbers, such as: Snowed-In Town")


def animation_of(path, text):
    """The message for a SpriteFrames file."""
    if not text.startswith('[gd_resource type="SpriteFrames"'):
        raise PackRefused(f"{path} is changed, and a pack cannot hold that kind of file")
    file = resources.DataFile(text)
    parts = {}
    for kind, number, lines in PART.findall(text):
        values = dict(line.split(" = ", 1) for line in lines.splitlines())
        if kind != "AtlasTexture" or set(values) != {"atlas", "region"}:
            raise PackRefused(f"{path} has a {kind} in it that no pack can hold")
        read = {name: resources.Reader(value, file.paths).value() for name, value in values.items()}
        parts[f"a part of the file: {number}"] = {"picture": read["atlas"], "part": read["region"]}
    animations = {}
    for one in file.get("animations"):
        frames = []
        for frame in one["frames"]:
            shown = parts.get(frame["texture"]) or {"picture": frame["texture"]}
            frames.append(shown | ({"long": frame["duration"]} if frame["duration"] != 1 else {}))
        animations[one["name"]] = {"speed": one["speed"], "loop": one["loop"], "frames": frames}
    return {"do": "animation", "path": f"res://{path}", "animations": animations}


def points_of(path, now, before):
    """The message for creature_points.json: only who differs from the game as it was built. None if nobody does."""
    now, before, found = json.loads(now), json.loads(before), {}
    for section, names in now.items():
        for name, value in names.items():
            if name not in before.get(section, {}):
                raise PackRefused(f"{name} has got points for hats, and a pack cannot add those to the game")
            if value != before[section][name]:
                found.setdefault(section, {})[name] = value
    return {"do": "points", "path": f"res://{path}", "points": found} if found else None


def message_of(path, now, before):
    """The message for one file of the game as it is now, or None if that is no change."""
    # Where the frames of a sheet lie is for the exporters, and nothing that a game shows.
    if now is None or now == before or path.endswith("_order.txt"):
        return None
    if path.endswith(".png"):
        return {"do": "picture", "path": f"res://{path}", "png": base64.b64encode(now).decode()}
    if path.startswith("assets/sound/"):
        return {"do": "sound", "path": f"res://{path}", "bytes": base64.b64encode(now).decode()}
    if path == POINTS:
        return points_of(path, now, before)
    if path.endswith(".tres"):
        return animation_of(path, now.decode())
    raise PackRefused(f"{path} is changed, and a pack cannot hold that kind of file")


def picture_of(messages):
    """What stands for the pack in the list: the smallest changed picture that shows something, or None."""
    pictures = [base64.b64decode(message["png"]) for message in messages if message["do"] == "picture"]
    pictures = [(pixels.size_of(png), png) for png in pictures]
    fitting = [(size[0] * size[1], png) for size, png in pictures if max(size) <= LARGEST_PICTURE]
    large = [one for one in fitting if one[0] >= 144]
    return min(large or fitting, key=lambda one: one[0])[1] if fitting else None


def packed(name, messages, by="", about="", made_for=""):
    """The bytes of the file, and its picture."""
    if not messages:
        raise PackRefused("nothing in the game is different, so there is nothing to pack")
    messages = sorted(messages, key=lambda message: ORDER.index(message["do"]))
    picture = picture_of(messages)
    pack = {"nokopack": FORMAT, "id": id_of(name), "name": name, "by": by, "about": about, "made_for": made_for}
    if picture:
        pack["picture"] = base64.b64encode(picture).decode()
    data = json.dumps(pack | {"changes": messages}, ensure_ascii=False, separators=(",", ":")).encode()
    if len(data) > MOST_BYTES:
        raise PackRefused(f"the pack has {len(data) / 1e6:.1f} MB, and the game takes {MOST_BYTES / 1e6:.1f}. Choose fewer changes with --only")
    return data, picture
