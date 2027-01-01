"""Offline report tests. No workshop listener, checkout, or real engine."""
import io
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tempfile
import threading
import time
from types import SimpleNamespace
import unittest
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tools/live"), str(ROOT / "tests/live")]
from stand_ins import git  # noqa: E402
import isolated  # noqa: E402
import private_paths  # noqa: E402
import reports  # noqa: E402
import wishes  # noqa: E402
import workshop  # noqa: E402

AS_IT_COMES = private_paths.takes_reports


class ReportsCase(unittest.TestCase):
    """With the switch on, and with a small project in the place of this one: nothing here may touch its import."""

    def setUp(self):
        self.enterContext(mock.patch.object(private_paths, "takes_reports", True))
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve()
        self.home = self.root / "private"
        self.home.mkdir(mode=0o700)
        self.room = SimpleNamespace(home=self.home, wishes=wishes.Wishes(self.home), name="home", godot=None)
        self.game = SimpleNamespace(player=1, number=1)
        self.save = self.root / "save"
        self.save.write_text("original")
        self.engine = self.root / "fake engine"
        self.file = self.home / "report.json"
        self.file.write_text("{}")
        self.project = self.root / "project"
        self.project.mkdir()
        git(self.project, "init", "--quiet")
        (self.project / ".gitignore").write_text(".godot/\n")
        self.news()
        self.enterContext(mock.patch.object(reports, "ROOT", self.project))
        self.enterContext(mock.patch.object(reports, "importing", threading.Lock()))

    def news(self):
        """One more commit of the project."""
        with open(self.project / "picture", "a") as file:
            file.write("more\n")
        git(self.project, "add", "--all")
        git(self.project, "-c", "user.name=Somebody", "-c", "user.email=somebody@localhost", "commit", "--quiet", "--message", "news")
        return git(self.project, "rev-parse", "HEAD")

    def imported(self):
        """As if an import of this commit had finished."""
        (self.project / ".godot/imported").mkdir(parents=True, exist_ok=True)
        reports._note().write_text(git(self.project, "rev-parse", "HEAD"))

    def fake(self, body):
        self.engine.write_text(f"#!{sys.executable}\nimport os, sys, subprocess, time\nfrom pathlib import Path\n" + body)
        self.engine.chmod(0o700)


