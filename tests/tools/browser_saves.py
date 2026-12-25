#!/usr/bin/env python3
"""Try the web build's saves in a browser that makes trouble.

Usage: tests/tools/browser_saves.py [--pictures FOLDER]

Run scripts/build_game.sh web first. In headless Chrome with a profile of its own:

* Two tabs play the same game. The one that is behind must not replace what the
  other one saved, and can go on after a reload.
* A browser that forbids storage: the player is told before playing.
* A browser with no room left: says what the page reports. The game cannot know
  it yet, so this part only prints.
"""

import argparse
import sys
import tempfile
import time
from pathlib import Path

from smoke_build import (
    OPENING_LINES,
    NOTE_START, SIZE, Failure, WebGame, leave_start_menu, meet_familiar, satchel_key, saved_since, wait_for,
)

FORBID_STORAGE = """
IDBFactory.prototype.open = () => { throw new DOMException('denied', 'SecurityError') };
Object.defineProperty(window, 'localStorage', { get() { throw new DOMException('denied', 'SecurityError') } });
"""


class Browser(WebGame):
    """WebGame with more than one tab."""

    def open_tab(self, before_page=""):
        self.session = None
        target = self._send("Target.createTarget", url="about:blank")["targetId"]
        self.session = self._send("Target.attachToTarget", targetId=target, flatten=True)["sessionId"]
        for domain in ("Page", "Runtime", "Log", "Network"):
            self._send(domain + ".enable")
        self._send("Emulation.setDeviceMetricsOverride", width=SIZE[0], height=SIZE[1], deviceScaleFactor=1, mobile=False)
        self._send("Emulation.setFocusEmulationEnabled", enabled=True)
        self._send("Page.addScriptToEvaluateOnNewDocument", source=before_page + NOTE_START)
        self._send("Page.bringToFront")
        self._open()
        return self.session

    def go_to(self, tab):
        self.session = tab
        self._send("Page.bringToFront")
        time.sleep(0.5)

    def sort_the_satchel(self):
        """This saves. Leaves the satchel open, where a refusal is told."""
        self.key(satchel_key())
        time.sleep(0.7)
        self.key("s")
        time.sleep(1.5)


def place(game):
    return game.save()[1]["player"]["position"][0]


def try_two_tabs(game, picture):
    game._launch()
    first = game.open_tab()
    leave_start_menu(game, lambda _moment: None)
    named_time = meet_familiar(game, lambda _moment: None)
    start = place(game)

    second = game.open_tab()
    leave_start_menu(game, lambda _moment: None)
    game.key("d", 1.5)
    game.sort_the_satchel()
    wait_for("the save of the second tab", lambda: saved_since(game, named_time), 15)
    saved_time = game.save()[0]
    gone_on = place(game)
    if gone_on < start + 20:
        raise Failure(f"the player did not walk in the second tab: {start} -> {gone_on}")

    game.go_to(first)
    game.sort_the_satchel()
    picture("two-tabs-behind")
    left = place(game)
    print(f"  two tabs: started at x {start:.0f}, the second tab saved x {gone_on:.0f}, after the first tab x {left:.0f}")
    if saved_since(game, saved_time):
        raise Failure("the tab that was behind saved")
    if left != gone_on:
        raise Failure("the tab that was behind replaced the save of the other one")

    # Or the page that is about to go would count as started.
    game._evaluate("window.smokeStarted = null")
    game._send("Page.reload")
    wait_for("the reloaded page", lambda: game._evaluate("window.smokeStarted"))
    leave_start_menu(game, lambda _moment: None)
    before = game.save()[0]
    game.sort_the_satchel()
    wait_for("a save after the reload", lambda: saved_since(game, before), 15)
    if place(game) != gone_on:
        raise Failure("the reloaded tab did not go on from the last save")
    print("  two tabs: after a reload the first tab goes on from there and saves")
    game._quit_chrome()


def try_forbidden_storage(game, picture):
    game._launch()
    game.log.clear()
    game.open_tab(FORBID_STORAGE)
    time.sleep(1)
    picture("storage-forbidden")
    leave_start_menu(game, lambda _moment: None)
    time.sleep(1)
    picture("storage-forbidden-playing")
    errors = [line for line in game.log if "SCRIPT ERROR" in line]
    if errors:
        raise Failure("\n".join(errors))
    print("  storage forbidden: the game plays, see the pictures for the notice")
    game._quit_chrome()


def try_full_storage(game, _picture):
    game._launch()
    game.log.clear()
    game.open_tab()
    game._send("Storage.overrideQuotaForOrigin", origin=game.url, quotaSize=1)
    leave_start_menu(game, lambda _moment: None)
    time.sleep(0.5)
    for _line in range(OPENING_LINES):
        game.key("f")
        time.sleep(0.5)
    game.key("Return")
    time.sleep(3)
    said = [line for line in game.log if "ERROR" in line]
    print(f"  storage full: saved: {game.save() is not None}; the page says: {said[:2]}")
    game._quit_chrome()


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--pictures", type=Path)
    pictures = parser.parse_args().pictures
    failed = False
    for attempt in (try_two_tabs, try_forbidden_storage, try_full_storage):
        with tempfile.TemporaryDirectory(prefix="nokomon_browser_") as work:
            game = Browser(Path(work))

            def picture(moment):
                if pictures:
                    pictures.mkdir(parents=True, exist_ok=True)
                    game.picture(pictures / f"{moment}.png")

            try:
                attempt(game, picture)
            except Failure as failure:
                failed = True
                print(f"FAILED {attempt.__name__}: {failure}")
            finally:
                game.close()
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
