#!/usr/bin/env python3
"""Write the tables and pictures of the book (docs/book/) from the data of the game.

    python3 scripts/build_book.py          # write what is out of date
    python3 scripts/build_book.py --check  # only name it, and fail

A page says where a table belongs with two comments, and only what is between them is
written here:

    <!-- table: affinities -->
    <!-- end of table -->

TABLES has the names. The pictures in docs/book/src/pictures/ are sprites of the game, each
pixel drawn as a square of whole pixels, so that they are sharp on GitHub as well. The two
creatures drawn by hand have none here: the pages show the files themselves.

It needs only Python. tests/test_book.py fails while anything is out of date.
"""
import json
from pathlib import Path
import re
import struct
import sys
import zlib

ROOT = Path(__file__).resolve().parents[1]
BOOK = ROOT / "docs/book"
SRC = BOOK / "src"
PICTURES = SRC / "pictures"
DATA = ROOT / "src/data"
BEGIN = re.compile(r"<!-- table: ([\w-]+) -->\n.*?<!-- end of table -->", re.DOTALL)


# --- The data ---------------------------------------------------------------

STRING = r'"(?:[^"\\]|\\.)*"'
TOKEN = re.compile(rf'\s*(&?{STRING}|[A-Za-z_]\w*|-?\d+(?:\.\d+)?(?:e-?\d+)?|[\[\](){{}}:,])')


class Resource(dict):
    """The fields of one .tres file; what a file leaves out has the default of its script."""

    def __getattr__(self, name):
        return self[name]


def enums(script):
    """Every enum of a script: the words, in the order of their numbers."""
    text = re.sub(r"^\s*##.*\n", "", (ROOT / script).read_text(), flags=re.MULTILINE)
    return {
        name: [word.strip() for word in words.split(",") if word.strip()]
        for name, words in re.findall(r"^enum (\w+) \{(.*?)\}", text, re.MULTILINE | re.DOTALL)
    }


def default_values(script):
    """What the exported fields of a script are when a file does not name them."""
    result = {}
    text = (ROOT / script).read_text()
    numbers = {word: i for words in enums(script).values() for i, word in enumerate(words)}
    for name, kind, value in re.findall(r"^@export[^\n]*?\bvar (\w+)(?:: ([^\n=]+?))? ?:?=? ?([^\n]*)$", text, re.MULTILINE):
        if "." in value and value.split(".")[-1] in numbers:
            result[name] = numbers[value.split(".")[-1]]
        elif value.startswith(('"', "&", "[", "{")) or re.match(r"-?\d|true|false", value):
            result[name] = read_value(value, {})
        else:
            result[name] = {"String": "", "StringName": ""}.get(kind.strip())
    return result


def read_value(text, known):
    """A value as Godot writes it into a .tres file."""
    tokens = TOKEN.findall(text)
    place = 0

    def take(expected=None):
        nonlocal place
        token = tokens[place]
        place += 1
        if expected and token != expected:
            raise ValueError(f"{expected} expected, not {token}: {text[:60]}")
        return token

    def several(end):
        found = []
        while tokens[place] != end:
            found.append(value())
            if tokens[place] in (",", ":"):
                take()
        take(end)
        return found

    def value():
        token = take()
        if token.startswith(('"', '&"')):
            return json.loads(token.lstrip("&"), strict=False)
        if token == "[":
            return several("]")
        if token == "{":
            flat = several("}")
            return dict(zip(flat[::2], flat[1::2]))
        if token in ("true", "false", "null"):
            return {"true": True, "false": False}.get(token)
        if re.match(r"-?\d", token):
            return float(token) if re.search(r"[.e]", token) else int(token)
        if tokens[place] == "[":  # the types of an Array or a Dictionary
            while take() != "]":
                pass
        take("(")
        inside = several(")")
        if token in ("ExtResource", "SubResource"):
            return known.get(inside[0])
        return inside[0] if token in ("Array", "Dictionary") and inside else inside

    return value()


