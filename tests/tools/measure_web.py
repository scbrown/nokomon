#!/usr/bin/env python3
"""Measure how much processor time the web build uses while it is played.

Usage: tests/tools/measure_web.py [--seconds N] [--scene NAME ...] [--size WxH ...] [--rounds N] [--json FILE]

Run scripts/build_game.sh web first. Each scene runs in its own headless Chrome
that draws without a graphics card, the way a small computer does. The figures are
processor seconds for each minute of play, from the kernel's account of every
Chrome process: `page` runs the game, `drawing` fills the pixels. `pictures` is how
often the game drew in a second. A slow computer draws fewer pictures, so what a scene
costs is best told by `ms for each picture`. With --rounds everything is measured so many
times in turn, and the figures are the medians; other work of the computer then meets all
scenes alike. Needs google-chrome (or CHROME) and /proc.
"""

import argparse
import json
import os
import statistics
import sys
import tempfile
import time
from pathlib import Path

import smoke_build
from smoke_build import BuildHandler, Failure, WebGame, wait_for

SCRIPT = Path(__file__).with_suffix(".gd")
MARK = "measure: "
SIZES = ("640x360", "1280x720")
# Day and seconds, see WorldClock.
DAY = (1, 200)
NIGHT = (2, 600)
NIGHT_RAIN = (3, 600)
FARMS = (-2580, 370)
# Where the player stands, what is done there, and when. Without a place: the start menu.
# The familiar glows in all of them, which is seen in the dark only.
SCENES = {
    "town": ((430, 500), None, DAY),
    "town-night-rain": ((430, 500), None, NIGHT_RAIN),
    "town-walking": ((430, 700), "walk", DAY),
    "town-walking-night-rain": ((430, 700), "walk", NIGHT_RAIN),
    "fernwood": ((1250, 620), None, DAY),
    "fernwood-night": ((1250, 620), None, NIGHT),
    "fernwood-walking": ((1250, 620), "walk", DAY),
    "fernwood-walking-night": ((1250, 620), "walk", NIGHT),
    "farms": (FARMS, None, DAY),
    "farms-night-rain": (FARMS, None, NIGHT_RAIN),
    "farms-walking": (FARMS, "walk", DAY),
    "farms-walking-night-rain": (FARMS, "walk", NIGHT_RAIN),
    "battle": ((1250, 620), "battle", DAY),
    "battle-night-rain": ((1250, 620), "battle", NIGHT_RAIN),
    "sanctuary": ((430, 500), "sanctuary", DAY),
    "sanctuary-night": ((430, 500), "sanctuary", NIGHT),
    "hollow": ((2100, 520), None, DAY),
    "start-menu": (None, None, DAY),
    "pause-menu": ((430, 500), "pause", DAY),
}
# These begin from inside the game, see measure_web.gd.
BEGUN_INSIDE = ("battle", "sanctuary")
# The words at the top of the world go away after six seconds.
SETTLE_SECONDS = 9
# Chrome tells itself that reading a picture back is slow.
DRIVER_NOTE = "GL Driver Message (OpenGL, Performance"
TICKS = os.sysconf("SC_CLK_TCK")


def processor_seconds(root):
    """Used so far by this process and all below it, by what they do."""
    parents, used, kinds = {}, {}, {}
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            fields = (entry / "stat").read_text().rsplit(")", 1)[1].split()
            command = (entry / "cmdline").read_bytes()
        except OSError:
            continue
        process = int(entry.name)
        parents[process] = int(fields[1])
        used[process] = (int(fields[11]) + int(fields[12])) / TICKS
        kinds[process] = "page" if b"--type=renderer" in command else "drawing" if b"--type=gpu-process" in command else "rest"
    total = {"page": 0.0, "drawing": 0.0, "rest": 0.0}
    for process in used:
        above = process
        while above in parents and above != root:
            above = parents[above]
        if above == root:
            total[kinds[process]] += used[process]
    return total


