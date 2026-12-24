#!/usr/bin/env python3
"""Start the builds in build/ and play them for a moment.

Usage: tests/tools/smoke_build.py [web] [linux] [--tones] [--pictures FOLDER]

Run scripts/build_game.sh first. For each build this checks, from inside the
exported game, that every resource of the project is there. Then it plays the
untouched build with real key presses: choose New Game, name the familiar, walk right, open the
satchel, sort a pocket (which saves), quit, start again, choose Continue, and save again without walking. The
second save must equal the first, so the position was kept. Any error or warning
in the log fails the run.

With --tones the builds must have been made with the pack of tests/tools/tone_pack.py.
Then this plays the opening and walks to the first creature, and measures whether the
voice and the call of the pack come out of the game. Without it neither may be heard.

The web build runs in headless Chrome, the Linux build on a private Xvfb
display. Neither uses the desktop, a player's save or a browser profile. Needs
google-chrome (or CHROME) for web; Xvfb, xdotool and ffmpeg for Linux. The
Windows build cannot be run here.
"""

import argparse
import base64
import gzip
import http.server
import json
import os
import pty
import queue
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHECKER = Path(__file__).with_suffix(".gd")
LISTENER = Path(__file__).with_name("smoke_hear.gd")
SHIPPED_FOLDERS = ("assets", "src")
# Everything else in those folders must be in the game.
SOURCE_ONLY = {"", ".aseprite", ".import", ".md", ".txt", ".uid"}
SIZE = (1280, 720)
START_X = 430
# So much time may pass between two saves, on a busy computer as well.
CLOCK_SECONDS = 30
TIMEOUT = 60
# At least so many seconds of each tone. A busy browser measures it only now and then.
HEARD_SECONDS = 0.2
COLOR = re.compile(r"\x1b\[[0-9;]*m")
# Software drawing on the virtual display has no V-Sync; not the game's doing.
NO_VSYNC = (
    "WARNING: Could not set V-Sync mode, as changing V-Sync mode is not supported by the graphics driver."
)
# Chrome's note to itself, now and then, that reading a picture back is slow. Nothing is wrong.
SLOW_READ = re.compile(r"GL Driver Message \(OpenGL, Performance, [^)]*\): GPU stall due to ReadPixels")
PROBLEM = re.compile(r"\b(ERROR|WARNING)\b|Parse Error|Assertion failed")
# Godot key code -> the name xdotool uses, and the DevTools name, code and number.
SPECIAL_KEYS = {
    4194306: ("Tab", "Tab", "Tab", 9),
    4194308: ("BackSpace", "Backspace", "Backspace", 8),
}
# Bits per second of the home connection that the web build is timed with.
HOME_CONNECTION = 20_000_000


class Failure(Exception):
    pass


def wait_for(what, check, timeout=TIMEOUT):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        result = check()
        if result:
            return result
        time.sleep(0.1)
    raise Failure(f"timed out waiting for {what}")


def satchel_key():
    """The first key the project binds to the satchel."""
    project = (ROOT / "project.godot").read_text()
    binding = project.split("\nopen_inventory={", 1)[1].split("\n}", 1)[0]
    code = int(re.search(r'"physical_keycode":(\d+)', binding)[1])
    if code not in SPECIAL_KEYS:
        raise Failure(f"add key {code}, which opens the satchel, to SPECIAL_KEYS")
    return SPECIAL_KEYS[code][0]


def shipped_files():
    """Every file the game must hold, as res:// paths."""
    files = [
        path for folder in SHIPPED_FOLDERS for path in (ROOT / folder).rglob("*")
        if path.is_file() and path.suffix not in SOURCE_ONLY
    ]
    return sorted("res://" + path.relative_to(ROOT).as_posix() for path in files)


def checker_override(script_path):
    """An override.cfg that adds the checker to an exported game."""
    files = ", ".join(json.dumps(path) for path in shipped_files())
    return (
        f'[autoload]\nSmokeBuild="*{script_path}"\n'
        f"[smoke]\nfiles=PackedStringArray({files})\n"
    )


