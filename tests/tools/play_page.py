#!/usr/bin/env python3
"""Play the public page as a phone, by touch alone, in headless Chrome.

Usage: tests/tools/play_page.py [upright] [sideways] [slow] [trouble] [--pictures FOLDER] [--url ADDRESS]

Run scripts/public_page.py first; build/page/ is then served here the way the public
host does it. With --url the page at that address is played instead, such as the public
one. Each part has a browser profile of its own; without a name all of them run.

* upright, sideways: the front page has its button in view. Touch it, begin a new game,
  name the familiar, load the page again, choose Continue, and walk: the save has to go
  on from where it was.
* slow: the same start over a line of 4 Mbit/s, where the page has to tell how far it is.
* trouble: a browser that lacks something, one without scripts, and a page that was
  replaced after it had been opened. Each has to be told in words.

No file may come from another host, and none but the page itself may lack the version in
its name. Any error or warning in Chrome's log fails the run. Needs google-chrome (or
CHROME).
"""

import argparse
import http.server
import re
import sys
import tempfile
import threading
import time
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import urlsplit
from urllib.request import urlopen

from smoke_build import OPENING_LINES, ROOT, Failure, WebGame, expect_clean_log, saved_since, wait_for

PAGE = ROOT / "build/page"
SIZES = {"upright": (390, 844), "sideways": (844, 390)}
# Where to touch, in the pixels of the page: the first line of the start menu without a
# save and with one, the button that ends the naming, and the middle of the ring.
PLACES = {
    "upright": {"new": (195, 110), "continue": (195, 157), "named": (303, 519), "ring": (75, 769)},
    "sideways": {"new": (150, 110), "continue": (150, 157), "named": (554, 275), "ring": (75, 315)},
}
SLOW = 4_000_000  # Bits per second.
# The layouts of src/view/pixel_view.gd, and its letters at half the size.
LAYOUTS = {"upright": (720, 1280), "sideways": (1280, 720)}
HALF, NEARLY_HALF, PIXEL = 0.5, 0.6, 3


def unit(width, height, pixels):
    """The pixels of the page for one unit of the game's interface, as PixelView chooses it
    for a page of this size with `pixels` screen pixels to one of the page. It is 0.5 for both
    SIZES, the size that PLACES was measured in."""
    layout = LAYOUTS["upright" if height > width else "sideways"]
    stretched = min(width / layout[0], height / layout[1]) * pixels
    if HALF <= stretched < NEARLY_HALF:
        scale = HALF
    elif stretched < 1:
        scale = stretched
    else:
        scale = int(stretched * PIXEL + 0.001) / PIXEL
    return scale / pixels


# The front page alone has to be light: without the game, in bytes.
LIGHT = 120_000
# For the thumb, in the pixels of the page.
SMALLEST_BUTTON = 44
START_SECONDS = 180
VERSION = re.compile(r"-([0-9a-f]{12})[-.]")
# Chrome says this about the start of the sound until the page is touched once more.
NO_SOUND_YET = "WARNING: The AudioContext was not allowed to start."
LACKING = {
    "no unpacking": "delete window.DecompressionStream;",
    "no WebGL 2": "HTMLCanvasElement.prototype.getContext = () => null;",
}


class Host(http.server.ThreadingHTTPServer):
    """Serves the page below a folder and sends every file as it is, as the public host. With
    `speed`, in bits per second, for all requests together."""

    _line = threading.Lock()

    def __init__(self, speed=None, page=PAGE):
        super().__init__(("127.0.0.1", 0), Handler)
        self.was_replaced = False
        self.speed = speed
        self.page = page
        threading.Thread(target=self.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server_port}/nokomon/"


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        folder, _, name = self.path.split("?")[0].lstrip("/").partition("/")
        path = self.server.page / (name or "index.html")
        if folder != "nokomon" or path.parent != self.server.page or not path.is_file() or name and self.server.was_replaced:
            self.send_error(404)
            return
        self.send(path.read_bytes(), self.guess_type(path.name))

    def send(self, body, kind):
        """Sends a whole file, over the slow line if there is one."""
        self.send_response(200)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "max-age=600")
        self.end_headers()
        if self.server.speed is None:
            self.wfile.write(body)
            return
        for start in range(0, len(body), 1 << 15):
            chunk = body[start:start + (1 << 15)]
            with self.server._line:
                time.sleep(len(chunk) * 8 / self.server.speed)
            self.wfile.write(chunk)

    def log_message(self, *_args):
        pass


class Relay(http.server.ThreadingHTTPServer):
    """Passes on the page at another address, all files together at `speed` bits per second,
    as Host does it with build/page/. Playwright has no slow line for WebKit and Firefox."""

    _line = Host._line

    def __init__(self, speed, address):
        super().__init__(("127.0.0.1", 0), Passing)
        self.speed, self.address = speed, address
        threading.Thread(target=self.serve_forever, daemon=True).start()
        self.url = f"http://127.0.0.1:{self.server_port}/nokomon/"


