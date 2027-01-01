"""Several players: each has a code and a save, and a room, which they share or have for themselves.

A room is a checkout with its changes, its games and its talk. All players begin in the room "home", so that
everybody sees what one of them asks for. Whoever wants to try things out alone gets a room of their own.
Every player has the same rights in the room where they are.

A workshop that asks for no code tells its players apart by their devices: each has a name that nobody sees, 32
random letters, and whoever comes with a new one is a new player.
"""
from dataclasses import dataclass
import json
import re
import secrets
import sys
import threading
import time

from wishes import DONE, OPEN, write_private

HOME = "home"
ANOTHER_PAGE = 4002  # closes a connection: the game has to begin anew, as the player that the reason names
COMING = "Someone is coming. I keep what you say until then, with the picture."
DEVICE = re.compile(r"[0-9a-f]{32}")  # the name of a device; the number of a player is shorter
NEW_PLAYERS, NEW_SECONDS = 20, 3600  # So many come in without a code in that time. Whoever is one too many is a guest of player 1.
NOBODY = "Nobody is here to change the game right now. I have written it down as wish {}, with the picture. You will hear what became of it."


PRIVATE_SECONDS = 120


@dataclass
class Entry:
    device: str
    ticket: str
    expires: float
    player: int
    name: str
    gateway: bool
    generation: int
    room: object = None
    files: dict | None = None

    @property
    def page(self):
        return f"{self.player}.{self.name}"

    @property
    def prefix(self):
        return f"/private/{self.generation}/"