def resource(path):
    """A .tres file, with the resources inside it. Files that it names stay paths."""
    text = path.read_text()
    known = {}
    parts = re.split(r"^\[(\w+)(.*)\]$", text, flags=re.MULTILINE)
    for kind, header, body in zip(parts[1::3], parts[2::3], parts[3::3]):
        about = dict(re.findall(r'(\w+)="([^"]*)"', header))
        if kind == "ext_resource":
            known[about["id"]] = about["path"].removeprefix("res://")
        elif kind in ("sub_resource", "resource"):
            fields = {}
            for name, value in re.findall(rf"^(\w+) = ((?:{STRING}|[^\"])*?)(?=\n\w+ = |\s*\Z)", body.strip(), re.MULTILINE | re.DOTALL):
                fields[name] = read_value(value, known)
            script = fields.pop("script", None)
            result = Resource((default_values(script) if script else {}) | fields)
            known[about.get("id")] = result
    return result


def folder(name):
    """Every resource of a folder of src/data by its ID, in the order of the file names."""
    found = [resource(path) for path in sorted((DATA / name).glob("*.tres"))]
    return {each.id: each for each in found}


affinities = folder("affinities")
creatures = folder("creatures")
moves = folder("moves")
traits = folder("traits")
statuses = folder("statuses")
items = folder("items")
skills = folder("adaptations")
spawns = folder("spawns")
encounters = folder("encounters")
decisions = folder("decisions")
spirits = folder("spirits")
points = json.loads((ROOT / "assets/gen/creature_points.json").read_text())["accessories"]


def constants(path, name):
    """A dictionary that a script holds as a constant."""
    return read_value(re.search(rf"^const {name}[^=]*= (\{{.*?^\}})", (ROOT / path).read_text(), re.MULTILINE | re.DOTALL)[1], {})


# In the order in which the familiar can learn them on the way through the game.
SKILL_ORDER = [mark.strip("_") for mark in re.findall(r'"_(\w+)": \w+_FACT', (ROOT / "src/game/familiar.gd").read_text())]
STARTING = constants("src/ui/inventory/inventory_screen.gd", "STARTING_QUANTITIES")
CONDITION = enums("src/data/recruitment_condition.gd")["Kind"]
COMES = enums("src/data/spawn_definition.gd")["Comes"]


# --- The tables -------------------------------------------------------------

def table(head, rows):
    lines = ["| " + " | ".join(head) + " |", "|" + " --- |" * len(head)]
    for row in rows:
        lines.append("| " + " | ".join(str(cell).replace("|", "\\|").replace("\n", " ") for cell in row) + " |")
    return "\n".join(lines)


def picture(name, words, page):
    """A picture of the book. `page` says how deep the page lies."""
    return f"![{words}]({page}pictures/{name}.png)"


def sentence(text):
    """With a capital, also when it begins with a link."""
    return re.sub(r"[a-z]", lambda first: first[0].upper(), text, count=1) if re.match(r"\[?[a-z]", text) else text


def anchor(heading):
    return re.sub(r"[^\w\- ]", "", heading.lower()).replace(" ", "-")


def in_order(resources):
    return sorted(resources.values(), key=lambda each: each.sort_order)


def affinity_table():
    return table(["Affinity", "Its techniques do double damage to", "It takes half from"], [
        [f"**{each.display_name}**", ", ".join(each.strong_against), ", ".join(each.resists)] for each in affinities.values()
    ])


def status_table():
    return table(["Status", "What it does", "After the battle"], [
        [f"**{each.display_name}**", each.description, "stays until it is healed" if each.lasts_after_battle else "gone"]
        for each in statuses.values()
    ])


def skill_table():
    missing = set(skills) ^ set(SKILL_ORDER)
    if missing:
        sys.exit(f"src/game/familiar.gd and src/data/adaptations/ do not agree about {', '.join(sorted(missing))}")
    return table(["", "Skill", "In the words of the game"], [
        [picture(f"skill_{each}", f"The familiar with the mark of {skills[each].display_name}", "../"),
         f"**{skills[each].display_name}**", sentence(skills[each].description)] for each in SKILL_ORDER
    ])


