"""What players ask, and what the book answers, without giving anything away. See README.md.

    make(root)       everything that the game needs to answer by itself
    write(root)      puts it into assets/book/player_answers.json
    Answers(root)    answers from the pages as they are now
        .answer(words, save)     the words of the book, a hint first, or that it is not known
        .questions(save)         what may be asked with this save

The answers are pieces of the pages in docs/book/src. Which moment each piece needs comes from
the graph (facts.py) and from players.toml. The game (src/game/asking.gd) and the book on the web
(docs/book/theme/ask.js) search in the same way as Answers does; tests/asked.json holds them to it.
It needs only Python.
"""
from itertools import zip_longest
import json
import math
from pathlib import Path
import re
import tomllib

import facts as maker

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
FILE = "assets/book/player_answers.json"
BOOK = "docs/book/src/"
# So long may a piece be. The first one is the hint, and a hint is short.
SHORT = 170
# What a word is worth in the question, in the heading, and in the answer.
WORTH = (1.0, 0.7, 0.4)
# How much more it is worth to be asked for in nearly the same words.
CLOSE = 0.3
# Whoever asks where wants to hear where: these words decide between two that are as good.
KINDS = ("how", "where", "when", "why", "who", "what")
SAME_KIND = 0.15
# Below this the best answer is about something else, and nothing is said.
SURE = 0.6
NEVER = "never"
# The kinds of things that are a secret until the save knows them.
SECRET = ("creature", "spirit")


class Wrong(Exception):
    """players.toml does not fit the pages."""


# --- Moments ------------------------------------------------------------------------------


def both(*moments):
    """The moment at which all of these have come."""
    groups = list(dict.fromkeys(g.strip() for moment in moments for g in moment.split("&") if g.strip()))
    if NEVER in groups:
        return NEVER
    # What is true of one of the others anyway need not be said.
    parts = {group: set(group.split("|")) for group in groups}
    return "&".join(g for g in groups if not any(parts[other] < parts[g] for other in groups))


def has_come(moment, knows):
    """`knows` says for one part, such as "water_goes_to=town", whether it is so."""
    return all(any(knows(part) for part in group.split("|")) for group in moment.split("&")) if moment else True


class Save:
    """What a save knows. It takes a save of the game as a file or as it was read, the state that
    the live workshop has from the game, or nothing for a new game."""

    def __init__(self, save=None):
        if isinstance(save, (str, Path)):
            save = json.loads(Path(save).read_text(encoding="utf-8"))
        save = save or {}
        friends = (save.get("party") or []) + (save.get("sanctuary") or [])
        self.facts = {"journal_seen_ampust": "friends", "journal_friend_ampust": True, "journal_watched_ampust": True}
        for friend in friends:
            for part in ("seen", "friend"):
                self.facts[f"journal_{part}_{friend['species']}"] = True
        self.facts |= (save.get("world") or {}).get("facts") or {}
        self.items = {entry["item"] for entry in save.get("inventory") or [] if entry.get("quantity", 1) > 0}
        self.moves = {move for friend in friends for move in friend.get("known_moves") or []}

    def knows(self, part):
        kind, _, name = part.partition(":")
        if name:
            return name in {"item": self.items, "move": self.moves}[kind]
        name, _, least = part.partition(">=")
        if least:
            value = self.facts.get(name, 0)
            return isinstance(value, (int, float)) and value >= int(least)
        name, _, wanted = part.partition("=")
        if wanted:
            value = self.facts.get(name, "")
            return (str(value).lower() if isinstance(value, bool) else str(value)) == wanted
        return bool(self.facts.get(name))

    def has_come(self, moment):
        return has_come(moment, self.knows)


# --- From the graph to the pieces ---------------------------------------------------------


def _files(root):
    """The part of the project that says anything about these answers."""
    for name in maker.project_files(root):
        if (name.startswith("src/data/") and name.endswith(".tres")) or name == maker.WHOLE_BOOK \
                or re.match(BOOK + r"(playing|secrets)/\w[\w-]*\.md$", name):
            yield name


def graph(root=ROOT):
    names = list(_files(root))
    return maker.link(names, {name: maker.read_file(name, (Path(root) / name).read_text(encoding="utf-8")) for name in names})


