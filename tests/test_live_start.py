#!/usr/bin/env python3
"""`nokomon-live start` and what `keep` does for whoever may not write to the project (standard library only).

Nothing is fetched from anywhere: a small server on this computer stands in for the others, and a small
program for gh. What was tried with the real ones is in docs/book/src/making/own-agent.md.
"""
import contextlib
import hashlib
import http.server
import io
import json
import os
from pathlib import Path
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import tomllib
import unittest
from unittest import mock
import urllib.request
import zipfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT / "tests/live"), str(ROOT / "tools/live")]
from stand_ins import git, make_project, small_pxl  # noqa: E402
from checkout import Checkout  # noqa: E402
import commands  # noqa: E402
import keeping  # noqa: E402
import private_paths  # noqa: E402
import start  # noqa: E402
import workshop  # noqa: E402

GH = """#!{python}
import json, sys
from pathlib import Path
here = Path(__file__).parent
words = sys.argv[1:]
with open(here / "asked", "a") as file:
    file.write(json.dumps([words, sys.stdin.read()]) + "\\n")
about = json.loads((here / "about.json").read_text())
if words[:2] != ["auth", "token"] and not about["logged_in"]:  # The keyring may still have a token.
    sys.exit("To get started with GitHub CLI, please run:  gh auth login" if about["logged_in"] is None else 4)
if words[:2] == ["repo", "view"]:
    print(json.dumps({{"viewerPermission": about["may"], "parent": about["parent"]}}))
if words[:2] == ["repo", "fork"]:
    print(about["fork"], file=sys.stderr if "exists" in about["fork"] else sys.stdout)
if words[:2] == ["pr", "create"]:
    print("https://github.com/maker/game/pull/7")
"""
PAGE = "const engine = new Engine(GODOT_CONFIG);\n"


class WhatIsFetched(unittest.TestCase):
    def test_the_same_as_the_build_and_the_checks(self):
        build = (ROOT / "scripts/build_game.sh").read_text()
        self.assertIn(f"version={start.GODOT}\n", build)
        for one in (start.EDITORS["Linux", "x86_64"], start.EDITORS["Windows", "x86_64"], start.TEMPLATE):
            self.assertIn(one["sha256"], build)
        check = (ROOT / ".github/workflows/pixelsrc.yml").read_text()
        one = start.DRAWERS["Linux", "x86_64"]
        self.assertIn(one["file"], check)
        self.assertIn(one["sha256"], check)

    def test_every_computer_has_both(self):
        self.assertEqual(start.EDITORS.keys(), start.DRAWERS.keys())
        for table, version in ((start.EDITORS, start.GODOT), (start.DRAWERS, start.PXL)):
            for one in table.values():
                self.assertIn(version, one["file"])
        sums = [one["sha256"] for table in (start.EDITORS, start.DRAWERS) for one in table.values()] + [one["sha256"] for one in start.EARS]
        self.assertTrue(all(re.fullmatch("[0-9a-f]{64}", one) for one in sums))
        self.assertEqual(len(set(sums)), len(sums) - 1, "only the two kinds of Mac have the same Godot")

    def test_the_recogniser_is_the_one_of_the_voice(self):
        lock = tomllib.loads((ROOT / "tools/live/ears/uv.lock").read_text())
        version, = [one["version"] for one in lock["package"] if one["name"] == "faster-whisper"]
        self.assertIn(f"faster-whisper=={version}", (ROOT / "tools/live/voice.md").read_text())
        self.assertIn(f"faster-whisper=={version}", (ROOT / "tools/live/ears/pyproject.toml").read_text())


    def test_the_engine_finds_its_template_on_every_system(self):
        # Where Godot looks: on Linux XDG_DATA_HOME/godot, on Windows APPDATA/Godot, on a Mac only HOME/Library/Application Support/Godot.
        tools = Path("/w/tools")
        for system, name, under in (("Linux", "XDG_DATA_HOME", "godot"), ("Windows", "APPDATA", "Godot"),
                                    ("Darwin", "HOME", "Library/Application Support/Godot")):
            told, folder = start.engine_data(tools, system)
            self.assertEqual(folder, Path(told[name]) / under, system)
            self.assertTrue(folder.is_relative_to(tools), system)


    def test_the_build_script_says_at_once_that_a_mac_builds_with_start(self):
        # Its tools are those of Linux. On a Mac it would fetch 1.3 GB and then could not run them.
        with tempfile.TemporaryDirectory() as folder:
            (Path(folder) / "uname").write_text("#!/bin/sh\necho Darwin\n")
            (Path(folder) / "uname").chmod(0o755)
            told = os.environ | {"PATH": folder + os.pathsep + os.environ["PATH"], "NOKOMON_BUILD_TOOLS": folder}
            done = subprocess.run(["bash", str(ROOT / "scripts/build_game.sh"), "web"], env=told, capture_output=True, text=True, timeout=60)
            self.assertEqual(done.returncode, 2, done.stderr)
            self.assertIn("tools/live/nokomon-live start", done.stderr)
            self.assertEqual(sorted(os.listdir(folder)), ["uname"])


