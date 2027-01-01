"""The commands of the workshop, once for the command line, for MCP and for a line with / in the chat."""
import argparse
from dataclasses import dataclass, replace
import json


@dataclass(frozen=True)
class Word:
    """One thing that a command is told. `kind` is text, number, whole, flag, texts or wholes."""
    name: str
    kind: str
    about: str
    needed: bool = False
    option: bool = False


@dataclass(frozen=True)
class Command:
    name: str
    about: str
    words: tuple = ()
    only_agents: bool = False
    in_a_room: bool = True


MAX_FILE = 512 * 1024
FILE = Word("file", "text", "full path relative to the room checkout, such as src/world/player_controller.gd", needed=True)
GAME = Word("game", "whole", "the number of the game, from `games`; left out, the one that was heard or joined last", option=True)

ROOM = Word("room", "text", "the name of the room, from `listen` or `rooms`; needed only when there are several", option=True)
PLAYER = Word("player", "whole", "the number of the player; in the chat it is whoever types", option=True)

COMMANDS = {command.name: replace(command, words=(*command.words, ROOM)) if command.in_a_room else command for command in (
    Command("games", "Who is connected: number, player, commit, size of the window. Also the rooms, and where the checkout of each is in which "
            "you change files.", in_a_room=False),
    Command("see", "A picture of the screen of the player, or of one thing on it, large.",
            (Word("of", "text", "the name of one thing on the screen, such as Mossling", option=True), GAME)),
    Command("state", "Place, hour, weather, screen, party, who is near, what was said last, and the open changes.", (GAME,)),
    Command("find", "Files and data that make what is seen. Say it in words, such as: the hat of the porter.",
            (Word("words", "texts", "what is looked for", needed=True),)),
    Command("get", "Read an existing workshop source (up to 512 KiB) as text, or base64 for sounds. Edit a local copy and use put.",
            (FILE,), only_agents=True),
    Command("put", "Replace an existing file (up to 512 KiB) before draw, code or sound. With MCP supply exactly one of text or base64. "
            "For a data property use set directly.",
            (FILE, Word("text", "text", "complete UTF-8 source", option=True),
             Word("base64", "text", "complete file encoded in base64", option=True)), only_agents=True),
    Command("draw", "Draw a .pxl file after put or a direct edit in the checkout, and show it in the running game. "
            "Answers with before (left) and after (right) in one picture. Refuses the hand-drawn Ampust and Srmimilghel.",
            (Word("file", "text", "the file, such as art/pxl/creatures/mossling.pxl or only mossling", needed=True),)),
    Command("set", "Change one number, word, color or place in a .tres file of src/data/, in the file and in the game. "
            "Answers with the old and the new value.",
            (Word("file", "text", "the file, such as src/data/creatures/mossling.tres", needed=True),
             Word("property", "text", "the name of the property, such as attack", needed=True),
             Word("value", "text", 'the new value as JSON: 12, true, "#aabbcc", [14, 15]; a text needs no quotes', needed=True))),
    Command("code", "Take over a .gd file of src/ after put or a direct edit in the checkout. The game compiles it, keeps "
            "its values, and goes back by itself if an error follows within five seconds. Then it is no change.",
            (Word("file", "text", "the file, such as src/world/folk.gd", needed=True),)),
    Command("sound", "Take over a sound file of assets/sound/ after put or a direct edit in the checkout, and play it once.",
            (Word("file", "text", "the file, such as assets/sound/calls/mossling.wav", needed=True),)),
    Command("go", "Bring the player to a place, for looking only. Answers with a picture from there.",
            (Word("place", "text", "the name of the place, such as farms", needed=True),
             Word("hour", "number", "the hour of the day, such as 18.5", option=True),
             Word("rain", "flag", "let it rain", option=True), GAME)),
    Command("walk", "Let the player walk, as if they had pressed the key, to see whether a change of the movement is right. "
            "Answers with the way, the seconds and the speed. Refused while the person plays or types. `go` to another place first, and `go back` afterwards.",
            (Word("direction", "text", "left, right, up or down", needed=True),
             Word("seconds", "number", "how long, at most 3", needed=True), GAME), only_agents=True),
    Command("value", "Look at one value in the running game, without changing it: Player.movement_speed, mossling.attack, Main.session.party.",
            (Word("of", "text", "NODE.PROPERTY. NODE is the player, the name or class of something in the game, or a creature or an item; "
                  "more names lead on into it", needed=True), GAME)),
    Command("compare", "The player sees the old and the new in turn, with a key or a tap.",
            (Word("change", "whole", "the number of the change; left out, the last one"), GAME)),
    Command("undo", "Take the last wish back, in the checkout and in the game: all that was changed after the same words of the player. "
            "With a number only that change.",
            (Word("change", "whole", "the number of one change; left out, all of the last wish"),)),
    Command("changes", "The list of the changes, by the wish they belong to: open, undone and kept, and how far `keep` is."),
    Command("keep", "Make a pull request of the open changes: runs the nearest tests and makes the generated files anew. "
            "Only when the player has said that it is good. It may take minutes; `changes` tells how it went. "
            "A pull request is public: what was made in a private room is refused until the player says yes. "
            "Without an account of GitHub the changes go into a file, and the answer says where it is.",
            (Word("changes", "wholes", "the numbers of the changes; left out, all open ones"),
             Word("file-only", "flag", "write a local patch without fetching or publishing, even when signed in", option=True),
             Word("public", "flag", "yes, private changes may become public. Only when the player has said so after they were asked", option=True),
             Word("title", "text", "what it is about, such as: feat(art): give the Mossling shorter ears", option=True),
             Word("wait", "number", "how many seconds to wait for the end; 45 unless told otherwise", option=True))),
    Command("pack", "Make one file of the changes, which the finished game loads without a workshop: pictures, animations, "
            "data, words and sounds, but no code. Answers with the place of the file.",
            (Word("name", "texts", "what the pack is called, such as: Snowed-In Town", needed=True),
             Word("by", "text", "who made it", option=True),
             Word("about", "text", "what it does, in one or two short sentences", option=True),
             Word("only", "wholes", "the numbers of the changes; left out, all that are not undone", option=True))),
    Command("drop", "Take all open changes back, in the checkout and in the game."),
    Command("listen", "Wait until the player says something, and get the words with a picture and the state of that moment. "
            "If nobody speaks for a while the answer is empty: then call it again.",
            (Word("wait", "number", "how many seconds to wait; 45 unless told otherwise", option=True),), only_agents=True),
    Command("replay", "Replay a report from listen in a fresh closed room. Returns the folder of results. Only in a workshop that was started with --reports.",
            (Word("report", "whole", "the wish number of the report in this room", needed=True),), only_agents=True),
    Command("say", "Speak to the player. The words stand in the chat, too. One or two short sentences.",
            (Word("words", "texts", "what to say", needed=True), GAME)),
    Command("open", "Open new rooms: each has a checkout, a list of changes, a token and a game without a window of its own, and nothing in "
            "it reaches another one. For a try that may fail, for several versions of one thing, or for several agents at once.",
            (Word("from", "text", "the room whose open changes they begin with; left out, the room of the player", option=True),
             Word("count", "whole", "how many; 1 unless told otherwise", option=True),
             Word("for", "text", "whose it is or what for, in a few words", option=True),
             Word("no-game", "flag", "begin no game now, because it only draws; one begins if it is needed after all", option=True)), in_a_room=False),
    Command("rooms", "All rooms: whose, since when, how many changes, whether its game runs and what it takes, and which games wait in the line.", in_a_room=False),
    Command("bring", "Take the changes of another room over, into the checkout and the game here: all of them or none. What does not fit is named.",
            (Word("source", "text", "the room that has them", needed=True), Word("changes", "wholes", "their numbers there; left out, all that are open"))),
    Command("show", "The versions of several rooms beside each other in one picture. The player leafs through them in the game, and the one "
            "that they take is brought in.",
            (Word("rooms", "texts", "the names of the rooms", needed=True),
             Word("of", "text", "one thing, such as Mossling, as it stands on the screens of all these games as well", option=True), GAME)),
    Command("play", "Let the game of a room play by itself from a new game, with the test player of tests/play/. Answers with its steps, "
            "pictures and errors. Not in the room of the player.",
            (Word("steps", "texts", "a step to play to, such as mossling, or a way: farms, tracks, water, spirits, hints or badly; "
                  "left out, until the familiar has a name"),
             Word("wait", "number", "how many seconds it may take; 100 unless told otherwise", option=True))),
    Command("close", "End the game of a room and remove its checkout. What nobody has taken is kept as a patch for a week.",
            (Word("rooms", "texts", "the names of the rooms", needed=True),), in_a_room=False),
    Command("later", "Write down as a wish what cannot be done at once. The player is told so, and it waits with its picture until `answer`.",
            (Word("wish", "whole", "its number, from `listen`; left out, what was heard last"),
             Word("why", "text", "why it has to wait, in a few words for the player", option=True)), only_agents=True, in_a_room=False),
    Command("wishes", "The wishes that wait. With a number that one, with the picture and the state of its moment.",
            (Word("wish", "whole", "the number of one wish"),), in_a_room=False),
    Command("answer", "Say what became of a wish. The player hears it now, or when their game is there again. Then the wish is done.",
            (Word("wish", "whole", "the number of the wish", needed=True), Word("words", "texts", "what became of it", needed=True)),
            only_agents=True, in_a_room=False),
    Command("coming", "For whoever brings agents when they are needed: whether one comes. Until one is there, a player reads that someone is coming (yes), "
            "or that nobody is here and the words are a wish (no).",
            (Word("answer", "text", "yes or no", needed=True),), only_agents=True, in_a_room=False),
    Command("invite", "Let one more player in, with a code and a save of their own. They share the changes of the room home.",
            (Word("apart", "flag", "they try things out alone, in a room of their own", option=True),), in_a_room=False),
    Command("apart", "From now on a player tries things out alone, on a branch of their own. Their game begins anew.", (PLAYER,), in_a_room=False),
    Command("together", "A player shares the changes of the room home again. Their game begins anew, and their own room is kept.",
            (PLAYER,), in_a_room=False),
)}


