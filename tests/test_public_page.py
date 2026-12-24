"""The public page as scripts/public_page.py makes it from a build (standard library only). tests/tools/play_page.py plays the real one."""
import gzip
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import struct
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "scripts"))
import make_sounds  # noqa: E402
import public_page  # noqa: E402

LICENCES = b"The licences of others"
CONFIG = {
    "args": [], "canvasResizePolicy": 2, "executable": "index", "fileSizes": {"index.pck": 9, "index.wasm": 20}, "gdextensionLibs": [],
}
BUILD = {
    "index.html": f"<script>const GODOT_CONFIG = {json.dumps(CONFIG)};\nconst engine = new Engine(GODOT_CONFIG);</script>".encode(),
    "index.js": b"var Engine;", "index.wasm": b"\0asm" + b"w" * 16, "index.pck": b"GDPC pack",
    "index.audio.worklet.js": b"// one", "index.audio.position.worklet.js": b"// two", "index.png": b"\x89PNG",
}
COMMIT = "0123456789abcdef0123456789abcdef01234567"


def pack(files):
    """A .pck like those of Godot 4.7, whose places count from the end of the header."""
    header = struct.pack("<4s5I", b"GDPC", 4, 4, 7, 1, 2)
    contents, index = b"", struct.pack("<I", len(files))
    for path, content in files.items():
        name = path.encode() + b"\0" * (-len(path) % 4)
        index += struct.pack("<I", len(name)) + name + struct.pack("<QQ16sI", len(contents), len(content), b"", 0)
        contents += content
    return header + struct.pack("<QQ", 112, 112 + len(contents)) + b"\0" * 72 + contents + index


def sample(sound, around=b""):
    """A sound inside a resource of Godot."""
    return b"RSRC" + struct.pack("<I", 15) + b"AudioStreamWAV\0" + around + sound


class Elements(HTMLParser):
    def __init__(self, text):
        super().__init__()
        self.found = []
        self.feed(text)

    def handle_starttag(self, tag, attrs):
        self.found.append((tag, dict(attrs)))


class PublicPage(unittest.TestCase):
    def make(self, licences=LICENCES, commit="", **changes):
        with tempfile.TemporaryDirectory() as folder:
            for name, content in (BUILD | {name.replace("_", "."): content for name, content in changes.items()}).items():
                (Path(folder) / name).write_bytes(content)
            files = public_page.make_page(Path(folder), licences, commit)
        return files, files["index.html"].decode()

    def test_everything_is_filled_in(self):
        _files, page = self.make(commit=COMMIT)
        self.assertNotIn("{{", page)
        self.assertIn("<h1>Nokomon</h1>", page)
        self.assertIn(COMMIT, page)
        self.assertNotIn("Made from", self.make()[1])

    def test_it_says_who_it_is_for_and_who_made_the_voice(self):
        _files, page = self.make()
        self.assertIn(">For players 18 and over<", page)
        self.assertNotIn("ElevenLabs", page)
        with tempfile.TemporaryDirectory() as folder:
            for name, content in BUILD.items():
                (Path(folder) / name).write_bytes(content)
            page = public_page.make_page(Path(folder), LICENCES, has_pack=True)["index.html"].decode()
        self.assertIn("made with ElevenLabs", page)

    def test_nothing_comes_from_another_host(self):
        files, page = self.make()
        loaded = re.findall(r"url\(\"?([^)\"]+)", page)
        for tag, attributes in Elements(page).found:
            if tag != "a":  # A link is only followed by whoever touches it.
                loaded += [attributes[name] for name in ("src", "href", "srcset", "poster", "data", "action") if name in attributes]
        self.assertGreaterEqual(len(loaded), 5)
        for address in loaded:
            self.assertTrue(address.startswith("data:image/png;base64,") or address in files, address[:80])
        # What else names a host is a link, or tells others where the page is.
        for address in re.findall(r"https?://[^\s\"'<]+", page):
            self.assertTrue(address.startswith((public_page.ADDRESS, public_page.SOURCE)), address)
        self.assertNotRegex(page, r"[\"'(]//|@import|importScripts|serviceWorker")

    def test_every_file_is_named_with_the_version(self):
        files, page = self.make()
        names = set(files) - {"index.html", ".nojekyll"}
        versions = {re.search(r"-([0-9a-f]{12})[-.]", name)[1] for name in names}
        self.assertEqual(len(versions), 1)
        self.assertEqual(len(names), 7)
        # The page names all but what the engine finds beside its own script.
        for name in names:
            if "worklet" not in name and not name.endswith(".js"):
                self.assertIn(name, page)
        config = json.loads(re.search(r"const config = (.*);", page)[1])
        game = config["executable"]
        self.assertEqual({game + ending for ending in public_page.SCRIPTS}, {name for name in names if name.endswith(".js")})
        self.assertEqual(config["fileSizes"], {f"{game}.pck": 9, f"{game}.wasm": 20})
        self.assertEqual(self.make(), (files, page), "the same build makes the same page")

    def test_any_change_is_a_new_version(self):
        def names(**changes):
            return set(self.make(**changes)[0]) - {"index.html", ".nojekyll"}

        others = [names(licences=b"Others")] + [
            names(**{name.replace(".", "_"): content + b" "}) for name, content in BUILD.items() if name not in ("index.html", "index.png")
        ]
        self.assertEqual(len(others), 6)
        for index, other in enumerate(others):
            self.assertTrue(names().isdisjoint(other), index)

    def test_the_game_is_unpacked_to_what_it_was(self):
        files, page = self.make()
        packed = json.loads(re.search(r"const packed = (.*);", page)[1])
        self.assertEqual({gzip.decompress(files[name]) for name in packed.values()}, {BUILD["index.wasm"], BUILD["index.pck"]})
        self.assertEqual(int(re.search(r"const total = (\d+);", page)[1]), sum(len(files[name]) for name in packed.values()))

    def test_a_browser_that_is_too_old_is_told(self):
        """The words stand there until the script has found nothing missing, so they are
        also seen where it is not understood."""
        _files, page = self.make()
        elements = {attributes["id"]: attributes for _tag, attributes in Elements(page).found if "id" in attributes}
        self.assertNotIn("hidden", elements["old"])
        self.assertIn("hidden", elements["play"])
        self.assertRegex(page, r'id="old">This browser cannot show the game\.')
        before, after = page.split("element('old').hidden = true;")
        for needed in ("window.DecompressionStream", "window.WebAssembly", "getContext('webgl2')"):
            self.assertIn(needed, before.rsplit("if (", 1)[1])
        self.assertIn("element('play').hidden = element('how').hidden = false;", after)

    def test_it_does_not_rely_on_what_safari_ignores(self):
        """Safari zooms in spite of the viewport, takes the whole screen only for films, and
        may delete what a page has saved. What the browser itself does is played by
        tests/tools/play_engines.py."""
        _files, page = self.make()
        self.assertRegex(page, r"\nhtml \{[^}]*touch-action: pan-x pan-y;")
        self.assertIn('<meta name="apple-mobile-web-app-capable" content="yes">', page)
        self.assertLess(page.index("const isApple = 'standalone' in navigator;"), page.index("if (isApple) navigator.storage?.persist?.()"))
        elements = {attributes["id"]: attributes for _tag, attributes in Elements(page).found if "id" in attributes}
        self.assertIn("hidden", elements["apple"], "only an iPhone shows it")

    def test_the_front_page_is_light(self):
        files, page = self.make()
        self.assertLess(len(page) + public_page.PICTURE.stat().st_size, 60_000)