class Reports(ReportsCase):
    @unittest.skipUnless(os.name == "posix", "executable fixture")
    def test_workshop_requires_git_before_opening_reports(self):
        _, report = self.replay_fixture()
        index = self.home / "said.json"
        before = report.read_bytes(), index.read_bytes()
        args = ["workshop.py", "--reports", "--home", str(self.home), "--pxl", sys.executable]
        with (mock.patch.object(sys, "argv", args), mock.patch.dict(os.environ, PATH=""),
              mock.patch.object(sys, "stderr", new_callable=io.StringIO) as errors,
              mock.patch.object(workshop, "load_part", return_value=None),
              mock.patch.object(workshop, "make_server") as server,
              mock.patch.object(workshop.threading, "Thread"),
              mock.patch.object(workshop.Checkout, "beside", return_value=workshop.Checkout(self.root)) as beside,
              mock.patch.object(workshop.Checkout, "copy_of")):
            with self.assertRaises(SystemExit) as refused:
                workshop.main()
            self.assertEqual(refused.exception.code, 2)
            self.assertIn("git", errors.getvalue().lower())
            beside.assert_not_called()
            server.assert_not_called()
            self.assertEqual((report.read_bytes(), index.read_bytes()), before)

            git = self.root / "git"
            git.write_text("#!/bin/sh\n[ \"$3\" = rev-parse ] || exit 1\necho stub-base\n")
            git.chmod(0o700)
            os.environ["PATH"] = str(self.root)
            with mock.patch.object(sys, "stdout", new_callable=io.StringIO):
                workshop.main()
            room = server.call_args.args[0]
            self.assertEqual(room.base, "stub-base")
            server.return_value.server_close.assert_called_once_with()
            self.assertEqual(room.wishes.report_of(room.wishes.find(1)), report)
            self.assertEqual((report.read_bytes(), index.read_bytes()), before)

    def test_inherited_port_link_refused_before_startup(self):
        _, report = self.replay_fixture()
        index = self.home / "said.json"
        before = report.read_bytes(), index.read_bytes()
        port = self.home / "port"
        port.symlink_to(self.save)
        with (mock.patch.object(workshop, "Server") as server,
              mock.patch.object(workshop, "make_room") as make_room,
              mock.patch.object(sys, "argv", ["workshop.py", "--reports", "--home", str(self.home)]),
              mock.patch.object(sys, "stderr", new_callable=io.StringIO) as errors):
            with self.assertRaises(SystemExit):
                workshop.main()
            self.assertIn("linked workshop path", errors.getvalue())
            make_room.assert_not_called()
            with self.assertRaises(OSError):
                workshop.make_server(self.room)
            server.assert_not_called()
        self.assertEqual(port.readlink(), self.save)
        self.assertEqual(self.save.read_text(), "original")
        self.assertEqual((report.read_bytes(), index.read_bytes()), before)

    def test_private_port_creation_and_failed_restart(self):
        port = self.home / "port"
        with mock.patch.object(workshop, "Server") as factory:
            first, second = mock.Mock(server_port=4567), mock.Mock(server_port=4568)
            factory.side_effect = [first, second]
            self.assertIs(workshop.make_server(self.room), first)
            self.assertEqual(port.read_bytes(), b"4567\n")
            if os.name == "posix":
                self.assertEqual(port.stat().st_mode & 0o077, 0)
            first.server_close.assert_not_called()
            first.server_close()
            before = set(self.home.iterdir())
            with mock.patch.object(os, "replace", side_effect=OSError), self.assertRaises(OSError):
                workshop.make_server(self.room)
            second.server_close.assert_called_once_with()
            self.assertEqual(port.read_bytes(), b"4567\n")
            self.assertEqual(set(self.home.iterdir()), before)

    @unittest.skipUnless(sys.platform == "linux", "executable fixture")
    def test_native_engine(self):
        self.fake("""
for key in ('APPDATA', 'LOCALAPPDATA', 'HOME', 'USERPROFILE', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'):
    path = Path(os.environ[key])
    (path / 'save').write_text('private')
    assert path.is_relative_to(Path.cwd())
assert '--import' not in sys.argv
file, out = sys.argv[sys.argv.index('--')+1:][:2]
assert Path(file).read_text() == '{}'
assert Path(sys.argv[sys.argv.index('--script')+1]).name == 'replay.gd'
if '--check-only' in sys.argv:
    print('Report accepted.')
else:
    (Path(out) / 'summary.txt').write_text('ok')
""")
        self.imported()
        with mock.patch.dict(os.environ, APPDATA=str(self.root), LOCALAPPDATA=str(self.root)):
            accepted = reports.run(self.engine, self.file, self.home, check=True)
            self.assertEqual(self.save.read_text(), "original")
            self.assertTrue(accepted)
            self.assertTrue(reports.run(self.engine, self.file, self.home))

    @unittest.skipUnless(sys.platform == "linux", "executable fixture")
    def test_import_timeout(self):
        home = self.home / "import"
        self.fake("""
assert '--import' in sys.argv
child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(20)'], start_new_session=True)
Path('pids').write_text(f'{os.getpid()} {child.pid}')
time.sleep(20)
""")
        with (mock.patch.object(reports, "IMPORT_SECONDS", 2), mock.patch.object(reports.shutil, "rmtree") as kept,
              mock.patch.object(sys, "stderr", new_callable=io.StringIO) as said):
            self.assertFalse(reports.prepare(self.engine, self.home))
        kept.assert_called_once_with(home, ignore_errors=True)
        self.assertIn("did not finish", said.getvalue())
        for pid in (home / "pids").read_text().split():
            self.assertFalse(Path("/proc", pid).exists())
        self.assertFalse(reports.importing.locked())

    @unittest.skipUnless(sys.platform == "linux", "executable fixture")
    def test_reap_before_releasing_game_place(self):
        rooms, file = self.replay_fixture()
        self.imported()
        self.room.godot = self.engine
        self.fake("""
child = subprocess.Popen([sys.executable, '-c', 'import time; time.sleep(3)'])
Path(os.environ['PID_FILE']).write_text(f'{os.getpid()} {child.pid}')
time.sleep(3)
""")
        record = self.root / "pids"

        def released(slot):
            self.assertIn(file, rooms.replays)
            for pid in record.read_text().split():
                self.assertFalse(Path("/proc", pid).exists())

        rooms.line.leave.side_effect = released
        with mock.patch.dict(os.environ, PID_FILE=str(record)), mock.patch.object(reports, "REPLAY_SECONDS", 0.6):
            with self.assertRaisesRegex(workshop.Refusal, "could not be replayed"):
                rooms.do_replay({"report": 1}, None)
        rooms.line.leave.assert_called_once()
        self.assertFalse(rooms.replays)
        self.assertEqual(file.read_text(), "{}")

    def test_receipt_after_storage_only(self):
        game = workshop.Game(mock.Mock())
        game.number = 1
        self.room.house, self.room.games = True, {1: game}
        with mock.patch.object(reports, "run", return_value=True):
            with mock.patch.object(self.room.wishes, "_write", side_effect=OSError):
                workshop.Room.hear(self.room, game, {"report": "{}", "receipt": 7})
            self.assertEqual(json.loads(game.line.send.call_args.args[0]), {"receipt": -7})
            workshop.Room.hear(self.room, game, {"report": "{}", "receipt": 8})
            self.assertEqual(json.loads(game.line.send.call_args.args[0]), {"receipt": 8})
            stored = wishes.Wishes(self.home)
            self.assertEqual(stored.report_of(stored.find(2)).read_text(), "{}")

    def test_private_paths(self):
        (self.home / "said.json.new").symlink_to(self.save)
        self.room.wishes.add("home", 1, 1, "hello", {})
        self.assertEqual(self.save.read_text(), "original")
        (self.home / "reports").symlink_to(self.root, target_is_directory=True)
        with mock.patch.object(reports, "run", return_value=True), self.assertRaises(OSError):
            reports.receive(self.room, self.game, "{}")
        self.assertFalse((self.root / "home").exists())

    def test_linked_index_and_room(self):
        (self.home / "said.json").symlink_to(self.save)
        with self.assertRaises(OSError):
            wishes.Wishes(self.home)
        with self.assertRaises(OSError):
            self.room.wishes.add("home", 1, 1, "hello", {})
        self.assertEqual(self.save.read_text(), "original")
        (self.home / "said.json").unlink()
        rooms, file = self.replay_fixture()
        rooms.folder.symlink_to(self.root, target_is_directory=True)
        with mock.patch.object(reports, "run") as engine, self.assertRaises(workshop.Refusal):
            rooms.do_replay({"report": 1}, None)
        engine.assert_not_called()
        self.assertEqual(file.read_text(), "{}")

    def test_invalid_wishes(self):
        entry = self.room.wishes.add("home", 1, 1, "a report", {})
        for change in (dict(room=".."), dict(room="/elsewhere"), dict(number=True), dict(number="../save"),
                       dict(report="yes"), dict(status="lost")):
            with self.subTest(change=change), self.assertRaises((ValueError, OSError)):
                self.room.wishes._list.write_text(json.dumps([entry | change]))
                wishes.Wishes(self.home)

    def test_invalid_hearing_on_reload(self):
        _, file = self.replay_fixture()
        queue = self.room.wishes
        entry = queue.find(1)
        heard = dict(status=wishes.HEARD, times=1, heard=10)
        changes = [dict(times="bad"), dict(times=2, heard=10), dict(heard=True),
                   dict(status=wishes.HEARD), dict(status=wishes.HEARD, times=1),
                   dict(status=wishes.HEARD, heard=10)]
        changes.extend(heard | dict(times=value) for value in (True, -1, 0, 1.5, 3, 2**64, "bad", None))
        changes.extend(heard | dict(heard=value) for value in
                       (False, -1, "bad", None, float("nan"), float("inf"), -float("inf"), 10**400, 1e300))
        for change in changes:
            with self.subTest(change=change):
                queue._list.write_text(json.dumps([entry | change]))
                with self.assertRaises(OSError):
                    wishes.Wishes(self.home)
                self.assertEqual(file.read_bytes(), b"{}")

    def test_invalid_hearing_before_listen(self):
        self.replay_fixture()
        queue = self.room.wishes
        entry = queue.find(1)
        for change in (dict(times="bad"), dict(status=wishes.HEARD, times=1, heard="bad")):
            entry.update(change)
            before = entry.copy(), queue._list.read_bytes()
            with self.subTest(change=change), self.assertRaises(OSError):
                queue.take(lambda: ["home"], 0)
            self.assertEqual((entry, queue._list.read_bytes()), before)

    def completed_reports(self):
        queue = self.room.wishes
        attachments = {}
        with mock.patch.object(reports, "run", return_value=True):
            for number in (1, 2, 3):
                self.assertTrue(reports.receive(self.room, self.game, str(number)))
                entry = queue.find(number)
                queue.end(entry, wishes.DONE)
                file = queue.report_of(entry)
                result = file.parent / "results" / "summary.txt"
                result.parent.mkdir()
                result.write_text(f"result {number}")
                attachments[number] = (file, result)
        return attachments

    def test_invalid_done_stops_all_expiry(self):
        queue = self.room.wishes
        attachments = self.completed_reports()
        queue.find(2)["times"] = "bad"
        queue._list.write_text(json.dumps(queue.all))
        paths = [queue._list] + [path for pair in attachments.values() for path in pair]
        before = {path: path.read_bytes() for path in paths}
        with mock.patch.object(wishes, "MOST_DONE", 1):
            with self.subTest("add"), self.assertRaises(OSError):
                queue.add("home", 1, 1, "other", {})
            with self.subTest("expiry"), self.assertRaises(OSError):
                queue._write()
            for path, data in before.items():
                with self.subTest(path=path):
                    self.assertTrue(path.exists())
                    self.assertEqual(path.read_bytes(), data)
            with self.subTest("reload"), self.assertRaises(OSError):
                wishes.Wishes(self.home)
            del queue.find(2)["times"]
            queue.active.add(1)
            queue.add("home", 1, 1, "other", {})
            self.assertEqual([one["number"] for one in queue.all], [1, 3, 4])
            for path in paths[1:]:
                if path in attachments[2]:
                    self.assertFalse(path.exists())
                else:
                    self.assertEqual(path.read_bytes(), before[path])

    def test_return_retry_and_completion(self):
        self.replay_fixture()
        queue = wishes.Wishes(self.home)
        entry = queue.take(lambda: ["home"], 0)
        queue.give_back(entry)
        queue = wishes.Wishes(self.home)
        self.assertEqual(queue.find(1)["times"], 0)
        with mock.patch.object(wishes.time, "time", return_value=10):
            queue.take(lambda: ["home"], 0)
        queue = wishes.Wishes(self.home)
        retry = queue.take(lambda: ["home"], 0)
        self.assertEqual(retry["times"], 2)
        queue.give_back(retry)
        queue = wishes.Wishes(self.home)
        self.assertEqual(queue.take(lambda: ["home"], 0)["times"], 2)
        queue.acted("home")
        self.assertEqual(wishes.Wishes(self.home).find(1)["status"], wishes.DONE)

    def store_of(self, checkout):
        return self.root / "store" / checkout.parent.name

    def isolated_folder(self, name):
        folder = self.home / isolated.FOLDER / name
        (folder / "checkout").mkdir(parents=True)
        store = self.store_of(folder / "checkout")
        store.mkdir(parents=True)
        (store / "gitdir").write_text(f"{folder}/checkout/.git\n")
        (folder / "checkout/.git").write_text(f"gitdir: {store}\n")
        about = dict(branch=f"live/{name}-20260101-120000-abcd", base="base", begins="start")
        (folder / "room.json").write_text(json.dumps(about))
        return folder, about

    def restored_rooms(self):
        self.room.checkout = mock.Mock()
        house = SimpleNamespace(home=self.room, answer=mock.Mock(), refusal=ValueError)

        def make_room(folder, checkout, base, home):
            return SimpleNamespace(home=folder, name=folder.name)

        beside = self.enterContext(mock.patch.object(isolated.Checkout, "beside"))
        beside.side_effect = lambda home, path, branch, begins, without: SimpleNamespace(folder=path, store=self.store_of(path))
        self.enterContext(mock.patch.object(isolated.unseen, "Line"))
        self.enterContext(mock.patch.object(isolated.unseen, "Unseen"))
        server = self.enterContext(mock.patch.object(workshop, "Server")).return_value
        server.server_port = 4567
        server.rooms = isolated.Rooms(house, make_room)
        return server

    def test_linked_port_restore_and_invalid_hearing_stop_report_loss(self):
        queue = self.room.wishes
        attachments = self.completed_reports()
        unsafe, _ = self.isolated_folder("try-1")
        safe, _ = self.isolated_folder("try-2")
        # A port write through the link would overwrite the surviving result.
        link = unsafe / "port"
        link.symlink_to(attachments[3][1])
        queue.find(2).update(times="bad", heard=10)
        queue._list.write_text(json.dumps(queue.all))
        paths = [queue._list, unsafe / "room.json"]
        paths.extend(path for pair in attachments.values() for path in pair)
        before = {path: path.read_bytes() for path in paths}

        with mock.patch.object(sys, "stderr", new_callable=io.StringIO):
            server = self.restored_rooms()
        server.rooms.is_at(server.server_port)
        self.assertEqual(list(server.rooms.rooms), ["try-2"])
        self.assertEqual((safe / "port").read_bytes(), b"4567\n")
        self.assertEqual(link.readlink(), attachments[3][1])

        with mock.patch.object(wishes, "MOST_DONE", 1):
            # The first report is eligible before the second fails validation.
            with self.assertRaisesRegex(OSError, "invalid hearing count"):
                queue._write()
            with self.assertRaisesRegex(OSError, "invalid hearing count"):
                wishes.Wishes(self.home)
            for path, data in before.items():
                self.assertEqual(path.read_bytes(), data, path)

            queue.find(2)["times"] = 1
            queue._write()
        restored = wishes.Wishes(self.home)
        self.assertEqual([one["number"] for one in restored.all], [3])
        for number in (1, 2):
            for path in attachments[number]:
                self.assertFalse(path.exists(), path)
        for path in attachments[3]:
            self.assertEqual(path.read_bytes(), before[path], path)

    def test_isolated_port_restore(self):
        unsafe, _ = self.isolated_folder("try-1")
        safe, _ = self.isolated_folder("try-2")
        (unsafe / "port").symlink_to(self.save)
        before = (unsafe / "room.json").read_bytes()
        with mock.patch.object(sys, "stderr", new_callable=io.StringIO):
            server = self.restored_rooms()
        server.rooms.is_at(server.server_port)
        self.assertEqual(self.save.read_text(), "original")
        self.assertTrue((unsafe / "port").is_symlink())
        self.assertEqual((unsafe / "room.json").read_bytes(), before)
        self.assertEqual(list(server.rooms.rooms), ["try-2"])
        port = safe / "port"
        self.assertEqual(port.read_bytes(), b"4567\n")
        if os.name == "posix":
            self.assertEqual(port.stat().st_mode & 0o077, 0)
        files = set(safe.iterdir())
        with mock.patch.object(os, "replace", side_effect=OSError), self.assertRaises(OSError):
            server.rooms.is_at(4568)
        self.assertEqual(port.read_bytes(), b"4567\n")
        self.assertEqual(set(safe.iterdir()), files)
        port.unlink()
        port.symlink_to(self.save)
        with self.assertRaises(OSError):
            server.rooms.is_at(4568)
        self.assertEqual(self.save.read_text(), "original")

    def test_isolated_port_registration(self):
        server = self.restored_rooms()
        rooms = server.rooms
        rooms.is_at(server.server_port)
        folder, about = self.isolated_folder("try-1")
        port = folder / "port"
        port.symlink_to(self.save)
        before = (folder / "room.json").read_bytes()
        with self.assertRaises(OSError):
            rooms._take_up(folder, about)
        self.assertEqual(self.save.read_text(), "original")
        self.assertTrue(port.is_symlink())
        self.assertEqual((folder / "room.json").read_bytes(), before)
        self.assertFalse(rooms.rooms)
        port.unlink()
        port.hardlink_to(self.save)
        with self.assertRaises(OSError):
            rooms._take_up(folder, about)
        self.assertEqual(self.save.read_text(), "original")
        self.assertTrue(port.samefile(self.save))
        self.assertFalse(rooms.rooms)
        port.unlink()
        room = rooms._take_up(folder, about)
        self.assertIs(rooms.rooms["try-1"], room)
        self.assertEqual(port.read_bytes(), b"4567\n")
        if os.name == "posix":
            self.assertEqual(port.stat().st_mode & 0o077, 0)

    def test_no_startup_removal(self):
        folder = self.home / "isolated/try-1"
        folder.mkdir(parents=True)
        (folder / "room.json").write_text(json.dumps(dict(temporary=True, branch="other")))
        self.room.checkout = mock.Mock()
        house = SimpleNamespace(home=self.room, answer=mock.Mock(), refusal=ValueError)
        with mock.patch.object(isolated.unseen, "Line"):
            isolated.Rooms(house, mock.Mock())
        self.room.checkout.git.assert_not_called()
        self.assertTrue(folder.exists())

    def test_overlapping_roots(self):
        for build in (self.home, self.root, self.home / "reports"):
            with self.subTest(build=build), mock.patch.object(workshop, "private_text", side_effect=AssertionError):
                with self.assertRaises((ValueError, OSError)):
                    workshop.make_server(self.room, build)

    def test_limits_and_receipt(self):
        with mock.patch.object(reports, "run", return_value=True) as engine:
            for text in ("", "a" * (reports.MOST_BYTES + 1), "é" * reports.MOST_BYTES):
                self.assertFalse(reports.receive(self.room, self.game, text))
            engine.assert_not_called()
            with mock.patch.object(self.room.wishes, "_write", side_effect=OSError), self.assertRaises(OSError):
                reports.receive(self.room, self.game, "{}")
            self.assertFalse(list(self.home.glob("reports/**/report.json")))
            self.assertTrue(reports.receive(self.room, self.game, "{}"))
            said = self.room.wishes.find(2)
            self.assertEqual(said["words"], "a report")
            self.assertEqual(self.room.wishes.report_of(said).read_text(), "{}")
            with mock.patch.object(wishes, "MOST_DONE", 1), self.assertRaises(OSError):
                reports.receive(self.room, self.game, "{}")

    def replay_fixture(self):
        house = SimpleNamespace(home=self.room, answer=workshop.Answer, refusal=workshop.Refusal,
                                _room=lambda name: self.room)
        with mock.patch.object(isolated.unseen, "Line"):
            rooms = isolated.Rooms(house, mock.Mock())
        with mock.patch.object(reports, "run", return_value=True):
            self.assertTrue(reports.receive(self.room, self.game, "{}"))
        return rooms, self.room.wishes.report_of(self.room.wishes.find(1))

    def test_closed_replay(self):
        rooms, file = self.replay_fixture()

        def engine(godot, report, folder):
            self.assertEqual(report, file)
            self.assertEqual(rooms.replays, {file})
            self.assertEqual(self.room.wishes.active, {1})
            rooms.line.take.assert_called_once()
            rooms.line.leave.assert_not_called()
            (folder / "results").mkdir()
            (folder / "results/summary.txt").write_text("done")
            return True

        with mock.patch.object(reports, "run", side_effect=engine):
            answer = rooms.do_replay({"report": 1}, None)
        rooms.make_room.assert_not_called()
        rooms.line.leave.assert_called_once()
        self.assertFalse(rooms.replays or self.room.wishes.active or list(rooms.folder.iterdir()))
        self.assertEqual((Path(answer.data["results"]) / "summary.txt").read_text(), "done")
        self.assertEqual(file.read_text(), "{}")
        self.assertEqual(wishes.Wishes(self.home).find(1)["room"], "home")

    def test_uncertain_exit_retains_custody(self):
        rooms, file = self.replay_fixture()
        with mock.patch.object(reports, "run", side_effect=reports.engine_process.Uncertain):
            with self.assertRaisesRegex(workshop.Refusal, "retained"):
                rooms.do_replay({"report": 1}, None)
        rooms.line.leave.assert_not_called()
        self.assertIn(file, rooms.replays)
        self.assertTrue(list(rooms.folder.iterdir()))
        with self.assertRaisesRegex(workshop.Refusal, "already replaying"):
            rooms.do_replay({"report": 1}, None)
        with mock.patch.object(wishes, "MOST_DONE", 1):
            queue = self.room.wishes
            queue.end(queue.find(1), wishes.DONE)
            queue.end(queue.add("home", 1, 1, "other", {}), wishes.DONE)
            self.assertTrue(file.is_file())

    def test_linked_results_rejected_before_replay_or_expiry(self):
        rooms, file = self.replay_fixture()
        (file.parent / "results").symlink_to(self.root, target_is_directory=True)
        with mock.patch.object(reports, "run") as engine, self.assertRaises(workshop.Refusal):
            rooms.do_replay({"report": 1}, None)
        engine.assert_not_called()
        queue = self.room.wishes
        with mock.patch.object(wishes, "MOST_DONE", 1), self.assertRaises(OSError):
            queue.end(queue.find(1), wishes.DONE)
            queue.end(queue.add("home", 1, 1, "other", {}), wishes.DONE)
        self.assertEqual(self.save.read_text(), "original")
        self.assertTrue(file.is_file())

    def test_redirected_output(self):
        rooms, file = self.replay_fixture()

        def engine(godot, report, folder):
            (folder / "results").mkdir()
            (folder / "results/summary.txt").symlink_to(self.save)
            return True

        with mock.patch.object(reports, "run", side_effect=engine), self.assertRaises(workshop.Refusal):
            rooms.do_replay({"report": 1}, None)
        self.assertFalse((file.parent / "results").exists())
        self.assertEqual(self.save.read_text(), "original")

    def test_no_served_attachment(self):
        rooms, file = self.replay_fixture()
        build = self.root / "web"
        build.mkdir()
        (build / "linked").symlink_to(file)
        handler = mock.Mock()
        handler.server.build = build
        for path in ("linked", "../private/reports/home/1/report.json"):
            workshop.Handler._build_file(handler, path)
        handler._send.assert_not_called()
        self.assertEqual(handler.send_error.call_count, 2)

    def test_no_branch_from_record(self):
        rooms, file = self.replay_fixture()
        self.room.checkout = mock.Mock()
        folder = rooms.folder / "try-1"
        folder.mkdir(parents=True)
        room = SimpleNamespace(about={"branch": "other"}, checkout=mock.Mock())
        with self.assertRaisesRegex(isolated.GitError, "branch"):
            rooms._remove(folder, room)
        self.room.checkout.git.assert_not_called()
        self.assertTrue(folder.exists())

    def test_a_replay_waits_for_the_import(self):
        rooms, file = self.replay_fixture()
        with mock.patch.object(reports, "prepare") as prepare, self.assertRaisesRegex(workshop.Refusal, "still being imported"):
            rooms.do_replay({"report": 1}, None)
        prepare.assert_called_once_with(None, self.home)
        rooms.line.leave.assert_called_once()
        self.assertFalse(rooms.replays or self.room.wishes.active or list(rooms.folder.iterdir()))
        self.assertEqual(file.read_text(), "{}")

    def test_ordinary_sender_fallback(self):
        source = (ROOT / "src/report/bug_reporter.gd").read_text()
        self.assertIn("if deliver.is_valid():", source)
        self.assertIn("else:\n\t\ttold = await sending.send(text, id)", source)


