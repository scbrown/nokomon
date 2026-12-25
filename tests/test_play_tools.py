"""The hosts of the tools that play the page in browsers (standard library only): the page in
build/page/, and a page at another address over the same slow line."""
from pathlib import Path
import sys
import tempfile
import time
import unittest
from urllib.error import HTTPError
from urllib.request import urlopen

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent / "tools"))
import play_page  # noqa: E402

SPEED = 2_000_000  # Bits per second.


def stop(server):
    server.shutdown()
    server.server_close()


def fetch(url):
    with urlopen(url, timeout=30) as answer:
        return answer.read(), answer.headers["Content-Type"]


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


if __name__ == "__main__":
    unittest.main()
