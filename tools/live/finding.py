"""Find the files that make what somebody sees, from the words with which they speak of it.

tools/knowledge is asked first: it knows who is meant and in which line each part of a drawing stands. The search in
here knows every variable and constant. It is asked as well, and alone where that folder is missing.
"""
from itertools import zip_longest
import math
from pathlib import Path
import re
import sys

LITTLE = set("a an the of in on at to and or is are his her its their he she it they that this with for by from me my please "
             "too very more less some one who what where which there here be make makes made look looks "
             "want should shall can could would let twice half again bit".split())
# What people call a thing, and what the files call it.
ALSO = {"hat": ["boater", "bowler", "wreath", "millinery"], "scarf": ["neckerchief", "neckwear"], "glasses": ["spectacles", "goggles"],
        "train": ["locomotive"], "engine": ["locomotive"], "pet": ["familiar"], "bunny": ["familiar"], "rabbit": ["familiar"], "ghost": ["spirit"], "backpack": ["satchel"],
        "bag": ["satchel"], "book": ["journal"], "pond": ["pool", "ice"], "health": ["hp"], "strength": ["attack"], "strong": ["attack"],
        "color": ["palette"], "colour": ["palette"], "walk": ["movement"], "run": ["movement", "walk"], "fast": ["speed"], "quick": ["speed"],
        "slow": ["speed"], "faster": ["speed"], "slower": ["speed"], "stronger": ["attack"], "bigger": ["size", "scale"], "smaller": ["size", "scale"], "big": ["size", "scale"], "small": ["size", "scale"], "loud": ["volume"], "damage": ["power"],
        "hut": ["house"], "shop": ["milliner"], "doctor": ["clinic"], "rain": ["weather"], "music": ["sound"], "voice": ["sound", "calls"]}
MOST = 12
# What makes something in the game. The rest of what is known is for reading.
MAKES = ("src/", "art/pxl/", "assets/sound/", "pxl.toml")
KINDS = {"src/data/": "data", "src/": "code", "art/pxl/": "drawing", "assets/sound/": "sound", "pxl.toml": "drawing"}
# What has a name in a script, with @export or @onready before it or without.
NAMED = re.compile(r"^(?:@\w+(?:\([^\n]*?\))? )*(?:static )?(?:func|const|var|enum|class|class_name|signal) (\w+)", re.MULTILINE)


def stem(word):
    word = word.lower()
    for ending in ("ies", "es", "s"):
        if word.endswith(ending) and len(word) - len(ending) > 2 and not word.endswith("ss"):
            return word.removesuffix(ending) + ("y" if ending == "ies" else "")
    return word


def words_in(text):
    text = re.sub(r"([a-z])([A-Z])", r"\1 \2", text)
    return {stem(word) for word in re.findall(r"[A-Za-z]{2,}", text)}


_read = {}  # path -> when it was read, and its pieces


def _pieces_of(path, read):
    """What `read` makes of the text of this file, anew only if the file has changed."""
    state = path.stat()
    stamp = state.st_mtime_ns, state.st_size
    if _read.get(path, ("",))[0] != stamp:
        _read[path] = stamp, list(read(path.read_text(encoding="utf-8")))
    return _read[path][1]


def pieces(checkout, sources):
    """(kind, file, line, name, words of the name, words of the rest, what it makes)"""
    for file in dict.fromkeys(thing.file for thing in sources.things):
        known = _read.get(file)
        if not known or known[0] != (sources.texts[file], sources.config):
            _read[file] = (sources.texts[file], sources.config), list(_drawings(sources, file))
        yield from _read[file][1]
    for path in sorted((checkout / "src/data").rglob("*.tres")):
        yield from _pieces_of(path, lambda text: _data(path, path.relative_to(checkout).as_posix(), text))
    for path in sorted((checkout / "src").rglob("*.gd")):
        yield from _pieces_of(path, lambda text: _code(path, path.relative_to(checkout).as_posix(), text))


def _drawings(sources, file):
    makes = {}
    for entry in sources.entries():
        makes.setdefault(entry.get("sprite") or entry.get("composition"), []).append(entry["out"])
    end, text = 0, sources.texts[file]
    lines = text.splitlines()
    for thing in sources.things:
        if thing.file != file:
            continue
        # The comment above an object says best what it is.
        first = thing.line - 1
        while first > end and lines[first - 1].lstrip().startswith("//"):
            first -= 1
        end = thing.line - 1 + thing.text.count("\n")
        about = "\n".join(lines[first:thing.line - 1])
        yield ("drawing", f"art/pxl/{file}", thing.line, f"{thing.kind} {thing.name}",
               words_in(thing.name) | ({"color", "palette"} if thing.kind == "palette" else set()),
               words_in(about + " " + file + " " + " ".join(thing.speaks_of)), makes.get(thing.name, []))


