"""Rooms that are closed to each other: for a try that may fail, for a test, and for many agents at once.

Each has a worktree and a branch, a list of changes, a token, and a game without a window with a save of its own. Its
folder is a home like that of the workshop: whoever has it as NOKOMON_LIVE_HOME works in this room and in no other.

`Rooms` has the commands that go beyond one room. unseen.py runs the games.
"""
from datetime import datetime, timedelta, timezone
import hmac
import json
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import sys
import tempfile
import threading
import time

from checkout import Checkout, GitError
import private_paths
from private_paths import private
import wishes
import pixels
import reports
import resources
import unseen

FOLDER, LEFT = "isolated", "left"  # in the home of the workshop: the rooms, and what nobody took
DAYS = 7  # so long a patch of it is kept
MOST_ROOMS = 24
NOT_NEEDED = ["design"]  # four fifths of the project, and nothing of it is in the game
NEEDS_GAME = {"see", "state", "go", "compare", "code", "say"}
BEYOND = {"replay", "open", "rooms", "bring", "show", "close"}
WAYS = ("farms", "tracks", "water", "spirits", "hints", "badly")
MOST_PICTURES = 6


def patch_name(name):
    return f"{name}-{datetime.now(timezone.utc):%Y%m%d-%H%M%S}.patch"


class Door:
    """What the token of one room opens: this room."""

    def __init__(self, rooms, room):
        self.rooms, self.room = rooms, room

    def do(self, name, told, is_there=lambda: True):
        told = dict(told)
        if name in BEYOND or not (name in ("listen", "play") or hasattr(self.room, f"do_{name}")) or told.pop("room", self.room.name) != self.room.name:
            raise self.rooms.refusal(f"this token opens only the room {self.room.name}")
        return self.rooms.do_in(self.room, name, told, is_there)


