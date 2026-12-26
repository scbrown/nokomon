#!/usr/bin/env python3
"""Play the public page as a phone in the engines of Safari and Firefox, by touch alone.

Usage: tests/tools/play_engines.py [webkit] [firefox] [chromium] [--way upright|sideways]
           [--url ADDRESS] [--page FOLDER] [--slow] [--stay SECONDS] [--pictures FOLDER]

Run scripts/public_page.py first; build/page/ is then served here as the public host does it.
With --url the page at that address is played instead. Without names it is WebKit, which every
browser on an iPhone uses, and Firefox. tests/tools/play_page.py is the same for Chrome and
looks closer at the page itself.

It asks, for each engine and each way to hold the phone: does the page load, does the game
start, is there no sound before the first tap and some after it, does the storyteller speak,
is the ring in view, does a double tap zoom or a swipe scroll, does the game follow when the
phone is turned, does it stand still and come back when the page was hidden, does the sound
come back after an interruption, and does the game go on from its save after a reload.

--slow gives the page 4 Mbit/s, also the one at --url. --stay stands in the town for so long and
measures the memory.

Needs Playwright and its browsers, which the repository does not have. They can be anywhere:

    export PLAYWRIGHT_BROWSERS_PATH=/some/folder
    uv run --with playwright playwright install webkit firefox
    uv run --with playwright tests/tools/play_engines.py

This is not an iPhone: design/verification/public-page/engines.md says what it cannot show.
"""

import argparse
import json
import sys
import time
from pathlib import Path

from playwright.sync_api import Error, sync_playwright

from play_page import PAGE, PLACES, START_SECONDS, Host, Relay, SMALLEST_BUTTON, unit
from smoke_build import OPENING_LINES, READ_SAVE, Failure

# What the page has of the screen between the bars of the browser: an iPhone 15 in Safari, and a
# common Android phone in Firefox. A phone held sideways has very little height.
SIZES = {
    "webkit": {"upright": (393, 659), "sideways": (734, 343)},
    "firefox": {"upright": (412, 780), "sideways": (780, 340)},
}
PIXELS = {"webkit": 3}
IPHONE = ("Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) "
          "Version/26.0 Mobile/15E148 Safari/604.1")
SLOW = 4_000_000  # Bits per second.
# What an engine says about every page of Godot 4.7.1: the sound before the first tap,
# WebKit's word on each WebGL extension that Godot enables, which changes nothing, and
# Firefox's on the old form of WebAssembly's exceptions, which Godot's build has, and on
# Godot's drawing, which only costs time.
NOISE = ("AudioContext was", "non-portable extension enabled", "'try' instruction is deprecated",
         "without vertex attrib 0 array enabled")
LINE_SECONDS = 1.2
LOUD = 0.001

