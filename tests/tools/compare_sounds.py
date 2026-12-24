#!/usr/bin/env python3
"""Compare what two builds of the game play, because a test cannot listen.

Usage: tests/tools/compare_sounds.py BEFORE AFTER TARGET [NAME...]

BEFORE and AFTER are folders that hear_sounds.gd wrote from two builds. Writes
TARGET/differences.md, a table, and TARGET/spectra.png: the three sounds that differ
most, or else those named, before and after. Fails when one differs by more than an ear
might notice. Needs numpy and Pillow.
"""

import sys
from pathlib import Path

import numpy
from PIL import Image, ImageDraw

RATE = 44100
# Side by side, an ear notices a change of about 1 dB in loudness or in a part of the
# spectrum. Half of that is allowed for loudness, which is easier to notice.
MOST_LOUDNESS_DB = 0.5
MOST_BAND_DB = 1.0
# In thirds of an octave. What is weaker than this is not heard on any device: with the
# loudest sample as loud as a shout (90 dB), it is a whisper of nothing (0 dB).
BANDS = 1000 * 2 ** (numpy.arange(-13, 13) / 3)
SILENCE_DB = -90
SHOWN_HZ = 12000
CELL = (460, 220)


def bands(samples):
    power = 2 * numpy.abs(numpy.fft.rfft(samples)) ** 2 / len(samples) ** 2
    pitches = numpy.fft.rfftfreq(len(samples), 1 / RATE)
    edge = 2 ** (1 / 6)
    sums = [power[(pitches >= middle / edge) & (pitches < middle * edge)].sum() for middle in BANDS]
    return numpy.maximum(10 * numpy.log10(numpy.maximum(sums, 1e-20)), SILENCE_DB)


def loudness(samples):
    """For every twentieth of a second."""
    window = RATE // 20
    rows = samples[: len(samples) // window * window].reshape(-1, window)
    return numpy.maximum(10 * numpy.log10(numpy.maximum((rows ** 2).mean(axis=1), 1e-20)), SILENCE_DB)


def difference(before, after):
    """The greatest one of the samples, in loudness and in the spectrum."""
    if len(before) != len(after):
        return numpy.inf, numpy.inf, numpy.inf
    return (
        numpy.abs(before - after).max(),
        numpy.abs(loudness(before) - loudness(after)).max(initial=0),
        numpy.abs(bands(before) - bands(after)).max(),
    )


def picture(samples):
    """Time from left to right, pitch from below, light for loud."""
    size, (width, height) = 2048, CELL
    padded = numpy.pad(samples, size // 2)
    starts = numpy.linspace(0, len(padded) - size, width).astype(int)
    rows = int(SHOWN_HZ * size / RATE)
    levels = numpy.array([numpy.abs(numpy.fft.rfft(padded[at:at + size] * numpy.hanning(size)))[:rows] for at in starts])
    levels = 20 * numpy.log10(levels.T[::-1] / (size / 4) + 1e-9)
    light = numpy.clip((levels + 110) / 80, 0, 1)
    image = Image.fromarray((light * 255).astype("uint8")).resize(CELL)
    return Image.merge("RGB", [image.point(lambda v, c=c: int(23 + (c - 23) * v / 255)) for c in (240, 209, 120)])


def main():
    before, after, target = map(Path, sys.argv[1:4])
    target.mkdir(parents=True, exist_ok=True)
    old, new = (
        {path.relative_to(folder).with_suffix("").as_posix(): numpy.fromfile(path, "<f4").astype(float) for path in sorted(folder.rglob("*.f32"))}
        for folder in (before, after)
    )
    both = sorted(old.keys() & new.keys())
    found = {name: difference(old[name], new[name]) for name in both}
    lines = ["| Sound | Seconds played | Greatest step between the samples | Loudness of any 50 ms, dB | Any third of an octave, dB |", "| --- | --- | --- | --- | --- |"]
    lines += ["| %s | %.2f | %g | %.2f | %.2f |" % (name, len(old[name]) / RATE, *found[name]) for name in both]
    (target / "differences.md").write_text(
        "# What two builds play\n\nWritten by `tests/tools/compare_sounds.py`. Allowed: %.1f dB and %.1f dB.\n\n" % (MOST_LOUDNESS_DB, MOST_BAND_DB)
        + "\n".join(lines) + "\n"
    )
    shown = sys.argv[4:] or sorted(both, key=lambda name: -max(found[name][1:]))[:3]
    sheet = Image.new("RGB", (2 * CELL[0] + 36, (CELL[1] + 32) * len(shown) + 32), "#101816")
    draw = ImageDraw.Draw(sheet)
    draw.text((12, 8), f"Before on the left, after on the right. 0 to {SHOWN_HZ} Hz from below, a line every 3000 Hz", "#f0e2bd")
    for row, name in enumerate(shown):
        y = 32 + row * (CELL[1] + 32)
        draw.text((12, y), name, "#f0e2bd")
        for column, samples in enumerate((old[name], new[name])):
            x = 12 + column * (CELL[0] + 12)
            sheet.paste(picture(samples), (x, y + 16))
            for hertz in range(3000, SHOWN_HZ, 3000):
                at = y + 16 + CELL[1] - hertz * CELL[1] // SHOWN_HZ
                draw.line((x, at, x + CELL[0], at), "#3f5f58")
    sheet.save(target / "spectra.png")
    only = sorted(old.keys() ^ new.keys())
    bad = [name for name in both if found[name][1] > MOST_LOUDNESS_DB or found[name][2] > MOST_BAND_DB]
    same = sum(value[0] == 0 for value in found.values())
    print(f"{len(both)} sounds in both, {same} of them the same in every sample; in one only: {only}; too different: {bad}")
    return int(bool(bad) or not both)


if __name__ == "__main__":
    sys.exit(main())
