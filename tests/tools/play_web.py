#!/usr/bin/env python3
"""Play the web build by touch alone in Chrome and with keys alone in Firefox.

Usage: tests/tools/play_web.py [chrome] [firefox] [--pictures FOLDER]

Run scripts/build_game.sh web first. Each browser starts a new game: name the
familiar, talk with the doctor, befriend the Mossling with a treat and give it an
accessory from the satchel. The save in the browser shows whether that worked.
Then a walk is cut short by switching to another tab, and the player must stand
still afterwards. Any error or warning in Chrome's log fails the run.

Chrome shows a 640 x 360 phone with emulated touch, Firefox a 1280 x 720 page.
Both are headless with a profile of their own. Needs google-chrome (or CHROME),
firefox, geckodriver (or GECKODRIVER) and ffmpeg.
"""

import argparse
import base64
import json
import os
import socket
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request
from pathlib import Path

import smoke_build
from smoke_build import Failure, WebGame, expect_clean_log, saved_since, wait_for

SPEED = 220
# This far from the middle of the ring the player goes at a quarter of it.
GENTLE_PUSH = 34
# Between the houses and along the street to the clinic, and from its door by the
# lower path to the clearing of the Mossling.
TO_CLINIC = [(470, 500), (470, 820), (634, 820)]
TO_CLEARING = [(634, 850), (1130, 850), (1130, 470)]
# Where things are on the 1280 x 720 canvas.
RING, HAND, BAG = (150, 570), (1178, 618), (1128, 456)
NEW_GAME = (300, 220)
NAMING_DONE, FRIEND_DONE = (904, 521), (1017, 609)
SORT, BACK, COSMETICS, GOGGLES, USE = (962, 675), (1142, 675), (160, 464), (539, 243), (1019, 586)
SECOND_FRIEND = (514, 210)
OFFER_FOOD = (876, 657)
BESIDE = (640, 60)
# What is dark in the box of a talk with one line, where the clinic has a wooden
# floor, and what is dark beside the clinic's room.
IN_TALK, BESIDE_ROOM = [(700, 598), (900, 598)], [(30, 300), (60, 350)]
NIGHT = (0x17, 0x24, 0x22)
WAYS = {"left": (-1, 0), "right": (1, 0), "up": (0, -1), "down": (0, 1)}
# Chrome says this on a phone about any page with sound that is opened by a link.
# The first tap starts the sound.
NO_SOUND_YET = "WARNING: The AudioContext was not allowed to start."
# Counts how often the page lost the focus or was hidden.
NOTE_LEAVING = """
window.playLeft = [];
window.addEventListener('blur', () => window.playLeft.push('blur'));
document.addEventListener('visibilitychange', () => window.playLeft.push(document.visibilityState));
"""


class TouchGame(WebGame):
    """A phone in landscape: no key is ever sent."""

    name = "chrome-touch"
    leaving_picture = None

    def _launch(self):
        super()._launch()
        self._send("Emulation.setDeviceMetricsOverride", width=640, height=360, deviceScaleFactor=2, mobile=True)
        self._send("Emulation.setTouchEmulationEnabled", enabled=True, maxTouchPoints=5)

    def version(self):
        return self._send("Browser.getVersion")["product"]

    def _touch(self, kind, *points):
        self._send("Input.dispatchTouchEvent", type=kind,
                   touchPoints=[{"x": x / 2, "y": y / 2, "id": index} for index, (x, y) in enumerate(points)])

    def tap(self, at):
        self._touch("touchStart", at)
        time.sleep(0.1)
        self._touch("touchEnd")
        time.sleep(0.4)

    def talk_on(self):
        self.tap(BESIDE)

    def new_game(self):
        self.tap(NEW_GAME)

    def accept_name(self):
        self.tap(NAMING_DONE)

    def accept_friend_name(self):
        self.tap(FRIEND_DONE)

    def hold(self, way, gently=False):
        x, y = WAYS[way]
        push = GENTLE_PUSH if gently else 90
        self._touch("touchStart", RING)
        self._touch("touchMove", (RING[0] + push * x, RING[1] + push * y))

    def let_go(self, _way):
        self._touch("touchEnd")

    def interact(self):
        self.tap(HAND)

    def open_satchel(self):
        self.tap(BAG)

    def sort(self):
        self.tap(SORT)

    def close_satchel(self):
        self.tap(BACK)

    def use_goggles(self):
        for at in (COSMETICS, GOGGLES, USE, SECOND_FRIEND):
            self.tap(at)

    def offer_treat(self):
        self.tap(OFFER_FOOD)

    def leave_and_return(self):
        """Another tab comes to the front. The finger stays on the ring until after."""
        here = self.session
        target = self._send("Target.getTargetInfo")["targetInfo"]["targetId"]
        self.session = None
        other = self._send("Target.createTarget", url="about:blank")["targetId"]
        self._send("Target.activateTarget", targetId=other)
        time.sleep(1)
        self._send("Target.activateTarget", targetId=target)
        self._send("Target.closeTarget", targetId=other)
        self.session = here
        time.sleep(1)
        if self.leaving_picture:
            self.picture(self.leaving_picture)
        self.let_go(None)
        time.sleep(0.4)

    def script(self, code):
        return self._evaluate(code)


