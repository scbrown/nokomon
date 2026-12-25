"""What there is to know about the project, as a graph in Quipu. See README.md.

    build()          makes the graph, or only what has changed since the last time
    find(words)      the things and places that these words mean, best first
    ask(name, about) one of the ready questions of questions.toml
    holes()          what is missing or stands twice, by shapes.ttl
    pendant(folder)  one bundle that any agent can load
    try_pendant()    loads such a bundle into an empty store and asks it

`find` needs only Python. Everything else needs the program `quipu`. The store lies in
build/knowledge, which git leaves out, and is made from the project: never edit it.
"""
from collections import defaultdict
from contextlib import contextmanager
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import tomllib

import facts as maker

HERE = Path(__file__).resolve().parent
try:
    import fcntl
except ImportError:  # Windows. Two at once are rare there, and each can make its store anew.
    fcntl = None

ROOT = HERE.parents[1]
# The same project gives the same bytes, so no clock may get into the store.
WHEN = "2026-01-01T00:00:00Z"
# Up to so many changed lines the store is corrected, beyond that it is made anew.
FEW = 12000
PREFIXES = f"""PREFIX n: <{maker.VOCABULARY}>
PREFIX code: <{maker.CODE}>
PREFIX rdf: <{maker.RDF}>
PREFIX rdfs: <{maker.RDFS}>
"""


class Trouble(Exception):
    """Something that whoever asked can understand and put right."""


# --- Quipu --------------------------------------------------------------------------------


def quipu():
    program = os.environ.get("QUIPU") or shutil.which("quipu")
    if not program:
        raise Trouble("the program quipu is missing: https://github.com/scbrown/quipu (or set QUIPU to its path)")
    return program


def _words_of_the_check():
    """The vocabulary in which Quipu looks for rules about private words. No command tells it,
    so it is taken from the query that the program holds. Were it wrong, no rule would be
    found, and Quipu refuses to share without rules."""
    program = Path(quipu()).resolve().read_bytes()
    found = re.search(rb"PREFIX (\w+): <([^<>\s]+)>[^?]{0,300}\?rule a \1:InternalIdentifierPattern", program)
    if not found:
        raise Trouble("this quipu does not tell in which words it wants the rules about private words")
    return found[2].decode()


@contextmanager
def quick_folder():
    """A folder for a store that is being made. Quipu waits for the disk after every fact, so
    in memory it is about eighty times as fast; the finished file is copied from here."""
    memory = Path("/dev/shm")
    fits = memory.is_dir() and os.access(memory, os.W_OK) and shutil.disk_usage(memory).free > 1 << 30
    with tempfile.TemporaryDirectory(prefix="nokomon-know-", dir=memory if fits else None) as folder:
        yield Path(folder)


def _surroundings(folder):
    """Quipu neither sees nor changes any settings, keys or stores of whoever runs this."""
    home = folder / "home"
    (home / ".bobbin").mkdir(parents=True, exist_ok=True)
    # The shapes are asked by holes(), so a project with a hole can still be looked at.
    (home / ".bobbin/config.toml").write_text("[quipu.shacl]\nvalidate_on_write = false\n")
    kept = {key: os.environ[key] for key in ("PATH", "LANG", "TMPDIR") if key in os.environ}
    return {"env": kept | {"HOME": str(home)}, "cwd": home}


def run(folder, *arguments, accept=(0,)):
    done = subprocess.run([quipu(), *map(str, arguments)], capture_output=True, text=True, **_surroundings(folder))
    if done.returncode not in accept:
        raise Trouble(f"quipu {arguments[0]}: {(done.stderr or done.stdout).strip()[-2000:]}")
    return done.stdout


class Session:
    """One open store, asked over the same door that agents use."""

    def __init__(self, folder, store):
        self.errors = open(folder / "quipu.log", "w")
        self.process = subprocess.Popen(
            [quipu(), "mcp", "--db", str(store)], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
            stderr=self.errors, text=True, **_surroundings(folder),
        )
        self.number = 0
        self._send("initialize", {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "nokomon-know", "version": "1"}})
        self.process.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n')

    def _send(self, method, parameters):
        self.number += 1
        self.process.stdin.write(json.dumps({"jsonrpc": "2.0", "id": self.number, "method": method, "params": parameters}) + "\n")
        self.process.stdin.flush()
        for line in self.process.stdout:
            answer = json.loads(line)
            if answer.get("id") == self.number:
                if "error" in answer:
                    raise Trouble(f"quipu: {answer['error'].get('message')}")
                return answer["result"]
        raise Trouble("quipu ended before it answered")

    def call(self, tool, **arguments):
        result = self._send("tools/call", {"name": tool, "arguments": arguments})
        text = result["content"][0]["text"]
        if result.get("isError"):
            raise Trouble(f"quipu: {text}")
        return json.loads(text)

    def close(self):
        self.process.stdin.close()
        self.process.wait(timeout=30)
        self.process.stdout.close()
        self.errors.close()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()