class House:
    """All rooms and players of one workshop."""

    def __init__(self, home, code, answer, refusal, is_new=False):
        # `home` is the first room; `answer` and `refusal` are the classes with which a room speaks. In a new house
        # nobody is player 1 yet.
        self.home, self.rooms, self.wishes = home, {home.name: home}, home.wishes
        self.answer, self.refusal = answer, refusal
        self.closed = None  # the rooms of isolated.py, in which nobody plays
        self.no_code = False
        self._came = []  # when the last new players came without a code
        self.lock = threading.RLock()
        self._connections = set()  # From upgrade through leave, including the wait for hello.
        self._entry = None
        self._expiry = None
        self._building = False
        self._list = home.home / "players.json"
        self.players = json.loads(self._list.read_text(encoding="utf-8")) if self._list.exists() else [self._new(1, code, HOME, asked=True)]
        self.players[0]["code"] = code
        if is_new and not self._list.exists():
            self.players[0]["free"] = True
            self._write()
        home.house = self
        folder = home.home / "rooms"
        for name in sorted(path.name for path in folder.iterdir()) if folder.is_dir() else ():
            # One unclaimed checkout can be waiting for a first hello across restarts.
            if name.startswith("private-") and not any(p["room"] == name for p in self.players):
                continue
            try:
                self._open(name)
            except Exception as error:  # The others can be used all the same.
                print(f"the room {name} cannot be opened: {error}", file=sys.stderr)
        for player in self.players:
            if player["room"] not in self.rooms:
                player["room"] = HOME

    # --- Players and their rooms ---

    @staticmethod
    def _new(number, code, room, asked):
        # `news` is what the player shall hear as soon as their game is there.
        return {"player": number, "code": code, "room": room, "asked": asked, "news": []}

    def _write(self):
        write_private(self._list, json.dumps(self.players, indent=1, ensure_ascii=False).encode())

    def codes(self):
        """Without those who came in without one."""
        return {player["player"]: player["code"] for player in self.players if player["code"]}

    # --- Without a code ---

    def player_of(self, known):
        """The number of the player whom a device means by its name or by a number, or None."""
        return next((player["player"] for player in self.players if not player.get("private") and known
                     and (known == str(player["player"]) or known in player.get("devices", ()))), None)

    def next_number(self):
        """Who the next new device will be."""
        return 1 if self.players[0].get("free") else 1 + max(player["player"] for player in self.players)

    def is_full(self):
        with self.lock:
            self._came = [at for at in self._came if time.monotonic() - at < NEW_SECONDS]
            return len(self._came) >= NEW_PLAYERS

    def come(self, device, page):
        """The number of the player who comes without a code. `page` is what the page was made for."""
        with self.lock:
            known, shown = self.player_of(device), self.player_of(str(page).partition(".")[0])
            # The page of a device that is new was made before its player was there, so somebody else may have that number now.
            if (known or not DEVICE.fullmatch(device)) and (shown or known):
                return shown or known
            if self.is_full():
                return 1
            number = self.next_number()
            self._came.append(time.monotonic())
            if number == 1:
                del self.players[0]["free"]
            else:
                self.players.append(self._new(number, None, HOME, asked=True))
            self._write()
            self.remember(number, device)
            return number

    def remember(self, number, device):
        """This device is that player from now on, unless it is somebody already."""
        with self.lock:
            if DEVICE.fullmatch(device) and not self.player_of(device):
                self.player(number).setdefault("devices", []).append(device)
                self._write()

    def _open(self, name):
        with self.lock:
            if name not in self.rooms:
                room = self.home.another(name)
                room.house = self
                self.rooms[name] = room
            return self.rooms[name]

    def player(self, number):
        for player in self.players:
            if player["player"] == number:
                return player
        raise self.refusal(f"there is no player {number}. There are: {', '.join(str(one['player']) for one in self.players)}")

    def _room_name(self, number):
        """That of a new player is known before they are there."""
        return next((player["room"] for player in self.players if player["player"] == number), HOME)

    def room_of(self, number):
        return self.rooms[self._room_name(number)]

    def page_of(self, number):
        """What a page is made for. A game from another one has other changes in it and has to begin anew."""
        return f"{number}.{self._room_name(number)}"

    def games_of(self, number):
        return [game for room in list(self.rooms.values()) for game in list(room.games.values()) if game.player == number]

    # --- Private first entry ---

    def _quiet(self):
        return (self.rooms.get(HOME) is self.home and not self._connections
                and all(getattr(room, "games", None) == {} for room in self.rooms.values()))

    def idle(self):
        """Local observation only. An expired entry never counts, even before the next request."""
        with self.lock:
            return (not self._building and self._quiet()
                    and (self._entry is None or time.monotonic() >= self._entry.expires))

    def arriving(self, game):
        with self.lock:
            self._connections.add(game)

    def ordinary_joined(self):
        with self.lock:
            self.cancel(self._entry)

    def departed(self, game):
        with self.lock:
            self._connections.discard(game)

    def reserve(self, device, gateway):
        with self.lock:
            if not DEVICE.fullmatch(device) or not self.idle() or self.is_full():
                return None
            number = 1 + max(p["player"] for p in self.players)
            # Reuse only the unclaimed checkout. It is never exposed to commands until hello.
            name = f"private-{1 + sum(bool(p.get('private')) for p in self.players)}"
            if name in self.rooms:
                return None
            entry = Entry(device, secrets.token_hex(32), time.monotonic() + PRIVATE_SECONDS,
                          number, name, gateway, time.time_ns())
            self.cancel(self._entry)
            self._entry = entry
            self._expiry = threading.Timer(PRIVATE_SECONDS, self.cancel, (entry,))
            self._expiry.daemon = True
            self._expiry.start()
            self._building = True
        try:
            room = self.home.another(name)
            if room is self.home or room.name != name or room.games != {}:
                raise self.refusal("private room unavailable")
            # A restart can leave the previous build's worktree at the same path.
            if room.checkout.head != room.base or room.checkout.dirty():
                raise self.refusal("private checkout unavailable")
            room.house = self
            entry.room = room
        finally:
            with self.lock:
                self._building = False
                if entry.room is None:
                    self.cancel(entry)
        with self.lock:
            return entry if self._valid(entry) else None

    def _valid(self, entry):
        if entry is None or entry is not self._entry:
            return False
        if (time.monotonic() >= entry.expires or self.is_full()
                or entry.player != 1 + max(p["player"] for p in self.players)):
            self.cancel(entry)
            return False
        return entry.room is not None and entry.room.name == entry.name

    def _owned_entry(self, device, ticket, gateway):
        entry = self._entry
        if entry and device == entry.device and ticket == entry.ticket and gateway == entry.gateway:
            return entry
        return None

    def bound(self, device, ticket, gateway):
        with self.lock:
            entry = self._owned_entry(device, ticket, gateway)
            return entry if self._quiet() and self._valid(entry) else None

    def cancel_owned(self, device, ticket, gateway):
        # Pending upgrades block access, but the owner can still revoke the ticket.
        with self.lock:
            self.cancel(self._owned_entry(device, ticket, gateway))

    def cancel(self, entry):
        with self.lock:
            if entry is not None and self._entry is entry:
                self._expiry.cancel()
                self._expiry = None
                self._entry = None

    def admit(self, entry, game, page):
        with self.lock:
            if not self._quiet() or not self._valid(entry) or page != entry.page or not entry.files:
                return False
            self.cancel(entry)
            player = self._new(entry.player, None, entry.name, asked=True)
            player["private"] = True
            self.players.append(player)
            try:
                self._write()
            except Exception:
                self.players.pop()
                raise
            self._came.append(time.monotonic())
            self.rooms[entry.name] = entry.room
            self._connections.add(game)
            game.player = entry.player
            return True

    # --- Games ---

    def join(self, game, hello):
        """Brings a game to where its room is, and tells what the player has missed."""
        page = self.page_of(game.player)
        if hello.pop("room", None) == "":
            game.ask({"do": "room", "room": page})  # A game that is no page learns here where it is.
        game.room.join(game, hello)
        if not game.is_open:
            return
        if self.page_of(game.player) != page:
            game.line.close(ANOTHER_PAGE, str(game.player))
            return
        self._tell_news(game.player)
        player = self.player(game.player)
        with self.lock:
            if player.pop("free", False):
                self._write()
        if not player["asked"] and not self.no_code:
            asked = game.ask({"do": "choose", "words": "Shall both games show what you change?",
                              "choices": [["TOGETHER", "/together"], ["ALONE", "/apart"]]})
            if not asked["ok"]:
                return
            with self.lock:
                player["asked"] = True
                self._write()

    def tell(self, number, words):
        """A player hears it now, or as soon as their game is there."""
        with self.lock:
            self.player(number)["news"].append(words)
            self._write()
        return self._tell_news(number)

    def _tell_news(self, number):
        with self.lock:
            player, games = self.player(number), self.games_of(number)
            while player["news"] and games:
                words = player["news"][0]
                if not any([game.room.speak(game, words)["ok"] for game in games]):
                    return False
                player["news"].pop(0)
                self._write()
            return not player["news"]

    # --- Commands ---

    def do(self, name, told, is_there=lambda: True, by=None):
        """`by` is the game whose player asks for it in the chat. Without one it is an agent."""
        if self.closed and self.closed.takes(name, told):
            return self.closed.do(name, told, is_there, by)
        if hasattr(self, f"do_{name}"):
            return getattr(self, f"do_{name}")(told, by)
        if name == "listen":
            return self._listen(told.get("room"), told, is_there)
        told = dict(told)
        given = told.pop("room", None)
        room = by.room if by else self._room(given, told.get("game"))
        return room.do(name, told, is_there, by)

    def _room(self, name, game=None):
        if name is not None:
            if name not in self.rooms:
                raise self.refusal(f"there is no room {name}. There are: {', '.join([*self.rooms, *(self.closed.rooms if self.closed else ())])}")
            return self.rooms[name]
        entry = self._entry
        if entry and time.monotonic() < entry.expires:
            # Whoever means the private room would change or keep what all others share.
            raise self.refusal(f"somebody is about to enter the private room {entry.name}, and it opens only when their game is there. "
                               f"Say which room is meant: --room {HOME} is the one that the others share. For {entry.name} wait until "
                               "`rooms` names it")
        if len(self.rooms) == 1:
            return self.home
        for room in self.rooms.values():
            if game in room.games:
                return room
        # A guess could change the game of somebody else.
        raise self.refusal(f"there are several rooms: {', '.join(self.rooms)}. Name the one from `listen` with room")

    def _listen(self, name, told, is_there):
        """An agent that names no room hears all of them."""
        only = name and self._room(name).name
        names = lambda: [only] if only else list(self.rooms)
        went_back = lambda: next((self.rooms[name] for name in names() if self.rooms[name].went_back), None)
        said = self.wishes.take(names, min(told.get("wait", 45), 3600), lambda: is_there() and not went_back())
        if said and said["room"] in self.rooms:
            return self.rooms[said["room"]].heard(said)
        return (went_back() or self.home).heard(said)

    def do_games(self, _told, _by):
        answers = {name: room.do_games({}) for name, room in self.rooms.items()}
        games = [game for answer in answers.values() for game in answer.data["games"]]
        rooms = [{"room": name, "checkout": answer.data["checkout"], "branch": answer.data["branch"],
                  "open_changes": len(self.rooms[name]._open()),
                  "players": [player["player"] for player in self.players if player["room"] == name]} for name, answer in answers.items()]
        waiting = len(self.wishes.waiting(list(self.rooms)))
        # With one room it is the only one; with several nobody shall take the wrong folder.
        alone = {key: rooms[0][key] for key in ("checkout", "branch")} if len(rooms) == 1 else {}
        return self.answer(f"{len(games)} connected", games=games, **alone, rooms=rooms, agent_away=self.wishes.agent_away(), **({"unheard": waiting} if waiting else {}))

    def do_invite(self, told, by):
        with self.lock:
            number = 1 + max(player["player"] for player in self.players)
            code = next(code for code in iter(lambda: f"{secrets.randbelow(10000):04}", None) if code not in self.codes().values())
            alone = told.get("apart", False)
            room = self._open(f"room-{number}").name if alone else HOME
            self.players.append(self._new(number, code, room, asked=alone))
            self._write()
        how = "tries things out alone" if alone else "shares the changes of the room home"
        way = (f"Open the same address on their device with #code={code} behind it. Without it their device is a new player as well."
               if self.no_code else "Open the same address on their device and type it there.")
        return self.answer(f"The code {code} lets player {number} in, who has a save of their own and {how}. {way}", player=number, code=code, room=room)

    def do_apart(self, told, by):
        number = self._who(told, by)
        return self._move(number, f"room-{number}", "You try things out alone now. Type /together to go back.")

    def do_together(self, told, by):
        return self._move(self._who(told, by), HOME, "You share your changes now. What you did alone is kept: type /apart to go back to it.")

    def _who(self, told, by):
        if "player" in told or by:
            return self.player(told.get("player", by and by.player))["player"]
        if len(self.players) > 1:
            raise self.refusal("say which player, with player")
        return 1

    def _move(self, number, name, words):
        with self.lock:
            player = self.player(number)
            if player.get("private"):
                raise self.refusal("a private session stays in its own room")
            player["asked"] = True
            if player["room"] == name:
                self._write()
                return self.answer("You share your changes already." if name == HOME else "You are alone already.", player=number, room=name)
            self._open(name)
            games = self.games_of(number)
            player["room"] = name
            player["news"].append(words)
            self._write()
        for game in games:
            # What it has of the old room goes only with a new beginning.
            game.line.close(ANOTHER_PAGE, str(number))
            game.room.leave(game)
        return self.answer("", player=number, room=name)

    # --- Wishes ---

    def do_coming(self, told, _by):
        if told["answer"] not in ("yes", "no"):
            raise self.refusal("say yes or no")
        self.wishes.agent_comes = told["answer"] == "yes"
        return self.answer(f"players read that {'someone is coming' if self.wishes.agent_comes else 'nobody is here'}")

    def do_wishes(self, told, by):
        if "wish" in told:
            said = self._wish(told["wish"], by)
            if not by and said["room"] in self.rooms:
                self.rooms[said["room"]].take_up(said)  # Whoever looks at one is about to do it.
            return self.answer(said["words"], [self.wishes.picture_of(said)], **self._shown(said), state=said["state"])
        wishes = [self._shown(said) for said in self.wishes.open() if not by or said["player"] == by.player]
        return self.answer("\n".join(f"{one['wish']}: {one['words']}" for one in wishes) or "no wish is open", wishes=wishes)

    @staticmethod
    def _shown(said):
        return {"wish": said["number"], **{key: said[key] for key in ("words", "status", "at", "player", "room", "why", "answer") if key in said}}

    def _wish(self, number, by=None):
        said = self.wishes.find(number)
        if not said or by and said["player"] != by.player:
            raise self.refusal(f"there is no wish {number}")
        return said

    def do_later(self, told, by):
        said = self._wish(told["wish"], by) if "wish" in told else self.wishes.last_heard()
        if not said:
            raise self.refusal("nobody has said anything yet")
        if "answer" in said:
            raise self.refusal(f"wish {said['number']} is answered already")
        why = told.get("why", "")
        self.wishes.end(said, OPEN, why=why)
        now = self.tell(said["player"], f"I have written it down as wish {said['number']}{': ' + why if why else ''}. You will hear what became of it.")
        return self.answer(f"wish {said['number']} is written down", wish=said["number"], told_now=now)

    def do_answer(self, told, by):
        said = self._wish(told["wish"], by)
        # The answer is written first: better heard twice than never.
        now = self.tell(said["player"], f"Your wish \"{said['words']}\": {told['words']}")
        self.wishes.end(said, DONE, answer=told["words"])
        return self.answer(f"wish {said['number']} is answered", wish=said["number"], told_now=now)
