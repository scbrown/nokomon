#!/usr/bin/env python3
"""After scripts/build_game.sh web, run python3 tests/tools/play_report.py."""

import gzip
import json
import os
import subprocess
import tempfile
import time
from pathlib import Path

from smoke_build import (
    ROOT, START_X, BuildHandler, Failure, WebGame, leave_start_menu, meet_familiar,
    saved_since, wait_for,
)

WEB = ROOT / "build/web"
WORDS = "bluefern"


def unexpected(requests, origin, files):
    allowed = {origin} | {origin + name for name in files}
    # DevTools also shows reads of the game's in-memory blobs. They use no network.
    return [(method, url) for method, url in requests
            if method != "GET" or (url not in allowed and not url.startswith("blob:" + origin))]


class Receiver(BuildHandler):
    def do_POST(self):
        self.server.posts.append((self.path, self.rfile.read(int(self.headers["Content-Length"]))))
        self.send_response(201)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(b'{"status":"received"}')


class ReportGame(WebGame):
    KEYS = dict(WebGame.KEYS, F8=("F8", "F8", 119))

    def __init__(self, work):
        super().__init__(work)
        self.requests = []
        self.server.posts = []
        self.server.RequestHandlerClass = Receiver

    def _receive(self, message):
        if message.get("method") == "Network.requestWillBeSent":
            request = message["params"]["request"]
            self.requests.append((request["method"], request["url"]))
        elif message.get("method") == "Network.webSocketCreated":
            self.requests.append(("WebSocket", message["params"]["url"]))
        super()._receive(message)

    def unexpected(self):
        return unexpected(self.requests, self.url, (p.name for p in WEB.iterdir() if p.is_file()))

    def open_game(self, downloads):
        # Only this server bypasses the dead proxy, even for literal IP addresses.
        self._launch("--proxy-server=127.0.0.1:1",
                     f"--proxy-bypass-list=<-loopback>;127.0.0.1:{self.server.server_port}")
        self._send("Browser.setDownloadBehavior", behavior="allow", downloadPath=str(downloads))
        self._send("Network.setCacheDisabled", cacheDisabled=True)
        self._open()

    def check_outbox(self):
        keys = self._evaluate("Object.keys(localStorage).filter(k => k.startsWith('nokomon:reports:'))")
        if keys != []:
            raise Failure(f"expected an empty report outbox, got {keys}")

    def report(self):
        self.key("F8")
        self.pause(0.5)
        for letter in WORDS:
            event = dict(key=letter, code="Key" + letter.upper(), windowsVirtualKeyCode=ord(letter.upper()))
            self._send("Input.dispatchKeyEvent", type="keyDown", text=letter, **event)
            self._send("Input.dispatchKeyEvent", type="keyUp", **event)
        self.key("Return")  # Move from the words to Save or Send.
        self.pause(0.5)
        self.key("Return")
        self.pause(1)

    def resume(self):
        before, _ = self.save()
        leave_start_menu(self, lambda _: None)
        self.key("d", 0.6)
        wait_for("another save after Continue", lambda: saved_since(self, before), 15)
        self.check_outbox()


def play(game, work):
    page = (WEB / "index.html").read_text()
    if "nokomon-reports" in page:
        raise Failure("the exported page already enables reporting")
    game.open_game(work)
    if game.save():
        raise Failure("expected a fresh game")
    leave_start_menu(game, lambda _: None)
    named = meet_familiar(game, lambda _: None)
    game.key("d", 1)
    wait_for("the walk", lambda: saved_since(game, named), 15)
    game.report()
    game.check_outbox()
    report = wait_for("a download", lambda: next(work.glob("nokomon-report-*.json"), None), 10)
    game._open()  # Reload, then restart Chrome with the same profile.
    game.resume()
    game._quit_chrome()
    game.open_game(work)
    game.resume()
    game._quit_chrome()
    print("Without an endpoint:", game.requests)
    if game.unexpected() or game.server.posts:
        raise Failure(f"unexpected traffic: {game.unexpected()}")
    if game.requests.count(("GET", game.url)) != 3:
        raise Failure("expected to observe three page loads")
    if list(work.glob("nokomon-report-*.json")) != [report]:
        raise Failure("expected just one download")
    data = json.loads(report.read_bytes())
    if data["words"] != WORDS or not data["steps"] or data["now"]["save"]["player"]["position"][0] <= START_X:
        raise Failure(f"missing words or walk: {data['words']!r}, {data['steps']}")
    print("Recorded build:", data["game"])
    commit = data["game"]["commit"]
    if not commit or commit.encode() not in (WEB / "index.pck").read_bytes():
        raise Failure("download did not name the build commit")

    # Change just the meta tag. The very same request check must now catch one POST.
    tag = '<meta name="nokomon-reports" content="/reports">'
    BuildHandler.compressed["index.html"] = gzip.compress(page.replace("</head>", tag + "</head>").encode())
    game.requests.clear()
    game.profile = work / "control"
    game.open_game(work)
    leave_start_menu(game, lambda _: None)
    meet_familiar(game, lambda _: None)
    game.report()
    wait_for("a POST", lambda: game.server.posts, 10)
    game.check_outbox()
    game._quit_chrome()
    print("With an endpoint:", game.unexpected())
    if game.unexpected() != [("POST", game.url + "reports")] or len(game.server.posts) != 1:
        raise Failure("the control must trigger exactly one unexpected request")
    path, body = game.server.posts[0]
    if path != "/reports" or json.loads(body)["words"] != WORDS:
        raise Failure("the receiver did not get the report")
    return report


def replay(report, work):
    env = os.environ.copy()
    tools = Path(env.get("NOKOMON_BUILD_TOOLS", ROOT / "build/tools"))
    editor = next(tools.glob("Godot_v*-stable_linux.x86_64"), None)
    if editor:
        env.setdefault("GODOT", str(editor.resolve()))
    for name in ("XDG_DATA_HOME", "XDG_CACHE_HOME", "XDG_CONFIG_HOME"):
        env[name] = str(work / "xdg")
    out = work / "replay"
    subprocess.run([ROOT / "tools/replay/nokomon-replay", report, out], env=env, check=True)
    comparison = (out / "compare.txt").read_text()
    print(comparison.strip())
    if comparison.startswith("DIFFERS first at save.world.clock_seconds:"):
        # Keep this known discrepancy distinct from traffic or import failures.
        raise SystemExit(3)
    if not comparison or not all(line.startswith("SAME:") for line in comparison.splitlines()):
        raise Failure(comparison)


if __name__ == "__main__":
    started = time.monotonic()
    with tempfile.TemporaryDirectory() as folder:
        work = Path(folder)
        game = ReportGame(work)
        try:
            report = play(game, work)
        except Exception:
            print(game.requests, game.log[-10:])
            raise
        finally:
            game.close()
        try:
            replay(report, work)
        finally:
            print(f"Report check took {time.monotonic() - started:.1f}s")
