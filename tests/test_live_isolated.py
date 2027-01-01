#!/usr/bin/env python3
"""Rooms of the live workshop that are closed to each other (standard library only).

With the small project of tests/live/stand_ins.py, whose game is a program of its own that can crash.
tests/tools/live_rooms.py does the same with the finished Linux build.
"""
import base64
import io
import json
import os
from pathlib import Path
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time
import unittest
from unittest import mock
import urllib.error
import urllib.request

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tests"), str(ROOT / "tests/live"), str(ROOT / "tools/live")]
from stand_ins import git, small_build  # noqa: E402
from test_live_workshop import DOOR, PUDDLE, WorkshopCase  # noqa: E402
import commands  # noqa: E402
from checkout import Checkout  # noqa: E402
import isolated  # noqa: E402
import pixels  # noqa: E402
import private_paths  # noqa: E402
import unseen  # noqa: E402
import workshop  # noqa: E402

DATA = "src/data/creatures/puddle.tres"
LINK = '''
def files(project, code="", address="", commit="", folder="/", player=1, room=""):
    import json
    return {"live_link.gd": b"extends Node", "code.txt": (project / "src/world/rain.gd").read_bytes(),
            "override.cfg": f"[live]\\naddress={json.dumps(address)}\\ncode={json.dumps(code)}\\n".encode()}
def page(html, names, prefix):
    return html
'''


def is_alive(number):
    try:
        return Path(f"/proc/{number}/stat").read_text().rpartition(")")[2].split()[0] != "Z"
    except OSError:
        return False


