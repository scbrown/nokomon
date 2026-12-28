"""What the players say, in a file until an agent has heard it; and as a wish until it is answered."""
import base64
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import shutil
import sys
import threading
import time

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
    new = path.with_name(path.name + ".new")
    with os.fdopen(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "wb") as file:
        file.write(data)
    new.replace(path)


class Wishes:
    """One list for all rooms. Each thing said has a number, its player, its room, the picture and the state."""

    def __init__(self, folder):
        self._list, self._pictures = Path(folder) / "said.json", Path(folder) / "said"
        self.all = json.loads(self._list.read_text(encoding="utf-8")) if self._list.exists() else []
        self.talk = threading.Condition()
        self._seen = {}  # room -> when an agent was there last
        self.agent_comes = False  # whether somebody brings an agent when a player speaks
        self._last = max((one["number"] for one in self.all), default=0)

    def _write(self):
        for one in [one for one in self.all if one["status"] == DONE][:-MOST_DONE]:
            self.all.remove(one)
            self._picture(one).unlink(missing_ok=True)
            if one.get("report"):
                shutil.rmtree(self.report_of(one).parent, ignore_errors=True)
        write_private(self._list, json.dumps(self.all, indent=1, ensure_ascii=False).encode())

    def _picture(self, said):
        return self._pictures / f"{said['number']}.png"

    def picture_of(self, said):
        return self._picture(said).read_bytes() if self._picture(said).is_file() else b""

    def report_of(self, said):
        return self._list.parent / "reports" / said["room"] / str(said["number"]) / "report.json"

    def add(self, room, player, game, words, state, png="", news=False, *, report=None):
        """`news` is only told to the next agent who listens: nothing has to be done about it."""
        with self.talk:
            self._last += 1
            said = {"number": self._last, "at": datetime.now(timezone.utc).isoformat(timespec="seconds"), "room": room, "player": player,
                    "game": game, "words": words, "state": state, "status": WAITING, **({"news": True} if news else {})}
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
                path.parent.mkdir(parents=True, mode=0o700, exist_ok=True)
                report.replace(path)
                said["report"] = True
            self.all.append(said)
            try:
                self._write()
            except OSError:
                self.all.remove(said)
                if report:
                    path.unlink(missing_ok=True)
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
            said.update(status=WAITING, times=said["times"] - 1)
            self._write()
            self.talk.notify_all()

    def acted(self, room):
        """An agent has said or changed something there."""
        with self.talk:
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
        return max((one for one in self.all if "heard" in one), key=lambda one: one["heard"], default=None)

    def end(self, said, status, **more):
        with self.talk:
            said.update(status=status, **more)
            self._write()
