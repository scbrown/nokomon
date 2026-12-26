"""A small project, a small Pixelsrc and a small game, to try the workshop without the large ones."""
import hashlib
import json
import os
from pathlib import Path
import signal
import socket
import subprocess
import sys
import threading
import tomllib

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/live"), str(ROOT / "scripts")]
import drawing  # noqa: E402
import pixels  # noqa: E402
import sockets  # noqa: E402

ACCESSORIES = ("antler_badge", "bowler_hat", "brass_bell_collar", "copper_goggles", "green_neckerchief", "knitted_scarf",
               "marigold_wreath", "moth_silk_ribbon", "railway_spectacles", "straw_boater")


def sprite(name, palette, more="regions:{a:{rect:[0,0,3,3]}}"):
    return f"{{type:'sprite',name:'{name}',size:[4,4],palette:'{palette}',metadata:{{points:{{head:[1,1],neck:[1,3]}}}},{more}}}\n"


def palette(name, color):
    return f"{{type:'palette',name:'{name}',colors:{{_:'transparent',a:'{color}'}}}}\n"


SOURCES = {
    "palettes/shared.pxl": palette("shared", "#445566"),
    "creatures/puddle.pxl": "// Puddle is green.\n" + palette("puddle", "#55aa66") + sprite("puddle_idle_0", "puddle")
    + sprite("puddle_idle_1", "puddle") + sprite("puddle_asleep", "puddle", "regions:{a:{rect:[0,2,4,2]}}")
    + "{type:'animation',name:'puddle_idle',frames:['puddle_idle_0','puddle_idle_1'],duration:500,loop:true}\n",
    # What it does in battle begins with how it stands, in the other file.
    "creatures/puddle_poses.pxl": "// Puddle in battle.\n" + palette("puddle_poses", "#55aa66") + sprite("puddle_hit", "puddle", "extends:'puddle_idle_0'")
    + "{type:'animation',name:'puddle_hit',frames:['puddle_hit'],duration:100,loop:false}\n",
    "creatures/ember.pxl": palette("ember", "#cc6633") + sprite("ember_idle_0", "ember")
    + "{type:'animation',name:'ember_idle',frames:['ember_idle_0'],duration:500,loop:true}\n",
    "creatures/ampust_hat.pxl": sprite("hat_ampust", "shared"),
    "accessories/all.pxl": "".join(sprite(name, "shared") for name in ACCESSORIES),
    "characters/familiar.pxl": palette("fox", "#aa7733") + sprite("familiar_idle_0", "fox")
    + "{type:'animation',name:'idle_down',frames:['familiar_idle_0'],duration:500,loop:true}\n",
    "world/sign.pxl": sprite("sign", "shared") + "{type:'composition',name:'two_signs',size:[8,4],layers:[{sprite:'sign',x:0,y:0},{sprite:'sign',x:4,y:0}]}\n",
}
MADE_OF = ["puddle_idle_0", "puddle_idle_1", "puddle_asleep", "puddle_hit", "ember_idle_0", "sign"]
TOML = '[project]\nname = "small"\nsrc = "art/pxl"\nout = "assets/gen"\n' + "".join(
    f'\n[[images]]\nscale = 1\nsprite = "{name}"\nout = "assets/gen/{name}.png"\n' for name in MADE_OF
) + '\n[[images]]\nscale = 1\ncomposition = "two_signs"\nout = "assets/gen/world/two_signs.png"\n'
PUDDLE = """[gd_resource type="Resource" script_class="Creature" load_steps=3 format=3]

[ext_resource type="Script" path="res://src/data/creature.gd" id="1"]
[ext_resource type="Texture2D" path="res://assets/gen/puddle_idle_0.png" id="2"]

[resource]
script = ExtResource("1")
species_name = "Puddle"
attack = 10
face = Vector2i(1, 2)
picture = ExtResource("2")
"""
CREATURE = """class_name Creature
extends Resource

enum Rarity { COMMON, RARE }

@export var species_name: String
@export var attack := 12
@export var defense := 7
@export var tint := Color.WHITE
@export var face: Vector2i
@export var rarity := Rarity.COMMON
@export var moves: Array[StringName] = []
@export var picture: Texture2D
"""


def git(folder, *arguments):
    who = ["-c", "user.name=Somebody", "-c", "user.email=somebody@example.com", "-c", "core.hooksPath=/dev/null", "-c", "commit.gpgsign=false"]
    return subprocess.run(["git", "-C", str(folder), *who, *arguments], check=True, capture_output=True, text=True).stdout.strip()


def small_pxl(folder):
    """A command that answers as pxl does, as far as the scripts of the game ask it."""
    path = Path(folder) / "pxl"
    path.write_text(f"#!{sys.executable}\nimport sys\nsys.dont_write_bytecode = True\nsys.path.insert(0, {str(Path(__file__).parent)!r})\n"
                    "import stand_ins\nstand_ins.pretend_to_be_pxl(sys.argv[1:])\n")
    path.chmod(0o755)
    return str(path)


