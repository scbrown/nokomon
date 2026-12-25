#!/usr/bin/env python3
"""The workshop: change the running game live.

Usage: tools/live/workshop.py --build FOLDER [--port 8765] [--home-network] [--base COMMIT]
                              [--home FOLDER] [--pxl PATH] [--godot PATH] [--linux-build FOLDER] [--games N]

Serves the web build in FOLDER with the link of tools/live/game/ added to its page, and talks
with every game that has the code. The build itself is not changed. Agents come in by
tools/live/nokomon-live. tools/live/README.md tells the rest.

Needs Python 3.12 or newer, git and Pixelsrc 0.14.1 (pxl), and no package.
"""
import argparse
import base64
from datetime import datetime, timezone
import hmac
import http.server
import importlib.util
import json
import os
from pathlib import Path
import secrets
import select
import shlex
import shutil
import socket
import socketserver
import sys
import tempfile
import threading
import time
from urllib.parse import unquote, urlsplit

sys.dont_write_bytecode = True  # keep the imports below from leaving a cache folder
sys.path.insert(0, str(Path(__file__).resolve().parent))
import commands  # noqa: E402
import drawing  # noqa: E402
import finding  # noqa: E402
import isolated  # noqa: E402
import keeping  # noqa: E402
import pixels  # noqa: E402
import resources  # noqa: E402
import sockets  # noqa: E402
import unseen  # noqa: E402
from checkout import GEN, Checkout, GitError  # noqa: E402

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
PORT = 8765
ANSWER_SECONDS = 10  # The game has five, counted from when it reads the message. A slow one reads it late.
CODE_SECONDS = 5.5  # So long an error may take to show that new code is bad.
WRONG_CODES, WRONG_SECONDS = 5, 60
MOST_PICTURES = 6  # in one answer
# What the properties of a creature are called that show it.
ART_PROPERTIES = {"battle_texture", "battle_idle", "battle_poses", "battle_motion", "face"}


class Refusal(Exception):
    """Why something is not done, for whoever asked."""


REFUSALS = (Refusal, GitError, drawing.DrawError, resources.ValueRefused, commands.Misunderstood, OSError)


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
    if data is None:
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
        self.is_open, self.patience = True, ANSWER_SECONDS
        self._asked, self._last = {}, 0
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
        return {"game": self.number, **{key: self.hello.get(key) for key in ("commit", "size", "touch")}}