class RoomsCase(WorkshopCase):
    places = 3

    def setUp(self):
        super().setUp()
        self.build, display = small_build(self.work)
        patched = mock.patch.dict(os.environ, {"PATH": f"{display}{os.pathsep}{os.environ['PATH']}"})
        patched.start()
        self.addCleanup(patched.stop)
        (self.work / "link/add_to_build.py").write_text(LINK)
        self.begin_again()

    def begin_again(self):
        """A workshop on the same folder, as after a new start."""
        self.server.shutdown()
        self.server.server_close()
        self.open_room()
        self.server = workshop.make_server(self.room, self.work / "build", port=0, link=self.work / "link", linux_build=self.build, places=self.places)
        self.port, self.rooms = self.server.server_port, self.server.rooms
        threading.Thread(target=self.server.serve_forever, args=(0.05,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)

    def do(self, name, **told):
        return self.server.house.do(name, commands.checked(name, {key.replace("_", "-"): value for key, value in told.items()}))

    def opened(self, count=1, **told):
        rooms = self.do("open", count=count, **told).data["rooms"]
        return [self.rooms.rooms[room["room"]] for room in rooms]

    def refused(self, why, name, **told):
        with self.assertRaisesRegex(workshop.REFUSALS, why):
            self.do(name, **told)

    def edit(self, room, file, old, new):
        path = room.checkout.folder / file
        self.assertIn(old, path.read_text())
        path.write_text(path.read_text().replace(old, new))

    def paint(self, room, color):
        self.edit(room, PUDDLE, "#55aa66", color)
        return self.do("draw", file="puddle", room=room.name)

    def state(self, room):
        return self.do("state", room=room.name).data["state"]

    def ask(self, room, name, /, home=None, **told):
        """Over the port, with the token of a room."""
        token = ((home or room.home) / "token").read_text().strip()
        request = urllib.request.Request(f"http://127.0.0.1:{self.port}/agent/{name}", json.dumps(told).encode(), {"Authorization": f"Bearer {token}"})
        with urllib.request.urlopen(request, timeout=60) as answer:
            return json.loads(answer.read())


class ClosedToEachOther(RoomsCase):
    def test_reports_stay_in_the_room_that_sent_them(self):
        self.enterContext(mock.patch.object(private_paths, "takes_reports", True))
        room = self.room
        game = workshop.Game(mock.Mock())
        game.room, game.number = room, 1
        room.games[1] = game
        self.addCleanup(room.games.pop, 1)
        other = self.server.house._open("other")
        text = json.dumps({"words": "/undo", "room": "other"})

        def engine(godot, file, folder, *, check=False):
            if check:
                return file.read_text() == text
            self.assertEqual(file.read_text(), text)
            self.assertEqual(folder.parent, self.rooms.folder)
            self.assertNotIn(folder.name, self.rooms.rooms)
            self.assertIn(file, self.rooms.replays)
            self.assertEqual(len(self.rooms.line.taken), 1)
            (folder / "results").mkdir()
            (folder / "results/summary.txt").write_text("replayed")
            return True

        def submit(data, receipt):
            room.hear(game, {"report": data, "receipt": 7})
            self.assertEqual(json.loads(game.line.send.call_args.args[0]), {"receipt": receipt})

        with mock.patch.object(workshop.reports, "run", side_effect=engine) as run:
            submit({}, -7)
            submit("é" * (1024 * 1024 + 1), -7)
            run.assert_not_called()
            submit("{", -7)
            with mock.patch.object(room.wishes, "_write", side_effect=OSError):
                submit(text, -7)
            self.assertFalse(list(room.home.rglob("report.json")))
            self.assertFalse(room.said)
            submit(text, 7)
            self.assertIsNone(self.do("listen", room=other.name, wait=0).data["said"])
            heard = self.do("listen", room=room.name, wait=0).data
            self.assertEqual(heard["said"], "a report")
            self.assertNotIn("/undo", str(heard))
            file = Path(heard["report"])
            self.assertEqual(file.read_text(), text)
            self.assertEqual(file.stat().st_mode & 0o777, 0o600)
            self.assertNotIn("/undo", room.wishes._list.read_text())
            self.assertEqual(room._from_chat("replay 1", game), ("/replay is for agents", False))
            self.refused("no such report", "replay", room=other.name, report=heard["wish"])
            with mock.patch.object(isolated, "MOST_ROOMS", 0):
                self.refused("close a room", "replay", room=room.name, report=heard["wish"])
            result = self.do("replay", room=room.name, report=heard["wish"])
            self.assertEqual((Path(result.data["results"]) / "summary.txt").read_text(), "replayed")
            self.assertFalse(self.rooms.rooms)
            self.assertFalse(self.rooms.line.taken)
            run.side_effect = subprocess.TimeoutExpired("replay", 100)
            self.refused("could not be replayed", "replay", room=room.name, report=heard["wish"])
            self.assertFalse(self.rooms.replays)
            self.assertFalse(self.rooms.line.taken)
            self.assertFalse(list(self.rooms.folder.iterdir()))
            self.assertEqual(file.read_text(), text)

    def test_transfer_stays_in_one_room(self):
        one, two = self.opened(2)
        self.assertTrue(self.ask(one, "put", file=PUDDLE, text="mine")["ok"])
        self.assertEqual(self.ask(one, "get", file=PUDDLE)["text"], "mine")
        for name, args in (("get", {}), ("put", {"text": "changed"})):
            self.assertFalse(self.ask(one, name, file=PUDDLE, room=two.name, **args)["ok"])
        self.assertIn("#55aa66", self.ask(two, "get", file=PUDDLE)["text"])

    def test_two_rooms_change_the_same_creature(self):
        player = self.joined()
        one, two = self.opened(2)
        main = git(self.project, "rev-parse", "HEAD")
        self.paint(one, "#aa55aa")
        self.paint(two, "#112233")
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.do("set", file="puddle", property="attack", value="3", room=two.name)
        self.do("go", place="farms", room=one.name)
        self.do("go", place="pool", room=two.name)

        # The files.
        texts = {room: (room.checkout.folder / PUDDLE).read_text() for room in (one, two, self.room)}
        self.assertEqual([color for room in texts for color in ("#55aa66", "#aa55aa", "#112233") if color in texts[room]], ["#aa55aa", "#112233", "#55aa66"])
        self.assertIn("attack = 14", (one.checkout.folder / DATA).read_text())
        self.assertIn("attack = 3", (two.checkout.folder / DATA).read_text())
        self.assertEqual(git(self.project, "status", "--porcelain"), "")
        # The games, and their saves.
        first, second = self.state(one), self.state(two)
        self.assertNotEqual(first["process"], second["process"])
        self.assertEqual(set(first["holds"]), set(second["holds"]))
        for thing in first["holds"]:
            self.assertNotEqual(first["holds"][thing], second["holds"][thing], thing)
        self.assertEqual((first["place"], second["place"]), ("farms", "pool"))
        self.assertEqual([json.loads((room.home / "data/save.json").read_text()) for room in (one, two)], ["farms", "pool"])
        self.assertEqual(player.take(), [], "the player sees nothing of either")
        # The commits.
        for room, other in ((one, two), (two, one)):
            commits = git(room.checkout.folder, "log", "--format=%H", f"{self.room.base}..HEAD").split()
            self.assertEqual(commits, [change["commit"] for change in reversed(room.changes)])
            self.assertFalse(set(commits) & {change["commit"] for change in other.changes})
        self.assertEqual([git(folder, "rev-parse", "HEAD") for folder in (self.checkout, self.project)], [self.room.base, main])
        self.assertEqual(self.room.changes, [])

    def test_a_token_opens_only_its_room(self):
        one, two = self.opened(2, no_game=True)
        self.assertEqual(oct((one.home / "token").stat().st_mode & 0o777), "0o600")
        self.assertEqual(self.ask(one, "games")["checkout"], str(one.checkout.folder))
        self.assertEqual(self.ask(one, "set", file="puddle", property="attack", value="14")["now"], 14)
        self.assertEqual(self.ask(one, "changes", room=one.name)["changes"][0]["number"], 1)
        for name, told in (("changes", {"room": two.name}), ("set", {"file": "puddle", "property": "attack", "value": "1", "room": two.name}),
                           ("see", {"room": "home"}), ("rooms", {}), ("open", {}), ("bring", {"source": two.name}),
                           ("show", {"rooms": two.name}), ("close", {"rooms": two.name}), ("invite", {}), ("later", {})):
            with self.subTest(name=name):
                answer = self.ask(one, name, **told)
                self.assertEqual((answer["ok"], answer["why"]), (False, f"this token opens only the room {one.name}"))
        self.assertEqual((two.changes, self.room.changes, len(self.rooms.rooms)), ([], [], 2))
        # A file of the other room cannot be named either.
        self.assertIn("not in the checkout", self.ask(one, "draw", file=str(two.checkout.folder / PUDDLE))["why"])
        # The token of the workshop opens all of them, and that of a closed room nothing.
        self.assertEqual(self.ask(None, "changes", home=self.work / "home", room=one.name)["changes"][0]["number"], 1)
        kept = self.work / "kept"
        kept.mkdir()
        (kept / "token").write_text((one.home / "token").read_text())
        self.do("close", rooms=one.name)
        with self.assertRaises(urllib.error.HTTPError) as refused:
            self.ask(None, "games", home=kept)
        refused.exception.close()
        self.assertEqual(refused.exception.code, 403)

    def test_the_door_for_agents_works_in_a_room(self):
        one, = self.opened(no_game=True)
        done = subprocess.run([sys.executable, str(DOOR), "set", "puddle", "attack", "14"], capture_output=True, text=True, timeout=60,
                              env=os.environ | {"NOKOMON_LIVE_HOME": str(one.home)})
        self.assertEqual((done.returncode, json.loads(done.stdout)["now"]), (0, 14), done.stderr)
        self.assertEqual((len(one.changes), self.room.changes), (1, []))
        answer = self.door("open", "--count", "2", "--from", one.name, "--for", "hats", "--no-game")
        self.assertEqual([(room["whose"], room["from"], room["changes"], room["not_brought"], room["game"]) for room in answer["rooms"]],
                         [("hats", one.name, 1, [], "none")] * 2)
        self.assertNotIn((one.home / "token").read_text().strip(), json.dumps(answer))
        self.assertEqual(len(self.door("rooms")["rooms"]), 4)

    def test_a_crash_stays_in_its_room(self):
        one, two = self.opened(2)
        player = self.joined()
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.do("go", place="farms", room=one.name)
        before, was = self.state(two), self.state(one)
        self.refused("the game is gone", "go", place="cliff", room=one.name)
        self.until(lambda: one.unseen.state == "crashed")
        self.assertIn("ERROR: the ground is gone", one.trouble[-1]["log"])
        self.assertEqual(self.state(two), before)
        self.assertEqual((len(self.room.games), player.is_open), (1, True))
        # Whoever wants something of it gets a new one, with the change.
        again = self.state(one)
        self.assertNotEqual(again["process"], was["process"])
        self.assertEqual(again["place"], "start", "not where it may crash again")
        self.assertEqual(again["holds"], was["holds"])

    def test_a_slow_game_has_time(self):
        one, = self.opened()
        game, = one.games.values()
        answers = [{"ok": False, "why": "It took too long."}] * 2 + [{"ok": True, "state": {}}]
        with mock.patch.object(game, "ask", side_effect=answers) as ask:
            self.state(one)
        self.assertEqual(ask.call_count, 3)
        with mock.patch.object(game, "ask", side_effect=answers):
            self.refused("too long", "go", place="farms", room=one.name)

    def test_nobody_listens_or_plays_where_it_makes_no_sense(self):
        one, = self.opened(no_game=True)
        self.refused("nobody plays in the room", "listen", room=one.name)
        self.refused("room of a player", "play")
        self.refused("there is no room nowhere. There are: home, try-1", "changes", room="nowhere")
        self.refused("it stays", "close", rooms="home")
        self.rooms.linux_build = None
        self.refused("without --linux-build", "open")
        self.refused("without --linux-build", "see", room=one.name)
        self.assertEqual(len(self.rooms.rooms), 1)


class OpenAndClose(RoomsCase):
    def test_nothing_is_left_behind(self):
        branches = git(self.project, "branch", "--list")
        one, two = self.opened(2)
        folder, branch = one.checkout.folder, one.about["branch"]
        inside = unseen.with_children(one.unseen.process.pid)
        self.assertGreater(len(inside), 2, "the runner, the display and the game")
        port, = {game.line.connection.getpeername()[1] for game in one.games.values()}
        self.paint(one, "#aa55aa")
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.do("undo", room=one.name)
        (folder / "half.txt").write_text("not finished\n")
        closed = self.do("close", rooms=one.name).data

        self.assertEqual([number for number in inside if is_alive(number)], [])
        with socket.socket() as line:
            self.assertNotEqual(line.connect_ex(("127.0.0.1", port)), 0)
        self.assertFalse(one.home.exists())
        self.assertNotIn(str(folder), git(self.project, "worktree", "list"))
        self.assertNotIn(branch, git(self.project, "branch", "--list"))
        self.refused("there is no room", "see", room=one.name)
        self.assertEqual(self.state(two)["place"], "start", "the other one goes on")
        # What nobody took is in the patch: the drawing, and what was not taken over. What was undone is not.
        patch = Path(closed["left"][one.name])
        self.assertEqual(oct(patch.parent.stat().st_mode & 0o777), "0o700")
        text = patch.read_text()
        self.assertTrue("#aa55aa" in text and "not finished" in text)
        self.assertNotIn("attack = 14", text)
        other = self.work / "other"
        git(self.work, "clone", "--quiet", str(self.project), str(other))
        git(other, "apply", str(patch))
        self.assertIn("#aa55aa", (other / PUDDLE).read_text())

        self.assertNotIn("left", self.do("close", rooms=two.name).data, "nothing was changed there")
        self.assertEqual(git(self.project, "branch", "--list"), branches)
        self.assertEqual(self.opened(no_game=True)[0].name, "try-3", "a name is not used twice")
        old = time.time() - 8 * 86400
        os.utime(patch, (old, old))
        self.do("close", rooms="try-3")
        self.assertFalse(patch.exists(), "after a week it goes")

    def test_a_broken_checkout_can_be_closed(self):
        one, = self.opened(no_game=True)
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        (one.checkout.folder / ".git").unlink()
        self.assertIn("attack = 14", Path(self.do("close", rooms=one.name).data["left"][one.name]).read_text())
        self.assertFalse(one.home.exists())
        self.assertNotIn("try-1", git(self.project, "worktree", "list") + git(self.project, "branch", "--list"))

    def test_the_games_go_with_the_workshop_even_if_it_is_killed(self):
        program = (f"import sys, json, threading; sys.path[:0] = {sys.path[:3]!r}\nimport workshop, unseen\n"
                   f"room = workshop.make_room({str(self.work / 'second')!r}, {str(self.project)!r}, pxl={self.pxl!r})\n"
                   f"server = workshop.make_server(room, port=0, link={str(self.work / 'link')!r}, linux_build={str(self.build)!r}, places=1)\n"
                   "threading.Thread(target=server.serve_forever, daemon=True).start()\n"
                   "server.house.do('open', {})\nprint(json.dumps(unseen.with_children(server.rooms.rooms['try-1'].unseen.process.pid)), flush=True)\n"
                   "threading.Event().wait()\n")
        started = subprocess.Popen([sys.executable, "-c", program], stdout=subprocess.PIPE, text=True)
        self.addCleanup(started.stdout.close)
        inside = json.loads(started.stdout.readline())
        self.assertGreater(len(inside), 2)
        started.send_signal(signal.SIGKILL)
        started.wait(10)
        self.until(lambda: not any(map(is_alive, inside)))

    def test_rooms_are_there_after_a_new_start(self):
        one, two = self.opened(2, no_game=True)
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        token = (one.home / "token").read_text()
        (two.home / "room.json").write_text("{")
        with mock.patch("sys.stderr"):
            self.begin_again()
        self.assertEqual(list(self.rooms.rooms), [one.name], "a broken one keeps nobody else away")
        again = self.rooms.rooms[one.name]
        self.assertEqual((again.home / "token").read_text(), token)
        self.assertEqual(self.ask(again, "changes")["changes"][0]["number"], 1)
        self.assertEqual(self.state(again)["place"], "start")

    def test_after_the_folder_of_the_workshop_was_moved(self):
        for reports in (False, True):
            with self.subTest(reports=reports), mock.patch.object(private_paths, "takes_reports", reports):
                before, self.where = self.work / self.where, f"moved-{reports}"
                self.server.house.do("invite", {"apart": True})
                one, two = self.opened(2, no_game=True)
                first = self.do("set", file="puddle", property="attack", value="14", room="home").data["change"]
                self.assertEqual(self.do("keep", file_only=True, room="home").data["keep"]["state"], "done")
                before.rename(self.work / self.where)
                self.begin_again()
                self.assertEqual(list(self.rooms.rooms), [one.name, two.name])
                self.do("close", rooms=one.name)
                # Nobody else has lost anything by it.
                for room in (*self.server.house.rooms.values(), self.rooms.rooms[two.name]):
                    change = self.do("set", file="puddle", property="defense", value="21", room=room.name).data["change"]
                    kept = self.do("keep", file_only=True, room=room.name).data["keep"]
                    self.assertEqual(kept["state"], "done", kept)
                    self.do("undo", change=change, room=room.name)
                self.do("close", rooms=two.name)
                self.do("undo", change=first, room="home")
                self.assertNotIn("prunable", git(self.project, "worktree", "list"))
                self.assertEqual(self.room.checkout.dirty(), [])

    def test_a_moved_folder_changes_nothing_outside_of_it(self):
        def all_of(folder):
            return {str(path.relative_to(folder)): path.read_bytes() for path in sorted(folder.rglob("*")) if path.is_file()}

        # Places where git knows a worktree of somebody, and where by now is something else.
        places = {name: self.work / f"mine/{name}" for name in ("plain", "clone", "other", "gone")}
        for place in places.values():
            git(self.project, "worktree", "add", "--quiet", "--detach", str(place))
            shutil.rmtree(place)
        places["plain"].mkdir()
        (places["plain"] / "notes.txt").write_text("mine")
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(places["clone"]))
        another = self.work / "another"
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(another))
        git(another, "worktree", "add", "--quiet", "--detach", str(places["other"]))
        self.opened(2, no_game=True)
        before, self.where = self.work / self.where, "moved"
        before.rename(self.work / self.where)
        # And the same at the place where the checkout of the workshop was.
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(before / "checkout"))
        # What a person has in the folder of the workshop is not the workshop's either, nor what an agent lets lead to it.
        theirs = self.work / "moved/theirs"
        git(self.project, "worktree", "add", "--quiet", "--detach", str(self.work / "theirs"))
        (self.work / "theirs").rename(theirs)
        room = self.work / "moved/rooms/room-9/checkout"
        room.mkdir(parents=True)
        shutil.copy(theirs / ".git", room / ".git")
        worktrees = self.project / ".git/worktrees"
        outside = {name: all_of(self.work / name) for name in ("mine", "another", "home")}
        known = {file: file.read_text() for file in worktrees.glob("*/gitdir")}
        Checkout(self.project).take_along(self.work / "moved")
        self.assertEqual({name: all_of(self.work / name) for name in outside}, outside)
        self.assertEqual({file.read_text() for file in known if file.read_text() != known[file]},
                         {f"{(self.work / 'moved').resolve() / place}/.git\n" for place in ("checkout", "isolated/try-1/checkout", "isolated/try-2/checkout")})
        shutil.rmtree(room.parent)
        self.begin_again()
        self.assertEqual(list(self.rooms.rooms), ["try-1", "try-2"])
        self.do("close", rooms="try-1 try-2")
        self.assertEqual(self.room.checkout.dirty(), [])
        self.assertEqual({name: all_of(self.work / name) for name in outside}, outside)

    def test_a_copy_of_the_folder_takes_nothing_from_the_first(self):
        place = self.room.checkout.store / "gitdir"
        known = place.read_text()
        shutil.copytree(self.work / self.where, self.work / "copy", symlinks=True)
        self.where = "copy"
        self.begin_again()
        self.assertEqual(place.read_text(), known)

    def test_it_begins_where_another_room_is(self):
        self.change()
        self.do("draw", file="puddle")
        self.do("set", file="puddle", property="attack", value="14")
        self.do("undo")
        self.change("art/pxl/creatures/ember.pxl", "#cc6633", "#ffffff")
        answer = self.do("open").data
        self.assertEqual(answer["not_in_them"], ["art/pxl/creatures/ember.pxl"])
        one = self.rooms.rooms[answer["rooms"][0]["room"]]
        self.assertEqual((one.checkout.folder / PUDDLE).read_text(), (self.checkout / PUDDLE).read_text())
        self.assertEqual(len(self.state(one)["holds"]), 4, "its game has the pictures")
        self.refused("nothing new", "bring", source=one.name)
        self.assertNotIn("left", self.do("close", rooms=one.name).data, "the change is still where it was made")
        # Undone in one of them, it is still there in the other.
        two, = self.opened(no_game=True)
        self.do("undo", room=two.name)
        self.assertEqual([change["state"] for change in self.room.changes], ["open", "undone"])


