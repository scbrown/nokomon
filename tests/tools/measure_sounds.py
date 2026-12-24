#!/usr/bin/env python3
"""Measure every sound in assets/sound/, because a test cannot listen.

Usage: tests/tools/measure_sounds.py FOLDER

Writes FOLDER/measurements.md, a table, and FOLDER/calls.png, the spectra of all
calls beside each other. Needs numpy and Pillow.
"""

import sys
import wave
from pathlib import Path

import numpy
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
import make_sounds

SOUND = ROOT / "assets/sound"
FIRST_FORMS = {"kilnvole": "cindervole", "mirewarden": "brackenewt", "mossbarrow": "mossling", "levinback": "sparchin", "ringram": "lambcap"}
SHOWN_HZ = 3000
SHOWN_SECONDS = 1.4
CELL = (250, 240)


def read(path):
    if path.suffix == ".tres":
        rate, samples = make_sounds.unpacked(make_sounds.data_of(path))
        return rate, numpy.array(samples) / 32768
    with wave.open(str(path)) as file:
        data = file.readframes(file.getnframes())
        return file.getframerate(), numpy.frombuffer(data, "<i2") / 32768


def decibels(value):
    return 20 * numpy.log10(max(value, 1e-6))


def spectrum(rate, samples):
    power = numpy.abs(numpy.fft.rfft(samples * numpy.hanning(len(samples)))) ** 2
    return numpy.fft.rfftfreq(len(samples), 1 / rate), power


def share_above(rate, samples, limit):
    pitches, power = spectrum(rate, samples)
    return power[pitches > limit].sum() / power.sum()


def seam(samples):
    """The step from the last sample to the first, and the 99th percentile of all steps."""
    return abs(samples[0] - samples[-1]), numpy.percentile(numpy.abs(numpy.diff(samples)), 99)


def measure(path):
    rate, samples = read(path)
    window = rate // 20
    loud = max(numpy.sqrt(numpy.mean(samples[at:at + window] ** 2)) for at in range(0, len(samples) - window, window // 2))
    pitches, power = spectrum(rate, samples)
    line = [
        path.relative_to(SOUND).with_suffix("").as_posix(), "%.2f" % (len(samples) / rate), str(path.stat().st_size // 1000),
        "%.1f" % decibels(numpy.abs(samples).max()), "%.1f" % decibels(loud), "%.1f" % decibels(numpy.sqrt(numpy.mean(samples ** 2))),
        "%.0f" % ((pitches * power).sum() / power.sum()), "%.1f %%" % (100 * share_above(rate, samples, 2500)),
    ]
    if path.parent.name == "places":
        step, usual = seam(samples)
        line.append("%.4f / %.4f" % (step, usual))
    else:
        line.append("%.4f / %.4f" % (abs(samples[0]), abs(samples[-1])))
    return line


def picture(path):
    """Time from left to right, pitch from below, light for loud."""
    rate, samples = read(path)
    samples = numpy.pad(samples, (512, int(SHOWN_SECONDS * rate)))
    size, width, height = 1024, *CELL
    rows = int(SHOWN_HZ * size / rate)
    columns = []
    for x in range(width):
        at = int(x / width * SHOWN_SECONDS * rate)
        columns.append(numpy.abs(numpy.fft.rfft(samples[at:at + size] * numpy.hanning(size)))[:rows])
    levels = 20 * numpy.log10(numpy.array(columns).T[::-1] + 1e-4)
    light = numpy.clip((levels - levels.max() + 50) / 50, 0, 1)
    image = Image.fromarray((light * 255).astype("uint8")).resize((width, height))
    return Image.merge("RGB", [image.point(lambda v, c=c: int(23 + (c - 23) * v / 255)) for c in (240, 209, 120)])


def draw_calls(target):
    paths = sorted((SOUND / "calls").glob("*.wav"))
    # A first form and what it becomes stand side by side.
    order = [name for first in ("mossling", "cindervole", "brackenewt", "sparchin", "lambcap") for name in (first, *(k for k, v in FIRST_FORMS.items() if v == first))]
    order += [path.stem for path in paths if path.stem not in order]
    columns = 5
    lines = -(-len(order) // columns)
    sheet = Image.new("RGB", ((CELL[0] + 12) * columns + 12, (CELL[1] + 40) * lines + 34), "#101816")
    draw = ImageDraw.Draw(sheet)
    draw.text((12, 10), f"Each box: {SHOWN_SECONDS} s from left to right, 0 to {SHOWN_HZ} Hz from below, a line every 1000 Hz", "#f0e2bd")
    for index, name in enumerate(order):
        x, y = 12 + index % columns * (CELL[0] + 12), 34 + index // columns * (CELL[1] + 40)
        first = FIRST_FORMS.get(name)
        draw.text((x, y + 4), name + (f" (grown {first})" if first else ""), "#f0e2bd")
        sheet.paste(picture(SOUND / "calls" / f"{name}.wav"), (x, y + 22))
        for hertz in range(1000, SHOWN_HZ, 1000):
            at = y + 22 + CELL[1] - hertz * CELL[1] // SHOWN_HZ
            draw.line((x, at, x + CELL[0], at), "#3f5f58")
    sheet.save(target)


def main():
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)
    lines = [measure(path) for path in sorted(make_sounds.path_of(name) for name in make_sounds.SOUNDS)]
    heading = [
        "Sound", "Seconds", "kB", "Peak dB", "Loudest 50 ms dB", "Average dB", "Middle of the spectrum Hz", "Above 2500 Hz",
        "Loops: step at the seam / 99 % of all steps. Others: first / last sample",
    ]
    table = ["| " + " | ".join(row) + " |" for row in [heading, ["---"] * len(heading), *lines]]
    (target / "measurements.md").write_text(
        "# Measured sounds\n\nWritten by `tests/tools/measure_sounds.py`. Levels are in dB below full scale.\n\n" + "\n".join(table) + "\n"
    )
    print("\n".join(table))
    draw_calls(target / "calls.png")


if __name__ == "__main__":
    main()
