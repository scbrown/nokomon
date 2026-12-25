#!/usr/bin/env python3
"""Tries a pack in the finished builds: one that the workshop has made from three live changes, and
some that were made to deceive.

Usage: tests/tools/pack_build.py [web] [linux] [--pictures FOLDER]

Run scripts/build_game.sh first, with Pixelsrc as `pxl` or in $PXL. The changes are made in a clone in a
temporary folder. The workshop is gone before the game starts, and the release build is not changed: only
pack_build.gd is added from outside, which tells what the game holds. All else goes by keys, and in the
browser by its own choice of a file. Displays and Chrome as in smoke_build.py. Needs Pillow.
"""
import argparse
import base64
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/live"))
import commands  # noqa: E402
import pixels  # noqa: E402
import smoke_build  # noqa: E402
import workshop  # noqa: E402
from smoke_build import ROOT, Failure, expect_clean_log, wait_for  # noqa: E402

PROBE = Path(__file__).with_suffix(".gd")
CREATURE = "src/data/creatures/mossling.tres"
HOUSE = "assets/gen/scenery_house_red_lit.png"
SOUND = "assets/sound/menu/choose.wav"
NAME, ID, ATTACK = "Blue Roofs", "blue-roofs", 23
USER = "godot/app_userdata/Nokomon"
# What the engine has to say of a broken picture, before the game leaves it out.
BROKEN_PICTURE = ("IDA[00]: bad header", 'Condition "!success"', 'Condition "err" is true. Returning: Ref<Image>()', 'Condition "image.is_null()"',
                  "(drivers/png/", "_load_from_buffer (core/io/image.cpp")
OVERRIDE = '[autoload]\nPackBuild="*%s"\n'


def expect(condition, message):
    if not condition:
        raise Failure(message)


def make_pack(work):
    """Three changes in a workshop, as an agent makes them, and the file that `pack` makes of them."""
    project = work / "project"
    subprocess.run(["git", "clone", "--quiet", "--shared", str(ROOT), str(project)], check=True)
    room = workshop.make_room(work / "home", project, pxl=os.environ.get("PXL", "pxl"))

    def do(name, **told):
        answer = room.do(name, commands.checked(name, told))
        print(f"  {name}: {answer.short}")
        return answer.data

    folder = room.checkout.folder
    drawing = folder / "art/pxl/world/scenery.pxl"
    drawing.write_text(drawing.read_text().replace("roof:'#8d4b31'", "roof:'#2f55c8'", 1))
    do("draw", file="art/pxl/world/scenery.pxl")
    do("set", file=CREATURE, property="attack", value=str(ATTACK))
    shutil.copyfile(folder / "assets/sound/menu/confirm.wav", folder / SOUND)
    do("sound", file=SOUND)
    made = Path(room.do("pack", {"name": NAME, "by": "Somebody", "about": "The roofs are blue."}).data["file"])
    data = made.read_bytes()
    print(f"  {made.name}: {len(data)} bytes, {[message['do'] for message in json.loads(data)['changes']]}")
    return data