def worn_at(item):
    return f" Worn on the {points[item.id]['point']}." if item.id in points else ""


def item_rows(chosen, amount):
    order = sorted(chosen, key=lambda item: (item.category, item.sort_order))
    return [
        [picture(f"item_{item.id}", item.display_name, "../"), f"**{item.display_name}**"]
        + ([STARTING[item.id]] if amount else []) + [item.description + worn_at(item)]
        for item in order
    ]


def satchel_table():
    return table(["", "Item", "How many", "What the game says"], item_rows([items[each] for each in STARTING], True))


def found_table():
    return table(["", "Item", "What the game says"], item_rows([item for item in items.values() if item.id not in STARTING], False))


def learned_by(move):
    who = [
        f"{creature.species_name}{'' if creature.learnset[move.id] == 1 else ' (' + str(creature.learnset[move.id]) + ')'}"
        for creature in creatures.values() if move.id in creature.learnset
    ]
    return ", ".join(who)


def technique_table():
    order = sorted((move for move in moves.values() if not move.is_instinct), key=lambda move: (move.affinity, move.power))
    return table(["Technique", "Affinity", "Power", "What it does", "Who learns it"], [
        [f"**{move.display_name}**", move.affinity, move.power, move.description, learned_by(move)] for move in order
    ])


def instinct_table():
    order = sorted((move for move in moves.values() if move.is_instinct), key=lambda move: move.display_name)
    return table(["Instinct", "Affinity", "What it does", "Who learns it"], [
        [f"**{move.display_name}**", move.affinity, move.description, learned_by(move)] for move in order
    ])


def trait_table():
    return table(["Trait", "What it does", "Who has it"], [
        [f"**{each.display_name}**", each.description,
         ", ".join(creature.species_name for creature in creatures.values() if creature.trait_id == each.id)]
        for each in sorted(traits.values(), key=lambda each: each.display_name)
    ])


def affinity_of(creature):
    return " and ".join(filter(None, (creature.affinity, creature.secondary_affinity)))


def creature_table():
    return table(["Creature", "Affinity", "Behavior", "How it becomes a friend"], [
        [f"[{creature.species_name}](#{anchor(creature.species_name)})", affinity_of(creature), creature.behavior, friendship(creature)]
        for creature in creatures.values()
    ])


def young_form(creature):
    return next((other for other in creatures.values() if other.evolves_to == creature.id), None)


def friendship(creature):
    """How it is won over, from its condition. What takes more words has a page of its own."""
    condition = creature.recruitment and resource(ROOT / creature.recruitment)
    young = young_form(creature)
    if not condition:
        if young:
            return f"grows out of {young.species_name} at level {young.evolution_level}; no food wins it over"
        return "the first friend; it is there from the beginning" if creature.id == FIRST else "it does not join anybody"
    kind = CONDITION[condition.kind]
    if kind == "TREAT":
        words = "takes a treat at any time"
    elif kind == "CALM_THEN_TREAT":
        words = f"takes a treat once it is tired, at {round(condition.calm_hp * 100)} % of its health or less"
    else:
        words = WON_OVER[condition.id]
    if creature.observation:
        words += f", or {WON_OVER[resource(ROOT / creature.observation).id]}"
    return words


FIRST = re.search(r'session\.party\.append\(.*?&"(\w+)"', (ROOT / "src/main/main.gd").read_text())[1]
# Whoever is watched or helped: what to do in one line, and where the reasons stand.
WON_OVER = {
    "clear_the_pool": "clear its [choked pool](../making/progress.md) by standing still at each snag",
    "come_back": "[keep it company](../making/tarrier.md) on more than one evening",
    "keep_the_cold": "[shut the door and stand still](../making/icehouse.md)",
    "let_it_through": "[open the lime](../making/hodmadross.md), let it drink twice, then ask it",
    "walk_ahead": "[read three signs, then walk ahead of it](../making/drovewyrm.md)",
    "watch_quietly": "[stand still among the ferns](../making/progress.md) once the familiar glows",
    "watch_the_nest": "[stand still by its nest](../making/farm-creatures.md) until it comes back",
}


