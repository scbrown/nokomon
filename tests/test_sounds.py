"""The sound files: made by their script, never clipped, loops without a click
(standard library only)."""
import array
import functools
import hashlib
import importlib.util
import math
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import unittest
import wave

ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("make_sounds", ROOT / "scripts/make_sounds.py")
make_sounds = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(make_sounds)

# What an audio file is called, and how one begins whatever it is called. The last is a
# Godot package, which could hold a sound pack.
AUDIO_ENDINGS = {
    ".aac", ".aif", ".aiff", ".flac", ".m4a", ".mid", ".mka", ".mod", ".mp3", ".oga", ".ogg", ".oggstr", ".opus",
    ".sample", ".wav", ".wma", ".xm", ".pck",
}
AUDIO_STARTS = (b"OggS", b"ID3", b"fLaC", b"FORM", b"MThd", b"GDPC", b"\xff\xfb", b"\xff\xf3", b"\xff\xf2")
# A sound inside a scene or resource of Godot. One that only names a file is none.
RESOURCE_ENDINGS = {".tres", ".tscn"}
RESOURCE_SOUND = re.compile(rb'\[(gd|sub)_resource type="AudioStream')
FILM_ENDINGS = {".mkv", ".mov", ".mp4", ".webm"}
# How a film says that it has sound.
FILM_SOUND = (b"soun", b"A_OPUS", b"A_VORBIS")
# The one recording: what the game's own sounds are like while it is played. It has to
# stay this very file.
RECORDING = "design/verification/sound/heard.ogg"
RECORDING_SHA256 = "90c003c1049891aa761a1752e2511a6ac5cf2b0c01fd53f8802c4417287ad3c3"

EVOLVED = {"kilnvole": "cindervole", "mirewarden": "brackenewt", "mossbarrow": "mossling", "levinback": "sparchin", "ringram": "lambcap"}


# What Godot 4.7.1 itself makes of packing_signal(). tests/test_sound.gd has the same number
# and asks the engine for it.
PACKED_BY_GODOT = "83de02d2650c5e6329483a3ae51c0615e1232df873b0c0ee6ec2a6a3d906e092"


def packing_signal():
    """Loud, rough, longer than one frame of the packed form, and no even number of slices."""
    return [index * index * 7 % 20011 - 10005 for index in range(6001)]


@functools.lru_cache(maxsize=None)
def read(name):
    path = make_sounds.path_of(name)
    if path.suffix == ".tres":
        return make_sounds.read_resource(path)
    with wave.open(str(path)) as file:
        assert file.getsampwidth() == 2 and file.getnchannels() == 1
        samples = array.array("h", file.readframes(file.getnframes()))
        if sys.byteorder == "big":
            samples.byteswap()
        return file.getframerate(), samples


def is_audio(path):
    ending = path.suffix.lower()
    if ending in FILM_ENDINGS:
        return any(sign in path.read_bytes() for sign in FILM_SOUND)
    if ending in RESOURCE_ENDINGS:
        return RESOURCE_SOUND.search(path.read_bytes()) is not None
    with path.open("rb") as file:
        head = file.read(12)
    is_wave = head[:4] == b"RIFF" and head[8:] == b"WAVE"
    return ending in AUDIO_ENDINGS or head.startswith(AUDIO_STARTS) or is_wave or head[4:11] == b"ftypM4A"


def average(samples):
    return math.sqrt(sum(value * value for value in samples) / len(samples))


def brightness(name):
    """The pitch in Hz of a plain tone that would change as fast as this sound does."""
    return pitch_of(*read(name))


