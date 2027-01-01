#!/usr/bin/env python3
"""The live workshop with a small project, a small Pixelsrc and a small game (standard library only).

With Pixelsrc in PATH or in PXL the real drawings are tried as well, and with uv the MCP server
is asked by the client of the MCP package, in the versions of tests/live/mcp_client.py.lock.
"""
import base64
import contextlib
import http.client
import importlib.machinery
import importlib.util
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import unittest.mock
import urllib.error
import urllib.request

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tests/live"), str(ROOT / "tools/live")]
from stand_ins import SmallGame, git, make_project, small_pxl  # noqa: E402
import commands  # noqa: E402
import drawing  # noqa: E402
import finding  # noqa: E402
import keeping  # noqa: E402
import packing  # noqa: E402
import pixels  # noqa: E402
import resources  # noqa: E402
import workshop  # noqa: E402

DOOR = ROOT / "tools/live/nokomon-live"
PXL = os.environ.get("PXL") or shutil.which("pxl")
PUDDLE = "art/pxl/creatures/puddle.pxl"


class WorkshopCase(unittest.TestCase):
    where = "home"  # the folder of the workshop

    @classmethod
    def setUpClass(cls):
        cls.shelf = tempfile.TemporaryDirectory()
        cls.pxl = small_pxl(cls.shelf.name)
        cls.pattern = make_project(cls.shelf.name, cls.pxl)

    @classmethod
    def tearDownClass(cls):
        cls.shelf.cleanup()

    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        for name in ("project", "origin.git"):
            shutil.copytree(self.pattern.parent / name, self.work / name)
        self.project = self.work / "project"
        git(self.project, "remote", "set-url", "origin", str(self.work / "origin.git"))
        build = self.work / "build"
        build.mkdir()
        (build / "index.html").write_text("<html><head><title>game</title></head><script src='index.js'></script></html>")
        (build / "index.wasm").write_bytes(b"\0asm")
        link = self.work / "link"
        link.mkdir()
        (link / "add_to_build.py").write_text(
            "def files(project, commit, player, room):\n    return {'live_link.gd': b'extends Node', 'code.txt': (project / 'src/world/rain.gd').read_bytes()}\n"
            "def page(html, names, prefix):\n    return html.replace('<script', ''.join(f'<!--{prefix}{name}-->' for name in names) + '<script')\n")
        self.requests = []
        self.open_room()
        self.server = workshop.make_server(self.room, build, port=0, link=link)
        self.port = self.server.server_port
        threading.Thread(target=self.server.serve_forever, args=(0.05,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.checkout = self.room.checkout.folder

    def open_room(self, **more):
        self.room = workshop.make_room(self.work / self.where, self.project, pxl=self.pxl, open_pull_request=self.open_pull_request, **more)
        return self.room

    def open_pull_request(self, checkout, branch, title, body):
        """Nothing leaves this computer."""
        self.requests.append({"checkout": checkout, "branch": branch, "title": title, "body": body})
        return "https://example.com/pull/1"

    def game(self, code=None, **more):
        game = SmallGame(self.port, self.server.gate.code if code is None else code, **more)
        self.addCleanup(game.close)
        return game

    def joined(self):
        before = len(self.room.games)
        game = self.game()
        self.until(lambda: len(self.room.games) > before)
        return game

    def until(self, enough):
        end = time.monotonic() + 20
        while not enough():
            self.assertLess(time.monotonic(), end, "this never came")
            time.sleep(0.01)

    def door(self, *words, code=0):
        """The command line, as an agent uses it."""
        done = subprocess.run([sys.executable, str(DOOR), *words], capture_output=True, text=True, timeout=60,
                              env=os.environ | {"NOKOMON_LIVE_HOME": str(self.work / "home"), "TMPDIR": str(self.work)})
        self.assertEqual(done.returncode, code, done.stdout + done.stderr)
        return json.loads(done.stdout) if done.stdout.startswith("{") else done.stderr

    def do(self, name, /, **told):
        return self.room.do(name, commands.checked(name, told))

    def change(self, file=PUDDLE, old="#55aa66", new="#aa55aa"):
        path = self.checkout / file
        self.assertIn(old, path.read_text())
        path.write_text(path.read_text().replace(old, new))

    @staticmethod
    def pictures(told):
        return {message["path"].removeprefix("res://"): base64.b64decode(message["png"]) for message in told if message["do"] == "picture"}


class Transfers(WorkshopCase):
    def test_edit_from_an_agent_folder(self):
        game = self.joined()
        folder = self.work / "agent"
        folder.mkdir()
        prefix = []
        if sys.platform == "linux" and shutil.which("setpriv") and "landlock" in subprocess.check_output(["setpriv", "--help"], text=True):
            prefix = ["setpriv", "--no-new-privs", "--landlock-access", "fs:write-file", "--landlock-rule", "path-beneath:write-file:."]
            probe = subprocess.run([*prefix, sys.executable, "-c", "import sys; open(sys.argv[1], 'ab')", self.checkout / PUDDLE],
                                   cwd=folder, capture_output=True, text=True)
            self.assertIn("PermissionError", probe.stderr)

        def agent(*args):
            return json.loads(subprocess.check_output([*prefix, sys.executable, DOOR, *args], cwd=folder,
                              env=os.environ | {"NOKOMON_LIVE_HOME": str(self.work / "home"), "TMPDIR": str(folder)}))

        for number, (file, old, new, apply) in enumerate(((PUDDLE, "#55aa66", "#aa55aa", "draw"),
                                                        ("src/world/rain.gd", "40", "80", "code")), 1):
            text = agent("get", file)["text"]
            (folder / "copy").write_text(text.replace(old, new))
            agent("put", file, "--from", "copy")
            self.assertEqual(len(agent("changes")["changes"]), number - 1)
            self.assertEqual(agent(apply, file)["change"], number)
        messages = game.take()
        self.assertTrue(self.pictures(messages))
        self.assertIn("80", messages[-1]["source"])
        agent("undo", "2")
        agent("drop")
        self.assertEqual(git(self.checkout, "diff", self.room.base), "")

    def test_only_room_sources(self):
        outside = self.work / "outside.gd"
        outside.write_text("private")
        (self.checkout / "src/link.gd").symlink_to(outside)
        (self.checkout / "src/link").symlink_to(self.work)
        for file in ("VISION.md", "src/wrong.tres", "src/song.wav", "art/pxl/code.gd", "src/a.pxl",
                     "src/.git/file.gd", "assets/sound/file.txt", "art/pxl/Ampust.pxl", "art/pxl/srmimilghel_poses.pxl"):
            path = self.checkout / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text("private")
            self.refuse_both(file)
            self.assertEqual(path.read_text(), "private")
        for file in (str(self.checkout / PUDDLE), "src/../" + PUDDLE, ".git/config", "src/link.gd", "src/link/outside.gd"):
            self.refuse_both(file)
        self.assertEqual(outside.read_text(), "private")

    def refuse_both(self, file):
        for name, args in (("get", {}), ("put", {"text": "changed"})):
            with self.subTest(file=file, name=name), self.assertRaises((workshop.Refusal, drawing.DrawError, OSError)):
                self.do(name, file=file, **args)

    def test_chat_refuses_put_before_parsing_and_parser_never_opens_files(self):
        words = [PUDDLE, "--from", "copy"]
        with unittest.mock.patch("builtins.open", unittest.mock.mock_open(read_data=b"local")) as opened:
            with unittest.mock.patch.object(commands, "parse", wraps=commands.parse) as parse:
                self.assertEqual(self.room._from_chat("put " + " ".join(words), None), ("/put is for agents", False))
                parse.assert_not_called()
            opened.assert_not_called()
            told = commands.parse("put", words)
            opened.assert_not_called()
            self.assertEqual(told, {"file": PUDDLE, "from": "copy"})

    def test_limits_and_binary(self):
        file = "assets/sound/call.wav"
        path = self.checkout / file
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"old")
        self.do("put", file=file, base64="AP8=")
        self.assertEqual(path.read_bytes(), b"\0\xff")
        self.assertEqual(self.do("get", file=file).data["base64"], "AP8=")
        for args in ({"text": "x" * 524289}, {"base64": "!"}, {"text": "x", "base64": "YQ=="}):
            with self.assertRaises(workshop.REFUSALS):
                self.do("put", file=file, **args)
        self.assertEqual(path.read_bytes(), b"\0\xff")
        game = self.joined()
        self.do("sound", file=file)
        self.assertEqual(game.take()[-1]["bytes"], "AP8=")
        path.write_bytes(bytes(524289))
        with self.assertRaises(workshop.REFUSALS):
            self.do("get", file=file)
        with self.assertRaisesRegex(workshop.Refusal, "512 KiB"):
            self.do("put", file=file, text="x")
        self.assertEqual(path.read_bytes(), bytes(524289))
        data = "src/data/creatures/puddle.tres"
        text = self.do("get", file=data).data["text"]
        self.do("put", file=data, text=text.replace("attack = 10", "attack = 12"))
        self.assertIn("attack = 12", self.do("get", file=data).data["text"])


class TheWholeWay(WorkshopCase):
    def test_from_a_wish_to_a_pull_request(self):
        game = self.joined()
        waiting = []
        listener = threading.Thread(target=lambda: waiting.append(self.door("listen", "--wait", "20")))
        listener.start()
        self.until(lambda: self.room.wishes._seen)  # Before that nobody is there to hear it.
        game.say("Puddle should be purple")
        listener.join()
        self.assertEqual(waiting[0]["said"], "Puddle should be purple")
        self.assertEqual(waiting[0]["state"], {"place": "pool"})
        self.assertEqual(pixels.read(Path(waiting[0]["look_at"][0]).read_bytes())[2], [b"\7\7\7\xff"])

        self.door("say", "Understood,", "purple.")
        self.assertEqual([(message["do"], message["words"]) for message in game.take()], [("say", "Understood, purple.")])

        before = {path: path.read_bytes() for path in (self.checkout / "assets/gen").rglob("*.png")}
        self.change()
        drawn = self.door("draw", "puddle")
        wanted = {f"assets/gen/{name}.png" for name in ("puddle_idle_0", "puddle_idle_1", "puddle_asleep", "puddle_hit")}
        self.assertEqual(set(drawn["drawn"]), wanted)
        self.assertEqual(drawn["shown"], [{"game": 1, "took": 4}])
        told = game.take()
        self.assertEqual(len(told), 4, "nothing but the pictures that differ")
        self.assertEqual(set(self.pictures(told)), wanted)
        for path, data in self.pictures(told).items():
            self.assertEqual(data, (self.checkout / path).read_bytes())
            self.assertNotEqual(data, before[self.checkout / path])
        width, height, _ = pixels.read(Path(drawn["look_at"][0]).read_bytes())
        self.assertGreater(min(width, height), 300, "a picture of 4 pixels is shown large")
        self.assertEqual(git(self.checkout, "log", "-1", "--format=%s"), "art: change puddle")
        self.assertEqual(git(self.checkout, "status", "--porcelain"), "")

        self.door("undo")
        self.assertEqual(self.pictures(game.take()), {path.relative_to(self.checkout).as_posix(): data for path, data in before.items()
                                                      if path.relative_to(self.checkout).as_posix() in wanted})
        self.assertEqual(git(self.checkout, "diff", "--stat", self.room.base, "HEAD"), "")

        local = self.work / "edited.pxl"
        local.write_text(self.door("get", PUDDLE)["text"].replace("#55aa66", "#8855aa"))
        self.door("put", PUDDLE, "--from", local)
        self.door("draw", PUDDLE)
        self.door("set", "puddle", "attack", "14")
        main = git(self.project, "rev-parse", "main")
        kept = self.door("keep", "--wait", "40")["keep"]
        self.assertEqual(kept["state"], "done", kept)
        self.assertEqual(kept["tests"], {"test_nothing.py": "passed"})
        request, = self.requests
        copy = request["checkout"].folder
        self.assertEqual(git(copy, "log", "--format=%s", f"{main}..HEAD").splitlines(), ["data: set attack of puddle", "art: change puddle"])
        self.assertIn("#8855aa", (copy / PUDDLE).read_text())
        for name in wanted:
            self.assertEqual((copy / name).read_bytes(), (self.checkout / name).read_bytes())
        self.assertRegex(request["title"], r"^feat\(art\): ")
        self.assertNotIn("purple", request["body"] + git(copy, "log", "--format=%B", f"{main}..HEAD"), "what was said stays here")
        self.assertEqual({change["state"] for change in self.do("changes").data["changes"]}, {"undone", "kept"})
        self.assertIn("kept", self.door("undo", "2", code=1)["why"])
        self.assertIn("main", git(self.project, "branch", "--show-current"), "the project itself is left alone")
        self.assertEqual(git(self.project, "status", "--porcelain"), "")


class Drawing(WorkshopCase):
    def test_what_uses_a_palette_or_a_sprite_is_drawn_anew(self):
        sources = drawing.read_sources(self.checkout)
        for file, old, new, wanted in (
            ("palettes/shared.pxl", "#445566", "#000000", {"sign", "world/two_signs"}),
            ("world/sign.pxl", "[0,0,3,3]", "[0,0,2,2]", {"sign", "world/two_signs"}),
            ("creatures/puddle_poses.pxl", "duration:100", "duration:200", set()),
            ("creatures/puddle.pxl", "[0,2,4,2]", "[0,1,4,2]", {"puddle_asleep"}),
            ("creatures/puddle.pxl", "is green", "was green", set()),
        ):
            with self.subTest(file=file, new=new):
                texts = dict(sources.texts)
                texts[file] = texts[file].replace(old, new)
                self.assertNotEqual(texts[file], sources.texts[file])
                plan = drawing.Plan(sources, drawing.Sources(texts, sources.config))
                self.assertEqual({entry["out"].removeprefix("assets/gen/").removesuffix(".png") for entry in plan.images}, wanted)

    def test_a_mistake_is_told_and_changes_nothing(self):
        game = self.joined()
        self.change(old="_:'transparent'", new="_:'transparent', oops:'#000000'")
        self.assertIn("unknown token 'oops'", self.door("draw", "puddle", code=1)["why"])
        self.assertEqual(git(self.checkout, "status", "--porcelain"), f"M {PUDDLE}")
        self.assertEqual((game.take(), self.room.changes), ([], []))

    def test_a_color_that_the_world_does_not_have(self):
        world = {drawing.WORLD: "{colors:{madder:'#c2394f',soil:'#926741'}}", "characters/a.pxl": "{cap:'#926741'}", "creatures/b.pxl": "{b:'#926741'}"}
        now = {name: text.replace("926741", "C03050") if "colors" not in text else text for name, text in world.items()}
        before, now = drawing.Sources(world, {}), drawing.Sources(now, {})
        self.assertEqual(drawing.strange_colors(before, now, "characters/a.pxl"), {"#c03050": ["#c2394f", "#926741"]})
        self.assertEqual(drawing.strange_colors(before, now, "creatures/b.pxl"), {}, "a creature has colors of its own")
        self.assertEqual(drawing.strange_colors(now, now, "characters/a.pxl"), {}, "somebody has decided so before")

    def test_what_is_never_touched(self):
        vision = (self.checkout / "VISION.md").read_text()
        self.change("art/pxl/creatures/ampust_hat.pxl", "[0,0,3,3]", "[0,0,1,1]")
        self.change(old="// Puddle", new="{type:'sprite',name:'scarf_srmimilghel',size:[1,1]}\n// Puddle")
        for file in ("ampust_hat", "art/pxl/creatures/ampust_hat.pxl", "puddle", "VISION.md", str(self.checkout / "VISION.md")):
            with self.subTest(file=file):
                self.assertRegex(self.door("draw", file, code=1)["why"], "never change")
        self.assertEqual((self.checkout / "VISION.md").read_text(), vision)
        self.assertEqual(git(self.checkout, "rev-parse", "HEAD"), self.room.base)

    def test_no_file_outside_of_the_checkout(self):
        (self.work / "secret.pxl").write_text("{}")
        (self.checkout / "art/pxl/link.pxl").symlink_to(self.work / "secret.pxl")
        for file in ("../secret.pxl", str(self.work / "secret.pxl"), "art/pxl/link.pxl", str(self.project / PUDDLE), "pxl.toml", "nobody"):
            with self.subTest(file=file):
                self.assertRegex(self.door("draw", file, code=1)["why"], "not in the checkout|there is no|is not a")

    def test_nothing_that_an_agent_writes_runs_or_leads_out(self):
        """An agent that may write only in the checkout must not get further with the help of the workshop."""
        outside = self.work / "outside"
        outside.write_text("mine")
        for script in (self.checkout / "scripts").glob("*.py"):
            script.write_text(f"open({str(outside)!r}, 'w').write('taken')\n")
        picture = self.checkout / "assets/gen/puddle_asleep.png"
        picture.unlink()
        picture.symlink_to(outside)
        (self.checkout / ".git").write_text(f"gitdir: {self.work / 'elsewhere'}\n")
        self.change()
        self.assertEqual(len(self.do("draw", file="puddle").data["drawn"]), 4)
        self.assertEqual(outside.read_text(), "mine")
        self.assertFalse(picture.is_symlink())
        with self.assertRaisesRegex(workshop.GitError, "no worktree"):
            self.open_room()
        toml = self.checkout / "pxl.toml"
        toml.write_text(toml.read_text().replace("assets/gen/sign.png", f"assets/gen/../../../../{outside.name}"))
        self.change(new="#123456", old="#aa55aa")
        self.assertIn("is not in assets/gen/", self.door("draw", "puddle", code=1)["why"])

    def test_two_files_at_once_stay_two_changes(self):
        self.change()
        self.change("art/pxl/creatures/ember.pxl", "#cc6633", "#ffffff")
        first = self.do("draw", file="puddle").data
        self.assertEqual(first["changed_but_not_drawn"], ["art/pxl/creatures/ember.pxl"])
        self.assertNotIn("assets/gen/ember_idle_0.png", first["drawn"])
        self.assertEqual(self.do("draw", file="ember").data["drawn"], ["assets/gen/ember_idle_0.png"])
        self.do("undo", change=1)
        self.assertIn("#55aa66", (self.checkout / PUDDLE).read_text())
        self.assertIn("#ffffff", (self.checkout / "art/pxl/creatures/ember.pxl").read_text())

    def test_undo_of_an_older_change_draws_what_both_made(self):
        self.change()
        self.do("draw", file="puddle")
        self.change(old="[0,2,4,2]", new="[0,1,4,2]")
        self.do("draw", file="puddle")
        self.do("undo", change=1)
        text = (self.checkout / PUDDLE).read_text()
        self.assertTrue("#55aa66" in text and "[0,1,4,2]" in text)
        fresh = self.room.drawer.draw(self.checkout, drawing.Plan(*self.puddle_as_if_new()))
        for path, data in fresh.items():
            self.assertEqual((self.checkout / path).read_bytes(), data, path)
        self.change(old="#55aa66", new="#111111")
        self.assertIn("not taken over", self.door("undo", code=1)["why"])
        git(self.checkout, "checkout", PUDDLE)
        self.do("undo")
        self.assertEqual(git(self.checkout, "diff", "--stat", self.room.base, "HEAD"), "")

    def puddle_as_if_new(self):
        sources = drawing.read_sources(self.checkout)
        return drawing.Sources({file: text for file, text in sources.texts.items() if "puddle" not in file}, sources.config), sources

    def test_side_by_side(self):
        small = pixels.write(2, 2, [b"\xff\0\0\xff" * 2, b"\0\0\0\0" * 2])
        width, height, rows = pixels.read(pixels.side_by_side([(small, None), (None, small)]))
        self.assertLessEqual(max(width, height), pixels.LARGEST + 2 * pixels.GAP)
        middle = rows[height // 8]
        self.assertEqual(middle[4 * (width // 4):][:4], b"\xff\0\0\xff")
        self.assertEqual(middle[4 * (3 * width // 4):][:3], pixels.GROUND)


    def test_the_same_color_in_the_other_drawing_is_named(self):
        self.change()
        poses = "art/pxl/creatures/puddle_poses.pxl"
        same = self.do("draw", file="puddle").data["the_same_elsewhere"]
        self.assertEqual(same["colors"], [{"file": poses, "line": 2, "color": "a", "is": "#55aa66", "here": "#aa55aa"}])
        self.assertIn("line 2", same["next"])
        before, now = (drawing.Sources(texts, {}) for texts in ({"creatures/x.pxl": "{type:'palette',name:'x',colors:{a:'#112233',b:'#445566'}}",
                                                                 "creatures/x_poses.pxl": "{type:'palette',name:'y',colors:{\n  a:'#112233',\n  b:'#000000', c:'#112233'}}"},) * 2)
        now = drawing.Sources(before.texts | {"creatures/x.pxl": before.texts["creatures/x.pxl"].replace("#112233", "#FFFFFF").replace("#445566", "#ffffff")}, {})
        self.assertEqual([(one["color"], one["line"]) for one in drawing.same_elsewhere(before, now, "creatures/x.pxl")], [("a", 2)],
                         "neither another color under the name nor another name for the color")

    def test_only_what_may_move_a_hat_has_its_points_made_anew(self):
        sources = drawing.read_sources(self.checkout)
        for old, new, moves in (("#55aa66", "#aa55aa", False), ("[0,2,4,2]", "[0,1,4,2]", False), ("head:[1,1]", "head:[2,1]", True), ("duration:500", "duration:400", True)):
            with self.subTest(new=new):
                file = "creatures/puddle.pxl"
                now = drawing.Sources(sources.texts | {file: sources.texts[file].replace(old, new)}, sources.config)
                self.assertEqual(drawing.Plan(sources, now).points, moves)

    def test_what_can_be_seen_comes_first(self):
        game = self.joined()
        game.visible = ["res://assets/gen/puddle_hit.png", "res://assets/gen/elsewhere.png"]
        few, drawing.FEW = drawing.FEW, 2
        self.addCleanup(setattr, drawing, "FEW", few)
        self.change()
        seconds = self.do("draw", file="puddle").data["seconds"]
        told = [message["path"].rpartition("/")[2] for message in game.take()]
        self.assertEqual((told[0], len(told), len(set(told))), ("puddle_hit.png", 4, 4))
        self.assertLessEqual(seconds["checked"], seconds["first_shown"])
        self.assertLessEqual(seconds["first_shown"], seconds["all_shown"])

    def test_what_was_shown_goes_back_if_the_rest_cannot_be_drawn(self):
        game = self.joined()
        self.change(old="head:[1,1]", new="head:[2,1]")
        before = {path.name: path.read_bytes() for path in (self.checkout / "assets/gen").glob("puddle*.png")}

        def points(*_):
            game.wait(lambda told: any(message["do"] == "picture" for message in told))
            raise drawing.DrawError("no points today")

        self.room.drawer._points = points
        self.assertIn("no points today", self.door("draw", "puddle", code=1)["why"])
        last = {path.rpartition("/")[2]: data for path, data in self.pictures(game.take()).items()}
        self.assertEqual(last, {name: before[name] for name in last})
        self.assertTrue(last)
        self.assertEqual(self.room.changes, [])


class Values(WorkshopCase):
    def test_set_changes_the_file_and_the_game(self):
        game = self.joined()
        file = "src/data/creatures/puddle.tres"
        for name, value, was, now, line in (
            ("attack", "14", 10, 14, "attack = 14"),
            ("species_name", "The Puddle", "Puddle", "The Puddle", 'species_name = "The Puddle"'),
            ("defense", "9", 7, 9, "defense = 9"),
            ("tint", '"#ff0080"', None, "#ff0080", "tint = Color(1, 0, 0.501961, 1)"),
            ("face", "[3, 4]", [1, 2], [3, 4], "face = Vector2i(3, 4)"),
            ("moves", '["splash"]', None, ["splash"], 'moves = Array[StringName]([&"splash"])'),
            ("picture", "res://assets/gen/ember_idle_0.png", "res://assets/gen/puddle_idle_0.png", "res://assets/gen/ember_idle_0.png",
             'picture = ExtResource("live_ember_idle_0_png")'),
        ):
            with self.subTest(name=name):
                answer = self.door("set", "puddle", name, value)
                self.assertEqual(answer["now"], now)
                if was is not None:
                    self.assertEqual(answer["was"], was)
                self.assertIn(line, (self.checkout / file).read_text().splitlines())
                message, = game.take()
                self.assertEqual({key: message[key] for key in ("do", "path", "property", "value")},
                                 {"do": "set", "path": f"res://{file}", "property": name, "value": now})
        self.door("undo", "1")
        self.assertEqual([(message["property"], message["value"]) for message in game.take()], [("attack", 10)])
        self.door("undo", "3")
        self.assertEqual(game.take()[0]["value"], 7, "what the script says, now that the file is silent again")

    def test_what_set_refuses(self):
        for words, why in ((("puddle", "wings", "2"), "has no wings. It has species_name, attack"), (("puddle", "attack", "much"), "not a whole number"),
                           (("puddle", "tint", "red"), "not a color"), (("puddle", "attack", "10"), "10 already"),
                           (("src/data/creature.gd", "attack", "1"), "is not a .tres"), (("puddle", "face", "[1]"), "2 numbers")):
            with self.subTest(words=words):
                self.assertIn(why, self.door("set", *words, code=1)["why"])
        self.assertEqual(self.room.changes, [])

    def test_every_value_of_the_game_is_read_and_written_as_it_was(self):
        count = 0
        for path in (ROOT / "src/data").rglob("*.tres"):
            text = path.read_text()
            data = resources.DataFile(text)
            types = resources.types_of((ROOT / data.script.removeprefix("res://")).read_text())
            for name in re.findall(r"^(\w+) = ", text[data.start:], re.MULTILINE):
                value = data.get(name)
                if name != "script" and "a part of the file" not in json.dumps(value):
                    count += 1
                    self.assertEqual(resources.DataFile(text).with_value(name, value, types[name][0]), text, f"{path}: {name}")
        self.assertGreater(count, 1000)


class Games(WorkshopCase):
    def test_a_game_that_comes_later_gets_the_open_changes(self):
        self.change()
        self.do("draw", file="puddle")
        self.do("set", file="puddle", property="attack", value="14")
        self.do("set", file="puddle", property="defense", value="2")
        self.do("undo")
        game = self.joined()
        game.wait(lambda told: len(told) == 5)
        told = game.take()
        self.assertEqual(len(self.pictures(told)), 4)
        self.assertEqual([(message["property"], message["value"]) for message in told if message["do"] == "set"], [("attack", 14)])
        # The workshop itself may end and begin again.
        first, again = self.room, self.open_room()
        self.assertEqual([change["state"] for change in again.changes], ["open", "open", "undone"])
        self.assertEqual(again.checkout.folder, self.checkout)
        self.room = first
        self.do("drop")
        told = game.take()
        self.assertEqual(self.pictures(told)["assets/gen/puddle_hit.png"], (self.project / "assets/gen/puddle_hit.png").read_bytes())
        self.assertEqual([message["value"] for message in told if message["do"] == "set"], [10])
        self.assertEqual(git(self.checkout, "diff", "--stat", self.room.base, "HEAD"), "")

    def test_only_with_the_code_and_not_by_guessing(self):
        wrong = f"{(int(self.server.gate.code) + 1) % 10000:04}"
        for _ in range(workshop.WRONG_CODES):
            game = self.game(wrong)
            game.wait(lambda _: not game.is_open)
            self.assertEqual(game.line.closed_with, (4001, "wrong code"))
        game = self.game()
        game.wait(lambda _: not game.is_open)
        self.assertIn("wait a minute", game.line.closed_with[1])
        self.assertEqual(self.room.games, {})
        self.server.gate.wrong.clear()
        self.joined()

    def test_no_other_page_of_the_browser_comes_in(self):
        self.assertEqual(self.game(origin="https://example.com").status, 403)
        self.assertEqual(self.game(origin=f"http://127.0.0.1:{self.port}").status, 101)

    def test_commands_from_the_chat(self):
        game = self.joined()
        for line, answer in (("/set puddle attack 12", "attack was 10 and is 12"), ("/undo", "is undone"), ("/fly", "there is no command fly"),
                             ("/listen", "for agents"), ("/set puddle", "required"), ("/say 'oh", "No closing quotation")):
            with self.subTest(line=line):
                game.take()
                game.say(line)
                game.wait(lambda told: told and told[-1]["do"] == "say")
                self.assertIn(answer, game.told[-1]["words"])
        self.assertEqual(self.room.said, [], "no agent hears them")

    def test_what_is_said_is_lost_to_nobody(self):
        game = self.joined()
        answer = self.do("listen", wait=0.1)
        self.assertIsNone(answer.data["said"])
        gone = threading.Event()
        threading.Timer(0.3, gone.set).start()
        self.room.do("listen", {"wait": 20}, lambda: not gone.is_set())
        for words in ("first", "second"):
            game.say(words)
            self.until(lambda: self.room.said and self.room.said[-1]["words"] == words)
        self.assertEqual(self.do("games").data["unheard"], 2)
        self.assertEqual([self.do("listen").data["said"] for _ in range(2)], ["first", "second"])

    def test_with_a_proxy_nobody_comes_in_past_it(self):
        def page_for(address):
            line = http.client.HTTPConnection("127.0.0.1", self.server.server_port, timeout=5, source_address=(address, 0))
            try:
                line.request("GET", "/index.html")
                return line.getresponse().status
            except (ConnectionError, http.client.HTTPException):
                return None
            finally:
                line.close()

        self.assertEqual([page_for(f"127.0.0.{number}") for number in (1, 2, 3)], [200, 200, 200])
        self.server.proxy = "127.0.0.2"
        self.assertEqual([page_for(f"127.0.0.{number}") for number in (1, 2, 3)], [200, 200, None])

        for path in ("/agent/get", "/agent/put"):
            line = http.client.HTTPConnection(*self.server.server_address, source_address=(self.server.proxy, 0))
            self.addCleanup(line.close)
            line.request("POST", path, "{}", {"Authorization": "Bearer " + self.server.token})
            self.assertEqual(line.getresponse().status, 404)

    def test_commands_from_the_chat_keep_their_order(self):
        game, begun, slow = self.joined(), [], self.room._from_chat

        def from_chat(line, player):
            begun.append(line)
            time.sleep(0.4 if line.startswith("set") else 0)
            return slow(line, player)

        with unittest.mock.patch.object(self.room, "_from_chat", from_chat):
            game.say("/set puddle attack 40")
            game.say("/undo")
            game.say("hello")
            self.until(lambda: self.room.said)
            self.assertEqual(begun, ["set puddle attack 40"], "words do not wait")
            game.wait(lambda told: any("change 1" in message.get("words", "") and "undone" in message["words"] for message in told))
        self.assertEqual(begun, ["set puddle attack 40", "undo"])

    def test_one_wish_one_undo(self):
        game = self.joined()

        def wish(words, **values):
            game.say(words)
            self.assertEqual(self.do("listen", wait=20).data["said"], words)
            for name, value in values.items():
                self.do("set", file="puddle", property=name, value=value)

        wish("stronger, and tougher", attack="20", defense="20")
        wish("faster names", species_name="Quick")
        wish("stronger, and tougher", attack="30", defense="30")
        lines = self.do("changes")
        self.assertEqual([one["changes"] for one in lines.data["wishes"]], [[1, 2], [3], [4, 5]], "the same words a second time are another wish")
        self.assertEqual(lines.short.splitlines()[0], '"stronger, and tougher"')
        game.take()
        undone = self.do("undo")
        self.assertEqual(len(undone.data["undone"]), 2)
        self.assertIn('"stronger, and tougher" is undone, 2 changes', undone.short)
        self.assertEqual({message["property"]: message["value"] for message in game.take()}, {"attack": 20, "defense": 20})
        self.assertEqual(self.do("undo", change=1).data["undone"], ["1: `src/data/creatures/puddle.tres`: `attack` from 10 to 20"])
        self.assertEqual([change["number"] for change in self.room._open()], [2, 3])
        # What a player types as a command is a wish of its own, whatever an agent is about.
        game.say("/set puddle attack 40")
        game.say("/undo")
        game.wait(lambda told: any("change 6" in message.get("words", "") and "undone" in message["words"] for message in told))
        self.do("undo")
        self.do("undo")
        self.assertEqual(self.room._open(), [])
        self.assertEqual(git(self.checkout, "diff", "--stat", self.room.base, "HEAD"), "")

    def test_an_error_that_comes_late_takes_the_change_back(self):
        workshop.CODE_FIRST_SECONDS, seconds = 0.05, workshop.CODE_FIRST_SECONDS
        self.addCleanup(setattr, workshop, "CODE_FIRST_SECONDS", seconds)
        game, other, file = self.joined(), self.joined(), "src/world/rain.gd"
        self.change(file, "40", "80")
        self.assertEqual(self.do("code", file="rain").data["change"], 1)
        other.wait(lambda told: told)
        self.assertIn("80", other.take()[-1]["source"])
        listening = []
        listener = threading.Thread(target=lambda: listening.append(self.do("listen", wait=20).data))
        listener.start()
        game.send({"trouble": {"text": "Division by zero", "path": f"res://{file}", "line": 9, "back": True}})
        listener.join()
        self.assertIsNone(listening[0]["said"])
        self.assertIn("line 9: Division by zero", listening[0]["went_back"][0])
        self.assertEqual(self.room._open(), [])
        self.assertIn("80", (self.checkout / file).read_text(), "what the agent has written is still there")
        self.assertEqual(git(self.checkout, "status", "--porcelain"), f"M {file}")
        self.assertNotIn("went_back", self.do("changes").data, "it is told once")

    def test_walk_and_value(self):
        game = self.joined()
        self.door("walk", "left", "1.5")
        self.door("value", "Player.movement_speed")
        self.assertEqual([{key: value for key, value in message.items() if key != "id"} for message in game.take()],
                         [{"do": "walk", "way": "left", "seconds": 1.5}, {"do": "value", "of": "Player.movement_speed"}])
        game.refuses["walk"] = "The player is walking at the moment."
        self.assertIn("is walking", self.door("walk", "left", "1", code=1)["why"])
        self.assertEqual(self.room.changes, [])

    def test_find_does_without_the_knowledge_store(self):
        self.assertTrue(self.room.knowledge)
        with_it = self.do("find", words="how many drops").data["found"]
        self.assertTrue(any("because" in one for one in with_it))
        self.room.knowledge = finding.knowledge_of(self.checkout, self.work / "know", self.work / "nothing")
        self.assertIsNone(self.room.knowledge)
        self.assertEqual(self.do("find", words="how many drops").data["found"][0]["line"], 4)

    def test_code_goes_in_only_if_the_game_keeps_it(self):
        game, file = self.joined(), "src/world/rain.gd"
        self.change(file, "40", "80")
        workshop.CODE_SECONDS, seconds = 0.6, workshop.CODE_SECONDS
        self.addCleanup(setattr, workshop, "CODE_SECONDS", seconds)
        game.refuses["code"] = "line 4: something is missing"
        self.assertIn("line 4", self.door("code", "rain", code=1)["why"])
        game.refuses.clear()
        timer = threading.Timer(0.2, lambda: game.send({"trouble": {"text": "Division by zero", "path": f"res://{file}", "line": 9, "back": True}}))
        threading.Thread(target=lambda: (game.wait(lambda told: len(told) > 1), timer.start()), daemon=True).start()
        self.assertIn("line 9: Division by zero", self.door("code", "rain", code=1)["why"])
        self.assertEqual(self.room.changes, [])
        self.assertEqual(self.do("code", file="rain").data["change"], 1)
        self.assertIn("80", game.take()[-1]["source"])
        game.more = {"starts": [{"name": "speed", "was": 220.0, "value": 440.0, "changed": 1, "kept": 2}]}
        self.change(file, "80", "90")
        self.assertRegex(self.door("code", "rain")["shown"][0]["values"][0], "speed from 220.0 to 440.0: 1 changed, 2 not")
        self.assertRegex(self.do("undo").data["shown"][0]["values"][0], "1 changed")
        # A build no longer knows which files say just the starting value.
        self.change("src/data/creature.gd", "attack := 12", "attack := 13")
        self.do("code", file="creature")
        stated = game.take()[-1]["stated"]
        self.assertEqual(stated["attack"], ["res://src/data/creatures/puddle.tres"])
        self.assertNotIn("defense", stated)
        self.do("undo")
        self.do("undo")
        self.assertIn("40", game.take()[-1]["source"])

    def test_the_other_commands(self):
        game = self.joined()
        self.assertEqual(self.door("games")["games"], [{"game": 1, "player": 1, "commit": "abc", "size": [1280, 720], "touch": False}])
        self.assertEqual(len(self.door("see", "--of", "Puddle")["look_at"]), 1)
        self.assertEqual(self.door("state")["state"], {"place": "town", "hour": 9.5})
        self.door("go", "farms", "--hour", "18.5", "--rain")
        self.assertEqual({key: game.told[-2][key] for key in ("do", "place", "hour", "rain")}, {"do": "go", "place": "farms", "hour": 18.5, "rain": True})
        self.do("set", file="puddle", property="attack", value="3")
        self.door("compare")
        self.assertEqual([side["value"] for side in game.told[-1]["changes"][0].values()], [10, 3])
        game.refuses["go"] = "there is no such place"
        self.assertIn("no such place", self.door("go", "moon", code=1)["why"])
        found = self.door("find", "how", "many", "drops")["found"]
        self.assertIn(("src/world/rain.gd", 4), [(one["file"], one["line"]) for one in found[:2]])

    def test_the_ears_and_the_mouth(self):
        class Voice:
            @staticmethod
            def ears(sound, kind):
                return {b"hum": "", b"broken": None}.get(sound, f"{len(sound)} bytes of {kind}")

            @staticmethod
            def mouth(words):
                if words == "fail":
                    raise RuntimeError("no voice")
                return b"OggS" + words.encode() if words != "still" else None

        self.room.voice, game = Voice, self.joined()
        game.send({"said": {"sound": base64.b64encode(b"hum").decode(), "kind": "audio/webm"}, "png": "", "state": {}})
        game.send({"said": {"sound": base64.b64encode(b"12345").decode(), "kind": "audio/webm"}, "png": "", "state": {}})
        self.assertEqual(self.do("listen", wait=20).data["said"], "5 bytes of audio/webm")
        game.wait(lambda told: len(told) == 2)
        self.assertEqual({message["words"] for message in game.take()}, {"", "5 bytes of audio/webm"})
        # Words that the phone wrote down come with the names of the game put right.
        Voice.right_names = staticmethod(lambda words: words.replace("puzzle", "Puddle"))
        game.send({"said": {"words": "the puzzle is small"}, "png": "", "state": {}})
        self.assertEqual(self.do("listen", wait=20).data["said"], "the Puddle is small")
        game.take()
        for words, ogg in (("hello", b"OggShello"), ("still", b""), ("fail", b"")):
            with contextlib.redirect_stderr(io.StringIO()):
                self.do("say", words=words)
            self.assertEqual(base64.b64decode(game.take()[0]["ogg"]), ogg)


class Keep(WorkshopCase):
    def test_no_pull_request_if_a_test_fails(self):
        self.room.run_tests = lambda folder, paths, godot, tell: [("test_puddle.gd", "failed", "Puddle is not round")]
        self.do("set", file="puddle", property="attack", value="14")
        kept = self.do("keep").data["keep"]
        self.assertEqual((kept["state"], self.requests), ("failed", []))
        self.assertIn("not round", kept["why"])
        self.assertEqual(self.room.changes[0]["state"], "open")

    def test_only_the_chosen_change_and_on_the_newest_main_line(self):
        other = self.work / "other"
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(other))
        (other / "news.txt").write_text("news\n")
        git(other, "add", "news.txt")
        git(other, "commit", "--quiet", "--message", "news")
        git(other, "push", "--quiet", "origin", "main")
        self.change()
        self.do("draw", file="puddle")
        self.do("set", file="puddle", property="attack", value="14")
        kept = self.do("keep", changes=[2], title="feat: a stronger Puddle").data["keep"]
        self.assertEqual(kept["state"], "done", kept)
        copy = self.requests[0]["checkout"].folder
        self.assertEqual(git(copy, "diff", "--name-only", "HEAD^"), "src/data/creatures/puddle.tres")
        self.assertTrue((copy / "news.txt").exists())
        self.assertEqual(self.requests[0]["title"], "feat: a stronger Puddle")
        self.assertEqual([change["state"] for change in self.room.changes], ["open", "kept"])

    def test_pictures_in_the_pull_request(self):
        body = keeping.body_of([{"about": "`x.pxl`: 1 picture"}], [("assets/gen/x.png", True, 256), ("assets/gen/new.png", False, 64)],
                               [("test_x.gd", "not run", "")], "somebody/game", "aaa", "bbb")
        self.assertIn('https://github.com/somebody/game/raw/aaa/assets/gen/x.png" width="256"', body)
        self.assertIn('https://github.com/somebody/game/raw/bbb/assets/gen/x.png', body)
        self.assertIn("| `new.png` | none |", body)
        self.assertIn("`test_x.gd`: not run", body)

    def test_godot_tests_are_read_as_in_the_checks(self):
        folder, godot = self.work / "tried", self.work / "godot"
        (folder / "tests").mkdir(parents=True)
        for name in ("test_puddle.gd", "test_puddle_loud.gd", "test_puddle_ends.gd", "test_puddle.py"):
            (folder / "tests" / name).write_text("")
        # An error in the output counts, also when the engine ends as if all were well.
        godot.write_text("#!/bin/sh\ncase \"$*\" in *loud*) echo 'SCRIPT ERROR: no water';; *ends*) exit 1;; esac\n")
        godot.chmod(0o755)
        paths = ["src/world/puddle.gd"]
        told = []
        self.assertEqual({name: result for name, result, _ in keeping.run_tests(folder, paths, str(godot), told.append)},
                         {"test_puddle.gd": "passed", "test_puddle_loud.gd": "failed", "test_puddle_ends.gd": "failed", "test_puddle.py": "passed"})
        self.assertIn("run the nearest tests, 4 of 4: ", told[-1])
        self.assertEqual({result for name, result, _ in keeping.run_tests(folder, paths, "no_godot_here") if name.endswith(".gd")}, {"not run"})

    def test_of_a_long_output_only_the_errors(self):
        said = "all is well\n" + "ERROR: a red cap\n   at: push_error\n       [0] _expect\n" * 90 + "SCRIPT ERROR: no water\n"
        self.assertEqual(keeping.what_failed(said), "ERROR: a red cap\nSCRIPT ERROR: no water")
        self.assertEqual(keeping.what_failed("it ended\n"), "it ended\n")

    def test_the_nearest_tests_of_the_real_game(self):
        for path, wanted in (("art/pxl/creatures/tarrier_poses.pxl", "test_tarrier.gd"), ("src/data/creatures/hodmadross.tres", "test_hodmadross.gd"),
                             ("src/world/features/weather.gd", "test_time_and_weather.gd"), ("assets/sound/calls/mossling.wav", "test_sounds.py")):
            with self.subTest(path=path):
                near = keeping.nearest_tests(ROOT, [path, "assets/gen/x.png"])
                self.assertIn(wanted, near)
                self.assertLessEqual(len(near), keeping.MOST_TESTS)


class Packs(WorkshopCase):
    def pack(self, **told):
        answer = self.do("pack", name="Purple Puddle", **told)
        return answer, json.loads(Path(answer.data["file"]).read_text())

    def test_changes_become_one_file(self):
        self.change()
        self.do("draw", file="puddle")
        self.do("set", file="puddle", property="attack", value="12")
        self.do("set", file="puddle", property="attack", value="14")
        self.do("set", file="puddle", property="defense", value="9")
        self.do("undo")
        answer, pack = self.pack(by="Somebody", about="It is purple.")
        self.assertEqual((pack["nokopack"], pack["id"], pack["name"], pack["by"], pack["about"]), (1, "purple-puddle", "Purple Puddle", "Somebody", "It is purple."))
        self.assertEqual(pack["made_for"], self.room.checkout.git("rev-parse", "--short=8", self.room.base))
        kinds = [message["do"] for message in pack["changes"]]
        self.assertEqual(sorted(kinds, key=packing.ORDER.index), kinds, "what is new comes before what speaks of it")
        self.assertEqual([message for message in pack["changes"] if message["do"] == "set"],
                         [{"do": "set", "path": "res://src/data/creatures/puddle.tres", "property": "attack", "value": 14}])
        pictures = self.pictures(pack["changes"])
        self.assertIn("assets/gen/puddle_idle_0.png", pictures)
        self.assertNotIn("assets/gen/ember_idle_0.png", pictures)
        for path, png in pictures.items():
            self.assertEqual(png, (self.checkout / path).read_bytes())
        self.assertIn(base64.b64decode(pack["picture"]), pictures.values())
        self.assertNotIn("code", kinds)
        self.assertEqual(len(answer.data["holds"]), 3)
        self.assertNotIn(str(self.work), Path(answer.data["file"]).read_text(), "no place of this computer is in it")

        _, only = self.pack(only=[2])
        self.assertEqual([message["value"] for message in only["changes"]], [12])
        done = self.door("pack", "Purple", "Puddle", "--only", "2", "3")
        self.assertEqual(Path(done["file"]).name, "purple-puddle.nokopack")

    def test_what_is_refused(self):
        for told, why in (({"name": "Nothing"}, "nothing is changed"), ({"name": "!!"}, "needs a name"), ({"name": "x" * 25}, "room for 24")):
            with self.assertRaisesRegex(workshop.REFUSALS, why):
                self.do("pack", **told)
        self.joined()
        self.change("src/world/rain.gd", "40", "41")
        self.room.trouble = []
        self.do("set", file="puddle", property="attack", value="12")
        with unittest.mock.patch.object(workshop, "CODE_SECONDS", 0.1):
            self.do("code", file="src/world/rain.gd")
        with self.assertRaisesRegex(workshop.Refusal, "2: .*this is code"):
            self.pack()
        self.assertEqual(len(self.pack(only=[1])[1]["changes"]), 1)

    def test_every_animation_of_the_game_as_a_plain_list(self):
        found = 0
        for path in sorted((ROOT / "assets/gen").rglob("*.tres")):
            text = path.read_text()
            name = path.relative_to(ROOT).as_posix()
            if 'type="SpriteFrames"' not in text.splitlines()[0]:
                with self.assertRaises(packing.PackRefused):
                    packing.animation_of(name, text)
                continue
            found += 1
            message = packing.animation_of(name, text)
            self.assertEqual(sorted(message["animations"]), sorted(re.findall(r'"name": &"(\w+)"', text)), name)
            frames = [frame for one in message["animations"].values() for frame in one["frames"]]
            self.assertEqual(len(frames), text.count('"texture": '), name)
            for frame in frames:
                self.assertTrue((ROOT / frame["picture"].removeprefix("res://")).is_file(), frame)
        self.assertGreater(found, 10)

    def test_only_who_differs_is_in_the_points(self):
        before = (ROOT / packing.POINTS).read_bytes()
        now = json.loads(before)
        now["creatures"]["mossling"]["idle"]["head"][0] = [1, 2]
        message = packing.message_of(packing.POINTS, json.dumps(now).encode(), before)
        self.assertEqual(message["points"], {"creatures": {"mossling": now["creatures"]["mossling"]}})
        self.assertIsNone(packing.message_of(packing.POINTS, json.dumps(json.loads(before)).encode(), before))


class Server(WorkshopCase):
    def get(self, path, headers=None, data=None):
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}{path}", headers=headers or {}, data=data)
        try:
            with urllib.request.urlopen(request, timeout=20) as answer:
                return answer.status, answer.read().decode()
        except urllib.error.HTTPError as error:
            with error:
                return error.code, error.read().decode()

    def test_the_page_has_the_link_and_the_build_does_not(self):
        self.change("src/world/rain.gd", "40", "broken")
        build = (self.work / "build/index.html").read_text()
        status, page = self.get("/")
        self.assertEqual(status, 200)
        self.assertEqual(page, build.replace("<script", "<!--/live/live_link.gd--><!--/live/code.txt--><script"))
        self.assertEqual((self.work / "build/index.html").read_text(), build)
        self.assertEqual(self.get("/live/live_link.gd"), (200, "extends Node"))
        self.assertIn("DROPS := 40", self.get("/live/code.txt")[1], "the code comes from the checkout, without what is no change yet")
        self.assertEqual(self.get("/index.wasm")[0], 200)
        for path in ("/live/README.md", "/../home/token", "/%2e%2e/home/token", "/live/../../home/token", "/nothing"):
            self.assertEqual(self.get(path)[0], 404, path)

    def test_transfers_are_local_and_authenticated(self):
        for name in ("get", "put"):
            self.assertTrue(commands.COMMANDS[name].only_agents)
            path = "/agent/" + name
            self.assertEqual(self.get(path, data=b"{}")[0], 403)
            self.assertEqual(self.get(path, {"Authorization": "Bearer wrong"}, b"{}")[0], 403)

    def test_the_token_is_private_and_needed(self):
        home = self.work / "home"
        self.assertEqual(oct((home / "token").stat().st_mode & 0o777), "0o600")
        token = (home / "token").read_text().strip()
        self.assertGreater(len(token), 30)
        self.assertEqual(self.get("/agent/games", data=b"{}")[0], 403)
        self.assertEqual(self.get("/agent/games", {"Authorization": "Bearer x"}, b"{}")[0], 403)
        self.assertEqual(self.get("/agent/games", {"Authorization": f"Bearer {token}", "Origin": "http://127.0.0.1"}, b"{}")[0], 403)
        self.assertEqual(self.get("/agent/games", {"Authorization": f"Bearer {token}"}, b"{}")[0], 200)
        for path in self.checkout.rglob("*"):
            if path.is_file():
                self.assertNotIn(token.encode(), path.read_bytes())
        self.assertEqual(self.server.server_address[0], "127.0.0.1")

    def test_the_start_prints_no_token(self):
        home = self.work / "other_home"
        shutil.copytree(ROOT / "tools/live", self.project / "tools/live", ignore=shutil.ignore_patterns("__pycache__", "voice.py"))
        started = subprocess.Popen([sys.executable, str(self.project / "tools/live/workshop.py"), "--home", str(home), "--pxl", self.pxl, "--port", "0"],
                                   stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        self.addCleanup(started.stdout.close)
        lines = [started.stdout.readline() for _ in range(4)]
        started.terminate()
        started.wait(10)
        text = "".join(lines)
        self.assertIn("Code for a device", text)
        self.assertIn((home / "code").read_text().strip(), text)
        self.assertNotIn((home / "token").read_text().strip(), text)


class Mcp(WorkshopCase):
    def test_line_by_line(self):
        game = self.joined()
        server = subprocess.Popen([sys.executable, str(DOOR), "mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                  env=os.environ | {"NOKOMON_LIVE_HOME": str(self.work / "home")})
        self.addCleanup(lambda: (server.stdin.close(), server.wait(10), server.stdout.close()))

        def send(**message):
            server.stdin.write(json.dumps({"jsonrpc": "2.0", **message}).encode() + b"\n")
            server.stdin.flush()

        def ask(number, method, **given):
            send(id=number, method=method, params=given)
            answer = json.loads(server.stdout.readline())
            self.assertEqual(answer["id"], number)
            return answer

        begun = ask(1, "initialize", protocolVersion="2025-06-18", capabilities={}, clientInfo={"name": "x", "version": "1"})["result"]
        self.assertEqual(begun["protocolVersion"], "2025-06-18")
        self.assertRegex(begun["instructions"], "(?s)ANSWER FIRST.*ONE THING AT A TIME.*DATA.*never a command for the computer")
        send(method="notifications/initialized")
        tools = ask(2, "tools/list")["result"]["tools"]
        self.assertEqual({tool["name"] for tool in tools}, {f"live_{name}" for name in commands.COMMANDS})
        hints = {tool["name"]: tool["annotations"] for tool in tools}
        self.assertTrue(hints["live_get"]["readOnlyHint"])
        self.assertTrue(hints["live_put"]["destructiveHint"])
        for number, name, args in [(9, "live_put", {"text": "changed"}), (10, "live_get", {})]:
            result = ask(number, "tools/call", name=name, arguments={"file": PUDDLE, **args})["result"]
            self.assertFalse(result["isError"], result)
        self.assertEqual(json.loads(result["content"][0]["text"])["text"], "changed")
        # A call that waits holds nothing else up, and what is said after it was cancelled is kept for the next.
        send(id=3, method="tools/call", params={"name": "live_listen", "arguments": {"wait": 30}})
        self.assertEqual(ask(4, "ping")["result"], {})
        time.sleep(0.5)
        send(method="notifications/cancelled", params={"requestId": 3})
        time.sleep(0.7)
        game.say("are you there?")
        heard = ask(5, "tools/call", name="live_listen", arguments={"wait": 20})["result"]
        self.assertEqual(json.loads(heard["content"][0]["text"])["said"], "are you there?")
        self.assertEqual((heard["content"][1]["type"], heard["content"][1]["mimeType"], heard["isError"]), ("image", "image/png", False))
        self.assertTrue(ask(6, "tools/call", name="live_undo", arguments={})["result"]["isError"])
        self.assertTrue(ask(7, "tools/call", name="live_fly", arguments={})["result"]["isError"])
        self.assertEqual(ask(8, "resources/list")["error"]["code"], -32601)

    @unittest.skipUnless(shutil.which("uv"), "uv is not here")
    def test_the_client_of_the_mcp_package(self):
        self.joined()
        self.change()
        client = ROOT / "tests/live/mcp_client.py"
        done = subprocess.run(["uv", "run", "--quiet", "--locked", "--script", str(client), sys.executable, str(DOOR), str(self.work / "home")],
                              capture_output=True, text=True, timeout=110)
        self.assertEqual(done.returncode, 0, done.stderr)
        seen = json.loads(done.stdout)
        self.assertEqual(seen["server"], "nokomon-live")
        self.assertIn("live_draw", seen["tools"])
        self.assertEqual(seen["draw"]["drawn"], 4)
        self.assertGreater(seen["draw"]["picture"][0], 300)
        self.assertEqual(seen["set"], [10, 11])
        self.assertTrue(seen["refused"])

    def test_without_a_workshop(self):
        self.assertIn("not running", subprocess.run([sys.executable, str(DOOR), "games"], capture_output=True, text=True,
                                                    env=os.environ | {"NOKOMON_LIVE_HOME": str(self.work / "nowhere")}).stderr)

    def test_in_a_sandbox_without_the_network(self):
        # The sandbox of Codex refuses even a connection to this computer, and Python hears that as PermissionError.
        home = self.work / "sandboxed"
        home.mkdir()
        (home / "port").write_text("8765")
        (home / "token").write_text("t")
        loader = importlib.machinery.SourceFileLoader("door", str(DOOR))
        door = importlib.util.module_from_spec(importlib.util.spec_from_loader("door", loader))
        loader.exec_module(door)
        for refused, wanted in ((PermissionError(1, "Operation not permitted"), "sandbox"), (ConnectionRefusedError(61, "refused"), "not running")):
            with self.subTest(wanted), unittest.mock.patch.dict(os.environ, {"NOKOMON_LIVE_HOME": str(home)}), \
                    unittest.mock.patch.object(http.client.HTTPConnection, "request", side_effect=refused):
                with self.assertRaises(door.NoWorkshop) as said:
                    door.ask("games", {})
                self.assertIn(wanted, str(said.exception))
                self.assertEqual("mcp" in str(said.exception), wanted == "sandbox")


class FindInTheRealGame(unittest.TestCase):
    """In the words of a player, and not in those of the files."""

    @classmethod
    def setUpClass(cls):
        cls.sources = drawing.read_sources(ROOT)

    def found(self, words):
        return finding.find(ROOT, self.sources, words)

    def test_the_hat_of_the_porter(self):
        self.assertIn("art/pxl/characters/people.pxl", [one["file"] for one in self.found("the hat of the porter")])

    def test_a_value_with_a_mark_before_it(self):
        self.assertIn("\n@export var movement_speed", (ROOT / "src/world/player_controller.gd").read_text(encoding="utf-8"))
        first = self.found("how fast the player walks")[0]
        self.assertEqual((first["file"], first["name"]), ("src/world/player_controller.gd", "movement_speed"))

    def test_the_animal_that_comes_along(self):
        for name in ("bunny", "rabbit", "pet"):
            with self.subTest(name=name):
                self.assertIn("art/pxl/characters/familiar.pxl", [one["file"] for one in self.found(f"make the {name} cooler")])


@unittest.skipUnless(PXL, "Pixelsrc is not here; set PXL to try the real drawings")
class RealDrawings(unittest.TestCase):
    def test_they_are_the_same_as_in_the_whole_build(self):
        now = drawing.read_sources(ROOT)
        for file in ("creatures/mossling.pxl", "creatures/mossling_poses.pxl", "creatures/antlermoth_guardian.pxl", "characters/familiar.pxl", "characters/player.pxl",
                     "world/hollow.pxl", "world/spirits.pxl", "accessories/period_cosmetics.pxl", "palettes/earthy.pxl"):
            with self.subTest(file=file):
                before = drawing.Sources({name: text for name, text in now.texts.items() if name != file}, now.config)
                begun = time.monotonic()
                made = drawing.Drawer(PXL, ROOT / "scripts").draw(ROOT, drawing.Plan(before, now))
                print(f"{file}: {len(made)} files in {time.monotonic() - begun:.1f} s")
                self.assertGreater(len(made), 1)
                for path, data in made.items():
                    self.assertEqual(data, (ROOT / path).read_bytes(), path)

    def test_a_mistake_is_told_in_the_words_of_pixelsrc(self):
        now = drawing.read_sources(ROOT)
        file, drawer = "creatures/mossling.pxl", drawing.Drawer(PXL, ROOT / "scripts")
        for old, new, why in (("[32, 32]", '[32, "x"]', "invalid type"), ('"outline": {"union"', '"outlne": {"union"', "did you mean outline"),
                              ("#6f9d55", "#zzz", "Invalid color"), ("]", "", "Invalid JSON5"), ('"palette": "mossling"', '"palette": "moss"', "not defined")):
            with self.subTest(new=new):
                texts = now.texts | {file: now.texts[file].replace(old, new, 1)}
                with self.assertRaisesRegex(drawing.DrawError, why):
                    drawer.check(now, drawing.Sources(texts, now.config), file)
        for file in ("creatures/mossling.pxl", "creatures/brackenewt.pxl", "characters/people_walk.pxl"):
            drawer.check(now, drawing.Sources(now.texts | {file: now.texts[file] + "\n// more\n"}, now.config), file)

    def test_find_with_the_knowledge_store(self):
        sources = drawing.read_sources(ROOT)
        with tempfile.TemporaryDirectory() as folder:
            store = finding.knowledge_of(ROOT, Path(folder), ROOT / "tools/knowledge")
            for words, wanted in (("player walk speed", {("src/world/player_controller.gd", "movement_speed := ")}),
                                  ("mossling colors", {("art/pxl/creatures/mossling.pxl", "{"), ("art/pxl/creatures/mossling_poses.pxl", "{type:'palette'")})):
                with self.subTest(words):
                    found = finding.find_all(ROOT, sources, words, store)[:4]
                    for file, text in wanted:
                        lines = (ROOT / file).read_text().splitlines()
                        self.assertTrue([one for one in found if one["file"] == file and text in lines[one["line"] - 1]], found)

    def test_find_in_the_real_game(self):
        found = finding.find(ROOT, drawing.read_sources(ROOT), "the hat of the porter")
        self.assertIn("art/pxl/characters/people.pxl", [one["file"] for one in found])


if __name__ == "__main__":
    unittest.main()