def deceivers():
    """Name -> the bytes of a file that is no good pack. Each would also change a value that is looked at."""
    small = pixels.write(4, 4, [b"\xff\0\0\xff" * 4] * 4)
    house = "res://" + HOUSE
    script = '[gd_resource type="Resource" load_steps=2 format=3]\n[sub_resource type="GDScript" id="1"]\n' \
             'script/source = "extends Resource\nfunc _init():\n\tprint(\\"deceived\\")\n"\n[resource]\nscript = SubResource("1")\n'

    def png(path, data):
        return {"do": "picture", "path": path, "png": base64.b64encode(data).decode()}

    def value(key, what):
        return {"do": "set", "path": "res://" + CREATURE, "property": key, "value": what}

    changes = {
        "code": {"do": "code", "path": "res://src/main/main.gd", "source": "extends Node"},
        "script-in-tres": {"do": "animation", "path": "res://assets/gen/mossling_frames.tres", "source": script},
        "tres-as-code": {"do": "code", "path": "res://assets/gen/mossling_frames.tres", "source": script},
        "script-as-value": value("script", "res://src/main/main.gd"),
        "scene-as-value": value("battle_texture", "res://src/main/main.tscn"),
        "object-as-value": value("battle_texture", 'Object(GDScript,"source_code":"x")'),
        "path-up": png("res://../save.png", small),
        "path-away": png("/etc/x.png", small),
        "path-user": png("user://save.png", small),
        "path-in-the-middle": png("res://assets/gen/../../src/x.png", small),
        "picture-broken": png(house, small[:40] + bytes(8) + small[48:]),
        "picture-half": png(house, small[:-20]),
        "picture-huge": png(house, small[:16] + (60000).to_bytes(4, "big") * 2 + small[24:]),
        "other-id": value("id", "somebody"),
    }
    found = {name: json.dumps({"nokopack": 1, "id": name, "name": name, "changes": [value("attack", 77), change]}).encode()
             for name, change in changes.items()}
    good = {"nokopack": 1, "id": "too-large", "name": "too-large", "changes": [value("attack", 77)]}
    return found | {"too-large": json.dumps(good).encode() + b" " * (9 << 20), "only-tres": script.encode(), "zeros": bytes(1000), "half": b'{"nokopack": 1,'}


def packs_cfg(names):
    listed = json.dumps(names)
    return f"[packs]\n\norder={listed}\non={listed}\n".encode()


class Probed:
    """What the game tells through pack_build.gd, and the ways through its menus."""

    def told(self):
        lines = [line for line in self.log if line.startswith("pack: ")]
        return json.loads(lines[-1][6:]) if lines else {}

    def choose(self, words):
        """Down to the button that begins so, and press it."""
        for _ in range(8):
            if self.told()["chosen"].startswith(words):
                self.key("f")
                self.pause(0.5)
                return
            self.next_button()
        raise Failure(f"there is no button {words}: {self.told()}")

    def next_button(self):
        before = self.told()["chosen"]
        for _ in range(3):
            self.key("s")
            try:
                wait_for("the next button", lambda: self.told()["chosen"] != before, 4)
                # A display takes a key that comes again at once for one that is held.
                self.pause(0.2)
                return
            except Failure:
                print(f"    the key at {before} was lost")
        raise Failure(f"nothing comes after {before}")

    def name_the_familiar(self):
        """Through the opening scene to the first save, however slow the computer is."""
        wait_for("the world", lambda: self.told()["screen"] == "Main")
        for _ in range(12):
            if self.told()["chosen"] == "Done":
                break
            self.key("f")
            self.pause(1)
        self.key("Return")
        return wait_for("the save with the familiar's name", self.save, 20)[1]

    def begin(self):
        """The start menu, from the beginning."""
        self.log.clear()
        self.open_game()
        wait_for("the start menu", lambda: self.told().get("chosen"))
        self.pause(0.5)


class LinuxPacks(Probed, smoke_build.LinuxGame):
    def __init__(self, work):
        super().__init__(work)
        self.copy = work / "game"
        shutil.copytree(ROOT / "build/linux", self.copy)
        (self.copy / "override.cfg").write_text(OVERRIDE % PROBE)
        self.user = self.data / USER

    def open_game(self):
        self.launch(self.copy, "--max-fps", "30")
        wait_for("the window", lambda: self.told().get("chosen"))
        self._xdotool("search", "--class", "Nokomon", "windowfocus")

    def leave(self):
        self.stop()

    def put_files(self, files):
        for name, data in files.items():
            (self.user / name).parent.mkdir(parents=True, exist_ok=True)
            (self.user / name).write_bytes(data)

    def add(self, data):
        """In the folder beside the game, as somebody does who gets a file."""
        (self.copy / "packs").mkdir()
        (self.copy / "packs" / "got.nokopack").write_bytes(data)
        self.choose("Packs")
        expect(self.told()["packs"] == [{"name": NAME, "on": False, "problem": ""}], f"found, and off: {self.told()}")
        self.choose("1  " + NAME)
        self.choose("This Pack")


