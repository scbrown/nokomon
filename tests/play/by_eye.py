#!/usr/bin/env python3
"""Play a new game from a list of keys, for somebody who chooses them from the pictures.

Usage: tests/play/by_eye.py KEYS FOLDER [--from LINE] [--godot PATH] [--size WIDTHxHEIGHT]

KEYS is a text file. Each line is one thing that a person does; # begins a comment:

    look NAME          take the picture FOLDER/NAME.png
    peek NAME          the same, but `to` still means the picture before it
    tap KEY [TIMES]    press a key of the keyboard, such as F, Enter or Escape
    type WORD          write a name
    hold WASD SECONDS  walk; two letters at once walk at a slant
    to X Y [REACH]     walk to a place in the last picture, in its pixels
    wait SECONDS
    read [LINES]       go on through a talk at the pace of somebody who reads it
    skip [LINES]       the same, without a look at it

The list is always played from New Game. Add a line, play it, look, add the next one.
--from takes only the pictures from that line on, which is faster. FOLDER/log.txt says
at which second what was done and which words came up. Times are times of play.

Runs the project itself, not a build, on a screen of its own. Import it first. The save
goes to a temporary folder.
"""

import argparse
import base64
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MARK = "eye: "
# What the engine says of this screen without a monitor, and of a game that is cut off.
OF_THE_SCREEN = ("V-Sync", "at exit")


def say(event):
    at = f"{event.get('seconds', 0):7.1f}  "
    if "did" in event:
        return f"{at}> {event['did']}   [{event['screen']} {event['at']}]"
    if "text" in event:
        return at + '    "' + event["text"].replace("\n", " ") + '"'
    if "picture" in event:
        return f"{at}    picture {event['picture']}"
    if "screen" in event:
        return f"{at}  = {event['screen']}"
    return at + json.dumps(event)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("keys", type=Path)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--from", dest="first", type=int, default=0)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--size", default="1280x720")
    options = parser.parse_args()
    options.folder.mkdir(parents=True, exist_ok=True)
    log, has_ended, faults = [], False, []
    with tempfile.TemporaryDirectory() as home:
        game = subprocess.run(
            ["xvfb-run", "-a", "-s", f"-screen 0 {options.size}x24", options.godot, "--path", str(ROOT),
             "--rendering-driver", "opengl3", "--audio-driver", "Dummy", "--fixed-fps", "60",
             "--resolution", options.size, "--script", "res://tests/play/by_eye.gd",
             "--", str(options.keys.resolve()), str(options.first)],
            env=os.environ | {"XDG_DATA_HOME": home, "XDG_CONFIG_HOME": home, "LIBGL_ALWAYS_SOFTWARE": "1"},
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=1500,
        )
    for line in game.stdout.splitlines():
        if not line.startswith(MARK):
            if ("ERROR" in line or "WARNING" in line) and not any(words in line for words in OF_THE_SCREEN):
                faults.append(line)
            continue
        event = json.loads(line[len(MARK):])
        if "png" in event:
            (options.folder / f"{event['picture']}.png").write_bytes(base64.b64decode(event.pop("png")))
        has_ended = has_ended or "end" in event
        log.append(say(event))
    (options.folder / "log.txt").write_text("\n".join(log + faults) + "\n")
    print("\n".join(log[-60:] + faults))
    if not has_ended:
        print(game.stdout[-3000:], file=sys.stderr)
    return 0 if has_ended and not faults else 1


if __name__ == "__main__":
    sys.exit(main())