class Misunderstood(Exception):
    pass


class Parser(argparse.ArgumentParser):
    def error(self, message):
        raise Misunderstood(message)


KINDS = {"text": {}, "number": {"type": float}, "whole": {"type": int}, "flag": {"action": "store_true"},
         "texts": {"nargs": "*"}, "wholes": {"type": int, "nargs": "*"}}


def cli_words(command):
    if command.name == "put":
        return (FILE, Word("from", "text", "the local copy you edited", needed=True, option=True), ROOM)
    return command.words


def parse(name, words):
    """What a command is told on a command line, as {name: value}."""
    if name not in COMMANDS:
        raise Misunderstood(f"there is no command {name}. There are: {', '.join(COMMANDS)}")
    parser = Parser(prog=name, add_help=False, allow_abbrev=False)
    for word in cli_words(COMMANDS[name]):
        kind = dict(KINDS[word.kind])
        if word.option:
            parser.add_argument(f"--{word.name}", dest=word.name, required=word.needed, **kind)
        else:
            if not word.needed and "nargs" not in kind:
                kind["nargs"] = "?"
            parser.add_argument(word.name, **kind)
    try:
        # A negative number is a value here, never an option.
        told, rest = parser.parse_known_args(words)
    except argparse.ArgumentError as error:
        raise Misunderstood(str(error)) from error
    if rest:
        raise Misunderstood(f"{name} does not know {' '.join(rest)}")
    values = {key: value for key, value in vars(told).items() if value is not None and value is not False and value != []}  # 0 is a value
    return checked(name, values, cli=True)


