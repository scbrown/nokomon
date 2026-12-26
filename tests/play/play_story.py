#!/usr/bin/env python3
"""Play the whole story in the web, the Linux or the Windows build and write a report.

Usage: tests/play/play_story.py [web] [linux] [windows] [--no-build] [--report FOLDER]
                                [--way all|hints|badly|farms|tracks|paths|water|spirits] [--until STEP] [--break STEP]
                                [--gamepad | --touch] [--size WIDTHxHEIGHT]

Builds the game with scripts/build_game.sh, then plays the web and the Linux build at the
same time. The report, with a picture of every step, goes to build/play/ or FOLDER.
Exits with 1 if a step failed or the engine reported an error or a warning.
What the game does not have yet is listed as skipped and fails nothing.

The player is tests/play/player.gd and the files beside it. The builds stay as
they are: an override.cfg next to a copy of the desktop build, or on a page of its
own for the web build, adds the player as an autoload. It reads the state of the
game to decide, and acts only through key or gamepad events.

--fixed-fps 60 makes every frame one step of 1/60 s however long it took, so the
game runs as fast as the machine can and still takes the very same steps. In the
browser the page is also given its frames without waiting for the display. The
times in the report are times of play, with the time a person needs to read.

--way says how to play. "all", the default, shows every step of the story, with
sensible choices. In the other two the player goes nowhere but where the hint of
the game says: "hints" with sensible choices, "badly" by striking with anything and
never healing unless the hint speaks of the clinic. "farms" leaves the story alone: from
a new game it walks west, meets everybody who lives there, finds the landmarks, comes
back and saves. "tracks" does the same for the familiar's nose: the moss, the tracks of
the night to their end, and whoever sleeps there. "water" goes to the ice pond, learns to
swim there, crosses it, waits for the evening on the far bank and comes back. "spirits"
goes to the old graves, lays the seventh stone, waits for dusk, goes over the fen and back,
and looks who stands at the mill. "paths" begins with a save after the story and plays only
the three answers to the old path at the farms, which "all" plays, too.

--break STEP drops every key during that step. The step has to be reported as
failed; this shows that the report is not simply always content. A name that is no
step ends with an error before anything is built or played, and names the steps.

--gamepad plays with the buttons and the stick of a gamepad alone, --touch with taps on
the screen alone, and --size gives the window another size than 1280x720, such as the
1280x800 of a handheld or the 390x800 of a phone.

The whole story is closed twice and opened again. In the middle nothing is saved by hand:
the window or the tab is just closed. At the end the player leaves by the pause menu.

Needs what tests/tools/smoke_build.py needs. The Windows build is played only on Windows,
by itself, with --no-build after scripts/build_game.sh windows. Its window is on the
desktop: leave the keyboard and the mouse alone until it has ended.
"""

import argparse
import base64
import ctypes
import hashlib
import json
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests/tools"))
import smoke_build  # noqa: E402
from smoke_build import BuildHandler, Failure, LinuxGame, WebGame, WindowsGame, wait_for  # noqa: E402

PLAYER = Path(__file__).parent
SCRIPTS = sorted(path.name for path in PLAYER.glob("*.gd"))
MARK = "play: "
FAST = ["--fixed-fps", "60"]
# Real seconds: for a whole part, and without a word from the game.
PART_TIMEOUT = 1500
SILENCE = 180
# A picture smaller than this shows nothing.
EMPTY_PICTURE = 6000

# Chrome says this until a person touches the page, and the player here is a script.
NO_SOUND_YET = "WARNING: The AudioContext was not allowed to start."