class ABranchOfOnesOwn(RoomsCase):
    """A person may go to another branch in a room, and it stays a room of ours."""

    reports = False
    WAYS = {"a new branch": ("switch", "--quiet", "-c", "my-idea"), "no branch": ("switch", "--quiet", "--detach"),
            "another name": ("branch", "-m", "my-idea")}

    def setUp(self):
        self.enterContext(mock.patch.object(private_paths, "takes_reports", self.reports))
        super().setUp()

    def branches(self):
        return git(self.project, "branch", "--list", "--format=%(refname:short)").split("\n")

    def go_elsewhere(self, room, way):
        """A change of the workshop, then a person goes to another branch, commits there by hand, and leaves something half done."""
        self.do("set", file="puddle", property="attack", value="14", room=room.name)
        folder = room.checkout.folder
        git(folder, *self.WAYS[way])
        (folder / "mine.txt").write_text("committed by hand\n")
        git(folder, "add", "mine.txt")
        git(folder, "commit", "--quiet", "--message", "mine")
        (folder / "half.txt").write_text("not finished\n")
        return git(folder, "rev-parse", "HEAD")

    def close_both(self, one, two):
        closed = self.do("close", rooms=f"{one.name} {two.name}").data
        self.assertEqual(closed["closed"], [one.name, two.name])
        self.assertEqual((self.rooms.rooms, one.home.exists(), two.home.exists()), ({}, False, False))
        self.assertNotIn("isolated", git(self.project, "worktree", "list"))
        return closed.get("left", {})

    def test_both_rooms_close(self):
        before = self.branches()
        for way in self.WAYS:
            with self.subTest(way=way):
                one, two = self.opened(2, no_game=True)
                mine = self.go_elsewhere(one, way)
                left = self.close_both(one, two)
                self.assertEqual(list(left), [one.name])
                text = Path(left[one.name]).read_text()
                self.assertTrue("attack = 14" in text and "not finished" in text)
                if way == "no branch":
                    self.assertEqual(self.branches(), before)
                else:
                    self.assertEqual(set(self.branches()) ^ set(before), {"my-idea"}, "the branch of the person stays")
                    self.assertEqual(git(self.project, "rev-parse", "my-idea"), mine)
                    git(self.project, "branch", "-D", "my-idea")

    def test_it_is_there_after_a_new_start(self):
        for way in self.WAYS:
            with self.subTest(way=way):
                one, two = self.opened(2, no_game=True)
                mine = self.go_elsewhere(one, way)
                self.begin_again()
                self.assertEqual(list(self.rooms.rooms), [one.name, two.name])
                again = self.rooms.rooms[one.name]
                self.assertEqual((again.checkout.head, (again.checkout.folder / "half.txt").read_text()), (mine, "not finished\n"))
                self.assertEqual(self.ask(again, "changes")["changes"][0]["number"], 1)
                self.assertIn("not finished", Path(self.close_both(again, self.rooms.rooms[two.name])[one.name]).read_text())
                if way != "no branch":
                    self.assertEqual(git(self.project, "rev-parse", "my-idea"), mine)
                    git(self.project, "branch", "-D", "my-idea")

    @unittest.skipUnless(os.name == "posix" and os.getuid(), "a folder in which its owner may not write")
    def test_what_cannot_be_removed_keeps_no_other_room_open(self):
        one, two = self.opened(2, no_game=True)
        stuck = one.checkout.folder / "stuck"
        stuck.mkdir()
        (stuck / "file").write_text("here\n")
        stuck.chmod(0o500)
        self.addCleanup(stuck.chmod, 0o700)
        self.assertEqual(self.do("close", rooms=f"{one.name} {two.name}").data["closed"], [one.name, two.name])
        self.assertFalse(two.home.exists())
        self.assertNotIn("isolated", git(self.project, "worktree", "list"))

    # --- A folder that is no room of ours ---

    def strange(self):
        """A worktree that a person made, with something in it that is nowhere else."""
        folder = self.work / "strange"
        git(self.project, "worktree", "add", "--quiet", "--detach", str(folder))
        (folder / "only-here.txt").write_text("only here\n")
        return folder

    def leads_elsewhere(self):
        """After a new start the first of three rooms leads to the worktree of a person, and then to that of the second."""
        one, two, _ = self.opened(3, no_game=True)
        strange, link = self.strange(), one.checkout.folder / ".git"
        for other in (strange, two.checkout.folder):
            link.write_text((other / ".git").read_text())
            with mock.patch("sys.stderr", new_callable=io.StringIO) as said:
                self.begin_again()
            yield said.getvalue()
            self.assertEqual((strange / "only-here.txt").read_text(), "only here\n")
            self.assertTrue((two.checkout.folder / PUDDLE).is_file())
            self.assertIn(str(strange), git(self.project, "worktree", "list"))

    def test_a_room_that_leads_to_another_worktree(self):
        # As it always was: it opens, and if it is closed only its own folder goes.
        for _ in self.leads_elsewhere():
            self.assertEqual(list(self.rooms.rooms), ["try-1", "try-2", "try-3"])
        self.do("close", rooms="try-1")
        self.assertFalse((self.rooms.folder / "try-1").exists())
        self.assertTrue((self.rooms.folder / "try-2/checkout" / PUDDLE).is_file())