class ForeignSounds(unittest.TestCase):
    def test_our_own_sounds_may_be_there(self):
        own = public_page.own_sounds()
        self.assertEqual(len(own), len(make_sounds.SOUNDS))
        files = {
            ".godot/imported/a.wav-1.sample": sample(own[0]), ".godot/exported/1/export-2-town.res": sample(own[-1]),
            "src/data/one.res": b"RSRC" + b"AudioStreamWAV\0" + struct.pack("<I", 40) + b"res://assets/sound/strikes/air.wav\0",
            "src/one.gdc": b"GDSC",
        }
        self.assertEqual(public_page.read_pack(pack(files)), files)
        self.assertEqual(public_page.foreign_sounds(files), [])

    def test_no_other_sound_may_be_there(self):
        own = public_page.own_sounds()[0]
        for path, content in {
            "sound_pack/calls/mossling.ogg": b"OggS", "sound_pack/list.json": b"{}", "assets/voice.mp3": b"", "assets/voice.xyz": b"",
            "assets/voice.json": b"OggS\0\2", "assets/voice.txt": b"ID3\4", "assets/more.bin": b"GDPC",
            ".godot/imported/a.wav-1.sample": sample(own[:-1] + b"?"), ".godot/imported/b.wav-1.sample": b"RSRC",
            ".godot/imported/c.wav-1.sample": sample(own, b"v" * 5000), "src/voice.res": sample(b"v" * 500),
            "src/voice.scn": b"RSRC" + b"AudioStreamOggVorbis\0" + struct.pack("<I", 30) + b"res://assets/voice/hello.ogg\0",
        }.items():
            with self.subTest(file=path):
                self.assertEqual(len(public_page.foreign_sounds({path: content})), 1)

    def test_a_named_pack_may_be_there_and_nothing_else(self):
        named = frozenset({b"OggS mossling"})
        good = {"sound_pack/calls/mossling.ogg": b"OggS mossling", public_page.PACK_LIST: b"{}"}
        self.assertEqual(public_page.foreign_sounds(good, named), [])
        self.assertEqual(len(public_page.foreign_sounds(good)), 2, "not without its name")
        for path, content in {"sound_pack/calls/frazel.ogg": b"OggS frazel", "assets/voice.ogg": b"OggS mossling"}.items():
            self.assertEqual(len(public_page.foreign_sounds({path: content}, named)), 1, path)

    def test_a_pack_that_cannot_be_read_is_refused(self):
        for data in (b"RIFF" + b"\0" * 200, struct.pack("<4s5I", b"GDPC", 4, 4, 7, 1, 3) + b"\0" * 200):
            with self.assertRaises(public_page.Refused):
                public_page.read_pack(data)


if __name__ == "__main__":
    unittest.main()