class Stopping(unittest.TestCase):
    def test_a_workshop_that_does_not_end_after_ctrl_c_is_told_to(self):
        # A workshop that misses Ctrl+C, as one started in the background does, may not leave a traceback behind.
        workshop = subprocess.Popen([sys.executable, "-c", "import signal, time; signal.signal(signal.SIGINT, signal.SIG_IGN); time.sleep(60)"])
        try:
            start.close(workshop, 0.5)
            self.assertIsNotNone(workshop.poll())
        finally:
            workshop.kill()
            workshop.wait()


class Fetching(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        packed = io.BytesIO()
        with zipfile.ZipFile(packed, "w", zipfile.ZIP_DEFLATED) as files:
            files.writestr("templates/large", os.urandom(3_000_000))
            files.writestr("templates/small", b"this one")
        self.data, self.sent = packed.getvalue(), []
        data, sent = self.data, self.sent

        class Handler(http.server.BaseHTTPRequestHandler):
            def do_GET(self):
                part = re.fullmatch(r"bytes=(\d+)-(\d+)", self.headers.get("Range", ""))
                body = data[int(part[1]):int(part[2]) + 1] if part else data
                sent.append(len(body))
                self.send_response(206 if part else 200)
                self.send_header("Content-Length", str(len(body)))
                if part:
                    self.send_header("Content-Range", f"bytes {part[1]}-{part[2]}/{len(data)}")
                self.end_headers()
                self.wfile.write(body)

            def log_message(self, *_arguments):
                pass

        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        threading.Thread(target=server.serve_forever, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        self.address = f"http://127.0.0.1:{server.server_port}/"

    def test_only_with_the_right_checksum(self):
        one = {"file": "x.zip", "sha256": hashlib.sha256(self.data).hexdigest()}
        with contextlib.redirect_stdout(io.StringIO()):
            with self.assertRaisesRegex(start.Trouble, "not what it should be"):
                start.fetch(self.address, one | {"sha256": "0" * 64}, self.work)
            self.assertEqual(list(self.work.iterdir()), [], "nothing wrong stays")
            self.assertEqual(start.fetch(self.address, one, self.work).read_bytes(), self.data)
            start.fetch(self.address, one, self.work)
        self.assertEqual(len(self.sent), 2, "what is there is not fetched again")

    def test_one_file_of_a_large_archive(self):
        with zipfile.ZipFile(io.BufferedReader(start.FarFile(self.address + "all.tpz"), 1 << 16)) as files:
            self.assertEqual(files.read("templates/small"), b"this one")
        self.assertLess(sum(self.sent), len(self.data) / 5)

    def test_unpacked_programs_can_be_started(self):
        packed = self.work / "x.zip"
        with zipfile.ZipFile(packed, "w") as files:
            program = zipfile.ZipInfo("Some.app/program")
            program.external_attr = 0o100755 << 16
            files.writestr(program, "#!/bin/sh\n")
        start._unpack(packed, self.work / "made")
        self.assertTrue(os.access(self.work / "made/Some.app/program", os.X_OK))


class SmallProject(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.shelf = tempfile.TemporaryDirectory()
        cls.pxl = small_pxl(cls.shelf.name)
        cls.pattern = make_project(cls.shelf.name, cls.pxl)

    @classmethod
    def tearDownClass(cls):
        cls.shelf.cleanup()

    def setUp(self):
        self.enterContext(mock.patch.object(private_paths, "takes_reports", False))
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work, self.home = Path(work.name).resolve(), Path(work.name).resolve() / "home"
        for name in ("project", "origin.git"):
            shutil.copytree(self.pattern.parent / name, self.work / name)
        self.project = self.work / "project"
        git(self.project, "remote", "set-url", "origin", str(self.work / "origin.git"))
        self.room = None

    def open_room(self, **more):
        self.room = workshop.make_room(self.home, self.project, pxl=self.pxl, **more)
        return self.room

    def do(self, name, **told):
        return self.room.do(name, commands.checked(name, told))

    def news(self, what="news"):
        (self.project / "news.txt").write_text(what + "\n")
        git(self.project, "add", "news.txt")
        git(self.project, "commit", "--quiet", "--message", "news")
        return git(self.project, "rev-parse", "HEAD")


class WhereItBegins(SmallProject):
    def base(self):
        with contextlib.redirect_stdout(io.StringIO()) as said:
            return start.choose_base(Checkout(self.project), self.home), said.getvalue()

    def test_a_newer_project_waits_for_open_changes(self):
        first = git(self.project, "rev-parse", "HEAD")
        self.assertEqual(self.base(), (first, ""))
        self.open_room()
        self.do("set", file="puddle", property="attack", value="14")
        newer = self.news()
        base, said = self.base()
        self.assertEqual(base, first)
        self.assertIn("1 open change", said)
        self.do("undo")
        self.assertEqual(self.base(), (newer, ""))
        room = self.open_room()
        self.assertTrue((room.checkout.folder / "news.txt").exists())
        self.assertEqual(room.changes, [])

    def test_a_newer_project_says_where_the_kept_file_is(self):
        def nobody(*_arguments):
            raise keeping.NoAccount("nobody is logged in")
        self.open_room(open_pull_request=nobody)
        self.do("set", file="puddle", property="attack", value="14")
        file = self.do("keep").data["keep"]["file"]
        newer = self.news()
        base, said = self.base()
        self.assertEqual(base, newer)
        self.assertIn(file, said)
        self.assertTrue(Path(file).is_file())
        self.assertEqual(self.base(), (newer, ""), "once is enough")

    def test_a_file_that_somebody_is_changing_is_not_lost(self):
        self.open_room()
        (self.home / "checkout/src/world/rain.gd").write_text("extends Node\n")
        self.news()
        self.assertIn("changed files", self.base()[1])

    def test_all_rooms_go_on_together(self):
        first = git(self.project, "rev-parse", "HEAD")
        apart = self.open_room().another("player-2")
        newer = self.news()
        apart.do("set", commands.checked("set", {"file": "puddle", "property": "attack", "value": "14"}))
        base, said = self.base()
        self.assertEqual(base, first, "somebody else has something open")
        self.assertIn("1 open change", said)
        apart.do("undo", {})
        self.assertEqual(self.base(), (newer, ""))
        for folder in (self.home, self.home / "rooms/player-2"):
            self.assertEqual(git(folder / "checkout", "rev-parse", "HEAD"), newer)
        self.assertEqual(self.open_room().another("player-2").changes, [])

    def test_another_copy_of_the_project(self):
        self.open_room()
        other = self.work / "other"
        shutil.copytree(self.pattern.parent / "project", other)
        with self.assertRaisesRegex(start.Trouble, "another copy"):
            start.choose_base(Checkout(other), self.home)
        # Whoever has deleted the first copy goes on with the second, and nothing is thrown away.
        shutil.rmtree(self.project)
        self.project = other
        self.assertIn("is now in", self.base()[1])
        self.open_room()
        self.assertEqual(len(list(self.home.glob("before-*/checkout"))), 1)

    def test_the_lines_for_agents(self):
        self.home.mkdir()
        text = start.lines_for_agents(self.home)
        settings = json.loads((self.home / "mcp.json").read_text())["mcpServers"]["nokomon-live"]
        asked = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})
        done = subprocess.run([settings["command"], *settings["args"]], input=asked, env=os.environ | settings["env"],
                              capture_output=True, text=True, timeout=30)
        self.assertIn("live_listen", done.stdout)
        for wanted in ("claude ", "codex mcp add nokomon-live", str(self.home / "mcp.json"), str(self.home / "checkout")):
            self.assertIn(wanted, text)

    def small_godot(self):
        godot = self.work / "godot"
        godot.write_text("#!/bin/sh\necho \"$@\" >> " + str(self.work / "asked") + "\ncase \"$*\" in\n"
                         "*--export-release*) echo 'const engine = new Engine(GODOT_CONFIG);' > build/web/index.html; echo pack > build/web/index.pck;;\n"
                         "*) [ -d .godot/imported ] || echo 'ERROR: not ready'; mkdir -p .godot/imported;;\nesac\n")
        godot.chmod(0o755)
        return godot

    def begin(self, *more):
        """The real `start` in the small project, with a small Godot and a small Pixelsrc. Returns it once it is ready."""
        begun = subprocess.Popen(
            [sys.executable, "-c", f"import sys; sys.dont_write_bytecode = True; sys.path.insert(0, 'tools/live'); import start\n"
             f"start.get_drawer = lambda tools: {self.pxl!r}\nstart.get_editor = lambda tools: {str(self.work / 'godot')!r}\n"
             "sys.exit(start.main(sys.argv[1:], None))", "--home", str(self.home), "--port", "0", "--no-ears", "--no-browser", *more],
            cwd=self.project, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, start_new_session=True,
            preexec_fn=lambda: signal.signal(signal.SIGINT, signal.default_int_handler))
        self.addCleanup(begun.stdout.close)
        self.addCleanup(lambda: begun.poll() is None and os.killpg(begun.pid, signal.SIGKILL))
        said = ""
        for line in begun.stdout:
            said += line
            if line.startswith("Leave this window") or "already" in said and line.startswith("In the game press Enter"):
                break
        return begun, said

    @unittest.skipUnless(os.name == "posix", "POSIX home permissions")
    def test_readable_home_explains_how_to_fix_it(self):
        self.home.mkdir()
        self.home.chmod(0o755)
        with contextlib.redirect_stderr(io.StringIO()) as error:
            self.assertEqual(start.main(["--reports", "--home", str(self.home)], None), 1)
        self.assertIn("chmod 700", error.getvalue())
        # Without reports it is no reason to stop, and it comes to what is looked at next.
        with contextlib.redirect_stderr(io.StringIO()) as error, mock.patch.object(start, "check_computer", side_effect=start.Trouble("no Godot")):
            self.assertEqual(start.main(["--home", str(self.home)], None), 1)
        self.assertEqual(error.getvalue(), "\nno Godot\n")

    def supply(self, commit, text="supplied"):
        """A whole build that whoever calls `start` has put there."""
        folder = self.home / "game" / commit[:12]
        folder.mkdir(parents=True)
        for suffix in ("html", "js", "wasm", "pck"):
            (folder / f"index.{suffix}").write_text(text)
        return folder

    def make(self, commit):
        with contextlib.redirect_stdout(io.StringIO()):
            return start.build(Checkout(self.project), self.home, self.home / "tools", self.work / "godot", commit)

    def test_four_commits_leave_one_build(self):
        self.small_godot()
        for reports, supplied in ((False, False), (True, False), (True, True)):
            with self.subTest(reports=reports, supplied=supplied):
                private_paths.takes_reports = reports
                self.home = self.work / f"home-{reports}-{supplied}"
                self.home.mkdir(mode=0o700)
                given = []
                for number in range(4):
                    commit = self.news(f"news {reports} {supplied} {number}")
                    if supplied:
                        given.append(self.supply(commit))
                    made = self.make(commit)
                    self.assertTrue((made / "index.html").is_file())
                    self.assertEqual([folder.name for folder in made.parent.iterdir()], [made.name])
                self.assertEqual(made.is_relative_to(self.home), not reports)
                for folder in given:
                    self.assertTrue((folder / "index.pck").is_file(), "what was put there is not ours to remove")

    def test_only_what_was_made_here_is_removed(self):
        self.small_godot()
        self.home.mkdir(mode=0o700)
        elsewhere = self.work / "elsewhere"
        elsewhere.mkdir()
        (elsewhere / "save").write_text("mine")
        for reports in (False, True):
            with self.subTest(reports=reports):
                private_paths.takes_reports = reports
                old = self.make(self.news(f"first {reports}"))
                shelf = old.parent
                (shelf / "holiday").mkdir()
                (shelf / "holiday/index.html").write_text("mine")
                (shelf / "0123456789ab").mkdir()  # named as a build of ours, and it is none
                shutil.copytree(old, shelf / "copy")  # with our note in it, and not ours any more
                (shelf / "notes.txt").write_text("mine")
                (shelf / "link").symlink_to(elsewhere, target_is_directory=True)
                (old / "link").symlink_to(elsewhere, target_is_directory=True)
                newest = self.news(f"second {reports}")
                folder = shelf / newest[:12]  # lies where the next build is going to be, and is no build
                folder.mkdir()
                (folder / "mine").write_text("mine")
                made = self.make(newest)
                self.assertEqual(made, folder)
                self.assertFalse(old.exists())
                left = {one.name for one in shelf.iterdir()} - {"holiday", "0123456789ab", "copy", "notes.txt", "link", made.name}
                self.assertEqual(len(left), 1, left)
                self.assertEqual((shelf / left.pop() / "mine").read_text(), "mine", "put aside")
                self.assertFalse((made / "mine").exists())
                self.assertEqual((shelf / "holiday/index.html").read_text(), "mine")
                self.assertEqual((elsewhere / "save").read_text(), "mine")

    def test_a_removal_that_is_cut_off_goes_on_the_next_time(self):
        self.small_godot()
        first = self.news("first")
        old = self.make(first)
        (old / "more").mkdir()
        with mock.patch.object(start.shutil, "rmtree", side_effect=OSError("cut off")):
            start.only(old.with_name("another"))
        self.assertTrue(start.is_ours(old))
        self.assertFalse((old / "index.html").exists(), "nobody takes it for a build")
        made = self.make(self.news("second"))
        self.assertEqual(list(made.parent.iterdir()), [made])
        self.assertEqual((self.make(first) / "index.html").read_text(), PAGE)

    def test_checked_build_replaced_for_the_same_commit(self):
        private_paths.takes_reports = True
        self.home.mkdir(mode=0o700)
        commit = git(self.project, "rev-parse", "HEAD")
        source = self.home / "game" / commit[:12]
        godot = self.work / "godot"
        godot.write_text("#!/bin/sh\necho called >> asked-engine\nexit 1\n")
        godot.chmod(0o755)
        secret = self.home / "token"
        secret.write_text("private")
        for version in ("quiet", "sound"):
            source.mkdir(parents=True)
            for suffix in ("html", "js", "wasm", "pck"):
                (source / f"index.{suffix}").write_text(version)
            (source / version).touch()
            made = start.build(Checkout(self.project), self.home, self.home / "tools", godot, commit)
            self.assertFalse(made.resolve().is_relative_to(self.home))
            self.assertEqual(set(made.iterdir()), {made / f.name for f in source.iterdir()} | {made / start.OURS})
            self.assertEqual((made / "index.pck").read_text(), version)
            self.assertFalse((self.home / "keep/asked-engine").exists())
            source.rename(source.with_name(version))
        source.with_name("sound").rename(source)
        (source / "extra").symlink_to(secret)
        with self.assertRaises(OSError):
            start.build(Checkout(self.project), self.home, self.home / "tools", godot, commit)

    def test_start_go_on_and_stop(self):
        self.home.mkdir(mode=0o700)
        self.small_godot()
        shutil.copytree(ROOT / "tools/live", self.project / "tools/live", ignore=shutil.ignore_patterns("__pycache__", "voice.py"))
        (self.project / "project.godot").write_text('config_version=5\n\n[autoload]\nReports="*res://reports.gd"\n')
        git(self.project, "add", "--all")
        git(self.project, "commit", "--quiet", "--message", "the workshop")
        begun, said = self.begin()
        self.assertIn("Build the game", said)
        port, code = (self.home / "port").read_text().strip(), (self.home / "code").read_text().strip()
        self.assertIn(f"http://127.0.0.1:{port}/#code={code}\n", said)
        self.assertNotIn((self.home / "token").read_text().strip(), said)
        settings = json.loads((self.home / "mcp.json").read_text())["mcpServers"]["nokomon-live"]
        door = [settings["command"], settings["args"][0]]
        games = subprocess.run([*door, "games"], env=os.environ | settings["env"], capture_output=True, text=True, timeout=30)
        self.assertEqual(json.loads(games.stdout)["checkout"], str(self.home / "checkout"), games.stderr)

        second, said = self.begin()
        self.assertEqual(second.wait(20), 0)
        self.assertIn("running already", said)
        self.assertIn(f"#code={code}", said)
        self.assertFalse((self.home.with_name("home-web")).exists() or (self.home / "reports").exists() or (self.home / "import").exists())
        page = f"http://127.0.0.1:{port}/"
        for reports in (False, True):
            if reports:
                os.killpg(begun.pid, signal.SIGINT)
                begun.stdout.read()
                begun.wait(20)
                begun, said = self.begin("--reports")
                page = f"http://127.0.0.1:{(self.home / 'port').read_text().strip()}/"
                self.assertEqual(len(list(self.home.with_name("home-web").iterdir())), 1, said)
            with urllib.request.urlopen(page, timeout=20):
                pass
            with urllib.request.urlopen(page + "live/override.cfg", timeout=20) as settings_of_the_game:
                self.assertEqual(b"\nreports=true\n" in settings_of_the_game.read(), reports)

        os.killpg(begun.pid, signal.SIGINT)  # Ctrl+C reaches both.
        self.assertIn("The workshop is closed", begun.stdout.read())
        self.assertEqual(begun.wait(20), 0)
        self.assertFalse(start.is_running(self.home))

        third, said = self.begin()
        self.assertNotIn("Build the game", said, "once")
        third.terminate()
        third.wait(20)
        self.assertFalse(start.is_running(self.home), "the workshop does not go on alone")
        self.assertEqual(git(self.project, "status", "--porcelain"), "")

    def test_the_game_is_built_beside_the_project(self):
        home, tools, godot = self.home, self.home / "tools", self.small_godot()
        (self.project / "half_done.txt").write_text("somebody works here\n")
        commit = git(self.project, "rev-parse", "HEAD")
        with contextlib.redirect_stdout(io.StringIO()):
            made = start.build(Checkout(self.project), home, tools, godot, commit)
            self.assertEqual(start.build(Checkout(self.project), home, tools, godot, commit), made)
            self.assertEqual((made / "index.html").read_text(), PAGE)
            self.assertEqual(len((self.work / "asked").read_text().splitlines()), 3, "two imports and one page, once")
            self.assertEqual(git(self.project, "status", "--porcelain"), "?? half_done.txt")
            godot.write_text("#!/bin/sh\necho 'ERROR: no paint'\n")
            with self.assertRaisesRegex(start.Trouble, "build.log"):
                start.build(Checkout(self.project), home, tools, godot, self.news())
        self.assertIn("no paint", (home / "build.log").read_text())
        self.assertTrue(made.is_dir(), "the one from before is still there")


class KeepForEverybody(SmallProject):
    def without_account(self):
        def nobody(*_arguments):
            raise keeping.NoAccount("nobody is logged in")
        return nobody

    @contextlib.contextmanager
    def local_keep(self):
        publish = mock.Mock(return_value="https://example.com/pull/1")
        self.open_room(open_pull_request=publish)
        self.do("set", file="puddle", property="attack", value="14")
        with mock.patch.object(keeping, "_gh") as gh, mock.patch.object(Checkout, "git", autospec=True, side_effect=Checkout.git) as calls:
            yield publish
        publish.assert_not_called()
        gh.assert_not_called()
        for call in calls.call_args_list:
            self.assertFalse({"fetch", "push"} & set(call.args[1:]), call)

    def test_file_only_even_when_signed_in(self):
        with self.local_keep() as publish:
            told = commands.parse("keep", ["1", "--file-only"])
            self.assertEqual(commands.schema(commands.COMMANDS["keep"])["properties"]["file-only"]["type"], "boolean")
            kept = self.do("keep", **told).data["keep"]
        self.assertEqual(kept["state"], "done", kept)
        self.assertNotIn("pull_request", kept)
        other = self.work / "other"
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(other))
        git(other, "am", "--quiet", kept["file"])
        self.assertIn("attack = 14", (other / "src/data/creatures/puddle.tres").read_text())
        self.assertIn("Nearest tests", Path(kept["file"]).with_suffix(".md").read_text())
        change, = self.do("changes").data["changes"]
        self.assertEqual((change["state"], change["kept_in"]), ("kept", kept["file"]))
        self.assertTrue(self.room.changes[0]["only_file"])
        self.assertEqual(self.do("keep", changes=[1]).data["keep"]["pull_request"], publish.return_value)
        publish.assert_called_once()
        self.assertIn("kept", str(self.refused("undo", change=1)))

    def test_file_only_can_be_undone(self):
        with self.local_keep():
            self.assertEqual(self.do("keep", **{"file-only": True}).data["keep"]["state"], "done")
        self.do("undo", change=1)
        self.assertIn("attack = 10", (self.room.checkout.folder / "src/data/creatures/puddle.tres").read_text())

    def test_file_only_write_failure_leaves_change_open(self):
        with self.local_keep(), mock.patch.object(keeping, "write_patch", side_effect=OSError("disk full")):
            kept = self.do("keep", **{"file-only": True}).data["keep"]
        self.assertEqual((kept["state"], kept["why"]), ("failed", "disk full"))
        self.assertEqual(self.room.changes[0]["state"], "open")

    def test_a_file_that_anybody_can_take_over(self):
        self.open_room(open_pull_request=self.without_account())
        path = self.room.checkout.folder / "art/pxl/creatures/puddle.pxl"
        path.write_text(path.read_text().replace("#55aa66", "#aa55aa"))
        self.do("draw", file="puddle")
        self.do("set", file="puddle", property="attack", value="14")
        answer = self.do("keep")
        kept = answer.data["keep"]
        self.assertEqual(kept["state"], "done", kept)
        self.assertIn(kept["file"], answer.short)
        self.assertIn("log in", answer.short)
        other = self.work / "other"
        git(self.work, "clone", "--quiet", str(self.work / "origin.git"), str(other))
        git(other, "am", "--quiet", kept["file"])
        self.assertEqual(git(other, "rev-parse", "HEAD^{tree}"), git(self.home / "keep", "rev-parse", "HEAD^{tree}"), "pictures as well")
        self.assertIn("Nearest tests", Path(kept["file"]).with_suffix(".md").read_text())
        self.assertNotIn(str(self.work), Path(kept["file"]).read_text(errors="replace"))

        # With an account the same changes become a pull request.
        self.room.open_pull_request = lambda *_arguments: "https://example.com/pull/1"
        self.assertIn("no open change", str(self.refused("keep")))
        self.assertEqual(self.do("keep", changes=[1, 2]).data["keep"]["pull_request"], "https://example.com/pull/1")
        self.assertIn("kept", str(self.refused("undo", change=1)))

    def test_the_file_of_one_change_has_its_title(self):
        self.open_room(open_pull_request=self.without_account())
        self.do("set", file="puddle", property="attack", value="14")
        self.do("set", file="puddle", property="defense", value="15")
        kept = self.do("keep", changes=[1], title="feat: a stronger Puddle").data["keep"]
        self.assertIn("Subject: [PATCH] feat: a stronger Puddle", Path(kept["file"]).read_text())
        kept = self.do("keep", changes=[1, 2], title="feat: a stronger Puddle").data["keep"]
        self.assertEqual(Path(kept["file"]).read_text().count("a stronger Puddle"), 0, "of several each says what it is")

    def refused(self, name, **told):
        with self.assertRaises(workshop.REFUSALS) as refused:
            self.do(name, **told)
        return refused.exception

    def test_what_is_only_in_a_file_can_be_taken_back(self):
        self.open_room(open_pull_request=self.without_account())
        self.do("set", file="puddle", property="attack", value="14")
        self.do("keep")
        self.do("undo", change=1)
        self.assertIn("attack = 10", (self.room.checkout.folder / "src/data/creatures/puddle.tres").read_text())

    def ask_github(self, **about):
        """What open_pull_request asks of gh, and where the branch is then."""
        tools = self.work / "tools"
        tools.mkdir()
        (tools / "gh").write_text(GH.format(python=sys.executable))
        (tools / "gh").chmod(0o755)
        (tools / "about.json").write_text(json.dumps({"logged_in": True, "may": "READ", "parent": None, "fork": ""} | about))
        if not (self.work / "fork.git").exists():
            git(self.work, "clone", "--quiet", "--bare", str(self.work / "origin.git"), str(self.work / "fork.git"))
        git(self.project, "checkout", "--quiet", "-b", "live-puddle")
        self.news()
        checkout = Checkout(self.project)
        config = {"GIT_CONFIG_COUNT": "1", "GIT_CONFIG_KEY_0": f"url.{self.work / 'fork.git'}.insteadOf",
                  "GIT_CONFIG_VALUE_0": "https://github.com/player/my-game.git"}
        with mock.patch.dict(os.environ, config | {"PATH": f"{tools}{os.pathsep}{os.environ['PATH']}"}), \
                mock.patch.object(Checkout, "repository", lambda _self: about.get("project", "maker/game")):
            try:
                address = keeping.open_pull_request(checkout, "live-puddle", "feat: news", "All of it")
            finally:
                self.asked = [json.loads(line) for line in (tools / "asked").read_text().splitlines()]
        self.assertEqual(address, "https://github.com/maker/game/pull/7")
        words, body = self.asked[-1]
        self.assertEqual(body, "All of it")
        return words[words.index("--repo") + 1], words[words.index("--head") + 1]

    def has_branch(self, name):
        return bool(git(self.work / name, "branch", "--list", "live-puddle"))

    def test_from_a_new_fork_and_one_that_was_there(self):
        for number, fork in enumerate(("https://github.com/player/my-game", "player/my-game already exists")):
            with self.subTest(fork=fork):
                if number:
                    self.setUp()
                self.assertEqual(self.ask_github(fork=fork), ("maker/game", "player:live-puddle"))
                self.assertEqual((self.has_branch("fork.git"), self.has_branch("origin.git")), (True, False))

    def test_an_old_fork_and_only_the_newest_commit_here(self):
        old = self.work / "fork.git"
        git(self.work, "clone", "--quiet", "--bare", str(self.work / "origin.git"), str(old))
        self.news("first")
        self.news("second")
        git(self.project, "push", "--quiet", "origin", "main")
        shutil.rmtree(self.project)
        git(self.work, "clone", "--quiet", "--depth", "1", (self.work / "origin.git").as_uri(), str(self.project))
        self.assertEqual(self.ask_github(fork="player/my-game already exists"), ("maker/game", "player:live-puddle"))
        self.assertTrue(self.has_branch("fork.git"))

    def test_from_the_project_itself(self):
        self.assertEqual(self.ask_github(may="ADMIN"), ("maker/game", "live-puddle"))
        self.assertTrue(self.has_branch("origin.git"))
        self.assertNotIn("fork", [words[1] for words, _ in self.asked])

    def test_from_a_copy_of_the_own_fork(self):
        parent = {"name": "game", "owner": {"login": "maker"}}
        self.assertEqual(self.ask_github(may="ADMIN", project="player/my-game", parent=parent), ("maker/game", "player:live-puddle"))

    def test_an_older_gh_that_says_it_in_words(self):
        with self.assertRaisesRegex(keeping.NoAccount, "gh auth login"):
            self.ask_github(logged_in=None)

    def test_without_an_account(self):
        with self.assertRaisesRegex(keeping.NoAccount, "gh auth login"):
            self.ask_github(logged_in=False)
        self.assertFalse(self.has_branch("origin.git"))
        with self.assertRaises(keeping.NoAccount):
            keeping.open_pull_request(Checkout(self.project), "live-puddle", "", "")


if __name__ == "__main__":
    unittest.main()
