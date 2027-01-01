#!/usr/bin/env python3
"""tools/replay/nokomon-replay never makes a replay that failed look like one that worked.

What it refuses by itself ends with 2, says why, and neither starts Godot nor makes a file.
What Godot ends with comes back unchanged. A stand-in for Godot writes down its starts, so no
engine and no window starts here. tests/test_replay.gd plays real reports again.

    python3 tests/test_replay_launcher_failures.py
"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = "tools/replay/nokomon-replay"
USAGE = "Usage: tools/replay/nokomon-replay REPORT.json [OUT_FOLDER] [--window | --check-only]"
# Every start is one line of the record. The import and the replay end with a status of their own.
GODOT = """#!/usr/bin/env bash
echo "$*" >> "$RECORD"
case " $* " in
*" --import "*)
	echo "words of the import" | tee /dev/stderr
	exit "$IMPORT_STATUS"
	;;
esac
echo "words of the replay"
echo "errors of the replay" >&2
exit "$REPLAY_STATUS"
"""
# All that the launcher and the stand-in call, for a PATH that surely has no godot.
NEEDED = ("bash", "basename", "dirname", "env", "mkdir", "sed", "tee", "timeout")


class ReplayLauncherFailures(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory(prefix="replay-failures-")
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        self.checkout = self.work / "checkout"
        self.imported = self.checkout / ".godot/imported"
        self.imported.mkdir(parents=True)
        (self.checkout / LAUNCHER).parent.mkdir(parents=True)
        shutil.copy(ROOT / LAUNCHER, self.checkout / LAUNCHER)
        self.programs = self.work / "programs"
        self.programs.mkdir()
        for name in NEEDED:
            (self.programs / name).symlink_to(shutil.which(name))
        self.godot = self.work / "stand-in"
        self.godot.write_text(GODOT)
        self.godot.chmod(0o755)
        self.record = self.work / "record"
        self.reports = self.work / "reports"
        self.reports.mkdir()
        (self.reports / "report.json").write_text("{}\n")

    def launch(self, *words, godot=None, import_status=0, replay_status=0):
        """Run the launcher in the folder of the report; godot="" leaves GODOT unset."""
        self.record.unlink(missing_ok=True)
        env = {name: value for name, value in os.environ.items() if name != "GODOT"}
        env |= {"PATH": str(self.programs), "RECORD": str(self.record),
                "IMPORT_STATUS": str(import_status), "REPLAY_STATUS": str(replay_status)}
        if godot != "":
            env["GODOT"] = str(godot or self.godot)
        done = subprocess.run(
            [str(self.checkout / LAUNCHER), *words], cwd=self.reports, env=env,
            stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
        self.starts = self.record.read_text().splitlines() if self.record.exists() else []
        return done

    def files(self):
        return sorted(str(path.relative_to(self.work)) for path in self.work.rglob("*"))

    def assert_refused(self, *words, says, **how):
        """It ends with 2, says why on stderr alone, starts nothing and makes nothing."""
        before = self.files()
        done = self.launch(*words, **how)
        self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
        self.assertEqual(done.stdout, "")
        self.assertEqual(done.stderr.splitlines(), [says])
        self.assertEqual(self.starts, [])
        self.assertEqual(self.files(), before)

    def test_a_missing_report_is_refused(self):
        shutil.rmtree(self.imported)  # an import would be a start too
        (self.reports / "folder.json").mkdir()
        for words in (["none.json"], ["none.json", "out"], ["none.json", "--window"], ["folder.json"]):
            with self.subTest(words=words):
                self.assert_refused(*words, says=f"No such report: {words[0]}")

    def test_a_wrong_number_of_words_is_refused(self):
        shutil.rmtree(self.imported)
        for words in ([], ["--window"], ["report.json", "out", "more"], ["report.json", "--window", "out", "more"]):
            with self.subTest(words=words):
                self.assert_refused(*words, says=USAGE)

    def test_the_replay_itself_says_the_same_usage(self):
        self.assertIn(f'print("{USAGE}")', (ROOT / "tools/replay/replay.gd").read_text(encoding="utf-8"))

    def test_window_and_check_only_together_are_refused(self):
        shutil.rmtree(self.imported)
        for words in (["report.json", "--window", "--check-only"], ["--check-only", "report.json", "out", "--window"]):
            with self.subTest(words=words):
                self.assert_refused(*words, says=USAGE)

    def test_check_only_ends_as_the_check_ends(self):
        # The check ends with 0 for a good report and with 2 for a broken one.
        for status in (0, 2):
            for words in (["report.json", "--check-only"], ["--check-only", "report.json"]):
                with self.subTest(status=status, words=words):
                    done = self.launch(*words, replay_status=status)
                    self.assertEqual(done.returncode, status, done.stdout + done.stderr)
                    self.assertEqual(len(self.starts), 1, self.starts)
                    self.assertIn("--headless", self.starts[0].split())
                    self.assertEqual(self.starts[0].split()[-1], "--check-only")

    def test_a_missing_godot_is_named_with_what_to_do(self):
        shutil.rmtree(self.imported)
        not_a_program = self.work / "not-a-program"
        not_a_program.write_text(GODOT)
        not_a_program.chmod(0o644)
        for godot, named in ((self.work / "nowhere", self.work / "nowhere"), (not_a_program, not_a_program), ("", "godot")):
            with self.subTest(godot=str(godot)):
                self.assert_refused(
                    "report.json", godot=godot,
                    says=f"Godot not found: {named}. Set GODOT to the Godot 4.7 executable.")

    def test_a_failed_replay_after_an_import_keeps_its_status(self):
        shutil.rmtree(self.imported)
        for import_status, replay_status in ((0, 37), (41, 37), (41, 0)):
            with self.subTest(import_status=import_status, replay_status=replay_status):
                done = self.launch("report.json", import_status=import_status, replay_status=replay_status)
                self.assertEqual(done.returncode, replay_status, done.stdout + done.stderr)
                self.assertEqual(len(self.starts), 2, self.starts)
                self.assertIn("--import", self.starts[0].split())
                self.assertIn("--headless", self.starts[1].split())
                self.assertIn("--script", self.starts[1].split())
                # What the replay says is not lost, nor mixed with the import.
                self.assertEqual(done.stdout, "words of the replay\n")
                self.assertEqual(done.stderr, "errors of the replay\n")

    def test_help_needs_no_report_and_no_godot(self):
        before = self.files()
        for words in (["--help"], ["-h"], ["report.json", "--help"]):
            with self.subTest(words=words):
                done = self.launch(*words, godot=self.work / "nowhere")
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertIn(USAGE, done.stdout.splitlines())
                self.assertIn("GODOT=", done.stdout)
                self.assertEqual(done.stderr, "")
                self.assertEqual(self.starts, [])
                self.assertEqual(self.files(), before)

    def test_a_replay_that_works_ends_with_0(self):
        # The same fixture as above, so that the refusals are not the fixture's own.
        (self.programs / "godot").symlink_to(self.godot)
        for godot in (self.godot, ""):
            with self.subTest(godot=str(godot)):
                done = self.launch("report.json", godot=godot)
                self.assertEqual(done.returncode, 0, done.stderr)
                self.assertEqual(done.stdout, "words of the replay\n")
                self.assertEqual(len(self.starts), 1, self.starts)
                self.assertTrue((self.reports / "report-replay").is_dir())


if __name__ == "__main__":
    unittest.main()
