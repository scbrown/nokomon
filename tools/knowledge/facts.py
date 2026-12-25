"""Reads the project and says what is in it, as facts that name their file and line.

Two steps. `read_file` looks at one file alone, so its result can be kept until that file
changes. `link` puts all of them together: only there is it known that "porter" is somebody,
or that a picture is there. Standard library only, and no clock and no chance: the same
project gives the same facts.

A fact is (subject, predicate, object, place). A subject is a short name such as
"creature:mossling" or "file:src/main/main.gd". An object that begins with "@" is another
subject; every other string, number or truth value is a value. The place is "path:line".
"""
from bisect import bisect_right
from collections import defaultdict
from functools import lru_cache
import os
from pathlib import Path
import re
from urllib.parse import quote

BASE = "urn:nokomon:"
VOCABULARY = BASE + "v:"
# The published words for files, documents and what is in them.
CODE = "https://w3id.org/intigraph/camayoc/code-entities/ns#"
RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
RDFS = "http://www.w3.org/2000/01/rdf-schema#"
XSD = "http://www.w3.org/2001/XMLSchema#"

ROOTS = ("src", "art/pxl", "assets", "tests", "scripts", "workbench", "tools/live", "tools/sound", "docs/book/src")
SINGLE = ("VISION.md", "ROADMAP.md", "AGENTS.md", "README.md", "pxl.toml", "project.godot")
LEFT_OUT = (".uid", ".import", ".pyc")
READ = (".gd", ".tres", ".tscn", ".pxl", ".md", ".py", ".sh", ".toml")
LANGUAGES = {
    ".gd": "gdscript", ".py": "python", ".sh": "shell", ".pxl": "pixelsrc", ".toml": "toml",
    ".tres": "godot-resource", ".tscn": "godot-scene", ".godot": "godot-project",
}
ASSETS = {
    ".png": "Picture", ".wav": "Sound", ".ogg": "Sound", ".fnt": "Font", ".aseprite": "Drawing",
}

# Folder of src/data -> the kind of thing, and the property that names it to a player.
KINDS = {
    "adaptations": ("adaptation", "display_name"), "affinities": ("affinity", "display_name"),
    "creatures": ("creature", "species_name"), "decisions": ("decision", "title"),
    "encounters": ("encounter", ""), "items": ("item", "display_name"),
    "moves": ("move", "display_name"), "recruitment": ("recruitment", ""),
    "spawns": ("spawn", ""), "spirits": ("spirit", "title"),
    "statuses": ("status", "display_name"), "tempers": ("temper", "display_name"),
    "traits": ("trait", "display_name"),
}
# Properties that hold the ID of something else -> its kind.
REFERS = {
    "affinity": "affinity", "secondary_affinity": "affinity", "strong_against": "affinity",
    "resists": "affinity", "trait_id": "trait", "temper": "temper", "evolves_to": "creature",
    "adaptation_id": "adaptation", "creature": "creature", "species": "creature",
    "status": "status", "learnset": "move", "fact": "fact",
}
# The kinds that the book calls by their names.
NAMED = ("creature", "item", "move", "trait", "spirit", "adaptation", "place", "figure", "decision")
# Of these, no two may have the same name. A decision has one title for each of its ends.
NAMED_ONCE = ("creature", "item", "move", "trait", "status", "temper", "spirit", "adaptation")

VISION = "The vision"
WHOLE_BOOK = "docs/book/src/SUMMARY.md"
PEOPLE = "art/pxl/characters/"
SAVE_FACTS = "docs/book/src/making/engine.md"
PICTURE_SOURCES = "tests/test_picture_sources.py"


# --- Which files --------------------------------------------------------------------------


def project_files(root):
    """Every file that says something, as paths from the root, in a fixed order."""
    root = Path(root)
    found = [name for name in SINGLE if (root / name).is_file()]
    for start in ROOTS:
        for folder, folders, files in os.walk(root / start):
            folders[:] = sorted(f for f in folders if not f.startswith((".", "__")))
            here = Path(folder).relative_to(root).as_posix()
            found += [f"{here}/{file}" for file in files
                      if not file.startswith(".") and not file.endswith(LEFT_OUT)]
    return sorted(found)


# --- One file -----------------------------------------------------------------------------


class Lines:
    """The line in which a place of a text lies."""

    def __init__(self, text):
        self.starts = [0] + [m.end() for m in re.finditer("\n", text)]

    def __getitem__(self, place):
        return bisect_right(self.starts, place)


def read_file(path, text):
    """What this file says by itself: {"facts", "words", "paths"}.

    `words` are names in it that may mean a thing of the game or a class, `paths` the files
    that it names; each with the first line. `link` finds out what they are.
    """
    found = {"facts": [], "words": {}, "paths": {}}
    suffix = Path(path).suffix
    reader = {
        ".gd": _script, ".tres": _resource, ".tscn": _scene, ".pxl": _drawing,
        ".md": _document, ".py": _python, ".sh": _python,
    }.get(suffix)
    if path == "pxl.toml":
        reader = _picture_list
    if reader:
        reader(path, text, found)
    return found