class ABranchOfOnesOwnWithReports(ABranchOfOnesOwn):
    """With the switch on. What a room holds that was not made for it is left alone."""

    reports = True

    def test_a_room_that_leads_to_another_worktree(self):
        for said in self.leads_elsewhere():
            self.assertEqual(list(self.rooms.rooms), ["try-2", "try-3"], "the others can be used all the same")
            self.assertIn("the room try-1 cannot be opened: its folder does not hold the checkout that was made for it", said)
            self.assertTrue((self.rooms.folder / "try-1/checkout/.git").is_file(), "nothing in it is touched")
        self.assertEqual(self.do("close", rooms="try-2 try-3").data["closed"], ["try-2", "try-3"])

    def test_a_room_that_lost_its_link_closes(self):
        one, two = self.opened(2, no_game=True)
        self.go_elsewhere(one, "a new branch")
        (one.checkout.folder / ".git").unlink()
        self.assertEqual(list(self.close_both(one, two)), [one.name])

    def test_another_worktree_in_the_place_of_a_room(self):
        one, two = self.opened(2, no_game=True)
        strange, place = self.strange(), two.checkout.folder
        git(self.project, "worktree", "remove", "--force", str(place))
        git(self.project, "worktree", "move", str(strange), str(place))
        self.refused("try-2: its folder does not hold the checkout", "close", rooms=f"{one.name} {two.name}")
        self.assertEqual((list(self.rooms.rooms), one.home.exists()), ([one.name, two.name], True), "nothing is half done")
        self.assertEqual((place / "only-here.txt").read_text(), "only here\n")
        self.assertIn(str(place), git(self.project, "worktree", "list"))
        self.assertEqual(self.do("close", rooms=one.name).data["closed"], [one.name])