@unittest.skipUnless(sys.platform == "linux", "executable fixture")
class Import(ReportsCase):
    """An engine that writes down what it was asked, and imports as far as it is let."""

    def setUp(self):
        super().setUp()
        self.room.godot = self.engine
        self.way = self.root / "way"
        self.fake(f"""
root = Path(sys.argv[sys.argv.index('--path')+1])
way = Path({str(self.way)!r}).read_text()
with open({str(self.root / 'asked')!r}, 'a') as asked:
    asked.write('import\\n' if '--import' in sys.argv else 'check\\n')
if '--import' in sys.argv:
    (root / '.godot/imported').mkdir(parents=True, exist_ok=True)
    (root / '.godot/imported/picture').write_text('half')
    if way == 'slow':
        time.sleep(30)
    if way == 'error':
        print('ERROR: no paint')
    if way == 'fails':
        sys.exit(1)
    (root / '.godot/imported/picture').write_text((root / 'picture').read_text())
else:
    assert (root / '.godot/imported/picture').read_text() == (root / 'picture').read_text(), 'half or old pictures'
    print('Report accepted.')
""")
        self.goes("well")

    def goes(self, way):
        self.way.write_text(way)

    def asked(self):
        """What the engine was asked since the last time."""
        file = self.root / "asked"
        words = file.read_text().split() if file.exists() else []
        file.unlink(missing_ok=True)
        return words

    def send(self):
        """A report, and the import that it may have begun."""
        before = set(threading.enumerate())
        with mock.patch.object(sys, "stderr", new_callable=io.StringIO):
            kept = reports.receive(self.room, self.game, "{}")
            for thread in set(threading.enumerate()) - before:
                thread.join(20)
        return kept

    def test_an_import_that_was_cut_off_is_done_again(self):
        for way in ("slow", "error", "fails"):
            with self.subTest(way=way):
                self.goes(way)
                with mock.patch.object(reports, "IMPORT_SECONDS", 3):
                    self.assertFalse(self.send())
                self.assertTrue((self.project / ".godot/imported").is_dir(), "it looks as if it were there")
                self.assertIn("import", self.asked())
                self.assertFalse(reports.is_imported())
        self.goes("well")
        self.assertFalse(self.send())
        self.assertEqual(self.asked(), ["import", "import"])
        self.assertTrue(self.send())
        self.assertTrue(self.send())
        self.assertEqual(self.asked(), ["check", "check"], "once for a commit")
        self.assertFalse((self.home / "import").exists())

    def test_another_commit_is_imported_again(self):
        self.assertTrue(reports.prepare(self.engine, self.home))
        self.assertTrue(self.send())
        self.asked()
        first = git(self.project, "rev-parse", "HEAD")
        self.news()
        self.assertFalse(self.send())
        self.assertTrue(self.send())
        self.assertEqual(self.asked(), ["import", "import", "check"])
        # Back again, after the import for the newer one was cut off: nothing says any more that the first is there.
        self.news()
        self.goes("fails")
        self.assertFalse(self.send())
        git(self.project, "checkout", "--quiet", "--detach", first)
        self.assertFalse(reports.is_imported())
        self.goes("well")
        self.assertTrue(reports.prepare(self.engine, self.home))
        self.assertTrue(self.send())

    def test_the_commit_that_a_report_names_is_never_used(self):
        """Another one of the project, one that somebody made up, and one of a fork: what runs is the workshop's own."""
        ran, code = self.root / "ran", self.project / "tools/replay/replay.gd"
        code.parent.mkdir(parents=True)
        code.write_text("older")
        older = self.news()
        code.write_text("of the workshop")
        own = self.news()
        fork = self.root / "fork"
        git(self.root, "clone", "--quiet", str(self.project), str(fork))
        (fork / "tools/replay/replay.gd").write_text("of a fork")
        git(fork, "-c", "user.name=Somebody", "-c", "user.email=somebody@localhost", "commit", "--quiet", "--all", "--message", "fork")
        foreign = git(fork, "rev-parse", "HEAD")
        git(self.project, "fetch", "--quiet", str(fork), "HEAD:refs/pull/1/head")  # As near as it can get.
        # An engine that runs what it is given, as far as this can be seen: its words, and the code that lies there.
        self.fake(f"""
import json
root, words = Path(sys.argv[sys.argv.index('--path')+1]), sys.argv[1:]
with open({str(ran)!r}, 'a') as file:
    print(json.dumps([words, os.getcwd(), (root / 'tools/replay/replay.gd').read_text()]), file=file)
if '--import' in words:
    (root / '.godot/imported').mkdir(parents=True, exist_ok=True)
elif '--check-only' in words:
    print('Report accepted.')
else:
    Path(words[-1], 'summary.txt').write_text('replayed')
""")
        house = SimpleNamespace(home=self.room, answer=workshop.Answer, refusal=workshop.Refusal, _room=lambda name: self.room)
        self.enterContext(mock.patch.object(isolated.unseen, "Line"))
        rooms = isolated.Rooms(house, mock.Mock())
        before = [git(self.project, *words) for words in (("rev-parse", "HEAD"), ("for-each-ref",), ("worktree", "list"), ("status", "--porcelain"))]
        begun, begin = [], subprocess.Popen

        def popen(command, *more, **options):
            begun.append([str(word) for word in command])
            return begin(command, *more, **options)

        self.assertTrue(reports.prepare(self.engine, self.home))
        for number, commit in enumerate((older, "0123456789abcdef" * 2 + "01234567", foreign), 1):
            with self.subTest(commit=commit), mock.patch.object(subprocess, "Popen", popen):
                # From the import on, so that every step could have seen the report before.
                reports._note().unlink()
                text = json.dumps({"game": {"commit": commit, "system": "linux"}})
                self.assertTrue(reports.prepare(self.engine, self.home))
                self.assertTrue(reports.receive(self.room, self.game, text))
                self.assertEqual(self.room.wishes.report_of(self.room.wishes.find(number)).read_text(), text)
                answer = rooms.do_replay({"report": number}, None)
                self.assertEqual((Path(answer.data["results"]) / "summary.txt").read_text(), "replayed")
        said = [json.loads(line) for line in ran.read_text().splitlines()]
        self.assertEqual(len(said), 2 + 3 * 4, "an import is two, then a check and a replay")
        for words, folder, what in said:
            self.assertEqual((words[words.index("--path") + 1], what), (str(self.project), "of the workshop"))
            self.assertEqual(words[words.index("--script") + 1] if "--script" in words else str(code), str(code))
            self.assertTrue(Path(folder).is_relative_to(self.home))
        self.assertTrue(begun)
        for commit in (older, "0123456789abcdef", foreign):
            self.assertNotIn(commit[:7], json.dumps(begun), "no program is told of it")
        git_words = {command[3] for command in begun if command[0] == "git"}
        self.assertEqual(git_words, {"rev-parse"}, "git is only asked where the project is")
        self.assertEqual([git(self.project, *words) for words in (("rev-parse", "HEAD"), ("for-each-ref",), ("worktree", "list"), ("status", "--porcelain"))], before)
        self.assertEqual(before[0], own)
        rooms.make_room.assert_not_called()

    def test_nobody_is_told_to_check_out_the_commit_of_a_report(self):
        for file in ("tools/replay/README.md", "tools/replay/replay.gd", "tools/replay/nokomon-replay", "tools/live/README.md",
                     "docs/book/src/making/bug-reports.md"):
            self.assertEqual(re.findall(r"git [^`\n]*<(?:hash|commit)>", (ROOT / file).read_text(encoding="utf-8")), [], file)

    def test_the_time_of_a_check_does_not_count_for_the_import(self):
        self.fake("time.sleep(0.6)\n(Path(sys.argv[sys.argv.index('--path')+1]) / '.godot/imported').mkdir(parents=True, exist_ok=True)")
        with mock.patch.object(reports, "CHECK_SECONDS", 0.2), mock.patch.object(reports, "REPLAY_SECONDS", 0.2):
            self.assertFalse(self.send())
        self.assertTrue(reports.is_imported())

    def test_one_import_at_a_time_and_nobody_waits_for_it(self):
        self.goes("slow")
        with mock.patch.object(reports, "IMPORT_SECONDS", 3), mock.patch.object(sys, "stderr", new_callable=io.StringIO):
            first = threading.Thread(target=reports.prepare, args=(self.engine, self.home))
            first.start()
            while not (self.root / "asked").exists():
                time.sleep(0.01)
            begun = time.monotonic()
            self.assertFalse(reports.prepare(self.engine, self.home))
            self.assertFalse(reports.receive(self.room, self.game, "{}"))
            self.assertLess(time.monotonic() - begun, 2)
            self.assertTrue(first.is_alive())
            first.join(20)
        self.assertEqual(self.asked(), ["import"])

    def test_a_commit_that_changes_meanwhile(self):
        head = reports.Checkout.head
        with (mock.patch.object(reports.Checkout, "head", new_callable=mock.PropertyMock, side_effect=["one", "two"]),
              mock.patch.object(sys, "stderr", new_callable=io.StringIO)):
            self.assertFalse(reports.prepare(self.engine, self.home))
        self.assertIs(reports.Checkout.head, head)
        self.assertFalse(reports.is_imported())

    def test_an_engine_that_may_still_run_keeps_its_place(self):
        with (mock.patch.object(reports.engine_process, "run", side_effect=reports.engine_process.Uncertain) as run,
              mock.patch.object(sys, "stderr", new_callable=io.StringIO)):
            self.assertFalse(reports.prepare(self.engine, self.home))
            self.assertFalse(reports.prepare(self.engine, self.home))
        run.assert_called_once()
        self.assertTrue((self.home / "import").is_dir())

    def test_the_import_ends_with_a_workshop_that_is_killed(self):
        self.fake(f"Path({str(self.root / 'pid')!r}).write_text(str(os.getpid()))\ntime.sleep(60)")
        workshop_ = subprocess.Popen([sys.executable, "-c", f"import sys; sys.path.insert(0, {str(ROOT / 'tools/live')!r}); import engine_process\n"
                                      f"engine_process.run([{str(self.engine)!r}], 60)"])
        self.addCleanup(workshop_.wait)
        self.addCleanup(workshop_.kill)
        pid, end = self.root / "pid", time.monotonic() + 10
        while not (pid.exists() and pid.read_text()) and time.monotonic() < end:
            time.sleep(0.05)
        workshop_.send_signal(signal.SIGKILL)
        workshop_.wait()
        end = time.monotonic() + 10
        while Path("/proc", pid.read_text()).exists() and time.monotonic() < end:
            time.sleep(0.05)
        self.assertFalse(Path("/proc", pid.read_text()).exists())