class Passing(Handler):
    def do_GET(self):
        folder, _, name = self.path.lstrip("/").partition("/")
        if folder != "nokomon":
            self.send_error(404)
            return
        try:
            with urlopen(self.server.address + name, timeout=60) as answer:
                self.send(answer.read(), answer.headers.get("Content-Type", "application/octet-stream"))
        except HTTPError as fault:
            fault.close()
            self.send_error(fault.code)
        except ConnectionError:
            pass  # The browser went before the file was through.


class Phone(WebGame):
    def __init__(self, work, url, way):
        self.profile = work / "profile"
        self.url = url
        self.size = SIZES[way]
        self.places = PLACES[way]
        self.log = []
        self.asked = []
        self.chrome = None

    def _launch(self):
        super()._launch()
        self._send("Emulation.setDeviceMetricsOverride", width=self.size[0], height=self.size[1], deviceScaleFactor=2, mobile=True)
        self._send("Emulation.setTouchEmulationEnabled", enabled=True, maxTouchPoints=5)

    def _receive(self, message):
        if message.get("method") == "Network.requestWillBeSent":
            self.asked.append(message["params"]["request"]["url"])
        super()._receive(message)

    def close(self):
        if self.chrome and self.chrome.poll() is None:
            self.chrome.kill()
            self.chrome.wait()

    def touch(self, at, to=None, seconds=0.12):
        self._send("Input.dispatchTouchEvent", type="touchStart", touchPoints=[{"x": at[0], "y": at[1]}])
        if to:
            self._send("Input.dispatchTouchEvent", type="touchMove", touchPoints=[{"x": to[0], "y": to[1]}])
        time.sleep(seconds)
        self._send("Input.dispatchTouchEvent", type="touchEnd", touchPoints=[])

    def shown(self, name):
        """What is written on a part of the page, or None while it is hidden."""
        return self._evaluate(f"(e => e && e.getClientRects().length ? e.innerText || ' ' : null)(document.getElementById('{name}'))")

    def open(self):
        self._send("Page.navigate", url=self.url)
        wait_for("the front page", lambda: self._evaluate("document.readyState") == "complete" and self.shown("front"))

    def press_play(self):
        """The middle of the button, which has to be in view without scrolling."""
        x, y, width, height, page_width = self._evaluate(
            "(r => [r.x, r.y, r.width, r.height, document.documentElement.scrollWidth])(document.getElementById('play').getBoundingClientRect())"
        )
        if x < 0 or y < 0 or x + width > self.size[0] or y + height > self.size[1] or height < SMALLEST_BUTTON:
            raise Failure(f"the button is not in view: {width:.0f} x {height:.0f} at {x:.0f}, {y:.0f}")
        if page_width > self.size[0]:
            raise Failure(f"the front page is {page_width} wide on a screen of {self.size[0]}")
        self.touch((x + width / 2, y + height / 2))

    def wait_for_game(self):
        """What the page said meanwhile, as (seconds, share of the bar, words)."""
        begin = time.monotonic()
        said = []
        while self.shown("front"):
            now = time.monotonic() - begin
            words, share = self.shown("say"), self._evaluate("document.getElementById('bar').value")
            if self.shown("again"):
                raise Failure(f"the game did not start: {words}\n" + "\n".join(self.log))
            if now > START_SECONDS:
                raise Failure(f"the game did not start in {START_SECONDS} s; the page says: {words}")
            if not said or said[-1][2] != words:
                said.append((now, share, words))
            time.sleep(0.2)
        print(f"  started {time.monotonic() - begin:.1f} s after the touch")
        time.sleep(3)  # The first pictures of the game.
        return said

    def expect_own_files(self):
        """Every file came from this page and has the one version in its name."""
        home = urlsplit(self.url)
        versions = set()
        for url in self.asked:
            parts = urlsplit(url)
            if parts.scheme in ("data", "blob", "about") or url == self.url:
                continue
            found = VERSION.search(parts.path)
            if parts.netloc != home.netloc or not parts.path.startswith(home.path) or not found:
                raise Failure(f"the page asked for {url}")
            versions.add(found[1])
        if len(versions) != 1:
            raise Failure(f"files of the versions {sorted(versions)}")
        print(f"  {len(self.asked)} requests, all to this host, all of version {versions.pop()}")

    def finish(self):
        self.expect_own_files()
        expect_clean_log([line for line in self.log if not line.startswith(NO_SOUND_YET)])
        self._quit_chrome()