class _Pages:
    """The passages of the pages, and from when on each part of them may be told."""

    def __init__(self, found, rules):
        self.rules = rules
        self.sections, self.titles, self.known, self.labels, self.values = {}, {}, {}, {}, {}
        passages, page_titles = {}, {}
        for subject, predicate, value, place in found:
            kind = subject.partition(":")[0]
            if kind == "passage" and predicate in ("words", "tells", "form", "in"):
                passages.setdefault(subject, {})[predicate] = value
            elif kind == "section" and predicate == "heading":
                address = subject.partition(":")[2].removeprefix(BOOK)
                self.titles[address] = value
                self.sections[address] = []
                line = int(place.rpartition(":")[2])
                page = address.partition("#")[0]
                if page not in page_titles or line < page_titles[page][0]:
                    page_titles[page] = (line, value)
            elif predicate == "knownFrom":
                self.known[subject] = value.removeprefix("@fact:")
            elif predicate == "label" and kind in ("creature", "spirit", "adaptation", "item", "move", "decision"):
                self.labels.setdefault(value, []).append(subject)
            elif predicate in ("value", "made_for"):
                self.values.setdefault(subject, {})[predicate] = str(value)
        self.pages = {page: title for page, (_, title) in page_titles.items()}
        for subject, passage in sorted(passages.items(), key=lambda entry: int(entry[0].rpartition(":")[2])):
            address = passage["in"].removeprefix("@section:").removeprefix(BOOK)
            if address in self.sections and passage.get("form") != "silent":
                self.sections[address].append((passage.get("form", ""), passage.get("tells", passage["words"])))
        # Skills are called like ordinary words, and people are no secret.
        self.mentioned = maker.mentioned([f for f in found if f[1] == "label" and f[0].partition(":")[0] in SECRET])
        self.skills = {label: self.known[thing] for label, things in self.labels.items() for thing in things if thing.startswith("adaptation:")}
        self.names = [(re.compile(name), moment) for name, moment in rules["names"].items()]
        self.used = set()

    def title(self, address):
        page = self.pages[address.partition("#")[0]]
        return page if self.titles[address] == page else f"{page}: {self.titles[address]}"

    def moment_of_names(self, text):
        """When whoever is named here is known."""
        moments = [self.known[thing] for thing in sorted(self.mentioned(text))]
        moments += [moment for name, moment in self.names if name.search(text)]
        for skill, moment in self.skills.items():
            # Not at the beginning of a sentence, where "Move" may be any move.
            if re.search(rf"(?:^{skill}\.? *$|[\w,;)] {skill}\b)", text):
                moments.append(moment)
        return both(*moments)

    def moment_of_row(self, first, second=""):
        """When the thing is known that a row or a line of a list is about."""
        things = self.labels.get(first, [])
        if len(things) > 1:
            things = [t for t in things if self.values.get(t, {}).get("made_for") == second] or things
        if len(things) != 1:
            return NEVER
        kind, _, name = things[0].partition(":")
        if kind in ("item", "move"):
            return things[0]
        value = self.values.get(things[0], {}).get("value")
        return self.known[things[0]] + (f"={value}" if value else "")

    def pieces(self, address, creature="", rows=None, lead=""):
        """[(first words, moment, text, does it go on in the same paragraph), ...] of a section."""
        if address not in self.sections:
            raise Wrong(f"there is no {address} in the book")
        is_secret = address.startswith("secrets/")
        rule = self.rules["parts"].get(address)
        if is_secret and not creature and rule is None:
            # Nobody has said when, so nobody is told.
            return []
        rule = {"when": ""} | (rule or {})
        result, heads = [], []
        for form, text in self.sections[address]:
            if form == "head":
                heads = _cells(text)
                continue
            cells = _cells(text) if form == "row" else []
            columns = [(head, cell) for head, cell in zip_longest(heads, cells, fillvalue="") if cell]
            first = columns[0][1] if columns else text
            if creature:
                key = first if form == "row" else "*"
                if rows is not None and key not in rows:
                    continue
                when = self.rules["creature"].get(key, NEVER).replace("{id}", creature)
                if when == "row":
                    when = self.moment_of_row(columns[1][1])
            else:
                when = rule["when"]
                for begins, own in rule.get("rows", {}).items():
                    if first == begins or not cells and text.startswith(begins):
                        when = own
                        self.used.add((address, begins))
                if cells and rule.get("each"):
                    when = "row"
                if when == "row":
                    when = self.moment_of_row(*[cell for _, cell in columns[:2]]) if cells else self.moment_of_row(text.partition(":")[0])
            if when == NEVER:
                continue
            if text.endswith(":"):
                # What it announces may be a secret, or stand elsewhere.
                text = text[:-1] + "."
            for moment, words in self._told(rule, columns, text):
                moment = both(when, moment)
                if moment == NEVER:
                    continue
                goes_on = False
                for part, names in self._cut(words, lead):
                    result.append((first, both(moment, names), part, goes_on))
                    goes_on = True
        return result

    def _told(self, rule, columns, text):
        """What a passage says, as [(moment, words)]: more than one where the columns of a table have their own."""
        if not columns:
            return [("", text)]
        own = rule.get("columns", {})
        self.used.update((id(own), head) for head, _ in columns)
        (_, first), *others = columns
        apart = [(own[head], f"{first}. {head}: {cell}") for head, cell in others if head in own]
        others = [(head, cell) for head, cell in others if head not in own]
        if apart and not others:
            return apart
        if len(others) == 1 and not apart:
            head, cell = others[0]
            said = f"{first}: {cell}"
        else:
            said = " ".join([f"{first}."] + [f"{head}: {cell}{'' if cell[-1:] in '.!?' else '.'}" if head else cell for head, cell in others])
        return [("", said)] + apart

    def _cut(self, words, lead):
        """Short pieces, so that one sentence can be told while the next is still a secret."""
        cut = []
        for sentence in re.split(r"(?<=[.!?])\s+(?=[\"“]?[A-Z])", words):
            names = self.moment_of_names(sentence)
            begins = lead and sentence.startswith(lead)
            if cut and cut[-1][1] == names and not begins and len(cut[-1][0]) + len(sentence) < SHORT:
                cut[-1] = (cut[-1][0] + " " + sentence, names)
            else:
                cut.append((sentence, names))
        return cut


