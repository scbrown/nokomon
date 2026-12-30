#!/usr/bin/env python3
"""tools/replay/nokomon-replay hands Godot every path whole, whatever is in its name.

A stand-in for Godot writes down the words it was started with, so no engine and no window
starts here. Every path has spaces and wildcards in it, and files that the wildcards would
match lie beside them. tests/test_replay.gd plays real reports again.

    python3 tests/test_replay_launcher.py
"""
from pathlib import Path
import os
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
LAUNCHER = "tools/replay/nokomon-replay"
# Each start adds the number of its words, then the words, each ended by a NUL.
GODOT = """#!/usr/bin/env bash
printf '%s\\0' "$#" "$@" >> "$RECORD"
exit "$STATUS"
"""


class ReplayLauncher(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory(prefix="replay * [ab]? ")
        self.addCleanup(work.cleanup)
        self.work = Path(work.name).resolve()
        self.checkout = self.work / "check out * [ab]?"
        (self.checkout / ".godot/imported").mkdir(parents=True)
        (self.checkout / LAUNCHER).parent.mkdir(parents=True)
        shutil.copy(ROOT / LAUNCHER, self.checkout / LAUNCHER)
        self.godot = self.work / "godot * [ab]?"
        self.godot.write_text(GODOT)
        self.godot.chmod(0o755)
        self.record = self.work / "record"
        # The launcher starts here, outside the checkout, with paths relative to this folder.
        self.outside = self.work / "outside * [ab]?"
        self.reports = self.outside / "reports * [ab]?"
        self.reports.mkdir(parents=True)
        self.report = self.reports / "bug * [12]?.json"
        self.report.write_text("{}\n")
        for folder in (self.outside, self.reports):
            for name in ("a1", "b2", "1x.json", "2x"):
                (folder / name).write_text("a wildcard must not find this\n")

    def replay(self, *words, status=0):
        """Run the launcher; the words of every start of Godot are in self.starts."""
        self.record.unlink(missing_ok=True)
        env = os.environ | {"GODOT": str(self.godot), "RECORD": str(self.record), "STATUS": str(status)}
        done = subprocess.run(
            [str(self.checkout / LAUNCHER), *words], cwd=self.outside, env=env,
            stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=60)
        self.assertEqual(done.returncode, status, done.stdout + done.stderr)
        left = self.record.read_text().split("\0")[:-1] if self.record.exists() else []
        self.starts = []
        while left:
            count = int(left.pop(0))
            self.starts.append(left[:count])
            left = left[count:]

    def expected(self, out, window=False):
        return [
            *([] if window else ["--headless"]), "--fixed-fps", "60", "--path", str(self.checkout),
            "--script", str(self.checkout / "tools/replay/replay.gd"), "--", str(self.report), str(out)]

    def relative_report(self):
        return str(self.report.relative_to(self.outside))

    def test_the_results_go_beside_the_report(self):
        out = self.reports / "bug * [12]?-replay"
        for word in (self.relative_report(), str(self.report)):
            with self.subTest(word=word):
                before = set(self.outside.rglob("*"))
                self.replay(word)
                self.assertEqual(self.starts, [self.expected(out)])
                self.assertEqual(set(self.outside.rglob("*")) - before, {out})
                out.rmdir()

    def test_the_results_go_into_the_folder_that_was_named(self):
        named = "results * [ab]?/deep er * [12]?"
        out = self.outside / named
        for word in (named, str(out)):
            with self.subTest(word=word):
                before = set(self.outside.rglob("*"))
                self.replay(self.relative_report(), word)
                self.assertEqual(self.starts, [self.expected(out)])
                self.assertEqual(set(self.outside.rglob("*")) - before, {out.parent, out})
                shutil.rmtree(out.parent)

    def test_window_leaves_headless_out_wherever_it_stands(self):
        report, named = self.relative_report(), "results * [ab]?"
        beside = self.reports / "bug * [12]?-replay"
        for words, out in (
            (["--window", report], beside),
            ([report, "--window"], beside),
            ([report, "--window", named], self.outside / named),
            ([report, named, "--window"], self.outside / named),
        ):
            with self.subTest(words=words):
                self.replay(*words)
                self.assertEqual(self.starts, [self.expected(out, window=True)])

    def test_a_failed_replay_fails_with_the_same_status(self):
        out = self.reports / "bug * [12]?-replay"
        for status in (1, 37):
            for words in ([], ["--window"]):
                with self.subTest(status=status, words=words):
                    self.replay(self.relative_report(), *words, status=status)
                    self.assertEqual(self.starts, [self.expected(out, window=bool(words))])


if __name__ == "__main__":
    unittest.main()
