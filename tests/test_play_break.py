"""--break of the story player (standard library only, no Godot): a name that is no step ends
with an error before anything is built or played, and the error names the steps."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
PLAYER = ROOT / "tests/play/play_story.py"
sys.path.insert(0, str(PLAYER.parent))
import play_story  # noqa: E402


class Break(unittest.TestCase):
    def test_the_steps_of_every_way_are_known(self):
        names = play_story.step_names()
        # Of the whole story, the middle where it is closed, the old path, the restart and the farms.
        for name in ("heal", "walk_on", "reopened", "through_save", "lane_work", "kept", "kept_around", "farm_folk"):
            self.assertIn(name, names)
        self.assertGreater(len(names), 100)

    def test_a_name_that_is_no_step_ends_before_the_play(self):
        with tempfile.TemporaryDirectory() as folder:
            report = Path(folder) / "report"
            # Without --no-build it would build first: the error has to come before that.
            done = subprocess.run([sys.executable, str(PLAYER), "linux", "--report", str(report), "--break", "heall"],
                                  capture_output=True, text=True, timeout=60)
            self.assertEqual(done.returncode, 2, done.stdout + done.stderr)
            self.assertIn("--break heall is no step", done.stderr)
            self.assertIn("heal, hollow", done.stderr)
            self.assertNotIn("PASS", done.stdout)
            self.assertNotIn("FAIL", done.stdout)
            self.assertFalse(report.exists())


if __name__ == "__main__":
    unittest.main()