def _data(path, file, text):
    values = text.partition("\n[resource]\n")[2]
    name = re.search(r'^(?:species_name|display_name|title|name) = "([^"]*)"', values, re.MULTILINE)
    yield ("data", file, 1, name[1] if name else path.stem,
           words_in(path.stem + " " + (name[1] if name else "")), words_in(values + " " + path.parent.name), [])


def _code(path, file, text):
    found = list(NAMED.finditer(text))
    for place, start in enumerate(found):
        end = found[place + 1].start() if place + 1 < len(found) else len(text)
        above = text.rfind("\n\n", 0, start.start()) + 1
        yield ("code", file, text.count("\n", 0, start.start()) + 1, start[1], words_in(start[1] + " " + path.stem),
               words_in(text[above:end]), [])


def knowledge_of(checkout, folder, tools):
    """What tools/knowledge knows of this checkout, or None where it is missing. It keeps what it has read in `folder`."""
    if not (tools / "knowledge.py").is_file():
        return None
    try:
        if str(tools) not in sys.path:
            sys.path.append(str(tools))
        import knowledge
        return knowledge.Knowledge(checkout, folder)
    except Exception as error:  # The search in here does without it.
        print(f"tools/knowledge cannot be used: {error!r}", file=sys.stderr)
        return None


def _name_of(hit):
    kind, _, thing = hit["thing"].partition(":")
    return thing if kind in ("file", "text", "function") else f"{kind} {hit['name'] or thing}"


def known(knowledge, asked):
    """What the knowledge store finds, in the form of find()."""
    try:
        hits = knowledge.find(asked, 3 * MOST) if knowledge else []
    except Exception as error:
        print(f"the knowledge store does not answer: {error!r}", file=sys.stderr)
        return []
    result = []
    for hit in hits:
        file, _, line = hit["where"].rpartition(":")
        if file.startswith(MAKES) and not any((file, int(line)) == (one["file"], one["line"]) for one in result):
            kind = next(kind for start, kind in KINDS.items() if file.startswith(start))
            result.append({"kind": kind, "file": file, "line": int(line), "name": _name_of(hit),
                           "because": hit["because"]})
    return result


def find_all(checkout, sources, asked, knowledge=None):
    """The answers of both in turn, so that the best one of each stands at the top."""
    result = []
    for pair in zip_longest(known(knowledge, asked)[:MOST], find(checkout, sources, asked)):
        for one in filter(None, pair):
            # A file of data is short: once is enough, whichever line it is.
            same = [other for other in result if other["file"] == one["file"]]
            if not any(one["kind"] == "data" or one["line"] == other["line"] for other in same):
                result.append(one)
    return result[:MOST]


def find(checkout, sources, asked):
    wanted = [stem(word) for word in re.findall(r"[A-Za-z]{2,}", asked.replace("_", " ")) if word.lower() not in LITTLE]
    if not wanted:
        return []
    meant = {word: {word, *map(stem, ALSO.get(word, []))} for word in dict.fromkeys(wanted)}
    every = list(pieces(checkout, sources))
    seen_in = {word: 1 + sum(1 for piece in every if names & (piece[4] | piece[5])) for word, names in meant.items()}
    ranked = []
    count = len(every)
    for kind, file, line, name, in_name, in_rest, makes in every:
        worth = 0.0
        for word, names in meant.items():
            rare = math.log(1 + count / seen_in[word])
            if word in in_name:
                worth += 3 * rare
            elif names & in_name:
                worth += 2 * rare
            elif names & in_rest:
                worth += rare
        if worth:
            # Of two that fit as well, the one that is seen comes first, and then the shorter one.
            worth += {"drawing": 0.3 if makes else 0.1, "data": 0.2, "code": 0.0}[kind] - len(in_rest) / 5000
            ranked.append((-worth, file, line, kind, name, makes))
    ranked.sort()
    result, per_file = [], {}
    for _, file, line, kind, name, makes in ranked:
        per_file[file] = per_file.get(file, 0) + 1
        if per_file[file] <= 3:
            result.append({"kind": kind, "file": file, "line": line, "name": name} | ({"makes": makes[:4]} if makes else {}))
        if len(result) == MOST:
            break
    return result