# Runs before the page: notes each sound, the state of the browser's sound and the memory
# that the unpacked sounds and the game take.
NOTE = """
(() => {
  const note = window.note = {states: [], started: [], made: 0, alive: [], now: 0, loudest: 0, memory: () => 0, context: null};
  const Context = window.AudioContext;
  window.AudioContext = class extends Context {
    constructor(...options) {
      super(...options);
      note.context = this;
      note.states.push(this.state);
      this.addEventListener('statechange', () => note.states.push(this.state));
    }
    createBuffer(channels, frames, rate) {
      const buffer = super.createBuffer(channels, frames, rate);
      note.made += channels * frames * 4;
      note.alive.push(new WeakRef(buffer));
      return buffer;
    }
  };
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    if (target === this.context.destination) {
      const meter = this.context.createAnalyser();
      const values = new Float32Array(meter.fftSize);
      connect.call(this, meter);
      setInterval(() => {
        meter.getFloatTimeDomainData(values);
        note.now = values.reduce((top, value) => Math.max(top, Math.abs(value)), 0);
        note.loudest = Math.max(note.loudest, note.now);
      }, 100);
    }
    return connect.call(this, target, ...rest);
  };
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...when) {
    note.started.push(this.buffer ? this.buffer.duration : 0);
    return start.apply(this, when);
  };
  for (const name of ['instantiate', 'instantiateStreaming']) {
    const own = WebAssembly[name];
    if (!own) continue;
    WebAssembly[name] = async (...what) => {
      const made = await own.apply(WebAssembly, what);
      const memory = Object.values((made.instance || made).exports).find((value) => value instanceof WebAssembly.Memory);
      if (memory) note.memory = () => memory.buffer.byteLength;
      return made;
    };
  }
})();
"""
# What Safari has on an iPhone, and its engine does not have elsewhere: a sign whether the page
# was opened from the Home Screen, and no full screen but for films.
LIKE_AN_IPHONE = """
Object.defineProperty(navigator, 'standalone', {value: false});
for (const name of ['fullscreenEnabled', 'webkitFullscreenEnabled'])
  Object.defineProperty(Document.prototype, name, {configurable: true, get: () => false});
"""
# In MB: the game's own memory, all sounds that were ever unpacked or copied, and those that
# are not yet given back.
MEMORY = """
[note.memory(), note.made, note.alive.map((one) => one.deref()).reduce((sum, one) => sum + (one ? one.length * one.numberOfChannels * 4 : 0), 0)]
  .map((bytes) => Math.round(bytes / 1e5) / 10)
"""
# An engine without a screen never hides a page, so this says it in its place.
HIDE = """(hidden) => {
  Object.defineProperty(document, 'hidden', {configurable: true, get: () => hidden});
  Object.defineProperty(document, 'visibilityState', {configurable: true, get: () => hidden ? 'hidden' : 'visible'});
  document.dispatchEvent(new Event('visibilitychange'));
}"""


class Game:
    def __init__(self, name, way, context, url, picture):
        self.name, self.way, self.url, self.picture = name, way, url, picture
        self.width, self.height = SIZES.get(name, SIZES["firefox"])[way]
        self.log = []
        self.answers = []
        self.page = context.new_page()
        self.page.on("console", lambda message: self.log.append(f"{message.type}: {message.text}"))
        self.page.on("pageerror", lambda error: self.log.append(f"error: {error}"))

    def answer(self, question, good, words=""):
        self.answers.append((question, good, words))
        print(f"  {'yes ' if good else 'NO  '} {question}{': ' if words else ''}{words}", flush=True)

    def ask(self, expression):
        return self.page.evaluate(expression)

    def at(self, x, y):
        """A place or a distance in the interface, as play_page.py has it for a phone of 390 x 844
        or 844 x 390. The game draws its interface in whole pixels of the screen, so a page
        a little smaller than those may get a much smaller one."""
        size = unit(self.width, self.height, PIXELS.get(self.name, 2)) / unit(390, 844, 2)
        return x * size, y * size

    def menu(self, line):
        """A line of the start menu, which stands in the middle of a phone held upright."""
        x, y = self.at(*PLACES[self.way][line])
        return (self.width / 2 if self.way == "upright" else x), y

    def tap(self, x, y):
        self.page.touchscreen.tap(x, y)

    def go_on(self, lines):
        for _line in range(lines):
            self.tap(self.width / 2, self.height * 0.3)
            time.sleep(LINE_SECONDS)

    def open(self):
        self.page.goto(self.url)
        self.page.wait_for_selector("#play")

    def start(self):
        begin = time.monotonic()
        self.page.tap("#play")
        front = "document.getElementById('front')"
        try:
            self.page.wait_for_function(f"{front}.hidden || document.getElementById('bar').hidden", timeout=START_SECONDS * 1000)
        except Error:
            raise Failure(f"no game after {START_SECONDS} s: {self.page.inner_text('#say')}") from None
        if not self.ask(front + ".hidden"):
            raise Failure(self.page.inner_text("#say"))
        seconds = time.monotonic() - begin
        time.sleep(3)
        return seconds

    def save(self):
        stored = self.ask(READ_SAVE.strip())
        return json.loads(stored[1]) if stored else None

    def stands_still(self, seconds=3):
        """Pictures of a moving world over some seconds."""
        first = self.page.screenshot()
        for _moment in range(4):
            time.sleep(seconds / 4)
            if self.page.screenshot() != first:
                return False
        return True