# --- Making it ----------------------------------------------------------------------------


def questions():
    """name -> question, in the order of the file."""
    return {q["name"]: q for q in tomllib.loads((HERE / "questions.toml").read_text())["question"]}


class Knowledge:
    """The graph of one checkout. Rooms of a workshop have a checkout each, and so one of these."""

    def __init__(self, root=ROOT, folder=None):
        self.root = Path(root)
        self.folder = Path(folder or os.environ.get("NOKOMON_KNOWLEDGE") or self.root / "build/knowledge")
        self.store = self.folder / "store.db"
        self._index = self._index_stamp = None
        self._kept = self._found = None
        self._unwritten = False

    @contextmanager
    def _alone(self):
        self.folder.mkdir(parents=True, exist_ok=True)
        with open(self.folder / "lock", "w") as lock:
            if fcntl:
                fcntl.flock(lock, fcntl.LOCK_EX)
            yield

    def _look(self):
        """Reads only the files that have changed. Answers with all that was found, and their names."""
        maker_is = hashlib.sha256(b"".join((HERE / name).read_bytes() for name in ("facts.py", "knowledge.py"))).hexdigest()
        if self._kept is None:
            try:
                self._kept = json.loads((self.folder / "read.json").read_text())
            except (OSError, ValueError):
                self._kept = {}
        old = self._kept if self._kept.get("maker") == maker_is else {"files": {}, "names": None}
        new, changed = {}, []
        names = maker.project_files(self.root)
        for name in names:
            if not name.endswith(maker.READ):
                continue
            state = os.stat(self.root / name)
            stamp = [state.st_mtime_ns, state.st_size]
            before = old["files"].get(name)
            if before and before["stamp"] == stamp:
                new[name] = before
                continue
            data = (self.root / name).read_bytes()
            content = hashlib.sha256(data).hexdigest()
            if before and before["content"] == content:
                new[name] = before | {"stamp": stamp}
                continue
            new[name] = {"stamp": stamp, "content": content, "found": maker.read_file(name, data.decode("utf-8"))}
            changed.append(name)
        same = not changed and names == old["names"]
        if new != old["files"] or not same:
            self._kept, self._unwritten = {"maker": maker_is, "files": new, "names": names}, True
        return names, {name: entry["found"] for name, entry in new.items()}, changed, same

    def _remember(self):
        """Comes after the facts are written: whoever is interrupted before reads them again."""
        if self._unwritten:
            _write(self.folder / "read.json", json.dumps(self._kept, separators=(",", ":")))
            self._unwritten = False

    def make_facts(self):
        """facts.nt, which needs no Quipu. Answers with what was done."""
        with self._alone():
            names, read, changed, same = self._look()
            self._found = None
            target = self.folder / "facts.nt"
            if same and target.exists():
                self._remember()
                return {"read": [], "facts": None}
            found = maker.link(names, read)
            _write(target, "\n".join(maker.triples(found)) + "\n")
            (self.folder / "index.json").unlink(missing_ok=True)
            self._index, self._found = None, found
            self._remember()
            return {"read": changed, "facts": len(found)}

    def _words(self):
        """The words that find() looks through, made when somebody first looks after a change."""
        self.make_facts()
        with self._alone():
            file = self.folder / "index.json"
            stamp = file.stat().st_mtime_ns if file.exists() else None
            if self._index is None or stamp != self._index_stamp:
                if stamp is None:
                    if self._found is None:
                        names, read, _, _ = self._look()
                        self._found = maker.link(names, read)
                    self._index = _index(self._found)
                    _write(file, json.dumps(self._index, separators=(",", ":")))
                    stamp = file.stat().st_mtime_ns
                else:
                    self._index = json.loads(file.read_text())
                self._index_stamp = stamp
            self._found = None
            return self._index

    def build(self):
        """Makes the store, or corrects it. Answers with what was done."""
        done = self.make_facts()
        with self._alone():
            text = (self.folder / "facts.nt").read_text()
            asked = (HERE / "questions.toml").read_bytes()
            is_now = {"facts": hashlib.sha256(text.encode()).hexdigest(), "questions": hashlib.sha256(asked).hexdigest()}
            loaded, state = self.folder / "loaded.nt", self.folder / "state.json"
            try:
                was = json.loads(state.read_text())
            except (OSError, ValueError):
                was = {}
            if was == is_now and self.store.exists():
                return done | {"store": "as it was"}
            whole = not self.store.exists() or not loaded.exists() or was.get("questions") != is_now["questions"]
            gone, come = [], []
            if not whole:
                before, now = set(loaded.read_text().splitlines()), set(text.splitlines())
                gone, come = sorted(before - now), sorted(now - before)
                whole = len(gone) + len(come) > FEW
            with quick_folder() as quick:
                work = quick / "store.db"
                if whole:
                    (quick / "facts.nt").write_text(text)
                    run(quick, "knot", quick / "facts.nt", "--db", work, "--timestamp", WHEN)
                    with Session(quick, work) as session:
                        _register(session)
                elif gone or come:
                    shutil.copyfile(self.store, work)
                    parts = [f"{verb} DATA {{\n" + "\n".join(lines) + "\n}" for verb, lines in (("DELETE", gone), ("INSERT", come)) if lines]
                    with Session(quick, work) as session:
                        session.call("quipu_update", update=" ;\n".join(parts), source="project")
                if work.exists():
                    _settle(quick, work)
                    state.unlink(missing_ok=True)
                    shutil.copyfile(work, self.folder / "store.new")
                    os.replace(self.folder / "store.new", self.store)
            _write(loaded, text)
            _write(state, json.dumps(is_now))
            return done | {"store": "made anew" if whole else f"{len(gone)} facts out, {len(come)} in"}

    @contextmanager
    def open(self):
        """A copy of the store to ask. Nobody who asks can change it or stands in another's way."""
        with quick_folder() as quick:
            with self._alone():
                shutil.copyfile(self.store, quick / "store.db")
            with Session(quick, quick / "store.db") as session:
                yield session

    # --- Finding and asking ---------------------------------------------------------------

    def find(self, words, limit=8):
        return _find(self._words(), words, limit)

    def thing(self, said):
        """The short name of what somebody means: a name, a path, an address or just words."""
        said = said.strip().removeprefix("<").removesuffix(">").removeprefix(maker.BASE).removeprefix("res://")
        index = self._words()
        names = index["names"]
        if said in names:
            return said
        if f"file:{said}" in names:
            return f"file:{said}"
        plain = re.sub(r"^the |[\s_-]+", " ", said.lower()).strip()
        for kind in _FIRST:
            for name in index["called"].get(plain, ()):
                if name.startswith(kind + ":"):
                    return name
        found = _find(index, said, 1)
        if not found:
            raise Trouble(f"nothing here is called {said!r}")
        return found[0]["thing"]

    def _is_called(self, said, thing):
        """Whether somebody named this very thing, or it is only the nearest to their words."""
        said = said.strip().strip("<>").removeprefix(maker.BASE).removeprefix("res://")
        plain = re.sub(r"^the |[\s_-]+", " ", said.lower()).strip()
        return said in (thing, thing.removeprefix("file:")) or thing in self._words()["called"].get(plain, ())

    def ask(self, name, about="", session=None):
        """The rows of a ready question. `about` is a thing or words, as the question takes it."""
        known = questions()
        if name not in known:
            raise Trouble(f"there is no question {name!r}; there are: {', '.join(known)}")
        takes = known[name]["takes"]
        if takes and not about:
            raise Trouble(f"{name} needs {'a thing' if takes == 'thing' else 'words'}: {known[name]['ask']}")
        said = about
        if takes == "thing":
            about = self.thing(about)
        parameters = {takes: maker.iri(about) if takes == "thing" else about} if takes else {}
        if session is None:
            self.build()
            with self.open() as session:
                answer = session.call("quipu_ask", name=name, params=parameters)
        else:
            answer = session.call("quipu_ask", name=name, params=parameters)
        rows = [{key: _short(value) for key, value in row.items()} for row in answer["rows"]]
        guessed = takes == "thing" and not self._is_called(said, about)
        return {"question": known[name]["ask"], "about": about, "guessed": guessed, "rows": rows, "whole": not answer.get("truncated", False)}

    # --- Holes and the pendant ------------------------------------------------------------

    def holes(self):
        """What the shapes find: [{"what", "thing", "where"}, ...], best none."""
        self.make_facts()
        with quick_folder() as quick:
            data = self.folder / "facts.nt"
            report = json.loads(run(quick, "validate", "--shapes", HERE / "shapes.ttl", "--data", data, "--format", "json", accept=(0, 1)))
            found = {(entry.get("message") or entry.get("component", ""), entry["focus_node"]) for entry in _violations(report)}
            if bool(report.get("conforms")) == bool(found):
                raise Trouble("quipu validate gave an answer that this program does not understand")
        lines = data.read_text().splitlines() if found else []
        result = []
        for what, node in sorted(found):
            node = node.strip("<>")
            own = [line for line in lines if line.startswith(f"<{node}> <{maker.VOCABULARY}where>")]
            names = [line for line in lines if f"> <{node}> ." in line]
            users = {line.split("> ")[0][1:] for line in names}
            short = node.removeprefix(maker.BASE)
            places = {re.search(r'([^" ]+:\d+)"', line)[1] for line in own}
            for line in lines:
                if line.split("> ")[0][1:] in users and "v:at>" in line and f" {short} " in line:
                    places.add(re.search(r'([^" ]+:\d+)" \.$', line)[1])
            if not places:
                places = {re.search(r'"([^"]+)"', line)[1] for line in lines
                          if line.split("> ")[0][1:] in users and "v:where>" in line}
            result.append({"what": what, "thing": short, "where": sorted(places)})
        return result

    def pendant(self, target, private=()):
        """Writes the bundle into the folder `target`, which must not be there yet."""
        target = Path(target).resolve()
        if target.exists():
            raise Trouble(f"{target} is there already")
        rules = private_rules(private)
        self.build()
        holes = self.holes()
        if holes:
            raise Trouble("no pendant with holes: " + "; ".join(f"{h['what']}: {h['thing']}" for h in holes[:10]))
        with quick_folder() as quick:
            store = quick / "store.db"
            with self._alone():
                shutil.copyfile(self.store, store)
            run(quick, "shapes", "load", "nokomon", HERE / "shapes.ttl", "--db", store)
            (quick / "private.ttl").write_text(rules)
            run(quick, "knot", quick / "private.ttl", "--graph", "urn:nokomon:private-rules", "--db", store, "--timestamp", WHEN)
            (quick / "competency.toml").write_text(contract())
            # This checks the contract against the questions, and every byte against the rules.
            run(quick, "share", "--output", quick / "pendant", "--shapes", "nokomon", "--competency", quick / "competency.toml", "--db", store)
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copytree(quick / "pendant", target)
        return {"folder": str(target), "bytes": sum(f.stat().st_size for f in target.iterdir()), "private rules": rules.count("regex")}


