"""Private sessions of the workshop. PrivateEntry has synthetic requests, without a listener. RealRooms has a small
workshop on this computer with real rooms and a small game. No browser, no game world, and nothing is sent anywhere."""
import contextlib
import http.client
import io
import json
import os
import shutil
import subprocess
from pathlib import Path
import sys
import tempfile
import threading
import unittest
from unittest.mock import Mock, patch

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools/live"))
sys.path[:0] = [str(Path(__file__).resolve().parent), str(Path(__file__).resolve().parent / "live")]
from stand_ins import SmallGame, git
from checkout import Checkout
import keeping
from test_live_workshop import WorkshopCase
import workshop
import rooms

DATA = "src/data/creatures/puddle.tres"
# What git knows of the owner of this computer. None of it may get into a patch.
NAME, EMAIL = "Mira Mustermann", "mira@home.example"


class PrivateEntry(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        root = Path(folder.name)
        (root / "index.html").write_text("const engine = new Engine(GODOT_CONFIG);")
        (root / "index.js").write_text("game")
        self.home = Mock(home=root, games={})
        self.home.name = rooms.HOME
        self.home.checkout.copy_of.side_effect = AssertionError("shared checkout")
        self.house = rooms.House(self.home, "1234", workshop.Answer, workshop.Refusal)
        self.house.no_code = True
        self.addCleanup(lambda: self.house.cancel(self.house._entry))
        self.server = object.__new__(workshop.Server)
        self.server.house = self.house
        self.server.proxy = "proxy"
        self.server.gate = workshop.Gate("1234", self.house.codes)
        self.server.build = root
        self.server.added = {}
        self.server.link = workshop.load_part(workshop.HERE / "game/add_to_build.py")
        self.server.rooms = Mock()
        self.server.rooms.room_of_game.return_value = None
        self.server.token = "local"
        self.cookies = {}
        self.home.another.side_effect = self.allocate

    def allocate(self, name):
        room = Mock(games={})
        room.name = name
        room.base = room.checkout.head = "base"
        room.checkout.dirty.return_value = []
        room.checkout.git.return_value = "base"

        def copy(paths, folder):
            (Path(folder) / "project.godot").write_text("\n[autoload]\nGame=\"*res://game.gd\"\n")

        room.checkout.copy_of.side_effect = copy
        return room

    def request(self, path, post=None, client="proxy", origin="https://example.test", **headers):
        h = object.__new__(workshop.Handler)
        h.path, h.server, h.client_address = path, self.server, (client, 1)
        h.headers = {"Host": "example.test", "Origin": origin, "Content-Length": str(len(post or b"")),
                     "Cookie": "; ".join(f"{k}={v}" for k, v in self.cookies.items()), **headers}
        h.rfile = io.BytesIO(post or b"")
        h.connection = Mock()
        h._send, h.send_error = Mock(), Mock()
        if "Upgrade" in headers:
            h.send_response, h.send_header, h.end_headers = Mock(), Mock(), Mock()
            h._talk = self.talk
            with patch.object(workshop.sockets, "Socket", return_value=self.line):
                h.do_GET()
            return h
        (h.do_GET if post is None else h.do_POST)()
        if h.send_error.called:
            return h.send_error.call_args.args[0], b"", {}
        args, kwargs = h._send.call_args
        more = kwargs.get("more", ())
        for key, value in more:
            if key == "Set-Cookie":
                name, content = value.split(";")[0].split("=", 1)
                self.cookies[name] = content
        return kwargs.get("status", 200), args[0], dict(more)

    def test_neutral_first_page(self):
        status, body, _ = self.request("/private/")
        self.assertEqual(status, 200)
        self.assertIn(b"method=post", body)
        self.assertNotIn(b"Engine", body)
        self.assertNotIn(workshop.COOKIE, self.cookies)
        self.assertFalse(self.house._list.exists())
        self.assertFalse(self.server.added)

    def reserve(self, **more):
        self.request("/private/")
        status, _, headers = self.request("/private/reserve", b"", **more)
        self.assertEqual(status, 303)
        prefix = headers["Location"]
        self.assertNotIn(self.cookies[workshop.TICKET], prefix)
        self.assertNotIn(self.cookies[workshop.PRIVATE_DEVICE], prefix)
        return prefix

    def hello(self, path, **hello):
        self.line = Mock()
        self.line.receive.return_value = json.dumps({"hello": hello})
        self.talk = Mock(side_effect=lambda *args: self.assertFalse(self.house.idle()))
        return self.request(path, Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})

    def test_private_load_and_one_hello(self):
        prefix = self.reserve()
        status, html, _ = self.request(prefix)
        self.assertEqual(status, 200)
        self.assertIn(b"persistentPaths = []", html)
        self.assertIn((prefix + "live/override.cfg").encode(), html)
        self.assertNotIn(b".home", html)
        self.assertEqual(self.request(prefix + "index.js")[1], b"game")
        settings = self.request(prefix + "live/override.cfg")[1]
        self.assertIn(b'room="2.private-1"', settings)
        self.assertIn(b'Nokomon live 2.private-1', settings)
        self.assertFalse(self.server.added)
        self.assertFalse(self.house._list.exists())
        self.hello(prefix + "live", room="1.home")
        self.talk.assert_not_called()
        self.line.close.assert_called_once_with(4003, "private entry unavailable")
        self.assertFalse(self.house._list.exists())
        self.hello(prefix + "live", room="2.private-1")
        self.assertEqual(self.talk.call_args.args[1].name, "private-1")
        self.assertEqual(self.house.page_of(2), "2.private-1")
        self.assertIsNone(self.house.player_of("2"))
        self.assertEqual(len(self.house._came), 1)
        self.assertEqual(self.request(prefix)[0], 403)
        self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_not_called()
        self.assertTrue(self.house.idle())

    def test_wrong_device_ticket_gateway_and_route(self):
        prefix = self.reserve()
        self.request(prefix)
        for key in (workshop.PRIVATE_DEVICE, workshop.TICKET):
            value = self.cookies.pop(key)
            self.assertEqual(self.request(prefix + "live/override.cfg")[0], 403)
            self.hello(prefix + "live", room="2.private-1")
            self.talk.assert_not_called()
            self.cookies[key] = value
        self.assertEqual(self.request(prefix, client="other")[0], 403)
        self.hello("/live", room="2.private-1")
        self.talk.assert_not_called()
        self.assertFalse(self.house._list.exists())

    def test_code_and_origin(self):
        self.request("/private/")
        for code in (b"", b"code=0000"):
            self.assertEqual(self.request("/private/reserve", code, client="other")[0], 403)
        self.assertEqual(self.request("/private/reserve", b"code=1234", origin="https://other.test")[0], 403)
        self.assertEqual(self.request("/private/reserve", b"code=0000")[0], 403)
        status, _, headers = self.request("/private/reserve", b"code=1234", client="other")
        self.assertEqual(status, 303)
        self.assertRegex(headers["Location"], r"^/private/[0-9]+/$")
        self.assertEqual(self.request(headers["Location"], client="other")[0], 200)

    def test_expiry_cancel_capacity_and_failure(self):
        prefix = self.reserve()
        with patch.object(rooms.time, "monotonic", return_value=self.house._entry.expires):
            self.assertTrue(self.house.idle())
            self.assertEqual(self.request(prefix)[0], 403)
        new = self.reserve()
        self.assertEqual(self.request(prefix)[0], 403)
        self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        self.assertEqual(self.request(new)[0], 403)
        with patch.object(rooms, "NEW_PLAYERS", 0):
            self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        self.home.another.side_effect = OSError()
        self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        self.assertTrue(self.house.idle())
        self.assertFalse(self.house._list.exists())
        self.assertFalse(self.server.added)

    def test_local_idle_and_busy(self):
        self.request("/private/")
        def idle(client=workshop.LOCAL, token="local", origin=""):
            return self.request("/agent/idle", b"", client, origin, Authorization="Bearer " + token)
        self.assertEqual(idle("proxy")[0], 404)
        self.assertEqual(idle(origin="https://example.test")[0], 403)
        self.server.rooms.door_of.return_value = None
        self.assertEqual(idle(token="wrong")[0], 403)
        self.assertEqual(json.loads(idle()[1]), {"idle": True})
        for games in ({1: object()}, None):
            self.home.games = games
            self.assertEqual(json.loads(idle()[1]), {"idle": False})
            self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        self.home.games = {}
        self.house.arriving("pending")
        self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        self.house.departed("pending")
        self.reserve()
        self.assertEqual(json.loads(idle()[1]), {"idle": False})
        self.assertFalse(self.house._list.exists())

    def test_racing_requests_and_ordinary_priority(self):
        self.request("/private/")
        allocating, resume = threading.Event(), threading.Event()

        def slow(name):
            allocating.set()
            resume.wait(3)
            return self.allocate(name)

        self.home.another.side_effect = slow
        answers = []
        worker = threading.Thread(target=lambda: answers.append(self.request("/private/reserve", b"")[0]))
        worker.start()
        try:
            self.assertTrue(allocating.wait(2))
            self.assertEqual(self.request("/private/reserve", b"")[0], 403)
            self.hello("/live", code="1234", room="1.home")
            self.talk.assert_called_once()
        finally:
            resume.set()
            worker.join(3)
        self.assertEqual(answers, [403])
        self.assertTrue(self.house.idle())

    def test_failed_ordinary_handshakes_preserve_reservation(self):
        prefix = self.reserve()
        self.assertEqual(self.request(prefix)[0], 200)

        def disconnect():
            self.assertEqual(self.request(prefix)[0], 403)
            raise ConnectionError()

        self.line, self.talk = Mock(), Mock()
        self.line.receive.side_effect = disconnect
        self.request("/live", Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})
        self.talk.assert_not_called()
        self.assertEqual(self.request(prefix)[0], 200)
        self.line.receive.side_effect = None
        self.line.receive.return_value = json.dumps({"hello": {"code": "0000"}})
        self.request("/live", client="other", Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})
        self.line.close.assert_called_once_with(4001, "wrong code")
        self.talk.assert_not_called()
        self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_called_once()

    def test_cancel_during_pending_upgrade_survives_disconnect(self):
        prefix = self.reserve()
        self.assertEqual(self.request(prefix)[0], 200)

        def disconnect():
            self.assertEqual(self.request(prefix)[0], 403)
            self.assertEqual(self.request("/private/cancel", b"")[0], 204)
            raise ConnectionError()

        self.line, self.talk = Mock(), Mock()
        self.line.receive.side_effect = disconnect
        self.request("/live", Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})
        self.line.receive.assert_called_once()
        self.talk.assert_not_called()
        self.assertEqual(self.request(prefix)[0], 403)
        self.assertEqual(self.request(prefix + "live/override.cfg")[0], 403)
        denied = self.hello(prefix + "live", room="2.private-1")
        denied.send_response.assert_not_called()
        self.talk.assert_not_called()
        self.assertFalse(self.house._list.exists())
        self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        self.assertTrue(self.house.idle())
        self.reserve()

    def test_cancel_requires_current_device_ticket_and_gateway(self):
        self.reserve()
        old_ticket = self.cookies[workshop.TICKET]
        self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        prefix = self.reserve()
        with patch.dict(self.cookies, {workshop.TICKET: old_ticket}):
            self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        with patch.dict(self.cookies, {workshop.PRIVATE_DEVICE: "f" * 32}):
            self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        self.assertEqual(self.request("/private/cancel", b"", client="other")[0], 204)
        self.assertEqual(self.request(prefix)[0], 200)
        self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_called_once()

    def test_upgrade_during_page_build_blocks_only_while_pending(self):
        prefix = self.reserve()
        files = self.server.link.files

        def arriving(**settings):
            self.house.arriving("pending")
            return files(**settings)

        with patch.object(self.server.link, "files", arriving):
            self.assertEqual(self.request(prefix)[0], 403)
        self.house.departed("pending")
        self.assertEqual(self.request(prefix)[0], 200)

    def test_private_client_hello_and_save(self):
        godot = os.environ.get("GODOT") or shutil.which("godot")
        if not godot or not sys.platform.startswith("linux"):
            self.skipTest("requires Godot and isolated XDG directories")
        prefix = self.reserve()
        self.assertEqual(self.request(prefix)[0], 200)
        root = self.server.build
        for script in ("live_link.gd", "live_ears.gd"):
            shutil.copy(workshop.HERE / "game" / script, root)
        # Stand in for tools that depend on the full game and its imported classes.
        for part in ("pictures", "scripts", "looks", "places", "hands"):
            (root / f"live_{part}.gd").write_text(
                "extends RefCounted\nfunc _init(link): pass\nfunc has_sources(): return false\n")
        for script in ("live_sounds.gd", "live_speech.gd", "talk_panel.gd"):
            (root / script).write_text("extends Node\nvar link\n")
        shutil.copy(Path(__file__).parent / "live/private_client.gd.txt", root / "private_client.gd")
        shared = root / "godot/app_userdata/Synthetic"
        shared.mkdir(parents=True)
        (shared / "save.json").write_text("shared")
        # Use the served room and save directory, without starting the game's autoloads.
        settings = self.request(prefix + "live/override.cfg")[1].decode()
        (root / "project.godot").write_text(
            'config_version=5\n[application]\nconfig/name="Synthetic"\n[live]\n'
            + settings.split("[live]\n", 1)[1])
        env = dict(os.environ, HOME=str(root), XDG_DATA_HOME=str(root),
                   XDG_CACHE_HOME=str(root), XDG_CONFIG_HOME=str(root))
        result = subprocess.run([godot, "--headless", "--path", root, "--script", "private_client.gd", "--", "--code=1234"],
                                capture_output=True, text=True, env=env, timeout=15)
        self.assertEqual(result.returncode, 0, result.stderr)
        packets = [json.loads(line[7:]) for line in result.stdout.splitlines() if line.startswith("packet=")]
        self.assertEqual(len(packets), 1, result.stderr)
        isolated = root / "Nokomon live 2.private-1"
        self.assertTrue(isolated.is_dir())
        self.assertFalse((isolated / "save.json").exists())
        hello = packets[0]["hello"]
        self.assertFalse(hello.get("code"))
        self.assertFalse(hello.get("device"))
        self.line, self.talk = Mock(), Mock()
        self.line.receive.return_value = json.dumps(packets[0])
        self.request(prefix + "live", Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})
        self.talk.assert_called_once()

    def test_ordinary_join_wins_after_private_load(self):
        prefix = self.reserve()
        self.request(prefix)
        self.hello("/live", code="1234", room="1.home")
        self.talk.assert_called_once()
        self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_not_called()
        self.assertEqual(len(self.house.players), 1)

    def test_two_contenders_have_one_winner(self):
        barrier = threading.Barrier(2)
        winners = []

        def compete(device):
            barrier.wait(3)
            entry = self.house.reserve(device, True)
            if entry:
                winners.append(entry)

        thread = threading.Thread(target=compete, args=("a" * 32,))
        thread.start()
        compete("b" * 32)
        thread.join(3)
        self.assertEqual(len(winners), 1)
        self.home.another.assert_called_once()
        self.assertFalse(self.house._list.exists())

    def test_normal_invite_and_guest_still_work(self):
        invite = self.house.do_invite({"apart": True}, None).data
        self.hello("/live", code=invite["code"], room="2.room-2")
        self.assertEqual(self.talk.call_args.args[1].name, "room-2")
        with patch.object(rooms, "NEW_PLAYERS", 0):
            self.hello("/live", device="a" * 32)
            self.assertIs(self.talk.call_args.args[1], self.home)

    def test_failed_page_and_registration_release_entry(self):
        prefix = self.reserve()
        with patch.object(self.server.link, "files", side_effect=ValueError()):
            self.assertEqual(self.request(prefix)[0], 403)
        self.assertTrue(self.house.idle())
        prefix = self.reserve()
        self.request(prefix)
        with patch.object(self.house, "_write", side_effect=OSError()):
            self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_not_called()
        self.assertTrue(self.house.idle())
        self.assertEqual(len(self.house.players), 1)
        self.assertEqual(list(self.house.rooms), ["home"])
        self.assertFalse(self.house._came)

    def test_abandoned_checkout_after_restart(self):
        project = self.server.build / "project"
        for folder in ("scripts", "src"):
            (project / folder).mkdir(parents=True)
            (project / folder / "example.gd").write_text("extends Node")
        settings = project / "project.godot"
        settings.write_text('\n[autoload]\nFirst="*res://src/example.gd"\n')
        git(project, "init", "--quiet", "--initial-branch", "main")
        git(project, "add", ".")
        git(project, "commit", "-qm", "first build")

        def restart():
            home = workshop.make_room(self.server.build / "house", project)
            self.house = self.server.house = rooms.House(home, "1234", workshop.Answer, workshop.Refusal)
            self.house.no_code = True
            self.server.gate = workshop.Gate("1234", self.house.codes)

        restart()
        self.reserve()
        checkout = self.house._entry.room.checkout
        self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        restart()
        self.assertEqual(self.request(self.reserve())[0], 200)
        self.assertEqual(self.request("/private/cancel", b"")[0], 204)
        settings.write_text('\n[autoload]\nSecond="*res://src/example.gd"\n')
        git(project, "commit", "-qam", "second build")
        restart()
        self.assertNotEqual(checkout.head, self.house.home.base)
        self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        self.assertTrue(self.house.idle())
        self.assertFalse(self.house._list.exists())

    def test_dirty_unclaimed_checkout_is_preserved(self):
        room = self.allocate("private-1")
        room.checkout.dirty.return_value = ["project.godot"]
        self.home.another.side_effect = lambda name: room
        self.request("/private/")
        self.assertEqual(self.request("/private/reserve", b"")[0], 403)
        room.checkout.copy_of.assert_not_called()
        self.assertTrue(self.house.idle())

    def test_missing_link_helper_releases_reservation(self):
        prefix = self.reserve()
        link = self.server.link
        overlay = self.server.build / "overlay"
        overlay.mkdir()
        for script in link.HERE.glob("*.gd"):
            if script.name != "live_ears.gd":
                (overlay / script.name).write_bytes(script.read_bytes())
        with patch.object(link, "HERE", overlay):
            status, body, _ = self.request(prefix)
        self.assertEqual(status, 403)
        self.assertNotIn(b"Engine", body)
        self.assertTrue(self.house.idle())
        self.assertEqual(self.request(prefix + "live/override.cfg")[0], 403)
        self.assertFalse(self.house._list.exists())

    def test_incomplete_overlay_cannot_start_engine(self):
        prefix = self.reserve()
        with patch.object(self.server.link, "files", return_value={"live_link.gd": b"partial"}):
            status, body, _ = self.request(prefix)
        self.assertEqual(status, 403)
        self.assertNotIn(b"Engine", body)
        self.assertTrue(self.house.idle())
        self.assertFalse(self.house._list.exists())

    def test_upgrade_blocks_entry_before_hello_and_releases_on_disconnect(self):
        self.request("/private/")

        def disconnect():
            self.assertFalse(self.house.idle())
            self.assertEqual(self.request("/private/reserve", b"")[0], 403)
            raise ConnectionError()

        self.line = Mock()
        self.line.receive.side_effect = disconnect
        self.talk = Mock()
        self.request("/live", Upgrade="websocket", **{"Sec-WebSocket-Key": "test"})
        self.talk.assert_not_called()
        self.assertTrue(self.house.idle())
        self.assertFalse(self.house._list.exists())

    def test_full_at_hello_never_becomes_guest(self):
        prefix = self.reserve()
        self.request(prefix)
        with patch.object(rooms, "NEW_PLAYERS", 0):
            self.hello(prefix + "live", room="2.private-1")
        self.talk.assert_not_called()
        self.assertFalse(self.house._list.exists())


