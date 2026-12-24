#!/usr/bin/env python3
"""Show the sounds of the newer pieces, because a test cannot listen.

Usage: tests/tools/measure_new_sounds.py [FOLDER]

Writes FOLDER/waves.png, the wave form of each with its loudness, and FOLDER/table.md:
which event had which sound before, which it has now, how long and how loud that is, and
which of all sounds is most like it. EVENTS is written by hand. Needs numpy and Pillow.
"""

import sys
from pathlib import Path

import numpy
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
sys.path.insert(0, str(ROOT / "tests/tools"))
sys.dont_write_bytecode = True
import make_sounds
from measure_sounds import decibels, read

FOLDER = ROOT / "design/verification/new-sounds"
# What happens, what was heard then, and what is heard now.
EVENTS = [
    ("The dog gets up to come along, or to meet whoever came back for it", "nothing", "world/dog_bark"),
    ("The dog has its nose under something beside the player, or smells at their hand", "nothing", "world/dog_sniff"),
    ("The dog lies down for the night", "nothing", "world/dog_sigh"),
    ("Somebody who once was begins to be seen", "`world/herd` at 0.72, only the first time", "world/spirit_comes"),
    ("They go away again", "nothing", "world/spirit_goes"),
    ("The moss comes up and carries", "nothing", "world/moss_bears"),
    ("The moss lets go", "nothing", "world/moss_sinks"),
    ("The seventh stone is laid", "`world/landmark` at 0.75", "world/stone_laid"),
    ("The boulder or the stone in the ditch rolls", "`world/snag` at 0.7", "world/push_moves"),
    ("Somebody pushes something heavy and it does not move", "nothing", "world/push_holds"),
    ("The dead tree falls", "`world/snag` at 0.7", "world/tree_falls"),
    ("The log comes apart", "`world/snag` at 0.7", "world/log_breaks"),
    ("Lesson: Antlermoth lowers its crown, stand still", "nothing", "world/crown_down"),
    ("Lesson: it lifts its crown, take a step", "nothing", "world/crown_up"),
    ("An old one asks and waits for a picture", "nothing", "world/old_asks"),
    ("An old one has understood the answer, the year or the row", "nothing", "world/old_answers"),
    ("The old row sets out behind the player", "`calls/drovewyrm`", "world/row_comes"),
    ("The familiar jumps, and the wind has it", "`strikes/air` at 1.3", "world/glide_carries"),
    ("The familiar jumps, and nothing carries", "`strikes/air` at 1.3", "world/glide_drops"),
    ("The player steps on the line over a gap", "nothing", "world/line_holds"),
]
BANDS = 14
PARTS = 8
CELL = (400, 118)
COLUMNS = 3
PAPER, INK, FAINT, WAVE = "#f4ecd8", "#2d2a26", "#cdbf9f", "#3f6f63"


def loudest(rate, samples):
    """The loudest twentieth of a second."""
    window = rate // 20
    starts = range(0, max(1, len(samples) - window), window // 2)
    return max(numpy.sqrt(numpy.mean(samples[at:at + window] ** 2)) for at in starts)


def shape(rate, samples):
    """What an ear would tell sounds apart by: how much of each pitch there is in each
    eighth of it, in dB off its loudest, and how long it is."""
    edges = numpy.geomspace(60, 5000, BANDS + 1)
    rows = []
    for part in numpy.array_split(samples, PARTS):
        power = numpy.abs(numpy.fft.rfft(part * numpy.hanning(len(part)), 8192)) ** 2
        pitches = numpy.fft.rfftfreq(8192, 1 / rate)
        rows.append([power[(pitches >= low) & (pitches < high)].mean() for low, high in zip(edges, edges[1:])])
    levels = 10 * numpy.log10(numpy.array(rows) + 1e-12)
    return numpy.maximum(levels - levels.max(), -40.0), len(samples) / rate


def distance(one, other):
    """Average difference in dB, and 6 dB for each doubling of the length."""
    return float(numpy.abs(one[0] - other[0]).mean() + 6 * abs(numpy.log2(one[1] / other[1])))


def draw_waves(sounds):
    """All on one scale of time and of loudness, so that they can be compared."""
    rows = -(-len(EVENTS) // COLUMNS)
    picture = Image.new("RGB", (COLUMNS * CELL[0], rows * CELL[1] + 24), PAPER)
    pen = ImageDraw.Draw(picture)
    longest = max(len(sounds[name][1]) / sounds[name][0] for _event, _before, name in EVENTS)
    highest = max(numpy.abs(sounds[name][1]).max() for _event, _before, name in EVENTS)
    second = (CELL[0] - 24) / longest
    for index, (_event, _before, name) in enumerate(EVENTS):
        left, top = index % COLUMNS * CELL[0] + 12, index // COLUMNS * CELL[1] + 6
        rate, samples = sounds[name]
        middle, half = top + 66, 42
        pen.text((left, top), f"{name[6:]}   {len(samples) / rate:.2f} s   {decibels(loudest(rate, samples)):.0f} dB", INK)
        pen.line((left, middle, left + CELL[0] - 24, middle), FAINT)
        for tenth in range(int(longest * 10) + 1):
            x = left + tenth * second / 10
            pen.line((x, middle + half, x, middle + half + (5 if tenth % 5 == 0 else 2)), FAINT)
        for x in range(int(len(samples) / rate * second)):
            piece = samples[int(x / second * rate):int((x + 1) / second * rate) + 1]
            pen.line((left + x, middle - piece.max() / highest * half, left + x, middle - piece.min() / highest * half), WAVE)
    pen.text((12, rows * CELL[1] + 6), f"All on one scale. A short mark is 0.1 s, a long one 0.5 s; the full height is {decibels(highest):.0f} dB.", INK)
    return picture


def table(sounds):
    shapes = {name: shape(*sounds[name]) for name in sounds}
    lines = [
        "# Which event has which sound", "",
        "Written by `tests/tools/measure_new_sounds.py`. Loudness is that of the loudest 50 ms, in dB",
        "below full scale. \"At 0.7\" means played at that share of its pitch. The last column is the one",
        "of all short sounds that is most like it, and how unlike that still is: the average difference in",
        "dB over pitch and time, and 6 dB for each doubling of the length.", "",
        "| Event | Sound before | Sound now | Seconds | Loudness dB | Most like |", "| --- | --- | --- | --- | --- | --- |",
    ]
    for event, before, name in EVENTS:
        rate, samples = sounds[name]
        far, like = min((distance(shapes[name], shapes[other]), other) for other in sounds if other != name)
        lines.append(f"| {event} | {before} | `{name}` | {len(samples) / rate:.2f} | {decibels(loudest(rate, samples)):.1f} | `{like}`, {far:.1f} |")
    return "\n".join(lines) + "\n"


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else FOLDER
    folder.mkdir(parents=True, exist_ok=True)
    short = [name for name in make_sounds.SOUNDS if not name.startswith(make_sounds.PACKED)]
    sounds = {name: read(make_sounds.path_of(name)) for name in short}
    draw_waves(sounds).save(folder / "waves.png", optimize=True)
    (folder / "table.md").write_text(table(sounds), encoding="utf-8")


if __name__ == "__main__":
    main()