def expect_clean_log(log):
    problems = [line for line in log if PROBLEM.search(line) and line != NO_VSYNC and not SLOW_READ.search(line)]
    if problems:
        raise Failure("errors in the log:\n" + "\n".join(problems))


def expect_checker_passed(log):
    lines = [line for line in log if line.startswith("smoke: ")]
    print("\n".join("  " + line for line in lines))
    if not lines or not lines[-1].endswith(" 0 failure(s)"):
        raise Failure("resources are missing from the exported game")


class LinuxGame:
    """The Linux build on its own virtual display."""

    def __init__(self, work):
        self.data = work / "data"
        self.data.mkdir()
        self.log = []
        read, write = os.pipe()
        self.xvfb = subprocess.Popen(
            ["Xvfb", "-displayfd", str(write), "-screen", "0", "%dx%dx24" % SIZE, "-nolisten", "tcp"],
            pass_fds=[write], stderr=subprocess.DEVNULL,
        )
        os.close(write)
        with os.fdopen(read) as pipe:
            display = pipe.readline().strip()
        if not display:
            raise Failure("Xvfb did not start")
        # Nothing that leads to the desktop session.
        hidden = ("WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "XAUTHORITY")
        self.env = {key: value for key, value in os.environ.items() if key not in hidden}
        self.env.update(DISPLAY=":" + display, LIBGL_ALWAYS_SOFTWARE="1", XDG_SESSION_TYPE="x11")
        for name in ("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
            self.env[name] = str(self.data)

    def check_contents(self, work):
        copy = work / "checked"
        shutil.copytree(ROOT / "build/linux", copy)
        (copy / "override.cfg").write_text(checker_override(CHECKER))
        result = subprocess.run(
            [copy / "nokomon.x86_64", "--headless"], env=self.env, text=True, timeout=TIMEOUT,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        log = result.stdout.splitlines()
        expect_checker_passed(log)
        expect_clean_log(log)

    def launch(self, folder, *arguments):
        """Start the build in `folder` and collect its log."""
        # A release build holds back what it prints to a pipe, but not to a terminal.
        terminal, output = pty.openpty()
        self.game = subprocess.Popen(
            [folder / "nokomon.x86_64", "--display-driver", "x11", "--audio-driver", "Dummy", *arguments],
            env=self.env, stdin=subprocess.DEVNULL, stdout=output, stderr=output,
        )
        os.close(output)

        def read_log():
            with open(terminal, errors="replace") as lines:
                try:
                    for line in lines:
                        self.log.append(COLOR.sub("", line).rstrip())
                except OSError:
                    pass  # How a terminal reports that the game has ended.

        self.reader = threading.Thread(target=read_log, daemon=True)
        self.reader.start()

    def start(self):
        before = len(self.log)
        self.launch(ROOT / "build/linux", "--max-fps", "60", "--print-fps")
        # Printed once a second. The first can come while the splash still shows.
        wait_for("the first frames", lambda: sum("Project FPS" in line for line in self.log[before:]) > 2)
        self._xdotool("search", "--class", "Nokomon", "windowfocus")

    def start_listening(self, work):
        """Start a copy of the build that prints what it hears."""
        copy = work / "listening"
        shutil.copytree(ROOT / "build/linux", copy)
        (copy / "override.cfg").write_text(f'[autoload]\nSmokeHear="*{LISTENER}"\n')
        self.launch(copy, "--max-fps", "60", "--print-fps")
        wait_for("the first frames", lambda: sum("Project FPS" in line for line in self.log) > 2)
        self._xdotool("search", "--class", "Nokomon", "windowfocus")

    def tones(self):
        """Tone -> for how many seconds it was heard."""
        found = [re.fullmatch(r"smoke: heard the tone of the (\w+) for ([\d.]+) s", line) for line in self.log]
        return {match[1]: float(match[2]) for match in found if match}

    def _xdotool(self, *args):
        return subprocess.run(
            ["xdotool", *args], env=self.env, text=True, check=True, stdout=subprocess.PIPE
        ).stdout

    def key(self, name, seconds=0.1):
        self._xdotool("keydown", name)
        time.sleep(seconds)
        self._xdotool("keyup", name)

    def pause(self, seconds):
        time.sleep(seconds)

    def picture(self, path):
        subprocess.run(
            ["ffmpeg", "-loglevel", "error", "-y", "-f", "x11grab", "-draw_mouse", "0", "-video_size", "%dx%d" % SIZE,
             "-i", self.env["DISPLAY"], "-frames:v", "1", "-update", "1", path],
            check=True, stdin=subprocess.DEVNULL,
        )

    def save(self):
        """When the game was last saved, and the save; None without one."""
        path = self.data / "godot/app_userdata/Nokomon/save.json"
        if not path.exists():
            return None
        return path.stat().st_mtime_ns, json.loads(path.read_text())

    def stop(self):
        if self.game.poll() is not None:
            raise Failure(f"the game ended by itself with exit {self.game.returncode}")
        self.game.terminate()
        self.game.wait(timeout=20)
        self.reader.join(5)

    def close(self):
        if getattr(self, "game", None) and self.game.poll() is None:
            self.game.kill()
        self.xvfb.terminate()
        self.xvfb.wait()


class BuildHandler(http.server.SimpleHTTPRequestHandler):
    """Serves build/web compressed, as web hosts do, plus pages that add files to the game."""

    compressed = {}
    # Files by name that are not in the build, and pages: the names of the added
    # files that the game gets, and its command line.
    added = {}
    pages = {}
    # Bits per second for all requests together; None does not hold back.
    speed = None
    _line = threading.Lock()

    def do_GET(self):
        name = self.path.split("?")[0].lstrip("/") or "index.html"
        if name in self.pages:
            files, arguments = self.pages[name]
            body = (ROOT / "build/web/index.html").read_text()
            start = "const engine = new Engine(GODOT_CONFIG);"
            if body.count(start) != 1 or body.count('"args":[]') != 1:
                self.send_error(500, "index.html does not start the engine as expected")
                return
            added = "".join(f"\nengine.preloadFile('{file}', '/{file}');" for file in files)
            body = body.replace(start, start + added).replace('"args":[]', '"args":' + json.dumps(arguments)).encode()
        elif name in self.added:
            body = self.added[name]
        elif name in self.compressed:
            body = self.compressed[name]
        else:
            self.send_error(404)
            return
        self.send_response(200)
        self.send_header("Content-Type", self.guess_type(name))
        self.send_header("Content-Length", str(len(body)))
        if name in self.compressed:
            self.send_header("Content-Encoding", "gzip")
        self.end_headers()
        if self.speed is None:
            self.wfile.write(body)
            return
        # Chrome's own throttling is far slower than the speed it is given.
        for start in range(0, len(body), 1 << 15):
            chunk = body[start:start + (1 << 15)]
            with self._line:
                time.sleep(len(chunk) * 8 / self.speed)
            self.wfile.write(chunk)

    def log_message(self, *_args):
        pass


# Runs before the page: notes when the loading screen has gone and a frame came.
NOTE_START = """
(() => {
  let loading = false;
  const look = () => {
    if (document.getElementById('status')) loading = true;
    else if (loading) { window.smokeStarted = performance.now(); return; }
    requestAnimationFrame(look);
  };
  requestAnimationFrame(look);
})();
"""

# The browser calls the game once for each frame, and so it calls this.
AFTER_FRAMES = """
new Promise((resolve) => {
  const next = (left) => left > 0 ? requestAnimationFrame(() => next(left - 1)) : resolve(true);
  next(%d);
})
"""
# A key that comes before the game has shown what the last one did is lost.
FRAMES_FOR_A_KEY = 12
# Runs before the page: counts what the game lets sound, and what of it came before
# the browser allows any sound. Ten times a second it measures what leaves the page.
NOTE_SOUND = """
(() => {
  window.smokeSound = {early: 0, begun: 0, loudest: 0, tones: {call: 0, voice: 0}, state: () => 'none'};
  const hertz = {call: 2600, voice: 3100};  // As in tone_pack.py.
  const Context = window.AudioContext;
  window.AudioContext = class extends Context {
    constructor(...options) {
      super(...options);
      window.smokeSound.state = () => this.state;
    }
  };
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (target, ...rest) {
    if (target === this.context.destination) {
      const meter = this.context.createAnalyser();
      meter.smoothingTimeConstant = 0;
      const values = new Float32Array(meter.fftSize);
      const strengths = new Float32Array(meter.frequencyBinCount);
      connect.call(this, meter);
      setInterval(() => {
        meter.getFloatTimeDomainData(values);
        window.smokeSound.loudest = values.reduce((top, value) => Math.max(top, Math.abs(value)), window.smokeSound.loudest);
        meter.getFloatFrequencyData(strengths);
        for (const tone in hertz) {
          const at = Math.round(hertz[tone] * meter.fftSize / this.context.sampleRate);
          if (Math.max(...strengths.slice(at - 1, at + 2)) > -45) window.smokeSound.tones[tone] += 0.1;
        }
      }, 100);
    }
    return connect.call(this, target, ...rest);
  };
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...when) {
    window.smokeSound[navigator.userActivation.hasBeenActive ? 'begun' : 'early'] += 1;
    return start.apply(this, when);
  };
})();
"""

# The save in the browser storage that holds user://, or null.
READ_SAVE = """
new Promise((resolve) => {
  const request = indexedDB.open('/userfs');
  request.onupgradeneeded = () => request.transaction.abort();
  request.onerror = () => resolve(null);
  request.onsuccess = () => {
    const database = request.result;
    const files = database.transaction('FILE_DATA').objectStore('FILE_DATA');
    const file = files.get('/userfs/godot/app_userdata/Nokomon/save.json');
    file.onsuccess = () => {
      database.close();
      resolve(file.result && file.result.contents
        ? [file.result.timestamp.getTime(), new TextDecoder().decode(file.result.contents)]
        : null);
    };
  };
})
"""


class WebGame:
    """The web build in headless Chrome, driven over the DevTools pipe."""

    KEYS = {"d": ("d", "KeyD", 68), "f": ("f", "KeyF", 70), "s": ("s", "KeyS", 83), "Return": ("Enter", "Enter", 13)}
    has_tones = False
    KEYS.update({name: rest for name, *rest in SPECIAL_KEYS.values()})

    def __init__(self, work):
        self.profile = work / "profile"
        self.log = []
        for path in (ROOT / "build/web").iterdir():
            BuildHandler.compressed[path.name] = gzip.compress(path.read_bytes(), 6)
        BuildHandler.added = {
            "override.cfg": checker_override("/smoke_build.gd").encode(),
            "smoke_build.gd": CHECKER.read_bytes(),
        }
        BuildHandler.pages = {"check.html": (list(BuildHandler.added), [])}
        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), BuildHandler)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.url = "http://127.0.0.1:%d/" % self.server.server_port
        self.chrome = None

    def _launch(self):
        to_chrome, self.commands = os.pipe()
        self.answers, from_chrome = os.pipe()

        def connect():
            # Chrome reads commands from descriptor 3 and answers on 4. Move
            # both out of the way first, in case they are 3 or 4 already.
            read, write = os.dup(to_chrome), os.dup(from_chrome)
            while read < 5:
                read = os.dup(read)
            while write < 5:
                write = os.dup(write)
            os.dup2(read, 3)
            os.dup2(write, 4)

        self.chrome = subprocess.Popen(
            [os.environ.get("CHROME", "google-chrome"), "--headless=new", "--remote-debugging-pipe",
             f"--user-data-dir={self.profile}", "--no-first-run", "--no-default-browser-check",
             "--disable-background-networking", "--mute-audio", "--autoplay-policy=document-user-activation-required", "--window-size=%d,%d" % SIZE,
             "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "about:blank"],
            preexec_fn=connect, close_fds=False, start_new_session=True,
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        os.close(to_chrome)
        os.close(from_chrome)
        self.results = queue.Queue()
        self.next_id = 0
        self.session = None
        threading.Thread(target=self._read, args=(self.answers,), daemon=True).start()
        target = self._send("Target.createTarget", url="about:blank")["targetId"]
        self.session = self._send("Target.attachToTarget", targetId=target, flatten=True)["sessionId"]
        for domain in ("Page", "Runtime", "Log", "Network"):
            self._send(domain + ".enable")
        self._send("Emulation.setDeviceMetricsOverride",
                   width=SIZE[0], height=SIZE[1], deviceScaleFactor=1, mobile=False)
        for script in (NOTE_START, NOTE_SOUND):
            self._send("Page.addScriptToEvaluateOnNewDocument", source=script)

    def _read(self, descriptor):
        with os.fdopen(descriptor, "rb") as pipe:
            waiting = b""
            while chunk := pipe.read1(1 << 16):
                *messages, waiting = (waiting + chunk).split(b"\0")
                for message in messages:
                    self._receive(json.loads(message))

    def _receive(self, message):
        if "id" in message:
            self.results.put(message)
            return
        params = message["params"]
        if message["method"] == "Runtime.consoleAPICalled":
            text = " ".join(str(arg.get("value", arg.get("description"))) for arg in params["args"])
            level = {"error": "ERROR: ", "warning": "WARNING: "}.get(params["type"], "")
            self.log.extend((level + text).splitlines())
        elif message["method"] == "Runtime.exceptionThrown":
            details = params["exceptionDetails"]
            self.log.append("ERROR: " + details.get("exception", {}).get("description", details["text"]))
        elif message["method"] == "Log.entryAdded" and params["entry"]["level"] in ("error", "warning"):
            entry = params["entry"]
            self.log.append(f"{entry['level'].upper()}: {entry['text']} {entry.get('url', '')}")

    def _send(self, method, **params):
        self.next_id += 1
        message = {"id": self.next_id, "method": method, "params": params}
        if self.session:
            message["sessionId"] = self.session
        os.write(self.commands, json.dumps(message).encode() + b"\0")
        try:
            answer = self.results.get(timeout=TIMEOUT)
        except queue.Empty:
            raise Failure(f"Chrome did not answer {method}") from None
        if "error" in answer:
            raise Failure(f"{method}: {answer['error']['message']}")
        return answer["result"]

    def _evaluate(self, expression):
        result = self._send("Runtime.evaluate", expression=expression, awaitPromise=True, returnByValue=True)
        return result["result"].get("value")

    def check_contents(self, _work):
        self._launch()
        self._send("Page.navigate", url=self.url + "check.html")
        wait_for("the content check", lambda: any(" failure(s)" in line for line in self.log))
        expect_checker_passed(self.log)
        expect_clean_log(self.log)
        self._quit_chrome()
        self.log.clear()

    def load_times(self, speed):
        """Three times the seconds to the first frame, with nothing cached."""
        BuildHandler.speed = speed
        self._launch()
        self._send("Network.setCacheDisabled", cacheDisabled=True)
        times = []
        for _ in range(3):
            times.append(self._open())
            self._send("Page.navigate", url="about:blank")
        self._quit_chrome()
        BuildHandler.speed = None
        return sorted(times)

    def _open(self):
        self._send("Page.navigate", url=self.url)
        try:
            return wait_for("the game to start", lambda: self._evaluate("window.smokeStarted")) / 1000
        except Failure:
            notice = self._evaluate("document.getElementById('status-notice')?.innerText")
            raise Failure(f"the game did not start: {notice}\n" + "\n".join(self.log)) from None

    def start(self):
        self._launch()
        self._open()
        time.sleep(1)
        state, early, _begun, _loudest, _tones = self._sound()
        if early or state == "running":
            raise Failure(f"sound before the first key: {early} begun, the browser's sound is {state}")

    def _sound(self):
        return self._evaluate("[smokeSound.state(), smokeSound.early, smokeSound.begun, smokeSound.loudest, smokeSound.tones]")

    def start_listening(self, _work):
        self.start()

    def tones(self):
        return self._sound()[4]

    def stop(self):
        state, early, begun, loudest, tones = self._sound()
        print(f"  sound: {early} before the first key, {begun} after it, the browser's sound is {state}, peak {loudest:.3f}")
        if early or not begun or state != "running" or not 0.0 < loudest < 1.0:
            raise Failure("the game is not heard in the browser as it should be")
        if any(tones.values()) and not self.has_tones:
            raise Failure(f"a game without a pack plays its tones: {tones}")
        self._quit_chrome()

    def key(self, name, seconds=0.1):
        key, code, number = self.KEYS[name]
        event = {"key": key, "code": code, "windowsVirtualKeyCode": number}
        self._send("Input.dispatchKeyEvent", type="keyDown", **event)
        time.sleep(seconds)
        self._send("Input.dispatchKeyEvent", type="keyUp", **event)

    def pause(self, seconds):
        """On a busy machine a frame can take longer than all of these seconds."""
        time.sleep(seconds)
        self._evaluate(AFTER_FRAMES % FRAMES_FOR_A_KEY)

    def picture(self, path):
        Path(path).write_bytes(base64.b64decode(self._send("Page.captureScreenshot")["data"]))

    def save(self):
        """When the game was last saved, and the save; None without one."""
        stored = self._evaluate(READ_SAVE)
        return (stored[0], json.loads(stored[1])) if stored else None

    def _quit_chrome(self):
        self.session = None
        self._send("Browser.close")
        self.chrome.wait(timeout=20)
        os.close(self.commands)

    def close(self):
        if self.chrome and self.chrome.poll() is None:
            os.killpg(self.chrome.pid, signal.SIGKILL)
            self.chrome.wait()
        self.server.shutdown()


def saved_since(game, before):
    """The save, if it was written after `before`."""
    saved = game.save()
    return saved if saved and saved[0] != before else None


def difference(first, second):
    """What a restart changed, or nothing. Time goes on while the player may walk, so the
    clock may be a little later in the second save, but never earlier."""
    before, after = json.loads(json.dumps([first, second]))
    passed = after["world"].pop("clock_seconds", 0) - before["world"].pop("clock_seconds", 0)
    if not 0 <= passed <= CLOCK_SECONDS:
        return f"the clock went on by {passed} seconds"
    return "" if before == after else "not only the clock"


def leave_start_menu(game, picture):
    """New Game without a save, Continue with one: the first button either way."""
    game.pause(0.5)
    picture("start-menu")
    game.key("Return")
    game.pause(1)  # The world is built now.


def meet_familiar(game, picture):
    """The opening scene: three lines, the suggested name, one more line and three about
    the first friend."""
    game.pause(0.5)
    picture("opening")
    for _line in range(3):
        game.key("f")
        game.pause(0.5)
    picture("naming")
    game.key("Return")
    named_time, _save = wait_for("the save with the familiar's name", game.save, 15)
    game.pause(0.5)
    for _line in range(4):
        game.key("f")
        game.pause(0.5)
    return named_time


def play(game, name, pictures):
    def picture(moment):
        if pictures:
            game.picture(pictures / f"{name}-{moment}.png")

    game.start()
    if game.save():
        raise Failure("a new game already has a save")
    leave_start_menu(game, picture)
    named_time = meet_familiar(game, picture)
    game.key("d", 1.5)
    game.pause(1)  # The camera glides after the player.
    picture("walked")
    game.key(satchel_key())
    game.pause(0.5)
    picture("satchel")
    # S sorts, and so saves, only while the satchel is open.
    game.key("s")
    first_time, first = wait_for("the save", lambda: saved_since(game, named_time), 15)
    if first["world"].get("familiar_name") != "Wick":
        raise Failure(f"the familiar's name is not saved: {first['world']}")
    x = first["player"]["position"][0]
    if x < START_X + 20:  # A busy machine draws few frames, and the walk is short.
        raise Failure(f"the player did not walk right: x is {x}")
    game.stop()

    game.start()
    leave_start_menu(game, lambda _moment: None)
    picture("continued")
    game.key(satchel_key())
    game.pause(0.5)
    game.key("s")
    _, second = wait_for("the save after the restart", lambda: saved_since(game, first_time), 15)
    game.stop()
    if difference(first, second):
        raise Failure(f"the restart changed the game, {difference(first, second)}:\n{first}\n{second}")
    expect_clean_log(game.log)
    print(f"  walked from x {START_X} to {x:.0f}, opened the satchel with {satchel_key()}, "
          "saved, restarted, saved the same state again")


def hear_tones(game, name, work, pictures):
    """The voice in the opening, and the call of the creature that comes to meet the player."""
    game.has_tones = True
    game.start_listening(work)
    leave_start_menu(game, lambda _moment: None)
    time.sleep(1.5)
    if pictures:
        game.picture(pictures / f"{name}-spoken.png")
    meet_familiar(game, lambda _moment: None)
    # Along the street, until the Mossling at its end has seen the player.
    for _stretch in range(6):
        if game.tones().get("call", 0):
            break
        game.key("d", 1)
    if pictures:
        game.picture(pictures / f"{name}-called.png")
    try:
        wait_for("the call", lambda: game.tones().get("call", 0) >= HEARD_SECONDS, 10)
    except Failure as problem:
        raise Failure(f"{problem}: heard {game.tones()}") from None
    tones = game.tones()
    if tones.get("voice", 0) < HEARD_SECONDS:
        raise Failure(f"no voice was heard: {tones}")
    game.stop()
    expect_clean_log([line for line in game.log if line != NO_VSYNC])
    print("  tones of the pack: the voice for %.1f s, the call for %.1f s" % (tones["voice"], tones["call"]))


def report_web_size(game):
    files = {path.name: path.stat().st_size for path in (ROOT / "build/web").iterdir()}
    packed = {name: len(BuildHandler.compressed[name]) for name in files}
    for name in ("index.wasm", "index.pck"):
        print("  %s: %.2f MB, %.2f MB with gzip" % (name, files[name] / 1e6, packed[name] / 1e6))
    print("  whole folder: %.2f MB, %.2f MB with gzip" % (sum(files.values()) / 1e6, sum(packed.values()) / 1e6))
    for speed, name in ((None, "from this machine"), (HOME_CONNECTION, "at %d Mbit/s" % (HOME_CONNECTION / 1e6))):
        times = game.load_times(speed)
        print("  first frame %s: %.1f s (%.1f to %.1f)" % (name, times[1], times[0], times[2]))


def smoke(name, pictures, tones):
    print(name)
    with tempfile.TemporaryDirectory(prefix="nokomon_smoke_", ignore_cleanup_errors=True) as folder:
        work = Path(folder)
        game = {"web": WebGame, "linux": LinuxGame}[name](work)
        try:
            game.check_contents(work)
            if tones:
                hear_tones(game, name, work, pictures)
                return
            play(game, name, pictures)
            if name == "web":
                report_web_size(game)
        finally:
            game.close()


def main():
    sys.stdout.reconfigure(line_buffering=True)
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("builds", nargs="*", metavar="web|linux", help="default: both")
    parser.add_argument("--pictures", type=Path, help="save a picture of each moment in this folder")
    parser.add_argument("--tones", action="store_true", help="the builds have the pack of tone_pack.py")
    options = parser.parse_args()
    if set(options.builds) - {"web", "linux"}:
        parser.error("only the web and linux builds can be run")
    if options.pictures:
        options.pictures.mkdir(parents=True, exist_ok=True)
    failed = False
    for name in options.builds or ["web", "linux"]:
        try:
            smoke(name, options.pictures, options.tones)
            print("  PASS")
        except (Failure, OSError, subprocess.SubprocessError) as problem:
            print(f"  FAIL: {problem}")
            failed = True
    return int(failed)


if __name__ == "__main__":
    sys.exit(main())
