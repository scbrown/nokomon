"""What the players say, in a file until an agent has heard it; and as a wish until it is answered."""
import base64
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import sys
import tempfile
import threading
import time

import private_paths
from private_paths import private, private_home

# So long an agent that works may be silent before the player is told that nobody is there.
AWAY_SECONDS = 180
# What an agent has heard without doing anything after it, is said once more after so long.
AGAIN_SECONDS = 180
MOST_DONE = 200  # The oldest of what is done is forgotten, never a wish.

# waiting: nobody has heard it. heard: an agent has, and has done nothing yet.
# open: a wish, which only `answer` ends. done: answered, or acted upon.
WAITING, HEARD, OPEN, DONE = "waiting", "heard", "open", "done"


def write_private(path, data):
    """The whole file or the one from before, for the owner alone."""
    path = private(path)
    fd, new = tempfile.mkstemp(dir=private(path.parent))
    try:
        with os.fdopen(fd, "wb") as file:
            file.write(data)
        os.replace(new, path)
    finally:
        Path(new).unlink(missing_ok=True)


RESULTS = {"summary.txt", "before.json", "steps.txt", "after.json", "now.json", "compare.txt",
           "picture.png", "replay.png", "log.txt", "errors.txt"}


def result_files(folder):
    folder = private(folder)
    files = list(folder.iterdir()) if folder.exists() else []
    if any(path.name not in RESULTS or not private(path).is_file() for path in files):
        raise OSError("unexpected replay output")
    return files


def validate_hearing(one):
    if not private_paths.takes_reports:
        return
    # A first delivery and one retry. Giving either back keeps the timestamp.
    if "times" not in one and "heard" not in one and one["status"] != HEARD:
        return
    times, heard = one.get("times"), one.get("heard")
    minimum = 1 if one["status"] == HEARD else 0
    maximum = 1 if one["status"] == WAITING else 2
    if type(times) is not int or not minimum <= times <= maximum:
        raise OSError("invalid hearing count")
    # Unix epoch through year 9999. Compare directly so even huge integers are safe.
    if type(heard) not in (int, float) or not 0 <= heard < 253402300800:
        raise OSError("invalid hearing time")


def validate(one):
    if not private_paths.takes_reports:
        return
    if (not isinstance(one, dict) or not isinstance(one.get("room"), str)
            or not re.fullmatch(r"[a-z][a-z0-9_-]{0,63}", one["room"])
            or one["room"] in {"con", "nul", "aux", "prn"} or re.fullmatch(r"(com|lpt)[0-9]", one["room"])
            or any(type(one.get(key)) is not int or not 0 < one[key] <= 2**63-1 for key in ("number", "player", "game"))
            or one.get("status") not in (WAITING, HEARD, OPEN, DONE)
            or not isinstance(one.get("words"), str) or not isinstance(one.get("state"), dict)
            or not isinstance(one.get("at"), str)
            or "report" in one and (one["report"] is not True or one["words"] != "a report")):
        raise OSError("invalid wish")
    validate_hearing(one)


