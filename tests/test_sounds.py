"""The sound files: made by their script, never clipped, loops without a click
(standard library only)."""
import array
import importlib.util
import math
from pathlib import Path
import sys
import unittest
import wave

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("make_sounds", ROOT / "scripts/make_sounds.py")
make_sounds = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(make_sounds)

EVOLVED = {"kilnvole": "cindervole", "mirewarden": "brackenewt", "mossbarrow": "mossling", "levinback": "sparchin", "ringram": "lambcap"}


def read(name):
    with wave.open(str(make_sounds.FOLDER / f"{name}.wav")) as file:
        assert file.getsampwidth() == 2 and file.getnchannels() == 1
        samples = array.array("h", file.readframes(file.getnframes()))
        if sys.byteorder == "big":
            samples.byteswap()
        return file.getframerate(), samples


def average(samples):
    return math.sqrt(sum(value * value for value in samples) / len(samples))


def strength(name, pitch):
    """How much of this pitch a sound has (Goertzel)."""
    rate, samples = read(name)
    turn = 2 * math.cos(math.tau * pitch / rate)
    one = two = 0.0
    for value in samples:
        one, two = value + turn * one - two, one
    return math.sqrt(max(0.0, one * one + two * two - turn * one * two)) / len(samples)


class SoundTests(unittest.TestCase):
    def test_every_file_is_what_the_script_makes(self):
        self.assertEqual(make_sounds.problems(), [], "run scripts/make_sounds.py and commit assets/sound/")

    def test_nothing_clips_or_is_silent(self):
        for name in make_sounds.SOUNDS:
            with self.subTest(sound=name):
                _rate, samples = read(name)
                top = max(map(abs, samples))
                self.assertLessEqual(top, make_sounds.HIGHEST_PEAK * 32768)
                self.assertGreater(top, 1000)

    def test_one_shots_begin_and_end_in_silence(self):
        for name in make_sounds.SOUNDS:
            if not name.startswith("places/"):
                with self.subTest(sound=name):
                    _rate, samples = read(name)
                    self.assertEqual((samples[0], samples[-1]), (0, 0))

    def test_sounds_are_short_and_small(self):
        for name in make_sounds.SOUNDS:
            with self.subTest(sound=name):
                rate, samples = read(name)
                seconds = len(samples) / rate
                longest = {"calls": 1.4, "places": 10, "music": 22}.get(name.split("/")[0], 2.2)
                self.assertLessEqual(seconds, longest)
        self.assertLess(sum(path.stat().st_size for path in make_sounds.FOLDER.rglob("*.wav")), 5_000_000)

    def test_places_go_on_without_a_jump(self):
        for name in make_sounds.SOUNDS:
            if not name.startswith("places/"):
                continue
            with self.subTest(place=name):
                rate, samples = read(name)
                steps = sorted(abs(b - a) for a, b in zip(samples, samples[1:]))
                # The step over the seam is like any other,
                self.assertLessEqual(abs(samples[0] - samples[-1]), steps[len(steps) * 99 // 100])
                # and it is about as loud on both sides.
                window = rate // 10
                before, after = average(samples[-window:]), average(samples[:window])
                self.assertLess(max(before, after) / min(before, after), 2.0)

    def test_evolved_creatures_call_two_pitches_lower_and_fuller(self):
        low, high = make_sounds.LOWER, 1.0
        self.assertAlmostEqual(12 * math.log2(high / low), 4)
        # The first note of each first form, in Hz.
        first_pitch = {"mossling": 540, "cindervole": 880, "brackenewt": 250, "sparchin": 415, "lambcap": 392}
        for grown, young in EVOLVED.items():
            with self.subTest(creature=grown):
                pitch = first_pitch[young]
                grown_name, young_name = f"calls/{grown}", f"calls/{young}"
                self.assertGreater(len(read(grown_name)[1]), len(read(young_name)[1]))

                def balance(name, around):
                    """The pitch an octave below against the call itself."""
                    near = [around * 2 ** (half / 12) for half in range(-2, 3)]
                    return sum(strength(name, hertz / 2) for hertz in near) / sum(strength(name, hertz) for hertz in near)

                self.assertGreater(balance(grown_name, pitch * low), 3 * balance(young_name, pitch))


if __name__ == "__main__":
    unittest.main()