class TheLine(RoomsCase):
    places = 1

    def test_a_game_waits_until_another_has_rested(self):
        with mock.patch.multiple(unseen, REST_SECONDS=0.5, WAIT_SECONDS=0.2):
            one, two = self.opened(2)
            self.assertEqual([one.unseen.state, two.unseen.state], ["runs", "none"], "it is not begun before there is a place")
            self.do("go", place="farms", room=one.name)
            self.refused("1 games run, and more do not fit here. try-2 is number 1 in the line", "see", room=two.name)
            unseen.WAIT_SECONDS = 20
            self.assertEqual(self.state(two)["place"], "start")
            self.assertEqual([one.unseen.state, two.unseen.state], ["none", "runs"])
            self.assertEqual(self.state(one)["place"], "farms", "it comes back where it was")
            # In the order of asking, and a game that is at work is not sent away.
            order, workers = [], []
            with one.unseen.at_work():
                for room in self.opened(2, no_game=True):
                    workers.append(threading.Thread(target=lambda room=room: (self.state(room), order.append(room.name))))
                    workers[-1].start()
                    self.until(lambda: room.name in self.rooms.line.names())
                time.sleep(0.7)
                self.assertEqual((order, self.do("rooms").data["in_line"]), ([], ["try-3", "try-4"]))
            for worker in workers:
                worker.join(30)
            self.assertEqual(order, ["try-3", "try-4"])

    def test_a_forgotten_game_ends(self):
        with mock.patch.object(unseen, "IDLE_SECONDS", 0.2):
            one, = self.opened()
            inside = unseen.with_children(one.unseen.process.pid)
            self.until(lambda: one.unseen.state == "none")
            self.until(lambda: not any(map(is_alive, inside)))
            self.assertEqual(self.rooms.line.taken, [])

    def test_no_game_if_the_memory_is_full(self):
        with mock.patch.multiple(unseen, free_megabytes=lambda: 100, WAIT_SECONDS=0.1):
            self.rooms.line.places = 3
            one, two = self.opened(2)
            self.assertEqual([one.unseen.state, two.unseen.state], ["runs", "none"], "one always may")