def make(root=ROOT, found=None):
    """The questions with their answers, as the game reads them."""
    rules = tomllib.loads((HERE / "players.toml").read_text(encoding="utf-8"))
    pages = _Pages(found or graph(root), rules)
    pieces, numbers, asks, addresses, moments, ways = [], {}, [], [], [""], []

    def place(entries, entry):
        """Its number; whatever comes often stands in the file once."""
        if entry not in entries:
            entries.append(entry)
        return entries.index(entry)

    def number(told):
        numbers_of = []
        for _, moment, text, goes_on in told:
            piece = (moment, text, goes_on)
            if piece not in numbers:
                numbers[piece] = len(pieces)
                pieces.append([place(moments, moment), text] + ([1] if goes_on else []))
            numbers_of.append(numbers[piece])
        return numbers_of

    def hint_of(rule):
        """An open piece of another section, for whoever asks too early."""
        if "hint" not in rule:
            return -1
        address, _, begins = rule["hint"].partition(" > ")
        for piece in pages.pieces(address):
            if not piece[1] and piece[2].startswith(begins):
                return number([piece])[0]
        raise Wrong(f"{rule['hint']} has nothing that may be told at any time")

    def add(rule, address, told, name=""):
        if not told:
            return
        entry = {"way": place(ways, [rule["ask"], rule.get("also", ""), int(rule.get("whole", False)), rule.get("fits", []), hint_of(rule)]), "at": place(addresses, address), "tell": number(told)}
        if name:
            entry["name"] = name
        if rule.get("goal"):
            entry["goal"] = 1
        moment = pages.moment_of_names(rule["ask"].replace("{name}", name))
        if moment:
            entry["when"] = place(moments, moment)
        asks.append(entry)

    for rule in rules["ask"]:
        lead = rule.get("lead", "")
        told = pages.pieces(rule["at"], lead=lead)
        if lead:
            begins = [i for i, piece in enumerate(told) if piece[2].startswith(lead)]
            if begins:
                first, last = begins[0], begins[0] + 1
                while last < len(told) and told[last][3]:
                    last += 1
                told = told[first:last] + told[:first] + told[last:]
        add(rule, rule["at"], told)
    for rule in rules["row"]:
        rows = {}
        for form, text in pages.sections.get(rule["at"], ()):
            if form == "row":
                name = next(cell.strip() for cell in text.split("|") if cell.strip())
                rows[name] = [piece for piece in pages.pieces(rule["at"]) if piece[0] == name]
        for name, told in rows.items():
            add(rule, rule["at"], told, name)
    page = rules["creature"]["page"]
    for label, things in sorted(pages.labels.items()):
        address = f"{page}#{maker.slug(label)}"
        if not things[0].startswith("creature:") or address not in pages.sections:
            continue
        creature = things[0].partition(":")[2]
        for rule in rules["creature"]["ask"]:
            add(rule, address, pages.pieces(address, creature, rule["rows"]), label)
    # The name of a page may be a secret, too.
    titles = [[address, pages.title(address), place(moments, pages.moment_of_names(pages.title(address)))] for address in addresses]
    little = sorted(set(map(stem, rules["words"]["little"].split())))
    same = {}
    for line in rules["words"]["same"]:
        first, *others = line.split()
        same |= {stem(other): stem(first) for other in others}
    return {
        "say": rules["say"], "sure": SURE, "close": CLOSE, "kinds": list(KINDS), "same_kind": SAME_KIND, "worth": list(WORTH), "little": " ".join(little), "same": same,
        "pages": titles, "ways": ways, "moments": moments,
        "pieces": pieces, "asks": asks,
    }


