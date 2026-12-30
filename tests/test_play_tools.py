"""The hosts of the tools that play the page in browsers (standard library only): the page in
build/page/, and a page at another address over the same slow line."""
from pathlib import Path
import re
import sys
import tempfile
import time
import unittest
from urllib.error import HTTPError
from urllib.request import urlopen

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent / "tools"))
import play_page  # noqa: E402
import play_report  # noqa: E402
import smoke_build  # noqa: E402

SPEED = 2_000_000  # Bits per second.


def stop(server):
    server.shutdown()
    server.server_close()


def fetch(url):
    with urlopen(url, timeout=30) as answer:
        return answer.read(), answer.headers["Content-Type"]


class Opening(unittest.TestCase):
    def test_the_tools_press_through_every_line(self):
        """Another line before the name, and the tools would confirm a line and not the name."""
        scene = (Path(__file__).resolve().parents[1] / "src/world/features/familiar.gd").read_text()
        found = re.search(r"^const FOUND: PackedStringArray = \[\n(.*?)^\]", scene, re.S | re.M)[1]
        before_name = scene.split("func _meet()")[1].split("naming.ask(")[0]
        said = re.findall(r'await dialogue\.say\("", (.*)\)\n', before_name)
        self.assertEqual(said, ["FOUND", "[COMES_DOWN, with_you(session.party[0].nickname)]"],
                         "the opening scene has changed: count its lines anew here and in OPENING_LINES")
        self.assertEqual(smoke_build.OPENING_LINES, len(found.strip().splitlines()) + 2)


class ReportTraffic(unittest.TestCase):
    def test_only_build_files_and_local_blob_reads_pass(self):
        origin = "http://127.0.0.1:8000/"
        other = "http://127.0.0.1:8001/"
        allowed = [("GET", origin), ("GET", origin + "index.js"), ("GET", "blob:" + origin + "id")]
        denied = [
            ("POST", origin + "reports"), ("GET", other + "index.js"),
            ("GET", origin + "index.js?words=fern"), ("GET", origin + "reports"),
            ("GET", "blob:" + other + "id"), ("WebSocket", "ws://127.0.0.1:8000/"),
        ]
        self.assertEqual(play_report.unexpected(allowed + denied, origin, ["index.js"]), denied)


class Hosts(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.page = Path(folder.name)
        (self.page / "index.html").write_text("<!doctype html><title>page</title>")
        self.body = bytes(range(256)) * 1000
        (self.page / "game-0123456789ab.wasm").write_bytes(self.body)
        self.public = play_page.Host(page=self.page)
        self.addCleanup(stop, self.public)

    def relay(self):
        relay = play_page.Relay(SPEED, self.public.url)
        self.addCleanup(stop, relay)
        return relay

    def test_the_page_comes_through_the_relay_as_it_is(self):
        relay = self.relay()
        self.assertEqual(fetch(relay.url), fetch(self.public.url))
        self.assertEqual(fetch(relay.url + "game-0123456789ab.wasm"), (self.body, "application/wasm"))

    def test_the_relay_is_as_slow_as_the_line(self):
        relay = self.relay()
        begin = time.monotonic()
        fetch(relay.url + "game-0123456789ab.wasm")
        self.assertGreaterEqual(time.monotonic() - begin, len(self.body) * 8 / SPEED)

    def test_what_is_not_there_is_not_there_either(self):
        relay = self.relay()
        for path in ("missing.js", "../index.html"):
            with self.subTest(path), self.assertRaises(HTTPError) as caught:
                fetch(relay.url + path)
            caught.exception.close()
            self.assertEqual(caught.exception.code, 404)
        with self.assertRaises(HTTPError) as caught:
            fetch(relay.url.replace("/nokomon/", "/other/"))
        caught.exception.close()


class Places(unittest.TestCase):
    """The game draws its interface in whole screen pixels, so a page a little smaller than the
    one the places were measured in can have a much smaller interface."""

    def test_the_phones_of_the_places_have_half_a_page_pixel_for_a_unit(self):
        for width, height in play_page.SIZES.values():
            self.assertEqual(play_page.unit(width, height, 2), 0.5)

    def test_safari_on_an_iphone_has_four_ninths(self):
        # 393 x 659 at three screen pixels: 1.54 units go to a pixel, and then 4/3.
        self.assertAlmostEqual(play_page.unit(393, 659, 3), 4 / 9)
        self.assertAlmostEqual(play_page.unit(734, 343, 3), 4 / 9)

    def test_a_small_window_keeps_its_own_size_or_half_of_it(self):
        self.assertAlmostEqual(play_page.unit(780, 340, 2), 340 / 720)
        self.assertEqual(play_page.unit(400, 720, 1), 0.5)
        self.assertAlmostEqual(play_page.unit(1600, 900, 1), 1.0)


if __name__ == "__main__":
    unittest.main()