def _name(path):
    return Path(path).stem


_GD_TOKEN = re.compile(
    r'''(?P<comment>\#[^\n]*)|(?P<long>"""(?:.|\n)*?""")|(?P<text>&?"(?:[^"\\\n]|\\.)*")|(?P<other>'(?:[^'\\\n]|\\.)*')|(?P<class>\b[A-Z][A-Za-z0-9]*[a-z][A-Za-z0-9]*\b)'''
)
_NOT_SHOWN = re.compile(r"^@export|push_error|push_warning|assert\(|printerr|print\(|OS\.|has_method|get_node|find_child|add_theme|\.name = ")
_FUNCTION = re.compile(r"((?:^\#\#[^\n]*\n)+)^(?:static )?func (\w+)", re.MULTILINE)


def _unescaped(text):
    return text.replace('\\"', '"').replace("\\n", " ").replace("\\t", " ").replace("\\\\", "\\")


def _spoken(words):
    """Whether somebody could read this on the screen."""
    if not re.search(r"[A-Za-z]{2}", words) or re.search(r"://|^[a-z_]+/|^[a-z0-9_./%-]+$", words):
        return False
    return " " in words or re.match(r"[A-Z][a-z]{2,}", words) is not None


def _script(path, text, found):
    facts, lines = found["facts"], Lines(text)
    me = f"file:{path}"
    source = text.split("\n")
    head = re.search(r"^class_name (\w+)", text, re.MULTILINE)
    if head:
        facts.append((me, "className", head[1], lines[head.start()]))
    # The note at the top belongs to the whole script.
    top = re.match(r"(?:(?:extends|class_name|@tool)[^\n]*\n|\n)*((?:\#\#[^\n]*\n)+)", text)
    if top:
        facts.append((me, "note", _comment(top[1]), lines[top.start(1)]))
    in_game = path.startswith("src/")
    if in_game:
        for match in _FUNCTION.finditer(text):
            line = lines[match.start(2)]
            symbol = f"function:{path}:{match[2]}"
            facts += [(symbol, "a", "code:CodeSymbol", line), (symbol, "label", match[2], line),
                      (symbol, "definedIn", "@" + me, line), (symbol, "note", _comment(match[1]), line)]
    spoken = defaultdict(int)
    for match in _GD_TOKEN.finditer(text):
        kind, words = match.lastgroup, match[0]
        line = lines[match.start()]
        if kind == "comment":
            continue
        if kind == "class":
            found["words"].setdefault(words, line)
            continue
        an_id = words.startswith("&")
        words = words.lstrip("&").strip("\"'")
        if words.startswith("res://"):
            found["paths"].setdefault(words[6:], line)
        elif re.fullmatch(r"\w+", words):
            found["words"].setdefault(words, line)
        if in_game and not an_id and _spoken(words) and not _NOT_SHOWN.search(source[line - 1]):
            spoken[line] += 1
            _text(path, _unescaped(words), line, spoken[line], facts)


def _comment(block):
    return " ".join(re.sub(r"^(\#+|//+)\s?", "", line.strip()) for line in block.strip().split("\n")).strip()


def _text(path, words, line, count, facts):
    me = f"text:{path}:{line}" + (f".{count}" if count > 1 else "")
    facts += [(me, "a", "n:Text", line), (me, "words", words, line), (me, "in", f"@file:{path}", line)]


_PROPERTY = re.compile(r"^(\w+) = ", re.MULTILINE)
_BLOCK = re.compile(r"^\[(\w+)([^\n]*)\]\s*$", re.MULTILINE)


def _blocks(text):
    """[(kind, header, where the body begins, body), ...] of a Godot text file."""
    heads = list(_BLOCK.finditer(text))
    for head, after in zip(heads, heads[1:] + [None]):
        yield head[1], head[2], head.end(), text[head.end():after.start() if after else len(text)]


def _properties(body, start):
    """(name, value, where the value begins) of each property."""
    names = list(_PROPERTY.finditer(body))
    for name, after in zip(names, names[1:] + [None]):
        yield name[1], body[name.end():after.start() if after else len(body)].strip(), start + name.end()


def _value(text):
    """A plain value, or None for what is put together."""
    if text in ("true", "false"):
        return text == "true"
    if re.fullmatch(r"-?\d+", text):
        return int(text)
    if re.fullmatch(r"-?\d*\.\d+", text):
        return float(text)
    match = re.fullmatch(r'&?"((?:[^"\\]|\\.)*)"', text, re.DOTALL)
    if match:
        return _unescaped(match[1])
    if re.fullmatch(r"(Vector2i?|Rect2i?|Color)\([^()]*\)", text):
        return text
    return None