def _write(path, text):
    new = path.with_name(path.name + ".new")
    new.write_text(text)
    os.replace(new, path)


def _settle(quick, store):
    """Puts everything into the one file that is copied."""
    import sqlite3
    with sqlite3.connect(store) as connection:
        connection.execute("PRAGMA wal_checkpoint(TRUNCATE)")
    connection.close()


def _register(session):
    for name, question in questions().items():
        takes = question["takes"]
        session.call(
            "quipu_queries", action="load", name=name, description=question["ask"], template=PREFIXES + question["query"].strip(),
            params=[{"name": takes, "type": "iri" if takes == "thing" else "text", "required": True}] if takes else [], timestamp=WHEN,
        )


def contract():
    """What each question answers with, as the contract that goes with the pendant."""
    lines = ['schema = "quipu-competency/1"', ""]
    for name, question in questions().items():
        returns = ", ".join(f"{key} = {json.dumps(kind)}" for key, kind in question["returns"].items())
        about = json.dumps([_class(kind) for kind in question["about"]])
        lines += ["[[question]]", f'id = "q-{name}"', f"ask = {json.dumps(question['ask'])}", f'query_ref = "{name}"',
                  f"returns = {{ {returns} }}", f"justifies = {about}"]
        if question["takes"]:
            takes, example = question["takes"], question["example"]
            kind, example = ("iri", maker.iri(example)) if takes == "thing" else ("string", example)
            lines += [f'inputs = {{ {takes} = "{kind}" }}', f"example = {{ {takes} = {json.dumps(example)} }}"]
        lines.append("")
    return "\n".join(lines)


