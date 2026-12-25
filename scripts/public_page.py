#!/usr/bin/env python3
"""Make the public page, a front page with the game behind it, from the web build.

Usage: scripts/public_page.py [--commit COMMIT] [--licences FILE] [--sound-pack FOLDER] [--without-book]

Run scripts/build_game.sh web and scripts/shown.py first. The page replaces build/page/, and
tests/tools/play_page.py plays it. The book of the game lies beside it in book/, and in shown/
the pictures of the game for the book and the README; without them, or with old ones, no page
is made. --without-book is for trying the page alone. --commit names on the page what the build was made
from. The licences are written by the Godot of that build unless --licences gives them.

* Nothing on the page comes from another host.
* index.html is the only name that stays. Every other name holds the version, which is
  made from the contents of all files. So a browser that has kept a file of an older
  page never puts it together with a newer one.
* The host sends the game as large as it is, so it is compressed here, and the page
  unpacks it.
* The page is refused if a sound in the build is not one that scripts/make_sounds.py has
  made: a recording has an owner, and what was public once cannot be taken back. Whoever
  has the right to publish a sound pack names its folder with --sound-pack. Then the files
  of exactly that pack may be in the build as well, and the page says who made them.

Needs only Python, and Godot for the licences.
"""

import argparse
import array
import base64
import functools
import gzip
import hashlib
import html
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import make_sounds
import shown

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build/web"
PAGE = ROOT / "build/page"
TEMPLATE = Path(__file__).with_suffix(".html")
PICTURE = ROOT / "docs/assets/page/town.png"
ADDRESS = "https://scbrown.github.io/nokomon/"
SOURCE = "https://github.com/scbrown/nokomon"
# Small pictures of the game that are written into the page itself.
SMALL_PICTURES = {
    "ICON": "assets/gen/mossling_idle_0.png",
    "FRAME": "assets/gen/satchel_frame_pockets.png",
    "BUTTON": "assets/gen/satchel_button.png",
    "BUTTON_CHOSEN": "assets/gen/satchel_button_hover.png",
}
# The scripts of the engine, by how their names go on after that of the game.
SCRIPTS = (".js", ".audio.worklet.js", ".audio.position.worklet.js")
PACKED = (".wasm", ".pck")

# What Godot puts into a game that is no sound. Anything else has to be looked at first.
SILENT = {
    ".binary", ".bin", ".cfg", ".ctex", ".fontdata", ".gdc", ".gdshader", ".import", ".json", ".remap", ".res", ".scn", ".txt",
}
# What it makes of a .wav.
SOUND_ENDING = ".sample"
# Names, lengths and fingerprints of a pack, written by the build.
PACK_LIST = "sound_pack/list.json"
# A sound has fewer bytes than this around it, for its length, its rate and its loop.
AROUND_SOUND = 1000
SOUND_STARTS = (b"OggS", b"ID3", b"fLaC", b"FORM", b"MThd", b"GDPC", b"RIFF", b"\xff\xfb", b"\xff\xf3", b"\xff\xf2")
# A resource names the class of a sound before the path of its file. Without such a path
# the sound itself is inside.
SOUND_CLASS = re.compile(rb"(?:AudioStream\w*|OggPacketSequence)\0(?!....res://assets/sound/)", re.DOTALL)


class Refused(Exception):
    pass


def read_pack(data):
    """Path -> contents of every file in a .pck of Godot 4.5 or later."""
    magic, version, _major, _minor, _patch, flags = struct.unpack_from("<4s5I", data)
    if magic != b"GDPC" or version != 4 or flags & ~2:
        raise Refused("index.pck is not a game file that this script can read")
    base, at = struct.unpack_from("<QQ", data, 24)
    (count,) = struct.unpack_from("<I", data, at)
    at += 4
    files = {}
    for _ in range(count):
        (length,) = struct.unpack_from("<I", data, at)
        path = data[at + 4:at + 4 + length].rstrip(b"\0").decode()
        at += 4 + length
        start, size = struct.unpack_from("<QQ", data, at)
        at += 36  # With a checksum and flags.
        files[path.removeprefix("res://")] = data[base + start:base + start + size]
    return files


@functools.cache
def own_sounds():
    """The sounds of assets/sound/ as Godot packs them."""
    result = []
    for name in make_sounds.SOUNDS:
        path = make_sounds.path_of(name)
        if path.suffix == ".tres":
            result.append(base64.b64decode(re.search(rb'PackedByteArray\("([^"]*)"\)', path.read_bytes())[1]))
        else:
            with wave.open(str(path)) as file:
                samples = array.array("h", file.readframes(file.getnframes()))
            if sys.byteorder == "big":
                samples.byteswap()
            result.append(make_sounds.qoa(samples, file.getframerate()))
    return result


def foreign_sounds(files, pack=frozenset()):
    """What is wrong with the sounds in a game: only our own ones and those of `pack`, a set of
    contents, may be there."""
    own = own_sounds()
    problems = []
    for path, content in files.items():
        ending = Path(path).suffix
        if pack and path.startswith("sound_pack/") and (content in pack or path == PACK_LIST):
            continue
        if path.startswith("sound_pack/") or ending not in SILENT | {SOUND_ENDING}:
            problems.append(f"{path} may be a sound that is not our own")
        elif content.startswith(SOUND_STARTS):
            problems.append(f"{path} is a sound that is not our own")
        elif ending == SOUND_ENDING or SOUND_CLASS.search(content):
            if not any(sound in content and len(content) - len(sound) < AROUND_SOUND for sound in own):
                problems.append(f"{path} holds a sound that is not our own, or not as it is now in assets/sound/")
    return problems


