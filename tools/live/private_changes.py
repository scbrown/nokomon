"""Which changes are private, and go public only after a yes. Each says so itself, with "private": true or false.

An older workshop did not write that down. What its files tell is read once, at the start. Where they do not tell in
which room a change was made, it counts as private: one question too many is better than one too few.
"""
import json
from pathlib import Path
import re

from private_paths import private
from wishes import write_private


def _read(file, kind):
    """What is in a list of ours, or None. Whoever opens the room says what is wrong with it."""
    try:
        data = json.loads(private(file).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    good = isinstance(data, kind) and (kind is dict or all(isinstance(one, dict) for one in data))
    return data if good else None


def _write(file, data):
    try:
        write_private(file, json.dumps(data, indent=1, ensure_ascii=False).encode())
    except OSError:
        pass  # What says nothing counts as private.


def _origin(change):
    """By what a change is known in every room, as in isolated.py. None if it does not say."""
    found = change.get("origin", change.get("commit"))
    return found if isinstance(found, str) else None


def _from_private(name):
    return str(name).startswith("private-")


def note(home):
    """Write into the lists of this workshop what they do not say yet. What is said already stays as it is."""
    home = Path(home)
    closed = {file.parent.name: about for file in home.glob("isolated/try-*/room.json")
              if re.fullmatch(r"try-[1-9][0-9]*", file.parent.name) and (about := _read(file, dict)) is not None}
    # Lists that were put aside still tell where a change was made.
    lists = {file: changes for folder in ("", "rooms/*/", "isolated/try-*/") for file in home.glob(f"{folder}changes*.json")
             if (changes := _read(file, list)) is not None}
    silent = {file: changes for file, changes in lists.items() if file.name == "changes.json" and any("private" not in one for one in changes)}
    if not silent and all("private" in about for about in closed.values()):
        return

    secret = {_origin(one) for changes in lists.values() for one in changes if one.get("private") or _from_private(one.get("brought_from"))}
    # Whoever enters a private room stays a player for ever. Without one nothing here was ever private.
    players = _read(home / "players.json", list) if (home / "players.json").exists() else []
    never = not (secret or players is None or any(player.get("private") for player in players) or any(home.glob("rooms/private-*"))
                 or any(about.get("private") or _from_private(about.get("from")) for about in closed.values()))

    def unless_known(room):
        return not never and (not room or str(room).startswith(("private-", "try-")))

    rooms = {}  # Of each closed room whether it is private. It can only come from one with a smaller number.
    for name in sorted(closed, key=lambda name: int(name[4:])):
        source = closed[name].get("from")
        rooms[name] = bool(closed[name].get("private", rooms.get(str(source), unless_known(source))))

    shared = set()
    for file, changes in lists.items():
        room = "home" if file.parent == home else file.parent.name
        made_here = rooms.get(room, unless_known(room))
        for change in changes:
            if "private" not in change and "origin" not in change:
                (secret if made_here else shared).add(_origin(change))
            elif change.get("private") is False:
                shared.add(_origin(change))
    shared -= secret | {None}

    for file, changes in silent.items():
        for change in changes:
            change.setdefault("private", not never and _origin(change) not in shared)
        _write(file, changes)
    for name, about in closed.items():
        if "private" not in about:
            _write(home / "isolated" / name / "room.json", about | {"private": rooms[name]})