def _resource(path, text, found):
    lines = Lines(text)
    outside = {}
    for kind, header, start, _ in _blocks(text):
        where = re.search(r'path="res://([^"]+)"', header)
        if kind == "ext_resource" and where:
            outside[re.search(r'\bid="([^"]+)"', header)[1]] = (where[1], lines[start])
    folder = Path(path).parent.name
    if Path(path).parent.parent.as_posix() != "src/data" or folder not in KINDS:
        for file, line in outside.values():
            found["paths"].setdefault(file, line)
        return
    kind, named = KINDS[folder]
    facts = found["facts"]
    body = next(((start, body) for block, _, start, body in _blocks(text) if block == "resource"), None)
    own = re.search(r'^id = &?"([^"]+)"', body[1], re.MULTILINE) if body else None
    if not own:
        return
    me = f"{kind}:{own[1]}"
    line = lines[body[0] + own.start()]
    facts += [(me, "a", f"n:{kind.capitalize()}", line), (me, "in", f"@file:{path}", line)]
    if not named:
        # Most of them are called like the creature that is there.
        facts.append((me, "label", f"{own[1].replace('_', ' ')} ({kind})", line))
    for block, _, start, content in _blocks(text):
        if block not in ("resource", "sub_resource"):
            continue
        for name, value, place in _properties(content, start):
            _property(me, name, value, place, block, named, outside, lines, facts)


def _property(me, name, value, place, block, named, outside, lines, facts):
    line = lines[place]
    for match in re.finditer(r'ExtResource\("([^"]+)"\)', value):
        if match[1] in outside:
            facts.append((me, "uses", "@file:" + outside[match[1]][0], lines[place + match.start()]))
            if name in ("battle_texture", "picture") or name == "atlas":
                facts.append((me, "picture", "@file:" + outside[match[1]][0], line))
    if name in ("id", "script"):
        return
    if name in REFERS:
        inside = value[value.find("(") + 1:] if "(" in value else value
        for match in re.finditer(r'&?"([^"]+)"(?:: (\d+))?', inside):
            at = lines[place + value.find(inside) + match.start()]
            other = f"{REFERS[name]}:{match[1]}"
            facts.append((me, name, "@" + other, at))
            if name == "learnset" and match[2]:
                facts.append((me, "learns", f"{match[1]} at level {match[2]}", at))
        return
    plain = _value(value)
    if plain is None:
        texts = re.findall(r'"((?:[^"\\]|\\.)*)"', value)
        if "ExtResource" in value or "SubResource" in value or not texts:
            return
        plain = ", ".join(map(_unescaped, texts))
    if plain == "":
        return
    if block == "sub_resource":
        # What an effect does, or how strong somebody in a party is.
        facts.append((me, "detail", f"{name} = {plain}", line))
    elif name == named:
        facts.append((me, "label", plain, line))
    else:
        facts.append((me, name, plain, line))


def _scene(path, text, found):
    lines = Lines(text)
    count = defaultdict(int)
    for match in re.finditer(r'path="res://([^"]+)"', text):
        found["paths"].setdefault(match[1], lines[match.start()])
    for match in re.finditer(r'^(?:text|tooltip_text|placeholder_text) = "((?:[^"\\]|\\.)*)"', text, re.MULTILINE):
        if path.startswith("src/") and _spoken(match[1]):
            line = lines[match.start()]
            count[line] += 1
            _text(path, _unescaped(match[1]), line, count[line], found["facts"])


def _python(path, text, found):
    lines = Lines(text)
    note = re.match(r'(?:\#[^\n]*\n)*"""((?:.|\n)*?)"""', text) or re.match(r"\#![^\n]*\n((?:\#[^\n]*\n)+)", text)
    if note:
        first = re.split(r"\n\s*\#?\s*\n", note[1])[0]
        found["facts"].append((f"file:{path}", "note", re.sub(r"\s*\n\#?\s*", " ", first).strip("# \n"), lines[note.start(1)]))
    for match in re.finditer(r"[\"'](?:res://)?((?:src|art|assets|scripts|tests|docs)/[\w./%*-]+)[\"']", text):
        found["paths"].setdefault(match[1], lines[match.start()])
    if path == PICTURE_SOURCES:
        # The two lists of pictures that pxl.toml does not make.
        for name, predicate in (("MADE_BY_SCRIPTS", "makes"), ("DRAWN_BY_HAND", "byHand")):
            part = re.search(rf"^{name} = \{{\n((?:.|\n)*?)^\}}", text, re.MULTILINE)
            for match in re.finditer(r'"([^"]+)": "([^"]+)"', part[1] if part else ""):
                found["facts"].append((f"file:{match[1]}", predicate, match[2], lines[part.start(1) + match.start()]))


# --- Drawings -----------------------------------------------------------------------------

_PXL_TOKEN = re.compile(
    r"""(?P<comment>//[^\n]*)|"(?P<double>(?:[^"\\]|\\.)*)"|'(?P<single>(?:[^'\\]|\\.)*)'|(?P<sign>[{}\[\]:,])|(?P<bare>[^\s{}\[\]:,"'/]+)"""
)
# Regions that only draw the edge or the shadow around the others.
_EDGES = {"outline", "silhouette"}


