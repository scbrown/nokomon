"""The Windows part of the smoke run, as far as it can be checked without Windows, and
what its workflow may do."""
import re
import struct
import sys
import tempfile
import unittest
import zlib
from pathlib import Path

sys.path[:0] = [str(Path(__file__).parent / folder) for folder in ("tools", "play")]
import play_story  # noqa: E402
import smoke_build  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
WORKFLOW = (ROOT / ".github/workflows/windows-build.yml").read_text(encoding="utf-8")


class Pictures(unittest.TestCase):
    # Red and green above blue and white, as Windows gives them.
    PIXELS = bytes([0, 0, 255, 0, 0, 255, 0, 0, 255, 0, 0, 0, 255, 255, 255, 0])

    def test_a_png_has_the_colors_of_the_screen(self):
        picture = smoke_build.png(2, 2, self.PIXELS)
        self.assertTrue(picture.startswith(b"\x89PNG\r\n\x1a\n"))
        chunks, at = {}, 8
        while at < len(picture):
            size, kind = struct.unpack(">I4s", picture[at:at + 8])
            data = picture[at + 8:at + 8 + size]
            self.assertEqual(struct.unpack(">I", picture[at + 8 + size:at + 12 + size])[0], zlib.crc32(kind + data))
            chunks[kind] = data
            at += 12 + size
        self.assertEqual(struct.unpack(">IIBBBBB", chunks[b"IHDR"]), (2, 2, 8, 2, 0, 0, 0))
        rows = zlib.decompress(chunks[b"IDAT"])
        self.assertEqual(rows, bytes([0, 255, 0, 0, 0, 255, 0, 0, 0, 0, 255, 255, 255, 255]))

    def test_an_empty_window_has_one_color(self):
        self.assertEqual(smoke_build.colors(self.PIXELS), 4)
        self.assertEqual(smoke_build.colors(bytes(400)), 1)


class Log(unittest.TestCase):
    def test_drawing_without_opengl_is_no_fault(self):
        smoke_build.expect_clean_log([smoke_build.NO_OPENGL])
        smoke_build.expect_clean_log(["WARNING: Failed to get SDR white level for adapterId: 0x0000, id: 0"])
        with self.assertRaises(smoke_build.Failure):
            smoke_build.expect_clean_log(["WARNING: Your video card drivers are too old."])

    def test_every_key_of_the_run_is_known(self):
        for key in ("Return", "f", "d", "s", smoke_build.satchel_key()):
            self.assertIn(key, smoke_build.WindowsGame.SCAN_CODES)


class Workflow(unittest.TestCase):
    def test_it_only_reads(self):
        self.assertIn("\npermissions:\n  contents: read\n\n", WORKFLOW)
        self.assertEqual(WORKFLOW.count("permissions:"), 1)
        self.assertNotIn("secrets.", WORKFLOW)
        self.assertNotIn("pull_request", WORKFLOW)
        self.assertIn("timeout-minutes:", WORKFLOW)

    def test_actions_are_pinned(self):
        actions = re.findall(r"uses: (\S+)", WORKFLOW)
        self.assertTrue(actions)
        for action in actions:
            self.assertRegex(action, r"^actions/[a-z-]+@[0-9a-f]{40}$")

    def test_the_game_is_not_offered(self):
        """Only pictures, the report and the logs leave the runner, for a few days."""
        kept = []
        for part in WORKFLOW.split("          path: |\n")[1:]:
            paths = part.split("          if-no-files-found", 1)[0].splitlines()
            kept += [re.fullmatch(r" +\$\{\{ runner\.temp }}/(\S+)", path)[1] for path in paths]
        self.assertEqual(kept, ["smoke/*.png", "smoke/log.txt", "story/windows/*.png",
                                "story/report.md", "story/report.json", "story/log.txt"])
        self.assertEqual(WORKFLOW.count("upload-artifact@"), 2)
        self.assertEqual(re.findall(r"retention-days: (\d+)", WORKFLOW), ["3", "3"])

    def test_the_story_is_played_only_by_hand(self):
        choice, job = WORKFLOW.split("\n  windows-story:\n")
        self.assertNotIn("play_story.py", choice)
        self.assertTrue(job.startswith(
            "    if: github.event_name == 'workflow_dispatch' && inputs.play == 'the whole story'\n"))
        self.assertIn("options: [a moment, the whole story]\n        default: a moment\n", choice)


class Story(unittest.TestCase):
    """How play_story.py plays the Windows game, with a game that only answers."""

    class Game:
        def __init__(self, *lines, last=()):
            self.log, self.lines, self.last = [], lines, last

        def begin(self, _order):
            self.log += self.lines

        def is_running(self):
            return True

        def end(self, _save):
            self.log += self.last

    END = play_story.MARK + '{"end": "story", "seconds": 1, "save": "", "state": ""}'

    def play(self, *lines, last=()):
        with tempfile.TemporaryDirectory() as folder:
            run = play_story.Run("windows", Path(folder))
            run.play(self.Game(*lines, self.END, last=last), {"part": "story"})
        return run.problems

    def test_drawing_without_a_graphics_card_is_no_fault(self):
        self.assertEqual(self.play(smoke_build.NO_OPENGL, "WARNING: Failed to get SDR white level for adapterId: 0x0000, id: 0"), [])
        self.assertEqual(self.play("ERROR: no such file"), ["ERROR: no such file"])

    def test_what_goes_wrong_while_closing_counts(self):
        self.assertEqual(self.play(last=["ERROR: cannot save"]), ["ERROR: cannot save"])


if __name__ == "__main__":
    unittest.main()
