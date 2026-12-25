#!/usr/bin/env python3
"""Tries the link of tools/live/game/ in the finished builds, with a stand-in for the workshop.

Usage: tests/tools/live_build.py [web] [linux] [phone] [--pictures FOLDER] [--only STEP...]
           [--project FOLDER]

Run scripts/build_game.sh first. The release build is not changed: the link is added from
outside. The stand-in sends every message that docs/book/src/making/live.md knows and looks
at what comes back and at the screen. `phone` is the web build at 390 x 844, by touch.

The Linux build runs on a virtual display and the web build in headless Chrome, as in
smoke_build.py. The microphone is one that Chrome makes up. Needs Pillow for the pictures.
"""

import argparse
import base64
import hashlib
import io
import json
import os
import shutil
import socketserver
import struct
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

from PIL import Image, ImageChops

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools/live/game"))
import add_to_build  # noqa: E402
import smoke_build  # noqa: E402
from smoke_build import ROOT, Failure, wait_for  # noqa: E402

CODE = "4711"
# The checkout that was built, see --project.
project = ROOT
PHONE = (390, 844)
MAGIC = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"
WRONG_CODE = 4001
# The contract says five, and a busy computer needs a little for the way.
ANSWER_SECONDS = 5.5


class Workshop:
    """A stand-in for tools/live/workshop.py that only does what it is told."""

    def __init__(self):
        self.lock = threading.Lock()
        self.connection = None
        self.hellos, self.said, self.troubles, self.answers = [], [], [], {}
        self.next_id = 0
        self.refuses = False
        self.patience = ANSWER_SECONDS
        shop = self

        class Handler(socketserver.StreamRequestHandler):
            def handle(self):
                shop._serve(self)

        socketserver.ThreadingTCPServer.allow_reuse_address = True
        socketserver.ThreadingTCPServer.daemon_threads = True
        self.server = socketserver.ThreadingTCPServer(("127.0.0.1", 0), Handler)
        self.address = "ws://127.0.0.1:%d/live" % self.server.server_address[1]
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def _serve(self, handler):
        key = ""
        while line := handler.rfile.readline().strip():
            name, _, value = line.decode().partition(":")
            if name.lower() == "sec-websocket-key":
                key = value.strip()
        if not key:
            return
        accept = base64.b64encode(hashlib.sha1((key + MAGIC).encode()).digest()).decode()
        handler.wfile.write((
            "HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n"
            f"Sec-WebSocket-Accept: {accept}\r\n\r\n"
        ).encode())
        parts = []
        try:
            while True:
                kind, is_last, data = self._read(handler.rfile)
                if kind == 8:
                    return
                if kind == 9:
                    self._write(handler, 10, data)
                elif kind in (0, 1):
                    parts.append(data)
                    if is_last:
                        self._take(handler, json.loads(b"".join(parts)))
                        parts = []
        except (ConnectionError, struct.error, ValueError, OSError):
            pass

    @staticmethod
    def _read(stream):
        first, second = struct.unpack("!BB", stream.read(2))
        length = second & 127
        if length == 126:
            length, = struct.unpack("!H", stream.read(2))
        elif length == 127:
            length, = struct.unpack("!Q", stream.read(8))
        mask = stream.read(4) if second & 128 else b"\0\0\0\0"
        data = stream.read(length)
        # Fast enough for a picture: the mask as one long number.
        long_mask = int.from_bytes((mask * (length // 4 + 1))[:length], "big")
        return first & 15, bool(first & 128), (int.from_bytes(data, "big") ^ long_mask).to_bytes(length, "big")

    def _write(self, handler, kind, data):
        length = len(data)
        head = struct.pack("!BB", 128 | kind, length) if length < 126 else \
            struct.pack("!BBH", 128 | kind, 126, length) if length < 1 << 16 else \
            struct.pack("!BBQ", 128 | kind, 127, length)
        with self.lock:
            handler.wfile.write(head + data)

    def _take(self, handler, message):
        if "hello" in message:
            if self.refuses:
                self.hellos.append(message["hello"])
                self._write(handler, 8, struct.pack("!H", WRONG_CODE))
                return
            self.connection = handler
            self.hellos.append(message["hello"])
        elif "said" in message:
            self.said.append(message)
        elif "trouble" in message:
            self.troubles.append(message["trouble"])
        else:
            self.answers[message["id"]] = message

    def send(self, message):
        self._write(self.connection, 1, json.dumps(message).encode())

    def ask(self, do, **fields):
        """Send one message and return the answer, which must come in time."""
        self.next_id += 1
        mine = self.next_id
        start = time.monotonic()
        self.send({"id": mine, "do": do, **fields})
        answer = wait_for(f"the answer to '{do}'", lambda: self.answers.pop(mine, None), 45)
        seconds = time.monotonic() - start
        answer["seconds"] = round(seconds, 3)
        expect(seconds < self.patience, f"'{do}' took {seconds:.1f} s")
        return answer

    def do(self, do, **fields):
        answer = self.ask(do, **fields)
        expect(answer["ok"], f"'{do}' {fields.get('path', '')}: {answer.get('why')}")
        return answer

    def refuse(self, do, **fields):
        answer = self.ask(do, **fields)
        expect(not answer["ok"] and answer["why"], f"'{do}' should have been refused")
        return answer["why"]

    def cut(self):
        """The workshop goes away without a word."""
        connection, self.connection = self.connection, None
        connection.connection.shutdown(2)


def expect(condition, message):
    if not condition:
        raise Failure(message)


def show(answer):
    return Image.open(io.BytesIO(base64.b64decode(answer["png"]))).convert("RGBA")


def as_png(image):
    file = io.BytesIO()
    image.save(file, "PNG")
    return base64.b64encode(file.getvalue()).decode()


def as_base64(path):
    return base64.b64encode((ROOT / path).read_bytes()).decode()


def share_of(image, color, near=12):
    """How much of the picture has this color, from 0 to 1."""
    red, green, blue = (band.point(lambda value, wanted=wanted: 255 * (abs(value - wanted) <= near)) for band, wanted in zip(image.convert("RGB").split(), color))
    both = ImageChops.multiply(ImageChops.multiply(red, green), blue)
    return both.histogram()[255] / (image.width * image.height)


def painted(path, color, width=1, height=1):
    """The picture in one color, and perhaps larger, with the same outline."""
    image = Image.open(ROOT / path).convert("RGBA")
    image = image.resize((round(image.width * width), round(image.height * height)), Image.NEAREST)
    flat = Image.new("RGBA", image.size, color + (255,))
    flat.putalpha(image.getchannel("A").point(lambda value: 255 * (value > 0)))
    return flat


# No browser without a window recognises speech. This one always understands the same, on the device,
# and can be made to stay silent, as an iPhone may.
STAND_IN_RECOGNISER = """
window.webkitSpeechRecognition = undefined;
window.SpeechRecognition = class {
  static available(options) { return Promise.resolve('available'); }
  start() {
    window.recogniser = this;
    if (window.staysSilent) return;
    const result = (words, isFinal) => Object.assign([{transcript: words}], {isFinal});
    this.say = (words, isFinal) => this.onresult({results: [result(words, isFinal)]});
    setTimeout(() => this.onstart(), 50);
    setTimeout(() => this.say('his ears are', false), 300);
  }
  stop() { if (!window.staysSilent) setTimeout(() => { this.say('his ears are too long', true); this.onend(); }, 100); }
  abort() {}
};
"""


class LinuxLive(smoke_build.LinuxGame):
    by_touch = False

    def begin(self, work, shop):
        copy = work / "live"
        shutil.copytree(ROOT / "build/linux", copy)
        add_to_build.beside(copy, project=project, address=shop.address, code=CODE, commit="test")
        self.launch(copy, "--max-fps", "30")
        wait_for("the window", lambda: shop.hellos)
        self._xdotool("search", "--class", "Nokomon", "windowfocus")

    def type(self, words):
        self._xdotool("type", "--delay", "60", words)

    def hold(self, name):
        self._xdotool("keydown", name)

    def let_go(self, name):
        self._xdotool("keyup", name)

    def press(self, at):
        self._xdotool("mousemove", *map(str, map(round, at)), "mousedown", "1")

    def release(self, at):
        self._xdotool("mouseup", "1")


class WebLive(smoke_build.WebGame):
    KEYS = {
        **smoke_build.WebGame.KEYS, "v": ("v", "KeyV", 86), "c": ("c", "KeyC", 67), "j": ("j", "KeyJ", 74),
        "Escape": ("Escape", "Escape", 27),
    }
    size = smoke_build.SIZE
    by_touch = False

    def begin(self, work, shop):
        chrome = work / "chrome"
        chrome.write_text(
            f'#!/bin/sh\nexec "{shutil.which(os.environ.get("CHROME", "google-chrome"))}" '
            '--use-fake-device-for-media-stream --use-fake-ui-for-media-stream "$@"\n'
        )
        chrome.chmod(0o755)
        os.environ["CHROME"] = str(chrome)
        added = add_to_build.files(project, address=shop.address, code=CODE, commit="test")
        # As the workshop will do it: the page comes from add_to_build.py.
        page = add_to_build.page((ROOT / "build/web/index.html").read_text(), added)
        smoke_build.BuildHandler.added = {**added, "live.html": page.encode()}
        self._launch()
        self._send("Emulation.setDeviceMetricsOverride", width=self.size[0], height=self.size[1], deviceScaleFactor=1, mobile=self.by_touch)
        if self.by_touch:
            self._send("Emulation.setTouchEmulationEnabled", enabled=True, maxTouchPoints=5)
        self._send("Page.addScriptToEvaluateOnNewDocument", source=STAND_IN_RECOGNISER)
        self._send("Page.navigate", url=self.url + "live.html")

    def _event(self, kind, name, **more):
        key, code, number = self.KEYS[name]
        self._send("Input.dispatchKeyEvent", type=kind, key=key, code=code, windowsVirtualKeyCode=number, **more)

    def hold(self, name):
        self._event("keyDown", name, **({"text": name} if len(name) == 1 else {}))

    def let_go(self, name):
        self._event("keyUp", name)

    def key(self, name, seconds=0.1):
        self.hold(name)
        time.sleep(seconds)
        self.let_go(name)

    def type(self, words):
        for letter in words:
            self._send("Input.dispatchKeyEvent", type="keyDown", key=letter, text=letter)
            time.sleep(0.05)
            self._send("Input.dispatchKeyEvent", type="keyUp", key=letter)

    def press(self, at):
        if self.by_touch:
            self._send("Input.dispatchTouchEvent", type="touchStart", touchPoints=[{"x": at[0], "y": at[1]}])
        else:
            self._send("Input.dispatchMouseEvent", type="mousePressed", x=at[0], y=at[1], button="left", clickCount=1)

    def release(self, at):
        if self.by_touch:
            self._send("Input.dispatchTouchEvent", type="touchEnd", touchPoints=[])
        else:
            self._send("Input.dispatchMouseEvent", type="mouseReleased", x=at[0], y=at[1], button="left", clickCount=1)

    def picture(self, path):
        Path(path).write_bytes(base64.b64decode(self._send("Page.captureScreenshot", format="png")["data"]))

    def close(self):
        if self.chrome:
            self._quit_chrome()


class PhoneLive(WebLive):
    size = PHONE
    by_touch = True


class Tour:
    """What is tried. Each step begins with the player in the world."""

    def __init__(self, name, game, shop, pictures):
        self.name, self.game, self.shop, self.pictures = name, game, shop, pictures

    def keep(self, image, name):
        if self.pictures:
            image.save(self.pictures / f"{self.name}-{name}.png")

    def screen(self, name):
        """What the person sees, with the chat."""
        path = (self.pictures or Path(tempfile.gettempdir())) / f"{self.name}-{name}.png"
        self.game.picture(path)
        return Image.open(path).convert("RGBA")

    def tell(self, *words):
        print("   ", *words, flush=True)

    def hello(self):
        hello = wait_for("hello", lambda: self.shop.hellos and self.shop.hellos[0])
        self.tell(hello)
        expect(hello["code"] == CODE and hello["commit"] == "test" and hello["sources"], "hello is not complete")
        expect(hello["size"] == list(getattr(self.game, "size", smoke_build.SIZE)), "the size of the window")
        wait_for("the start menu", lambda: self.shop.do("state")["state"]["screen"] == "start")
        self.shop.refuse("dance")

    def go(self):
        state = self.town()
        self.tell("go", json.dumps(state))
        expect(state["screen"] == "world" and state["place"] == "town" and not state["rain"] and abs(state["hour"] - 12) < 0.5, "the way to the town")
        self.keep(show(self.shop.do("see", of="")), "town")
        for place, hour, rain in (("farms", 18.5, False), ("pond", 23, False), ("hollow", 9, True)):
            state = self.go_to(place=place, hour=hour, rain=rain)
            expect(state["place"] == place and state["rain"] == rain, f"the way to {place}: {state}")
            expect(rain or abs(state["hour"] - hour) < 0.5, f"the hour at {place}")
            self.keep(show(self.shop.do("see", of="")), "go-" + place)
        self.tell(self.shop.refuse("go", place="moon"))
        state = self.go_to(place="battle mossling 5")
        expect(state["screen"] == "battle", "a battle")
        self.keep(show(self.shop.do("see", of="")), "battle")

    def town(self):
        return self.go_to(place="town", hour=12, rain=False)

    def go_to(self, **there):
        if self.shop.do("go", **there).get("late"):
            self.tell("the game is still on the way")
            # As long as it reads the world it answers nothing at all.
            self.shop.patience = 40
        state = self.shop.do("state")["state"]
        self.shop.patience = ANSWER_SECONDS
        return state

    def color_on_screen(self, color, at_least, name):
        """The color is there, by the picture that the game sends and by the screen itself."""
        sent = share_of(show(self.shop.do("see", of="")), color)
        seen = wait_for(f"the new picture ({name})", lambda: share_of(self.screen(name), color), 5)
        self.tell(f"{name}: {sent:.5f} of the picture and {seen:.5f} of the screen in the new color")
        expect(sent >= at_least and seen >= at_least, f"the new picture is not on the screen ({name})")

    def gone_from_screen(self, color, name):
        wait_for(f"the old picture ({name})", lambda: share_of(self.screen(name), color) == 0, 5)

    def picture(self):
        """A creature in the middle of the town gets another color and then another size."""
        self.town()
        creature, paths = "tarrier", [path.relative_to(ROOT).as_posix() for path in sorted((ROOT / "assets/gen").glob("tarrier*.png"))]
        paths = [path for path in paths if "asleep" not in path]
        self.tell(creature, paths)
        self.screen("picture-before")
        self.keep(show(self.shop.do("see", of=creature)), "see-before")
        for color, width, height in (((255, 0, 170), 1, 1), ((0, 90, 255), 1.5, 2)):
            for path in paths:
                answer = self.shop.do("picture", path="res://" + path, png=as_png(painted(path, color, width, height)))
                self.tell(path, answer)
            time.sleep(0.6)
            self.color_on_screen(color, 0.001, f"picture-{height}")
            large = show(self.shop.do("see", of=creature))
            self.keep(large, f"see-{height}")
            expect(share_of(large, color) > 0.05, "one thing, enlarged")
        for path in paths:
            self.shop.do("picture", path="res://" + path, png=as_base64(path))
        self.gone_from_screen((0, 90, 255), "picture-again")
        self.shop.refuse("picture", path="res://" + paths[0], png="bm90IGEgcGljdHVyZQ==")
        # One that the build does not have.
        self.shop.do("picture", path="res://assets/gen/quite_new.png", png=as_png(painted(paths[0], (9, 9, 9))))
        self.keep(show(self.shop.do("see", of="quite new")), "see-new")

    def values(self):
        path = "res://src/data/creatures/mossling.tres"
        answer = self.shop.do("set", path=path, property="attack", value=12)
        expect(answer["was"] == 10 and answer["value"] == 12, f"attack: {answer}")
        expect(self.shop.do("set", path=path, property="attack", value=10)["was"] == 12, "the value stays")
        answer = self.shop.do("set", path=path, property="learnset.ivy_snare", value=3)
        expect(answer["was"] == 6 and answer["value"] == 3, f"learnset: {answer}")
        answer = self.shop.do("set", path=path, property="species_name", value="Moss")
        self.shop.do("set", path=path, property="species_name", value=answer["was"])
        answer = self.shop.do("set", path=path, property="voice", value="res://assets/sound/calls/ampust.wav")
        self.shop.do("set", path=path, property="voice", value=answer["was"])
        for name, value in (("attack", "many"), ("attack", 1.5), ("atack", 3), ("habitat", 4)):
            self.tell(self.shop.refuse("set", path=path, property=name, value=value))
        self.tell(self.shop.refuse("set", path="res://src/data/creatures/nobody.tres", property="attack", value=1))
        # Points for hats, and an animation as a whole file.
        points = json.loads((ROOT / "assets/gen/creature_points.json").read_text())
        self.shop.do("code", path="res://assets/gen/creature_points.json", source=json.dumps(points))
        self.tell(self.shop.refuse("code", path="res://assets/gen/creature_points.json", source="{"))
        frames = "assets/gen/battle_motion/mossling_frames.tres"
        text = (ROOT / frames).read_text()
        self.shop.do("code", path="res://" + frames, source=text.replace('"speed": ', '"speed": 1'))
        self.shop.do("code", path="res://" + frames, source=text)
        self.tell(self.shop.refuse("code", path="res://" + frames, source=text[:200]))

    def sound(self):
        for path in ("assets/sound/calls/mossling.wav",):
            self.shop.do("sound", path="res://" + path, bytes=as_base64("assets/sound/calls/ampust.wav"))
            self.shop.do("sound", path="res://" + path, bytes=as_base64(path))
        self.shop.refuse("sound", path="res://assets/sound/calls/nobody.wav", bytes=as_base64(path))
        self.shop.refuse("sound", path="res://" + path, bytes="bm90IGEgc291bmQ=")

    def change(self, path, old, new):
        """Send a script with one passage changed. Returns the answer and the text as it was."""
        text = (project / path).read_text()
        expect(old in text, f"{path} has no '{old}'")
        return self.shop.do("code", path="res://" + path, source=text.replace(old, new, 1)), text

    def undo(self, path, text):
        # The change before may still be on its way.
        self.shop.patience = 60
        answer = self.shop.do("code", path="res://" + path, source=text)
        self.shop.do("state")
        self.shop.patience = ANSWER_SECONDS
        expect(not answer.get("lost"), f"objects were lost: {answer}")
        return answer

    def code(self):
        before = self.town()
        color = (255, 0, 170)
        # Another body for a function.
        draws = "src/world/visible_creature.gd"
        _, text = self.change(draws, "func _draw() -> void:\n", "func _draw() -> void:\n\tdraw_rect(Rect2(-60, -60, 120, 120), Color8(255, 0, 170))\n")
        time.sleep(0.4)
        self.color_on_screen(color, 0.005, "code-body")
        self.undo(draws, text)
        self.gone_from_screen(color, "code-again")
        # Another variable, which the engine cannot do by itself, in a script that others extend,
        # in one with a constructor, and in the largest ones.
        for path, line in (
            (draws, "var level := 1\n"), ("src/data/creature_instance.gd", None), ("src/world/world_feature.gd", None),
            ("src/main/main.gd", None), ("src/world/exploration_world.gd", None), ("src/game/game_session.gd", None),
            ("src/world/player_controller.gd", None), ("src/battle/battle_screen.gd", None), ("src/ui/dialogue/dialogue_box.gd", None),
        ):
            text = (project / path).read_text()
            line = line or next(line for line in text.splitlines(True) if line.startswith("var "))
            answer, text = self.change(path, line, "var live_added := [41]\n" + line)
            expect(not answer.get("lost"), f"objects were lost: {answer}")
            self.tell("another variable in", path, answer["seconds"], "late" if answer.get("late") else answer["also"])
            self.undo(path, text)
        time.sleep(0.5)
        after = self.shop.do("state")["state"]
        self.screen("code-after")
        self.tell(after["screen"], after["said"])
        for name in ("party", "position", "place", "screen", "day"):
            expect(after[name] == before[name], f"{name} is not as before: {before[name]} -> {after[name]}")
        expect(len(after["near"]) >= 3, f"the others are gone: {after['near']}")
        # A function that runs by itself and was not there before.
        text = (ROOT / draws).read_text()
        self.shop.do("code", path="res://" + draws, source=text.replace(
            "var level := 1\n", "var level := 1\nvar live_seconds := 0.0\n"
        ).replace(
            "func _draw() -> void:\n",
            "func _process(delta: float) -> void:\n\tlive_seconds += delta\n\tqueue_redraw()\n\n\n"
            "func _draw() -> void:\n\tif live_seconds > 0.2:\n\t\tdraw_rect(Rect2(-60, -60, 120, 120), Color8(255, 0, 170))\n"
        ))
        time.sleep(0.8)
        self.color_on_screen(color, 0.005, "code-process")
        self.undo(draws, text)
        # A constant that other scripts have written into them.
        answer, text = self.change("src/game/world_clock.gd", "const DAY_SECONDS := 780.0", "const DAY_SECONDS := 781.0")
        self.tell("a constant is also in", answer["also"])
        expect("res://src/game/track_log.gd" in answer["also"], "whoever uses the constant")
        self.undo("src/game/world_clock.gd", text)
        # Broken code is refused with its line, and nothing happens.
        text = (ROOT / draws).read_text()
        why = self.shop.refuse("code", path="res://" + draws, source=text + "\nfunc broken(:\n")
        self.tell(why)
        expect(str(len(text.splitlines()) + 2) in why, "the line of the error")
        self.shop.refuse("code", path="res://src/no_such_kind.txt", source="x")
        self.shop.refuse("code", path="user://live.gd", source="x")
        # What compiles but makes an error goes back by itself.
        self.shop.troubles.clear()
        steps = "src/world/player_controller.gd"
        self.change(steps, "\tvelocity = Vector2.ZERO\n", "\tvelocity = Vector2.ZERO\n\tpush_error(\"a test\")\n")
        back = wait_for("the way back", lambda: [trouble for trouble in self.shop.troubles if trouble.get("back")], 6)[0]
        self.tell(back)
        expect(back["path"] == "res://" + steps and "a test" in back["text"], "what went back")
        self.shop.troubles.clear()
        time.sleep(1)
        expect(not self.shop.troubles, f"the error goes on: {self.shop.troubles}")
        # A new script, and one of the game that uses it.
        self.shop.do("code", path="res://src/live_new.gd", source="extends RefCounted\n\n\nstatic func more() -> float:\n\treturn 7.0\n")
        _, text = self.change(steps, "\tvelocity = Vector2.ZERO\n", "\tvelocity = Vector2.ZERO\n\tlift = load(\"res://src/live_new.gd\").more()\n")
        time.sleep(0.3)
        self.undo(steps, text)

    def trouble(self):
        self.town()
        self.shop.troubles.clear()
        steps = "src/world/player_controller.gd"
        text = (ROOT / steps).read_text()
        self.change(steps, "\tvelocity = Vector2.ZERO\n", "\tvelocity = Vector2.ZERO\n\tload(\"res://nothing_here.png\")\n")
        found = wait_for("the trouble", lambda: [trouble for trouble in self.shop.troubles if "nothing_here" in trouble["text"]], 6)
        self.tell(found[0])
        expect(found[0]["path"] == "res://" + steps, "where the trouble came from")
        line = next(number for number, line in enumerate(text.splitlines(), 1) if "velocity = Vector2.ZERO" in line) + 1
        expect(found[0]["line"] == line, f"the line is {line}")
        wait_for("the way back", lambda: any(trouble.get("back") for trouble in self.shop.troubles), 6)

    def say(self):
        self.town()
        self.screen("say-before")
        ogg = Path(tempfile.gettempdir()) / f"live-{os.getpid()}.ogg"
        try:
            subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "lavfi", "-i", "sine=440:duration=1", "-c:a", "libvorbis", ogg], check=True)
            words = "The ears are shorter now. Do you like them better like this, or shall I take away a little more?"
            self.shop.do("say", words=words, ogg=base64.b64encode(ogg.read_bytes()).decode())
        finally:
            ogg.unlink(missing_ok=True)
        time.sleep(0.3)
        self.screen("say")
        self.shop.do("say", words="Only in writing.", ogg="")
        self.shop.do("say", words="his ears are too long", of="you")
        path = "res://src/data/creatures/mossling.tres"
        change = {side: {"do": "set", "path": path, "property": "attack", "value": value} for side, value in (("before", 10), ("after", 13))}
        self.shop.do("compare", changes=[change])
        time.sleep(0.3)
        self.screen("compare-before")
        expect(self.shop.do("set", path=path, property="attack", value=10)["was"] == 10, "first the old one")
        self.switch()
        time.sleep(0.6)
        self.screen("compare-after")
        expect(self.shop.do("set", path=path, property="attack", value=10)["was"] == 13, "then the new one")
        self.tap("second")
        time.sleep(0.3)
        self.tell(self.shop.refuse("compare", changes=[]))

    def switch(self):
        if self.game.by_touch:
            self.tap("first")
        else:
            self.game.key("c")

    def places(self):
        """Where the buttons are, in pixels of the window. See _place() in talk_panel.gd."""
        width, height = getattr(self.game, "size", smoke_build.SIZE)
        # A small window gets two units of the interface for each of its pixels. See pixel_view.gd.
        scale = 2 if height > width else 1
        width = round(width * scale)
        height = round(height * scale)
        button = 84 if height > 720 else 54
        bottom = height - 294
        found = {"speak": (button / 2, bottom - button / 2), "chat": (button / 2, bottom - button * 1.5 - 6)}
        if height > 720:
            found.update(line=(300, 154), send=(694, 154), close=(708, 72), change=(606, 72), first=(width - 252, bottom - 237), second=(width - 105, bottom - 237))
        else:
            found.update(line=(280, 138), send=(566, 138), close=(566, 72), change=(460, 72), first=(1028, 74), second=(1178, 74))
        return {name: (at[0] / scale, at[1] / scale) for name, at in found.items()}

    def tap(self, name, seconds=0.1):
        at = self.places()[name]
        self.game.press(at)
        time.sleep(seconds)
        self.game.release(at)
        time.sleep(0.3)

    def chat(self):
        before = self.town()
        self.shop.said.clear()
        if self.game.by_touch:
            self.tap("chat")
            self.screen("chat-open")
            self.tap("line")
        else:
            self.game.key("Return")
            time.sleep(0.3)
        # Every key of the game is in it: walking, the journal, the party, the satchel, talking.
        words = "his jaws are too wide, dad says so fast"
        self.game.type(words)
        time.sleep(0.4)
        self.screen("chat-typing")
        state = self.shop.do("state")["state"]
        expect(state["position"] == before["position"] and state["screen"] == "world", f"keys reached the game: {state['position']} {state['screen']}")
        self.send_line()
        said = wait_for("the line", lambda: self.shop.said and self.shop.said.pop(0), 10)
        self.tell(said["said"], said["state"]["place"])
        expect(said["said"] == {"words": words}, "the line as it was typed")
        self.keep(show(said), "chat-sent-picture")
        self.shop.do("say", words="I have understood: narrower jaws. It takes me about a minute, and then you will see it here.", ogg="")
        if self.game.by_touch:
            self.tap("line")
        self.game.type("/undo")
        self.send_line()
        expect(wait_for("the command", lambda: self.shop.said and self.shop.said.pop(0), 10)["said"]["words"] == "/undo", "a command")
        self.shop.do("say", words="One change taken back.", ogg="")
        time.sleep(0.4)
        self.screen("chat")
        if self.game.by_touch:
            self.tap("close")
        else:
            self.game.key("Escape")
        time.sleep(0.4)
        expect(self.shop.do("state")["state"]["screen"] == "world", "Escape only closes the chat")
        self.screen("chat-closed")
        if not self.game.by_touch:
            # And the game hears its keys again.
            self.game.key("d", 0.5)
            time.sleep(0.3)
            state = self.shop.do("state")["state"]
            expect(state["position"][0] > before["position"][0] + 20, f"the player walks again: {state['position']}")

    def send_line(self):
        if self.game.by_touch:
            self.tap("send")
        else:
            self.game.key("Return")

    def speech(self):
        before = self.town()
        self.shop.said.clear()
        at = self.places()["speak"]
        for way in (["button"] if self.game.by_touch else ["key", "button"]):
            self.game.hold("v") if way == "key" else self.game.press(at)
            time.sleep(0.8)
            if not self.game.by_touch:
                self.game.key("d", 0.5)
            self.screen("speech")
            time.sleep(0.4)
            self.game.let_go("v") if way == "key" else self.game.release(at)
            said = wait_for("the recording", lambda: self.shop.said and self.shop.said.pop(0), 10)
            sound = base64.b64decode(said["said"]["sound"])
            self.tell(way, said["said"]["kind"], len(sound), "bytes", sound[:4])
            expect(len(sound) > 1000 and sound[:4] in (b"\x1aE\xdf\xa3", b"RIFF"), "a recording")
            expect(show(said).width > 300 and said["state"]["position"] == before["position"], "the picture and the state from when it began")
            if self.pictures:
                (self.pictures / f"{self.name}-speech-{way}{'.wav' if sound[:4] == b'RIFF' else '.webm'}").write_bytes(sound)
        state = self.shop.do("state")["state"]
        expect(state["position"] == before["position"], "nobody walks while somebody speaks")
        # Only touched: nothing is sent.
        self.tap("speak", 0.05)
        time.sleep(0.8)
        expect(not self.shop.said, "a touch is no recording")

    def words(self):
        """The browser writes the words down, on the device itself."""
        if self.name == "linux":
            return
        self.town()
        self.shop.said.clear()
        self.tap("chat")
        self.expect_ears("workshop")
        self.tap("change")
        self.expect_ears("device")
        self.screen("words-way")
        self.tap("close")
        at = self.places()["speak"]
        self.game.press(at)
        time.sleep(1)
        self.screen("words-while-speaking")
        self.game.release(at)
        said = wait_for("the words", lambda: self.shop.said and self.shop.said.pop(0), 10)
        self.tell(said["said"])
        expect(said["said"] == {"words": "his ears are too long", "way": "device"} and said["png"] and said["state"], "words from the browser")
        expect(self.game._evaluate("recogniser.processLocally") is True, "on the device")
        self.shop.do("say", words="His ears are too long.", of="you")
        # One that never answers: after three seconds another way is offered.
        self.game._evaluate("window.staysSilent = true")
        self.game.press(at)
        time.sleep(1)
        self.game.release(at)
        time.sleep(4)
        self.screen("words-silent")
        expect(not self.shop.said, "nothing was understood")
        self.tap("first")
        self.expect_ears("workshop")
        # The service of the browser's maker only after a question.
        self.tap("chat")
        self.tap("change")
        for answer, way in (("second", "workshop"), ("first", "service")):
            if way == "service":
                self.tap("change")
            self.tap("change")
            self.screen("words-service")
            expect(self.shop.do("state")["state"]["ears"] == "device", "nothing happens before the answer")
            self.tap(answer)
            self.expect_ears(way)
        self.tap("change")
        self.expect_ears("workshop")
        self.tap("close")

    def expect_ears(self, way):
        ears = self.shop.do("state")["state"]["ears"]
        expect(ears == way, f"the words are written down by '{ears}' and not by '{way}'")

    def reconnect(self):
        count = len(self.shop.hellos)
        self.shop.cut()
        start = time.monotonic()
        wait_for("the game to come back", lambda: len(self.shop.hellos) > count and self.shop.connection, 15)
        self.tell(f"back after {time.monotonic() - start:.1f} s")
        self.shop.do("state")
        # A workshop that does not know the code: the game asks for it and does not try again by itself.
        self.shop.refuses = True
        count = len(self.shop.hellos)
        self.shop.cut()
        wait_for("hello with a wrong code", lambda: len(self.shop.hellos) > count, 15)
        time.sleep(2)
        expect(len(self.shop.hellos) == count + 1, "the game goes on trying with a wrong code")
        self.shop.refuses = False
        self.screen("code-asked")
        self.tap("chat")
        self.tap("line")
        self.game.type("9876")
        self.send_line()
        wait_for("the new code", lambda: self.shop.hellos[-1]["code"] == "9876", 10)
        wait_for("the connection", lambda: self.shop.connection, 5)
        self.tap("close")
        self.shop.do("state")

    def older(self):
        """Not among the others: the project has a class that the build does not know."""
        hello = wait_for("hello", lambda: self.shop.hellos and self.shop.hellos[0])
        expect(hello["sources"] is False, "it goes on without the new code")
        state = self.town()
        expect(state["screen"] == "world" and state["near"], "and the game is there")
        self.tell(self.shop.refuse("code", path="res://src/main/main.gd", source="extends Node\n"))
        self.shop.do("set", path="res://src/data/creatures/mossling.tres", property="attack", value=10)

    def run(self, only):
        for step in only or ("hello", "go", "picture", "values", "sound", "code", "say", "chat", "speech", "words", "trouble", "reconnect"):
            start = time.monotonic()
            print(f"  {step}", flush=True)
            getattr(self, step)()
            print(f"  {step} passed in {time.monotonic() - start:.1f} s", flush=True)


GAMES = {"linux": LinuxLive, "web": WebLive, "phone": PhoneLive}


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("games", nargs="*", choices=[*GAMES, []])
    parser.add_argument("--pictures", type=Path)
    parser.add_argument("--only", nargs="+")
    parser.add_argument("--project", type=Path, default=ROOT, help="a checkout of what was built, if that is not this one")
    options = parser.parse_args()
    global project
    project = options.project.resolve()
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    failed = []
    for name in options.games or GAMES:
        print(name, flush=True)
        with tempfile.TemporaryDirectory() as folder:
            work = Path(folder)
            shop = Workshop()
            game = GAMES[name](work)
            try:
                game.begin(work, shop)
                Tour(name, game, shop, options.pictures).run(options.only)
            except Failure as failure:
                failed.append(name)
                print(f"  FAILED: {failure}\n" + "\n".join("  | " + line[:300] for line in game.log[-60:]))
                print("  troubles:", shop.troubles[-10:])
            finally:
                game.close()
    print("live build: " + (f"failed: {', '.join(failed)}" if failed else "passed"))
    return len(failed)


if __name__ == "__main__":
    sys.exit(main())