def _drawing(path, text, found):
    """Each object of a Pixelsrc file: what it is called, and in which line each of its parts stands."""
    facts, lines = found["facts"], Lines(text)
    me = f"file:{path}"
    depth, comment, comment_end, first = 0, [], 0, True
    keys, thing = [], None
    before = None  # the last word, which is a key if a colon follows
    for match in _PXL_TOKEN.finditer(text):
        kind = match.lastgroup
        if kind == "comment":
            if depth == 0:
                if comment and text.count("\n", comment_end, match.start()) > 1:
                    if first:
                        facts.append((me, "note", _comment("\n".join(comment)), lines[match.start()] - len(comment) - 1))
                        first = False
                    comment = []
                comment.append(match[0])
                comment_end = match.end()
            continue
        word = match[kind]
        if kind != "sign":
            before = (word, match.start())
            if depth and thing is not None:
                _part(thing, keys[:depth], word, lines, match.start())
            continue
        if word in "{[":
            if depth == 0:
                thing = {"line": lines[match.start()], "note": _comment("\n".join(comment)) if comment else ""}
                if thing["note"] and first:
                    facts.append((me, "note", thing["note"], thing["line"]))
                first, comment, keys = False, [], [None]
            depth += 1
            del keys[depth - 1:]
            keys.append(None)
        elif word in "}]":
            depth -= 1
            if depth == 0 and thing is not None:
                _drawn(path, thing, facts)
                thing = None
        elif word == ":" and before and depth:
            keys[depth - 1] = before[0]
            if depth == 2 and keys[0] in ("regions", "colors"):
                thing.setdefault(keys[0], {}).setdefault(before[0], lines[before[1]])
        elif word == "," and depth:
            keys[depth - 1] = None
        if word != ":":
            before = None


def _part(thing, keys, word, lines, place):
    """Takes over the few values that matter; the shapes themselves are left out."""
    if len(keys) == 1 and keys[0] in ("type", "name", "palette", "base"):
        thing[keys[0]] = word
    elif len(keys) == 2 and keys[0] == "colors" and keys[1]:
        thing.setdefault("values", {})[keys[1]] = word
    elif len(keys) == 2 and keys[0] == "frames":
        thing.setdefault("parts", {}).setdefault(word, lines[place])
    elif len(keys) == 3 and keys[0] == "layers" and keys[2] == "sprite":
        thing.setdefault("parts", {}).setdefault(word, lines[place])


def _drawn(path, thing, facts):
    kind, name, line = thing.get("type"), thing.get("name"), thing["line"]
    if not kind or not name:
        return
    me = {"palette": f"palette:{name}", "animation": f"animation:{_name(path)}.{name}"}.get(kind, f"sprite:{name}")
    facts += [(me, "a", f"n:{kind.capitalize()}", line), (me, "label", name, line), (me, "in", f"@file:{path}", line)]
    if thing["note"]:
        facts.append((me, "note", thing["note"], line))
    if "palette" in thing:
        facts.append((me, "palette", f"@palette:{thing['palette']}", line))
    if "base" in thing:
        facts.append((me, "drawnBy", f"@sprite:{thing['base']}", line))
    # Each with its line, all in one value: there are more than twenty thousand of them.
    regions = " ".join(f"{region}:{at}" for region, at in thing.get("regions", {}).items() if region not in _EDGES)
    if regions:
        facts.append((me, "regions", regions, line))
    values = thing.get("values", {})
    colors = " ".join(f"{color}={values[color]}:{at}" for color, at in thing.get("colors", {}).items() if color in values)
    if colors:
        facts.append((me, "colors", colors, line))
    for part, at in thing.get("parts", {}).items():
        facts.append((me, "drawnBy", f"@sprite:{part}", at))


def _picture_list(path, text, found):
    block, facts = {}, found["facts"]
    for number, line in enumerate(text.split("\n") + ["[end]"], 1):
        head = re.match(r"\[+([\w.]+)", line)
        if head:
            if "out" in block and "drawn" in block:
                facts.append((f"file:{block['out']}", "drawnBy", f"@sprite:{block['drawn'][0]}", block["drawn"][1]))
            block = {"atlas": head[1][8:]} if head[1].startswith("atlases.") else {}
            continue
        value = re.match(r'(\w+)\s*=\s*"([^"]*)"', line)
        if value and value[1] in ("sprite", "composition", "animation"):
            block["drawn"] = (value[2], number)
        elif value and value[1] == "out":
            block["out"] = value[2]
        elif "atlas" in block and line.startswith("sources"):
            for source in re.findall(r'"([^"]+)"', line):
                facts.append((f"file:assets/gen/{block['atlas']}.png", "drawnBy", f"@file:art/pxl/{source}", number))


# --- The book and the vision --------------------------------------------------------------


def slug(heading):
    """The address of a heading, as GitHub and mdBook make it."""
    return re.sub(r"[^\w\- ]", "", heading.lower()).strip().replace(" ", "-")