def checked(name, told, *, cli=False):
    """What a command is told, with the right kinds, or Misunderstood. From MCP as well."""
    if name not in COMMANDS:
        raise Misunderstood(f"there is no command {name}. There are: {', '.join(COMMANDS)}")
    if not isinstance(told, dict):
        raise Misunderstood(f"{name} is told an object with names")
    words = cli_words(COMMANDS[name]) if cli else COMMANDS[name].words
    known, result = {word.name: word for word in words}, {}
    for key, value in told.items():
        if key not in known:
            raise Misunderstood(f"{name} does not know {key}")
        if value is None:
            continue
        kind = known[key].kind
        try:
            if kind in ("texts", "wholes"):
                value = value if isinstance(value, list) else [value]
                result[key] = " ".join(map(str, value)) if kind == "texts" else [int(one) for one in value]
            elif kind == "flag":
                if not isinstance(value, bool):
                    raise ValueError
                result[key] = value
            elif kind == "text":
                result[key] = value if isinstance(value, str) else json.dumps(value)
            else:
                result[key] = {"number": float, "whole": int}[kind](value)
        except (TypeError, ValueError):
            raise Misunderstood(f"{name}: {key} is {known[key].about}, not {json.dumps(value)}") from None
    for word in words:
        if word.needed and not str(result.get(word.name, "")).strip():
            raise Misunderstood(f"{name} needs {word.name}: {word.about}")
    return result


def usage(command):
    parts = [command.name]
    for word in cli_words(command):
        shown = word.name.upper() + (" ..." if word.kind in ("texts", "wholes") else "")
        if command.name == "put" and word.name == "from":
            shown = "LOCAL_FILE"
        if word.option:
            shown = f"--{word.name}" + ("" if word.kind == "flag" else f" {shown}")
        parts.append(shown if word.needed else f"[{shown}]")
    return " ".join(parts)


def schema(command):
    """The same for MCP, as a JSON schema."""
    kinds = {"text": {"type": "string"}, "texts": {"type": "string"}, "number": {"type": "number"}, "whole": {"type": "integer"},
             "flag": {"type": "boolean"}, "wholes": {"type": "array", "items": {"type": "integer"}}}
    return {
        "type": "object",
        "properties": {word.name: {**kinds[word.kind], "description": word.about} for word in command.words},
        "required": [word.name for word in command.words if word.needed],
        "additionalProperties": False,
    }