def play(game, narration, stay):
    game.open()
    game.picture("front")
    box = game.page.locator("#play").bounding_box()
    game.answer("The page fits, and its button is in view", box["y"] + box["height"] <= game.height and box["height"] >= SMALLEST_BUTTON
                and game.ask("document.documentElement.scrollWidth") <= game.width, f"{game.width} x {game.height}")
    game.answer("The game unpacks and starts", True, f"{game.start():.1f} s")
    game.picture("menu")
    early = game.ask("[note.context.state, note.started.length]")
    game.answer("Silent before the first tap", early[1] == 0, f"the browser's sound is {early[0]}")

    game.tap(*game.menu("new"))
    time.sleep(5)
    game.picture("words")
    state, loudest, started = game.ask("[note.context.state, note.loudest, note.started]")
    game.answer("Sound after it", state == "running" and loudest > LOUD, f"{state}, {len(started)} begun, peak {loudest:.3f}")
    game.go_on(OPENING_LINES)
    middle = (game.width / 2, game.height / 2)
    offset = (108, 97) if game.way == "upright" else (132, 80)
    game.tap(*(center + part for center, part in zip(middle, game.at(*offset))))
    time.sleep(2)
    if narration:
        spoken = [length for length in game.ask("note.started") if any(abs(length - line) < 0.02 for line in narration)]
        game.answer("The storyteller speaks", bool(spoken), f"{len(spoken)} lines, the first of {spoken[0]:.1f} s" if spoken else "")
    game.go_on(8)
    first = game.save()
    game.answer("The game is saved", bool(first and first["world"].get("familiar_name")))
    game.picture("town")

    # A browser with a screen zooms on the second tap, and scrolls or draws the page down for a swipe.
    game.tap(*middle)
    game.tap(*middle)
    time.sleep(0.5)
    moved = game.ask("[visualViewport.scale, scrollX, scrollY, getComputedStyle(document.getElementById('canvas')).touchAction, "
                     "getComputedStyle(document.documentElement).touchAction]")
    game.answer("A double tap neither zooms nor scrolls", moved[:3] == [1, 0, 0], f"touch-action {moved[3]} on the game, {moved[4]} on the page")

    game.page.set_viewport_size({"width": game.height, "height": game.width})
    time.sleep(2)
    turned = game.ask("[canvas.clientWidth, canvas.clientHeight, innerWidth, innerHeight].map(Math.round)".replace("canvas", "document.getElementById('canvas')"))
    game.picture("turned")
    game.answer("The game follows when the phone is turned", turned[:2] == turned[2:], f"{turned[0]} x {turned[1]}")
    game.page.set_viewport_size({"width": game.width, "height": game.height})
    time.sleep(2)

    # The familiar rests at times, so a still picture alone may be luck: the game stands still
    # because it lost the focus, see InputGuard.
    focus = "document.activeElement === document.getElementById('canvas')"
    had = game.ask(focus)
    game.page.evaluate(HIDE, True)
    time.sleep(1.5)
    game.picture("hidden")
    kept = game.ask(focus)
    game.answer("It stands still while the page is hidden", had and not kept and game.stands_still(),
                "the game keeps the focus" if kept else "" if had else "the game had no focus before")
    game.page.evaluate(HIDE, False)
    time.sleep(1)
    # As a call or the lock screen does it.
    game.ask("note.context.suspend()")
    time.sleep(0.5)
    game.tap(game.width / 2, game.height - 3)
    time.sleep(1.5)
    game.answer("The sound comes back with a tap", game.ask("note.context.state") == "running")
    game.picture("returned")

    if stay:
        time.sleep(stay)
    memory, made, alive = game.ask(MEMORY)
    game.answer("Memory", True, f"the game {memory:.0f} MB, sounds unpacked or copied so far {made:.0f} MB, of them still there {alive:.0f} MB")

    game.page.reload()
    game.page.wait_for_selector("#play")
    game.start()
    game.picture("again")
    saved = game.ask(READ_SAVE.strip())[0]
    game.tap(*game.menu("continue"))
    time.sleep(3)
    game.picture("continued")
    # The save is there with or without Continue. Only the game, not the start menu, saves
    # again when it loses the focus.
    game.page.evaluate(HIDE, True)
    time.sleep(1.5)
    game.page.evaluate(HIDE, False)
    again = game.ask(READ_SAVE.strip())
    second = json.loads(again[1]) if again else None
    game.answer("The game goes on after a reload", bool(first and second) and again[0] > saved
                and second["world"]["familiar_name"] == first["world"]["familiar_name"],
                "" if again and again[0] > saved else "the start menu is still there")
    faults = sorted({line for line in game.log if line.startswith(("error", "warning")) and not any(part in line for part in NOISE)})
    game.answer("No error and no warning in the log", not faults, "".join(f"\n       {line[:300]}" for line in faults))