def _plain(text):
    text = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", text)
    return re.sub(r"\s+", " ", re.sub(r"\*\*|`|(?<!\w)\*|\*(?!\w)|<!--.*?-->", "", text)).strip(" |")


_PICTURE = re.compile(r"!\[[^\]]*\]\([^)]*\)")
# A link that leads out of what a player reads: to how it is made, or to the repository.
_ELSEWHERE = re.compile(r"\]\((?:\.\./)*(?:(?:making|beyond)/|(?:\.\./){4})")
_TO_SECRETS = re.compile(r"\]\(\.\./secrets/")
_SENTENCE = re.compile(r"(?<=[.!?])\**\s+(?=[\[*\"“]*[A-Z])")


def cells(row):
    """The cells of a row of a table, without its pictures."""
    return [_plain(_PICTURE.sub("", cell)) for cell in re.split(r"(?<!\\)\|", row.strip())[1:-1]]


def _told(path, raw):
    """What a passage tells somebody who only hears it: no pictures, and no sentence that
    does nothing but send them somewhere else."""
    if raw.lstrip().startswith("|"):
        return " | ".join(cells(raw)).strip()
    sentences = _SENTENCE.split(re.sub(r"\s+", " ", _PICTURE.sub("", re.sub(r"^\s*(?:[-*]|\d+\.) ", "", raw))).strip())
    kept = [s for s in sentences if not s.startswith("[") and not _ELSEWHERE.search(s) and not ("/playing/" in path and _TO_SECRETS.search(s))]
    return "" if kept and kept[0].startswith("*Beyond the vision") else _plain(" ".join(kept))


_PROPOSAL = re.compile(r"\*\*Proposals?\b")
_ALL_PROPOSAL = re.compile(r"\*\*All of (?:this page|them) (?:is|are) (?:a )?proposals?|Everything in this section is a \*\*Proposal")


def _document(path, text, found):
    facts = found["facts"]
    me = f"file:{path}"
    if path == WHOLE_BOOK:
        part = ""
        for number, line in enumerate(text.split("\n"), 1):
            if line.startswith("# "):
                part = line[2:].strip()
            page = re.search(r"\]\(([^)]+\.md)\)", line)
            if page:
                facts.append((f"file:docs/book/src/{page[1]}", "part", part, number))
        return
    if path == "VISION.md":
        facts.append((me, "part", VISION, 1))
    elif not path.startswith("docs/"):
        facts.append((me, "part", _name(path).capitalize(), 1))
    for match in re.finditer(r"\]\(([^)\s:#]+)(?:#[^)]*)?\)", text):
        target = os.path.normpath(Path(path).parent / match[1])
        found["paths"].setdefault(target, text.count("\n", 0, match.start()) + 1)
    # A proposal is said of one passage, of a section, or of the page. The page that opens
    # a part of the book speaks for all of it.
    section, section_proposal, taken, seen = None, False, defaultdict(int), False
    block, began, code = [], 0, False
    in_table = False

    def finish():
        nonlocal block, section_proposal, seen, in_table
        raw = "\n".join(block)
        block = []
        words = _plain(raw)
        form = "" if not raw.startswith("|") else "row" if in_table else "head"
        in_table = bool(form)
        if not section or not re.search(r"[A-Za-z]{2}", words) or set(words) <= set("-|: "):
            return
        passage = f"passage:{path}:{began}"
        facts.extend([(passage, "a", "n:Passage", began), (passage, "words", words, began), (passage, "in", "@" + section, began)])
        if path.startswith("docs/book/src/"):
            told = _told(path, raw)
            form = form if told.strip("| ") or form == "head" else "silent"
            if form:
                facts.append((passage, "form", form, began))
            if told != words and form != "silent":
                facts.append((passage, "tells", told, began))
        if _ALL_PROPOSAL.search(raw):
            if "section" in _ALL_PROPOSAL.search(raw)[0]:
                section_proposal = True
                facts.append((section, "standing", "proposal", began))
            elif not seen:
                seen = True
                facts.append((me, "standing", "proposal", began))
        elif _PROPOSAL.search(raw) and not section_proposal:
            facts.append((passage, "standing", "proposal", began))

    in_facts = False
    for number, line in enumerate(text.split("\n") + [""], 1):
        if line.startswith("```"):
            finish()
            code = not code
            continue
        if code:
            continue
        heading = re.match(r"(#+) (.+)", line)
        if heading:
            finish()
            in_facts = False
            name = slug(_plain(heading[2]))
            taken[name] += 1
            section = f"section:{path}#{name}" + (f"-{taken[name] - 1}" if taken[name] > 1 else "")
            section_proposal = False
            facts.extend([(section, "a", "code:Section", number), (section, "heading", _plain(heading[2]), number),
                          (section, "headingDepth", len(heading[1]), number), (section, "inDocument", "@" + me, number)])
            if path == "VISION.md" and "Open" in heading[2]:
                facts.append((section, "standing", "open question", number))
            continue
        # A list item and a row of a table say something of their own.
        if not line.strip() or re.match(r"\s*([-*]|\d+\.) |\|", line):
            finish()
        if not line.strip():
            continue
        if not block:
            began = number
        block.append(line)
        if path == SAVE_FACTS:
            in_facts = in_facts or line.startswith("Facts in use")
            if in_facts:
                for name in re.findall(r"`([a-z]+(?:_[a-z]+)*_?)`", line):
                    if "_" in name:
                        facts.append((f"fact:{name}", "a", "n:SaveFact", number))
        if path == "docs/book/src/making/map.md" and line.startswith("|"):
            cells = [_plain(cell) for cell in re.split(r"(?<!\\)\|", line)[1:-1]]
            if len(cells) == 3 and re.search(r"\d", cells[1]):
                place = f"place:{slug(cells[0])}"
                facts.extend([(place, "a", "n:Place", number), (place, "label", cells[0], number),
                              (place, "position", cells[1], number), (place, "feature", cells[2], number)])
    if path == "docs/book/src/secrets/places.md":
        for subject, predicate, value, number in list(facts):
            if predicate == "heading" and (subject, "headingDepth", 2, number) in facts:
                place = f"place:{slug(value)}"
                facts.extend([(place, "a", "n:Place", number), (place, "label", value, number)])