def _cells(text):
    return [cell.strip() for cell in re.split(r" ?\| ?", text)]


def left_out(root=ROOT):
    """What nobody is ever told although it should be: sections without a moment, and rules
    whose words are on no page any more."""
    rules = tomllib.loads((HERE / "players.toml").read_text(encoding="utf-8"))
    pages = _Pages(graph(root), rules)
    page = rules["creature"]["page"]
    creatures = {f"{page}#{maker.slug(label)}" for label, things in pages.labels.items() if things[0].startswith("creature:")}
    problems = [f"{address}: say in players.toml from when on it may be told" for address in pages.sections
                if address.startswith("secrets/") and address not in rules["parts"] and address not in creatures]
    for address, rule in rules["parts"].items():
        if address not in pages.sections:
            problems.append(f"{address} is not in the book")
            continue
        pages.pieces(address)
        problems += [f"{address}: nothing begins with {begins!r}" for begins in rule.get("rows", {}) if (address, begins) not in pages.used]
        heads = {head.strip() for form, text in pages.sections[address] if form == "head" for head in text.split("|")}
        problems += [f"{address}: no column {head!r}" for head in rule.get("columns", {}) if head not in heads]
    for rule in rules["ask"]:
        lead = rule.get("lead")
        if lead and not any(piece[2].startswith(lead) for piece in pages.pieces(rule["at"], lead=lead)):
            problems.append(f"{rule['at']}: nothing begins with {lead!r}")
    return problems


def text_of(made):
    """One line for each question and each piece, so that two branches can be joined."""
    lines = []
    for key, value in made.items():
        if key in ("pages", "ways", "moments", "pieces", "asks"):
            inside = ",\n".join(json.dumps(entry, ensure_ascii=False, separators=(",", ":")) for entry in value)
            lines.append(f"{json.dumps(key)}:[\n{inside}\n]")
        else:
            lines.append(f"{json.dumps(key)}:{json.dumps(value, ensure_ascii=False, separators=(',', ':'))}")
    return "{\n" + ",\n".join(lines) + "\n}\n"


def write(root=ROOT):
    """True if the file was not as the book says."""
    file, text = Path(root) / FILE, text_of(make(root))
    if file.exists() and file.read_text(encoding="utf-8") == text:
        return False
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(text, encoding="utf-8", newline="\n")
    return True


# --- Answering ----------------------------------------------------------------------------


def stem(word):
    if len(word) > 4 and word.endswith("ies"):
        word = word[:-3] + "y"
    elif len(word) > 3 and word.endswith("s") and not word.endswith("ss"):
        word = word[:-1]
    if len(word) > 5 and word.endswith("ing"):
        word = word[:-3]
    elif len(word) > 4 and word.endswith("ed"):
        word = word[:-2]
    if len(word) > 3 and word.endswith("e"):
        word = word[:-1]
    if len(word) > 3 and word[-1] == word[-2]:
        word = word[:-1]
    return word


