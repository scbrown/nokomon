"""The games without a window, one for each room that needs one, and the line of those that wait for a place.

A game takes a place only from when somebody wants something of it. If all places are taken, the one that nobody has
wanted anything of for the longest time makes room; it comes back when it is needed, with the changes and its save.
"""
from collections import deque
from contextlib import contextmanager
import base64
import json
import os
from pathlib import Path
import queue
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import time

PROGRAM = "nokomon.x86_64"
RUNNER = Path(__file__).with_name("windowless.py")
SIZE = "1280x720"
FRAMES = 10  # in a second. They are what costs, and nobody looks but for single pictures.
# What one was measured to take, see docs/book/src/making/live.md.
CORES, MEGABYTES = 1, 400
START_SECONDS = 60
PATIENCE = 40  # So many seconds it may take to answer. Many games at once make a computer slow, and nobody is kept waiting.
WAIT_SECONDS = 90  # in the line
REST_SECONDS = 10  # So long a game keeps its place after it was needed, if another one waits,
IDLE_SECONDS = 300  # and so long if none does.
PROBLEM = re.compile(r"\b(ERROR|WARNING)\b|Parse Error|Assertion failed")
# Drawing in software has no V-Sync. That is not the doing of the game.
NO_VSYNC = "Could not set V-Sync mode"
MARK = "play: "  # how the test player begins what it has to say


def check(build, refusal):
    """Refuse if this computer cannot run a game without a window."""
    if not build:
        raise refusal("the workshop was started without --linux-build, so rooms have no game. They can draw and change without one: open --no-game")
    if not shutil.which("Xvfb"):
        raise refusal("Xvfb is not here, and a game without a window needs it. open --no-game does without")