def lives(creature):
    """Where it can be met, from the spawns."""
    found = {}
    for spawn in spawns.values():
        if spawn.creature == creature.id:
            where = spawn.whereabouts or PLACES.get(spawn.id)
            if not where:
                sys.exit(f"{spawn.id} has no whereabouts: write some into PLACES in scripts/build_book.py")
            where += {"ALWAYS": "", "AT_NIGHT": ", only at night", "IN_THE_RAIN": ", only in the rain"}[COMES[spawn.comes]]
            # Whoever comes after the first one in the same place is a little stronger.
            found.setdefault(where, []).extend((spawn.lowest_level, spawn.highest_level))
    words = [
        f"{where} (level {min(levels)}{f' to {max(levels)}' if max(levels) > min(levels) else ''})" for where, levels in found.items()
    ]
    return sentence("; ".join(words)) if words else PLACES[creature.id]


# For spawns that have no words about their place, because no hint speaks of them.
PLACES = {
    "ampust": "With you from the start",
    "antlermoth": "In the Hollow, before the spring (level 13)",
    "brackenewt": "in the pool in east Fernwood",
    "drovewyrm": "at the lower path in south Fernwood",
    "galewit": "on the plough at the farms",
    "kilnvole_night": "at the entrance of the Hollow",
    "levinback": "by the rails at the farms, east of the crossing",
    "mirewarden": "At the pool in Fernwood when it is full (level 8 to 10)",
    "mossbarrow_rain": "on the lower path south of the pool",
    "ringram": "at the mushroom ring at the farms",
}


# As CreatureDefinition.gained() and FieldJournal.growth_words() have them.
GROWTHS = ["hp_growth", "attack_growth", "defense_growth", "speed_growth"]
EVEN_GROWTH = [20, 10, 10, 10]
GROWTH_WORDS = ["hardy", "strong", "sturdy", "quick"]


