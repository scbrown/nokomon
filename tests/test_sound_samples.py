"""The tool that asks a service for sample sounds: it keeps the key to itself, stays
under its limit and writes down what it did. A fake server on this machine answers;
the real one is never called (standard library only)."""
import contextlib
import http.server
import importlib.util
import io
import json
from pathlib import Path
import sys
import tempfile
import threading
import unittest
import wave

ROOT = Path(__file__).resolve().parents[1]
PLAN = ROOT / "tools/sound/new_pieces.json"
spec = importlib.util.spec_from_file_location("make_samples", ROOT / "tools/sound/make_samples.py")
make_samples = importlib.util.module_from_spec(spec)
sys.dont_write_bytecode = True
spec.loader.exec_module(make_samples)

KEY = "not-a-real-key-7f3a"
CALL = {"name": "calls/newt", "takes": 2, "prompt": "a small newt", "seconds": 1, "model": "sfx"}
SPEECH = {"name": "speech/a", "voice": "someone", "text": "Water runs.", "model": "talk"}


class FakeService(http.server.BaseHTTPRequestHandler):
    def _answer(self, status, body, headers=()):
        self.send_response(status)
        for name, value in headers:
            self.send_header(name, value)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def _handle(self):
        server = self.server
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        server.asked.append((self.path, json.loads(body) if body else None))
        server.keys.append(self.headers.get("xi-api-key"))
        if server.fail == "refuse":
            self._answer(401, f"wrong key {self.headers.get('xi-api-key')}".encode())
        elif server.fail == "redirect":
            self._answer(302, b"", [("Location", f"http://127.0.0.1:{server.server_port}/elsewhere")])
        elif self.path == "/v1/user/subscription":
            self._answer(200, json.dumps({"character_count": server.used}).encode())
        else:
            server.used += server.cost
            headers = [("character-cost", str(server.cost))] if server.says_cost else []
            self._answer(200, b"sound %d" % len(server.asked), headers)

    do_GET = do_POST = _handle

    def log_message(self, *_arguments):
        pass