class Together(RoomsCase):
    def three_changes(self):
        one, = self.opened(no_game=True)
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.paint(one, "#aa55aa")
        self.do("set", file="puddle", property="defense", value="2", room=one.name)
        return one

    def test_one_change_of_three(self):
        player, one = self.joined(), self.three_changes()
        answer = self.do("bring", source=one.name, changes=[2])
        self.assertEqual((answer.data["brought"], answer.data["changes"]), ([2], [1]))
        self.assertIn("#aa55aa", (self.checkout / PUDDLE).read_text())
        self.assertEqual((self.checkout / DATA).read_text(), (self.project / DATA).read_text())
        told = player.take()
        self.assertEqual([message["do"] for message in told], ["picture"] * 4)
        for path, data in self.pictures(told).items():
            self.assertEqual(data, (one.checkout.folder / path).read_bytes())
        self.assertEqual(git(self.checkout, "log", "-1", "--format=%s"), "art: change puddle")
        self.assertEqual(self.do("rooms").data["rooms"][1]["not_brought"], [1, 3])
        self.refused("change 2 of try-1 is here already", "bring", source=one.name, changes=[2])
        self.assertEqual(self.do("bring", source=one.name).data["brought"], [1, 3], "without numbers all the others")
        self.assertEqual([(message["property"], message["value"]) for message in player.take()], [("attack", 14), ("defense", 2)])
        self.assertNotIn("left", self.do("close", rooms=one.name).data)
        # It is a change like any other here, and can be undone.
        self.do("undo", change=2)
        self.assertEqual([(message["property"], message["value"]) for message in player.take()], [("attack", 10)])
        self.do("undo", change=1)
        self.assertIn("#55aa66", (self.checkout / PUDDLE).read_text())

    def test_a_conflict_is_named_and_nothing_is_half_done(self):
        player, one = self.joined(), self.three_changes()
        self.do("set", file="puddle", property="defense", value="9")
        self.change(new="#010203")
        self.do("draw", file="puddle")
        player.take()
        before = {path: path.read_bytes() for path in self.checkout.rglob("*") if path.is_file() and path.name != ".git"}
        head, changes = git(self.checkout, "rev-parse", "HEAD"), json.dumps(self.room.changes)
        with self.assertRaises(workshop.Refusal) as refused:
            self.do("bring", source=one.name)
        why = str(refused.exception)
        self.assertRegex(why, rf"change 2 \(.*\) does not fit: another change touches the same place in {PUDDLE}")
        self.assertRegex(why, "change 3 .* another change has set defense")
        self.assertIn("nothing is brought. Without it these fit: 1", why)
        self.assertEqual({path: path.read_bytes() for path in self.checkout.rglob("*") if path.is_file() and path.name != ".git"}, before)
        self.assertEqual((git(self.checkout, "rev-parse", "HEAD"), git(self.checkout, "status", "--porcelain")), (head, ""))
        self.assertEqual((json.dumps(self.room.changes), player.take()), (changes, []))
        self.assertEqual(self.rooms.untaken(one), one.changes)
        self.assertEqual(self.do("bring", source=one.name, changes=[1]).data["brought"], [1])
        # What lies changed and not taken over is not written over.
        self.change("art/pxl/creatures/ember.pxl", "#cc6633", "#ffffff")
        two, = self.opened(no_game=True)
        self.edit(two, "art/pxl/creatures/ember.pxl", "#cc6633", "#000000")
        self.do("draw", file="ember", room=two.name)
        self.refused("ember.pxl is changed here and not taken over", "bring", source=two.name)
        self.assertIn("#ffffff", (self.checkout / "art/pxl/creatures/ember.pxl").read_text())

    def test_two_rooms_make_one_drawing_together(self):
        one, two = self.opened(2, no_game=True)
        self.paint(one, "#aa55aa")
        self.edit(two, PUDDLE, "[0,2,4,2]", "[0,1,4,2]")
        self.do("draw", file="puddle", room=two.name)
        self.do("bring", source=one.name)
        self.do("bring", source=two.name)
        text = (self.checkout / PUDDLE).read_text()
        self.assertTrue("#aa55aa" in text and "[0,1,4,2]" in text)
        both = (self.checkout / "assets/gen/puddle_asleep.png").read_bytes()
        self.assertNotIn(both, [(room.checkout.folder / "assets/gen/puddle_asleep.png").read_bytes() for room in (one, two)])
        # From one room into another, too.
        self.do("bring", source=one.name, room=two.name)
        self.assertEqual((two.checkout.folder / "assets/gen/puddle_asleep.png").read_bytes(), both)

    def test_code_comes_only_if_the_game_takes_it(self):
        one, = self.opened()
        with mock.patch.object(workshop, "CODE_FIRST_SECONDS", 0.3):
            self.edit(one, "src/world/rain.gd", "40", "80")
            self.do("code", file="rain", room=one.name)
            self.do("set", file="puddle", property="attack", value="14", room=one.name)
            self.refused("no game is connected", "bring", source=one.name)
            player = self.joined()
            player.refuses["code"] = "line 4: something is missing"
            self.refused("line 4", "bring", source=one.name)
            self.assertEqual((git(self.checkout, "rev-parse", "HEAD"), git(self.checkout, "status", "--porcelain")), (self.room.base, ""))
            self.assertEqual(self.room.changes, [])
            player.refuses.clear()
            self.do("bring", source=one.name)
            self.assertIn("80", (self.checkout / "src/world/rain.gd").read_text())
            self.assertEqual(len(self.do("undo").data["undone"]), 2, "a version is taken back as one")
            self.assertEqual(self.room._open(), [])
            self.do("bring", source=one.name)

    def test_versions_beside_each_other_and_in_the_game(self):
        rooms = self.opened(3, no_game=True)
        for room, color in zip(rooms, ("#aa55aa", "#112233", "#ddeeff")):
            self.paint(room, color)
        self.do("set", file="puddle", property="attack", value="14", room=rooms[1].name)
        answer = self.do("show", rooms="try-1 try-2 try-3")
        self.assertEqual(answer.data["columns"], ["0: home", "1: try-1", "2: try-2", "3: try-3"])
        self.assertEqual(answer.data["values"], [{"file": DATA, "property": "attack", "values": [10, 10, 14, 10]}])
        self.assertIn("no game", answer.data["with_player"])
        width, height, rows = pixels.read(answer.pictures[0])
        self.assertLessEqual(max(width, height), pixels.LARGEST + 2 * pixels.GAP)
        colors = [bytes(rows[height // 2][4 * (width * (2 * column + 1) // 8 - 30):][:3]) for column in range(4)]
        self.assertEqual(len(set(colors)), 4, "four colors in four columns")

        player = self.joined()
        self.do("show", rooms="try-1 try-2 try-3")
        leaf, = player.take()
        self.assertEqual((leaf["do"], [version["name"] for version in leaf["versions"]]), ("leaf", ["home", "try-1", "try-2", "try-3"]))
        self.assertEqual({tuple((change["path"], change.get("property")) for change in version["changes"]) for version in leaf["versions"]},
                         {tuple((change["path"], change.get("property")) for change in leaf["versions"][0]["changes"])}, "each says all")
        shown = {version["name"]: self.pictures(version["changes"]) for version in leaf["versions"]}
        for room in rooms:
            for path, data in shown[room.name].items():
                self.assertEqual(data, (room.checkout.folder / path).read_bytes())
        # The player takes the second, which the game says as a line of the chat.
        player.say("/bring try-2")
        self.until(lambda: len(self.room.changes) == 2)
        self.assertIn("#112233", (self.checkout / PUDDLE).read_text())
        self.assertEqual(self.do("listen", wait=20).data["said"], "/bring try-2", "the agent hears which one it was")
        self.until(lambda: any("The version of try-2 is here now" in message.get("words", "") for message in player.told))
        self.refused("nothing differs|nothing new|name the rooms", "show", rooms="home")

    def test_a_player_alone_takes_a_version(self):
        self.do("invite", apart=True)
        first, second = self.joined(), self.game(self.server.house.codes()[2])
        self.until(lambda: self.server.house.games_of(2))
        one, = self.opened(no_game=True)
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.refused("several rooms: home, room-2", "bring", source=one.name)
        self.refused("several rooms: home, room-2", "show", rooms=one.name)
        self.assertEqual([room["room"] for room in self.do("rooms").data["rooms"]], ["home", "room-2", one.name])
        self.do("show", rooms=one.name, room="room-2")
        second.wait(lambda told: told and told[-1]["do"] == "leaf")
        second.say(f"/bring {one.name}")
        self.until(lambda: self.server.house.rooms["room-2"].changes)
        second.wait(lambda told: any("is here now" in message.get("words", "") for message in told))
        self.assertEqual((self.room.changes, [message["do"] for message in first.told if message["do"] != "say"]), ([], []))
        heard = self.do("listen", wait=20).data
        self.assertEqual((heard["said"], heard["player"], heard["room"]), (f"/bring {one.name}", 2, "room-2"))
        self.assertEqual([wish["status"] for wish in self.server.house.wishes.all], ["done"], "to know it is enough")
        # And from there others can go on.
        two, = self.opened(**{"from": "room-2"}, no_game=True)
        self.assertEqual([change["value"] for change in two.changes], [14])
        self.assertNotIn("left", self.do("close", rooms=f"{one.name} {two.name}").data)

    def test_the_last_one_who_has_it_leaves_it(self):
        one, = self.opened(no_game=True)
        self.do("set", file="puddle", property="attack", value="14", room=one.name)
        self.do("bring", source=one.name)
        self.do("drop")
        two, = self.opened(**{"from": one.name}, no_game=True)
        self.assertNotIn("left", self.do("close", rooms=one.name).data, "the other room has it")
        self.assertIn("attack = 14", Path(self.do("close", rooms=two.name).data["left"][two.name]).read_text())

    def test_on_the_screens_of_all_games(self):
        rooms = self.opened(2)
        self.paint(rooms[0], "#aa55aa")
        self.joined()
        answer = self.do("show", rooms="try-1 try-2", of="Puddle")
        self.assertEqual(len(answer.pictures), 2)
        self.assertGreater(pixels.size_of(answer.pictures[0])[0], 300)

    def test_keep_from_a_room(self):
        one, two = self.opened(2, no_game=True)
        self.paint(one, "#aa55aa")
        self.do("set", file="puddle", property="attack", value="14", room=two.name)
        for room in (one, two):
            self.assertEqual(self.do("keep", wait=40, room=room.name).data["keep"]["state"], "done", room.keeping)
        self.assertEqual({str(request["checkout"].folder) for request in self.requests}, {str((self.work / "home/keep").resolve())})
        self.assertNotIn("left", self.do("close", rooms="try-1 try-2").data, "a pull request has it")


class Plays(RoomsCase):
    def setUp(self):
        super().setUp()
        (self.project / "tests/play").mkdir()
        (self.project / "tests/play/player.gd").write_text("extends Node\n")
        git(self.project, "add", "tests/play")
        git(self.project, "commit", "--quiet", "--message", "a player")
        self.room.base = git(self.project, "rev-parse", "HEAD")

    def test_the_game_plays_by_itself(self):
        one, = self.opened()
        self.do("go", place="farms", room=one.name)
        answer = self.do("play", room=one.name)
        self.assertEqual([(step["step"], step["result"]) for step in answer.data["steps"]], [("menu", "done"), ("familiar", "done")])
        self.assertEqual((answer.data["ended"], len(answer.pictures), "errors" in answer.data), ("done", 2, False))
        self.assertEqual(one.unseen.state, "none")
        self.assertEqual([path.name for path in one.home.iterdir() if path.name.startswith("play")], [])
        self.assertEqual(self.state(one)["place"], "farms", "the game of the room is as it was")
        answer = self.do("play", steps="water", room=one.name)
        self.assertEqual((answer.data["errors"], answer.data["pictured"][0]), (["ERROR: the water is ice"], "swim"))
        self.assertIn("failed: swim", answer.short)
        self.refused("there is no step fly. There are: menu, familiar, mossling", "play", steps="fly", room=one.name)
        self.assertEqual((one.unseen.state, self.rooms.line.taken), ("none", []))


if __name__ == "__main__":
    unittest.main()