def read_config(build):
    """What the exported page tells the engine."""
    found = re.search(r"GODOT_CONFIG = (\{.*?\});", (build / "index.html").read_text(encoding="utf-8"))
    if not found:
        raise Refused("index.html does not start the engine as expected")
    return json.loads(found[1])


def game_name():
    """The only place that has it."""
    return re.search(r'^config/name="(.+)"$', (ROOT / "project.godot").read_text(encoding="utf-8"), re.MULTILINE)[1]


def for_script(value):
    return json.dumps(value).replace("<", "\\u003c")


def make_page(build, licences, commit="", has_pack=False):
    """Name -> contents of every file of the page."""
    config = read_config(build)
    parts = {ending: (build / f"index{ending}").read_bytes() for ending in SCRIPTS}
    parts |= {ending: gzip.compress((build / f"index{ending}").read_bytes(), 9, mtime=0) for ending in PACKED}
    parts |= {"town.png": PICTURE.read_bytes(), "licences.txt": licences}
    small = {
        name: "data:image/png;base64," + base64.b64encode((ROOT / path).read_bytes()).decode()
        for name, path in SMALL_PICTURES.items()
    }
    template = TEMPLATE.read_text(encoding="utf-8")

    contents = hashlib.sha256()
    for part in (template, commit, json.dumps(config), *small.values(), *parts.values()):
        part = part if isinstance(part, bytes) else part.encode()
        contents.update(b"%d:" % len(part) + part)
    version = contents.hexdigest()[:12]

    game = f"game-{version}"
    names = {ending: game + ending for ending in SCRIPTS}
    # Not .gz, or a host could unpack them on the way.
    names |= {ending: f"{game}-{ending[1:]}.bin" for ending in PACKED}
    names |= {"town.png": f"town-{version}.png", "licences.txt": f"licences-{version}.txt"}

    config["executable"] = game
    config["fileSizes"] = {name.replace("index", game, 1): size for name, size in config["fileSizes"].items()}
    total = sum(len(parts[ending]) for ending in PACKED)
    made_from = ""
    if commit:
        made_from = f' Made from <a href="{SOURCE}/commit/{html.escape(commit)}">{html.escape(commit[:8])}</a>.'
    values = {
        **small,
        "NAME": html.escape(game_name()),
        "ADDRESS": ADDRESS,
        "SOURCE": SOURCE,
        "PICTURE": names["town.png"],
        "LICENCES": names["licences.txt"],
        "MEGABYTES": str(round(total / 1e6)),
        "MADE_FROM": made_from,
        "SOUNDS": " The storyteller and some of the sounds are made with ElevenLabs." if has_pack else "",
        "CONFIG": for_script(config),
        "PACKED": for_script({game + ending: names[ending] for ending in PACKED}),
        "TOTAL": str(total),
    }
    page = re.sub(r"\{\{(\w+)\}\}", lambda match: values[match[1]], template)
    # The empty file tells the host to send all files as they are.
    return {"index.html": page.encode(), ".nojekyll": b"", **{names[part]: content for part, content in parts.items()}}


def write_licences(tools):
    """Godot knows its own parts and their licences."""
    editors = sorted(tools.glob("Godot_v*_linux.x86_64"))
    if len(editors) != 1:
        raise Refused(f"there is no Godot in {tools}; run scripts/build_game.sh web")
    env = {key: value for key, value in os.environ.items() if key not in ("DISPLAY", "WAYLAND_DISPLAY")}
    env |= dict.fromkeys(("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"), str(tools / "xdg"))
    with tempfile.TemporaryDirectory(prefix="nokomon-licences-") as folder:
        file = Path(folder) / "licences.txt"
        done = subprocess.run(
            [editors[0], "--headless", "--path", ROOT, "--script", "res://scripts/licences.gd", "--", file],
            env=env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=120,
        )
        if done.returncode or "ERROR" in done.stdout or not file.is_file():
            raise Refused("Godot wrote no licences:\n" + done.stdout)
        return file.read_bytes()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--commit", default="", help="the commit that the build was made from")
    parser.add_argument("--licences", type=Path, help="a file with the licences, instead of asking Godot")
    parser.add_argument("--sound-pack", type=Path, help="the pack in the build, if you have the right to publish it")
    parser.add_argument("--without-book", action="store_true", help="a page to try, not to publish")
    options = parser.parse_args()
    if options.commit and not re.fullmatch(r"[0-9a-f]{40}", options.commit):
        parser.error("--commit needs all 40 digits")
    if not (BUILD / "index.pck").is_file():
        parser.error("there is no web build; run scripts/build_game.sh web")
    try:
        pack = frozenset()
        if options.sound_pack:
            pack = frozenset(file.read_bytes() for file in options.sound_pack.rglob("*") if file.suffix in (".ogg", ".mp3", ".wav"))
        game = read_pack((BUILD / "index.pck").read_bytes())
        sounds = foreign_sounds(game, pack)
        if options.sound_pack and not any(path.startswith("sound_pack/") for path in game):
            sounds.append("the build has no sound pack")
        if sounds:
            raise Refused("\n".join(sounds))
        tools = Path(os.environ.get("NOKOMON_BUILD_TOOLS") or ROOT / "build/tools").resolve()
        licences = options.licences.read_bytes() if options.licences else write_licences(tools)
        files = make_page(BUILD, licences, options.commit, bool(pack))
        if not options.without_book:
            files |= shown.for_the_page()
    except (Refused, shown.Failed) as reason:
        print(f"No page was made: {reason}", file=sys.stderr)
        return 1
    shutil.rmtree(PAGE, ignore_errors=True)
    PAGE.mkdir(parents=True)
    for name, content in files.items():
        (PAGE / name).parent.mkdir(parents=True, exist_ok=True)
        (PAGE / name).write_bytes(content)
        if not name.startswith("book/"):
            print(f"{len(content):>9} {name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
