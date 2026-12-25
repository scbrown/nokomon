"""The ears and the mouth of the workshop. Nothing here needs a key, a network or a
recogniser: a server on this machine, a tone and stand-ins take their places."""
import http.server
import importlib.util
import io
import json
import logging
import math
from pathlib import Path
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
import types
import unittest
from unittest import mock
import wave

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
spec = importlib.util.spec_from_file_location("voice", ROOT / "tools/live/voice.py")
voice = importlib.util.module_from_spec(spec)
spec.loader.exec_module(voice)

KEY = "not-a-real-key-7f3a"


def tone(seconds=1.0):
    """A tone as a WAV file."""
    file = io.BytesIO()
    with wave.open(file, "wb") as sound:
        sound.setparams((1, 2, voice.RATE, 0, "NONE", ""))
        sound.writeframes(b"".join(
            struct.pack("<h", int(9000 * math.sin(i * 0.17))) for i in range(int(seconds * voice.RATE))
        ))
    return file.getvalue()


def part(text, sure=-0.2, nobody=0.01, repeated=0.9):
    return types.SimpleNamespace(text=text, avg_logprob=sure, no_speech_prob=nobody, compression_ratio=repeated)


class NamesTests(unittest.TestCase):
    def test_a_name_that_is_nearly_right_is_put_right(self):
        """What recognisers wrote that did not know the names."""
        for heard, meant in {
            "The muscling is too fast.": "The Mossling is too fast.",
            "Can you make the mostling's hat smaller?": "Can you make the Mossling's hat smaller?",
            "Two lamb caps, and the moss-burrow": "Two Lambcaps, and the Mossbarrow",
            "Show me the hot madras and the cinder vole!": "Show me the Hodmadross and the Cindervole!",
            "Give the kiln vol a green hat": "Give the Kilnvole a green hat",
            "I like how the living back walks now.": "I like how the Levinback walks now.",
            "Why does the terrier look so angry?": "Why does the Tarrier look so angry?",
        }.items():
            self.assertEqual(voice.right_names(heard), meant)

    def test_ordinary_words_stay_as_they_are(self):
        for words in (
            "I am missing the most", "search in the grass", "the mottling on its back", "Moss. Ling, no.",
            "Tell the porter to carry on, or tear it down.", "", "  two  spaces\n", "/set mossling attack 12", "Größe 12",
        ):
            self.assertEqual(voice.right_names(words), words)

    def test_the_words_of_the_game_stay_as_they_are(self):
        """What one says about the game is in its book: nothing there may become a creature."""
        names = voice.names_of_creatures()
        for path in sorted((ROOT / "docs/book/src/playing").glob("*.md")):
            for line in path.read_text(encoding="utf-8").splitlines():
                # A name in the address of a picture may get its capital letter.
                self.assertEqual(voice.right_names(line, names).lower(), line.lower(), path.name)

    def test_every_name_stays_itself(self):
        names = voice.names_of_creatures()
        self.assertEqual(voice.right_names(", ".join(names)), ", ".join(names))
        self.assertLessEqual(set(voice.HEARD.values()), set(names))


