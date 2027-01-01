#!/usr/bin/env python3
"""The workshop: change the running game live.

Usage: tools/live/workshop.py --build FOLDER [--port 8765] [--home-network | --proxy ADDRESS [--no-code]] [--base COMMIT]
                              [--home FOLDER] [--pxl PATH] [--godot PATH] [--linux-build FOLDER] [--games N]

Serves the web build in FOLDER with the link of tools/live/game/ added to its page, and talks
with every game that has the code, or with --no-code every game that comes by way of the proxy. The build itself is not changed. Agents come in by
tools/live/nokomon-live. tools/live/README.md tells the rest.

Needs Python 3.12 or newer, git and Pixelsrc 0.14.1 (pxl), and no package.
"""
import argparse
import base64
from datetime import datetime, timezone
import hmac
from http.cookies import CookieError, SimpleCookie
import http.server
import importlib.util
import ipaddress
import itertools
import json
import os
from pathlib import Path
import secrets
import select
import shlex
import shutil
import socket
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
from urllib.parse import parse_qs, unquote, urlsplit

sys.dont_write_bytecode = True  # keep the imports below from leaving a cache folder
sys.path.insert(0, str(Path(__file__).resolve().parent))
import commands  # noqa: E402
import drawing  # noqa: E402
import finding  # noqa: E402
import isolated  # noqa: E402
import keeping  # noqa: E402
import packing  # noqa: E402
import pixels  # noqa: E402
import private_changes  # noqa: E402
import private_paths  # noqa: E402
from private_paths import checked, private, private_home, separate  # noqa: E402
import reports  # noqa: E402
import resources  # noqa: E402
import rooms  # noqa: E402
import sockets  # noqa: E402
import unseen  # noqa: E402
import wishes  # noqa: E402
from checkout import GEN, Checkout, GitError, GitFailed  # noqa: E402

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
PORT = 8765
ANSWER_SECONDS = 10  # The game has five, counted from when it reads the message. A slow one reads it late.
CODE_SECONDS = 5.5  # So long an error may take to show that new code is bad.
CODE_FIRST_SECONDS = 1.5  # Most show at once, so the answer does not wait longer. A later one takes the change back.
WRONG_CODES, WRONG_SECONDS = 5, 60
MOST_PICTURES = 6  # in one answer
NO_GAME = "no game is connected; it gets the change when it connects"
SEEN_SECONDS = 1  # So long a game may take to say what it shows. Then the pictures come in any order.
# What the properties of a creature are called that show it.
ART_PROPERTIES = {"battle_texture", "battle_idle", "battle_poses", "battle_motion", "face"}
# An agent that only looks has not yet done anything about what the player said.
LOOKS = {"games", "see", "state", "find", "get", "changes", "listen", "walk", "value"}
LOCAL = str(ipaddress.IPv4Address(socket.INADDR_LOOPBACK))
COOKIE = "nokomon_player"
PRIVATE_DEVICE = "nokomon_private_device"
TICKET = "nokomon_entry"
FORM = b"""<!doctype html><meta charset=utf-8><title>Private workshop</title>
<link rel=icon href="data:,"><form method=post action="/private/reserve">
<label>Workshop code (leave blank behind the trusted gateway)
<input type=password name=code autocomplete=off></label>
<button>Start a private session</button></form>
<form method=post action="/private/cancel"><button>Cancel pending entry</button></form>"""


class Refusal(Exception):
    """Why something is not done, for whoever asked."""


REFUSALS = (Refusal, GitError, drawing.DrawError, resources.ValueRefused, commands.Misunderstood, packing.PackRefused, OSError)


class Answer:
    def __init__(self, short, pictures=(), **data):
        self.short, self.pictures, self.data = short, [png for png in pictures if png], data

    def packed(self):
        return {"ok": True, "short": self.short, **self.data,
                "pictures": [base64.b64encode(png).decode() for png in self.pictures]}


def home_folder():
    """Outside every project: the token, the code, the checkout and the list of changes."""
    given = os.environ.get("NOKOMON_LIVE_HOME")
    return Path(given) if given else Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "nokomon-live"