# --- Everything together ------------------------------------------------------------------


def link(files, read):
    """The facts of the whole project as (subject, predicate, object, place).

    `files` are all paths, `read` is what `read_file` found in those that were read.
    """
    there = set(files)
    facts = []
    for path in files:
        for subject, predicate, value, line in read.get(path, {}).get("facts", ()):
            facts.append((subject, predicate, value, f"{path}:{line}"))
    facts += _file_facts(files)
    kinds = {}
    for subject, predicate, value, _ in facts:
        if predicate == "a":
            kinds.setdefault(subject, value)
    facts += _figures(facts, kinds)
    facts = _pictures(facts, there)
    facts += _shown(facts, kinds)
    facts += _known_from(facts)
    facts += _words(facts)
    facts += _proposed(facts)
    kinds = {s: v for s, p, v, _ in facts if p == "a"}
    facts += _references(files, read, facts, kinds, there)
    facts += _mentions(facts, kinds)
    return _once(facts)


def _once(facts):
    """Each fact with its first place, in a fixed order."""
    first = {}
    for subject, predicate, value, place in facts:
        key = (subject, predicate, value if isinstance(value, str) else repr(value))
        path, _, line = place.rpartition(":")
        if key not in first or (path, int(line)) < first[key][1]:
            first[key] = ((subject, predicate, value, place), (path, int(line)))
    result = [fact for fact, _ in first.values()]
    # One thing has one name and one place: that of a page is worth less than that of data.
    return sorted(result, key=lambda fact: (fact[0], fact[1], str(fact[2])))


def _file_facts(files):
    facts = []
    for path in files:
        me, suffix, place = f"file:{path}", Path(path).suffix, f"{path}:1"
        if suffix == ".md":
            facts.append((me, "a", "code:Document", place))
        elif suffix in ASSETS:
            facts.append((me, "a", "n:" + ASSETS[suffix], place))
        elif re.match(r"tests/test_\w+\.(gd|py)$", path):
            facts += [(me, "a", "n:Test", place), (me, "language", LANGUAGES[suffix], place)]
        elif suffix in LANGUAGES:
            facts += [(me, "a", "code:CodeModule", place), (me, "language", LANGUAGES[suffix], place), (me, "repo", "nokomon", place)]
        else:
            facts.append((me, "a", "n:File", place))
        facts.append((me, "filePath", path, place))
    return facts


def _figures(facts, kinds):
    """Everybody who is drawn in art/pxl/characters: people, the player and the familiar."""
    found, notes = {}, {}
    for subject, predicate, value, place in facts:
        if not place.startswith(PEOPLE):
            continue
        name = subject.partition(":")[2]
        if predicate == "a" and value == "n:Composition" and name.endswith("_sheet") and not name.endswith("_walk_sheet"):
            found.setdefault(name.removesuffix("_sheet"), place)
        if predicate == "a" and value == "n:Sprite" and name.startswith(_name(place.rpartition(":")[0]) + "_"):
            found.setdefault(_name(place.rpartition(":")[0]), place)
        if predicate == "note" and subject.startswith("palette:"):
            notes.setdefault(name, (value, place))
    result = []
    for name in sorted(found):
        me, place = f"figure:{name}", found[name]
        kinds[me] = "n:Figure"
        result += [(me, "a", "n:Figure", place), (me, "label", name.replace("_", " "), place)]
        if name in notes:
            result.append((me, "note", *notes[name]))
    return result