def make_project(folder, pxl):
    """The small project with everything drawn, in git, with an origin beside it."""
    project = Path(folder) / "project"
    files = {f"art/pxl/{file}": text for file, text in SOURCES.items()} | {
        "pxl.toml": TOML, "project.godot": "[autoload]\n", "VISION.md": "A small game.\n", "src/data/creature.gd": CREATURE,
        "src/data/creatures/puddle.tres": PUDDLE, "src/world/rain.gd": "extends Node\n\n## How many drops fall.\nconst DROPS := 40\n",
        "tests/test_nothing.py": "print('puddle is well')\n",
    }
    for file, text in files.items():
        (project / file).parent.mkdir(parents=True, exist_ok=True)
        (project / file).write_text(text)
    (project / "scripts").mkdir()
    for name in ("build_pixel_assets.py", "export_battle.py", "sheet_order.py"):
        (project / "scripts" / name).write_bytes((ROOT / "scripts" / name).read_bytes())
    # The sheets of the familiar and the player are left out here.
    (project / "scripts/export_familiar.py").write_text("")
    sources = drawing.read_sources(project)
    refuse, drawing.refuse_hand_drawn = drawing.refuse_hand_drawn, lambda names: None
    made = drawing.Drawer(pxl, project / "scripts").draw(project, drawing.Plan(drawing.Sources({}, sources.config | {"images": []}), sources))
    drawing.refuse_hand_drawn = refuse
    for path, data in made.items():
        (project / path).parent.mkdir(parents=True, exist_ok=True)
        (project / path).write_bytes(data)
    git(project, "init", "--quiet", "--initial-branch", "main")
    git(project, "add", "--all")
    git(project, "commit", "--quiet", "--message", "a small game")
    git(project.parent, "clone", "--quiet", "--bare", str(project), str(project.parent / "origin.git"))
    git(project, "remote", "add", "origin", str(project.parent / "origin.git"))
    return project


def pretend_to_be_pxl(words):
    """Every picture gets one color, which comes from the text of all that it is made of."""

    def picture(sources, names, size, recolored=""):
        seen, new = {}, [thing for name in names for thing in sources.named[name]]
        while new:
            thing = new.pop()
            if thing.key not in seen:
                seen[thing.key] = thing.text
                new += [other for name in thing.speaks_of for other in sources.meant(thing, name)]
        color = hashlib.sha256((recolored + "".join(seen[key] for key in sorted(seen))).encode()).digest()[:3] + b"\xff"
        return pixels.write(*size, [color * size[0]] * size[1])

    if words[:2] == ["validate", "--json"]:
        found = [{"line": 1, "message": "unknown token 'oops'"} for name in words[2:] if "oops" in Path(name).read_text()]
        print(json.dumps({"errors": found, "warnings": []}))
    elif words == ["build"]:
        config = tomllib.loads(Path("pxl.toml").read_text())
        sources = drawing.read_sources(Path("."))
        for entry in config["images"]:
            Path(entry["out"]).write_bytes(picture(sources, drawing.words_of(entry), (8, 4) if "composition" in entry else (4, 4)))
    elif words[0] == "render" and "atlas" in words:
        texts = {name: Path(name).read_text() for name in words[1:] if name.endswith(".pxl")}
        sources = drawing.Sources(texts, {})
        frames = {thing.name: {"origin": [0, 0], "w": 4, "h": 4} for thing in sources.things if thing.kind == "sprite"}
        moving = {thing.name: {"points": {"head": sorted(thing.speaks_of)}} for thing in sources.things if thing.kind == "animation"}
        out = Path(words[words.index("-o") + 1])
        out.with_suffix(".json").write_text(json.dumps({"frames": frames, "animations": moving}))
    else:
        sys.exit(f"the small pxl does not know {words}")