def places_here():
    """How many games fit beside everything else: a core for each, and half of the memory."""
    cores = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count() or 1
    free = free_megabytes()
    return max(1, min(cores // (2 * CORES), 8 if free is None else free // (2 * MEGABYTES)))


def free_megabytes():
    try:
        return int(re.search(r"MemAvailable:\s+(\d+)", Path("/proc/meminfo").read_text())[1]) // 1024
    except (OSError, TypeError):
        return None


def with_children(number):
    """This process and all below it."""
    found = [number]
    for one in found:
        try:
            for task in Path(f"/proc/{one}/task").iterdir():
                found += map(int, (task / "children").read_text().split())
        except OSError:
            pass
    return found


def measure(number):
    """What a process and all below it take: (megabytes, seconds of a processor)."""
    memory = seconds = 0
    for one in with_children(number):
        try:
            memory += int(re.search(r"^Pss:\s+(\d+)", Path(f"/proc/{one}/smaps_rollup").read_text(), re.MULTILINE)[1])
            used = Path(f"/proc/{one}/stat").read_text().rpartition(")")[2].split()
            seconds += sum(map(int, used[11:13])) / os.sysconf("SC_CLK_TCK")
        except (OSError, TypeError):
            pass
    return memory // 1024, seconds


class Line:
    """The places for games. Whoever finds none free waits, in the order of asking."""

    def __init__(self, places, refusal):
        self.places, self.refusal = places or places_here(), refusal
        self.changed = threading.Condition()
        self.taken, self.waiting, self.has_ended = [], [], False
        threading.Thread(target=self._look_after, daemon=True).start()

    def names(self):
        return [one.room.name for one in self.waiting]

    def _is_free(self):
        free = free_megabytes()
        return len(self.taken) < self.places and (free is None or not self.taken or free > MEGABYTES)

    def take_if_free(self, one):
        with self.changed:
            if self.has_ended or self.waiting or one not in self.taken and not self._is_free():
                return False
            self._give(one)
            return True

    def _give(self, one):
        if one not in self.taken:
            self.taken.append(one)
        one.is_needed = True

    def take(self, one, seconds=None):
        """Wait for a place. It is kept at least until `rest`."""
        end = time.monotonic() + (WAIT_SECONDS if seconds is None else seconds)
        with self.changed:
            if one not in self.taken:
                self.waiting.append(one)
                try:
                    while not (self.waiting[0] is one and (self._is_free() or self._send_home())):
                        if self.has_ended or one.is_closed:
                            raise self.refusal("the workshop ends" if self.has_ended else "this room is closed")
                        if time.monotonic() > end:
                            raise self.refusal(f"{len(self.taken)} games run, and more do not fit here. {one.room.name} is number "
                                               f"{self.waiting.index(one) + 1} in the line. Try again, or close a room")
                        self.changed.wait(0.2)
                finally:
                    self.waiting.remove(one)
                    self.changed.notify_all()
            self._give(one)

    def _send_home(self):
        """The game that has rested longest makes room, if there is one."""
        resting = [one for one in self.taken if not one.is_needed and time.monotonic() - one.needed_last > REST_SECONDS]
        if not resting:
            return False
        one = min(resting, key=lambda one: one.needed_last)
        self.taken.remove(one)
        one.stop()
        return self._is_free()

    def rest(self, one):
        with self.changed:
            one.is_needed, one.needed_last = False, time.monotonic()
            self.changed.notify_all()

    def leave(self, one):
        with self.changed:
            if one in self.taken:
                self.taken.remove(one)
            self.changed.notify_all()

    def _look_after(self):
        """Nobody pays for a game that has been forgotten."""
        while not self.has_ended:
            time.sleep(1)
            with self.changed:
                for one in list(self.taken):
                    if not one.is_needed and time.monotonic() - one.needed_last > IDLE_SECONDS:
                        self.taken.remove(one)
                        one.stop()

    def end(self):
        with self.changed:
            self.has_ended = True
            self.changed.notify_all()


class Unseen:
    """The game of one room."""

    def __init__(self, room, rooms):
        self.room, self.rooms, self.line = room, rooms, rooms.line
        self.lock = threading.RLock()  # Whoever wants something of it does so one after the other.
        self.process, self.code, self.state = None, "", "none"
        self.is_needed, self.needed_last, self.is_closed = False, 0.0, False
        self.log, self.last_look = deque(maxlen=40), None

    def is_running(self):
        return self.process is not None

    @contextmanager
    def at_work(self):
        """With a game that is there and stays. It begins now if it has to."""
        check(self.rooms.linux_build, self.rooms.refusal)
        with self.lock:
            if self not in self.line.taken:
                self.state = "in line"
            try:
                self.line.take(self)
            except self.rooms.refusal:
                self.state = "none"
                raise
            try:
                if not self.process:
                    self._begin()
                yield
            finally:
                self.line.rest(self)

    def begin_early(self):
        """Before anybody needs it, if there is a place."""
        with self.lock:
            if self.process or self.is_closed or not self.line.take_if_free(self):
                return
            try:
                self._begin()
            except (self.rooms.refusal, OSError) as error:  # Whoever needs it will hear it.
                print(f"the game of {self.room.name} did not begin: {error}", file=sys.stderr)
            finally:
                self.line.rest(self)

    # --- Begin and end ---

    def _lay_out(self, folder, added=""):
        """A copy of the build with the link, and the code of this room in it."""
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir(mode=0o700)
        for file in self.rooms.linux_build.iterdir():
            if file.is_file():
                try:
                    os.link(file, folder / file.name)  # Costs nothing, and the build is not written to.
                except OSError:
                    shutil.copy2(file, folder / file.name)
        self.code = secrets.token_hex(16)
        checkout = self.room.checkout
        with tempfile.TemporaryDirectory(prefix="nokomon-live-") as project:
            checkout.copy_of(["src", "project.godot"], project)  # without what somebody is just writing
            files = self.rooms.link.files(project=Path(project), code=self.code, address=f"ws://127.0.0.1:{self.rooms.port}/live",
                                          commit=checkout.git("rev-parse", "--short=8", self.room.base), folder=folder.as_posix() + "/")
        files["override.cfg"] += added.encode()
        for name, content in files.items():
            (folder / name).write_bytes(content)

    def _start(self, folder, data, *arguments, heard=lambda line: None):
        data.mkdir(exist_ok=True, mode=0o700)
        polite = ["nice", "-n", "10"] if shutil.which("nice") else []
        # Its input is a line to this process: when that breaks, the game ends.
        process = subprocess.Popen([*polite, sys.executable, str(RUNNER), SIZE, str(data), str(folder / PROGRAM), *arguments],
                                   stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
        self.process, self.last_look = process, (time.monotonic(), 0.0)
        self.log.clear()
        threading.Thread(target=self._read, args=(process, heard), daemon=True).start()
        return process

    def _read(self, process, heard):
        with process.stdout as lines:
            for line in lines:
                line = re.sub(r"\x1b\[[0-9;]*m", "", line.decode(errors="replace")).rstrip()
                if not line.startswith(MARK):
                    self.log.append(line)
                heard(line)
        code = process.wait()
        process.stdin.close()
        with self.line.changed:
            if self.process is not process:
                return  # It was told to end.
            self.process, self.state, self.room.went = None, "crashed", None  # It may be the place that it cannot bear.
            self.line.leave(self)
        self._forget_games()
        self.room.trouble = [*self.room.trouble, {"at": time.time(), "text": f"the game crashed ({code})", "log": list(self.log)[-8:]}][-20:]

    def _begin(self):
        self.state = "begins"
        known = set(self.room.games)
        try:
            self._lay_out(self.room.home / "game")
            process = self._start(self.room.home / "game", self.room.home / "data", "--max-fps", str(FRAMES))
            end = time.monotonic() + START_SECONDS
            while not set(self.room.games) - known:
                if self.process is not process or time.monotonic() > end:
                    said = "\n".join(list(self.log)[-8:])
                    raise self.rooms.refusal(f"the game of {self.room.name} {'crashed' if self.process is not process else 'did not begin'}\n{said}")
                time.sleep(0.02)
            self.state = "runs"
            try:
                self.room.go_back()
            except self.rooms.refusal:
                self.room.went = None  # Perhaps the place is no more.
                if self.process is not process:
                    raise
        except BaseException:
            state = self.state
            self.stop()
            self.state = "crashed" if state == "crashed" else "none"
            self.line.leave(self)
            raise

    def stop(self):
        """End it. Waits until nothing of it is left."""
        with self.line.changed:
            process, self.process, self.state, self.code = self.process, None, "none", ""
        if process:
            process.stdin.close()
            try:
                process.wait(10)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, 9)
                process.wait()
        self._forget_games()

    def _forget_games(self):
        for game in list(self.room.games.values()):
            self.room.leave(game)

    def close(self):
        with self.line.changed:
            self.is_closed = True
            self.line.changed.notify_all()
        with self.lock:
            self.stop()
            self.line.leave(self)

    def measured(self):
        """What it takes now: memory, and how much of a core since the last look."""
        process = self.process
        if not process:
            return {}
        megabytes, seconds = measure(process.pid)
        (at, before), now = self.last_look, time.monotonic()
        self.last_look = (now, seconds)
        return {"megabytes": megabytes, "cores": round(max(seconds - before, 0) / max(now - at, 0.01), 2)}

    # --- Play ---

    def play(self, order, until, seconds):
        """Let the test player of tests/play/ play from a new game. The game of the room begins anew afterwards, when it is needed."""
        check(self.rooms.linux_build, self.rooms.refusal)
        said = queue.Queue()
        with self.lock:
            self.line.take(self)
            begun = time.monotonic()
            folder = self.room.home / "played"
            played = {"steps": [], "pictures": [], "findings": [], "errors": [], "ended": "out of time"}
            try:
                self.stop()
                self.room.checkout.copy_of(["tests/play"], self.room.home / "player", self.room.base)
                player = (self.room.home / "player/tests/play/player.gd").as_posix()
                self._lay_out(folder, f'\n[autoload]\nStoryPlayer="*{player}"\n[play]\norder={json.dumps(json.dumps(order))}\n')
                self.state = "plays"
                process = self._start(folder, folder / "data", "--fixed-fps", "60", heard=said.put)
                while (left := begun + seconds - time.monotonic()) > 0:
                    try:
                        line = said.get(timeout=min(left, 0.2))
                    except queue.Empty:
                        if self.process is not process:
                            played["ended"] = "the game crashed"
                            played["errors"] += list(self.log)[-8:]
                            break
                        continue
                    if not line.startswith(MARK):
                        if PROBLEM.search(line) and NO_VSYNC not in line:
                            played["errors"].append(line)
                    elif self._take_in(json.loads(line[len(MARK):]), played, until):
                        break
            finally:
                self.stop()
                for name in ("played", "player"):
                    shutil.rmtree(self.room.home / name, ignore_errors=True)
                self.line.leave(self)
                self.line.rest(self)
        return played | {"seconds": round(time.monotonic() - begun, 1)}

    def _take_in(self, message, played, until):
        """Something that the player says. True when it is done."""
        if "steps" in message:
            steps = [name for name, _ in message["steps"]]
            if until and until not in steps:
                raise self.rooms.refusal(f"there is no step {until}. There are: {', '.join(steps)}")
        elif "png" in message:
            played["pictures"].append({"picture": message["picture"], "step": message["step"], "png": base64.b64decode(message["png"])})
        elif "result" in message:
            played["steps"].append({key: message[key] for key in ("step", "title", "result", "note") if message.get(key)})
        elif "finding" in message:
            played["findings"].append({key: message[key] for key in ("finding", "step", "at") if key in message})
        elif "end" in message:
            played["ended"] = "done"
            return True
        return False