PUT_FILES = """
new Promise((resolve, reject) => {
  const request = indexedDB.open('/userfs');
  request.onerror = () => reject('no files');
  request.onsuccess = () => {
    const change = request.result.transaction('FILE_DATA', 'readwrite');
    const files = change.objectStore('FILE_DATA');
    const put = (name, mode, contents) => files.put({timestamp: new Date(), mode, ...(contents && {contents})}, '/userfs/%s/' + name);
    put('packs', 0o40777);
    for (const [name, data] of Object.entries(%s)) put(name, 0o100666, Uint8Array.from(atob(data), (letter) => letter.charCodeAt(0)));
    change.oncomplete = () => { request.result.close(); resolve(true); };
    change.onerror = () => reject('not written');
  };
})
"""


class WebPacks(Probed, smoke_build.WebGame):
    KEYS = {**smoke_build.WebGame.KEYS, "Escape": ("Escape", "Escape", 27)}

    def __init__(self, work):
        super().__init__(work)
        self.file = work / "got.nokopack"
        self.asked = []
        smoke_build.BuildHandler.added = {"override.cfg": (OVERRIDE % "/pack_build.gd").encode(), "pack_build.gd": PROBE.read_bytes(), "empty.html": b"<title>empty</title>"}
        smoke_build.BuildHandler.pages = {"packs.html": (["override.cfg", "pack_build.gd"], [])}

    def _receive(self, message):
        if message.get("method") == "Page.fileChooserOpened":
            self.asked.append(message["params"]["backendNodeId"])
        super()._receive(message)

    def open_game(self):
        if not self.chrome:
            self._launch()
            self._send("Page.setInterceptFileChooserDialog", enabled=True)
        self._send("Page.navigate", url=self.url + "packs.html")

    def leave(self):
        time.sleep(1)  # The browser writes the files a moment later.
        self._send("Page.navigate", url="about:blank")

    def put_files(self, files):
        # From a page of the same origin, on which no game runs.
        self._send("Page.navigate", url=self.url + "empty.html")
        time.sleep(0.5)
        coded = {name: base64.b64encode(data).decode() for name, data in files.items()}
        expect(self._evaluate(PUT_FILES % (USER, json.dumps(coded))), "the files are not in the browser")

    def add(self, data):
        self.file.write_bytes(data)
        self.choose("Packs")
        self.choose("Add a Pack")
        chooser = wait_for("the browser's choice of a file", lambda: self.asked, 10).pop()
        self._send("DOM.setFileInputFiles", files=[str(self.file)], backendNodeId=chooser)
        wait_for("the page of the pack", lambda: self.told()["chosen"].startswith("This Pack"), 20)


def is_changed(told):
    return told["attack"] == ATTACK and told["sounds"] == ["menu/choose"]