class SmallGame:
    """Speaks with the workshop as the link in the game does, and notes what it is told."""

    def __init__(self, port, code, commit="abc", origin=None, path="/", cookie=None, **more):
        self.connection = socket.create_connection(("127.0.0.1", port), timeout=30)
        reader = self.connection.makefile("rb")
        lines = [f"GET {path} HTTP/1.1", f"Host: 127.0.0.1:{port}", "Upgrade: websocket", "Connection: Upgrade",
                 "Sec-WebSocket-Version: 13", "Sec-WebSocket-Key: " + sockets.base64.b64encode(os.urandom(16)).decode()]
        if origin:
            lines.append(f"Origin: {origin}")
        if cookie:
            lines.append(f"Cookie: {cookie}")
        self.connection.sendall(("\r\n".join(lines) + "\r\n\r\n").encode())
        self.status = int(reader.readline().split()[1])
        while reader.readline().strip():
            pass
        # What it refuses and why, and what it says about new code besides that all is well.
        self.told, self.refuses, self.more = [], {}, {}
        self.visible = []  # the pictures that can be seen in it, as paths
        self.came = threading.Condition()
        self.is_open = self.status == 101
        if not self.is_open:
            return
        self.line = sockets.Socket(self.connection, reader, masks=True)
        self.send({"hello": {"code": code, "commit": commit, "size": [1280, 720], "touch": False, **more}})
        self.thread = threading.Thread(target=self._listen, daemon=True)
        self.thread.start()

    def send(self, message):
        self.line.send(json.dumps(message))

    def _listen(self):
        try:
            while (text := self.line.receive()) is not None:
                message = json.loads(text)
                if message["do"] == "visible":
                    self.send({"id": message["id"], "ok": True, "paths": self.visible})
                    continue
                answer = {"id": message["id"], "ok": True} | self.answer_to(message)
                with self.came:
                    self.told.append(message)
                    self.came.notify_all()
                self.send(answer)
        except (OSError, ValueError):
            pass
        with self.came:
            self.is_open = False
            self.came.notify_all()

    def answer_to(self, message):
        if message["do"] in self.refuses:
            return {"ok": False, "why": self.refuses[message["do"]]}
        if message["do"] == "see":
            return {"png": sockets.base64.b64encode(pixels.write(1, 1, [b"\1\2\3\xff"])).decode()}
        if message["do"] == "state":
            return {"state": {"place": "town", "hour": 9.5}}
        if message["do"] == "code":
            return dict(self.more)
        return {"was": "what the game had"} if message["do"] == "set" else {}

    def wait(self, enough, seconds=20):
        """Until `enough` is true of what it was told."""
        with self.came:
            if not self.came.wait_for(lambda: enough(self.told), seconds):
                raise AssertionError(f"the game was told only {[message['do'] for message in self.told]}")

    def take(self):
        """What it was told since the last time."""
        with self.came:
            told, self.told = self.told, []
        return told

    def say(self, words):
        self.send({"said": {"words": words}, "png": sockets.base64.b64encode(pixels.write(1, 1, [b"\7\7\7\xff"])).decode(),
                   "state": {"place": "pool"}})

    def close(self):
        if self.is_open:
            self.line.close()
        self.connection.close()


def small_build(folder):
    """A folder with a "Linux build", and one with an Xvfb that shows nothing. The game is a program of its own."""
    build, commands = Path(folder) / "linux", Path(folder) / "commands"
    for path, call in ((build / "nokomon.x86_64", "be_a_game(__file__, sys.argv[1:])"), (commands / "Xvfb", "be_a_display(sys.argv[1:])")):
        path.parent.mkdir()
        path.write_text(f"#!{sys.executable}\nimport sys\nsys.dont_write_bytecode = True\nsys.path.insert(0, {str(Path(__file__).parent)!r})\n"
                        f"import stand_ins\nstand_ins.{call}\n")
        path.chmod(0o755)
    (build / "nokomon.pck").write_text("the pictures")
    return build, commands


def be_a_display(words):
    os.write(int(words[words.index("-displayfd") + 1]), b"7\n")
    signal.pause()


def be_a_game(file, words):
    """Notes what it is told, saves where it is, and falls over the cliff if it is sent there."""
    signal.signal(signal.SIGTERM, lambda *_: os._exit(0))
    settings = dict(line.split("=", 1) for line in (Path(file).parent / "override.cfg").read_text().splitlines() if "=" in line)
    if "StoryPlayer" in settings:
        be_a_player(json.loads(json.loads(settings["order"])))
    save = Path(os.environ["XDG_DATA_HOME"]) / "save.json"
    held, at = {}, ["start"]  # Like the real one, it begins at the start whatever was looked at before.

    class Unseen(SmallGame):
        def answer_to(self, message):
            if message["do"] == "go" and message["place"] == "cliff":
                print("ERROR: the ground is gone", flush=True)
                os.abort()
            if message["do"] == "go":
                at[0] = message["place"]
                save.write_text(json.dumps(message["place"]))
            if message["do"] in ("set", "picture", "code"):
                what = message.get("value", message.get("png") or message.get("source"))
                held[message["path"] + ":" + message.get("property", "")] = hashlib.sha256(json.dumps(what).encode()).hexdigest()
            if message["do"] == "state":
                return {"state": {"place": at[0], "holds": held,
                                  "display": os.environ["DISPLAY"], "process": os.getpid()}}
            return super().answer_to(message)

    address = json.loads(settings["address"])
    game = Unseen(int(address.split(":")[2].split("/")[0]), json.loads(settings["code"]))
    game.wait(lambda _: not game.is_open, 600)


def be_a_player(order):
    """What the test player of tests/play/ says while it plays."""
    def say(**what):
        print("play: " + json.dumps(what), flush=True)

    steps = ["menu", "familiar", "mossling"] if order["way"] == "all" else ["pond", "swim"]
    say(steps=[[step, f"Do {step}"] for step in steps])
    print("WARNING: Could not set V-Sync mode, as there is none", flush=True)
    for step in steps:
        say(picture=step, step=step, png=sockets.base64.b64encode(pixels.write(1, 1, [b"\1\2\3\xff"])).decode())
        result = "failed" if step == "swim" else "done"
        say(step=step, title=f"Do {step}", result=result, note="too cold" if result == "failed" else "")
        if step == "swim":
            print("ERROR: the water is ice", flush=True)
        if step in order.get("until", []):
            break
    say(end="story", seconds=1, state="", save="")
    signal.pause()