class Wishes:
    """One list for all rooms. Each thing said has a number, its player, its room, the picture and the state."""

    def __init__(self, folder):
        self.home = private_home(folder)
        self._list, self._pictures = private(self.home / "said.json"), private(self.home / "said")
        self.active = set()
        self.all = json.loads(self._list.read_text(encoding="utf-8")) if self._list.exists() else []
        if private_paths.takes_reports and not isinstance(self.all, list):
            raise OSError("invalid wish list")
        numbers = set()
        for one in self.all if private_paths.takes_reports else ():
            validate(one)
            if one["number"] in numbers:
                raise OSError("duplicate wish")
            numbers.add(one["number"])
            if one.get("report"):
                self.report_of(one)
        self.talk = threading.Condition()
        self._seen = {}  # room -> when an agent was there last
        self.agent_comes = False  # whether somebody brings an agent when a player speaks
        self._last = max((one["number"] for one in self.all), default=0)

    def _check_hearings(self):
        for one in self.all:
            validate_hearing(one)

    def _write(self):
        expired = [one for one in self.all if one["status"] == DONE][:-MOST_DONE]
        remove, files, directories = set(), [], []
        for one in expired:
            validate(one)
            # Without the switch nothing touches the reports from before. They go once it is on again.
            if one["number"] in self.active or one.get("report") and not private_paths.takes_reports:
                continue
            remove.add(one["number"])
            files.append(self._picture(one))
            if one.get("report"):
                report = self.report_of(one)
                folder = report.parent
                results = folder / "results"
                if any(path not in (report, results) for path in folder.iterdir()):
                    raise OSError("unexpected report contents")
                files.extend(result_files(results))
                files.append(report)
                if results.exists():
                    directories.append(results)
                directories.append(folder)
        # A failed index write must leave every previously indexed report intact.
        kept = [one for one in self.all if one["number"] not in remove]
        write_private(self._list, json.dumps(kept, indent=1, ensure_ascii=False).encode())
        self.all[:] = kept
        try:
            for path in files:
                private(path).unlink(missing_ok=True)
            for path in directories:
                private(path).rmdir()
        except OSError:
            print("expired attachment retained for inspection", file=sys.stderr)

    def _picture(self, said):
        validate(said)
        return private(self._pictures / f"{said['number']}.png")

    def picture_of(self, said):
        return self._picture(said).read_bytes() if self._picture(said).is_file() else b""

    def report_of(self, said):
        validate(said)
        root = private(private_home(self.home) / "reports")
        room = private(root / said["room"])
        folder = private(room / str(said["number"]))
        file = private(folder / "report.json")
        result_files(folder / "results")
        if said.get("report") and not file.is_file():
            raise OSError("missing report")
        return file

    def add(self, room, player, game, words, state, png="", news=False, *, report=None):
        """`news` is only told to the next agent who listens: nothing has to be done about it."""
        with self.talk:
            self._check_hearings()
            private_home(self.home)
            private(self._list)
            self._last += 1
            said = {"number": self._last, "at": datetime.now(timezone.utc).isoformat(timespec="seconds"), "room": room, "player": player,
                    "game": game, "words": words, "state": state, "status": WAITING, **({"news": True} if news else {})}
            validate(said)
            try:
                if png:
                    self._pictures.mkdir(mode=0o700, exist_ok=True)
                    write_private(self._picture(said), base64.b64decode(png))
            except (OSError, ValueError) as error:  # The words are worth more than the picture.
                print(f"a picture is lost: {type(error).__name__}", file=sys.stderr)
            if report:
                if sum(bool(one.get("report")) and one["status"] != DONE for one in self.all) >= MOST_DONE:
                    raise OSError("too many waiting reports")
                path = self.report_of(said)
                if private(report).parent.parent != self.home or report.name != "report.json" or not report.is_file():
                    raise OSError("unexpected report source")
                for folder in (path.parents[2], path.parents[1]):
                    folder.mkdir(mode=0o700, exist_ok=True)
                path.parent.mkdir(mode=0o700)
                report.replace(path)
                said["report"] = True
            self.all.append(said)
            try:
                self._write()
            except OSError:
                self.all.remove(said)
                if report:
                    private(path).unlink(missing_ok=True)
                    path.parent.rmdir()
                raise
            self.talk.notify_all()
        return said

    # --- Whether somebody is there ---

    def agent_is_in(self, rooms):
        for room in rooms:
            self._seen[room] = time.monotonic()

    def agent_away(self):
        """Seconds since an agent has listened or done something in any room, or None if there was none."""
        return round(time.monotonic() - max(self._seen.values()), 1) if self._seen else None

    def nobody_heard(self, said):
        """Waits until an agent has heard it (False), or none has been in the room for a while (True).
        Then it is a promise: only `answer` ends it. If one is on the way, it waits for that one like anything else."""
        with self.talk:
            while said["status"] == WAITING:
                if time.monotonic() - self._seen.get(said["room"], float("-inf")) > AWAY_SECONDS:
                    if not self.agent_comes:
                        self._check_hearings()
                        said["promised"] = True
                        self._write()
                    return True
                self.talk.wait(0.5)
        return False

    # --- Hearing ---

    def waiting(self, rooms):
        return [one for one in self.all if one["status"] == WAITING and one["room"] in rooms]

    def take(self, rooms, seconds, is_there=lambda: True):
        """The oldest thing that nobody has heard. None after so many seconds, or when nobody waits for it any more.
        `rooms` is a function, because a room may be opened meanwhile."""
        end = time.monotonic() + seconds
        with self.talk:
            while True:
                self._check_hearings()
                here = rooms()
                self.agent_is_in(here)
                if not is_there():
                    return None
                said = next(iter(self.waiting(here)), None) or self._heard_for_nothing(here)
                if said:
                    said.update(status=OPEN if said.get("promised") else DONE if said.get("news") else HEARD, heard=time.time(), times=said.get("times", 0) + 1)
                    self._write()
                    return said
                left = end - time.monotonic()
                if left <= 0:
                    return None
                self.talk.wait(min(left, 0.25))

    def _heard_for_nothing(self, rooms):
        """An agent took it and was not seen to do anything: it is given to the next one, and is a wish after that."""
        for one in self.all:
            if one["status"] == HEARD and one["room"] in rooms and time.time() - one["heard"] > AGAIN_SECONDS:
                if one["times"] < 2:
                    return one
                one["status"] = OPEN
                self._write()
        return None

    def give_back(self, said):
        with self.talk:
            self._check_hearings()
            validate_hearing(said)
            if not said.get("times"):
                raise OSError("wish was not heard")
            said.update(status=WAITING, times=said["times"] - 1)
            self._write()
            self.talk.notify_all()

    def acted(self, room):
        """An agent has said or changed something there."""
        with self.talk:
            self._check_hearings()
            heard = [one for one in self.all if one["status"] == HEARD and one["room"] == room]
            for one in heard:
                one["status"] = DONE
            if heard:
                self._write()

    # --- Wishes ---

    def open(self):
        return [one for one in self.all if one["status"] == OPEN or one["status"] == WAITING and one.get("promised")]

    def find(self, number):
        return next((one for one in self.all if one["number"] == number), None)

    def last_heard(self):
        self._check_hearings()
        return max((one for one in self.all if "heard" in one), key=lambda one: one["heard"], default=None)

    def end(self, said, status, **more):
        with self.talk:
            self._check_hearings()
            validate(said | dict(status=status, **more))
            said.update(status=status, **more)
            self._write()