def play(phone, picture):
    phone._launch()
    phone.open()
    picture("front")
    size = phone._evaluate(
        "performance.getEntries().reduce((sum, e) => sum + (e.encodedBodySize || 0), 0)"
    )
    print(f"  the front page is {size / 1000:.0f} kB")
    if not 0 < size < LIGHT:
        raise Failure(f"the front page alone loads {size} bytes")
    phone.press_play()
    phone.wait_for_game()
    if phone.save():
        raise Failure("a new game already has a save")
    picture("menu")
    phone.touch(phone.places["new"])
    time.sleep(3)  # The world is built now.
    picture("words")
    for _line in range(OPENING_LINES):
        phone.touch((phone.size[0] / 2, phone.size[1] * 0.3))
        time.sleep(1)
    picture("naming")
    phone.touch(phone.places["named"])
    first_time, first = wait_for("the save with the familiar's name", phone.save, 20)
    if not first["world"].get("familiar_name"):
        raise Failure(f"the familiar has no name in the save: {first['world']}")

    phone._send("Page.reload")
    time.sleep(1)
    wait_for("the front page again", lambda: phone.shown("play"))
    phone.press_play()
    phone.wait_for_game()
    picture("again")
    phone.touch(phone.places["continue"])
    time.sleep(3)
    for _line in range(5):  # What is left of the first talk.
        phone.touch((phone.size[0] / 2, phone.size[1] * 0.3))
        time.sleep(1)
    ring = phone.places["ring"]
    phone.touch(ring, (ring[0] + 45, ring[1]), 1.5)
    time.sleep(0.5)
    picture("walked")

    def walked():
        saved = saved_since(phone, first_time)
        return saved and saved[1]["player"]["position"][0] > first["player"]["position"][0] + 20 and saved[1]

    second = wait_for("the save after the walk", walked, 30)
    if second["world"].get("familiar_name") != first["world"]["familiar_name"] or len(second["party"]) != len(first["party"]):
        raise Failure(f"the game did not go on from its save:\n{first}\n{second}")
    print(f"  {second['world']['familiar_name']} is still there after a reload, and the player walked from x "
          f"{first['player']['position'][0]:.0f} to {second['player']['position'][0]:.0f}")
    phone.finish()


def play_slowly(phone, picture):
    phone._launch()
    phone._send("Network.emulateNetworkConditions", offline=False, latency=150, downloadThroughput=SLOW / 8, uploadThroughput=SLOW / 32)
    phone.open()
    phone.press_play()
    wait_for("the first third", lambda: phone._evaluate("document.getElementById('bar').value") > 0.33, START_SECONDS)
    picture("loading")
    said = phone.wait_for_game()
    picture("started")
    shares = [share for _now, share, _words in said]
    if len(said) < 10 or shares != sorted(shares):
        raise Failure(f"the page does not tell how far it is: {said}")
    waited = max(later[0] - before[0] for before, later in zip(said, said[1:]))
    print(f"  told {len(said)} times how far it was, at most {waited:.1f} s apart: {said[0][2]!r} to {said[-1][2]!r}")
    phone.finish()


def try_trouble(phone, picture, host):
    phone._launch()

    def expect_words(trouble):
        phone.open()
        picture(trouble.replace(" ", "-"))
        if phone.shown("play") or "browser from 2023" not in (phone.shown("old") or ""):
            raise Failure(f"{trouble}: the page does not say that the browser is too old")
        print(f"  {trouble}: {phone.shown('old')}")

    for trouble, script in LACKING.items():
        added = phone._send("Page.addScriptToEvaluateOnNewDocument", source=script)["identifier"]
        expect_words(trouble)
        phone._send("Page.removeScriptToEvaluateOnNewDocument", identifier=added)
    phone._send("Emulation.setScriptExecutionDisabled", value=True)
    expect_words("no scripts")
    phone._send("Emulation.setScriptExecutionDisabled", value=False)
    phone.expect_own_files()
    expect_clean_log(phone.log)
    if host:
        phone.open()
        host.was_replaced = True
        phone.press_play()
        wait_for("the words about a newer version", lambda: phone.shown("again"), 20)
        picture("replaced")
        if "newer version" not in phone.shown("say"):
            raise Failure(f"a page that was replaced says: {phone.shown('say')}")
        print(f"  replaced: {phone.shown('say')}")
        host.was_replaced = False
        phone._evaluate("document.getElementById('again').click()")
        wait_for("the page to be loaded again", lambda: phone.shown("play"), 20)
    phone._quit_chrome()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("parts", nargs="*", metavar="upright|sideways|slow|trouble")
    parser.add_argument("--pictures", type=Path, help="keep pictures of the page and the game in this folder")
    parser.add_argument("--url", help="play the page at this address instead of build/page/")
    options = parser.parse_args()
    names = ["upright", "sideways", "slow", "trouble"]
    if set(options.parts) - set(names):
        parser.error("the parts are " + ", ".join(names))
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    if not options.url and not (PAGE / "index.html").is_file():
        parser.error("there is no page; run scripts/public_page.py")
    host = None if options.url else Host()
    url = options.url or host.url
    failed = False
    for name in options.parts or names:
        print(f"{name}:", flush=True)
        with tempfile.TemporaryDirectory(prefix="nokomon-page-", ignore_cleanup_errors=True) as work:
            phone = Phone(Path(work), url if url.endswith("/") else url + "/", name if name in SIZES else "upright")

            def picture(moment):
                if options.pictures:
                    phone.picture(options.pictures / f"{name}-{moment}.png")

            try:
                if name == "trouble":
                    try_trouble(phone, picture, host)
                elif name == "slow":
                    play_slowly(phone, picture)
                else:
                    play(phone, picture)
            except Failure as failure:
                failed = True
                print(f"FAIL {name}: {failure}", file=sys.stderr)
                if phone.chrome and phone.chrome.poll() is None:
                    picture("failed")
            finally:
                phone.close()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