class SampleTests(unittest.TestCase):
    def setUp(self):
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), FakeService)
        self.server.asked, self.server.keys = [], []
        self.server.fail, self.server.used, self.server.cost, self.server.says_cost = "", 0, 25, True
        threading.Thread(target=self.server.serve_forever, args=(0.01,), daemon=True).start()
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        self.address = f"http://127.0.0.1:{self.server.server_port}"
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.home = Path(temporary.name)
        self.folder = self.home / "out"
        self.folder.mkdir()

    def run_tool(self, sounds, *options, environment=None):
        """What it returned and everything it said."""
        plan = self.home / "plan.json"
        plan.write_text(json.dumps({"sounds": sounds}))
        said = io.StringIO()
        with contextlib.redirect_stdout(said), contextlib.redirect_stderr(said):
            code = make_samples.main(
                [str(plan), str(self.folder), *options],
                {"SOUND_KEY": KEY} if environment is None else environment,
                self.address,
            )
        return code, said.getvalue()

    def made(self):
        return json.loads((self.folder / "made.json").read_text())

    def sounds_asked(self):
        return [path for path, body in self.server.asked if body is not None]

    def test_it_writes_down_every_take(self):
        code, said = self.run_tool([CALL, SPEECH])
        self.assertEqual(code, 0, said)
        made = self.made()
        self.assertEqual([entry["file"] for entry in made], ["calls/newt_1.mp3", "calls/newt_2.mp3", "speech/a_1.mp3"])
        for entry in made:
            data = (self.folder / entry["file"]).read_bytes()
            self.assertEqual(entry["sha256"], make_samples.digest(data))
            self.assertEqual(entry["cost"], 25)
            self.assertRegex(entry["date"], r"^\d{4}-\d\d-\d\d$")
        self.assertEqual((made[0]["prompt"], made[0]["model"]), ("a small newt", "sfx"))
        self.assertEqual(made[0]["settings"]["duration_seconds"], 1)
        self.assertIn("counter before: 0", said)
        self.assertIn("counter after: 75", said)

    def test_the_key_is_read_from_a_file_and_sent(self):
        place = self.home / "private"
        place.write_text(KEY + "\n")
        code, said = self.run_tool([CALL], environment={"SOUND_KEY_FILE": str(place)})
        self.assertEqual(code, 0, said)
        self.assertEqual(set(self.server.keys), {KEY})

    def test_the_key_is_never_told(self):
        for fail in ("", "refuse"):
            self.server.fail = fail
            code, said = self.run_tool([CALL])
            self.assertEqual(code, 1 if fail else 0)
            self.assertNotIn(KEY, said)
        self.assertIn("401", said)
        self.assertNotIn(KEY, repr(make_samples.Service(KEY)))
        for path in self.folder.rglob("*"):
            if path.is_file():
                self.assertNotIn(KEY.encode(), path.read_bytes())

    def test_a_bad_key_is_not_quoted(self):
        for bad in ("two\nlines-secret", "a secret", "sécret"):
            code, said = self.run_tool([CALL], environment={"SOUND_KEY": bad})
            self.assertEqual(code, 1)
            self.assertNotIn("cret", said)
        self.assertEqual(self.server.asked, [])

    def test_without_a_key_nothing_is_asked(self):
        for environment in ({}, {"SOUND_KEY_FILE": str(self.home / "nowhere")}):
            code, said = self.run_tool([CALL], environment=environment)
            self.assertEqual(code, 1)
            self.assertIn("SOUND_KEY_FILE", said)
            self.assertNotIn("nowhere", said)
        self.assertEqual(self.server.asked, [])

    def test_the_key_does_not_follow_a_redirect(self):
        self.server.fail = "redirect"
        code, _said = self.run_tool([CALL])
        self.assertEqual(code, 1)
        self.assertNotIn("/elsewhere", [path for path, _body in self.server.asked])

    def test_nothing_is_paid_for_twice(self):
        self.run_tool([CALL])
        self.assertEqual(len(self.sounds_asked()), 2)
        self.run_tool([CALL])
        self.assertEqual(len(self.sounds_asked()), 2)
        # Other words are another sound, and the old cost still counts.
        self.run_tool([{**CALL, "takes": 1, "prompt": "an old newt"}])
        self.assertEqual(len(self.sounds_asked()), 3)
        self.assertEqual([entry.get("replaced", False) for entry in self.made()], [True, False, False])

    def test_it_stops_before_the_limit(self):
        self.server.cost = 40
        code, said = self.run_tool([{**CALL, "takes": 5}], "--limit", "100")
        self.assertEqual(code, 1)
        self.assertIn("limit", said)
        self.assertEqual(len(self.sounds_asked()), 2)
        self.assertEqual(sum(entry["cost"] for entry in self.made()), 80)

    def test_a_line_is_read_as_a_part_of_the_whole(self):
        code, said = self.run_tool([{**SPEECH, "before": "The lever moves.", "after": "Reeds bend."}, {**SPEECH, "name": "speech/b"}])
        self.assertEqual(code, 0, said)
        between, alone = [body for _path, body in self.server.asked if body is not None]
        self.assertEqual(between["text"], SPEECH["text"])
        self.assertEqual((between["previous_text"], between["next_text"]), ("The lever moves.", "Reeds bend."))
        self.assertFalse({"previous_text", "next_text"} & set(alone))
        self.assertEqual(self.made()[0]["settings"]["next_text"], "Reeds bend.")
        # Among other neighbours it is read in another way, so it is asked for again.
        self.run_tool([{**SPEECH, "before": "The lever moves.", "after": "Frogs call."}])
        self.assertEqual(len(self.sounds_asked()), 3)

    def test_a_cost_that_is_not_told_is_estimated(self):
        self.server.says_cost = False
        self.run_tool([CALL, SPEECH])
        self.assertEqual([entry["cost"] for entry in self.made()], [40, 40, len(SPEECH["text"])])

    def test_a_dry_run_asks_nothing_and_needs_no_key(self):
        code, said = self.run_tool([CALL], "--dry-run", environment={})
        self.assertEqual(code, 0)
        self.assertIn("2 to make, about 80", said)
        self.assertEqual(self.server.asked, [])

    def test_a_sound_stays_in_its_folder(self):
        for name in ("../out_of_it", "/tmp/out_of_it"):
            code, _said = self.run_tool([{**CALL, "name": name}])
            self.assertEqual(code, 1)
        self.assertEqual(self.sounds_asked(), [])

    def test_what_is_shown_has_no_hash_no_cost_and_no_speech(self):
        self.run_tool([CALL, SPEECH])
        target = self.home / "list.json"
        self.assertEqual(make_samples.main(["--list", str(self.folder), str(target)], {}, self.address), 0)
        entries = json.loads(target.read_text())
        self.assertEqual([entry["file"] for entry in entries], ["calls/newt_1.mp3", "calls/newt_2.mp3"])
        self.assertEqual(set(entries[0]), set(make_samples.SHOWN))

    def test_a_list_holds_the_sounds_of_several_folders(self):
        self.run_tool([CALL])
        first, self.folder = self.folder, self.home / "more"
        self.folder.mkdir()
        self.run_tool([{**CALL, "name": "places/marsh", "takes": 1}])
        target = self.home / "list.json"
        self.assertEqual(make_samples.main(["--list", str(first), str(self.folder), str(target)], {}, self.address), 0)
        files = [entry["file"] for entry in json.loads(target.read_text())]
        self.assertEqual(files, ["calls/newt_1.mp3", "calls/newt_2.mp3", "places/marsh_1.mp3"])

    def test_the_lists_in_the_repository_are_complete(self):
        entries = []
        for name in ("samples.json", "remaining.json"):
            listed = json.loads((ROOT / "tools/sound" / name).read_text(encoding="utf-8"))
            self.assertGreater(len(listed), 0)
            entries += listed
        self.assertEqual(len({entry["file"] for entry in entries}), len(entries))
        for entry in entries:
            with self.subTest(file=entry["file"]):
                self.assertEqual(set(entry), set(make_samples.SHOWN))
                self.assertTrue(entry["prompt"] and entry["model"])

    def test_the_plan_for_the_newer_pieces_fits_the_game(self):
        """Nobody has asked for these yet. Each has the name that a pack needs, the length of
        the game's own sound, and one plain sentence about what is heard."""
        plan = json.loads(PLAN.read_text(encoding="utf-8"))
        for sound in plan["sounds"]:
            with self.subTest(sound=sound["name"]):
                with wave.open(str(ROOT / "assets/sound" / (sound["name"] + ".wav"))) as file:
                    length = file.getnframes() / file.getframerate()
                self.assertAlmostEqual(sound["length"], length, 2)
                # The service makes nothing shorter than half a second.
                self.assertEqual(sound["seconds"], max(0.5, sound["length"]))
                self.assertRegex(sound["heard"], r"^[A-Z][^.!?]+\.$")
                self.assertTrue(sound["prompt"].startswith(sound["heard"]))
        code, said = self.run_tool(plan["sounds"], "--dry-run", environment={})
        self.assertEqual(code, 0, said)
        self.assertEqual(self.server.asked, [])

    def test_every_sound_of_the_world_is_listed_or_is_a_melody(self):
        listed = {sound["name"] for sound in json.loads(PLAN.read_text(encoding="utf-8"))["sounds"]}
        for name in ("samples.json", "remaining.json"):
            entries = json.loads((ROOT / "tools/sound" / name).read_text(encoding="utf-8"))
            listed |= {entry["file"].rsplit("_", 1)[0] for entry in entries}
        melodies = {f"world/{name}" for name in ("clinic", "evening", "glow", "landmark", "morning")}
        own = {f"world/{path.stem}" for path in (ROOT / "assets/sound/world").glob("*.wav")}
        self.assertEqual(own - listed, melodies)


if __name__ == "__main__":
    unittest.main()