# The lines of "First playable prototype" in VISION.md, by how they begin, and
# the steps that show them. The first picture named is the one for the table.
PROTOTYPE = {
    "One settlement": ["familiar", "town_before", "heal", "clinic_room"],
    "One nearby biome": ["mossling", "pool_before", "glow"],
    "Approximately six": ["six_species"],
    "A representative subset": ["six_species"],
    "A party of up to six": ["full_party"],
    "Four-move battles": ["four_moves"],
    "One meaningful non-battle": ["pool_before", "brackenewt"],
    "The named familiar": ["familiar", "glow", "hollow"],
    "Creature naming": ["name_friend", "dress"],
    "One rival battle": ["corin", "antlermoth"],
    "One decision": ["decide", "town_after", "pool_after", "decide_other", "town_other", "pool_other"],
    "Desktop and browser": ["reopened", "save", "kept"],
}
# The pictures that show these lines best, by the same beginnings.
SHOWN = {
    "One settlement": ["town_before", "heal-doctor"],
    "One nearby biome": ["glow-learned"],
    "Approximately six": ["six_species"],
    "A representative subset": ["four_moves-techniques"],
    "A party of up to six": ["full_party"],
    "Four-move battles": ["four_moves-techniques", "four_moves-healing"],
    "One meaningful non-battle": ["pool_before-free", "brackenewt"],
    "The named familiar": ["familiar-naming", "hollow"],
    "Creature naming": ["name_friend", "dress-neck"],
    "One rival battle": ["corin-begins", "antlermoth-begins"],
    "One decision": ["town_after", "pool_after"],
    "Desktop and browser": ["reopened", "kept-world"],
}
# The step before the game is closed in the middle, and the one after.
CLOSED_AFTER, REOPENED = "walk_on", "reopened"

# The ways to play.
TITLES = {
    "all": "A play-through of the whole story",
    "hints": "A play-through that only follows the hints",
    "badly": "A play-through that only follows the hints, and plays badly",
    "paths": "The three answers to the old path at the farms",
    "full": "Corin's full match after the three decisions",
    "farms": "A walk to the farms and back from a new game",
    "tracks": "From a new game to the end of a track",
    "water": "From a new game over the ice pond and back",
    "spirits": "From a new game to the old graves, over the fen and back",
}

# The answers to the old path, each with where the water went before it.
ANSWERS = {"through": "town", "around": "town", "lane": "pool"}


def step_names():
    """Every step that story.gd can play, in any way: what --break may name."""
    text = (PLAYER / "story.gd").read_text(encoding="utf-8")
    names = set(re.findall(r'_step\("(\w+)"', text))
    # The steps after the water decision carry the answer in their names, as does the restart.
    for answer in ANSWERS:
        names.update("%s_%s" % (answer, name) for name in re.findall(r'_step\(id\.call\("(\w+)"\)', text))
        names.add("kept_" + answer)
    names.add("kept")
    return names


# A browser hands out frames at the pace of the display. This hands out the next
# one as soon as the last is done.
FRAMES_AT_ONCE = """
(() => {
  const channel = new MessageChannel();
  let waiting = new Map(), last = 0;
  channel.port1.onmessage = () => {
    const calls = waiting;
    waiting = new Map();
    for (const call of calls.values()) call(performance.now());
  };
  window.requestAnimationFrame = (call) => {
    if (waiting.size === 0) channel.port2.postMessage(0);
    waiting.set(++last, call);
    return last;
  };
  window.cancelAnimationFrame = (id) => waiting.delete(id);
})();
"""


def override(folder, order):
    """An override.cfg that adds the player to an exported game."""
    return f'[autoload]\nStoryPlayer="*{folder}/player.gd"\n[play]\norder={json.dumps(json.dumps(order))}\n'


class LinuxPlay(LinuxGame):
    def __init__(self, work):
        super().__init__(work)
        self.folder = work / "played"
        shutil.copytree(ROOT / "build/linux", self.folder)
        self.manager = WindowManager(self.env["DISPLAY"])

    def begin(self, order):
        (self.folder / "override.cfg").write_text(override(PLAYER, order))
        self.launch(self.folder, *FAST, "--resolution", "%dx%d" % smoke_build.SIZE)

    def is_running(self):
        return self.game.poll() is None

    def end(self, _save):
        self.stop()

    def just_close(self, _save):
        """What a click on the X of the window does."""
        self.manager.ask_to_close(int(self._xdotool("search", "--class", "Nokomon").split()[0]))
        self.game.wait(timeout=20)
        self.reader.join(5)

    def close(self):
        self.manager.leave()
        super().close()