class SwitchedOff(ReportsCase):
    """Without --reports the workshop is what it was before there were reports."""

    def setUp(self):
        super().setUp()
        private_paths.takes_reports = False

    def test_it_is_off_unless_told_otherwise(self):
        self.assertIs(AS_IT_COMES, False)

    def test_no_way_for_a_report(self):
        game = workshop.Game(mock.Mock())
        game.number = 1
        self.room.house, self.room.games = True, {1: game}
        with mock.patch.object(reports, "receive") as receive, mock.patch.object(reports, "prepare") as prepare:
            workshop.Room.hear(self.room, game, {"report": "{}", "receipt": 7})
            house = SimpleNamespace(home=self.room, answer=workshop.Answer, refusal=workshop.Refusal)
            with mock.patch.object(isolated.unseen, "Line"):
                rooms = isolated.Rooms(house, mock.Mock())
            with self.assertRaisesRegex(workshop.Refusal, "without --reports"):
                rooms.do_replay({"report": 1}, None)
        receive.assert_not_called()
        prepare.assert_not_called()
        game.line.send.assert_not_called()
        self.assertEqual([path.name for path in self.home.iterdir()], ["report.json"], "no folder")

    def test_nothing_is_offered_in_the_game(self):
        link = workshop.load_part(ROOT / "tools/live/game/add_to_build.py")
        self.assertNotIn("reports=", link.override())
        self.assertIn("\nreports=true\n[application]", link.override(reports=True))

    def begin(self, *words):
        """main() without a port, a voice or Pixelsrc. Says what the server was made with."""
        args = ["workshop.py", "--home", str(self.home), "--pxl", sys.executable, *words]
        with (mock.patch.object(sys, "argv", args), mock.patch.object(workshop, "load_part", return_value=None),
              mock.patch.object(workshop, "make_room", return_value=mock.Mock(voice=None, home=self.home, godot="engine")) as make_room,
              mock.patch.object(workshop, "make_server"), mock.patch.object(reports, "prepare_soon") as prepare,
              mock.patch.object(sys, "stdout", new_callable=io.StringIO)):
            workshop.main()
        make_room.assert_called_once()
        return prepare

    @unittest.skipUnless(os.name == "posix", "POSIX modes and links")
    def test_no_check_stops_the_start(self):
        build = self.home / "game/abc"
        build.mkdir(parents=True)
        (build / "index.html").write_text("page")
        self.home.chmod(0o755)
        (self.home / "port").symlink_to(self.save)
        linked = self.root / "linked"
        linked.symlink_to(self.home, target_is_directory=True)
        for home in (self.home, linked):
            self.begin("--build", str(build), "--home", str(home)).assert_not_called()
            wishes.Wishes(home)
        (self.home / "said.json").write_text(json.dumps([{"number": 3, "words": "from long ago", "status": "done"}] * 2))
        self.assertEqual(wishes.Wishes(linked)._last, 3)

    def test_the_switch_turns_all_of_it_on(self):
        self.begin("--reports").assert_called_once_with("engine", self.home)
        self.assertTrue(private_paths.takes_reports)
        self.home.chmod(0o755)
        with mock.patch.object(sys, "stderr", new_callable=io.StringIO) as said, self.assertRaises(SystemExit):
            self.begin("--reports")
        self.assertIn("chmod 700", said.getvalue())
        self.begin()
        self.assertFalse(private_paths.takes_reports)

    def test_reports_from_before_stay_as_they_are(self):
        private_paths.takes_reports = True
        with mock.patch.object(reports, "run", return_value=True):
            self.assertTrue(reports.receive(self.room, self.game, "{}"))
        private_paths.takes_reports = False
        queue = wishes.Wishes(self.home)
        file = self.home / "reports/home/1/report.json"
        with mock.patch.object(wishes, "MOST_DONE", 1):
            queue.end(queue.find(1), wishes.DONE)
            for _ in range(3):
                queue.end(queue.add("home", 1, 1, "hello", {}), wishes.DONE)
            self.assertEqual([one["number"] for one in queue.all], [1, 4])
            self.assertEqual(file.read_text(), "{}")
            private_paths.takes_reports = True
            wishes.Wishes(self.home)._write()
        self.assertFalse(file.exists())


if __name__ == "__main__":
    unittest.main()
