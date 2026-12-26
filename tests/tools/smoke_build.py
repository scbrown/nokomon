#!/usr/bin/env python3
"""Start the builds in build/ and play them for a moment.

Usage: tests/tools/smoke_build.py [web] [linux] [windows] [--tones] [--pictures FOLDER]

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
google-chrome (or CHROME) for web; Xvfb, xdotool and ffmpeg for Linux.

The Windows build runs only on Windows, with a window on the desktop: leave the
keyboard and the mouse alone until it has ended. Only Python is needed. It is closed
as a player closes it, and its user data goes to a temporary folder.
"""

import argparse
import base64
import ctypes
import gzip
import http.server
import json
import os
import queue
import re
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import threading
import time
import zlib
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
# Without a driver for OpenGL, as on a computer without a graphics card, the engine draws with
# Direct3D instead. A player sees nothing of it.
NO_OPENGL = (
    "WARNING: Your video card drivers seem not to support the required OpenGL 3.3 version, switching to ANGLE."
)
# Asked for the brightness of a screen that has no such thing, like that of a virtual machine.
NO_BRIGHTNESS = re.compile(r"WARNING: Failed to get SDR white level for adapterId: .*")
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
    project = (ROOT / "project.godot").read_text(encoding="utf-8")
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


def is_problem(line):
    """Whether a line of the log is an error or a warning that the game is to blame for."""
    return bool(PROBLEM.search(line)) and line not in (NO_VSYNC, NO_OPENGL) \
        and not NO_BRIGHTNESS.fullmatch(line) and not SLOW_READ.search(line)


def expect_clean_log(log):
    problems = [line for line in log if is_problem(line)]
    if problems:
        raise Failure("errors in the log:\n" + "\n".join(problems))


def expect_checker_passed(log):
    lines = [line for line in log if line.startswith("smoke: ")]
    print("\n".join("  " + line for line in lines))
    if not lines or not lines[-1].endswith(" 0 failure(s)"):
        raise Failure("resources are missing from the exported game")


def check_exported(name, program, env, work):
    """Start a copy of the desktop build `name` that only looks for its resources."""
    copy = work / "checked"
    shutil.copytree(ROOT / "build" / name, copy)
    (copy / "override.cfg").write_text(checker_override(CHECKER.as_posix()), encoding="utf-8")
    result = subprocess.run(
        [copy / program, "--headless"], env=env, encoding="utf-8", errors="replace", timeout=TIMEOUT,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    log = result.stdout.splitlines()
    expect_checker_passed(log)
    expect_clean_log(log)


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
        check_exported("linux", "nokomon.x86_64", self.env, work)

    def launch(self, folder, *arguments):
        """Start the build in `folder` and collect its log."""
        import pty  # Not on Windows.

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


def png(width, height, bgrx):
    """A PNG of a picture as Windows gives it: four bytes a pixel, blue first."""
    rgb = bytearray(width * height * 3)
    rgb[0::3], rgb[1::3], rgb[2::3] = bgrx[2::4], bgrx[1::4], bgrx[0::4]
    row = width * 3
    rows = b"".join(b"\0" + rgb[start:start + row] for start in range(0, len(rgb), row))
    parts = (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)), (b"IDAT", zlib.compress(rows)), (b"IEND", b"")
    return b"\x89PNG\r\n\x1a\n" + b"".join(
        struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data)) for kind, data in parts
    )


def colors(bgrx):
    """How many different colors a picture has."""
    return len(set(memoryview(bgrx).cast("I")))


