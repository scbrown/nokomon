"""Synthetic workshop requests. No listener, browser or game world."""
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
sys.path.insert(0, str(Path(__file__).resolve().parent / "live"))
from stand_ins import git
import workshop
import rooms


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


if __name__ == "__main__":
    unittest.main()
