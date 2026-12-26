#!/usr/bin/env python3
"""From the address into the game on a phone, with nothing typed, in a live workshop that asks for no code.

Usage: tests/tools/live_no_code.py [--build FOLDER] [--base COMMIT] [--pictures FOLDER] [--pxl PATH]

Run scripts/build_game.sh web first, or name a web build and the commit that it is of. Two phones of 390 x 844 with
a fresh browser each open the plain address of the real workshop in headless Chrome and touch New Game, once. Each
has to stand in the town then, as a player of its own. The first one loads the page again, and once more after the
workshop has begun anew, and has to be the same player. tests/test_live_rooms.py tries the rules with a small game.
Needs google-chrome (or CHROME), and pxl in PATH or in PXL.
"""
import argparse
import os
from pathlib import Path
import shutil
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/live"), str(ROOT / "tests/tools")]
from play_page import Phone  # noqa: E402
from smoke_build import Failure, wait_for  # noqa: E402
import workshop  # noqa: E402

THIS_COMPUTER = "127.0.0.1"  # stands for the web server in between


def expect(condition, message):
    if not condition:
        raise Failure(message)


class Shop:
    """The workshop of one folder. It can end and begin again at the same address."""

    def __init__(self, work, options):
        self.work, self.options, self.port = work, options, 0
        self.begin()

    def begin(self):
        self.room = workshop.make_room(self.work / "home", ROOT, base=self.options.base, pxl=self.options.pxl)
        self.server = workshop.make_server(self.room, self.options.build, port=self.port, proxy=THIS_COMPUTER, no_code=True)
        self.port, self.house = self.server.server_port, self.server.house
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def end(self):
        self.server.shutdown()
        self.server.server_close()
        for game in list(self.room.games.values()):
            game.line.close()

    def game_of(self, number):
        games = self.house.games_of(number)
        return games[-1] if games else None


def load(phone, shop, number):
    """The game of this player, once the page has it at the start menu."""
    begun, before = time.monotonic(), shop.game_of(number)
    phone._send("Page.navigate", url="about:blank")
    wait_for("the old game to leave", lambda: before is None or not before.is_open)
    phone._send("Page.navigate", url=f"http://{THIS_COMPUTER}:{shop.port}/")
    game = wait_for(f"player {number}", lambda: shop.game_of(number))
    wait_for("the start menu", lambda: game.ask({"do": "state"}).get("state", {}).get("screen") == "start")
    print(f"  player {number} is at the start menu after {time.monotonic() - begun:.1f} s", flush=True)
    time.sleep(1.5)  # The menu comes up.
    return game


def in_the_town(game):
    state = game.ask({"do": "state"}).get("state", {})
    return state.get("screen") != "start" and state.get("place") == "town" and state


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--build", type=Path, default=ROOT / "build/web")
    parser.add_argument("--base", default="HEAD")
    parser.add_argument("--pictures", type=Path, help="keep pictures of the phones in this folder")
    parser.add_argument("--pxl", default=os.environ.get("PXL") or shutil.which("pxl") or "pxl")
    options = parser.parse_args()
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    work, phones, shop = Path(tempfile.mkdtemp(prefix="nokomon-no-code-")), [], None

    def picture(phone, name):
        if options.pictures:
            phone.picture(options.pictures / f"{name}.png")

    try:
        shop = Shop(work, options)
        for number in (1, 2):
            phone = Phone(work / f"phone-{number}", "", "upright")
            phones.append(phone)
            phone.profile.mkdir(parents=True)
            phone._launch()
            game = load(phone, shop, number)
            picture(phone, f"{number}-menu")
            phone.touch(phone.places["new"])
            state = wait_for("the town after one touch", lambda: in_the_town(game))
            picture(phone, f"{number}-town")
            print(f"  one touch later: {state['screen']}, {state['place']}", flush=True)
            asked = phone._evaluate("document.activeElement.tagName")
            expect(asked not in ("INPUT", "TEXTAREA"), "nothing waits for letters")
        expect([player["player"] for player in shop.house.players] == [1, 2], "two devices are two players")
        first = phones[0]
        load(first, shop, 1)
        shop.end()
        shop.begin()
        load(first, shop, 1)
        expect([player["player"] for player in shop.house.players] == [1, 2], "a device is the same player later")
        print("all is well")
        return 0
    except Failure as failure:
        print(f"FAIL: {failure}", file=sys.stderr)
        for number, phone in enumerate(phones, 1):
            print("\n".join(f"  {number} | {line[:300]}" for line in phone.log[-20:]), file=sys.stderr)
            if phone.chrome and phone.chrome.poll() is None:
                picture(phone, f"{number}-failed")
        return 1
    finally:
        for phone in phones:
            phone.close()
        if shop:
            shop.end()
            project, checkout = workshop.Checkout(ROOT), shop.room.checkout
            branch = checkout.branch
            project.git("worktree", "remove", "--force", str(checkout.folder))
            project.git("branch", "-D", branch)
        shutil.rmtree(work)


if __name__ == "__main__":
    sys.exit(main())
