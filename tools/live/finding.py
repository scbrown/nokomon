"""Find the files that make what somebody sees, from the words with which they speak of it."""
import math
import re

LITTLE = set("a an the of in on at to and or is are his her its their he she it they that this with for by from me my please "
             "too very more less some one who what where which there here be make makes made look looks".split())
# What people call a thing, and what the files call it.
ALSO = {"hat": ["boater", "bowler", "wreath", "millinery"], "scarf": ["neckerchief", "neckwear"], "glasses": ["spectacles", "goggles"],
        "train": ["locomotive"], "engine": ["locomotive"], "pet": ["familiar"], "bunny": ["familiar"], "rabbit": ["familiar"],
        "ghost": ["spirit"], "backpack": ["satchel"], "bag": ["satchel"], "book": ["journal"], "pond": ["pool", "ice"],
        "health": ["hp"], "strength": ["attack"], "strong": ["attack"], "hut": ["house"], "shop": ["milliner"],
        "doctor": ["clinic"], "rain": ["weather"], "music": ["sound"], "voice": ["sound", "calls"], "walk": ["movement"],
        "fast": ["speed"], "faster": ["speed"], "quick": ["speed"], "slow": ["speed"], "slower": ["speed"]}
MOST = 12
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


def pieces(checkout, sources):
    """(kind, file, line, name, words of the name, words of the rest, what it makes)"""
    makes = {}
    for entry in sources.entries():
        makes.setdefault(entry.get("sprite") or entry.get("composition"), []).append(entry["out"])
    ends = {}
    for thing in sources.things:
        text = sources.texts[thing.file]
        # The comment above an object says best what it is.
        lines = text.splitlines()
        first = thing.line - 1
        while first > ends.get(thing.file, 0) and lines[first - 1].lstrip().startswith("//"):
            first -= 1
        ends[thing.file] = thing.line - 1 + thing.text.count("\n")
        about = "\n".join(lines[first:thing.line - 1])
        yield ("drawing", f"art/pxl/{thing.file}", thing.line, f"{thing.kind} {thing.name}", words_in(thing.name),
               words_in(about + " " + thing.file + " " + " ".join(thing.speaks_of)), makes.get(thing.name, []))
    for path in sorted((checkout / "src/data").rglob("*.tres")):
        text = path.read_text(encoding="utf-8")
        values = text.partition("\n[resource]\n")[2]
        name = re.search(r'^(?:species_name|display_name|title|name) = "([^"]*)"', values, re.MULTILINE)
        yield ("data", path.relative_to(checkout).as_posix(), 1, name[1] if name else path.stem,
               words_in(path.stem + " " + (name[1] if name else "")), words_in(values + " " + path.parent.name), [])
    for path in sorted((checkout / "src").rglob("*.gd")):
        text = path.read_text(encoding="utf-8")
        file = path.relative_to(checkout).as_posix()
        found = list(NAMED.finditer(text))
        for place, start in enumerate(found):
            end = found[place + 1].start() if place + 1 < len(found) else len(text)
            above = text.rfind("\n\n", 0, start.start()) + 1
            yield ("code", file, text.count("\n", 0, start.start()) + 1, start[1], words_in(start[1] + " " + path.stem),
                   words_in(text[above:end]), [])


def find(checkout, sources, asked):
    wanted = [stem(word) for word in re.findall(r"[A-Za-z]{2,}", asked.replace("_", " ")) if word.lower() not in LITTLE]
    if not wanted:
        return []
    meant = {word: {word, *map(stem, ALSO.get(word, []))} for word in dict.fromkeys(wanted)}
    every = list(pieces(checkout, sources))
    seen_in = {word: 1 + sum(1 for piece in every if names & (piece[4] | piece[5])) for word, names in meant.items()}
    ranked = []
    for kind, file, line, name, in_name, in_rest, makes in every:
        worth = 0.0
        for word, names in meant.items():
            rare = math.log(1 + len(every) / seen_in[word])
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