class EarsTests(unittest.TestCase):
    def setUp(self):
        self.model = mock.Mock()
        self.length = voice.RATE * 6
        for name, stand_in in (("_model", lambda: self.model), ("decode", lambda _sound, _container: [0.0] * self.length)):
            patch = mock.patch.object(voice, name, stand_in)
            patch.start()
            self.addCleanup(patch.stop)

    def hear(self, *parts, kind="audio/webm;codecs=opus"):
        self.model.transcribe.return_value = (iter(parts), None)
        return voice.ears(b"sound", kind)

    def test_every_creature_is_a_hint(self):
        names = voice.names_of_creatures()
        self.assertEqual(len(names), len(list((ROOT / "src/data/creatures").glob("*.tres"))))
        self.assertLess({"Mossling", "Tarrier", "Gloamoth", "Ampust", "Srmimilghel"}, set(names))
        self.assertEqual(self.hear(part(" The ears of the Mossling"), part(" are too long. ")), "The ears of the Mossling are too long.")
        self.assertEqual(self.model.transcribe.call_args.kwargs["hotwords"], ", ".join(names))

    def test_a_noise_is_no_sentence(self):
        """Measured with sounds of the game: a loop, a guess, and a noise that is nearly a word."""
        self.assertEqual(self.hear(part("Sparchin, Sparchin, Sparchin", -0.21, 0.37, 2.95)), "")
        self.assertEqual(self.hear(part("Mirewarden.", -1.28, 0.47)), "")
        self.assertEqual(self.hear(part("Mmhmm", -0.62, 0.33)), "")
        self.assertEqual(self.hear(), "")
        # The least certain sentence, and the one that sounded most like nobody.
        self.assertEqual(self.hear(part("Keep it.", -0.57, 0.0, 0.5)), "Keep it.")
        self.assertEqual(self.hear(part("To the pool.", -0.18, 0.1, 1.25)), "To the pool.")

    def test_what_is_heard_has_the_right_names(self):
        self.assertEqual(self.hear(part("Make the muscling green.")), "Make the Mossling green.")

    def test_a_tap_on_the_button_is_nothing(self):
        self.length = voice.RATE // 5
        self.assertEqual(self.hear(part("Thank you.")), "")
        self.model.transcribe.assert_not_called()

    def test_an_invented_sentence_cannot_go_on_for_ever(self):
        self.hear()
        self.assertEqual(self.model.transcribe.call_args.kwargs["max_new_tokens"], 68)
        self.length = voice.RATE * voice.LONGEST
        self.hear()
        self.assertEqual(self.model.transcribe.call_args.kwargs["max_new_tokens"], 200)

    def test_the_kinds_of_the_browsers(self):
        for kind in ("audio/webm;codecs=opus", "audio/webm", "audio/ogg; codecs=opus", "audio/wav", "Audio/MP4"):
            self.assertEqual(self.hear(part("Keep it."), kind=kind), "Keep it.")
        for kind in ("", "text/plain", "application/x-mpegurl"):
            with self.assertRaises(ValueError):
                self.hear(kind=kind)

    def test_what_cannot_be_read_is_nothing_and_no_word_is_logged(self):
        with mock.patch.object(voice, "decode", side_effect=ValueError("secret words")), self.assertLogs(voice.log) as said:
            self.assertEqual(self.hear(), "")
        self.assertNotIn("secret", str(said.output))
        with self.assertNoLogs(logging.getLogger(), "DEBUG"):
            self.hear(part("Something private."))


@unittest.skipUnless(importlib.util.find_spec("av") and importlib.util.find_spec("numpy"), "needs PyAV")
class DecodeTests(unittest.TestCase):
    def test_a_tone_comes_back_and_no_file_is_opened(self):
        sound = tone(1.5)
        with mock.patch("builtins.open", side_effect=AssertionError("a file was opened")):
            heard = voice.decode(sound, "wav")
        self.assertAlmostEqual(len(heard) / voice.RATE, 1.5, 1)
        self.assertAlmostEqual(float(abs(heard).max()), 9000 / 32768, 2)

    @unittest.skipUnless(shutil.which("ffmpeg"), "needs ffmpeg")
    def test_every_container_of_a_browser(self):
        for container, options in {
            "matroska": ["-c:a", "libopus", "-f", "webm"],
            "ogg": ["-c:a", "libopus", "-f", "ogg"],
            "mov": ["-c:a", "aac", "-movflags", "frag_keyframe+empty_moov", "-f", "mp4"],
        }.items():
            with self.subTest(container=container):
                made = subprocess.run(
                    ["ffmpeg", "-loglevel", "error", "-i", "pipe:0", "-ar", "48000", *options, "pipe:1"],
                    input=tone(2), capture_output=True, check=True,
                ).stdout
                self.assertAlmostEqual(len(voice.decode(made, container)) / voice.RATE, 2, 0)

    def test_a_long_recording_is_cut_and_rubbish_refused(self):
        with mock.patch.object(voice, "LONGEST", 1):
            self.assertEqual(len(voice.decode(tone(3), "wav")), voice.RATE)
        for rubbish in (b"", b"abc" * 500):
            with self.assertRaises((OSError, ValueError)):
                voice.decode(rubbish, "matroska")