def play_slowly(game):
    game.open()
    begin = time.monotonic()
    game.page.tap("#play")
    said = []
    while not game.ask("document.getElementById('front').hidden"):
        now, words = time.monotonic() - begin, game.page.inner_text("#say")
        if now > START_SECONDS or game.page.is_visible("#again"):
            raise Failure(f"after {now:.0f} s the page says: {words}")
        if not said or said[-1][1] != words:
            said.append((now, words))
            if len(said) == 20:
                game.picture("slow")
        time.sleep(0.2)
    waited = max(later[0] - before[0] for before, later in zip(said, said[1:]))
    game.answer("On a slow line the page says how far it is", len(said) > 10 and waited < 5,
                f"{time.monotonic() - begin:.0f} s, at most {waited:.1f} s without news")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("engines", nargs="*", metavar="webkit|firefox|chromium")
    parser.add_argument("--way", choices=("upright", "sideways"), help="hold the phone only this way")
    parser.add_argument("--url", help="play the page at this address instead of build/page/")
    parser.add_argument("--page", type=Path, default=PAGE, help="another folder than build/page/")
    parser.add_argument("--slow", action="store_true", help="only start, on a slow line")
    parser.add_argument("--stay", type=float, default=0.0, metavar="SECONDS", help="stand in the town before the memory is measured")
    parser.add_argument("--narration", type=Path, help="the list.json of the sound pack in the page, to know the voice by its lengths")
    parser.add_argument("--pictures", type=Path, help="keep pictures in this folder")
    options = parser.parse_args()
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    if not options.url and not (options.page / "index.html").is_file():
        parser.error("there is no page; run scripts/public_page.py")
    narration = []
    if options.narration:
        narration = [entry["seconds"] for name, entry in json.loads(options.narration.read_text()).items() if name.startswith("narration/")]
    if options.url:
        address = options.url if options.url.endswith("/") else options.url + "/"
        url = Relay(SLOW, address).url if options.slow else address
    else:
        url = Host(SLOW if options.slow else None, options.page.resolve()).url
    failed = False
    with sync_playwright() as playwright:
        for name in options.engines or ("webkit", "firefox"):
            browser = getattr(playwright, name).launch(
                args=["--password-store=basic"] if name == "chromium" else []
            )
            for way in [options.way] if options.way else ("upright", "sideways"):
                print(f"{name} {browser.version}, {way}:", flush=True)
                width, height = SIZES.get(name, SIZES["firefox"])[way]
                more = {} if name == "firefox" else {"is_mobile": True}
                if name == "webkit":
                    more["user_agent"] = IPHONE
                context = browser.new_context(viewport={"width": width, "height": height}, has_touch=True,
                                              device_scale_factor=PIXELS.get(name, 2), **more)
                context.add_init_script(NOTE)
                if name == "webkit":
                    context.add_init_script(LIKE_AN_IPHONE)

                def picture(moment):
                    if options.pictures:
                        game.page.screenshot(path=options.pictures / f"{name}-{way}-{moment}.png")

                game = Game(name, way, context, url if url.endswith("/") else url + "/", picture)
                try:
                    if options.slow:
                        play_slowly(game)
                    else:
                        play(game, narration, options.stay)
                    failed |= not all(good for _question, good, _words in game.answers)
                except Failure as failure:
                    failed = True
                    print(f"FAIL {name} {way}: {failure}\n" + "\n".join(game.log), file=sys.stderr)
                    picture("failed")
                context.close()
            browser.close()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
