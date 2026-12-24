"""What the smoke run lets pass: the clock goes on between two saves, and one note of the browser."""
import copy
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent / "tools"))
import smoke_build  # noqa: E402

FIRST = {"world": {"familiar_name": "Wick", "clock_day": 1, "clock_seconds": 4}, "player": {"position": [612.0, 460.0]}}


class CompareSaves(unittest.TestCase):
    def after(self, seconds=4, **world):
        second = copy.deepcopy(FIRST)
        second["world"].update(clock_seconds=seconds, **world)
        return second

    def test_the_clock_may_go_on(self):
        for seconds in [4, 6, 4 + smoke_build.CLOCK_SECONDS]:
            self.assertFalse(smoke_build.difference(FIRST, self.after(seconds)))

    def test_the_clock_never_goes_back_or_far(self):
        for seconds in [0, 3, 5 + smoke_build.CLOCK_SECONDS]:
            self.assertIn("clock", smoke_build.difference(FIRST, self.after(seconds)))

    def test_nothing_else_may_change(self):
        self.assertTrue(smoke_build.difference(FIRST, self.after(6, clock_day=2)))
        self.assertTrue(smoke_build.difference(FIRST, self.after(6, familiar_name="")))
        moved = self.after(6)
        moved["player"]["position"][0] += 1
        self.assertTrue(smoke_build.difference(FIRST, moved))
        self.assertEqual(FIRST["world"]["clock_seconds"], 4)

    def test_only_the_note_about_a_slow_read_may_be_in_the_log(self):
        note = "WARNING: [.WebGL-0x1]GL Driver Message (OpenGL, Performance, GL_CLOSE_PATH_NV, High): "
        smoke_build.expect_clean_log(["Godot Engine", note + "GPU stall due to ReadPixels http://127.0.0.1/"])
        for problem in [note + "something else", "WARNING: a leak", "ERROR: no texture"]:
            with self.assertRaises(smoke_build.Failure):
                smoke_build.expect_clean_log([problem])


if __name__ == "__main__":
    unittest.main()