class WindowsPlay(WindowsGame):
    """Its window is closed as a player closes it, at every end."""

    def __init__(self, work):
        super().__init__(work)
        self.folder = work / "played"
        shutil.copytree(ROOT / "build/windows", self.folder)

    def begin(self, order):
        (self.folder / "override.cfg").write_text(override(PLAYER.as_posix(), order), encoding="utf-8")
        self.launch(self.folder, *FAST, "--resolution", "%dx%d" % smoke_build.SIZE)
        # The game opens its pause menu when another window comes to the front.
        self._bring_to_front()

    def is_running(self):
        return self.game.poll() is None

    def end(self, _save):
        self.stop()

    def just_close(self, _save):
        self.stop()


class _ClientMessage(ctypes.Structure):
    _fields_ = [("type", ctypes.c_int), ("serial", ctypes.c_ulong), ("send_event", ctypes.c_int),
                ("display", ctypes.c_void_p), ("window", ctypes.c_ulong), ("message_type", ctypes.c_ulong),
                ("format", ctypes.c_int), ("data", ctypes.c_long * 5), ("room", ctypes.c_long * 12)]


class WindowManager:
    """As much of one as it takes to close a window. There is none on the display of the play."""

    def __init__(self, display_name):
        self.x11 = ctypes.CDLL("libX11.so.6")
        self.x11.XOpenDisplay.restype = ctypes.c_void_p
        self.x11.XInternAtom.restype = ctypes.c_ulong
        self.x11.XInternAtom.argtypes = [ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
        self.x11.XSendEvent.argtypes = [ctypes.c_void_p, ctypes.c_ulong, ctypes.c_int, ctypes.c_long, ctypes.c_void_p]
        self.x11.XFlush.argtypes = [ctypes.c_void_p]
        self.x11.XCloseDisplay.argtypes = [ctypes.c_void_p]
        self.display = self.x11.XOpenDisplay(display_name.encode())
        if not self.display:
            raise Failure("no display to close the window on")
        # The engine asks for this name when it starts, and does not add it itself.
        self.protocols, self.delete = (
            self.x11.XInternAtom(self.display, name, 0) for name in (b"WM_PROTOCOLS", b"WM_DELETE_WINDOW"))
        self.x11.XFlush(self.display)

    def ask_to_close(self, window):
        client_message = 33
        event = _ClientMessage(type=client_message, window=window, format=32, message_type=self.protocols)
        event.data[0] = self.delete
        self.x11.XSendEvent(self.display, window, 0, 0, ctypes.byref(event))
        self.x11.XFlush(self.display)

    def leave(self):
        self.x11.XCloseDisplay(self.display)


class WebPlay(WebGame):
    def __init__(self, work, by_touch=False):
        super().__init__(work)
        self.by_touch = by_touch
        BuildHandler.added.update({name: (PLAYER / name).read_bytes() for name in SCRIPTS})
        BuildHandler.pages["play.html"] = (["override.cfg", *SCRIPTS], FAST)

    def begin(self, order):
        BuildHandler.added["override.cfg"] = override("", order).encode()
        self._launch()
        if self.by_touch:
            self._send("Emulation.setTouchEmulationEnabled", enabled=True, maxTouchPoints=5)
        self._send("Page.addScriptToEvaluateOnNewDocument", source=FRAMES_AT_ONCE)
        self._send("Page.navigate", url=self.url + "play.html")

    def is_running(self):
        return self.chrome.poll() is None

    def end(self, save):
        self._wait_for_storage(save)
        self._quit_chrome()

    def just_close(self, save):
        """Close the tab, as with the X on it, and only then the browser."""
        self._wait_for_storage(save)
        self._send("Page.close")
        time.sleep(1)
        self._quit_chrome()

    def _wait_for_storage(self, save):
        # The browser writes the file to its storage a moment later.
        if save:
            wait_for("the save in the browser's storage", lambda: (self.save() or [0, None])[1] == json.loads(save), 20)


class Run:
    """What happened in one build."""

    def __init__(self, name, folder):
        self.name = name
        self.folder = folder / name
        self.folder.mkdir(parents=True)
        self.steps = []
        self.battles = []
        self.findings = []
        self.problems = []
        self.pictures = {}
        self.seconds = 0.0
        self.real_seconds = 0.0

    def play(self, game, order, just_close=False):
        """Play one part and return its last message. `just_close` leaves without a word."""
        planned = {}
        started = time.monotonic()
        seen = len(game.log)
        heard = started
        end = {}
        game.begin(order)
        while not end:
            lines = game.log[seen:]
            seen += len(lines)
            for line in lines:
                if line.startswith(MARK):
                    heard = time.monotonic()
                    message = json.loads(line[len(MARK):])
                    if "steps" in message:
                        planned = dict(message["steps"])
                    elif "before_decision" in message:
                        self.before_decision = message["before_decision"]
                    elif "end" in message:
                        end = message
                    else:
                        self._take_in(message)
                else:
                    self._look_for_problem(line)
            now = time.monotonic()
            if not end and (not game.is_running() or now - heard > SILENCE or now - started > PART_TIMEOUT):
                done = {step["step"] for step in self.steps}
                for step, title in (planned or {order["part"]: "Start the game"}).items():
                    if step not in done:
                        self.steps.append({"step": step, "title": title, "result": "failed", "seconds": 0,
                                           "battles": 0, "party": [], "note": "the game stopped or hangs"})
                raise Failure(f"no end of '{order['part']}'; last lines:\n" + "\n".join(line[:300] for line in game.log[-8:]))
            time.sleep(0.05)
        self.seconds += end["seconds"]
        self.real_seconds += time.monotonic() - started
        (game.just_close if just_close else game.end)(end["save"])
        for line in game.log[seen:]:  # What the game says while it closes.
            self._look_for_problem(line)
        return end

    def _look_for_problem(self, line):
        if smoke_build.is_problem(line) and not line.startswith(NO_SOUND_YET):
            self.problems.append(line)

    def _take_in(self, message):
        if "png" in message:
            picture = base64.b64decode(message["png"])
            (self.folder / (message["picture"] + ".png")).write_bytes(picture)
            if len(picture) > EMPTY_PICTURE:
                self.pictures.setdefault(message["step"], []).append(message["picture"])
        elif "result" in message:
            if message["result"] == "done" and not self.pictures.get(message["step"]):
                message.update(result="failed", note="there is no picture of it")
            self.steps.append(message)
            print("  %-6s %-8s %-14s %6.0f s %3d battles  %s" % (
                self.name, message["result"], message["step"], message["seconds"], message["battles"], message["note"]))
        elif "battle" in message:
            self.battles.append(message["battle"])
        elif "finding" in message:
            self.findings.append(message)

    def result(self, step):
        return next((entry["result"] for entry in self.steps if entry["step"] == step), "skipped")

    def is_good(self):
        return bool(self.steps) and not self.problems and all(step["result"] != "failed" for step in self.steps)


def checksums(name):
    return {path.name: hashlib.sha256(path.read_bytes()).hexdigest() for path in (ROOT / "build" / name).iterdir()}


def play_build(run, options):
    before = checksums(run.name)
    with tempfile.TemporaryDirectory(prefix="nokomon_play_", ignore_cleanup_errors=True) as folder:
        game = None
        try:
            if run.name == "web":
                game = WebPlay(Path(folder), options.touch)
            else:
                game = (WindowsPlay if run.name == "windows" else LinuxPlay)(Path(folder))
            order = {"part": "story", "way": options.way, "gamepad": options.gamepad, "touch": options.touch}
            if options.broken:
                order["broken"] = options.broken
            if options.until:
                order["until"] = [options.until]
            end = None
            if options.way == "all":
                order["closes"] = True
                end = run.play(game, {**order, "until": [CLOSED_AFTER, *order.get("until", [])]}, just_close=True)
                if run.result(CLOSED_AFTER) == "done" and options.until != CLOSED_AFTER:
                    end = run.play(game, {**order, "from": REOPENED, "state": end["state"], "carry": end["carry"]})
            elif options.way == "full":
                run.play(game, {**order, "part": "full"})
            elif options.way != "paths":
                end = run.play(game, order)
            if not options.until and end:
                run.play(game, {**order, "part": "restart", "state": end["state"],
                                "is_saved": run.result("save") == "done"})
            if not options.until and options.way == "all":
                other = run.play(game, {**order, "part": "other", "save": getattr(run, "before_decision", end["save"])})
            if options.way == "paths" or options.way == "all" and not options.until:
                saves = {} if options.way == "paths" else {"town": end["save"], "pool": other["save"]}
                for answer, water in ANSWERS.items():
                    path = {**order, "part": "path", "answer": answer, "water": water}
                    if saves:
                        path["save"] = saves[water]
                    last = run.play(game, path)
                    if not options.until:
                        run.play(game, {**order, "part": "restart", "answer": answer, "state": last["state"],
                                        "is_saved": run.result(answer + "_save") == "done"})
                # After the last answer all three are decided, and Corin asks for all against all.
                if not options.until:
                    run.play(game, {**order, "part": "full", "save": last["save"]})
        except (Failure, OSError, subprocess.SubprocessError) as problem:
            run.problems.append(str(problem))
        finally:
            if game:
                game.close()
    if checksums(run.name) != before:
        run.problems.append("the build was changed")


def prototype_lines():
    text = (ROOT / "VISION.md").read_text(encoding="utf-8").split("## First playable prototype", 1)[1]
    return [line[2:] for line in text.split("\n## ", 1)[0].splitlines() if line.startswith("- ")]


def line_result(line, run):
    """done, skipped or failed for a line of the vision, and why."""
    steps = next((steps for start, steps in PROTOTYPE.items() if line.startswith(start)), None)
    if steps is None:
        return "failed", "no step shows this line"
    by_result = {"failed": [], "skipped": [], "done": []}
    for step in steps:
        by_result[run.result(step)].append(step)
    for result, found in by_result.items():
        if found:
            return result, ", ".join(found)
    return "failed", ""


def shown(line, run):
    """Links to the pictures that show a line."""
    names = next((names for start, names in SHOWN.items() if line.startswith(start)), [])
    taken = sum(run.pictures.values(), [])
    return " ".join(f"[{name}]({run.name}/{name}.png)" for name in names if name in taken)


def write_report(runs, folder, way):
    names = [run.name for run in runs]
    out = ["# " + TITLES[way], ""]
    for run in runs:
        counts = [sum(step["result"] == result for step in run.steps) for result in ("done", "skipped", "failed")]
        out.append("- **%s:** %d steps done, %d skipped, %d failed; %d battles; %.0f minutes of play in %.0f s; %d engine errors and warnings" % (
            run.name, *counts, len(run.battles), run.seconds / 60, run.real_seconds, len(run.problems)))
    if way == "all":
        out += ["", "## First playable prototype", "", "| Line of the vision | " + " | ".join(names) + " |", "| --- |" + " --- |" * len(names)]
    for line in prototype_lines() if way == "all" else []:
        cells = ["%s (%s) %s" % (*line_result(line, run), shown(line, run)) for run in runs]
        out.append(f"| {line} | " + " | ".join(cells) + " |")
    for run in runs:
        out += ["", f"## Steps in the {run.name} build", "", "| Step | Result | Time | Battles | Party after it | The game's hint after it | Pictures |", "| --- | --- | --- | --- | --- | --- | --- |"]
        for step in run.steps:
            pictures = " ".join(f"[{name}]({run.name}/{name}.png)" for name in run.pictures.get(step["step"], []))
            result = step["result"] + (": " + step["note"] if step["note"] else "")
            out.append("| %s | %s | %.0f s | %d | %s | %s | %s |" % (
                step["title"], result.replace("|", "/").replace("\n", " "), step["seconds"], step["battles"], ", ".join(step["party"]), step.get("hint", ""), pictures))
        out += ["", "### Battles", "", "| Step | Against | First, with HP | Last, with HP | Turns | Time | Result |", "| --- | --- | --- | --- | --- | --- | --- |"]
        for battle in run.battles:
            out.append("| %s | %s | %s: %s | %s: %s | %d | %d s | %s |" % (
                battle["step"], ", ".join(battle["foes"]), battle.get("leader", "?"), battle.get("hp", "?"),
                battle.get("last", "?"), battle.get("hp_left", "?"),
                battle["turns"], battle["seconds"], battle["result"]))
        out += ["", "### Noticed by the player", ""]
        out += [f"- {found['finding']} (step {found['step']}, at {found['at']}, [picture]({run.name}/{found['picture']}.png))"
                if "picture" in found else f"- {found['finding']}" for found in run.findings] or ["Nothing."]
        out += ["", "### Engine errors and warnings", ""]
        out += ["```", *run.problems, "```"] if run.problems else ["None."]
    (folder / "report.md").write_text("\n".join(out) + "\n", encoding="utf-8")
    (folder / "report.json").write_text(json.dumps([
        {key: value for key, value in vars(run).items() if key not in ("folder", "before_decision")} for run in runs
    ], indent=1))


def main():
    sys.stdout.reconfigure(line_buffering=True, encoding="utf-8")
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("builds", nargs="*", metavar="web|linux|windows", help="default: web and linux")
    parser.add_argument("--no-build", action="store_true", help="play what is in build/ already")
    parser.add_argument("--report", type=Path, default=ROOT / "build/play", help="the folder for the report")
    parser.add_argument("--way", choices=TITLES, default="all", help="how to play; see above")
    parser.add_argument("--until", metavar="STEP", help="stop after this step")
    parser.add_argument("--break", dest="broken", metavar="STEP", help="let no key arrive during this step")
    parser.add_argument("--gamepad", action="store_true", help="play with a gamepad instead of the keys")
    parser.add_argument("--touch", action="store_true", help="play with fingers on the screen instead of the keys")
    parser.add_argument("--size", metavar="WIDTHxHEIGHT", help="of the window, default 1280x720")
    options = parser.parse_args()
    if options.broken and options.broken not in step_names():
        parser.error("--break %s is no step; the steps are: %s" % (options.broken, ", ".join(sorted(step_names()))))
    if options.gamepad and options.touch:
        parser.error("either a gamepad or fingers")
    if options.size:
        smoke_build.SIZE = tuple(int(side) for side in options.size.split("x"))
    builds = options.builds or ["linux", "web"]
    if set(builds) - {"web", "linux", "windows"}:
        parser.error("only the web, linux and windows builds can be played")
    if "windows" in builds and (sys.platform != "win32" or len(builds) > 1 or not options.no_build):
        parser.error("the windows build is played on Windows, by itself, and with --no-build")
    if not options.no_build:
        subprocess.run([ROOT / "scripts/build_game.sh", *builds], check=True)
    # Only what an earlier run has written there.
    for name in ("web", "linux", "windows"):
        shutil.rmtree(options.report / name, ignore_errors=True)
    runs = [Run(name, options.report) for name in builds]
    threads = [threading.Thread(target=play_build, args=(run, options)) for run in runs]
    for thread in threads:
        thread.start()
    for thread in threads:
        thread.join()
    write_report(runs, options.report, options.way)
    for run in runs:
        print(run.name, "PASS" if run.is_good() else "FAIL")
        for problem in run.problems[:20]:
            print("  " + problem[:500])
    print("Report:", options.report / "report.md")
    return int(not all(run.is_good() for run in runs))


if __name__ == "__main__":
    sys.exit(main())