class FakeService(http.server.BaseHTTPRequestHandler):
    def _handle(self):
        server = self.server
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.path == "/v1/user/subscription":
            answer, status = json.dumps({"character_count": server.used, "character_limit": 100000}).encode(), 200
        else:
            asked = json.loads(body)
            server.asked.append((self.path, asked))
            server.gate.wait(10)
            answer, status = b"mp3 of " + asked["text"].encode(), server.status
            if status != 200:
                answer = (asked["text"] + self.headers["xi-api-key"]).encode()
        self.send_response(status)
        self.send_header("character-cost", str(server.cost))
        self.send_header("Content-Length", str(len(answer)))
        self.end_headers()
        self.wfile.write(answer)

    do_GET = do_POST = _handle

    def log_message(self, *_arguments):
        pass


class MouthTests(unittest.TestCase):
    def setUp(self):
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), FakeService)
        self.server.asked, self.server.used, self.server.cost, self.server.status = [], 0, 7, 200
        self.server.gate = threading.Event()
        self.server.gate.set()
        threading.Thread(target=self.server.serve_forever, args=(0.01,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)
        self.environment = {"SOUND_KEY": KEY, "NOKOMON_VOICE_CACHE": str(self.home / "cache"), "NOKOMON_VOICE_FLOOR": "1000"}
        self.mouth = self.new_mouth()

    def new_mouth(self):
        return voice.Mouth(self.environment, f"http://127.0.0.1:{self.server.server_port}", lambda sound: b"ogg of " + sound)

    def silent(self, words="Shorter ears.", reason=""):
        """It says nothing, and the log says why, without the key and without the words."""
        with self.assertLogs(voice.log) as said:
            self.assertIsNone(self.mouth.speak(words))
        self.assertIn(reason, said.output[0])
        self.assertNotIn(KEY, str(said.output))
        self.assertNotIn(words, str(said.output))

    def spent(self):
        return sum(int(line) for book in (self.home / "cache").glob("credits-*.txt") for line in book.read_text().split())

    def test_the_same_words_are_bought_once(self):
        self.assertEqual(self.mouth.speak("Shorter ears."), b"ogg of mp3 of Shorter ears.")
        self.assertEqual(self.new_mouth().speak("  Shorter\nears. "), b"ogg of mp3 of Shorter ears.")
        self.assertEqual(self.spent(), 7)
        ((path, asked),) = self.server.asked
        self.assertIn(voice.VOICE, path)
        self.assertEqual(asked["model_id"], "eleven_flash_v2_5")
        # Another voice is another sound.
        self.environment["NOKOMON_VOICE"] = "somebody"
        self.mouth.speak("Shorter ears.")
        self.assertIn("/somebody", self.server.asked[1][0])

    def test_a_long_answer_is_cut_at_a_sentence(self):
        self.assertEqual(voice.shorten("One. Two is 2.5 long! Three", 24), "One. Two is 2.5 long!")
        self.assertEqual(voice.shorten("no end at all in here", 12), "no end at")
        self.assertEqual(voice.shorten("a" * 20, 12), "a" * 12)
        self.mouth.speak("The ears are shorter now. " * 40)
        self.assertLessEqual(len(self.server.asked[0][1]["text"]), voice.LETTERS)
        self.assertTrue(self.server.asked[0][1]["text"].endswith("now."))
        self.assertIsNone(self.mouth.speak(" \n"))

    def test_without_a_key_or_a_floor_nothing_is_asked(self):
        del self.environment["NOKOMON_VOICE_FLOOR"]
        self.silent(reason="NOKOMON_VOICE_FLOOR")
        del self.environment["SOUND_KEY"]
        self.silent(reason="no key")
        self.assertEqual(self.server.asked, [])

    def test_a_day_has_a_limit(self):
        self.environment["NOKOMON_VOICE_CREDITS"] = "20"
        self.assertTrue(self.mouth.speak("Shorter ears."))
        self.assertTrue(self.mouth.speak("Longer ears."))
        self.silent("Other ears.", "today")
        self.assertEqual(self.spent(), 14)
        # What is there already costs nothing.
        self.assertTrue(self.mouth.speak("Longer ears."))

    def test_a_day_costs_3000_unless_set_otherwise(self):
        self.server.cost = 3000
        self.assertTrue(self.mouth.speak("Shorter ears."))
        self.silent("Longer ears.", "today")
        self.environment["NOKOMON_VOICE_CREDITS"] = "3100"
        self.assertTrue(self.mouth.speak("Longer ears."))

    def test_the_plan_has_a_floor(self):
        self.server.used = 99000 - len("Shorter ears.") + 1
        self.silent(reason="FLOOR")
        self.server.used -= 1
        self.assertTrue(self.new_mouth().speak("Shorter ears."))

    def test_the_plan_is_looked_up_before_the_first_sentence(self):
        self.mouth.warm()
        self.assertEqual(self.mouth._plan[0], 100000)
        with mock.patch.object(voice.make_samples.Service, "left", side_effect=AssertionError("it was asked again")):
            self.assertTrue(self.mouth.speak("Shorter ears."))

    def test_nobody_waits_when_the_plan_is_looked_up_again(self):
        self.mouth.warm()
        self.server.used, looked = 5000, threading.Event()
        look = self.mouth._look_again
        self.mouth._look_again = lambda service: (look(service), looked.set())
        with mock.patch.object(voice, "BELIEVED", 0):
            self.assertTrue(self.mouth.speak("Shorter ears."))
        self.assertTrue(looked.wait(10))
        self.assertEqual(self.mouth._plan[0], 95000)

    def test_warm_without_a_key_does_nothing(self):
        del self.environment["SOUND_KEY"]
        self.new_mouth().warm()

    def test_a_refusal_costs_nothing_and_tells_nothing(self):
        self.server.status = 401
        self.silent(reason="answered 401")
        self.assertEqual(self.spent(), 0)

    def test_nobody_waits_longer_than_a_moment(self):
        self.server.gate.clear()
        with mock.patch.object(voice, "PATIENCE", 1.5):
            self.assertIsNone(self.mouth.speak("Shorter ears."))
            # The next one is not bought behind it when nobody waits any more.
            self.assertIsNone(self.mouth.speak("Longer ears."))
        self.server.gate.set()
        # The first has been paid, so it is kept.
        with mock.patch.object(voice, "PATIENCE", 30):
            self.assertEqual(self.mouth.speak("Shorter ears."), b"ogg of mp3 of Shorter ears.")
        self.assertEqual(self.spent(), 7)
        self.assertEqual([asked["text"] for _path, asked in self.server.asked], ["Shorter ears."])

    def test_a_person_is_not_named_to_the_service(self):
        people = self.home / "people"
        people.write_text("Somebody Real\nAda\n\n", encoding="utf-8")
        self.environment["NOKOMON_VOICE_PEOPLE"] = str(people)
        self.silent("Good idea, ada!", "a person is named")
        self.assertTrue(self.mouth.speak("The Adapted ears are shorter."))
        people.unlink()
        self.silent(reason="cannot be read")
        self.assertEqual(len(self.server.asked), 1)

    def test_nothing_is_kept_inside_the_project(self):
        self.environment["NOKOMON_VOICE_CACHE"] = str(ROOT / "build/voice")
        self.silent(reason="outside the project")
        self.assertFalse((ROOT / "build/voice").exists())

    @unittest.skipUnless(shutil.which("ffmpeg"), "needs ffmpeg")
    def test_the_game_gets_ogg_vorbis(self):
        mp3 = subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-i", "pipe:0", "-f", "mp3", "pipe:1"], input=tone(), capture_output=True, check=True
        ).stdout
        ogg = voice.to_ogg(mp3)
        self.assertTrue(ogg.startswith(b"OggS"))
        self.assertIn(b"\x01vorbis", ogg[:200])
        with self.assertRaises(voice.Problem):
            voice.to_ogg(b"abc")


if __name__ == "__main__":
    unittest.main()