def _class(kind):
    return (maker.CODE if kind in ("CodeModule", "CodeSymbol", "Document", "Section") else maker.VOCABULARY) + kind


def private_rules(files=()):
    """The rules of private.toml and of every further file, as Quipu reads them."""
    rules = {}
    for file in (HERE / "private.toml", *files):
        found = tomllib.loads(Path(file).read_text()).get("rules", {})
        if not found:
            raise Trouble(f"{file} holds no rules")
        rules |= found
    for name, rule in rules.items():
        re.compile(rule)
    own = _words_of_the_check()
    return "\n".join(
        f"<urn:nokomon:private-rule:{number}> a <{own}InternalIdentifierPattern> ; <{maker.RDFS}label> {json.dumps(name)} ; "
        f'<{own}regex> {json.dumps(rule)} ; <{own}enforcementTier> "block" .'
        for number, (name, rule) in enumerate(sorted(rules.items()))
    ) + "\n"


def try_pendant(folder, name="everything-about", about="creature:mossling"):
    """Loads a pendant into an empty store, as a stranger would, and asks it one question."""
    folder = Path(folder).resolve()
    with quick_folder() as quick:
        store = quick / "empty.db"
        run(quick, "shapes", "load", "nokomon", folder / "shapes.ttl", "--db", store)
        staged = json.loads(run(quick, "import", folder, "--query-namespace", "nokomon", "--db", store))
        if not staged.get("promotion", {}).get("eligible", True):
            raise Trouble(f"the pendant was not taken: {json.dumps(staged)[:1500]}")
        run(quick, "import", "promote", staged["share_id"], "--db", store)
        with Session(quick, store) as session:
            known = [q["name"] for q in session.call("quipu_queries", action="list")["queries"]]
            takes = questions()[name]["takes"]
            answer = session.call("quipu_ask", name=f"nokomon/{name}", params={takes: maker.iri(about) if takes == "thing" else about} if takes else {})
    return {"outcome": staged["outcome"], "questions": known, "rows": answer["rows"]}