class Room:
    """One player or household: the games, the checkout with its changes, and the talk."""

    as_message = staticmethod(as_message)

    def __init__(self, home, checkout, base, drawer, voice=None, godot=None, open_pull_request=keeping.open_pull_request,
                 run_tests=keeping.run_tests):
        self.home, self.checkout, self.base, self.drawer = Path(home), checkout, base, drawer
        self.voice, self.godot = voice, godot
        self.open_pull_request, self.run_tests = open_pull_request, run_tests
        self.games, self.spoke_last, self._joined = {}, None, 0
        self.said, self.last_words, self.trouble = [], "", []
        self.went = None  # The last `go`: a game without a window that begins again goes back there.
        self.talk = threading.Condition()
        self.work = threading.RLock()  # One change at a time.
        self.keeping = None
        # Rooms beside this one: they have one folder for `keep`, which one at a time can use.
        self.house, self.keep_home, self.one_keep = None, self.home, threading.Lock()
        self._list = self.home / "changes.json"
        self.changes = json.loads(self._list.read_text()) if self._list.exists() else []

    # --- The games ---

    def join(self, game, hello):
        # Whoever joins between two changes gets both, and one that joins during a change waits for it.
        with self.work:
            self._joined += 1
            game.number, game.hello = self._joined, hello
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
        messages = [as_message(path, self._bytes(path)) for path in paths]
        return messages + [{"do": "set", "path": f"res://{file}", "property": name, "value": value}
                           for (file, name), value in values.items()]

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
            result.append({"game": game.number, "took": len(messages) - len(refused)} | ({"refused": refused} if refused else {}))
        return result or "no game is connected; it gets the change when it connects"

    def _game(self, told):
        if "game" in told:
            if told["game"] not in self.games:
                raise Refusal(f"there is no game {told['game']}")
            return self.games[told["game"]]
        if self.spoke_last in self.games:
            return self.games[self.spoke_last]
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
        if "id" in message:
            game.take_answer(message)
        elif "trouble" in message:
            self.trouble = [*self.trouble, {"game": game.number, "at": time.time(), **message["trouble"]}][-20:]
        elif isinstance(message.get("said"), dict):
            # The picture and the state stand beside what was said.
            threading.Thread(target=self._heard, args=(game, message | message["said"]), daemon=True).start()

    def _heard(self, game, said):
        words = str(said.get("words") or "").strip()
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
        self.spoke_last, self.last_words = game.number, words
        if words.startswith("/"):
            words_back, is_news = self._from_chat(words[1:])
            game.ask({"do": "say", "words": words_back, "ogg": ""})
            if not is_news:
                return
        with self.talk:
            self.said.append({"game": game.number, "words": words, "state": said.get("state") or {},
                              "png": said.get("png") or ""})
            self.talk.notify_all()

    def _from_chat(self, line):
        """What the player reads, and whether the agent hears of it: which version was taken it wants to know."""
        try:
            name, *words = shlex.split(line) or [""]
            if name in commands.COMMANDS and commands.COMMANDS[name].only_agents:
                raise Refusal(f"/{name} is for agents")
            return (self.house or self).do(name, commands.parse(name, words)).short, name == "bring"
        except (*REFUSALS, ValueError) as error:
            return str(error), False

    # --- The commands ---

    def do(self, name, told, is_there=lambda: True):
        """Run one command. `told` has been checked. `is_there` says whether somebody still waits."""
        if name == "listen":
            return self.listen(told, is_there)
        answer = getattr(self, f"do_{name}")(told)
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
        found = finding.find(self.checkout.folder, drawing.read_sources(self.checkout.folder), told["words"])
        return Answer("\n".join(f"{one['file']}:{one['line']} {one['name']}" for one in found[:5]) or "nothing found", found=found)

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
            begun = time.monotonic()
            if Path(told["file"]).name == "VISION.md":
                raise Refusal("VISION.md is never changed here")
            drawing.refuse_hand_drawn([Path(told["file"]).name])
            file = self.checkout.find(told["file"], drawing.ART, ".pxl")
            dirty = self.checkout.dirty()
            present, before = self._sources_before(dirty)
            name = file.removeprefix(drawing.ART + "/")
            # Of all that lies changed in the folder only this file, so that the commit is whole.
            now = drawing.Sources(before.texts | {name: present.texts[name]}, present.config)
            if present.texts[name] != before.texts.get(name):
                self.drawer.check(before, now, name)
            plan = drawing.Plan(before, now)
            others = [path for path in dirty if path.endswith(".pxl") and path != file]
            more = {"changed_but_not_drawn": others} if others else {}
            if not plan.changed and not plan.images:
                raise Refusal(f"{file} draws the same as before. Change it in {self.checkout.folder} first"
                              + (f"; {', '.join(others)} is changed, too" if others else ""))
            made = self.drawer.draw(self.checkout.folder, plan)
            old = {path: self.checkout.text_at("HEAD", path) for path in made}
            new = {path: data for path, data in made.items() if data != old[path]}
            if not new:
                raise Refusal(f"{file} is changed, but nothing that the game shows comes out different. It is no change yet")
            self.checkout.write(new)
            commit = self.checkout.commit([file, *(["pxl.toml"] if "pxl.toml" in dirty else []), *new], f"art: change {Path(file).stem}")
            pictures = [path for path in new if path.endswith(".png")]
            change = self._add("draw", file, commit, f"`{file}`: {self._count(pictures)}", shows=sorted(new))
            drawn = time.monotonic() - begun
            shown = self._show(self.games.values(), [as_message(path, new[path]) for path in change["shows"]])
            return Answer(f"change {change['number']}: {change['about']}", [self._before_and_after(old, new)], change=change["number"],
                          file=file, drawn=sorted(pictures), also=sorted(set(new) - set(pictures)), shown=shown,
                          seconds={"drawn": round(drawn, 2), "shown": round(time.monotonic() - begun - drawn, 2)}, **more)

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
            if file in self.checkout.dirty():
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
            self.checkout.write({file: text.encode()})
            commit = self.checkout.commit([file], f"data: set {name} of {Path(file).stem}")
            message = {"do": "set", "path": f"res://{file}", "property": name, "value": value}
            games = list(self.games.values())
            answers = [game.ask(message) for game in games]
            if was is resources.NO_VALUE:
                was = next((answer["was"] for answer in answers if "was" in answer), None)
            words = f"`{file}`: `{name}` from {json.dumps(was, ensure_ascii=False)} to {json.dumps(value, ensure_ascii=False)}"
            change = self._add("set", file, commit, words, property=name, was=was, value=value)
            shown = [{"game": game.number, "ok": answer["ok"]} | ({} if answer["ok"] else {"why": answer.get("why", "")})
                     for game, answer in zip(games, answers)]
            return Answer(f"change {change['number']}: {name} was {json.dumps(was, ensure_ascii=False)} and is {json.dumps(value, ensure_ascii=False)}",
                          change=change["number"], file=file, property=name, was=was, now=value,
                          shown=shown or "no game is connected; it gets the change when it connects")

    def _take_file(self, told, folder, ending, kind):
        file = self.checkout.find(told["file"], folder, ending)
        if file not in self.checkout.dirty():
            raise Refusal(f"{file} is the same as before. Change it in {self.checkout.folder} first")
        return file, self._bytes(file), kind

    def _try_code(self, game, files):
        """Give scripts to a game. Says what is wrong with them, or None. The game goes back by itself if an error
        follows, and tells of it."""
        since = time.time()
        for file, data in files.items():
            self._asked(game, as_message(file, data))
        while time.time() - since < CODE_SECONDS:
            for trouble in self.trouble:
                if trouble["at"] >= since and trouble.get("back") and trouble.get("path", "").removeprefix("res://") in files:
                    return f"line {trouble.get('line')}: {trouble.get('text')}"
            time.sleep(0.1)
        return None

    def do_code(self, told):
        with self.work:
            file, data, kind = self._take_file(told, "src", ".gd", "code")
            game = self._game(told)
            if why := self._try_code(game, {file: data}):
                raise Refusal(f"{why} Your {file} is still in the checkout and is no change yet")
            commit = self.checkout.commit([file], f"code: change {Path(file).stem}")
            change = self._add(kind, file, commit, f"`{file}`", shows=[file])
            others = [other for other in self.games.values() if other is not game]
            return Answer(f"change {change['number']}: {file}", change=change["number"], file=file,
                          shown=[{"game": game.number, "took": 1}, *(self._show(others, [as_message(file, data)]) if others else [])])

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

    def do_compare(self, told):
        game, change = self._game(told), self._change(told.get("change"))
        if change["kind"] == "set":
            sides = [[{"do": "set", "path": f"res://{change['file']}", "property": change["property"], "value": change[side]}]
                     for side in ("was", "value")]
        else:
            sides = [[as_message(path, self.checkout.text_at(commit, path)) for path in change["shows"]]
                     for commit in (f"{change['commit']}^", change["commit"])]
        both = [{"before": before, "after": after} for before, after in zip(*sides) if before and after]
        self._asked(game, {"do": "compare", "changes": both})
        return Answer(f"the player compares change {change['number']}", game=game.number, change=change["number"])

    def _add(self, kind, file, commit, about, shows=(), **more):
        number = 1 + max((change["number"] for change in self.changes), default=0)
        # The words that led to it stay here, and are in no commit.
        self.changes.append({"number": number, "kind": kind, "file": file, "commit": commit, "about": about, "state": "open",
                             "shows": list(shows), "words": self.last_words, "at": datetime.now(timezone.utc).isoformat(timespec="seconds"), **more})
        self._write_list()
        return self.changes[-1]

    def _write_list(self):
        new = self._list.with_suffix(".new")
        with os.fdopen(os.open(new, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w") as file:
            json.dump(self.changes, file, indent=1, ensure_ascii=False)
        new.replace(self._list)

    def _open(self):
        return [change for change in self.changes if change["state"] == "open"]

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
        unsaved = sorted(set(files) & set(self.checkout.dirty()))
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
        return [as_message(path, now) for path, (_, now) in both.items() if not path.startswith("art/")]

    def do_undo(self, told):
        with self.work:
            change = self._change(told.get("change"))
            if change["state"] == "kept":
                raise Refusal(f"change {change['number']} is kept, in {change.get('kept_in')}")
            both = self._back(change)
            shown = self._show(self.games.values(), self._after_undo(change, both))
            picture = self._before_and_after({path: pair[0] for path, pair in both.items()}, {path: pair[1] for path, pair in both.items()})
            return Answer(f"change {change['number']} is undone: {change['about']}", [picture], undone=self._line(change), shown=shown,
                          open_changes=[self._line(one) for one in self._open()])

    def do_changes(self, _told):
        lines = [{key: change[key] for key in ("number", "state", "about", "at", "kept_in") if key in change} for change in self.changes]
        return Answer("\n".join(f"{one['number']} ({one['state']}): {one['about']}" for one in lines) or "nothing is changed",
                      changes=lines, **({"keep": self.keeping} if self.keeping else {}))

    def do_drop(self, _told):
        with self.work:
            gone, seen = self._open(), {}
            messages = []
            for change in reversed(gone):
                both = self._back(change)
                messages += [message for message in self._after_undo(change, both) if message]
            for message in messages:  # Of each thing only what it is in the end.
                seen[message["path"], message.get("property")] = message
            shown = self._show(self.games.values(), list(seen.values()))
            return Answer(f"{len(gone)} taken back" if gone else "there is no open change",
                          dropped=[self._line(change) for change in gone], shown=shown)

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
                messages = [as_message(path, self._bytes(path)) for path in dict.fromkeys(path for change in changes for path in change["shows"])]
                messages += [{"do": "set", "path": f"res://{change['file']}", "property": change["property"], "value": change["value"]}
                             for change in changes if change["kind"] == "set"]
                scripts = {path: self._bytes(path) for path in touched if path.endswith(".gd")}
                if scripts and (why := self._try_code(self._game({}), scripts)):
                    raise Refusal(f"the game does not take the code of {name}: {why} So nothing is brought.")
            except BaseException:
                self._as_it_was(start, touched)
                raise
            for change in changes:
                self._add(**change)
            shown = self._show(self.games.values(), messages)
            numbers = [change["number"] for change in self.changes[-len(changes):]]
            picture = self._before_and_after(touched, {path: self._bytes(path) for path in touched})
            lines = [self._line(change) for change in self.changes[-len(changes):]]
            back = "/undo takes it back." if len(lines) == 1 else f"It is {len(lines)} changes, and /undo takes back the last."
            return Answer(f"The version of {name} is here now. {back}", [picture], brought=fits, changes=numbers, lines=lines, shown=shown)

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
                "origin": change.get("origin", change["commit"]), "brought_from": name, **more}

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
        scripts = [as_message(path, data) for path, data in touched.items() if path.endswith(".gd") and data is not None]
        if scripts and self.games:
            self._show(self.games.values(), scripts)

    # --- Keep ---

    def do_keep(self, told):
        with self.work:
            if self.keeping and self.keeping["state"] == "at work":
                raise Refusal("an earlier keep is still at work; changes tells how far it is")
            wanted = [self._change(number) for number in told.get("changes", [])] or self._open()
            if not wanted:
                raise Refusal("there is no open change")
            for change in wanted:
                if change["state"] != "open":
                    raise Refusal(f"change {change['number']} is kept already")
            wanted.sort(key=lambda change: change["number"])
            self.keeping = report = {"state": "at work", "step": "collect the changes", "changes": [change["number"] for change in wanted]}
        done = threading.Event()

        def work():
            try:
                with self.one_keep:
                    self._keep(wanted, told.get("title"), report)
            except Exception as error:  # It is told by `changes`, whatever it was.
                report.update(state="failed", why=str(error)[-1500:] or type(error).__name__)
            done.set()

        threading.Thread(target=work, daemon=True).start()
        done.wait(told.get("wait", 45))
        short = {"at work": f"at work: {report['step']}. changes tells how it went", "failed": f"not kept: {report.get('why')}"}
        return Answer(short.get(report["state"], f"kept: {report.get('pull_request')}"), keep=dict(report))

    def _keep(self, wanted, title, report):
        main = self.base
        if "origin" in self.checkout.git("remote").split():
            self.checkout.git("fetch", "--quiet", "origin", "main")
            main = self.checkout.git("rev-parse", "FETCH_HEAD")
        stems = list(dict.fromkeys(Path(change["file"]).stem.removesuffix("_poses") for change in wanted))
        branch = f"live-{'-'.join(stems[:3])}-{datetime.now(timezone.utc):%Y%m%d-%H%M%S}".replace("_", "-")
        # A folder of its own that stays, so that the engine imports only what is new.
        copy = Checkout.beside(self.checkout, self.keep_home / "keep", branch, main)
        copy.git("checkout", "--quiet", "--force", "-B", branch, main)
        copy.git("clean", "--quiet", "-fd")
        first = drawing.read_sources(copy.folder)
        for change in wanted:
            files = self._with_change(copy, change)
            if files:
                copy.write(files)
                message = self.checkout.git("log", "-1", "--format=%s", change["commit"])
                copy.commit(list(files), message, hooks=True)
        report["step"] = "make the generated files anew"
        now = drawing.read_sources(copy.folder)
        plan = drawing.Plan(first, now)
        # With the scripts of the main line: no change of the workshop can touch these.
        made = drawing.Drawer(self.drawer.pxl, copy.folder / "scripts").draw(copy.folder, plan)
        copy.write({path: data for path, data in made.items() if data != copy.text_at("HEAD", path)})
        if (copy.folder / "scripts/build_book.py").is_file():
            drawing.run([sys.executable, "scripts/build_book.py"], copy.folder, self.drawer.pxl)
        if copy.dirty():
            copy.commit(copy.dirty(), "chore: make the generated files anew", hooks=True)
        paths = [path for path in copy.git("diff", "--name-only", "--no-renames", "-z", main, "HEAD").split("\0") if path]
        if not paths:
            raise Refusal("the main line has all of this already")
        report["step"] = "run the nearest tests"
        tests = self.run_tests(copy.folder, paths, self.godot)
        report["tests"] = {name: result for name, result, _ in tests}
        failed = [f"{name}:\n{said}" for name, result, said in tests if result == "failed"]
        if failed:
            raise Refusal("the tests say no, so there is no pull request.\n" + "\n".join(failed))
        report["step"] = "open the pull request"
        pictures = []
        for path in paths:
            if path.startswith(GEN) and path.endswith(".png") and (data := copy.text_at("HEAD", path)):
                width, height = pixels.size_of(data)
                pictures.append((path, copy.text_at(main, path) is not None, width * max(1, min(256 // width, 256 // height))))
        body = keeping.body_of(wanted, pictures[:30], tests, copy.repository(), main, copy.head)
        kind = "feat(art)" if wanted[0]["kind"] == "draw" else "feat"
        address = self.open_pull_request(copy, branch, title or f"{kind}: change {', '.join(stems)} while playing".replace("_", " "), body)
        for change in wanted:
            change.update(state="kept", kept_in=address)
        with self.work:
            self._write_list()
        report.update(state="done", step="", pull_request=address, branch=branch, commit=copy.head)

    # --- Talk ---

    def listen(self, told, is_there=lambda: True):
        end = time.monotonic() + min(told.get("wait", 45), 3600)
        with self.talk:
            while not self.said:
                left = end - time.monotonic()
                if left <= 0 or not is_there():
                    return Answer("nobody has said anything", said=None, next="call listen again")
                self.talk.wait(min(left, 0.25))
            if not is_there():
                return Answer("", said=None)
            said = self.said.pop(0)
        answer = Answer(said["words"], [base64.b64decode(said["png"])], said=said["words"], game=said["game"], state=said["state"],
                        open_changes=[self._line(change) for change in self._open()])
        answer.give_back = lambda: self._say_again(said)
        return answer

    def _say_again(self, said):
        with self.talk:
            self.said.insert(0, said)
            self.talk.notify_all()

    def do_say(self, told):
        sound = b""
        if self.voice and hasattr(self.voice, "mouth"):
            try:
                sound = self.voice.mouth(told["words"]) or b""
            except Exception as error:  # Without a voice the words still stand in the chat.
                print(f"the mouth failed: {type(error).__name__}", file=sys.stderr)
        game = self._game(told)
        self._asked(game, {"do": "say", "words": told["words"], "ogg": base64.b64encode(sound).decode()})
        return Answer("said", game=game.number, with_voice=bool(sound))


class Gate:
    """Lets a game in by its code. Guessing is slow for everybody together."""

    def __init__(self, code):
        self.code, self.wrong = code, []
        self._lock = threading.Lock()

    def why_not(self, code):
        with self._lock:
            now = time.monotonic()
            self.wrong = [at for at in self.wrong if now - at < WRONG_SECONDS]
            if len(self.wrong) >= WRONG_CODES:
                return "too many wrong codes; wait a minute"
            if hmac.compare_digest(str(code).encode(), self.code.encode()):
                return None
            self.wrong.append(now)
            return "wrong code"


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True

    def __init__(self, address, room, gate, token, build, link=HERE / "game", linux_build=None, places=None):
        self.room, self.gate, self.token = room, gate, token
        self.build = Path(build).resolve() if build else None
        self.link = load_part(Path(link) / "add_to_build.py")
        self.added = {}  # what the page of a game gets besides the build: name -> bytes
        self.rooms = None
        super().__init__(address, Handler)
        self.rooms = room.house = isolated.Rooms(room, room_beside, Answer, Refusal, linux_build, self.link, places)
        self.rooms.is_at(self.server_port)

    def door_of(self, token):
        """What a token opens: the room of the player and all others, one of the others, or None."""
        if hmac.compare_digest(token.encode(), self.token.encode()):
            return self.rooms
        return self.rooms.door_of(token)

    def server_close(self):
        super().server_close()
        if self.rooms:
            self.rooms.end()

    def handle_error(self, request, client_address):
        if not isinstance(sys.exception(), (ConnectionError, TimeoutError)):
            super().handle_error(request, client_address)

    def page(self):
        """The page of the build with the link added. The build itself is not changed."""
        html = (self.build / "index.html").read_text(encoding="utf-8")
        if not self.link:
            raise Refusal("tools/live/game/add_to_build.py is not there, so the game cannot be linked")
        # With the code of the checkout, so that a page that is loaded again begins with the open changes.
        checkout = self.room.checkout
        with tempfile.TemporaryDirectory(prefix="nokomon-live-") as folder:
            checkout.copy_of(["src", "project.godot"], folder)  # without what somebody is just writing
            self.added = self.link.files(project=Path(folder), commit=checkout.git("rev-parse", "--short=8", self.room.base))
        return self.link.page(html, list(self.added), prefix="/live/")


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

    def _send(self, body, kind="application/json", status=200, keep=False):
        self.send_response(status)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "max-age=600" if keep else "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        path = unquote(urlsplit(self.path).path).lstrip("/")
        if self.headers.get("Upgrade", "").lower() == "websocket":
            self._game()
        elif path in ("", "index.html"):
            self._page()
        elif path.startswith("live/"):
            added = self.server.added.get(path.removeprefix("live/"))
            self._send(added, "application/octet-stream") if added is not None else self.send_error(404)
        else:
            file = (self.server.build / path).resolve() if self.server.build else None
            if not file or not file.is_relative_to(self.server.build) or not file.is_file():
                self.send_error(404)
                return
            self._send(file.read_bytes(), "application/wasm" if file.suffix == ".wasm" else self.guess_type(file.name))

    def _page(self):
        if not self.server.build:
            self._send(b"The workshop is at work, but it was given no web build.", "text/plain", 404)
            return
        try:
            self._send(self.server.page().encode(), "text/html; charset=utf-8")
        except (Refusal, ValueError) as error:
            self._send(str(error).encode(), "text/plain; charset=utf-8", 500)

    # --- Games ---

    def _game(self):
        origin, key = self.headers.get("Origin"), self.headers.get("Sec-WebSocket-Key")
        # Another page in the same browser must not reach the workshop. A game that is no page sends no origin.
        if not key or origin and urlsplit(origin).netloc != self.headers.get("Host"):
            self.send_error(403)
            return
        self.send_response(101)
        self.send_header("Upgrade", "websocket")
        self.send_header("Connection", "Upgrade")
        self.send_header("Sec-WebSocket-Accept", sockets.answer_to(key))
        self.end_headers()
        self.close_connection = True
        line = sockets.Socket(self.connection, self.rfile)
        self.connection.settimeout(10)
        game, room = Game(line), self.server.room
        try:
            hello = json.loads(line.receive() or "{}").get("hello")
            if not isinstance(hello, dict):
                line.close(4000, "say hello first")
                return
            code = hello.pop("code", "")
            if beside := self.server.rooms.room_of_game(code):
                room, game.patience = beside, unseen.PATIENCE
            elif why := self.server.gate.why_not(code):
                line.close(4001, why)
                return
            # A silent line is asked every 20 seconds; whoever does not answer is gone.
            self.connection.settimeout(60)
            threading.Thread(target=self._keep_awake, args=(game,), daemon=True).start()
            threading.Thread(target=room.join, args=(game, hello), daemon=True).start()
            while (text := line.receive()) is not None:
                message = json.loads(text)
                if isinstance(message, dict):
                    room.hear(game, message)
        except (ConnectionError, TimeoutError, OSError):
            pass
        except ValueError:
            line.close(1007, "this is no JSON")
        finally:
            room.leave(game)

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
        name = urlsplit(self.path).path.removeprefix("/agent/")
        size = int(self.headers.get("Content-Length") or 0)
        given = self.headers.get("Authorization", "").removeprefix("Bearer ")
        door = None if self.headers.get("Origin") else self.server.door_of(given)
        if not door:
            self.close_connection = True
            self._send(b'{"ok": false, "why": "this needs the token of the workshop"}', status=403)
            return
        if size > 1 << 20:
            self.close_connection = True
            self._send(b'{"ok": false, "why": "too large"}', status=413)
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


def make_room(home, project=PROJECT, base="HEAD", pxl="pxl", **more):
    home = Path(home)
    home.mkdir(parents=True, exist_ok=True, mode=0o700)
    project = Checkout(project)
    base = project.git("rev-parse", "--verify", f"{base}^{{commit}}")
    checkout = Checkout.beside(project, home / "checkout", f"live/{datetime.now():%Y%m%d-%H%M%S}-{secrets.token_hex(2)}", base)
    shutil.rmtree(home / "build_scripts", ignore_errors=True)
    (home / "build_scripts").mkdir()
    project.copy_of(["scripts"], home / "build_scripts", base)
    return Room(home, checkout, base, drawing.Drawer(pxl, home / "build_scripts/scripts"), **more)


def room_beside(folder, checkout, base, first):
    """Another room: it draws and keeps as the first one does, and shares nothing else with it."""
    room = Room(folder, checkout, base, first.drawer, None, first.godot, first.open_pull_request, first.run_tests)
    room.token = private_text(folder / "token", lambda: secrets.token_urlsafe(32))
    room.keep_home, room.one_keep = first.keep_home, first.one_keep
    return room


def make_server(room, build=None, port=PORT, address="127.0.0.1", link=HERE / "game", **more):
    token = private_text(room.home / "token", lambda: secrets.token_urlsafe(32))
    code = private_text(room.home / "code", lambda: f"{secrets.randbelow(10000):04}")
    server = Server((address, port), room, Gate(code), token, build, link, **more)
    (room.home / "port").write_text(f"{server.server_port}\n")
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
    parser.add_argument("--base", default="HEAD", help="the commit that the build was made of; the checkout begins there")
    parser.add_argument("--home", type=Path, default=home_folder(), help="where the checkout, the token and the changes are")
    parser.add_argument("--pxl", default=os.environ.get("PXL") or shutil.which("pxl") or "pxl")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"), help="for the tests before a pull request")
    parser.add_argument("--linux-build", type=Path, help="the folder of a Linux build of the same commit, such as build/linux: with it a room of its "
                        "own has a game without a window")
    parser.add_argument("--games", type=int, help="how many games without a window run at the same time; as many as fit unless told otherwise")
    options = parser.parse_args()
    if options.build and not (options.build / "index.html").is_file():
        parser.error(f"there is no index.html in {options.build}; run scripts/build_game.sh web")
    if options.linux_build and not (options.linux_build / unseen.PROGRAM).is_file():
        parser.error(f"there is no {unseen.PROGRAM} in {options.linux_build}; run scripts/build_game.sh linux")
    if not shutil.which(options.pxl):
        parser.error("Pixelsrc 0.14.1 (pxl) is not there; tools/live/README.md says where it is from")
    room = make_room(options.home, base=options.base, pxl=shutil.which(options.pxl), voice=load_part(HERE / "voice.py"), godot=options.godot)
    if room.voice:
        threading.Thread(target=warm, args=(room.voice,), daemon=True).start()
    try:
        server = make_server(room, options.build, options.port, "0.0.0.0" if options.home_network else "127.0.0.1",
                             linux_build=options.linux_build, places=options.games)
    except OSError as error:
        parser.error(f"port {options.port} cannot be used ({error.strerror}); is another workshop running?")
    print(f"The game:            http://127.0.0.1:{server.server_port}/")
    print(f"Code for a device:   {server.gate.code}")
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