class Answers:
    """Everything that may be asked. `made` is what make() gives; without it the pages are read."""

    def __init__(self, root=ROOT, made=None):
        self.made = made or make(root)
        self.little = set(self.made["little"].split())
        self.weights, self.count, self.titles, self.names, self.kinds = [], {}, [], [], []
        for ask in self.made["asks"]:
            _, also, whole, *_ = self.made["ways"][ask["way"]]
            title, weights = self.title(ask), {}
            texts = (f"{title} {also}", self.made["pages"][ask["at"]][1], " ".join(self.made["pieces"][n][1] for n in ask["tell"]))
            for text, worth in zip(texts, self.made["worth"]):
                for word in self.words(text):
                    weights.setdefault(word, worth)
            self.weights.append(weights)
            self.titles.append(self.words(title))
            self.names.append(self.words(ask["name"]) if whole else [])
            self.kinds.append(self.kind(title))
            for word in weights:
                self.count[word] = self.count.get(word, 0) + 1

    def words(self, text):
        """What a text is about, each word once and as one of all that mean the same."""
        found = map(stem, re.findall(r"[a-z0-9]+", re.sub(r"['’]", "", text.lower())))
        return list(dict.fromkeys(self.made["same"].get(word, word) for word in found if word not in self.little))

    def title(self, ask):
        """The question itself."""
        return self.made["ways"][ask["way"]][0].replace("{name}", ask.get("name", ""))

    def kind(self, text):
        return next((word for word in re.findall("[a-z]+", text.lower()) if word in self.made["kinds"]), "")

    def search(self, text):
        """[(how sure, number of the question), ...], the best first. First come those that are
        sure enough, and of these the one that is asked in the most similar words."""
        asked = self.words(text)
        whole = sum(map(self.rare, asked))
        kind = self.kind(text)
        found = []
        for number, weights in enumerate(self.weights):
            if any(word not in asked for word in self.names[number]):
                continue
            sure = sum(self.rare(word) * weights[word] for word in asked if word in weights) / whole if whole else 0
            if sure > 0:
                title = self.titles[number]
                close = sum(self.rare(word) for word in title if word in asked) / max(1, sum(map(self.rare, title)))
                order = sure + self.made["close"] * close + (self.made["same_kind"] if kind and kind == self.kinds[number] else 0)
                found.append((sure < self.made["sure"], -round(order, 6), number, sure))
        return [(sure, number) for _, _, number, sure in sorted(found)]

    def rare(self, word):
        """A word that many questions have says little, and one that none has says most."""
        return math.log(1 + len(self.weights) / self.count.get(word, 1))

    def told(self, number, save):
        """The paragraphs that this save may hear."""
        ask, paragraphs = self.made["asks"][number], []
        if not save.has_come(self.made["moments"][ask.get("when", 0)]):
            return []
        for piece in ask["tell"]:
            moment, text, *goes_on = self.made["pieces"][piece]
            if save.has_come(self.made["moments"][moment]):
                # Whatever stood before it may still be a secret.
                paragraphs.append((text, bool(goes_on) and bool(paragraphs)))
        return paragraphs

    def of(self, number, save=None):
        """The answer to one of the questions."""
        save = save if isinstance(save, Save) else Save(save)
        ask = self.made["asks"][number]
        address, page, moment = self.made["pages"][ask["at"]]
        if not save.has_come(self.made["moments"][moment]):
            address, page = "", ""
        told = self.told(number, save)
        if not told:
            hint = self.made["ways"][ask["way"]][4]
            hint = self.made["pieces"][hint][1] if hint >= 0 else ""
            return {"known": "later", "question": "", "says": self.made["say"]["later"], "hint": hint, "more": [], "page": "", "address": ""}
        more = []
        for text, goes_on in told[1:]:
            if goes_on and more:
                more[-1] += " " + text
            else:
                more.append(text)
        return {"known": "yes", "question": self.title(ask), "says": "", "hint": told[0][0], "more": more, "page": page, "address": address}

    def answer(self, words, save=None):
        """What the book says to these words, for somebody with this save.

        "known" is "yes", "later" (there is an answer, but the save does not know enough) or "no".
        Say "hint" first, and "more" only if the player wants it. Nothing else may be added.
        """
        save = save if isinstance(save, Save) else Save(save)
        found = self.search(words)
        if not found or found[0][0] < self.made["sure"]:
            result = {"known": "no", "question": "", "says": self.made["say"]["unknown"], "hint": "", "more": [], "page": "", "address": ""}
        else:
            # Of those that fit as well as the first, rather one that may be told.
            told = [number for sure, number in found if sure >= found[0][0] and self.told(number, save)]
            result = self.of(told[0] if told else found[0][1], save)
        near = [number for _, number in found if self.told(number, save)]
        others = [self.title(self.made["asks"][number]) for number in near[:4]]
        return result | {"others": [ask for ask in others if ask != result["question"]][:3]}

    def questions(self, save=None):
        save = save if isinstance(save, Save) else Save(save)
        return [self.title(ask) for number, ask in enumerate(self.made["asks"]) if self.told(number, save)]