def _violations(report):
    found = report.get("results") or report.get("issues") or []
    return [entry for entry in found if entry.get("severity", "Violation").endswith("Violation")]


def _short(value):
    if isinstance(value, str):
        for prefix, short in ((maker.VOCABULARY, ""), (maker.BASE, ""), (maker.CODE, ""), (maker.RDFS, ""), (maker.RDF, "")):
            if value.startswith(prefix):
                return short + value[len(prefix):]
    return value


# --- Finding ------------------------------------------------------------------------------

_EMPTY = set("a an and are as at by do does for from has have her his how i in into is it its made my of on one or our that the their them there these they this to us was we what when where which who whose why with you your".split())
# Whom one means when several are called the same.
_FIRST = ("creature", "figure", "item", "move", "place", "adaptation", "trait", "spirit", "status", "affinity", "temper",
          "decision", "encounter", "fact", "recruitment", "spawn", "sprite", "palette", "animation", "file", "function")
_SHOWN = _FIRST + ("text", "passage", "section")


def _stem(word):
    return word[:-1] if len(word) > 3 and word.endswith("s") and not word.endswith("ss") else word


def _tokens(text):
    text = re.sub(r"([a-z])([A-Z])", r"\1 \2", text.replace("’", "'")).lower()
    return [_stem(word) for word in re.findall(r"[a-z0-9]+", re.sub(r"'s?\b", "", text)) if word not in _EMPTY]