class RealRooms(WorkshopCase):
    """Real rooms and real git, on a computer whose owner has told git their name and has hooks of their own."""

    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        (cls.pattern / "project.godot").write_text('\n[autoload]\nRain="*res://src/world/rain.gd"\n')
        git(cls.pattern, "commit", "--quiet", "--all", "--message", "a game that can be linked")
        git(cls.pattern, "push", "--quiet", "origin", "main")

    def setUp(self):
        owner = tempfile.TemporaryDirectory()
        self.addCleanup(owner.cleanup)
        self.owner = Path(owner.name)
        hooks = self.owner / "hooks"
        hooks.mkdir()
        for name in ("pre-commit", "commit-msg", "post-commit", "post-checkout", "reference-transaction", "pre-push"):
            (hooks / name).write_text(f"#!/bin/sh\necho {name} in $(pwd) >> '{self.owner}/hooks-that-ran'\n")
            (hooks / name).chmod(0o755)
        self.configure(f"[user]\n\tname = {NAME}\n\temail = {EMAIL}\n[core]\n\thooksPath = {hooks}\n[format]\n\tsignature = {NAME}\n")
        told = {"HOME": str(self.owner), "XDG_CONFIG_HOME": str(self.owner / "config")}
        self.enterContext(patch.dict(os.environ, told))
        for name in [name for name in os.environ if name.startswith("GIT_")]:
            del os.environ[name]
        super().setUp()
        self.house = self.server.house
        self.server.link = workshop.load_part(workshop.HERE / "game/add_to_build.py")
        (self.server.build / "index.html").write_text("const engine = new Engine(GODOT_CONFIG);")

    def configure(self, text):
        with open(self.owner / ".gitconfig", "a") as file:
            file.write(text)

    def request(self, method, path, body=None):
        line = http.client.HTTPConnection("127.0.0.1", self.port, timeout=30)
        self.addCleanup(line.close)
        line.request(method, path, body, {"Origin": f"http://127.0.0.1:{self.port}", "Cookie": self.cookies})
        answer = line.getresponse()
        answer.read()
        new = [value.split(";")[0] for name, value in answer.getheaders() if name == "Set-Cookie"]
        self.cookies = "; ".join(filter(None, [self.cookies, *new]))
        return answer

    def reserve(self):
        """Until the page of a private session is there, and no game has said hello."""
        self.cookies = ""
        self.request("GET", "/private/")
        prefix = self.request("POST", "/private/reserve", f"code={self.server.gate.code}").getheader("Location")
        self.assertEqual(self.request("GET", prefix).status, 200)
        return prefix

    def enter(self):
        """The game and the room of somebody who plays privately."""
        prefix = self.reserve()
        game = SmallGame(self.port, "", path=prefix + "live", cookie=self.cookies, origin=f"http://127.0.0.1:{self.port}", room="2.private-1")
        self.addCleanup(game.close)
        self.until(lambda: "private-1" in self.house.rooms and self.house.rooms["private-1"].games)
        return game, self.house.rooms["private-1"]

    def chat(self, game, words):
        game.take()
        game.say(words)
        game.wait(lambda told: any(message["do"] == "say" for message in told), 60)
        return next(message["words"] for message in game.take() if message["do"] == "say")

    def assert_names_nobody(self, text):
        for word in (NAME, EMAIL, "Mira", "home.example"):
            self.assertNotIn(word, text)

    def patch_of(self, room, count=1):
        """The text of the newest patch of a room, of which there are so many."""
        files = sorted((room.home / "patches").glob("*.patch"), key=lambda file: file.stat().st_mtime_ns)
        self.assertEqual(len(files), count)
        self.assert_names_nobody(files[-1].with_suffix(".md").read_text())
        return files[-1].read_text()

    def assert_shared_is_untouched(self):
        self.assertEqual((self.room.changes, self.room.checkout.head), ([], self.room.base))
        self.assertIn("attack = 10", (self.checkout / DATA).read_text())
        self.assertFalse((self.room.home / "patches").exists() or (self.room.home / "keep").exists())

    def assert_nothing_is_published(self):
        self.assertEqual(self.requests, [])
        self.assertEqual(git(self.work / "origin.git", "branch", "--format=%(refname:short)"), "main")

    # --- Whose name is in a patch ---

    def test_files_only_by_chat_and_by_command_line(self):
        game, room = self.enter()
        for number, (name, keep) in enumerate((("attack", lambda: self.chat(game, "/keep --file-only")),
                                               ("defense", lambda: self.door("keep", "--file-only", "--room", "private-1"))), 1):
            self.assertIn("is 14", self.chat(game, f"/set puddle {name} 14"))
            keep()
            self.assertEqual(room.keeping["state"], "done", room.keeping)
            text = self.patch_of(room, number)
            self.assertIn(f"+{name} = 14", text)
            self.assertIn("\nFrom: Nokomon workshop <workshop@localhost>\n", text)
            self.assert_names_nobody(text)
        self.assertFalse((self.owner / "hooks-that-ran").exists())
        self.assert_shared_is_untouched()
        self.assert_nothing_is_published()

    def test_a_name_from_elsewhere_is_in_no_patch_either(self):
        git(self.project, "config", "user.name", NAME)
        git(self.project, "config", "user.email", EMAIL)
        told = {f"GIT_{who}_{what}": value for who in ("AUTHOR", "COMMITTER") for what, value in (("NAME", NAME), ("EMAIL", EMAIL))}
        with patch.dict(os.environ, told | {"EMAIL": EMAIL}):
            self.do("set", file="puddle", property="attack", value="14")
            self.assertEqual(self.do("keep", **{"file-only": True}).data["keep"]["state"], "done")
            self.assert_names_nobody(self.patch_of(self.room))
            # And in none of what a closed room leaves behind.
            self.house.do("open", {"no-game": True})
            self.house.do("set", {"file": "puddle", "property": "defense", "value": "9", "room": "try-1"})
            left = self.house.do("close", {"rooms": "try-1"}).data["left"]["try-1"]
            self.assert_names_nobody(Path(left).read_text())
        self.assertNotIn(NAME, git(self.project, "log", "--all", "--format=%an %ae %cn %ce"))

    def test_what_the_owner_ignores_and_how_they_see_files_changes_no_patch(self):
        for folder in (self.owner / "config/git", self.owner / ".config/git"):
            folder.mkdir(parents=True)
            (folder / "ignore").write_text("*.gd\n*.tres\n")
            (folder / "attributes").write_text("*.tres binary\n")
        self.do("set", file="puddle", property="attack", value="14")
        new = self.checkout / "src/new.gd"
        new.write_text("extends Node\n")
        self.assertEqual(self.room.checkout.dirty(), ["src/new.gd"])
        self.assertEqual(self.do("keep", **{"file-only": True}).data["keep"]["state"], "done")
        self.assertIn("+attack = 14", self.patch_of(self.room))

    def test_what_reaches_the_project_still_has_the_configuration(self):
        # How to get there and with which password is in the configuration of whoever runs the workshop. Here it is another address.
        self.configure(f'[url "{self.work / "origin.git"}"]\n\tinsteadOf = https://git.example/game.git\n'
                       '[url "https://github.com/"]\n\tinsteadOf = hub:\n')
        git(self.project, "remote", "set-url", "origin", "hub:maker/game.git")
        self.assertEqual(Checkout(self.project).repository(), "maker/game")
        git(self.project, "remote", "set-url", "origin", "https://git.example/game.git")
        self.do("set", file="puddle", property="attack", value="14")
        self.room.open_pull_request = keeping.open_pull_request

        def gh(_folder, *words, given=None):
            said = json.dumps({"viewerPermission": "WRITE", "parent": None}) if words[0] == "repo" else "https://github.com/maker/game/pull/7"
            return subprocess.CompletedProcess(words, 0, said, "")

        with patch.object(keeping, "_gh", gh), patch.object(keeping.shutil, "which", return_value="gh"), \
                patch.object(Checkout, "repository", lambda _self: "maker/game"):
            kept = self.do("keep").data["keep"]
        self.assertEqual(kept.get("pull_request"), "https://github.com/maker/game/pull/7", kept)
        pushed = git(self.work / "origin.git", "log", "-1", "--format=%an %ae %cn %ce", kept["branch"])
        self.assertEqual(pushed, " ".join(["Nokomon workshop workshop@localhost"] * 2))
        # The other side is on this computer here, and its hooks are its own.
        ran = self.owner / "hooks-that-ran"
        self.assertEqual({line.partition(" in ")[2] for line in ran.read_text().splitlines()} if ran.exists() else set(), {str(self.work / "origin.git")})

    def test_a_project_that_another_user_owns(self):
        # Whoever said in their configuration that this is right would else be refused, and git would tell them to say it there again.
        self.configure(f"[safe]\n\tdirectory = {self.project}\n")
        with patch.dict(os.environ, {"GIT_TEST_ASSUME_DIFFERENT_OWNER": "1"}):
            self.assertEqual(Checkout(self.project).head, self.room.base)

    # --- A private change goes public only after a yes ---

    def test_a_question_before_a_private_change_goes_public(self):
        game, room = self.enter()
        self.chat(game, "/set puddle attack 14")
        self.chat(game, "/keep 1 --file-only")
        said = self.chat(game, "/keep 1")
        self.assertIn("public", said)
        self.assertIn("/keep 1 --public", said)
        said = self.door("keep", "1", "--title", "feat: a strong Puddle", "--room", "private-1", code=1)["why"]
        self.assertIn("public", said)
        self.assertIn("keep 1 --public --title 'feat: a strong Puddle' --room private-1", said)
        self.assertEqual((room.changes[0]["state"], room.changes[0].get("only_file")), ("kept", True))
        self.assert_nothing_is_published()
        # The same for one that was never kept, and for all open ones together.
        self.chat(game, "/set puddle defense 9")
        for words in ("/keep", "/keep 2", "/keep 1 2"):
            self.assertIn("--public", self.chat(game, words))
        self.assertEqual(room.changes[1]["state"], "open")
        self.assert_nothing_is_published()
        # Once the answer is yes, nothing more is asked.
        self.assertIn("https://example.com/pull/1", self.chat(game, "/keep 1 --public"))
        self.assertEqual(len(self.requests), 1)
        self.assertEqual(room.changes[0]["kept_in"], "https://example.com/pull/1")
        self.assert_shared_is_untouched()

    def test_a_private_change_stays_private_in_other_rooms(self):
        game, _ = self.enter()
        self.chat(game, "/set puddle attack 14")
        self.house.do("open", {"from": "private-1", "no-game": True})
        self.house.do("open", {"from": "try-1", "no-game": True})
        self.house.do("set", {"file": "puddle", "property": "defense", "value": "9", "room": "try-2"})
        self.house.do("bring", {"source": "private-1", "room": "home"})
        for room in ("try-1", "try-2", "home"):
            with self.subTest(room=room), self.assertRaisesRegex(workshop.Refusal, "--public"):
                self.house.do("keep", {"room": room})
        with self.assertRaisesRegex(workshop.Refusal, "--public"):
            self.house.do("keep", {"room": "try-2", "changes": [2]})
        self.assert_nothing_is_published()
        # What was made in the shared room beside it is nobody's secret.
        self.house.do("set", {"file": "puddle", "property": "defense", "value": "8", "room": "home"})
        self.assertEqual(self.house.do("keep", {"room": "home", "changes": [2]}).data["keep"]["state"], "done")
        self.assertEqual(len(self.requests), 1)

    # --- Changes from before a change said that it is private ---

    def lists(self):
        home = self.work / "home"
        return [file for folders in ("", "rooms/*/", "isolated/*/") for file in home.glob(f"{folders}changes.json")]

    def from_before(self):
        """The workshop ends. An older one has left its files: no change and no room in them says whether it is private."""
        self.server.shutdown()
        self.server.server_close()
        for file in self.lists():
            if "private" in file.read_text():
                file.write_text(json.dumps([{key: value for key, value in change.items() if key != "private"} for change in json.loads(file.read_text())]))
        for file in (self.work / "home/isolated").glob("*/room.json"):
            file.write_text(json.dumps({key: value for key, value in json.loads(file.read_text()).items() if key != "private"}))
        self.go_on()

    def go_on(self):
        build, link = self.server.build, self.server.link
        self.open_room()
        self.server = workshop.make_server(self.room, build, port=0)
        self.server.link, self.house, self.port = link, self.server.house, self.server.server_port
        threading.Thread(target=self.server.serve_forever, args=(0.05,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def set(self, name, value, room):
        return self.house.do("set", {"file": "puddle", "property": name, "value": str(value), "room": room}).data["change"]

    def bring(self, source, room="home"):
        return self.house.do("bring", {"source": source, "room": room}).data["changes"]

    def assert_asked(self, room, *changes):
        before = len(self.requests)
        for told in ({"changes": list(changes)}, {}):
            with self.assertRaisesRegex(workshop.Refusal, "--public"):
                self.house.do("keep", {"room": room} | told)
        self.assertEqual(len(self.requests), before)

    def assert_kept(self, room, *changes, **more):
        before = len(self.requests)
        kept = self.house.do("keep", {"room": room, "changes": list(changes)} | more).data["keep"]
        self.assertEqual((kept["state"], len(self.requests)), ("done", before + 1), kept)

    def test_an_old_private_change_in_the_shared_room(self):
        game, _ = self.enter()
        self.chat(game, "/set puddle attack 14")
        change, = self.bring("private-1")
        self.from_before()
        self.assert_asked("home", change)
        self.assert_asked("private-1", 1)
        # Once, and a new start changes nothing about it.
        self.go_on()
        self.assert_asked("home", change)
        self.assert_kept("home", change, public=True)

    def test_an_old_private_change_by_way_of_closed_rooms(self):
        game, room = self.enter()
        self.chat(game, "/set puddle attack 14")
        for change in room.changes:
            change.pop("private", None)
        self.house.do("open", {"from": "private-1", "no-game": True})
        self.house.do("open", {"from": "try-1", "no-game": True})
        change, = self.bring("try-1")
        self.assert_asked("home", change)
        made = self.set("defense", 9, "try-2")
        self.house.do("close", {"rooms": "try-1"})
        self.from_before()
        self.assert_asked("home", change)
        # That try-2 came from a private room stood only in try-1.
        self.assert_asked("try-2", made)
        brought = self.bring("try-2")
        self.assert_asked("home", *brought)

    def test_an_old_private_change_that_went_round(self):
        game, _ = self.enter()
        self.chat(game, "/set puddle attack 14")
        self.bring("private-1")
        self.house.do("open", {"from": "home", "no-game": True})
        self.house.do("invite", {"apart": True})
        change, = self.bring("home", "room-3")
        self.from_before()
        self.assert_asked("try-1", 1)
        self.assert_asked("room-3", change)
        made = self.set("defense", 9, "try-1")
        self.assert_kept("try-1", made)

    def test_an_old_change_of_which_nobody_knows_the_origin(self):
        self.enter()
        self.house.do("open", {"from": "home", "no-game": True})
        self.set("attack", 14, "try-1")
        change, = self.bring("try-1")
        self.house.do("close", {"rooms": "try-1"})
        mine = self.set("defense", 9, "home")
        self.from_before()
        self.assert_asked("home", change)
        self.assert_kept("home", mine)

    def test_an_old_change_that_is_clearly_shared_needs_no_question(self):
        self.enter()
        self.house.do("open", {"from": "home", "no-game": True})
        self.house.do("invite", {"apart": True})
        mine = self.set("attack", 14, "home")
        self.set("defense", 9, "try-1")
        self.set("rarity", 2, "room-3")
        brought = [*self.bring("try-1"), *self.bring("room-3")]
        self.from_before()
        for change in (mine, *brought):
            self.assert_kept("home", change)

    def test_an_old_home_without_a_private_room_needs_no_question(self):
        self.house.do("open", {"from": "home", "no-game": True})
        self.house.do("open", {"from": "try-1", "no-game": True})
        self.set("attack", 14, "try-2")
        change, = self.bring("try-2")
        self.house.do("close", {"rooms": "try-1 try-2"})
        mine = self.set("defense", 9, "home")
        self.from_before()
        self.assert_kept("home", change, mine)
        # Nor is its list written anew at each start.
        file, = self.lists()
        before = file.stat().st_mtime_ns, file.read_bytes()
        self.go_on()
        self.assertEqual((file.stat().st_mtime_ns, file.read_bytes()), before)

    def test_an_old_list_that_cannot_be_read_makes_nothing_public(self):
        self.enter()
        self.house.do("open", {"from": "home", "no-game": True})
        mine = self.set("defense", 9, "home")
        self.set("attack", 14, "try-1")
        change, = self.bring("try-1")
        broken = self.work / "home/isolated/try-1/changes.json"
        for text in ("[{", "{}", "[1]", '[{"number": 1}]'):
            with self.subTest(text=text), contextlib.redirect_stderr(io.StringIO()):
                broken.write_text(text)
                self.from_before()
                self.assert_asked("home", change)
        self.assert_kept("home", mine)

    # --- Which room is meant ---

    def test_before_the_private_hello_no_room_is_guessed(self):
        self.do("set", file="puddle", property="attack", value="14")
        self.reserve()
        for words in (("keep", "--file-only"), ("keep",), ("drop",), ("undo",), ("set", "puddle", "attack", "15")):
            with self.subTest(words=words):
                said = self.door(*words, code=1)["why"]
                self.assertIn("--room home", said)
                self.assertIn("private-1", said)
        self.assertEqual([change["state"] for change in self.room.changes], ["open"])
        self.assertFalse((self.room.home / "patches").exists())
        self.assertEqual(self.door("keep", "--file-only", "--room", "home")["keep"]["state"], "done")
        # When nobody is about to come in any more there is only one room again.
        self.assertEqual(self.request("POST", "/private/cancel", "").status, 204)
        self.assertEqual(self.door("undo", "1")["undone"][0][:2], "1:")

    # --- Two at the same time ---

    @contextlib.contextmanager
    def one_second(self):
        """As long as this lasts, the clock by which a branch is named stands still."""
        now = workshop.datetime.now(workshop.timezone.utc)
        with patch.object(workshop, "datetime", Mock(wraps=workshop.datetime, now=lambda *_zone: now)):
            yield

    def test_two_rooms_keep_the_same_file_in_the_same_second(self):
        game, room = self.enter()
        self.chat(game, "/set puddle attack 14")
        self.do("set", file="puddle", property="attack", value="15")
        both = threading.Barrier(2)

        def keep(one):
            both.wait(10)
            one.do("keep", {"file-only": True})

        with self.one_second():
            workers = [threading.Thread(target=keep, args=(one,)) for one in (room, self.room)]
            for worker in workers:
                worker.start()
            for worker in workers:
                worker.join(60)
            self.assertEqual([one.keeping["state"] for one in (room, self.room)], ["done", "done"], [room.keeping, self.room.keeping])
            # And the same room twice: the first patch and its branch stay as they are.
            first = room.keeping
            room.do("keep", {"changes": [1], "file-only": True})
        self.assertEqual(len({first["branch"], room.keeping["branch"], self.room.keeping["branch"]}), 3)
        self.assertEqual(git(self.project, "rev-parse", first["branch"]), first["commit"])
        self.assertIn("+attack = 14", Path(first["file"]).read_text())
        self.assertIn("+attack = 14", self.patch_of(room, 2))
        self.assertIn("+attack = 15", self.patch_of(self.room))

    def test_if_git_cannot_do_it_now_the_second_try_works(self):
        game, room = self.enter()
        self.chat(game, "/set puddle attack 14")
        # As if another room were at the same place at this moment.
        other = self.work / "other"
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(other))
        git(other, "commit", "--quiet", "--allow-empty", "--message", "news")
        git(other, "push", "--quiet", "origin", "main")
        lock = self.project / ".git/refs/remotes/origin/main.lock"
        lock.parent.mkdir(parents=True, exist_ok=True)
        lock.touch()
        said = self.chat(game, "/keep 1 --public")
        self.assertIn("Nothing is lost", said)
        self.assertIn("/keep 1 --public", said)
        self.assertEqual((room.changes[0]["state"], self.requests), ("open", []))
        lock.unlink()
        self.assertIn("https://example.com/pull/1", self.chat(game, "/keep 1 --public"))
        self.assertIn("attack = 14", (self.requests[0]["checkout"].folder / DATA).read_text())

    def test_what_a_second_try_cannot_repair_does_not_ask_for_one(self):
        for old, new in (("#55aa66", "#aa55aa"), ("#aa55aa", "#111111")):
            self.change(old=old, new=new)
            self.do("draw", file="puddle")
        why = self.do("keep", changes=[2], **{"file-only": True}).data["keep"]["why"]
        self.assertIn("another change touches the same place", why)
        self.assertNotIn("again", why)


if __name__ == "__main__":
    unittest.main()
