#!/usr/bin/env python3
"""The parts of the tests together are exactly all test files, each once."""
from collections import Counter
from pathlib import Path
import os
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import test_parts  # noqa: E402

WORKFLOW = ROOT / ".github/workflows/godot-tests.yml"


class Parts(unittest.TestCase):
    def test_every_file_is_in_exactly_one_part(self):
        files = test_parts.test_files()
        self.assertGreater(len(files), 100)
        durations = test_parts.read_durations()
        for count in range(1, 13):
            parts = test_parts.parts(files, durations, count)
            self.assertEqual(len(parts), count)
            seen = Counter(name for part in parts for name in part)
            self.assertEqual(sorted(seen), files, f"{count} parts")
            self.assertEqual(set(seen.values()), {1}, f"{count} parts")

    def test_the_command_gives_the_same_parts(self):
        files = test_parts.test_files()
        for count in (1, 6):
            listed = []
            for index in range(1, count + 1):
                out = subprocess.run(
                    [sys.executable, str(ROOT / "scripts/test_parts.py"), "part", f"{index}/{count}"],
                    capture_output=True, text=True, check=True,
                ).stdout.split()
                listed += out
            self.assertEqual(sorted(listed), files)
            self.assertEqual(len(listed), len(files))

    def test_a_part_starts_with_its_longest_file(self):
        files = test_parts.test_files()
        durations = test_parts.read_durations()
        weights = test_parts.weights(files, durations)
        for part in test_parts.parts(files, durations, 8):
            self.assertEqual([weights[n] for n in part], sorted((weights[n] for n in part), reverse=True))

    def test_a_new_file_finds_a_part(self):
        files = test_parts.test_files() + ["tests/test_zz_new.gd", "tests/test_zz_new.py"]
        parts = test_parts.parts(files, test_parts.read_durations(), 6)
        self.assertEqual(sorted(name for part in parts for name in part), sorted(files))

    def test_parts_are_even(self):
        files = test_parts.test_files()
        weights = test_parts.weights(files, test_parts.read_durations())
        loads = [sum(weights[n] for n in part) for part in test_parts.parts(files, test_parts.read_durations(), 6)]
        self.assertLessEqual(max(loads) - min(loads), max(weights.values()) + 0.01, loads)

    def test_a_wrong_part_is_refused(self):
        for text in ("0/6", "7/6", "2", "a/b", "1/0"):
            with self.assertRaises(ValueError, msg=text):
                test_parts.parse_part(text)
        self.assertEqual(test_parts.parse_part("2/6"), (2, 6))

    def test_a_part_without_a_value_is_refused_before_godot(self):
        script = ROOT / "scripts/run_godot_tests.sh"
        env = {**os.environ, "GODOT": "no-such-godot-for-this-test"}
        for args in (["--part"], ["--part", ""], ["--part", "--next"]):
            with self.subTest(args=args):
                run = subprocess.run(["bash", str(script), *args], capture_output=True, text=True, env=env, timeout=60)
                self.assertEqual(run.returncode, 2)
                self.assertIn("2/8", run.stderr)
                self.assertNotIn("Godot executable not found", run.stderr)
                self.assertEqual(run.stdout, "")

    def test_without_a_part_every_file_runs(self):
        script = ROOT / "scripts/run_godot_tests.sh"
        env = {**os.environ, "GODOT": "no-such-godot-for-this-test"}
        run = subprocess.run(["bash", str(script)], capture_output=True, text=True, env=env, timeout=60)
        self.assertEqual(run.returncode, 2)
        self.assertIn("Godot executable not found", run.stderr)

    def test_the_last_check_is_red_unless_every_part_is_green(self):
        text = WORKFLOW.read_text()
        self.assertIn("  godot-tests:\n", text)
        self.assertIn("needs: part", text)
        self.assertIn("if: always()", text)
        self.assertIn("needs.part.result", text)


if __name__ == "__main__":
    unittest.main()