def _index(found):
    """token -> who has it, how much it says there, and in which line if that is another one."""
    home, label, shows = {}, {}, defaultdict(set)
    for subject, predicate, value, place in found:
        if predicate == "a":
            home.setdefault(subject, place)
        elif predicate == "label" or (predicate == "heading"):
            label.setdefault(subject, value)
        elif predicate == "shows":
            shows[subject].add(value[1:])
    names, numbers, called = [], {}, defaultdict(list)
    for subject in sorted(home):
        if subject.partition(":")[0] in _SHOWN:
            numbers[subject] = len(names)
            names.append(subject)
            for name in {label.get(subject, "").lower(), subject.partition(":")[2].replace("_", " ").lower()}:
                if name:
                    called[name].append(subject)
    postings = defaultdict(dict)

    def add(subject, text, weight, place=""):
        number = numbers.get(subject)
        if number is None:
            return
        for token in _tokens(text):
            if weight > postings[token].get(number, (0,))[0]:
                postings[token][number] = (weight, place)

    for subject, number in numbers.items():
        kind, _, name = subject.partition(":")
        if kind == "file":
            add(subject, name.rsplit("/", 1)[0], 1.5)
            add(subject, name.rsplit("/", 1)[-1].rsplit(".", 1)[0], 5)
        elif kind == "function":
            add(subject, name.rsplit(":", 1)[-1], 5)
        elif kind not in ("text", "passage", "section"):
            add(subject, name, 5)
        if kind == "palette":
            add(subject, "palette colors", 4)
        for thing in shows.get(subject, ()):
            add(subject, thing.partition(":")[2], 5)
            add(subject, label.get(thing, ""), 5)
    for subject, predicate, value, place in found:
        if subject not in numbers or not isinstance(value, str):
            continue
        elsewhere = place if place != home[subject] else ""
        if predicate in ("label", "heading"):
            add(subject, value, 6, elsewhere)
        elif predicate in ("regions", "colors"):
            path = place.rpartition(":")[0]
            for region in value.split():
                part, _, line = region.partition(":")
                add(subject, part.split("=")[0], 4, f"{path}:{line.rpartition(':')[2]}")
        elif predicate == "words":
            add(subject, value, 3 if subject.startswith("text:") else 2, elsewhere)
        elif predicate in ("note", "className", "description", "species_text", "habits", "diet", "story", "outcome", "price",
                           "made_for", "hint", "whereabouts", "feature"):
            add(subject, value, 2.5, elsewhere)
    return {
        "names": {name: [home[name], label.get(name, ""), sorted(shows.get(name, ()))] for name in names},
        "order": names, "called": called,
        "postings": {token: [[number, *entry] for number, entry in sorted(who.items())] for token, who in sorted(postings.items())},
    }


def _find(index, words, limit):
    others = tomllib.loads((HERE / "words.toml").read_text())
    others = {_stem(word): [_stem(other) for other in like] for word, like in others.items()}
    asked = list(dict.fromkeys(_tokens(words)))
    names, order, postings = index["names"], index["order"], index["postings"]
    score, why = defaultdict(dict), defaultdict(dict)
    for term in asked:
        for token, worth in [(term, 1.0)] + [(other, 0.75) for other in others.get(term, ())]:
            who = postings.get(token, ())
            if not who:
                continue
            # A word that many have says little.
            rare = worth * math.log(1 + len(order) / len(who))
            for number, weight, place in who:
                if weight * rare > score[number].get(term, 0):
                    score[number][term] = weight * rare
                    why[number][term] = (token, place)
    ranked = []
    for number, terms in score.items():
        subject = order[number]
        whole = sum(terms.values()) * (len(terms) / len(asked)) ** 2
        kind = subject.partition(":")[0]
        # "The hat of the porter": a part of a drawing, and the one whom it shows.
        if len(terms) > 1 and any(place for _, place in why[number].values()) and kind == "sprite":
            whole *= 1.5
        whole *= {"passage": 0.8, "section": 0.8, "text": 0.9, "palette": 0.8, "function": 0.9}.get(kind, 1)
        if subject.startswith("file:tests/") or subject.startswith("file:docs/book/src/pictures/"):
            whole *= 0.6
        ranked.append((-whole, _SHOWN.index(kind), subject, number))
    result, alike = [], {}
    for whole, _, subject, number in sorted(ranked):
        home, label, shown = names[subject]
        place = next((place for _, place in why[number].values() if place), "") or home
        group = (subject.partition(":")[0], home.rpartition(":")[0], tuple(shown)) if shown else subject
        if group in alike:
            alike[group]["more"] += 1
            continue
        if len(result) >= limit:
            continue
        alike[group] = {"thing": subject, "name": label, "where": place, "because": sorted({t for t, _ in why[number].values()}),
                        "shows": shown, "more": 0, "score": round(-whole, 1)}
        result.append(alike[group])
    return result