def _pictures(facts, there):
    """Turns "this script makes these" into one fact for each picture."""
    result = []
    for fact in facts:
        subject, predicate, value, place = fact
        if predicate == "makes":
            pattern = re.compile(re.escape(value).replace(r"\*", "[^/]*").replace("familiar[^/]*", "familiar.*"))
            for path in sorted(there):
                if pattern.fullmatch(path):
                    result.append((f"file:{path}", "drawnBy", f"@{subject}", place))
                    motion = re.fullmatch(r"assets/gen/battle_motion/(\w+)\.png", path)
                    if motion:
                        result.append((f"file:{path}", "drawnBy", f"@file:art/pxl/creatures/{motion[1]}_poses.pxl", place))
                    figure = re.match(r"assets/gen/(player|familiar)\b", path) or re.match(r"assets/gen/(familiar)_", path)
                    if figure:
                        result.append((f"file:{path}", "drawnBy", f"@file:art/pxl/characters/{figure[1]}.pxl", place))
        elif predicate == "byHand":
            result.append((subject, "drawnByHand", value, place))
        else:
            result.append(fact)
    return result


def _shown(facts, kinds):
    """Whom a drawing or a picture shows, by its name: porter_down, item_bowler_hat, straw_boater_ringram."""
    whole = {"creature", "figure", "item", "adaptation", "spirit"}
    things = defaultdict(list)
    for subject in kinds:
        kind, _, name = subject.partition(":")
        if kind in whole:
            things[name].append(subject)
    result = []
    for subject, predicate, value, place in facts:
        if predicate != "a" or value not in ("n:Sprite", "n:Composition", "n:Variant", "n:Picture"):
            continue
        name = subject.partition(":")[2]
        words = (_name(name) if value == "n:Picture" else name).split("_")
        prefix = words[0] if words[0] in ("item", "skill", "portrait") else ""
        words = words[1:] if prefix else words
        if value == "n:Picture" and _name(name) == "battle":
            words = [Path(name).parent.name]
        shown = set()
        for length in range(len(words), 0, -1):
            for part, only in ((words[:length], None), (words[-length:], "creature")):
                for thing in things.get("_".join(part), ()):
                    kind = thing.partition(":")[0]
                    if only and kind != only or (kind == "adaptation") != (prefix == "skill"):
                        continue
                    if kind == "spirit" and "spirits" not in name and "spirit" not in words:
                        continue
                    shown.add(thing)
        result += [(subject, "shows", "@" + thing, place) for thing in shown]
    return result


def _known_from(facts):
    """The fact of the save from which on a player knows of something, where the data say so."""
    result = []
    of_decision = {}
    for subject, predicate, value, place in facts:
        kind, _, name = subject.partition(":")
        if predicate == "a" and value in ("n:Creature", "n:Spirit", "n:Adaptation", "n:Spawn"):
            before = {"creature": "journal_seen_", "spirit": "spirit_seen_", "adaptation": "adaptation_", "spawn": "befriended_"}
            fact = f"fact:{before[kind]}{name}"
            result += [(fact, "a", "n:SaveFact", place), (subject, "knownFrom", "@" + fact, place)]
        elif predicate == "fact":
            result.append((value[1:], "a", "n:SaveFact", place))
            if kind == "decision":
                result.append((subject, "knownFrom", value, place))
    return result


def _words(facts):
    """Each name that a player reads, and what it means. Two meanings are a hole."""
    result = []
    for subject, predicate, value, place in facts:
        if predicate == "label" and subject.partition(":")[0] in NAMED_ONCE:
            word = f"word:{slug(value)}"
            result += [(word, "a", "n:Word", place), (word, "label", value.lower(), place), (word, "means", "@" + subject, place)]
    return result


def _proposed(facts):
    """The page that opens a part of the book speaks for all pages of that part."""
    parts = {subject: value for subject, predicate, value, _ in facts if predicate == "part"}
    result = []
    for subject, predicate, value, place in facts:
        if predicate == "standing" and subject.endswith("/README.md"):
            result += [(page, predicate, value, place) for page, part in parts.items() if part == parts.get(subject)]
    return result


def _references(files, read, facts, kinds, there):
    folders = {parent.as_posix() for path in files for parent in Path(path).parents}
    classes = {value: subject for subject, predicate, value, _ in facts if predicate == "className"}
    things = defaultdict(list)
    for subject in kinds:
        kind, _, name = subject.partition(":")
        if kind in ("creature", "figure", "item", "move", "trait", "status", "spirit", "adaptation", "decision",
                    "encounter", "spawn", "recruitment", "temper", "affinity", "fact"):
            things[name].append(subject)
    for alike in things.values():
        if any(thing.startswith("creature:") for thing in alike):
            alike[:] = [thing for thing in alike if not thing.startswith("spawn:")]
    result = []
    for path in files:
        me, found = f"file:{path}", read.get(path, {})
        for named, line in found.get("paths", {}).items():
            place = f"{path}:{line}"
            if re.search(r"[%*]", named):
                # "assets/gen/%s.png" says nothing about any one picture.
                if not re.search(r"[a-z]{3}", re.sub(r"%[sd]", "", Path(named).stem)):
                    continue
                pattern = re.compile(re.sub(r"%[sd]|\\\*", "[^/]*", re.escape(named).replace(r"\%", "%")))
                fits = [file for file in files if pattern.fullmatch(file)]
                result += [(me, "uses", f"@file:{file}", place) for file in fits]
            elif named in there or (Path(named).suffix and named not in folders and _must_be_there(path, named)):
                result.append((me, "uses", f"@file:{named}", place))
        for word, line in found.get("words", {}).items():
            place = f"{path}:{line}"
            if word in classes and classes[word] != me:
                result.append((me, "uses", "@" + classes[word], place))
            result += [(me, "uses", "@" + thing, place) for thing in things.get(word, ())]
    return result