class MeasuredGame(WebGame):
    # Which sounds are heard is not measured here. A creature may call at the pitch of a tone.
    has_tones = True

    def __init__(self, work, scene):
        super().__init__(work)
        self.place, self.act, hour = SCENES[scene]
        place = self.place or (0, 0)
        begin = self.act if self.act in BEGUN_INSIDE else ""
        BuildHandler.added = {
            "override.cfg": f'[autoload]\nMeasure="*/{SCRIPT.name}"\n[measure]\n'
                            f'place=Vector2({place[0]}, {place[1]})\nhour=Vector2({hour[0]}, {hour[1]})\nbegin="{begin}"\n'.encode(),
            SCRIPT.name: SCRIPT.read_bytes(),
        }
        BuildHandler.pages = {"measure.html": (list(BuildHandler.added), [])}

    def _open(self):
        self._send("Page.navigate", url=self.url + "measure.html")
        wait_for("the game to start", lambda: any(MARK in line for line in self.log))

    def begin(self):
        self.start()
        if self.place:
            time.sleep(0.5)
            self.key("Return")
            time.sleep(SETTLE_SECONDS)
        if self.act == "pause":
            self.key("Escape")
        time.sleep(1)

    def measure(self, seconds):
        before, start, seen = processor_seconds(self.chrome.pid), time.monotonic(), len(self.log)
        while (left := start + seconds - time.monotonic()) > 0:
            if self.act == "walk":
                self.key("d", min(left, 1.5))
                self.key("a", min(max(left - 1.5, 0), 1.5))
            else:
                time.sleep(left)
        after, minutes = processor_seconds(self.chrome.pid), (time.monotonic() - start) / 60
        figures = {kind: (after[kind] - before[kind]) / minutes for kind in after}
        figures["all"] = sum(figures.values())
        notes = [json.loads(line.split(MARK, 1)[1]) for line in self.log[seen:] if MARK in line]
        if not notes:
            raise Failure("the game has told nothing:\n" + "\n".join(self.log[-8:]))
        for name in notes[0]:
            figures[name] = sum(note[name] for note in notes) / len(notes)
        # Of a scene that stands still nearly nothing is drawn, and this says nothing.
        figures["ms"] = 1000 * figures["all"] / 60 / figures["pictures"] if figures["pictures"] >= 1 else 0.0
        return figures


MeasuredGame.KEYS = {**WebGame.KEYS, "a": ("a", "KeyA", 65), "Escape": ("Escape", "Escape", 27)}


def measure(scene, size, seconds, pictures):
    smoke_build.SIZE = tuple(int(side) for side in size.split("x"))
    with tempfile.TemporaryDirectory(prefix="nokomon_measure_", ignore_cleanup_errors=True) as folder:
        game = MeasuredGame(Path(folder), scene)
        try:
            game.begin()
            figures = game.measure(seconds)
            smoke_build.expect_clean_log([line for line in game.log if DRIVER_NOTE not in line])
            if pictures:
                game.picture(pictures / f"{scene}-{size}.png")
            game.stop()
        finally:
            game.close()
    return figures


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--seconds", type=float, default=20)
    parser.add_argument("--scene", action="append", choices=SCENES)
    parser.add_argument("--size", action="append", metavar="WxH")
    parser.add_argument("--rounds", type=int, default=1)
    parser.add_argument("--json", type=Path, help="also write the figures here")
    parser.add_argument("--pictures", type=Path, help="a folder for one picture of each scene")
    options = parser.parse_args()
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    wanted = [(scene, size) for size in options.size or SIZES for scene in options.scene or SCENES]
    measured = {one: [] for one in wanted}
    for turn in range(options.rounds):
        for scene, size in wanted:
            print(f"round {turn + 1}: {scene}, {size}", file=sys.stderr, flush=True)
            measured[scene, size].append(measure(scene, size, options.seconds, options.pictures))
    rows = []
    print("| Scene | Size | Processor s per minute | page | drawing | Pictures per s | ms for each picture | Draw calls |")
    print("| --- | --- | --- | --- | --- | --- | --- | --- |")
    for (scene, size), rounds in measured.items():
        figures = {name: statistics.median(one[name] for one in rounds) for name in rounds[0]}
        rows.append({"scene": scene, "size": size, **figures, "rounds": rounds})
        print("| %s | %s | %.0f | %.0f | %.0f | %.0f | %s | %.0f |" % (
            scene, size, figures["all"], figures["page"], figures["drawing"], figures["pictures"],
            "%.0f" % figures["ms"] if figures["ms"] else "-", figures["draw_calls"]))
    if options.json:
        options.json.write_text(json.dumps(rows, indent=1) + "\n")


if __name__ == "__main__":
    try:
        main()
    except Failure as problem:
        sys.exit(f"measure_web: {problem}")