class Rooms:
    """All closed rooms of a workshop, and the commands for whoever has the token of the workshop itself."""

    def __init__(self, house, make_room, linux_build=None, link=None, places=None):
        # `house` has the players and their rooms, see rooms.py. Its first room is the one beside which these are made.
        self.house, self.home, self.make_room, self.answer, self.refusal = house, house.home, make_room, house.answer, house.refusal
        self.line = unseen.Line(places, self.refusal)
        self.linux_build, self.link, self.port = linux_build and Path(linux_build).resolve(), link, None
        self.folder, self.left = private(self.home.home / FOLDER), private(self.home.home / LEFT)
        self.lock = threading.RLock()  # Rooms come and go one after the other.
        self.rooms = {}
        self.replays = set()  # Count temporary rooms without exposing a door or checkout.
        for folder in sorted(self.folder.iterdir()) if self.folder.is_dir() else ():
            try:
                if not re.fullmatch(r"try-[1-9][0-9]*", folder.name):
                    continue
                about = json.loads(private(private(folder) / "room.json").read_text(encoding="utf-8"))
                # Old interrupted replays have no live owner. Leave them for inspection.
                if "temporary" in about or not self._branch_of(folder, about["branch"]):
                    continue
                if not private(folder / "checkout/.git").is_file():
                    continue
                self._take_up(folder, about)
            except Exception as error:  # The others can be used all the same.
                print(f"the room {folder.name} cannot be opened: {error}", file=sys.stderr)
        self._throw_old_away()

    # --- Who may do what ---

    def is_at(self, port):
        """From now on rooms and their games find the workshop here."""
        self.port = port
        for room in self.rooms.values():
            wishes.write_private(room.home / "port", f"{port}\n".encode())

    def door_of(self, token):
        """The room that a token opens, or None."""
        found = [room for room in list(self.rooms.values()) if hmac.compare_digest(token.encode(), room.token.encode())]
        return Door(self, found[0]) if found else None

    def room_of_game(self, code):
        """The room that has started the game with this code, or None. The codes are long: nobody can guess one."""
        for room in list(self.rooms.values()):
            if room.unseen.code and hmac.compare_digest(str(code).encode(), room.unseen.code.encode()):
                return room
        return None

    def takes(self, name, told):
        """Whether this is for a closed room, or goes beyond one."""
        return name in BEYOND or name == "play" or told.get("room") in self.rooms

    def do(self, name, told, is_there=lambda: True, by=None):
        """`by` is the game whose player asks for it in the chat."""
        told = dict(told)
        if name in BEYOND:
            return getattr(self, f"do_{name}")(told, by)
        return self.do_in(self.target(told, by), name, {key: value for key, value in told.items() if key != "room"}, is_there)

    def target(self, told, by):
        """The room in which something shall happen: the one that is named, or that of the player."""
        if "room" in told:
            return self.named(told["room"])
        return by.room if by else self.house._room(None)

    def do_in(self, room, name, told, is_there=lambda: True):
        if room.house:
            if name == "play":
                raise self.refusal("this is the room of a player. open another one, and let the game play there")
            return room.do(name, told, is_there)
        if name == "listen":
            raise self.refusal(f"nobody plays in the room {room.name}, so nobody speaks there")
        if name == "play":
            return self._play(room, told)
        if name in NEEDS_GAME:
            with room.unseen.at_work():
                return room.do(name, told, is_there)
        return room.do(name, told, is_there)

    def named(self, name):
        return self.rooms[name] if name in self.rooms else self.house._room(name)

    def several(self, names):
        """The rooms that somebody names in one line, each once."""
        return [self.named(name) for name in dict.fromkeys(re.split(r"[\s,]+", names.strip()))]

    # --- Open and close ---

    @staticmethod
    def _branch_of(folder, branch):
        return re.fullmatch(rf"live/{re.escape(folder.name)}-[0-9]{{8}}-[0-9]{{6}}-[a-f0-9]{{4}}", branch)

    def _check_ours(self, folder, checkout):
        """Refuse a folder that holds something else than the worktree made for it. Which branch that is on says nothing:
        a person may go to one of their own. Without reports nothing is refused here."""
        if not private_paths.takes_reports:
            return
        path = private(folder / "checkout").resolve()
        link = path / ".git"
        try:
            place = (checkout.store / "gitdir").read_text(encoding="utf-8").strip()  # where git knows it to be
            ours = checkout.folder == path and (checkout.store / place).resolve() == link
            if ours and link.exists():  # An agent may have broken it. Then there is nothing of anybody else either.
                ours = (path / link.read_text(encoding="utf-8").strip().removeprefix("gitdir: ")).resolve() == checkout.store
        except (OSError, ValueError):
            ours = False
        if not ours:
            raise GitError("its folder does not hold the checkout that was made for it")

    def _take_up(self, folder, about):
        """The room in a folder that is there."""
        port_file = private(folder / "port")
        base = about["base"]
        checkout = Checkout.beside(self.home.checkout, folder / "checkout", about["branch"], about["begins"], without=NOT_NEEDED)
        self._check_ours(folder, checkout)
        room = self.make_room(folder, checkout, base, self.home)
        room.about = about
        room.private = about.get("private", True)
        room.unseen = unseen.Unseen(room, self)
        if self.port:
            wishes.write_private(port_file, f"{self.port}\n".encode())
        self.rooms[room.name] = room
        return room

    def _next_name(self):
        # A name is not used again as long as something is there that has it.
        taken = [path.name for folder in (self.folder, self.left) if folder.is_dir() for path in folder.iterdir()]
        numbers = [int(found[1]) for name in taken if (found := re.match(r"try-(\d+)", name))]
        self.last = 1 + max([getattr(self, "last", 0), *numbers])
        return f"try-{self.last}"

    def _open_one(self, source, whose):
        name = self._next_name()
        folder = private(self.folder / name)
        folder.mkdir(parents=True, mode=0o700)
        try:
            with source.work:  # not between two changes
                begins, changes = source.checkout.head, [self._as_it_leaves(change, source) for change in source.changes]
            about = {"since": datetime.now(timezone.utc).isoformat(timespec="seconds"), "from": source.name, "whose": whose, "private": source.private,
                     "base": source.base, "begins": begins, "branch": f"live/{name}-{datetime.now():%Y%m%d-%H%M%S}-{secrets.token_hex(2)}"}
            for file, data in (("changes.json", changes), ("room.json", about)):
                (folder / file).write_text(json.dumps(data, indent=1, ensure_ascii=False), encoding="utf-8")
            return self._take_up(folder, about)
        except BaseException:
            self.rooms.pop(name, None)
            self._remove(folder, None)
            raise

    def do_replay(self, told, by):
        if not private_paths.takes_reports:
            raise self.refusal("this workshop takes no reports: it was started without --reports")
        if by:
            raise self.refusal("replay is for agents")
        source = self.house._room(told.get("room"))
        queue = source.wishes
        with self.lock, queue.talk:
            number = told.get("report")
            said = queue.find(number) if type(number) is int else None
            if not said or said["room"] != source.name or not said.get("report"):
                raise self.refusal("no such report here")
            try:
                file = queue.report_of(said)
                private(self.folder).mkdir(mode=0o700, exist_ok=True)
            except OSError:
                raise self.refusal("unsafe report storage") from None
            if file in self.replays:
                raise self.refusal("this report is already replaying")
            if len(self.rooms) + len(self.replays) >= MOST_ROOMS:
                raise self.refusal("close a room first")
            self.replays.add(file)
            queue.active.add(number)
        # A closed replay only needs a private directory and a game place.
        # It never creates a Git branch, editable checkout or door.
        slot = unseen.Unseen(source, self)
        safe, folder = True, None
        try:
            self.line.take(slot, seconds=20)
            folder = Path(tempfile.mkdtemp(dir=private(self.folder)))
            if not reports.run(source.godot, file, folder):
                raise self.refusal("the report could not be replayed")
            out = queue.report_of(said).parent / "results"
            files = wishes.result_files(folder / "results")
            if not any(path.name == "summary.txt" for path in files):
                raise self.refusal("missing replay summary")
            out.mkdir(mode=0o700, exist_ok=True)
            for old in wishes.result_files(out):
                old.unlink()
            for result in files:
                result.replace(private(out / result.name))
            return self.answer("report replayed", results=str(out), report=str(file))
        except reports.engine_process.Uncertain:
            safe = False
            raise self.refusal("cannot confirm engine exit; replay place retained") from None
        except reports.NotImported:
            reports.prepare_soon(source.godot, queue.home)
            raise self.refusal("this version of the project is still being imported for replays; ask again in a few minutes") from None
        except (OSError, subprocess.TimeoutExpired):
            raise self.refusal("the report could not be replayed") from None
        finally:
            if safe:
                if folder:
                    shutil.rmtree(private(folder))
                self.line.leave(slot)
                with self.lock, queue.talk:
                    self.replays.remove(file)
                    queue.active.remove(number)

    def do_open(self, told, by):
        source, count = self.named(told["from"]) if "from" in told else by.room if by else self.home, told.get("count", 1)
        if count < 1:
            raise self.refusal("count is how many rooms to open, at least 1")
        wants_game = not told.get("no-game", False)
        if wants_game:
            unseen.check(self.linux_build, self.refusal)
        with self.lock:
            if len(self.rooms) + len(self.replays) + count > MOST_ROOMS:
                raise self.refusal(f"{len(self.rooms)} rooms are open, and more than {MOST_ROOMS} cannot be. Close some first")
            begun, opened = time.monotonic(), []
            try:
                for _ in range(count):
                    opened.append(self._open_one(source, told.get("for", "")))
            except BaseException:
                for room in opened:
                    self._close_one(room)
                raise
            seconds = round(time.monotonic() - begun, 2)
        if wants_game:
            workers = [threading.Thread(target=room.unseen.begin_early, daemon=True) for room in opened]
            for worker in workers:
                worker.start()
            for worker in workers:
                worker.join()
        unsaved = source.checkout.dirty()
        return self.answer(f"open: {', '.join(room.name for room in opened)}", rooms=[self._about(room) for room in opened],
                           seconds={"rooms": seconds, "with_games": round(time.monotonic() - begun, 2)},
                           **({"not_in_them": unsaved, "why": "changed in the checkout and not taken over"} if unsaved else {}))

    def _about(self, room):
        changes = room._open()
        return {"room": room.name, "whose": room.about["whose"], "since": room.about["since"], "from": room.about["from"], "changes": len(changes),
                "not_brought": [change["number"] for change in self.untaken(room)], "game": room.unseen.state,
                **({"takes": room.unseen.measured()} if room.unseen.is_running() else {}), "home": str(room.home), "checkout": str(room.checkout.folder)}

    def do_rooms(self, _told, _by):
        rooms = [self._about(room) for room in list(self.rooms.values())]
        of_players = [{"room": room.name, "changes": len(room._open()), "games": len(room.games), "checkout": str(room.checkout.folder)}
                      for room in list(self.house.rooms.values())]
        lines = [f"{one['room']}{' (' + one['whose'] + ')' if one['whose'] else ''}: {one['changes']} open changes, game {one['game']}" for one in rooms]
        return self.answer("\n".join(lines) or "no room is open", rooms=[*of_players, *rooms], games_at_once=self.line.places, in_line=self.line.names())

    def do_close(self, told, _by):
        rooms = self.several(told["rooms"])
        if any(room.house for room in rooms):
            raise self.refusal("this is the room of a player, and it stays")
        for room in rooms:
            if room.keeping and room.keeping["state"] == "at work":
                raise self.refusal(f"keep is still at work in {room.name}; changes tells how far it is")
            try:
                self._check_ours(room.home, room.checkout)
            except (GitError, OSError) as error:
                raise self.refusal(f"{room.name}: {error}. No room is closed") from None
        self._throw_old_away()
        patches = {room.name: self._close_one(room) for room in rooms}
        left = {name: str(path) for name, path in patches.items() if path}
        return self.answer(f"closed: {', '.join(patches)}", closed=list(patches),
                           **({"left": left, "left_until": (datetime.now() + timedelta(days=DAYS)).date().isoformat()} if left else {}))

    def _close_one(self, room):
        with self.lock:
            # From here on nobody finds it, and what is still at work there comes to its end first.
            self.rooms.pop(room.name, None)
            room.unseen.close()
            with room.work:
                patch = self._what_is_left(room)
                self._remove(room.home, room)
        return patch

    def _remove(self, folder, room):
        """The folder and the branch that were made for a room. A branch that a person made there stays."""
        git = self.home.checkout.git
        if private(folder).parent != self.folder or not re.fullmatch(r"try-[1-9][0-9]*", folder.name):
            raise GitError("unexpected room folder")
        if room:
            if not self._branch_of(folder, room.about["branch"]):
                raise GitError("unexpected room branch")
            self._check_ours(folder, room.checkout)
        if (folder / "checkout").exists():
            try:
                git("worktree", "remove", "--force", "--force", str(folder / "checkout"))
            except GitError:
                pass  # An agent has broken it. The folder goes, and git forgets it below.
        shutil.rmtree(private(folder), ignore_errors=True)  # What cannot be removed keeps no other room open.
        git("worktree", "prune")
        if room:
            git("branch", "--quiet", "-D", room.about["branch"], ok=(0, 1))

    def _what_is_left(self, room):
        """A patch of what nobody took, or None. `git am` takes it, but for what was never drawn or tried."""
        git, parts = room.checkout.git, []
        for change in self.untaken(room):
            parts.append(git("format-patch", "-1", "--stdout", "--binary", change["commit"], raw=True))
        if unsaved := room.checkout.dirty():
            git("add", "--all", "--intent-to-add", "--", *unsaved)
            parts.append(git("diff", "--binary", "HEAD", "--", *unsaved, raw=True))
        if not any(parts):
            return None
        self.left.mkdir(exist_ok=True, mode=0o700)
        path = self.left / patch_name(room.name)
        path.write_bytes(b"\n".join(parts))
        return path

    def _throw_old_away(self):
        for path in self.left.glob("*.patch") if self.left.is_dir() else ():
            if time.time() - path.stat().st_mtime > DAYS * 86400:
                path.unlink()

    def end(self):
        """The workshop ends. The rooms stay for the next time, their games do not."""
        self.line.end()
        for room in list(self.rooms.values()):
            room.unseen.close()

    # --- Bring ---

    @staticmethod
    def origin(change):
        """By what a change is known in every room: the commit in which it was made first."""
        return change.get("origin", change["commit"])

    def _as_it_leaves(self, change, room):
        """A change of a room with what another room has to know of it."""
        return change | {"origin": self.origin(change), "private": room.is_private(change)}

    def untaken(self, room):
        """What this room has and no other one has now."""
        elsewhere = {self.origin(change) for other in (*self.house.rooms.values(), *self.rooms.values()) if other is not room
                     for change in other.changes if change["state"] != "undone"}
        return [change for change in room._open() if self.origin(change) not in elsewhere]

    def _new_for(self, target, source):
        here = {self.origin(change) for change in target.changes if change["state"] != "undone"}
        return [change for change in source._open() if self.origin(change) not in here]

    def do_bring(self, told, by):
        source, target = self.named(told["source"]), self.target(told, by)
        if source is target:
            raise self.refusal(f"these are the changes of {told['source']} already")
        numbers = told.get("changes")
        wanted = [source._change(number) for number in sorted(set(numbers))] if numbers else self._new_for(target, source)
        new = {self.origin(change) for change in self._new_for(target, source)}
        for change in wanted:
            if self.origin(change) not in new:
                raise self.refusal(f"change {change['number']} of {told['source']} is here already")
        if not wanted:
            raise self.refusal(f"there is nothing new in {told['source']}")
        wanted = [self._as_it_leaves(change, source) for change in wanted]
        needs_game = any(change["kind"] == "code" for change in wanted)
        if needs_game and not target.house:
            with target.unseen.at_work():
                return target.bring(wanted, told["source"])
        return target.bring(wanted, told["source"])

    # --- Show ---

    def do_show(self, told, by):
        rooms, target = self.several(told["rooms"]), self.target(told, by)
        rooms = [room for room in rooms if room is not target]
        if not rooms:
            raise self.refusal("name the rooms whose versions are shown")
        # Each version says all in which any of them differs, so that every one can follow on every other.
        paths, values = {}, {}
        for room in rooms:
            for change in self._new_for(target, room):
                paths |= dict.fromkeys(change["shows"])
                if change["kind"] == "set":
                    values[change["file"], change["property"]] = None
        versions = [self._version(room, paths, values) for room in (target, *rooms)]
        now, names = versions[0], [room.name for room in (target, *rooms)]
        differ = [key for key in now if any(version[key] != now[key] for version in versions)]
        if not differ:
            raise self.refusal(f"{', '.join(names[1:])}: nothing differs from {names[0]}")
        # A script is not something to leaf through: the game would have to begin anew each time.
        scripts = [key for key in differ if isinstance(key, str) and key.endswith(".gd")]
        shown = [key for key in differ if key not in scripts]
        columns = [f"{index}: {name}" for index, name in enumerate(names)]
        pictures = [self._picture(versions, [key for key in shown if isinstance(key, str) and key.endswith(".png")])]
        if told.get("of"):
            pictures.insert(0, self._on_their_screens([target, *rooms], told["of"]))
        differences = [{"file": file, "property": name, "values": [None if version[file, name] is resources.NO_VALUE else version[file, name] for version in versions]}
                       for file, name in (key for key in shown if not isinstance(key, str))]
        with_player = "no game of a player is connected"
        if target.house and target.games and shown:
            messages = [{"name": name, "changes": [message for key in shown if (message := self._message(key, version[key], target))]}
                        for name, version in zip(names, versions)]
            game = target._game(told)
            target._asked(game, {"do": "leaf", "versions": messages})
            with_player = f"game {game.number} leafs through them. The player takes one with a key or a tap, and it is brought in"
        return self.answer(f"{len(rooms)} versions side by side", pictures, columns=columns, with_player=with_player,
                           **({"values": differences} if differences else {}), **({"scripts_not_shown": scripts} if scripts else {}))

    @staticmethod
    def _version(room, paths, values):
        """What a room has of all this, without what is not taken over yet."""
        with room.work:
            files = {path: room.checkout.text_at("HEAD", path) for path in paths}
            return files | {(file, name): room._value(*room._data_file(file), name) for file, name in values}

    @staticmethod
    def _message(key, value, room):
        if isinstance(key, str):
            return room.as_message(key, value)
        return {"do": "set", "path": f"res://{key[0]}", "property": key[1], "value": value} if value is not resources.NO_VALUE else None

    @staticmethod
    def _picture(versions, paths):
        """A line for each picture that differs, the smallest first, and a column for each version."""
        lines = [[version[path] for version in versions] for path in paths]
        lines.sort(key=lambda line: pixels.size_of(next(filter(None, line))))
        return pixels.in_columns(lines[:MOST_PICTURES]) if lines else None

    def _on_their_screens(self, rooms, name):
        """One thing as it stands in the game of each."""
        seen = {}
        for number, room in enumerate(rooms):
            if not room.house or room.games:
                try:
                    seen[number], = self.do_in(room, "see", {"of": name}).pictures
                except self.refusal as error:
                    raise self.refusal(f"{room.name}: {error}") from None
        return pixels.in_columns([list(seen.values())], list(seen))

    # --- Play ---

    def _play(self, room, told):
        way, until = "all", None
        for word in told.get("steps", "familiar").split():
            if word in WAYS:
                way = word
            elif until is None:
                until = word
            else:
                raise self.refusal(f"say one way ({', '.join(WAYS)}) and one step to play to")
        played = room.unseen.play({"part": "story", "way": way, **({"until": [until]} if until else {})}, until, min(told.get("wait", 100), 600))
        steps, pictures = played["steps"], played["pictures"]
        failed = [step["step"] for step in steps if step["result"] == "failed"]
        # What went wrong is worth looking at first, and then how far it came.
        order = sorted(pictures, key=lambda one: (not (one["step"] in failed or one["picture"].startswith("finding")), -pictures.index(one)))[:MOST_PICTURES]
        short = f"{sum(step['result'] == 'done' for step in steps)} steps done" + (f", failed: {', '.join(failed)}" if failed else "")
        return self.answer(short, [one["png"] for one in order], ended=played["ended"], steps=steps, pictured=[one["picture"] for one in order],
                           **{key: played[key] for key in ("findings", "errors") if played[key]}, seconds=played["seconds"])