def pitch_of(rate, samples):
    steps = average([after - before for before, after in zip(samples, samples[1:])])
    return rate / math.pi * math.asin(min(1.0, steps / average(samples) / 2))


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

    def test_no_other_audio_is_in_the_repository(self):
        """Whoever publishes a recording by mistake cannot take it back."""
        listed = subprocess.run(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"], cwd=ROOT, check=True, stdout=subprocess.PIPE
        ).stdout.decode().split("\0")
        made = {make_sounds.path_of(name).relative_to(ROOT).as_posix() for name in make_sounds.SOUNDS}
        found = {name for name in listed if name and (ROOT / name).is_file() and is_audio(ROOT / name)}
        self.assertEqual(found - made, {RECORDING}, "only what scripts/make_sounds.py makes belongs here")
        self.assertEqual(hashlib.sha256((ROOT / RECORDING).read_bytes()).hexdigest(), RECORDING_SHA256)

    def test_the_search_finds_audio(self):
        with tempfile.TemporaryDirectory() as folder:
            wav = (make_sounds.FOLDER / "menu/choose.wav").read_bytes()
            for name, content, expected in (
                ("voice.mp3", b"", True), ("voice.OGG", b"", True), ("voice.bin", b"OggS\0\2", True),
                ("voice.dat", wav, True), ("voice.txt", b"ID3\4", True), ("film.mp4", b"\0" * 90 + b"hdlrsoun", True),
                ("hidden.tres", make_sounds.resource([0] * 20, 8000, False), True),
                ("scene.tscn", b'[gd_scene format=4]\n[sub_resource type="AudioStreamWAV" id="1"]\n', True),
                ("creature.tres", b'[gd_resource type="Resource"]\n[ext_resource type="AudioStream" path="a.wav" id="1"]\n', False),
                ("film2.mp4", b"\0" * 90 + b"hdlrvide", False), ("picture.png", b"\x89PNG\r\n", False), ("page.md", b"# Sound", False),
            ):
                with self.subTest(file=name):
                    path = Path(folder) / name
                    path.write_bytes(content)
                    self.assertEqual(is_audio(path), expected)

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
                    # Packing leaves a last step of one or two where nothing was.
                    self.assertLessEqual(max(abs(samples[0]), abs(samples[-1])), 2 if name.startswith(make_sounds.PACKED) else 0)

    def test_sounds_are_short_and_small(self):
        for name in make_sounds.SOUNDS:
            with self.subTest(sound=name):
                rate, samples = read(name)
                seconds = len(samples) / rate
                longest = {"calls": 1.4, "places": 10, "music": 22}.get(name.split("/")[0], 2.2)
                self.assertLessEqual(seconds, longest)
        self.assertLess(sum(make_sounds.path_of(name).stat().st_size for name in make_sounds.SOUNDS), 6_200_000)

    def test_long_sounds_are_packed_as_godot_does_it(self):
        """So a place sounds as it would from a .wav that Godot imports."""
        packed = make_sounds.qoa(packing_signal(), 12000)
        self.assertEqual(hashlib.sha256(packed).hexdigest(), PACKED_BY_GODOT)
        for name in make_sounds.SOUNDS:
            path = make_sounds.path_of(name)
            with self.subTest(sound=name):
                self.assertEqual(path.suffix == ".tres", name.startswith(("places/", "music/")))
                if path.suffix == ".wav":
                    self.assertLess(path.stat().st_size, 80_000, "what is this long belongs among the packed ones")

    def test_packing_keeps_length_and_loudness(self):
        for name in ("places/pool_dry", "places/hollow", "music/start"):
            with self.subTest(sound=name):
                rate, samples = read(name)
                drawn_rate, drawn = make_sounds.draw(name)
                self.assertEqual((rate, len(samples)), (drawn_rate, len(drawn)))
                self.assertLess(abs(20 * math.log10(average(samples) / average(drawn))), 0.1)
                self.assertLess(average([a - b for a, b in zip(samples, drawn)]), average(drawn) / 5)

    def test_rain_and_night_are_soft(self):
        loud = {name: average(read(f"places/{name}")[1]) for name in ("rain_light", "rain_strong", "drops", "night_town", "night_fernwood")}
        self.assertGreater(loud["rain_strong"], 1.5 * loud["rain_light"], "strong rain is louder than light rain")
        self.assertGreater(loud["rain_light"], 1.5 * loud["drops"], "and drops from the leaves are the softest")
        # A cricket or a bird of theirs is never shrill: all are duller than the forest by day.
        for name in ("places/night_town", "places/night_fernwood", "world/evening", "world/morning"):
            with self.subTest(sound=name):
                self.assertLess(brightness(name), 0.7 * brightness("places/fernwood"))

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

    def test_what_comes_rises_and_what_goes_sinks(self):
        """These tell two opposite things, so nobody may take one for the other."""
        def rises(name):
            rate, samples = read(f"world/{name}")
            half = len(samples) // 2
            return pitch_of(rate, samples[half:]) / pitch_of(rate, samples[:half])

        for up, down in (("spirit_comes", "spirit_goes"), ("moss_bears", "moss_sinks"), ("crown_up", "crown_down"), ("glide_carries", "glide_drops")):
            with self.subTest(up=up, down=down):
                self.assertGreater(rises(up), 1.1)
                self.assertLess(rises(down), 0.9)

    def test_the_newer_pieces_are_quiet(self):
        """None is louder than what was there: a door, a landmark, a strike."""
        for name in ("dog_bark", "dog_sniff", "dog_sigh", "spirit_comes", "spirit_goes", "moss_bears", "moss_sinks", "push_holds", "stone_laid"):
            with self.subTest(sound=name):
                self.assertLessEqual(make_sounds.SOUNDS[f"world/{name}"][2], make_sounds.SOUNDS["world/landmark"][2])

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