def private_text(path, make):
    """What is in a private file. It is made at the first start, for the owner alone."""
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
        with os.fdopen(os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as file:
            file.write(make() + "\n")
    path.chmod(0o600)
    return path.read_text().strip()


def as_message(path, data):
    """The message that brings a file of the project into a game, or None."""
    where = f"res://{path}"
    # Where the frames of a sheet lie is for the exporters, and nothing that a game shows.
    if data is None or path.endswith("_order.txt"):
        return None
    if path.endswith(".png"):
        return {"do": "picture", "path": where, "png": base64.b64encode(data).decode()}
    if path.startswith("assets/sound/"):
        return {"do": "sound", "path": where, "bytes": base64.b64encode(data).decode()}
    # Scripts, and the generated texts: SpriteFrames and the points for hats.
    return {"do": "code", "path": where, "source": data.decode()}


class Game:
    """One running game."""

    def __init__(self, line):
        self.line, self.number, self.hello = line, 0, {}
        self.player, self.room = 1, None
        self.is_open, self.patience = True, ANSWER_SECONDS
        self._asked, self._last = {}, 0
        self.typed = None  # The last command from the chat, as a thread.
        self._lock = threading.Lock()

    def ask(self, message, seconds=None):
        """Send one message and wait for its answer, which always has "ok"."""
        return self.ask_all([message], seconds)[0]

    def ask_all(self, messages, seconds=None):
        waiting = []
        for message in messages:
            with self._lock:
                self._last += 1
                number, answered = self._last, [threading.Event(), None]
                self._asked[number] = answered
            waiting.append((number, answered))
            try:
                self.line.send(json.dumps({"id": number, **message}, ensure_ascii=False))
            except OSError:
                self.leave()
        result = []
        for number, answered in waiting:
            # Each has its time from when the one before it was done.
            came = answered[0].wait(seconds or self.patience) if self.is_open else answered[0].is_set()
            self._asked.pop(number, None)
            result.append(answered[1] if came and answered[1] else
                          {"ok": False, "why": "the game did not answer" if self.is_open else "the game is gone"})
        return result

    def take_answer(self, message):
        answered = self._asked.get(message.get("id"))
        if answered:
            answered[1] = {"ok": False, "why": "", **message}
            answered[0].set()

    def leave(self):
        self.is_open = False
        for answered in list(self._asked.values()):
            answered[0].set()

    def about(self):
        return {"game": self.number, "player": self.player, **{key: self.hello.get(key) for key in ("commit", "size", "touch")}}


class Room:
    """A checkout with its changes, the games that show them, and the talk. rooms.py has several of them."""

    as_message = staticmethod(as_message)

    def __init__(self, home, checkout, base, drawer, voice=None, godot=None, open_pull_request=keeping.open_pull_request,
                 run_tests=keeping.run_tests, name=rooms.HOME, first=None):
        # `first` is the room home, with which another one shares the numbers of the games and what is said.
        self.name, self.house = name, None
        self.private = name.startswith("private-")  # what is changed here is nobody else's business until the player says so
        self.home, self.checkout, self.base, self.drawer = Path(home), checkout, base, drawer
        self.voice, self.godot = voice, godot
        self.open_pull_request, self.run_tests = open_pull_request, run_tests
        self.games, self.heard_last = {}, None
        self.numbers = first.numbers if first else itertools.count(1)
        self.wishes = first.wishes if first else wishes.Wishes(self.home)
        self.last_words, self.trouble = "", []
        self.went = None  # The last `go`: a game without a window that begins again goes back there.
        # What was heard last, its number and the words: whatever is changed after it belongs to that wish.
        self.wish = None
        self.asked = threading.local()  # .by is the game from whose chat the command of this thread comes
        self.went_back = []  # what the game has taken back by itself and no agent has been told
        self.knowledge = finding.knowledge_of(checkout.folder, self.home / "knowledge", HERE.parent / "knowledge")
        self.work = threading.RLock()  # One change at a time.
        self.keeping = None
        # Closed rooms have one folder for `keep` together with the room home, which one at a time can use.
        self.keep_home, self.one_keep = self.home, threading.Lock()
        self._list = self.home / "changes.json"
        self.changes = json.loads(self._list.read_text()) if self._list.exists() else []

    # --- The games ---

    def join(self, game, hello):
        # Whoever joins between two changes gets both, and one that joins during a change waits for it.
        with self.work:
            game.number, game.hello, game.room = next(self.numbers), hello, self
            self.games[game.number] = game
            self._show([game], self._all_shown())
            if not game.is_open:
                self.leave(game)

    def leave(self, game):
        game.leave()
        self.games.pop(game.number, None)

    def _all_shown(self):
        """The messages that bring a fresh game to where the checkout is."""
        paths, values = {}, {}
        for change in self.changes:
            if change["state"] != "undone":
                paths |= dict.fromkeys(change["shows"])
                if change["kind"] == "set":
                    values[change["file"], change["property"]] = change["value"]
        messages = [self._message(path, self._bytes(path)) for path in paths]
        return messages + [{"do": "set", "path": f"res://{file}", "property": name, "value": value}
                           for (file, name), value in values.items()]

    def _message(self, path, data):
        """As as_message(), and for a script of data which files say a value themselves: a build no longer
        knows it of those that say just the starting value."""
        message = as_message(path, data)
        if message and path.startswith("src/data/") and path.endswith(".gd"):
            message["stated"] = resources.stated(self.checkout.folder, path, message["source"])
        return message

    def _bytes(self, path):
        file = self.checkout.folder / path
        return file.read_bytes() if file.is_file() else None

    def _show(self, games, messages):
        """Send to these games. Says what each made of it."""
        messages = [message for message in messages if message]
        result = []
        for game in games:
            answers = game.ask_all(messages)
            refused = [{"path": message["path"], "why": answer.get("why", "")}
                       for message, answer in zip(messages, answers) if not answer["ok"]]
            values = [line for answer in answers for line in self._starts(answer)]
            result.append({"game": game.number, "took": len(messages) - len(refused)} | ({"refused": refused} if refused else {})
                          | ({"values": values} if values else {}))
        return result or NO_GAME

    @staticmethod
    def _starts(answer):
        """What a game says about new starting values, for whoever reads it."""
        return [f"{one['name']} from {json.dumps(one['was'], ensure_ascii=False)} to {json.dumps(one['value'], ensure_ascii=False)}: "
                f"{one['changed']} changed, {one['kept']} not, because they hold a value of their own" for one in answer.get("starts", [])]

    def _game(self, told):
        if "game" in told:
            if told["game"] not in self.games:
                raise Refusal(f"there is no game {told['game']}")
            return self.games[told["game"]]
        if self.heard_last in self.games:
            return self.games[self.heard_last]
        if not self.games:
            raise Refusal("no game is connected")
        return self.games[max(self.games)]

    def go_back(self):
        """To where the game before this one was."""
        if self.went:
            self._asked(self._game({}), self.went)

    def _asked(self, game, message):
        end = time.monotonic() + game.patience
        while not (answer := game.ask(message))["ok"]:
            # Where nobody plays, a slow computer is no reason to give up. To look twice does no harm.
            if game.patience > ANSWER_SECONDS and message["do"] in ("see", "state") and "too long" in answer.get("why", "") and time.monotonic() < end:
                continue
            raise Refusal(f"the game says: {answer.get('why') or 'no'}")
        return answer

    def hear(self, game, message):
        """Everything that a game says by itself."""
        if "report" in message and private_paths.takes_reports:
            number = message.get("receipt")
            if type(number) is not int or not 0 < number <= 2**31:
                return
            try:
                kept = (self.house and self.games.get(game.number) is game
                        and reports.receive(self, game, message["report"]))
            except (OSError, UnicodeError, subprocess.TimeoutExpired):
                kept = False
            game.line.send(json.dumps({"receipt": number if kept else -number}))
        elif "id" in message:
            game.take_answer(message)
        elif "trouble" in message:
            trouble = {"game": game.number, "at": time.time(), **message["trouble"]}
            self.trouble = [*self.trouble, trouble][-20:]
            if trouble.get("back"):
                threading.Thread(target=self._went_back, args=(trouble,), daemon=True).start()
        elif isinstance(message.get("said"), dict):
            # The picture and the state stand beside what was said.
            said = message | message["said"]
            one = threading.Thread(target=self._heard, args=(game, said, game.typed), daemon=True)
            if str(said.get("words") or "").lstrip().startswith("/"):
                game.typed = one
            one.start()

    def _heard(self, game, said, before=None):
        words = str(said.get("words") or "").strip()
        if before and words.startswith("/"):
            before.join()  # What is typed as a command comes in its turn. Words need not wait for it.
        # The browser or the keyboard of a phone may have written it down: they do not know our names.
        if words and hasattr(self.voice, "right_names"):
            words = self.voice.right_names(words)
        if said.get("sound"):
            if not self.voice or not hasattr(self.voice, "ears"):
                game.ask({"do": "say", "words": "Nobody here can hear yet. Please write it.", "ogg": ""})
                return
            try:
                words = (self.voice.ears(base64.b64decode(said["sound"]), said.get("kind", "")) or "").strip()
            except Exception as error:  # Whatever happens to the ears, the game goes on.
                print(f"the ears failed: {type(error).__name__}", file=sys.stderr)
                words = ""
            game.ask({"do": "say", "of": "you", "words": words, "ogg": ""})
        if not words:
            return
        if words.startswith("/"):
            self.last_words = words
            answer, is_news = self._from_chat(words[1:], game)
            if answer:
                game.ask({"do": "say", "words": answer, "ogg": ""})
            if is_news:
                self.wishes.add(self.name, game.player, game.number, words, said.get("state") or {}, said.get("png") or "", news=True)
            return
        wish = self.wishes.add(self.name, game.player, game.number, words, said.get("state") or {}, said.get("png") or "")
        if self.wishes.nobody_heard(wish):
            game.ask({"do": "say", "words": rooms.COMING if self.wishes.agent_comes else rooms.NOBODY.format(wish["number"]), "ogg": ""})

    @property
    def said(self):
        """What nobody has heard yet."""
        return self.wishes.waiting([self.name])

    def _from_chat(self, line, game):
        """What the player reads, and whether the agent hears of it: which version was taken it wants to know."""
        try:
            name, *words = shlex.split(line) or [""]
            if name in commands.COMMANDS and commands.COMMANDS[name].only_agents:
                raise Refusal(f"/{name} is for agents")
            told = commands.parse(name, words)
            if any(word.name == "game" for word in commands.COMMANDS[name].words):
                told.setdefault("game", game.number)
            return (self.house or self).do(name, told, by=game).short, name == "bring"
        except (*REFUSALS, ValueError) as error:
            return str(error), False

    # --- The commands ---

    def do(self, name, told, is_there=lambda: True, by=None):
        """Run one command. `told` has been checked. `is_there` says whether somebody still waits. `by` is the
        game whose player asks for it in the chat; without one it is an agent."""
        if name == "listen":
            return self.listen(told, is_there)
        self.asked.by = by
        if not by:
            self.wishes.agent_is_in([self.name])
        answer = getattr(self, f"do_{name}")(told)
        if not by:
            self.wishes.agent_is_in([self.name])
            if name not in LOOKS:
                self.wishes.acted(self.name)
            self._tell_went_back(answer)
        if self.said:
            answer.data["unheard"] = len(self.said)
        return answer

    def do_games(self, _told):
        games = [game.about() for game in self.games.values()]
        return Answer(f"{len(games)} connected", games=games, checkout=str(self.checkout.folder), branch=self.checkout.branch)

    def do_see(self, told):
        game = self._game(told)
        answer = self._asked(game, {"do": "see", "of": told.get("of", "")})
        return Answer("a picture", [base64.b64decode(answer.get("png") or "")], game=game.number, of=told.get("of", "the screen"))

    def do_state(self, told):
        game = self._game(told)
        answer = self._asked(game, {"do": "state"})
        state = answer.get("state", {key: value for key, value in answer.items() if key not in ("id", "ok", "why")})
        return Answer("the state", game=game.number, state=state, said_last=self.last_words,
                      open_changes=[self._line(change) for change in self._open()], checkout=str(self.checkout.folder),
                      **({"trouble": self.trouble[-5:]} if self.trouble else {}))

    def do_find(self, told):
        found = finding.find_all(self.checkout.folder, drawing.read_sources(self.checkout.folder), told["words"], self.knowledge)
        return Answer("\n".join(f"{one['file']}:{one['line']} {one['name']}" for one in found[:5]) or "nothing found", found=found)

    def _transfer_path(self, file):
        parts = file.split("/")
        if any(part in ("", ".", "..") or part.lower() == ".git" or part.endswith((" ", ".")) for part in parts) or any(
                char in file for char in ("\\", ":", "\0")):
            raise Refusal("give a path relative to the checkout")
        if file.startswith(drawing.ART + "/") and file.endswith(".pxl"):
            drawing.refuse_hand_drawn([file])
        elif not (file.startswith("src/") and file.endswith(".gd")
                  or file.startswith("src/data/") and file.endswith(".tres")
                  or file.startswith("assets/sound/") and file.endswith((".wav", ".ogg", ".mp3"))):
            raise Refusal("only drawing, code, data and sound files of the workshop")
        path = self.checkout.folder / file
        if path.resolve() != path or not path.is_file() or path.stat().st_nlink != 1:
            raise Refusal("use an existing file without links in this checkout")
        return path

    def do_get(self, told):
        file = told["file"]
        with self.work:
            with self._transfer_path(file).open("rb") as source:
                data = source.read(commands.MAX_FILE + 1)
        if len(data) > commands.MAX_FILE:
            raise Refusal("file exceeds 512 KiB")
        if file.startswith("assets/sound/"):
            return Answer(file, file=file, base64=base64.b64encode(data).decode())
        return Answer(file, file=file, text=data.decode())

    def do_put(self, told):
        file = told["file"]
        if ("text" in told) == ("base64" in told):
            raise Refusal("give exactly one of text or base64")
        try:
            data = told["text"].encode() if "text" in told else base64.b64decode(told["base64"], validate=True)
        except ValueError as error:
            raise Refusal("invalid file encoding") from error
        if len(data) > commands.MAX_FILE:
            raise Refusal("file exceeds 512 KiB")
        with self.work:
            path = self._transfer_path(file)
            if path.stat().st_size > commands.MAX_FILE:
                raise Refusal("file exceeds 512 KiB")
            if not file.startswith("assets/sound/"):
                data.decode()  # Reject broken UTF-8 before replacing a source.
            with tempfile.TemporaryDirectory(dir=path.parent) as folder:
                copy = Path(folder) / "upload"
                copy.write_bytes(data)
                copy.replace(path)
        return Answer(file, file=file, size=len(data))

    def warm(self):
        """Reads what the first `find` and the first `draw` would have to read, and starts Pixelsrc once."""
        with self.work:
            self.checkout.dirty()  # In a new checkout this alone may take ten seconds.
        sources = drawing.read_sources(self.checkout.folder)
        file = next((file for file in sources.texts if file.startswith("creatures/") and drawing.colors_of(sources, file)), None)
        if file:
            # As if it were new, so that all is made that a creature can need.
            before = drawing.Sources({name: text for name, text in sources.texts.items() if name != file}, sources.config)
            try:
                self.drawer.check(sources, sources, file)
                self.drawer.draw(self.checkout.folder, drawing.Plan(before, sources))
            except drawing.DrawError as error:
                print(f"Pixelsrc is not warm: {error}", file=sys.stderr)
        finding.find_all(self.checkout.folder, sources, "warm", self.knowledge)

    def _seen(self):
        """What the games show at this moment, as paths. A thread asks, so that nobody waits for a slow game. Returns
        a function with the answer."""
        seen, games = set(), list(self.games.values())

        def ask(game):
            seen.update(path.removeprefix("res://") for path in game.ask({"do": "visible"}, SEEN_SECONDS).get("paths", []))

        asking = [threading.Thread(target=ask, args=(game,), daemon=True) for game in games]
        for thread in asking:
            thread.start()

        def answer():
            for thread in asking:
                thread.join()
            return frozenset(seen)

        return answer

    def _sources_before(self, dirty):
        """The sources as they were committed last."""
        now = drawing.read_sources(self.checkout.folder)
        texts, config = dict(now.texts), now.config
        for path in dirty:
            if path.startswith(drawing.ART + "/") and path.endswith(".pxl"):
                old = self.checkout.text_at("HEAD", path)
                texts.pop(path.removeprefix(drawing.ART + "/"), None)
                if old is not None:
                    texts[path.removeprefix(drawing.ART + "/")] = old.decode()
            elif path == "pxl.toml":
                config = drawing.tomllib.loads(self.checkout.text_at("HEAD", path).decode())
        return now, drawing.Sources(texts, config)

    def do_draw(self, told):
        with self.work:
            begun, seen = time.monotonic(), self._seen()
            if Path(told["file"]).name == "VISION.md":
                raise Refusal("VISION.md is never changed here")
            drawing.refuse_hand_drawn([Path(told["file"]).name])
            file = self.checkout.find(told["file"], drawing.ART, ".pxl")
            dirty = self.checkout.dirty(drawing.ART, "pxl.toml")
            present, before = self._sources_before(dirty)
            name = file.removeprefix(drawing.ART + "/")
            # Of all that lies changed in the folder only this file, so that the commit is whole.
            now = drawing.Sources(before.texts | {name: present.texts[name]}, present.config)
            if present.texts[name] != before.texts.get(name):
                self.drawer.check(before, now, name)
            plan = drawing.Plan(before, now)
            others = [path for path in dirty if path.endswith(".pxl") and path != file]
            more = {"changed_but_not_drawn": others} if others else {}
            if strange := drawing.strange_colors(before, now, name):
                more["mind"] = (f"until now this file had only colors of {drawing.ART}/{drawing.WORLD}, and tests hold people and places to them, "
                                "so `keep` may be refused. Take one of the nearest, unless the player wants exactly this one")
                more["nearest_colors"] = strange
            if not plan.changed and not plan.images:
                raise Refusal(f"{file} draws the same as before. Change it in {self.checkout.folder} first"
                              + (f"; {', '.join(others)} is changed, too" if others else ""))
            seconds = {"checked": time.monotonic() - begun}
            old, new, shown = {}, {}, {}
            try:
                for made in self.drawer.draw_in_turn(self.checkout.folder, plan, seen() if len(plan.images) > drawing.FEW else frozenset()):
                    was = self.checkout.texts_at("HEAD", made)
                    fresh = {path: data for path, data in made.items() if data != was[path]}
                    old, new = old | was, new | fresh
                    # Each part is shown as soon as it is drawn, and of these what can be seen comes first.
                    now_seen = seen() if fresh else frozenset()
                    messages = [as_message(path, fresh[path]) for path in sorted(fresh, key=lambda path: (path not in now_seen, path))]
                    shown = self._together(shown, self._show(self.games.values(), messages) if messages else [])
                    if fresh:
                        seconds.setdefault("first_shown", time.monotonic() - begun)
                seconds["all_shown"] = time.monotonic() - begun
                if not new:
                    raise Refusal(f"{file} is changed, but nothing that the game shows comes out different. It is no change yet")
                self.checkout.write(new)
                commit = self.checkout.commit([file, *(["pxl.toml"] if "pxl.toml" in dirty else []), *new], f"art: change {Path(file).stem}")
            except Exception:
                self._show(self.games.values(), [as_message(path, old[path]) for path in new])
                raise
            pictures = [path for path in new if path.endswith(".png")]
            change = self._add("draw", file, commit, f"`{file}`: {self._count(pictures)}", shows=sorted(new))
            picture = self._before_and_after(old, new)
            if same := drawing.same_elsewhere(before, now, name):
                more["the_same_elsewhere"] = {"colors": same, "next": f"{same[0]['file']} still has "
                                              + ", ".join(f"{one['color']} {one['is']} in line {one['line']}" for one in same)
                                              + ". It is the same creature in battle or in the world: change it there, too, and draw that file"}
            seconds["all"] = time.monotonic() - begun
            return Answer(f"change {change['number']}: {change['about']}", [picture], change=change["number"],
                          file=file, drawn=sorted(pictures), also=sorted(set(new) - set(pictures)),
                          shown=list(shown.values()) or NO_GAME, seconds={name: round(value, 2) for name, value in seconds.items()}, **more)

    @staticmethod
    def _together(shown, more):
        """The answers of _show() for one part and the next, by game."""
        for one in more if isinstance(more, list) else []:
            sum_of = shown.setdefault(one["game"], {"game": one["game"], "took": 0})
            sum_of["took"] += one["took"]
            if "refused" in one:
                sum_of["refused"] = sum_of.get("refused", []) + one["refused"]
        return shown

    @staticmethod
    def _count(pictures):
        return "no picture, only points" if not pictures else "1 picture" if len(pictures) == 1 else f"{len(pictures)} pictures"

    @staticmethod
    def _before_and_after(old, new):
        """The smallest pictures first: these are the creature itself, and the large ones its sheets."""
        pairs = [(old.get(path), data) for path, data in new.items() if path.endswith(".png") and (data or old.get(path))]
        pairs.sort(key=lambda pair: pixels.size_of(pair[1] or pair[0]))
        return pixels.side_by_side(pairs[:MOST_PICTURES]) if pairs else None

    def _data_file(self, file):
        text = (self.checkout.folder / file).read_text(encoding="utf-8")
        data = resources.DataFile(text)
        script = self.checkout.folder / (data.script or "").removeprefix("res://")
        return data, resources.types_of(script.read_text(encoding="utf-8")) if data.script and script.is_file() else {}

    @staticmethod
    def _value(data, types, name):
        """What a property is, also when the file leaves it to the script. NO_VALUE if nobody knows."""
        value = data.get(name)
        default = types.get(name, ("", None))[1]
        if value is resources.NO_VALUE and default:
            try:
                value = resources.Reader(default, {}).value()
            except (IndexError, ValueError):
                pass
        return value

    def do_set(self, told):
        with self.work:
            name = told["property"]
            # "mossling" is a creature and a place where one lives; only one of them has an attack.
            file = self.checkout.find(told["file"], "src/data", ".tres", lambda path: name in self._data_file(path)[1])
            if self.checkout.dirty(file):
                raise Refusal(f"{file} has changes that were not made with set. Put them back first")
            data, types = self._data_file(file)
            if name not in types:
                raise Refusal(f"{file} has no {name}. It has {', '.join(types)}")
            if name in ART_PROPERTIES:
                drawing.refuse_hand_drawn([Path(file).stem])
            kind = types[name][0]
            try:
                value = json.loads(told["value"])
            except ValueError:
                value = told["value"]
            if kind in ("String", "StringName") and not isinstance(value, str):
                value = told["value"]
            was = self._value(data, types, name)
            if was == value and type(was) is type(value):
                raise Refusal(f"{name} is {json.dumps(value)} already")
            text = data.with_value(name, value, kind)
            message = {"do": "set", "path": f"res://{file}", "property": name, "value": value}
            games = list(self.games.values())
            answers = [game.ask(message) for game in games]
            self.checkout.write({file: text.encode()})
            commit = self.checkout.commit([file], f"data: set {name} of {Path(file).stem}")
            if was is resources.NO_VALUE:
                was = next((answer["was"] for answer in answers if "was" in answer), None)
            words = f"`{file}`: `{name}` from {json.dumps(was, ensure_ascii=False)} to {json.dumps(value, ensure_ascii=False)}"
            change = self._add("set", file, commit, words, property=name, was=was, value=value)
            shown = [{"game": game.number, "ok": answer["ok"]} | ({} if answer["ok"] else {"why": answer.get("why", "")})
                     for game, answer in zip(games, answers)]
            return Answer(f"change {change['number']}: {name} was {json.dumps(was, ensure_ascii=False)} and is {json.dumps(value, ensure_ascii=False)}",
                          change=change["number"], file=file, property=name, was=was, now=value,
                          shown=shown or NO_GAME)

    def _take_file(self, told, folder, ending, kind):
        file = self.checkout.find(told["file"], folder, ending)
        if not self.checkout.dirty(file):
            raise Refusal(f"{file} is the same as before. Change it in {self.checkout.folder} first")
        return file, self._bytes(file), kind

    def _try_code(self, game, files):
        """Give scripts to a game. Says what is wrong with them, or None, and which new starting values it has. The game goes
        back by itself if an error follows, and tells of it. See also _went_back()."""
        since, values = time.time(), []
        for file, data in files.items():
            values += self._starts(self._asked(game, self._message(file, data)))
        while time.time() - since < CODE_FIRST_SECONDS:
            for trouble in self.trouble:
                if trouble["at"] >= since and trouble.get("back") and trouble.get("path", "").removeprefix("res://") in files:
                    trouble["is_told"] = True
                    return f"line {trouble.get('line')}: {trouble.get('text')}", values
            time.sleep(0.1)
        return None, values

    def do_code(self, told):
        with self.work:
            file, data, kind = self._take_file(told, "src", ".gd", "code")
            game = self._game(told)
            why, values = self._try_code(game, {file: data})
            if why:
                raise Refusal(f"{why} Your {file} is still in the checkout and is no change yet")
            commit = self.checkout.commit([file], f"code: change {Path(file).stem}")
            change = self._add(kind, file, commit, f"`{file}`", shows=[file])
            others = [other for other in self.games.values() if other is not game]
            return Answer(f"change {change['number']}: {file}", change=change["number"], file=file,
                          shown=[{"game": game.number, "took": 1} | ({"values": values} if values else {}),
                                 *(self._show(others, [self._message(file, data)]) if others else [])])

    def _went_back(self, trouble):
        """An error has come when `code` had answered already: then it is no change after all."""
        file = trouble.get("path", "").removeprefix("res://")
        with self.work:
            change = next((change for change in reversed(self._open()) if change["kind"] == "code" and change["file"] == file), None)
            # The time of a change is in whole seconds. An older one cannot be meant.
            if trouble.get("is_told") or not change or trouble["at"] - datetime.fromisoformat(change["at"]).timestamp() > CODE_SECONDS + 1:
                return
            tried = self._bytes(file)
            try:
                both = self._back(change)
            except (*REFUSALS, ValueError) as error:
                self.went_back.append(f"The game has taken {self._line(change)} back, but the workshop could not: {error}")
                return
            self._show([game for game in self.games.values() if game.number != trouble["game"]], self._after_undo(change, both))
            self.checkout.write({file: tried})
            self.went_back.append(f"The game has taken change {change['number']} back, because of line {trouble.get('line')}: {trouble.get('text')} "
                                  f"Your {file} is still in the checkout and is no change any more")

    def _tell_went_back(self, answer):
        if self.went_back:
            answer.data["went_back"], self.went_back = self.went_back, []

    def do_sound(self, told):
        with self.work:
            ending = Path(told["file"]).suffix
            if ending not in (".wav", ".ogg", ".mp3"):
                raise Refusal("a sound is a .wav, .ogg or .mp3 file in assets/sound/")
            file, data, kind = self._take_file(told, "assets/sound", ending, "sound")
            commit = self.checkout.commit([file], f"sound: change {Path(file).stem}")
            change = self._add(kind, file, commit, f"`{file}`", shows=[file])
            shown = self._show(self.games.values(), [as_message(file, data)])
            return Answer(f"change {change['number']}: {file}", change=change["number"], file=file, shown=shown)

    def do_go(self, told):
        game = self._game(told)
        message = {"do": "go", "place": told["place"], "rain": told.get("rain", False)}
        if "hour" in told:
            message["hour"] = told["hour"]
        self._asked(game, message)
        if told["place"]:
            self.went = message if told["place"] != "back" else None
        time.sleep(0.5)  # until the place is drawn
        picture = self._asked(game, {"do": "see", "of": ""})
        return Answer(f"at {told['place']}", [base64.b64decode(picture.get("png") or "")], game=game.number, place=told["place"])

    def do_walk(self, told):
        answer = self._asked(self._game(told), {"do": "walk", "way": told["direction"], "seconds": told["seconds"]})
        data = {key: value for key, value in answer.items() if key not in ("id", "ok", "why")}
        return Answer(f"walked {data.get('way_walked')} in {data.get('seconds')} seconds", **data)

    def do_value(self, told):
        answer = self._asked(self._game(told), {"do": "value", "of": told["of"]})
        data = {key: value for key, value in answer.items() if key not in ("id", "ok", "why")}
        return Answer(f"{told['of']} is {json.dumps(data.get('value'), ensure_ascii=False)}", **data)

    def do_compare(self, told):
        game, change = self._game(told), self._change(told.get("change"))
        if change["kind"] == "set":
            sides = [[{"do": "set", "path": f"res://{change['file']}", "property": change["property"], "value": change[side]}]
                     for side in ("was", "value")]
        else:
            sides = [[self._message(path, self.checkout.text_at(commit, path)) for path in change["shows"]]
                     for commit in (f"{change['commit']}^", change["commit"])]
        both = [{"before": before, "after": after} for before, after in zip(*sides) if before and after]
        self._asked(game, {"do": "compare", "changes": both})
        return Answer(f"the player compares change {change['number']}", game=game.number, change=change["number"])

    def _add(self, kind, file, commit, about, shows=(), **more):
        number = 1 + max((change["number"] for change in self.changes), default=0)
        words = self.last_words
        # What the player has typed as a command stands for itself.
        if self.wish and not getattr(self.asked, "by", None):
            more["wish"], words = self.wish
        more["private"] = self.private or more.get("private", False)
        # The words that led to it stay here, and are in no commit.
        self.changes.append({"number": number, "kind": kind, "file": file, "commit": commit, "about": about, "state": "open",
                             "shows": list(shows), "words": words, "at": datetime.now(timezone.utc).isoformat(timespec="seconds"), **more})
        self._write_list()
        return self.changes[-1]

    def _write_list(self):
        new = self._list.with_suffix(".new")
        with os.fdopen(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as file:
            json.dump(self.changes, file, indent=1, ensure_ascii=False)
        new.replace(self._list)

    def _open(self):
        return [change for change in self.changes if change["state"] == "open"]

    def is_private(self, change):
        """Whether nobody has said yet that this may go public. A change that does not say it counts as private."""
        return self.private or change.get("private", True)

    @staticmethod
    def _line(change):
        return f"{change['number']}: {change['about']}"

    def _change(self, number=None):
        if number is None:
            if not self._open():
                raise Refusal("there is no open change")
            return self._open()[-1]
        found = [change for change in self.changes if change["number"] == number]
        if not found or found[0]["state"] == "undone":
            raise Refusal(f"there is no change {number}" + (" any more, it was undone" if found else ""))
        return found[0]

    @staticmethod
    def _with_change(checkout, change, back=False):
        """What the files of a checkout are with a change taken back, or taken over."""
        try:
            return checkout.with_change(change["commit"], back)
        except GitError:
            if change["kind"] != "set":
                raise
        # Two values that stand in neighbouring lines meet for git, but not here.
        old, new = (resources.DataFile(checkout.text_at(commit, change["file"]).decode()) for commit in (f"{change['commit']}^", change["commit"]))
        if back:
            old, new = new, old
        here = resources.DataFile((checkout.folder / change["file"]).read_text(encoding="utf-8"))
        if here.get(change["property"]) != old.get(change["property"]):
            raise Refusal(f"another change has set {change['property']} of {change['file']}, too")
        return {change["file"]: here.with_text_of(change["property"], new).encode()}

    def _back(self, change):
        """Take the commit of a change back. Says how each file was and is: {path: (before, now)}."""
        files = self._with_change(self.checkout, change, back=True)
        unsaved = sorted(set(files) & set(self.checkout.dirty(*files))) if files else []
        if unsaved:
            raise Refusal(f"{', '.join(unsaved)} is changed in the checkout and not taken over. Draw it or put it back first")
        old = {path: self._bytes(path) for path in files}
        sources = drawing.read_sources(self.checkout.folder)
        self.checkout.write(files)
        if change["kind"] == "draw":
            # Another change may have drawn the same pictures, so they are what the sources make now.
            made = self.drawer.draw(self.checkout.folder, drawing.Plan(sources, drawing.read_sources(self.checkout.folder)))
            for path, data in made.items():
                if data != self._bytes(path):
                    old.setdefault(path, self._bytes(path))
                    self.checkout.write({path: data})
        both = {path: (data, self._bytes(path)) for path, data in old.items() if data != self._bytes(path)}
        if both:
            self.checkout.commit(list(both), f"undo: {change['file']}")
        change["state"] = "undone"
        self._write_list()
        return both

    def _after_undo(self, change, both):
        """The messages for the games once a change is taken back."""
        if change["kind"] == "set":
            value = self._value(*self._data_file(change["file"]), change["property"])
            return [{"do": "set", "path": f"res://{change['file']}", "property": change["property"],
                     "value": change["was"] if value is resources.NO_VALUE else value}]
        return [self._message(path, now) for path, (_, now) in both.items() if not path.startswith("art/")]

    def _take_back(self, gone):
        """Take these back, the newest first. Says which are, the picture, what the games made of it, and why it ended early."""
        done, first, last, seen, why = [], {}, {}, {}, ""
        for change in sorted(gone, key=lambda change: -change["number"]):
            try:
                both = self._back(change)
            except REFUSALS as error:
                if not done:
                    raise
                why = f"{self._line(change)} is not undone: {error}"
                break
            done.append(change)
            first, last = {path: pair[0] for path, pair in both.items()} | first, last | {path: pair[1] for path, pair in both.items()}
            for message in filter(None, self._after_undo(change, both)):  # Of each thing only what it is in the end.
                seen[message["path"], message.get("property")] = message
        return done, self._before_and_after(first, last), self._show(self.games.values(), list(seen.values())), why

    def _of_one_wish(self, change):
        """The open changes that were made after the same words of the player."""
        return [one for one in self._open() if one is change or change.get("wish") and one.get("wish") == change["wish"]]

    def do_undo(self, told):
        with self.work:
            change = self._change(told.get("change"))
            if change["state"] == "kept" and not change.get("only_file"):
                raise Refusal(f"change {change['number']} is kept, in {change.get('kept_in')}")
            done, picture, shown, why = self._take_back([change] if "change" in told else self._of_one_wish(change))
            lines = [self._line(one) for one in done]
            short = f"change {lines[0]} is undone" if len(lines) == 1 else f"\"{change['words']}\" is undone, {len(lines)} changes:\n" + "\n".join(lines)
            return Answer(short + (f"\n{why}" if why else ""), [picture], undone=lines, shown=shown,
                          open_changes=[self._line(one) for one in self._open()], **({"not_undone": why} if why else {}))

    def do_changes(self, _told):
        lines = [{key: change[key] for key in ("number", "state", "about", "at", "kept_in", "wish") if key in change} for change in self.changes]
        wishes, short, wish = {}, [], None
        for change in self.changes:
            if change.get("wish"):
                wishes.setdefault(change["wish"], {"wish": change["wish"], "words": change["words"], "changes": []})["changes"].append(change["number"])
                if change["wish"] != wish:
                    short.append(f"\"{change['words']}\"")
            wish = change.get("wish")
            short.append(f"{change['number']} ({change['state']}): {change['about']}")
        return Answer("\n".join(short) or "nothing is changed", changes=lines, wishes=list(wishes.values()),
                      **({"keep": self.keeping} if self.keeping else {}))

    def do_drop(self, _told):
        with self.work:
            if not self._open():
                return Answer("there is no open change", dropped=[], shown=[])
            done, _, shown, why = self._take_back(self._open())
            return Answer(f"{len(done)} taken back" + (f"\n{why}" if why else ""), dropped=[self._line(change) for change in done], shown=shown,
                          **({"not_undone": why} if why else {}))

    # --- Bring ---

    def bring(self, wanted, name):
        """Take changes of the room `name` over, all of them or none."""
        with self.work:
            start, fits, wrong, changes, touched = self.checkout.head, [], [], [], {}
            try:
                for change in wanted:
                    try:
                        changes.append(self._bring_one(change, name, touched))
                        fits.append(change["number"])
                    except (GitError, Refusal) as error:
                        wrong.append(f"change {change['number']} ({change['about']}) does not fit: {error}")
                if wrong:
                    raise Refusal("\n".join(wrong) + "\nSo nothing is brought." + (f" Without it these fit: {' '.join(map(str, fits))}" if fits else ""))
                messages = [self._message(path, self._bytes(path)) for path in dict.fromkeys(path for change in changes for path in change["shows"])]
                messages += [{"do": "set", "path": f"res://{change['file']}", "property": change["property"], "value": change["value"]}
                             for change in changes if change["kind"] == "set"]
                scripts = {path: self._bytes(path) for path in touched if path.endswith(".gd")}
                if scripts and (why := self._try_code(self._game({}), scripts)[0]):
                    raise Refusal(f"the game does not take the code of {name}: {why} So nothing is brought.")
            except BaseException:
                self._as_it_was(start, touched)
                raise
            for change in changes:
                self._add(**change)
            # Whoever takes a version takes back a version: it counts as one wish, whatever was said before it.
            brought = self.changes[-len(changes):]
            for change in brought:
                change.update(wish=f"{name}, brought as {brought[0]['number']}", words=f"the version of {name}")
            self._write_list()
            shown = self._show(self.games.values(), messages)
            numbers = [change["number"] for change in self.changes[-len(changes):]]
            picture = self._before_and_after(touched, {path: self._bytes(path) for path in touched})
            lines = [self._line(change) for change in self.changes[-len(changes):]]
            return Answer(f"The version of {name} is here now. /undo takes it back.", [picture], brought=fits, changes=numbers, lines=lines, shown=shown)

    def _bring_one(self, change, name, touched):
        """Commit one change of another room here. `touched` notes how each file was before the first."""
        files = self._with_change(self.checkout, change)
        unsaved = sorted(set(files) & set(self.checkout.dirty()))
        if unsaved:
            raise Refusal(f"{', '.join(unsaved)} is changed here and not taken over. Draw it or put it back first")
        more = {}
        if change["kind"] == "set":
            more = {"property": change["property"], "was": self._value(*self._data_file(change["file"]), change["property"]), "value": change["value"]}
            if more["was"] is resources.NO_VALUE:
                more["was"] = change["was"]
        sources = drawing.read_sources(self.checkout.folder)
        self._write_noted(files, touched)
        if change["kind"] == "draw":
            # What the sources of both rooms make together.
            made = self.drawer.draw(self.checkout.folder, drawing.Plan(sources, drawing.read_sources(self.checkout.folder)))
            made = {path: data for path, data in made.items() if data != self._bytes(path)}
            self._write_noted(made, touched)
            files |= made
        if not files:
            raise Refusal("all of it is here already")
        commit = self.checkout.commit(list(files), self.checkout.git("log", "-1", "--format=%s", change["commit"]))
        shows = [path for path in files if path.startswith(GEN)] if change["kind"] == "draw" else change["shows"]
        return {"kind": change["kind"], "file": change["file"], "commit": commit, "about": change["about"], "shows": sorted(shows),
                "origin": change.get("origin", change["commit"]), "brought_from": name, "private": change["private"], **more}

    def _write_noted(self, files, touched):
        for path in files:
            touched.setdefault(path, self._bytes(path))
        self.checkout.write(files)

    def _as_it_was(self, start, touched):
        """Take back what was begun and not finished, in the files, in git and in the games."""
        self.checkout.write(touched)
        self.checkout.git("update-ref", "HEAD", start)
        if touched:
            self.checkout.git("reset", "--quiet", "HEAD", "--", *touched)
        scripts = [self._message(path, data) for path, data in touched.items() if path.endswith(".gd") and data is not None]
        if scripts and self.games:
            self._show(self.games.values(), scripts)

    # --- Pack ---

    def do_pack(self, told):
        """The same messages that a fresh game gets, in one file."""
        with self.work:
            name, by, about = told["name"].strip(), told.get("by", "").strip(), told.get("about", "").strip()
            packing.check_words(name, by, about)
            wanted = [self._change(number) for number in told.get("only", [])] or [one for one in self.changes if one["state"] != "undone"]
            if not wanted:
                raise Refusal("nothing is changed, so there is nothing to pack")
            code = [change for change in wanted if change["kind"] == "code"]
            if code:
                raise Refusal(f"{'; '.join(self._line(change) for change in code)}: this is code, and a pack may hold none. "
                              "Choose the others with --only; code gets into the game with keep")
            paths, values = {}, {}
            for change in sorted(wanted, key=lambda one: one["number"]):
                paths |= dict.fromkeys(change["shows"])
                if change["kind"] == "set":
                    if change["property"] in packing.NEVER:
                        raise Refusal(f"{self._line(change)}: a save could not be opened without the pack, so it may not hold this")
                    values[change["file"], change["property"]] = change["value"]
            messages = [packing.message_of(path, self._bytes(path), self.checkout.text_at(self.base, path)) for path in paths]
            messages = [message for message in messages if message]
            messages += [{"do": "set", "path": f"res://{file}", "property": key, "value": value} for (file, key), value in values.items()]
            data, picture = packing.packed(name, messages, by, about, self.checkout.git("rev-parse", "--short=8", self.base))
            file = self.home / "packs" / (packing.id_of(name) + packing.ENDING)
            file.parent.mkdir(exist_ok=True)
            file.write_bytes(data)
            return Answer(f"the pack {name} is {file}", [picture], file=str(file), size=len(data), holds=[self._line(change) for change in wanted],
                          next="In the game: Settings, Packs, and add this file there")

    # --- Keep ---

    def do_keep(self, told):
        with self.work:
            if self.keeping and self.keeping["state"] == "at work":
                raise Refusal("an earlier keep is still at work; changes tells how far it is")
            wanted = [self._change(number) for number in told.get("changes", [])] or self._open()
            if not wanted:
                raise Refusal("there is no open change")
            for change in wanted:
                # What is only in a file can still become a pull request.
                if change["state"] != "open" and not change.get("only_file"):
                    raise Refusal(f"change {change['number']} is kept already")
            wanted.sort(key=lambda change: change["number"])
            file_only, public = told.get("file-only", False), told.get("public", False)
            secret = [str(change["number"]) for change in wanted if self.is_private(change)]
            if secret and not file_only and not public:
                by = getattr(self.asked, "by", None)
                raise Refusal(f"Private until now, or nobody can tell any more in which room it was made: change {', '.join(secret)}. "
                              "A pull request is public: everybody can read it on GitHub, and it cannot be taken back. "
                              f"{'Do you want that?' if by else 'Ask the player whether they want that.'} "
                              f"If yes: {self._keep_again(wanted, told.get('title'), '--public')}\n"
                              f"If no, nothing has to be done. Only as a file: {self._keep_again(wanted, told.get('title'), '--file-only')}")
            again = self._keep_again(wanted, told.get("title"), *(["--file-only"] if file_only else []), *(["--public"] if public else []))
            self.keeping = report = {"state": "at work", "step": "collect the changes", "changes": [change["number"] for change in wanted]}
        done = threading.Event()

        def work():
            try:
                with self.one_keep:
                    self._keep(wanted, told.get("title"), report, file_only=file_only)
            except GitFailed as error:
                report.update(state="failed", why=f"git could not do it just now. Perhaps another room keeps something at the same moment. Nothing is lost, "
                                                  f"and every change is as it was. Try it again: {again}\n{error}"[:3000])
            except Exception as error:  # It is told by `changes`, whatever it was.
                report.update(state="failed", why=str(error)[:3000] or type(error).__name__)
            done.set()

        threading.Thread(target=work, daemon=True).start()
        done.wait(told.get("wait", 45))
        short = {"at work": f"at work: {report['step']}. changes tells how it went", "failed": f"not kept: {report.get('why')}"}
        return Answer(short.get(report["state"], f"kept: {report.get('pull_request') or report.get('next')}"), keep=dict(report))

    def _keep_again(self, wanted, title, *flags):
        """The line with which whoever asked says `keep` for these changes, in the chat or as an agent."""
        by = getattr(self.asked, "by", None)
        words = ["keep", *(str(change["number"]) for change in wanted), *flags, *(["--title", title] if title else [])]
        return "/" * bool(by) + shlex.join(words if by else [*words, "--room", self.name])

    def _keep(self, wanted, title, report, *, file_only):
        main = self.base
        if not file_only and "origin" in self.checkout.git("remote").split():
            self.checkout.git("fetch", "--quiet", "origin", "main", far=True)
            main = self.checkout.git("rev-parse", "FETCH_HEAD")
        stems = list(dict.fromkeys(Path(change["file"]).stem.removesuffix("_poses") for change in wanted))
        branch = f"live-{'-'.join(stems[:3])}-{datetime.now(timezone.utc):%Y%m%d-%H%M%S}".replace("_", "-")
        branch = self.checkout.new_branch(branch, main)
        # A folder of its own that stays, so that the engine imports only what is new.
        copy = Checkout.beside(self.checkout, self.keep_home / "keep", None, main)
        copy.git("checkout", "--quiet", "--force", branch, "--")
        copy.git("clean", "--quiet", "-fd")
        first = drawing.read_sources(copy.folder)
        for change in wanted:
            files = self._with_change(copy, change)
            if files:
                copy.write(files)
                # Whoever gets the file of a single change reads its title nowhere else.
                message = title if title and len(wanted) == 1 else self.checkout.git("log", "-1", "--format=%s", change["commit"])
                copy.commit(list(files), message)
        report["step"] = "make the generated files anew"
        now = drawing.read_sources(copy.folder)
        plan = drawing.Plan(first, now)
        # With the scripts of the main line: no change of the workshop can touch these.
        made = drawing.Drawer(self.drawer.pxl, copy.folder / "scripts").draw(copy.folder, plan)
        copy.write({path: data for path, data in made.items() if data != copy.text_at("HEAD", path)})
        if (copy.folder / "scripts/build_book.py").is_file():
            drawing.run([sys.executable, "scripts/build_book.py"], copy.folder, self.drawer.pxl)
        if copy.dirty():
            copy.commit(copy.dirty(), "chore: make the generated files anew")
        paths = [path for path in copy.git("diff", "--name-only", "--no-renames", "-z", main, "HEAD").split("\0") if path]
        if not paths:
            raise Refusal("the main line has all of this already")
        report["step"] = "run the nearest tests"
        tests = self.run_tests(copy.folder, paths, self.godot, lambda step: report.update(step=step))
        report["tests"] = {name: result for name, result, _ in tests}
        failed = [f"{name}:\n{said}" for name, result, said in tests if result == "failed"]
        if failed:
            raise Refusal("the tests say no, so nothing is kept yet. Change what they name, draw it, and keep again.\n" + "\n".join(failed))
        kind = "feat(art)" if wanted[0]["kind"] == "draw" else "feat"
        title = title or f"{kind}: change {', '.join(stems)} while playing".replace("_", " ")

        def as_file(missing=None):
            report["step"] = "write the patch"
            body = keeping.body_of(wanted, [], tests, "", main, copy.head)
            file = keeping.write_patch(copy, main, self.home / "patches" / f"{branch}.patch", title, body)
            more = {"file": str(file), "next": f"it is in the file {file}"}
            if missing is not None:
                numbers = " ".join(str(change["number"]) for change in wanted)
                more["why_no_pull_request"] = str(missing)
                more["next"] += f". Send it to somebody of the project, or log in to GitHub and say keep {numbers} for a pull request"
            return {"kept_in": str(file), "only_file": True}, more

        if file_only:
            kept, more = as_file()
        else:
            report["step"] = "open the pull request"
            pictures = []
            for path in paths:
                if path.startswith(GEN) and path.endswith(".png") and (data := copy.text_at("HEAD", path)):
                    width, height = pixels.size_of(data)
                    pictures.append((path, copy.text_at(main, path) is not None, width * max(1, min(256 // width, 256 // height))))
            body = keeping.body_of(wanted, pictures[:30], tests, copy.repository(), main, copy.head)
            try:
                address = self.open_pull_request(copy, branch, title, body)
                kept, more = {"kept_in": address}, {"pull_request": address}
            except keeping.NoAccount as missing:
                kept, more = as_file(missing)
        for change in wanted:
            change.pop("only_file", None)
            change.update(state="kept", **kept)
        with self.work:
            self._write_list()
        report.update(state="done", step="", **more, branch=branch, commit=copy.head)

    # --- Talk ---

    def listen(self, told, is_there=lambda: True):
        return self.heard(self.wishes.take(lambda: [self.name], min(told.get("wait", 45), 3600), lambda: is_there() and not self.went_back))

    def heard(self, said):
        """The answer for the agent who listens."""
        if not said:
            count = len(self.wishes.open())
            answer = Answer("nobody has said anything", said=None, next="call listen again", **({"open_wishes": count} if count else {}))
            self._tell_went_back(answer)
            return answer
        self.heard_last = said["game"]
        self.take_up(said)
        answer = Answer(said["words"], [self.wishes.picture_of(said)], said=said["words"], wish=said["number"], at=said["at"],
                        player=said["player"], game=said["game"], room=self.name, checkout=str(self.checkout.folder), state=said["state"],
                        open_changes=[self._line(change) for change in self._open()])
        if said.get("report") and private_paths.takes_reports:
            answer.data.update(report=str(self.wishes.report_of(said)),
                               next=f"replay {said['number']} --room {self.name}")
        if said.get("promised"):
            answer.data["next"] = (f"The player was told that this is written down. When it is done, or cannot be, call answer {said['number']}: "
                                   "they hear it even if their game comes back only later")
        self._tell_went_back(answer)
        answer.give_back = lambda: self.wishes.give_back(said)
        return answer

    def take_up(self, said):
        """From now on what is changed belongs to these words."""
        self.wish, self.last_words = (said["number"], said["words"]), said["words"]

    def speak(self, game, words):
        """Say it in this game. The answer has "with_voice"."""
        sound = b""
        if self.voice and hasattr(self.voice, "mouth"):
            try:
                sound = self.voice.mouth(words) or b""
            except Exception as error:  # Without a voice the words still stand in the chat.
                print(f"the mouth failed: {type(error).__name__}", file=sys.stderr)
        return game.ask({"do": "say", "words": words, "ogg": base64.b64encode(sound).decode()}) | {"with_voice": bool(sound)}

    def do_say(self, told):
        game = self._game(told)
        answer = self.speak(game, told["words"])
        if not answer["ok"]:
            raise Refusal(f"the game says: {answer.get('why') or 'no'}")
        return Answer("said", game=game.number, with_voice=answer["with_voice"])


class Gate:
    """Lets a game in by the code of its player. Guessing is slow for everybody together."""

    def __init__(self, code, codes=None):
        self.code, self.wrong = code, []
        self.codes = codes or (lambda: {1: code})  # number of the player -> code
        self._lock = threading.Lock()

    def let_in(self, code):
        """The number of the player and None, or None and why not."""
        with self._lock:
            now = time.monotonic()
            self.wrong = [at for at in self.wrong if now - at < WRONG_SECONDS]
            if len(self.wrong) >= WRONG_CODES:
                return None, "too many wrong codes; wait a minute"
            for player, right in self.codes().items():
                if hmac.compare_digest(str(code).encode(), right.encode()):
                    return player, None
            self.wrong.append(now)
            return None, "wrong code"


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

    def __init__(self, address, house, gate, token, build, link=HERE / "game", linux_build=None, places=None, proxy=None, no_code=False):
        self.proxy = proxy  # the only other computer that is heard, or None for all that reach the address
        if no_code and not proxy:
            raise ValueError("without a proxy every game needs the code")
        house.no_code = no_code
        self.house, self.room, self.gate, self.token = house, house.home, gate, token
        separate(house.home.home, build)
        self.build = Path(build).resolve() if build else None
        self.link = load_part(Path(link) / "add_to_build.py")
        self.added = {}  # what the page of a player gets besides the build: number -> name -> bytes
        self.rooms = None
        super().__init__(address, Handler)
        self.rooms = house.closed = isolated.Rooms(house, closed_room, linux_build, self.link, places)
        self.rooms.is_at(self.server_port)

    def verify_request(self, _request, client_address):
        return not self.proxy or client_address[0] in (LOCAL, self.proxy)

    def asks_no_code(self, client_address):
        """What comes past the proxy, from this computer, still needs the code: nobody has looked at who it is."""
        return self.house.no_code and client_address[0] == self.proxy

    def door_of(self, token):
        """What a token opens: everything, one closed room, or nothing."""
        if hmac.compare_digest(token.encode(), self.token.encode()):
            return self.house
        return self.rooms.door_of(token)

    def server_close(self):
        super().server_close()
        if self.rooms:
            self.rooms.end()

    def handle_error(self, request, client_address):
        if not isinstance(sys.exception(), (ConnectionError, TimeoutError)):
            super().handle_error(request, client_address)

    def page(self, player=1, entry=None):
        """The page of the build with the link added, for one player. The build itself is not changed."""
        html = checked(self.build / "index.html").read_text(encoding="utf-8")
        if not self.link:
            raise Refusal("tools/live/game/add_to_build.py is not there, so the game cannot be linked")
        # With the code of the checkout, so that a page that is loaded again begins with the open changes.
        if entry:
            room, page = entry.room, entry.page
        else:
            with self.house.lock:
                room, page = self.house.room_of(player), self.house.page_of(player)
                if room.name.startswith("private-"):
                    raise Refusal("private entry required")
        checkout = room.checkout
        with tempfile.TemporaryDirectory(prefix="nokomon-live-") as folder:
            checkout.copy_of(["src", "project.godot"], folder)  # without what somebody is just writing
            added = self.link.files(project=Path(folder), commit=checkout.git("rev-parse", "--short=8", room.base), player=player, room=page,
                                    **({"reports": True} if private_paths.takes_reports else {}))
        if entry:
            if not all(added.get(name) for name in self.link.REQUIRED_FILES):
                raise Refusal("incomplete private build")
            html = self.link.page(html, list(added), prefix=entry.prefix + "live/", private=True)
            with self.house.lock:
                if not self.house._valid(entry):
                    raise Refusal("private entry unavailable")
                if not self.house._quiet():
                    return None  # An ordinary hello is pending. Keep the ticket for a retry.
                entry.files = added
            return html
        self.added[player] = added
        return self.link.page(html, list(added), prefix="/live/" if player == 1 else f"/live/{player}/")


def load_part(path):
    """A Python file beside this one, which another part of the workshop brings, or None."""
    if not path.is_file():
        return None
    try:
        spec = importlib.util.spec_from_file_location(path.stem, path)
        part = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(part)
        return part
    except Exception as error:  # Without it everything else still works.
        print(f"{path.name} cannot be used: {error!r}", file=sys.stderr)
        return None


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version, sys_version = "workshop", ""
    timeout = 60

    def log_message(self, *_arguments):
        pass

    def _send(self, body, kind="application/json", status=200, keep=False, more=()):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "max-age=600" if keep else "no-store")
        for name, value in more:
            self.send_header(name, value)
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = unquote(urlsplit(self.path).path).lstrip("/")
        if self.headers.get("Upgrade", "").lower() == "websocket":
            self._game("/" + path)
        elif path == "private" or path.startswith("private/"):
            self._private_get("/" + path)
        elif path in ("", "index.html"):
            self._page()
        elif path.startswith("live/"):
            player, _, name = path.removeprefix("live/").rpartition("/")
            added = self.server.added.get(int(player) if player.isdecimal() else 1, {}).get(name)
            self._send(added, "application/octet-stream") if added is not None else self.send_error(404)
        else:
            self._build_file(path)

    def _build_file(self, path):
        try:
            file = checked(self.server.build / path).resolve() if self.server.build else None
        except OSError:
            file = None
        if not file or not file.is_relative_to(self.server.build) or not file.is_file():
            self.send_error(404)
            return
        self._send(file.read_bytes(), "application/wasm" if file.suffix == ".wasm" else self.guess_type(file.name))

    def _private_credentials(self):
        return (self._device(PRIVATE_DEVICE), self._device(TICKET),
                self.server.asks_no_code(self.client_address))

    def _bound(self):
        return self.server.house.bound(*self._private_credentials())

    def _unavailable(self):
        self._send(b"Private entry unavailable.", "text/plain", status=403)

    def _private_get(self, path):
        if path in ("/private", "/private/"):
            device = self._device(PRIVATE_DEVICE)
            if not rooms.DEVICE.fullmatch(device):
                device = secrets.token_hex(16)
            cookie = f"{PRIVATE_DEVICE}={device}; Path=/private; SameSite=Strict; HttpOnly"
            self._send(FORM, "text/html", more=[("Set-Cookie", cookie)])
            return
        entry = self._bound()
        if not entry or not path.startswith(entry.prefix):
            return self._unavailable()
        name = path.removeprefix(entry.prefix)
        if not name:
            try:
                html = self.server.page(entry.player, entry)
            except Exception:
                self.server.house.cancel(entry)
                return self._unavailable()
            if html is None:
                return self._unavailable()
            self._send(html.encode(), "text/html; charset=utf-8")
        elif entry.files and name.startswith("live/"):
            data = entry.files.get(name.removeprefix("live/"))
            if data is None:
                return self._unavailable()
            self._send(data, "application/octet-stream")
        elif entry.files and "/" not in name and not name.endswith(".html"):
            self._build_file(name)
        else:
            self._unavailable()

    def _private_post(self, path):
        self.close_connection = True
        house = self.server.house
        try:
            origin = urlsplit(self.headers.get("Origin", ""))
            size = int(self.headers.get("Content-Length", "0"))
            if (origin.scheme not in ("http", "https") or origin.netloc != self.headers.get("Host")
                    or not 0 <= size <= 512 or not self.server.build):
                return self._unavailable()
            if path == "/private/cancel":
                house.cancel_owned(*self._private_credentials())
                self._send(b"", status=204)
                return
            if path != "/private/reserve":
                return self._unavailable()
            code = parse_qs(self.rfile.read(size).decode()).get("code", [""])[0]
            gateway = self.server.asks_no_code(self.client_address)
            if (code or not gateway) and not self.server.gate.let_in(code)[0]:
                return self._unavailable()
            entry = house.reserve(self._device(PRIVATE_DEVICE), gateway)
        except Exception:
            return self._unavailable()
        if not entry:
            return self._unavailable()
        cookie = f"{TICKET}={entry.ticket}; Path=/private; Max-Age={rooms.PRIVATE_SECONDS}; SameSite=Strict; HttpOnly"
        self._send(b"", status=303, more=[("Location", entry.prefix), ("Set-Cookie", cookie)])

    def _page(self):
        if not self.server.build:
            self._send(b"The workshop is at work, but it was given no web build.", "text/plain", 404)
            return
        player, known = self._player()
        # The device remembers whose it is, so that the plain address is enough the next time. Where that is all there is,
        # it has to be so for whoever follows a link, too.
        same_site = "Lax" if self.server.asks_no_code(self.client_address) else "Strict"
        remember = ("Set-Cookie", f"{COOKIE}={known}; Path=/; Max-Age=31536000; SameSite={same_site}; HttpOnly")
        try:
            self._send(self.server.page(player).encode(), "text/html; charset=utf-8", more=[remember])
        except (Refusal, ValueError) as error:
            self._send(str(error).encode(), "text/plain; charset=utf-8", 500)

    def _player(self):
        """Whose page it is, ?player=2 or as it was the last time on this device, and what the device shall remember.
        It opens nothing: the code does, or the way by which the device came."""
        house, device = self.server.house, self._device()
        given = parse_qs(urlsplit(self.path).query).get("player", [])
        if not self.server.asks_no_code(self.client_address):
            number = house.player_of((given or [device])[0]) or 1
            return number, number
        known = house.player_of(device)
        if number := given and house.player_of(given[0]) or known:
            return number, device if number == known else number
        if house.is_full():
            return 1, 1
        # The player is there only when the game says hello. Whoever only looks at the page makes none.
        return house.next_number(), device if rooms.DEVICE.fullmatch(device) else secrets.token_hex(16)

    def _device(self, wanted=COOKIE):
        """What the page has told this device to remember."""
        try:
            return next((cookie.value for name, cookie in SimpleCookie(self.headers.get("Cookie", "")).items() if name == wanted), "")
        except CookieError:
            return ""

    # --- Games ---

    def _game(self, path):
        origin, key = self.headers.get("Origin"), self.headers.get("Sec-WebSocket-Key")
        # Another page in the same browser must not reach the workshop. A game that is no page sends no origin.
        if not key or origin and urlsplit(origin).netloc != self.headers.get("Host"):
            self.send_error(403)
            return
        house = self.server.house
        private = path == "/private" or path.startswith("/private/")
        entry = self._bound() if private else None
        if private and (not origin or not entry or path != entry.prefix + "live"):
            return self._unavailable()
        line = sockets.Socket(self.connection, self.rfile)
        game = Game(line)
        if not private:
            house.arriving(game)
        try:
            self.send_response(101)
            self.send_header("Upgrade", "websocket")
            self.send_header("Connection", "Upgrade")
            self.send_header("Sec-WebSocket-Accept", sockets.answer_to(key))
            self.end_headers()
            self.close_connection = True
            self.connection.settimeout(10)
            message = json.loads(line.receive() or "{}")
            hello = message.get("hello") if isinstance(message, dict) else None
            if not isinstance(hello, dict):
                line.close(4000, "say hello first")
                return
            code, device = hello.pop("code", ""), hello.pop("device", "")
            if private:
                if code or device or not house.admit(entry, game, hello.get("room")):
                    line.close(4003, "private entry unavailable")
                    return
                self._talk(game, entry.room, house.join, hello)
                return
            if ".private-" in str(hello.get("room", "")):
                line.close(4003, "private entry unavailable")
                return
            if closed := self.server.rooms.room_of_game(code):
                house.ordinary_joined()
                game.patience = unseen.PATIENCE
                self._talk(game, closed, closed.join, hello)
                return
            asks_no_code = self.server.asks_no_code(self.client_address)
            player, why = self.server.gate.let_in(code) if code or not asks_no_code else (None, None)
            # A game that is no page has no cookie, but a name of its own.
            device = self._device() or str(device)
            if player and asks_no_code:
                house.remember(player, device)
            elif asks_no_code and (origin or not code):  # A page may still hold a code from long ago.
                player, why = house.come(device, hello.get("room") or ""), None
            if why:
                line.close(4001, why)
                return
            # A page of somebody else, or of a room that the player has left, holds other changes and another save.
            if hello.get("room") and hello["room"] != house.page_of(player):
                line.close(rooms.ANOTHER_PAGE, str(player))
                return
            game.player = player
            house.ordinary_joined()
            self._talk(game, house.room_of(player), house.join, hello)
        except (ConnectionError, TimeoutError, OSError):
            pass
        except ValueError:
            line.close(1007, "this is no JSON")
        finally:
            try:
                if game.room:
                    game.room.leave(game)
            finally:
                house.departed(game)

    def _talk(self, game, room, join, hello):
        game.room = room
        # A silent line is asked every 20 seconds; whoever does not answer is gone.
        self.connection.settimeout(60)
        threading.Thread(target=self._keep_awake, args=(game,), daemon=True).start()
        threading.Thread(target=join, args=(game, hello), daemon=True).start()
        while (text := game.line.receive()) is not None:
            message = json.loads(text)
            if isinstance(message, dict):
                game.room.hear(game, message)

    @staticmethod
    def _keep_awake(game):
        while game.is_open:
            time.sleep(20)
            try:
                game.line.ping()
            except OSError:
                return

    # --- Agents ---

    def do_POST(self):
        path = urlsplit(self.path).path
        if path.startswith("/private/"):
            return self._private_post(path)
        if self.client_address[0] != LOCAL:
            self.close_connection = True
            self.send_error(404)
            return
        name = urlsplit(self.path).path.removeprefix("/agent/")
        given = self.headers.get("Authorization", "").removeprefix("Bearer ")
        door = None if self.headers.get("Origin") else self.server.door_of(given)
        if not door:
            self.close_connection = True
            self._send(b'{"ok": false, "why": "this needs the token of the workshop"}', status=403)
            return
        try:
            size = int(self.headers.get("Content-Length") or 0)
        except ValueError:
            size = -1
        if not 0 <= size <= 1 << 20:
            self.close_connection = True
            self._send(b'{"ok": false, "why": "too large"}', status=413)
            return
        if path == "/agent/idle" and door is self.server.house:
            self.close_connection = True
            self._send(json.dumps({"idle": door.idle()}).encode())
            return
        answer = None
        try:
            told = commands.checked(name, json.loads(self.rfile.read(size) or b"{}"))
            answer = door.do(name, told, self._is_there)
            packed = answer.packed()
        except (*REFUSALS, ValueError) as error:
            packed = {"ok": False, "why": str(error)}
        except Exception as error:
            print(f"{name} failed: {error!r}", file=sys.stderr)
            packed = {"ok": False, "why": f"the workshop failed: {error!r}"}
        try:
            self._send(json.dumps(packed, ensure_ascii=False).encode())
        except OSError:
            # Nobody took it: what the player said must not be lost.
            if hasattr(answer, "give_back"):
                answer.give_back()

    def _is_there(self):
        """Whether whoever asked still waits for the answer."""
        try:
            return not (select.select([self.connection], [], [], 0)[0] and not self.connection.recv(1, socket.MSG_PEEK))
        except OSError:
            return False


def make_room(home, project=PROJECT, base="HEAD", pxl="pxl", name=rooms.HOME, first=None, **more):
    home = private_home(home)
    home.mkdir(parents=True, exist_ok=True, mode=0o700)
    project = Checkout(project)
    if not first:
        project.take_along(home)
        private_changes.note(home)
    base = project.git("rev-parse", "--verify", f"{base}^{{commit}}")
    checkout = Checkout.beside(project, home / "checkout", f"live/{datetime.now():%Y%m%d-%H%M%S}-{secrets.token_hex(2)}", base)
    shutil.rmtree(home / "build_scripts", ignore_errors=True)
    (home / "build_scripts").mkdir()
    project.copy_of(["scripts"], home / "build_scripts", base)
    room = Room(home, checkout, base, drawing.Drawer(pxl, home / "build_scripts/scripts"), name=name, first=first, **more)
    # Another room begins where the build was made, without the changes of this one.
    room.another = lambda name: make_room(home / "rooms" / name, project.folder, base, pxl, name, room, **more | {"voice": room.voice})
    return room


def closed_room(folder, checkout, base, first):
    """A room for isolated.py: it draws and keeps as the first one does, and shares nothing else with it."""
    room = Room(folder, checkout, base, first.drawer, None, first.godot, first.open_pull_request, first.run_tests, name=folder.name)
    room.token = private_text(folder / "token", lambda: secrets.token_urlsafe(32))
    room.keep_home, room.one_keep = first.keep_home, first.one_keep
    return room


def make_server(room, build=None, port=PORT, address="127.0.0.1", link=HERE / "game", **more):
    separate(room.home, build)
    port_file = private(room.home / "port")
    token = private_text(room.home / "token", lambda: secrets.token_urlsafe(32))
    is_new = not (room.home / "code").exists()
    code = private_text(room.home / "code", lambda: f"{secrets.randbelow(10000):04}")
    house = rooms.House(room, code, Answer, Refusal, is_new)
    server = Server((address, port), house, Gate(code, house.codes), token, build, link, **more)
    try:
        wishes.write_private(port_file, f"{server.server_port}\n".encode())
    except OSError:
        server.server_close()
        raise
    return server


def warm(voice):
    """The game can be played meanwhile."""
    try:
        voice.warm()
    except Exception as error:  # Without a voice the chat is still there.
        print(f"no voice yet: {error}", file=sys.stderr)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--build", type=Path, help="the folder of a web build, such as build/web")
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--home-network", action="store_true", help="let the devices of the home network in; without it only this computer")
    parser.add_argument("--proxy", metavar="ADDRESS", type=ipaddress.IPv4Address,
                        help="let in only the web server with this address, which passes the devices of the home network on")
    parser.add_argument("--no-code", action="store_true", help="let every device in that comes by way of --proxy, without a code: only where "
                        "that web server lets in nobody but the devices of the house")
    parser.add_argument("--agent-comes", action="store_true", help="somebody sees to it that an agent comes when a player speaks, so the player is told that")
    parser.add_argument("--reports", action="store_true", help="take bug reports from the game and replay them; needs a private --home apart from --build")
    parser.add_argument("--base", default="HEAD", help="the commit that the build was made of; the checkout begins there")
    parser.add_argument("--home", type=Path, default=home_folder(), help="where the checkout, the token and the changes are")
    parser.add_argument("--pxl", default=os.environ.get("PXL") or shutil.which("pxl") or "pxl")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"), help="for the tests before a pull request")
    parser.add_argument("--linux-build", type=Path, help="the folder of a Linux build of the same commit, such as build/linux: with it a room of its "
                        "own has a game without a window")
    parser.add_argument("--games", type=int, help="how many games without a window run at the same time; as many as fit unless told otherwise")
    options = parser.parse_args()
    if options.no_code and not options.proxy:
        parser.error("--no-code needs --proxy: a workshop that is open to a network by itself keeps its code")
    private_paths.takes_reports = options.reports
    try:
        separate(options.home, options.build)
        private(options.home / "port")
    except OSError as error:
        parser.error(str(error))
    if options.build and not (options.build / "index.html").is_file():
        parser.error(f"there is no index.html in {options.build}; run scripts/build_game.sh web")
    if options.linux_build and not (options.linux_build / unseen.PROGRAM).is_file():
        parser.error(f"there is no {unseen.PROGRAM} in {options.linux_build}; run scripts/build_game.sh linux")
    if options.reports and not shutil.which("git"):
        parser.error("Git is required to start the workshop. Install Git and make sure git is on PATH.")
    if not shutil.which(options.pxl):
        parser.error("Pixelsrc 0.14.1 (pxl) is not there; tools/live/README.md says where it is from")
    room = make_room(options.home, base=options.base, pxl=shutil.which(options.pxl), voice=load_part(HERE / "voice.py"), godot=options.godot)
    room.wishes.agent_comes = options.agent_comes
    if room.voice:
        threading.Thread(target=warm, args=(room.voice,), daemon=True).start()
    threading.Thread(target=room.warm, daemon=True).start()
    try:
        server = make_server(room, options.build, options.port, "0.0.0.0" if options.home_network or options.proxy else "127.0.0.1",
                             proxy=options.proxy and str(options.proxy), no_code=options.no_code, linux_build=options.linux_build, places=options.games)
    except OSError as error:
        parser.error(f"port {options.port} cannot be used ({error.strerror}); is another workshop running?")
    if options.reports:
        reports.prepare_soon(room.godot, room.home)
    print(f"The game:            http://127.0.0.1:{server.server_port}/")
    print(f"Code for a device:   {server.gate.code}")
    if options.no_code:
        print(f"Without a code:      whoever comes by way of {options.proxy}")
    print(f"Change files in:     {room.checkout.folder}")
    print(f"Agents come in by:   {HERE / 'nokomon-live'}", flush=True)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print()
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