class WindowsGame:
    """The Windows build on the desktop of this Windows session, which it needs for itself:
    keys go to the window in front, and pictures are taken from the screen."""

    # Where the keys are on a keyboard.
    SCAN_CODES = {"Return": 0x1C, "Tab": 0x0F, "BackSpace": 0x0E, "d": 0x20, "f": 0x21, "s": 0x1F}
    # An empty window has one color. The satchel, in flat pixel art, still has 28.
    DRAWN_COLORS = 8
    WM_CLOSE, WM_NULL = 0x10, 0
    KEY_UP, KEY_SCAN_CODE = 2, 8
    COPY_PIXELS = 0x00CC0020
    ON_TOP, SAME_SIZE_AND_PLACE = -1, 3
    LEFT_DOWN, LEFT_UP = 2, 4

    def __init__(self, work):
        self.data = work / "data"
        self.data.mkdir()
        self.log = []
        self.last_save = None
        self.started = False
        self.window = None
        self.env = {**os.environ, "APPDATA": str(self.data), "LOCALAPPDATA": str(self.data)}
        self.user32 = ctypes.WinDLL("user32")
        self.gdi32 = ctypes.WinDLL("gdi32")
        # Handles are as wide as pointers, but ctypes takes every result for an int.
        for library, names in (
            (self.user32, ("GetDC", "GetForegroundWindow")),
            (self.gdi32, ("CreateCompatibleDC", "CreateCompatibleBitmap", "SelectObject")),
        ):
            for name in names:
                getattr(library, name).restype = ctypes.c_void_p
        self.user32.SetProcessDPIAware()

    def check_contents(self, work):
        check_exported("windows", "nokomon.exe", self.env, work)

    def launch(self, folder, *arguments):
        """Start the build in `folder`, collect its log and wait for its window."""
        self.started, self.started_at = True, len(self.log)
        self.window = None
        self.game = subprocess.Popen(
            [folder / "nokomon.exe", "--audio-driver", "Dummy", *arguments],
            env=self.env, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            encoding="utf-8", errors="replace",
        )

        def read_log(lines):
            for line in lines:
                self.log.append(COLOR.sub("", line).rstrip())

        self.reader = threading.Thread(target=read_log, args=(self.game.stdout,), daemon=True)
        self.reader.start()
        self.window = ctypes.c_void_p(wait_for("the window", self._find_window))

    def start(self):
        self.launch(ROOT / "build/windows", "--max-fps", "60", "--print-fps")
        wait_for("the first picture", lambda: self._answers() and colors(self._pixels()[2]) > self.DRAWN_COLORS)
        time.sleep(3)  # The splash has many colors as well, on some screens.
        self._bring_to_front()
        screen = self.user32.GetSystemMetrics(0), self.user32.GetSystemMetrics(1)
        print("  window %d x %d on a screen of %d x %d" % (*self._pixels()[:2], *screen))

    def _find_window(self):
        """The window of the game. It may also show a message instead and wait."""
        if self.game.poll() is not None:
            raise Failure(f"the game ended by itself with exit {self.game.returncode}")
        found = []

        def look(window, _):
            owner = ctypes.c_ulong()
            window = ctypes.c_void_p(window)
            self.user32.GetWindowThreadProcessId(window, ctypes.byref(owner))
            if owner.value == self.game.pid and self.user32.IsWindowVisible(window):
                name, title = ctypes.create_unicode_buffer(256), ctypes.create_unicode_buffer(256)
                self.user32.GetClassNameW(window, name, 256)
                self.user32.GetWindowTextW(window, title, 256)
                found.append((name.value, title.value, window.value))
            return True

        kind = ctypes.WINFUNCTYPE(ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
        self.user32.EnumWindows(kind(look), None)
        for name, title, window in found:
            if name == "#32770":
                raise Failure(f"the game shows a message: {title}")
            if name == "Engine":
                return window
        return None

    def _answers(self):
        """Whether the game takes messages, which it does between two frames."""
        answer = ctypes.c_size_t()
        return self.user32.SendMessageTimeoutW(self.window, self.WM_NULL, None, None, 2, 1000, ctypes.byref(answer))

    def _in_front(self):
        return self.user32.GetForegroundWindow() == self.window.value

    def _bring_to_front(self):
        # Above every other window, so that the pictures show nothing else.
        self.user32.SetWindowPos(self.window, ctypes.c_void_p(self.ON_TOP), 0, 0, 0, 0, self.SAME_SIZE_AND_PLACE)

        def bring():
            self.user32.SetForegroundWindow(self.window)
            time.sleep(0.2)
            if not self._in_front():
                # Windows does not let every program do that. A click on the title always works.
                area = (ctypes.c_long * 4)()
                self.user32.GetWindowRect(self.window, area)
                self.user32.SetCursorPos(area[0] + 120, area[1] + 12)
                for button in (self.LEFT_DOWN, self.LEFT_UP):
                    self.user32.mouse_event(button, 0, 0, 0, None)
            return self._in_front()

        wait_for("the game's window to come to the front", bring, 15)

    def key(self, name, seconds=0.1):
        if not self._in_front():
            print("  another window came to the front")
            self._bring_to_front()
        code = self.SCAN_CODES[name]
        self.user32.keybd_event(0, code, self.KEY_SCAN_CODE, None)
        time.sleep(seconds)
        self.user32.keybd_event(0, code, self.KEY_SCAN_CODE | self.KEY_UP, None)

    def pause(self, seconds):
        time.sleep(seconds)

    def _pixels(self):
        """Width, height and pixels of what the screen shows where the game's window is."""
        area = (ctypes.c_long * 4)()
        corner = (ctypes.c_long * 2)()
        self.user32.GetClientRect(self.window, area)
        self.user32.ClientToScreen(self.window, corner)
        width, height = area[2], area[3]
        if not width or not height:
            return 0, 0, b""
        screen = ctypes.c_void_p(self.user32.GetDC(None))
        copy = ctypes.c_void_p(self.gdi32.CreateCompatibleDC(screen))
        bitmap = ctypes.c_void_p(self.gdi32.CreateCompatibleBitmap(screen, width, height))
        unused = ctypes.c_void_p(self.gdi32.SelectObject(copy, bitmap))
        copied = self.gdi32.BitBlt(copy, 0, 0, width, height, screen, corner[0], corner[1], self.COPY_PIXELS)
        self.gdi32.SelectObject(copy, unused)
        # A negative height is a picture that begins with its upper row.
        header = ctypes.create_string_buffer(struct.pack("<IiiHHIIiiII", 40, width, -height, 1, 32, 0, 0, 0, 0, 0, 0), 64)
        pixels = ctypes.create_string_buffer(width * height * 4)
        rows = self.gdi32.GetDIBits(copy, bitmap, 0, height, pixels, header, 0)
        self.gdi32.DeleteObject(bitmap)
        self.gdi32.DeleteDC(copy)
        self.user32.ReleaseDC(None, screen)
        if not copied or rows != height:
            raise Failure("cannot take a picture of the screen")
        return width, height, pixels.raw[:width * height * 4]

    def picture(self, path):
        width, height, pixels = self._pixels()
        if colors(pixels) <= self.DRAWN_COLORS:
            raise Failure(f"the game's window is empty: {colors(pixels)} colors, for {Path(path).name}")
        Path(path).write_bytes(png(width, height, pixels))

    def save(self):
        """When the game was last saved, and the save; None without one."""
        path = self.data / "Godot/app_userdata/Nokomon/save.json"
        try:
            time_saved = path.stat().st_mtime_ns
            # The game cannot replace a file that is open here, so look into it only once.
            if not self.last_save or self.last_save[0] != time_saved:
                self.last_save = time_saved, json.loads(path.read_text(encoding="utf-8"))
        except (FileNotFoundError, PermissionError):
            return None  # No save yet, or the game is just replacing it.
        return self.last_save

    def stop(self):
        """Close the window, as its button does."""
        if self.game.poll() is not None:
            raise Failure(f"the game ended by itself with exit {self.game.returncode}")
        self.user32.PostMessageW(self.window, self.WM_CLOSE, None, None)
        try:
            self.game.wait(timeout=20)
        except subprocess.TimeoutExpired:
            raise Failure("the game does not close") from None
        self.reader.join(5)
        if self.game.returncode:
            raise Failure(f"the game closed with exit {self.game.returncode}")
        self.started = False
        # All of its log is here now.
        log = self.log[self.started_at:]
        drawn_by = [line for line in log if "Using Device" in line]
        frames = sorted(int(match[1]) for line in log if (match := re.search(r"Project FPS: (\d+)", line)))
        print("\n".join("  " + line for line in drawn_by))
        if frames:
            print(f"  frames per second: {frames[len(frames) // 2]} ({frames[0]} to {frames[-1]})")

    def close(self):
        """After a fault: end the game and show its log."""
        if not self.started:
            return
        if self.game.poll() is None and self.window:
            self.user32.PostMessageW(self.window, self.WM_CLOSE, None, None)
        try:
            self.game.wait(timeout=10)
        except subprocess.TimeoutExpired:
            self.game.kill()
            self.game.wait()
        self.reader.join(5)
        print("\n".join("  | " + line for line in self.log[self.started_at:]))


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

    def _launch(self, *extra_flags):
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
             # The disposable profile must never wait for a desktop keyring unlock.
             "--password-store=basic", *extra_flags,
             f"--user-data-dir={self.profile}", "--no-first-run", "--no-default-browser-check",
             "--disable-background-networking", "--mute-audio", "--autoplay-policy=document-user-activation-required", "--window-size=%d,%d" % SIZE,
             "--use-angle=swiftshader", "--enable-unsafe-swiftshader", "about:blank"],
            preexec_fn=connect, close_fds=False, start_new_session=True,
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        )
        os.close(to_chrome)
        os.close(from_chrome)
        self.last_network_event = None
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
        if message["method"].startswith("Network."):
            self.last_network_event = message["method"]
        elif message["method"] == "Runtime.consoleAPICalled":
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
        if method == "Page.navigate":
            self.last_network_event = None
        os.write(self.commands, json.dumps(message).encode() + b"\0")
        try:
            answer = self.results.get(timeout=TIMEOUT)
        except queue.Empty:
            detail = ""
            if self.last_network_event:
                detail = f" (last network event: {self.last_network_event})"
            elif method == "Page.navigate":
                detail = " (no network event; check whether the password store did not answer)"
            raise Failure(f"Chrome did not answer {method}{detail}") from None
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