def _must_be_there(path, named):
    """Tests name files that are not there on purpose, and so do lists of what is left out.
    A file that is only called "x" stands for any file."""
    if len(Path(named).stem) == 1:
        return False
    if Path(path).suffix == ".md":
        return named.startswith(ROOTS)
    return not path.startswith(("tests/", "scripts/")) and named.startswith(("src/", "assets/", "art/", "workbench/"))


def _mentions(facts, kinds):
    """Which things of the game a passage of the book, a heading or a note speaks of."""
    named = mentioned(facts)
    return [
        (subject, "about", "@" + thing, place) for subject, predicate, value, place in facts
        if (predicate, subject.partition(":")[0]) in (("words", "passage"), ("heading", "section"))
        for thing in named(value)
    ]


def mentioned(facts):
    """A function that says which things of the game a text speaks of."""
    names = defaultdict(set)
    for subject, predicate, value, _ in facts:
        kind = subject.partition(":")[0]
        if predicate == "label" and kind in NAMED:
            names[value].add(subject)
    exact = sorted(names, key=lambda name: (-len(name), name))
    if not exact:
        return lambda text: set()
    # People have small letters in the middle of a sentence and a capital at its beginning.
    small = {name for name in exact if any(s.startswith("figure:") for s in names[name])}
    pattern = re.compile(r"\b(?:" + "|".join(
        (f"[{name[0]}{name[0].upper()}]" + re.escape(name[1:])) if name in small else re.escape(name) for name in exact
    ) + r")(?:s|es)?\b")
    by_word = {}
    for name in exact:
        for word in (name, name[0].upper() + name[1:]) if name in small else (name,):
            by_word[word] = by_word.get(word, set()) | names[name]

    def named(text):
        return {
            thing for match in set(pattern.findall(text))
            for thing in by_word.get(match) or by_word.get(match.removesuffix("s")) or by_word.get(match.removesuffix("es")) or ()
        }
    return named


# --- As RDF -------------------------------------------------------------------------------

_PUBLISHED = {"filePath", "repo", "language", "name", "definedIn", "heading", "headingDepth", "inDocument"}
_ESCAPES = str.maketrans({"\\": "\\\\", '"': '\\"', "\n": "\\n", "\r": "\\r", "\t": "\\t"})


@lru_cache(maxsize=None)
def iri(name):
    """The full address of a short name such as creature:mossling."""
    return BASE + _short(name)


@lru_cache(maxsize=None)
def predicate_iri(name):
    if name == "a":
        return RDF + "type"
    if name == "label":
        return RDFS + "label"
    if name == "note":
        return RDFS + "comment"
    return (CODE if name in _PUBLISHED else VOCABULARY) + name


@lru_cache(maxsize=None)
def _short(name):
    return quote(name, safe=":/#._-~+=@")


def _object(predicate, value):
    if predicate == "a":
        prefix, _, name = value.partition(":")
        return f"<{(CODE if prefix == 'code' else VOCABULARY) + name}>"
    if isinstance(value, str) and value.startswith("@"):
        return f"<{iri(value[1:])}>"
    if isinstance(value, bool):
        return f'"{str(value).lower()}"^^<{XSD}boolean>'
    if isinstance(value, int):
        return f'"{value}"^^<{XSD}integer>'
    if isinstance(value, float):
        return f'"{value}"^^<{XSD}decimal>'
    return '"' + value.translate(_ESCAPES) + '"'


def triples(facts):
    """The facts as sorted lines of N-Triples.

    `where` is the place at which a subject itself is said to be there. A fact that stands
    anywhere else has its own place in `at`, as "PREDICATE OBJECT path:line", or for a
    value "PREDICATE path:line".
    """
    home = {}
    for subject, predicate, _, place in facts:
        if predicate == "a":
            home.setdefault(subject, place)
    lines = set()
    for subject, place in home.items():
        lines.add(f'<{iri(subject)}> <{VOCABULARY}where> {_object("where", place)} .')
    for subject, predicate, value, place in facts:
        me = f"<{iri(subject)}>"
        lines.add(f"{me} <{predicate_iri(predicate)}> {_object(predicate, value)} .")
        if place != home.get(subject):
            other = f" {_short(value[1:])}" if isinstance(value, str) and value.startswith("@") else ""
            lines.add(f'{me} <{VOCABULARY}at> {_object("at", f"{predicate}{other} {place}")} .')
    return sorted(lines)