def gained(growths, level):
    result = [value * level // 10 for value in growths]
    order = sorted(range(len(growths)), key=lambda index: (-(growths[index] * level % 10), index))
    for index in order[:max(0, sum(growths) * level // 10 - sum(result))]:
        result[index] += 1
    return result


def growth_words(creature):
    growth = [creature[field] for field in GROWTHS]
    leaning = [(value - even) * 10.0 / even for value, even in zip(growth, EVEN_GROWTH)]
    most, least = max(leaning), min(leaning)
    if most - least < 1.0:
        return "It grows evenly."
    more = [word for word, lean in zip(GROWTH_WORDS, leaning) if lean == most]
    less = [word for word, lean in zip(GROWTH_WORDS, leaning) if lean == least and lean != most]
    return f"It grows {' and '.join(more)} rather than {' and '.join(less)}."


def statistics_at(creature, level):
    bases = [creature.base_max_hp, creature.attack, creature.defense, creature.speed]
    values = [base + part for base, part in zip(bases, gained([creature[field] for field in GROWTHS], level))]
    return "health {}, attack {}, defense {}, speed {}".format(*values)


def creature_pages():
    parts = []
    for creature in creatures.values():
        name = creature.species_name
        if creature.battle_texture.startswith("assets/creatures/"):
            shown = f"![{name}](../../../../{creature.battle_texture})"
        else:
            shown = picture(creature.id, name, "../")
        trait = traits[creature.trait_id]
        levels = {}
        for move, level in creature.learnset.items():
            levels.setdefault(level, []).append(moves[move].display_name)
        rows = [
            ["Affinity", affinity_of(creature)],
            ["Where", lives(creature)],
            ["How it lives", creature.habits],
            ["What it eats", creature.diet],
            ["Friendship", sentence(friendship(creature))],
        ]
        if creature.evolves_to:
            other = creatures[creature.evolves_to].species_name
            rows.append(["Grows into", f"[{other}](#{anchor(other)}) at level {creature.evolution_level}"])
        if young_form(creature):
            other = young_form(creature).species_name
            rows.append(["Grows out of", f"[{other}](#{anchor(other)})"])
        rows += [
            ["At level 1", statistics_at(creature, 1)],
            ["Grows", "{} In ten levels: health {}, attack {}, defense {}, speed {}.".format(
                growth_words(creature), *(creature[field] for field in GROWTHS))],
            ["Trait", f"**{trait.display_name}.** {trait.description}"],
            ["Learns", "; ".join(f"level {level}: {', '.join(names)}" for level, names in sorted(levels.items()))],
        ]
        if creature.adaptation_id:
            rows.append(["Teaches the familiar", skills[creature.adaptation_id].display_name])
        parts.append(f"## {name}\n\n{shown}\n\n*{creature.species_text}*\n\n{table(['', ''], rows)}")
    return "\n\n".join(parts)


def decision_table():
    return table(["What", "Made for", "What came of it", "What it cost"], [
        [f"**{each.title}**", each.made_for, each.outcome, sentence(each.price)] for each in in_order(decisions)
    ])


def spirit_table():
    return table(["", "Who", "Where and when", "What the journal says", "Added by a later decision"], [
        [picture(f"spirit_{each.id}", each.title, "../"), f"**{each.title}**", each.whereabouts, each.story,
         " / ".join((each.after_words or {}).values())] for each in in_order(spirits)
    ])


def party(id):
    each = encounters[id]
    of = lambda members: ", ".join(
        f"{member.given_name + ', a ' if member.get('given_name') else ''}{creatures[member.species].species_name} (level {member.level})"
        for member in members
    )
    extra = each.get("against_full_party")
    return of(each.creatures) + (f"; against six also {of(extra)}" if extra else "")


def encounter_table():
    missing = set(encounters) ^ set(BATTLES)
    if missing:
        sys.exit(f"name this battle in BATTLES in scripts/build_book.py: {', '.join(missing)}")
    return table(["Battle", "Who is sent out"], [[words, party(id)] for id, words in BATTLES.items()])


BATTLES = {
    "corin_vale": "**Corin Vale**, where the path leaves the town",
    "hollow_guardian": "**Antlermoth**, in the Hollow",
    "corin_through": "**Corin again**, when the old path is open",
    "corin_around": "**Corin again**, when the herd is led around",
    "corin_lane": "**Corin again**, when there is a lane",
}

TABLES = {
    "affinities": affinity_table,
    "statuses": status_table,
    "skills": skill_table,
    "satchel": satchel_table,
    "found-items": found_table,
    "techniques": technique_table,
    "instincts": instinct_table,
    "traits": trait_table,
    "creatures": creature_table,
    "creature-pages": creature_pages,
    "decisions": decision_table,
    "spirits": spirit_table,
    "encounters": encounter_table,
}


def with_tables(text):
    """The page with its tables written anew."""
    return BEGIN.sub(lambda match: f"<!-- table: {match[1]} -->\n\n{TABLES[match[1]]()}\n\n<!-- end of table -->", text)


# --- The pictures -----------------------------------------------------------

def read_png(data):
    """Width, height and the rows of an RGBA picture with 8 bits."""
    width, height, *kind = struct.unpack(">IIBBBBB", data[16:29])
    if kind != [8, 6, 0, 0, 0]:
        raise ValueError("only RGBA pictures with 8 bits")
    packed, place = b"", 8
    while place < len(data):
        size, = struct.unpack(">I", data[place:place + 4])
        if data[place + 4:place + 8] == b"IDAT":
            packed += data[place + 8:place + 8 + size]
        place += 12 + size
    raw, stride = zlib.decompress(packed), width * 4
    rows, above = [], bytearray(stride)
    for y in range(height):
        kind, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for x in range(stride):
            left, up, corner = (line[x - 4], above[x], above[x - 4]) if x > 3 else (0, above[x], 0)
            if kind == 1:
                line[x] = line[x] + left & 255
            elif kind == 2:
                line[x] = line[x] + up & 255
            elif kind == 3:
                line[x] = line[x] + (left + up) // 2 & 255
            elif kind == 4:
                guess = left + up - corner
                line[x] = line[x] + min((left, up, corner), key=lambda near: abs(guess - near)) & 255
        rows.append(bytes(line))
        above = line
    return width, height, rows


def write_png(width, height, rows):
    chunks = (
        (b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)),
        (b"IDAT", zlib.compress(b"".join(b"\0" + row for row in rows), 9)), (b"IEND", b""),
    )
    return b"\x89PNG\r\n\x1a\n" + b"".join(
        struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data)) for kind, data in chunks
    )