class KeyGame(WebGame):
    """Firefox, driven over WebDriver. Neither mouse nor touch is ever sent."""

    name = "firefox-keys"
    ENTER, TAB, ESCAPE = "\ue007", "\ue004", "\ue00c"
    RIGHT = "\ue014"
    WALK = {"left": "a", "right": "d", "up": "w", "down": "s"}

    def _launch(self):
        with socket.socket() as free:
            free.bind(("127.0.0.1", 0))
            port = free.getsockname()[1]
        self.driver_url = f"http://127.0.0.1:{port}"
        self.chrome = self.driver = subprocess.Popen(
            [os.environ.get("GECKODRIVER", "geckodriver"), "--port", str(port)],
            start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        self.session = None
        wait_for("geckodriver", self._is_ready)
        answer = self._post("/session", capabilities={"alwaysMatch": {"moz:firefoxOptions": {
            "args": ["-headless", "--width=1280", "--height=805"],
            "prefs": {"webgl.force-enabled": True},
        }}})
        self.session = answer["sessionId"]
        self.browser = "Firefox/" + answer["capabilities"]["browserVersion"]

    def _is_ready(self):
        try:
            return self._call("GET", "/status")["ready"]
        except (urllib.error.URLError, ConnectionError):
            return False

    def _call(self, method, path, body=None):
        url = self.driver_url + (f"/session/{self.session}" if self.session else "") + path
        data = None if body is None else json.dumps(body).encode()
        request = urllib.request.Request(url, data, {"Content-Type": "application/json"}, method=method)
        try:
            with urllib.request.urlopen(request, timeout=smoke_build.TIMEOUT) as answer:
                return json.load(answer)["value"]
        except urllib.error.HTTPError as error:
            raise Failure(f"{path}: {json.load(error)['value']['message']}") from None
        except TimeoutError:
            raise Failure(f"Firefox did not answer {path}") from None

    def _post(self, path, **body):
        return self._call("POST", path, body)

    def _open(self):
        self._post("/url", url=self.url)
        wait_for("the game to start", lambda: self.script("!document.getElementById('status')"))
        time.sleep(1)

    def version(self):
        return self.browser

    def script(self, code):
        return self._post("/execute/sync", script="return " + code.strip(), args=[])

    def save(self):
        stored = self._post("/execute/async", args=[], script=smoke_build.READ_SAVE.strip() + ".then(arguments[0]);")
        return (stored[0], json.loads(stored[1])) if stored else None

    def picture(self, path):
        Path(path).write_bytes(base64.b64decode(self._call("GET", "/screenshot")))

    def _keys(self, *actions):
        self._post("/actions", actions=[{"type": "key", "id": "keys", "actions": list(actions)}])

    def press(self, *keys):
        for key in keys:
            self._keys({"type": "keyDown", "value": key}, {"type": "pause", "duration": 100},
                       {"type": "keyUp", "value": key}, {"type": "pause", "duration": 300})

    def talk_on(self):
        self.press("f")

    def accept_name(self):
        self.press(self.ENTER)

    new_game = accept_friend_name = accept_name

    def hold(self, way, gently=False):  # A key knows only one speed.
        self._keys({"type": "keyDown", "value": self.WALK[way]})

    def let_go(self, way):
        self._keys({"type": "keyUp", "value": self.WALK[way]})

    interact = talk_on

    def open_satchel(self):
        self.press(self.TAB)

    def sort(self):
        self.press("s")

    def close_satchel(self):
        self.press(self.ESCAPE)

    def use_goggles(self):
        self.press("e", "e", "e", self.RIGHT, self.ENTER, "d", "f")

    def offer_treat(self):
        # Switch is passed over: there is nobody else yet.
        self.press(self.RIGHT, self.RIGHT, self.ENTER)

    def leave_and_return(self):
        """Another tab comes to the front, and the key is let go there."""
        here = self._call("GET", "/window")
        other = self._post("/window/new", type="tab")["handle"]
        self._post("/window", handle=other)
        time.sleep(1)
        self._call("DELETE", "/actions")
        self._call("DELETE", "/window")
        self._post("/window", handle=here)
        time.sleep(0.5)

    def stop(self):
        self._call("DELETE", "")
        self.session = None


def look_up(game):
    """The save as it is now, by sorting a pocket."""
    before = game.save()[0]
    game.open_satchel()
    game.sort()
    _time, save = wait_for("the save", lambda: saved_since(game, before), 15)
    game.close_satchel()
    return save


def is_dark(game, places):
    """Whether the picture has the color of night there. The save does not tell of
    a talk with the doctor, nor whether the player is in the clinic."""
    with tempfile.TemporaryDirectory(prefix="nokomon-look-") as folder:
        shot = Path(folder) / "shot.png"
        game.picture(shot)
        for x, y in places:
            color = subprocess.run(
                ["ffmpeg", "-loglevel", "error", "-i", shot, "-vf", f"crop=1:1:iw*{x}/1280:ih*{y}/720:exact=1",
                 "-f", "rawvideo", "-pix_fmt", "rgb24", "-"],
                check=True, capture_output=True, stdin=subprocess.DEVNULL,
            ).stdout
            if any(abs(seen - wanted) > 8 for seen, wanted in zip(color, NIGHT, strict=True)):
                return False
    return True


def see_doctor(game, picture):
    """In at the clinic's door, over to the desk, and out again. The player is
    stopped by furniture on the way, however long a busy computer holds a key."""
    if is_dark(game, BESIDE_ROOM):
        raise Failure("the clinic is seen where the town is")
    walk(game, "up", 0.8)
    wait_for("the clinic's room", lambda: is_dark(game, BESIDE_ROOM), 10)
    time.sleep(0.5)
    walk(game, "up", 2)  # To the back wall.
    walk(game, "right", 1.2)  # To the cabinet.
    walk(game, "down", 0.8)
    if is_dark(game, IN_TALK):
        raise Failure("a talk is seen where there is none")
    game.interact()
    picture("doctor")
    if not is_dark(game, IN_TALK):
        raise Failure("the doctor does not talk")
    for _line in range(3):  # Two about the letter, at the first talk.
        game.talk_on()
    if is_dark(game, IN_TALK):
        raise Failure("the talk with the doctor does not end")
    walk(game, "down", 1)  # To the front wall, and along it to the mat.
    for _try in range(8):
        walk(game, "left", 0.25)
        walk(game, "down", 0.25)
        time.sleep(0.6)
        if not is_dark(game, BESIDE_ROOM):
            return
    raise Failure("did not find the way out of the clinic")


def walk(game, way, seconds, gently=False):
    game.hold(way, gently)
    time.sleep(seconds)
    game.let_go(way)


def walk_along(game, places, reach=16):
    """From one place to the next, one way after the other. The save tells after
    each walk where the player is."""
    at = look_up(game)["player"]["position"]
    for place in places:
        for axis, (back, forth) in enumerate((("left", "right"), ("up", "down"))):
            share, before = 1.0, 0.0
            for _try in range(16):
                missing = place[axis] - at[axis]
                if abs(missing) <= reach:
                    break
                # A busy computer holds longer than told and draws few pictures, in each of
                # which the player goes far. So go shorter and slower after going too far.
                if missing * before < 0:
                    share /= 2
                before = missing
                walk(game, forth if missing > 0 else back, share * abs(missing) / SPEED, share < 1)
                at = look_up(game)["player"]["position"]
            else:
                raise Failure(f"did not reach {place}, still {missing:.0f} away")


def befriend_mossling(game, picture):
    """It is curious and comes over. The battle, the treat, the summary, its name."""
    joined = lambda: len(game.save()[1]["party"]) > 1
    for attempt in range(6):
        time.sleep(2)
        game.interact()
        time.sleep(4)  # Both come in first.
        picture("battle")
        game.offer_treat()
        try:
            wait_for("the friend", joined, 10)
            break
        except Failure:
            pass
        # Nobody was near yet. Whatever was opened instead is closed by going on.
        game.talk_on()
        # It may wait just out of reach.
        walk(game, "up" if attempt % 2 else "down", 0.15)
    else:
        raise Failure("the Mossling was not befriended")
    time.sleep(3)  # A press before the bars are full only fills them.
    picture("befriended")
    game.talk_on()
    time.sleep(1)
    picture("friend")
    game.accept_friend_name()
    time.sleep(0.5)
    picture("party-explained")
    for _line in range(2):
        game.talk_on()


def play(game, pictures):
    def picture(moment):
        if pictures:
            game.picture(pictures / f"{game.name}-{moment}.png")

    game.start()
    print(f"{game.name}: {game.version()}")
    game.script("(() => {%s})()" % NOTE_LEAVING)
    if game.save():
        raise Failure("a new game already has a save")
    time.sleep(0.5)
    picture("start")
    game.new_game()
    time.sleep(2)  # The world is built now.
    for _line in range(3):
        game.talk_on()
    picture("naming")
    game.accept_name()
    named = wait_for("the save with the familiar's name", game.save, 15)[1]
    if named["world"].get("familiar_name") != "Wick":
        raise Failure(f"the familiar's name is not saved: {named['world']}")
    for _line in range(4):  # One about its name, three about the first friend.
        game.talk_on()
    walk_along(game, TO_CLINIC)
    picture("clinic")
    see_doctor(game, picture)
    print("  named the familiar and finished the talk with the doctor")

    walk_along(game, TO_CLEARING)
    befriend_mossling(game, picture)
    game.open_satchel()
    game.use_goggles()
    time.sleep(0.5)
    picture("satchel")
    worn = wait_for("the worn accessory", lambda: game.save()[1]["party"][1].get("cosmetics"), 15)
    game.close_satchel()
    print(f"  befriended Mossling, which wears {worn}")

    start = look_up(game)["player"]["position"]
    if pictures:
        game.leaving_picture = pictures / f"{game.name}-returned.png"
    game.hold("left")
    time.sleep(0.5)
    game.leave_and_return()
    left = game.script("window.playLeft.join()")
    first = look_up(game)["player"]["position"]
    time.sleep(1)
    second = look_up(game)["player"]["position"]
    if first[0] >= start[0] or not left:
        raise Failure(f"the walk was not cut short: {start} to {first}, page events '{left}'")
    if first != second:
        raise Failure(f"still walking after another tab: {first} to {second}")
    print(f"  stands still after another tab (page events: {left})")
    game.stop()
    expect_clean_log([line for line in game.log if not line.startswith(NO_SOUND_YET)])


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("browsers", nargs="*", metavar="chrome|firefox")
    parser.add_argument("--pictures", type=Path, help="keep pictures of the running game in this folder")
    options = parser.parse_args()
    games = {"chrome": TouchGame, "firefox": KeyGame}
    if any(browser not in games for browser in options.browsers):
        parser.error("the browsers are chrome and firefox")
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    failed = False
    for browser in options.browsers or games:
        with tempfile.TemporaryDirectory(prefix="nokomon-play-", ignore_cleanup_errors=True) as work:
            game = games[browser](Path(work))
            try:
                play(game, options.pictures)
            except Failure as failure:
                failed = True
                print(f"FAIL {browser}: {failure}", file=sys.stderr)
                if options.pictures and game.chrome and game.chrome.poll() is None:
                    game.picture(options.pictures / f"{game.name}-failed.png")
            finally:
                game.close()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
