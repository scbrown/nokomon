#!/usr/bin/env python3
"""Adds the link to a finished build, from outside. The build itself is not changed.

    files(project, ...)       the files that the game gets: name -> bytes
    page(index_html, names)   for the web: a page that hands them to the engine
    beside(folder, ...)       for a desktop: writes them beside a copy of the build

The workshop uses the first two. From a shell, for a copy of the Linux build:

    tools/live/game/add_to_build.py FOLDER ws://127.0.0.1:8765/live [CODE [PLAYER]]
    tools/live/game/add_to_build.py FOLDER workshop.example.home [CODE [PLAYER]]

With the name of a workshop instead of its address the game looks for it in the house when it starts, and asks
the player. It is the name in the certificate of the workshop, and the game takes no other.

live_sources.zip holds the code of the project as text, because a build has it only in a form
that cannot be changed while the game runs. Take the project at the commit that was built, or
with the changes that shall be there from the beginning. Whatever is in there runs in the game.
If it has a class that the build does not know, the game starts without it, and says so in its hello.
"""

import io
import json
import re
import sys
import zipfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[2]
SOURCES = "live_sources.zip"
# In there: the names of all classes. A build cannot learn a new one.
CLASSES = "live_classes.txt"
OVERRIDE = "override.cfg"
LINK = "live_link.gd"
# The glob in files() cannot tell us when a script loaded by LiveLink or its panel is missing.
REQUIRED_FILES = (
    OVERRIDE, SOURCES, LINK, "live_ears.gd", "live_pictures.gd", "live_scripts.gd",
    "live_looks.gd", "live_places.gd", "live_hands.gd", "live_sounds.gd",
    "live_speech.gd", "talk_panel.gd", "live_field.gd", "live_finder.gd",
)
# The name of a workshop, with a dot in it and never an address, as live_finder.gd takes it.
HOST = re.compile(r"(?=.{1,40}\Z)([a-z0-9]+(-+[a-z0-9]+)*\.)+[a-z][a-z0-9]+")
# Where the live game keeps its own save, beside the one of the ordinary game.
USER_FOLDER = "Nokomon live"


def sources(project=PROJECT):
    """The text of every script, each with a note that leads the engine to it and not to
    what the build has in its place."""
    packed = io.BytesIO()
    classes = []
    with zipfile.ZipFile(packed, "w", zipfile.ZIP_DEFLATED) as files:
        for path in sorted((Path(project) / "src").rglob("*.gd")):
            name = path.relative_to(project).as_posix()
            files.writestr(name, path.read_bytes())
            classes += re.findall(r"^class_name (\w+)", path.read_text(encoding="utf-8"), re.M)
            files.writestr(name + ".remap", f'[remap]\n\npath="res://{name}"\n')
        files.writestr(CLASSES, "\n".join(classes))
    return packed.getvalue()


def autoloads(project=PROJECT):
    """The game's own, as they stand in project.godot: [(name, value), ...]."""
    text = (Path(project) / "project.godot").read_text(encoding="utf-8")
    section = text.split("\n[autoload]\n", 1)[1].split("\n[", 1)[0]
    return re.findall(r'^(\w+)=(".*")$', section, re.M)


def override(project=PROJECT, code="", address="", commit="", folder="/", player=1, room="", reports=False, host=""):
    """The settings that add the link. It has to come before the autoloads of the game, so those
    are taken away and added again after it. Each player has a save of their own."""
    host = host.lower()
    if host and (address or not HOST.fullmatch(host)):
        raise ValueError("the game needs either an address, or the name in the certificate of the workshop, such as workshop.example.home")
    save = USER_FOLDER + (f" {player}" if player != 1 else "")
    if ".private-" in room:
        save = USER_FOLDER + " " + room
    own = autoloads(project)
    lines = ["[autoload]", *(f"{name}=null" for name, _ in own)]
    lines.append(f"LiveLink={json.dumps('*' + folder + LINK)}")
    lines += [f"{name}={value}" for name, value in own]
    lines += [
        "[live]", *(f"{name}={json.dumps(value)}" for name, value in (("address", address), ("code", code), ("commit", commit), ("room", room))),
        *([f"host={json.dumps(host)}"] if host else []),
        *(["reports=true"] if reports else []),
        "[application]", "config/use_custom_user_dir=true", f"config/custom_user_dir_name={json.dumps(save)}",
        "[audio]", "driver/enable_input=true",
        # So that an error says where in the game it came from.
        "[debug]", "settings/gdscript/always_track_call_stacks=true",
    ]
    return "\n".join(lines) + "\n"


def files(project=PROJECT, code="", address="", commit="", folder="/", player=1, room="", reports=False, host=""):
    """All that the game gets. `address` is that of the WebSocket; on a page nothing means the
    page's own server, with the path /live. A desktop build can have `host` instead: then the game looks for the
    workshop of exactly this name in the house. `folder` is where the files will be, `player` the number of
    the player, and `room` what the workshop calls the room of whom the page is made for. With `reports` the form for
    bug reports sends to the workshop."""
    added = {path.name: path.read_bytes() for path in sorted(HERE.glob("*.gd"))}
    added[SOURCES] = sources(project)
    added[OVERRIDE] = override(project, code, address, commit, folder, player, room, reports, host).encode()
    return added


def page(index_html, names, prefix="/", private=False):
    """The index.html of the build, but the engine also gets the files with these names, which the
    server has under `prefix`."""
    start = "const engine = new Engine(GODOT_CONFIG);"
    if index_html.count(start) != 1:
        raise ValueError("this page does not start the engine as expected")
    loads = [f"engine.preloadFile({json.dumps(prefix + name)}, {json.dumps('/' + name)})" for name in names]
    if private:
        # Keep the browser's existing user filesystem out of this game. Wait for every
        # overlay (especially override.cfg) before letting Godot start.
        added = """
const readyPrivate = Promise.all([
%s
]);
const startPrivate = engine.startGame.bind(engine);
engine.startGame = (...args) => readyPrivate.then(() => startPrivate(...args));
""" % ",\n".join(loads)
        return index_html.replace(start, "GODOT_CONFIG.persistentPaths = [];\n" + start + added)
    return index_html.replace(start, start + "".join(f"\n{load};" for load in loads))


def beside(folder, **settings):
    """Write the files into a copy of a desktop build."""
    folder = Path(folder).resolve()
    if any((folder / name).exists() for name in (".git", "project.godot")):
        raise ValueError("this is the project, not a copy of a build")
    for name, content in files(folder=folder.as_posix() + "/", **settings).items():
        (folder / name).write_bytes(content)


if __name__ == "__main__":
    if len(sys.argv) not in (3, 4, 5):
        sys.exit(__doc__)
    where = {"address" if "://" in sys.argv[2] else "host": sys.argv[2]}
    beside(sys.argv[1], **where, code=sys.argv[3] if len(sys.argv) > 3 else "", player=int(sys.argv[4]) if len(sys.argv) > 4 else 1)