def drawn(times, *layers, part=None):
    """Sprites laid over each other, each pixel `times` as wide and high; `part` is x, y, width, height."""
    width, height, rows = 0, 0, []
    for layer in layers:
        width, height, above = read_png((ROOT / layer).read_bytes())
        if part:
            x, y, width, height = map(int, part)
            above = [row[x * 4:(x + width) * 4] for row in above[y:y + height]]
        if not rows:
            rows = above
            continue
        for y, row in enumerate(above):
            line = bytearray(rows[y])
            for x in range(3, width * 4, 4):
                if row[x] == 255:
                    line[x - 3:x + 1] = row[x - 3:x + 1]
                elif row[x]:
                    raise ValueError(f"{layer} is half clear")
            rows[y] = bytes(line)
    large = []
    for row in rows:
        line = b"".join(row[x:x + 4] * times for x in range(0, width * 4, 4))
        large += [line] * times
    return width * times, height * times, large


def pictures():
    """Every picture that the script makes: its path, and how."""
    for creature in creatures.values():
        if not creature.battle_texture.startswith("assets/creatures/"):
            yield PICTURES / f"{creature.id}.png", (4, creature.battle_texture), {}
    for item in items:
        yield PICTURES / f"item_{item}.png", (2, f"assets/gen/item_{item}.png"), {}
    for skill in SKILL_ORDER:
        layers = "assets/gen/familiar_portrait.png", f"assets/gen/familiar/portrait_mark_{skill}.png"
        yield PICTURES / f"skill_{skill}.png", (2, *layers), {}
    for spirit in spirits.values():
        yield PICTURES / f"spirit_{spirit.id}.png", (2, spirit.picture.atlas), {"part": spirit.picture.region}
    for who in ("familiar", "corin", "doctor", "milliner", "mill_keeper"):
        yield PICTURES / f"portrait_{who}.png", (2, f"assets/gen/{who}_portrait.png"), {}
    yield BOOK / "theme/favicon.png", (1, "assets/gen/familiar_portrait.png"), {}


# --- What is out of date ----------------------------------------------------

def out_of_date(write=False):
    """The files that are not as the data says, by their path in the repository."""
    late = []
    for page in sorted(SRC.rglob("*.md")):
        text = page.read_text()
        now = with_tables(text)
        if now != text:
            late.append(page)
            if write:
                page.write_text(now)
    made = set()
    for path, what, how in pictures():
        made.add(path)
        now = drawn(*what, **how)
        # Two versions of zlib pack the same picture differently, so the pixels count.
        if not path.exists() or read_png(path.read_bytes()) != now:
            late.append(path)
            if write:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(write_png(*now))
    for path in sorted(PICTURES.glob("*.png")):
        if path not in made:
            late.append(path)
            if write:
                path.unlink()
    return [path.relative_to(ROOT).as_posix() for path in late]


if __name__ == "__main__":
    only_check = sys.argv[1:] == ["--check"]
    if sys.argv[1:] and not only_check:
        sys.exit(__doc__)
    late = out_of_date(write=not only_check)
    for path in late:
        print("out of date:" if only_check else "written:", path)
    sys.exit(1 if only_check and late else 0)