def try_pack(name, data, work, pictures):
    game = {"web": WebPacks, "linux": LinuxPacks}[name](work)

    def look(moment):
        path = (pictures or work) / f"{name}-{moment}.png"
        game.picture(path)
        return Image.open(path).convert("RGB")

    try:
        # Without packs, and with a still picture so that two can be compared.
        game.begin()
        game.choose("Settings")
        if game.told()["chosen"] and "Off" not in game.told()["chosen"]:
            game.choose("Shaking and Flashes: On")
        game.pause(0.5)
        plain, before = game.told(), look("1-without")
        expect(not is_changed(plain) and not plain["packs"], f"a game without packs: {plain}")

        game.add(data)
        wait_for("the changes", lambda: is_changed(game.told()) and game.told()["house"] != plain["house"], 20)
        look("2-pack")
        print("  on:", {key: game.told()[key] for key in ("attack", "sounds", "packs")})
        for _ in range(2):
            game.key("Escape")
            game.pause(0.5)
        differs = ImageChops.difference(before.crop((640, 80, 920, 200)), look("3-with").crop((640, 80, 920, 200))).getbbox()
        expect(differs, "the roof looks as before")
        game.leave()

        # It is there from the first moment after a restart, and in the save.
        game.begin()
        expect(is_changed(game.told()), f"after a restart: {game.told()}")
        game.choose("New Game")
        saved = game.name_the_familiar()
        expect(saved.get("packs") == {ID: NAME}, f"the save does not know its packs: {saved.get('packs')}")
        game.leave()

        # Off again. Everything is as before, and the save opens.
        game.begin()
        game.choose("Settings")
        game.choose("Packs")
        game.choose("1  " + NAME)
        game.choose("This Pack")
        for _ in range(2):
            game.key("Escape")
            game.pause(0.5)
        for moment in ("at once", "after a restart"):
            now = game.told()
            expect(all(now[key] == plain[key] for key in ("attack", "house", "sounds")), f"off, {moment}: {now}")
            if moment == "at once":
                after = look("4-off")
                differs = ImageChops.difference(before.crop((560, 0, 1280, 720)), after.crop((560, 0, 1280, 720))).getbbox()
                expect(not differs, f"off, and the picture is another one at {differs}")
                game.leave()
                game.begin()
        game.choose("Continue")
        told = wait_for("the game to go on", lambda: game.told()["screen"] == "Main" and game.told())
        game.pause(1)
        look("5-goes-on")
        expect(NAME in told["message"], f"nothing is said of the pack: {told}")
        print("  off:", {key: told[key] for key in ("attack", "sounds", "message")})
        expect_clean_log(game.log)
        game.leave()

        # All that deceive, each of them marked as on, while the game starts.
        bad = deceivers()
        game.put_files({f"packs/{one}.nokopack": content for one, content in bad.items()} | {"packs.cfg": packs_cfg([*bad, ID])})
        game.begin()
        told = game.told()
        look("6-deceivers")
        problems = {one["name"]: one["problem"] for one in told["packs"] if one["problem"]}
        for one, why in problems.items():
            print(f"    {one}: {why}")
        expect(set(problems) == set(bad), f"not refused: {set(bad) - set(problems)}")
        expect(not any(one["on"] for one in told["packs"] if one["name"] in bad) and told["attack"] in (plain["attack"], ATTACK), f"something of them is in the game: {told}")
        expect(not any("deceived" in line for line in game.log), "code has run")
        game.choose("Continue")
        wait_for("the game to go on beside them", lambda: game.told()["screen"] == "Main")
        expect_clean_log([line for line in game.log if not any(words in line for words in BROKEN_PICTURE)])
        game.leave()
    except Failure:
        look("failure")
        print("\n".join("  | " + line[:400] for line in game.log[-25:]))
        raise
    finally:
        game.close()


def main():
    sys.stdout.reconfigure(line_buffering=True)
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("builds", nargs="*", metavar="web|linux", help="default: both")
    parser.add_argument("--pictures", type=Path, help="save a picture of each moment in this folder")
    options = parser.parse_args()
    if set(options.builds) - {"web", "linux"}:
        parser.error("only the web and linux builds can be tried")
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    failed = False
    with tempfile.TemporaryDirectory(prefix="nokomon_pack_", ignore_cleanup_errors=True) as folder:
        print("workshop")
        data = make_pack(Path(folder))
        for name in options.builds or ["web", "linux"]:
            print(name)
            work = Path(folder) / name
            work.mkdir()
            try:
                try_pack(name, data, work, options.pictures)
                print("  PASS")
            except (Failure, OSError, subprocess.SubprocessError) as problem:
                print(f"  FAIL: {problem}")
                failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