# What is said before the familiar gets its name, one press each: _meet() in
# src/world/features/familiar.gd. tests/test_play_tools.py compares them.
OPENING_LINES = 4


def meet_familiar(game, picture):
    """The opening scene: OPENING_LINES, the suggested name and one more line. Another key press
    would talk to the familiar."""
    game.pause(0.5)
    picture("opening")
    for _line in range(OPENING_LINES):
        game.key("f")
        game.pause(0.5)
    picture("naming")
    game.key("Return")
    named_time, _save = wait_for("the save with the familiar's name", game.save, 15)
    game.pause(0.5)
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
    # The walk is saved as well, on a busy machine perhaps only now. Nothing else saves while the
    # satchel is open, until S sorts it.
    walked = game.save()
    game.key("s")
    first_time, first = wait_for("the save", lambda: saved_since(game, walked[0] if walked else named_time), 15)
    if first["world"].get("familiar_name") != "Wick":
        raise Failure(f"the familiar's name is not saved: {first['world']}")
    x = first["player"]["position"][0]
    if x < START_X + 20:  # A busy machine draws few frames, and the walk is short.
        raise Failure(f"the player did not walk right: x is {x}")
    game.stop()

    game.start()
    first_time, _save = game.save()  # In case the game saved while it closed.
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
        game = {"web": WebGame, "linux": LinuxGame, "windows": WindowsGame}[name](work)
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
    sys.stdout.reconfigure(line_buffering=True, encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("builds", nargs="*", metavar="web|linux|windows", help="default: web and linux")
    parser.add_argument("--pictures", type=Path, help="save a picture of each moment in this folder")
    parser.add_argument("--tones", action="store_true", help="the builds have the pack of tone_pack.py")
    options = parser.parse_args()
    if set(options.builds) - {"web", "linux", "windows"}:
        parser.error("only the web, linux and windows builds can be run")
    if "windows" in options.builds and (sys.platform != "win32" or options.tones):
        parser.error("the windows build runs only on Windows, and without --tones")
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
