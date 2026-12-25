"""What a changed Pixelsrc file makes, drawn anew and nothing else.

`pxl build` reads every source for every picture, which takes minutes for the whole game. Here
the objects of the sources are read with the names they speak of. So it is known what extends,
uses or recolors the changed ones, and which entries of pxl.toml come from there. Then the
same scripts that build the game run in a small project of its own that holds only
these, and their pictures are the same to the byte.
"""
from concurrent.futures import ThreadPoolExecutor, as_completed
import copy
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import tomllib

ART, GEN = "art/pxl", "assets/gen"
TOKEN = re.compile(r'"(?:[^"\\\n]|\\.)*"|\'(?:[^\'\\\n]|\\.)*\'|//[^\n]*|/\*.*?\*/|[{}\[\]]', re.DOTALL)
KEY_BEFORE = re.compile(r"""["']?(\w+)["']?\s*:\s*$""")
KEY = re.compile(r"\s*:")
# Drawn by their maker, by hand: nothing here changes them.
HAND_DRAWN = ("ampust", "srmimilghel")
WORLD = "palettes/earthy.pxl"
COLOR = re.compile(r"""["'](#[0-9a-fA-F]{6})["']""")
POINT_FOLDERS = ("creatures/", "accessories/", "characters/familiar.pxl")
SECONDS = 120
# Up to so many pictures are drawn at once. Of more, those that the player sees come first.
FEW = 12


class DrawError(Exception):
    """What is wrong with a drawing, for whoever changed it."""


class Thing:
    """One object of a source: a sprite, a palette, a composition, an animation or a variant."""

    def __init__(self, file, line, text, kind, name, speaks_of):
        self.file, self.line, self.text = file, line, text
        self.kind, self.name, self.speaks_of = kind, name, speaks_of
        self.key = (file, kind, name)


def things_in(file, text):
    """Every object of one source. Pixelsrc allows JSON, and JSON5 with comments."""
    result, depth, start, kind, name, words = [], 0, 0, "", "", set()
    for token in TOKEN.finditer(text):
        word = token.group()
        if word.startswith("/"):
            continue
        if word in "{[":
            if depth == 0:
                start, kind, name, words = token.start(), "", "", set()
            depth += 1
        elif word in "}]":
            depth -= 1
            if depth == 0:
                words.discard(name)
                line = text.count("\n", 0, start) + 1
                result.append(Thing(file, line, text[start:token.end()], kind, name, words))
        elif depth and not KEY.match(text, token.end()):
            word = word[1:-1]
            words.add(word)
            if depth == 1 and not (kind and name):
                key = KEY_BEFORE.search(text[max(start, token.start() - 40):token.start()])
                if key and key[1] == "type":
                    kind = word
                elif key and key[1] == "name":
                    name = word
    return result


class Sources:
    """All sources as {"creatures/mossling.pxl": text}, and pxl.toml."""

    _known = {}

    def __init__(self, texts, config):
        self.texts, self.config = texts, config
        self.things = [thing for file, text in sorted(texts.items()) for thing in self._read(file, text)]
        self.named = {}
        for thing in self.things:
            self.named.setdefault(thing.name, []).append(thing)

    @classmethod
    def _read(cls, file, text):
        if cls._known.get(file, ("",))[0] != text:
            cls._known[file] = text, things_in(file, text)
        return cls._known[file][1]

    def meant(self, thing, name):
        """The objects that `thing` means by a name: those of its own file come first."""
        found = self.named.get(name, [])
        return [other for other in found if other.file == thing.file] or found

    def reached_from(self, keys):
        """The objects with these keys, and everything that uses them, at any distance."""
        users = {}
        for thing in self.things:
            for name in thing.speaks_of:
                for other in self.meant(thing, name):
                    users.setdefault(other.key, []).append(thing)
        found, new = {}, [thing for thing in self.things if thing.key in keys]
        while new:
            thing = new.pop()
            if thing.key not in found:
                found[thing.key] = thing
                new += users.get(thing.key, [])
        return found

    def needed_by(self, things):
        """The files that these objects cannot be drawn without."""
        seen, new = {}, list(things)
        while new:
            thing = new.pop()
            if thing.key not in seen:
                seen[thing.key] = thing
                new += [other for name in thing.speaks_of for other in self.meant(thing, name)]
        return {thing.file for thing in seen.values()}

    def entries(self):
        return self.config.get("images", [])


def words_of(entry):
    """The names of the objects that an entry of pxl.toml is made of."""
    recolored = entry.get("palette", {})
    return {entry.get("sprite"), entry.get("composition"), *recolored, *recolored.values()} - {None}


def changed_keys(before, now):
    """The keys of the objects that are new, gone or different. Comments do not count."""
    old, new = ({thing.key: thing.text for thing in sources.things} for sources in (before, now))
    return {key for key in old.keys() | new.keys() if old.get(key) != new.get(key)}


LOOKS = re.compile(r"""["']?(?:regions|colors)["']?\s*:\s*(?=\{)""")


def without_looks(text):
    """An object without its colors and regions: what is left decides where a hat sits."""
    result, place, depth = [], 0, 0
    begins = {found.end(): found.start() for found in LOOKS.finditer(text)}
    for token in TOKEN.finditer(text):
        if token.group() in "{[":
            if depth == 0 and token.start() in begins:
                result.append(text[place:begins[token.start()]])
                depth = 1
            elif depth:
                depth += 1
        elif depth and token.group() in "}]":
            depth -= 1
            place = token.end()
    return "".join(result) + text[place:]


def moves_points(before, now, keys):
    """Whether these changed objects may move a point, and not only look different."""
    old, new = ({thing.key: thing.text for thing in sources.things if thing.key in keys} for sources in (before, now))
    return any(key not in old or key not in new or without_looks(old[key]) != without_looks(new[key]) for key in keys)


def colors_of(sources, file):
    """[(palette, name of the color, color, line)] of one source."""
    result = []
    for thing in sources.things:
        if thing.file == file and thing.kind == "palette":
            for found in re.finditer(r"""["']?(\w+)["']?\s*:\s*["'](#[0-9a-fA-F]{3,8})["']""", thing.text):
                result.append((thing.name, found[1], found[2].lower(), thing.line + thing.text.count("\n", 0, found.start())))
    return result


def same_elsewhere(before, now, file):
    """Colors that have changed in one drawing of a creature, and that its other one still has as they were, under the
    same name: [{"file", "line", "color", "is", "here"}]."""
    other = file.replace("_poses.pxl", ".pxl") if file.endswith("_poses.pxl") else file.replace(".pxl", "_poses.pxl")
    if not file.startswith("creatures/") or other not in now.texts:
        return []
    were = {(palette, name): color for palette, name, color, _ in colors_of(before, file)} if file in before.texts else {}
    changed = {(name, were[palette, name]): color for palette, name, color, _ in colors_of(now, file) if were.get((palette, name), color) != color}
    return [{"file": f"{ART}/{other}", "line": line, "color": name, "is": color, "here": changed[name, color]}
            for _, name, color, line in colors_of(now, other) if (name, color) in changed]


def strange_colors(before, now, file):
    """People, places and things have only the colors of the world, and a test holds that. What a file that kept
    to them has now besides: {color: the nearest ones of the world}."""

    def colors(sources, name):
        return {color.lower() for color in COLOR.findall(sources.texts.get(name, ""))}

    def far(one, other):
        return sum((int(one[i:i + 2], 16) - int(other[i:i + 2], 16)) ** 2 for i in (1, 3, 5))

    world, was = colors(now, WORLD), colors(before, file)
    if file.startswith(("palettes/", "creatures/", "accessories/")) or not was or not was <= world:
        return {}
    return {color: sorted(world, key=lambda other: far(color, other))[:3] for color in sorted(colors(now, file) - world)}


def refuse_hand_drawn(names):
    for name in names:
        for creature in HAND_DRAWN:
            if creature in name.lower():
                raise DrawError(f"{name}: {creature.capitalize()} and what is cut for it belong to the hand of its maker. "
                                "The workshop never changes it.")


def toml_text(config):
    """Only what pxl.toml needs: tables, lists of tables, and values."""

    def value(what):
        if isinstance(what, dict):
            return "{ " + ", ".join(f"{json.dumps(k)} = {value(v)}" for k, v in what.items()) + " }"
        if isinstance(what, list):
            return "[" + ", ".join(map(value, what)) + "]"
        return json.dumps(what)

    lines = []
    for name in ("project",):
        lines += [f"[{name}]", *(f"{key} = {value(what)}" for key, what in config[name].items())]
    for group in ("export", "atlases"):
        for name, table in config.get(group, {}).items():
            lines += [f"[{group}.{name}]", *(f"{key} = {value(what)}" for key, what in table.items())]
    for entry in config["images"]:
        lines += ["[[images]]", *(f"{key} = {value(what)}" for key, what in entry.items())]
    return "\n".join(lines) + "\n"


class Plan:
    """What has to be drawn after a change."""

    def __init__(self, before, now):
        self.now = now
        self.changed = changed_keys(before, now)
        refuse_hand_drawn(name for _, _, name in self.changed)
        affected = now.reached_from(self.changed)
        # No entry is made of an animation, but some are called like one.
        for entry in now.entries():
            if not entry["out"].startswith(GEN + "/") or ".." in entry["out"].split("/"):
                raise DrawError(f"pxl.toml: {entry['out']} is not in {GEN}/")
        names = {name for _, kind, name in {*affected, *self.changed} if kind != "animation"}
        known = {json.dumps(entry, sort_keys=True) for entry in before.entries()}
        self.images = [entry for entry in now.entries()
                       if words_of(entry) & names or json.dumps(entry, sort_keys=True) not in known]
        files = {file for file, _, _ in affected}
        self.atlases = {name: atlas for name, atlas in now.config.get("atlases", {}).items() if files & set(atlas["sources"])}
        self.motions = {file for file in files if file.endswith("_poses.pxl") and "_motion" in now.texts[file]}
        self.scripts = {script: needed for script, source, needed in (
            ("export_familiar.py", "characters/familiar.pxl", ["characters/familiar.pxl"]),
            ("export_player.py", "characters/player.pxl", ["characters/player.pxl", "palettes/earthy.pxl"]),
        ) if source in files}
        self.points = any(file.startswith(POINT_FOLDERS) for file in files) and moves_points(before, now, self.changed)
        # What an entry names is needed even if nothing in it has changed.
        roots = [thing for entry in self.images for name in words_of(entry) for thing in now.named.get(name, [])]
        roots += [thing for atlas in self.atlases.values() for thing in now.things if thing.file in atlas["sources"]]
        self.files = now.needed_by(roots) if roots else set()


def run(command, folder, pxl):
    path = os.pathsep.join([str(Path(pxl).resolve().parent), os.environ.get("PATH", "")])
    environment = os.environ | {"PATH": path, "PYTHONPATH": "scripts", "PYTHONDONTWRITEBYTECODE": "1"}
    try:
        done = subprocess.run(command, cwd=folder, env=environment, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True, timeout=SECONDS)
    except FileNotFoundError as error:
        raise DrawError(f"Pixelsrc is not there ({error.filename}); see tools/live/README.md") from error
    except subprocess.TimeoutExpired as error:
        raise DrawError(f"drawing took more than {SECONDS} seconds") from error
    if done.returncode:
        said = [line for line in done.stdout.replace(f"{folder}/", "").splitlines()
                if line.strip() and not line.startswith(("Traceback", "  File", "    ", "Building", "subprocess."))]
        raise DrawError("\n".join(said[-12:]) or "Pixelsrc failed without a word")


class Drawer:
    """Draws in small projects beside a checkout, and never changes the checkout itself."""

    def __init__(self, pxl, scripts):
        # `scripts` are run, so they come from where the project is and not from where agents write.
        self.pxl, self.scripts = pxl, Path(scripts)

    def _project(self, folder, texts, config=None):
        for file, text in texts.items():
            path = folder / ART / file
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
        (folder / GEN).mkdir(parents=True)
        (folder / "scripts").mkdir()
        for script in self.scripts.glob("*.py"):
            (folder / "scripts" / script.name).write_bytes(script.read_bytes())
        if config:
            (folder / "pxl.toml").write_text(toml_text(config), encoding="utf-8")
            for entry in config["images"]:
                (folder / entry["out"]).parent.mkdir(parents=True, exist_ok=True)

    def _mistakes(self, sources, file):
        """What Pixelsrc finds wrong in one source, seen together with what it needs."""
        files = sources.needed_by(thing for thing in sources.things if thing.file == file) | {file}
        with tempfile.TemporaryDirectory(prefix="nokomon-live-") as work:
            for name in files:
                path = Path(work) / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(sources.texts[name], encoding="utf-8")
            try:
                done = subprocess.run([self.pxl, "validate", "--json", *sorted(files)], cwd=work, stdin=subprocess.DEVNULL,
                                      capture_output=True, text=True, timeout=SECONDS)
                found = json.loads(done.stdout)
            except (FileNotFoundError, subprocess.TimeoutExpired, ValueError) as error:
                raise DrawError(f"Pixelsrc cannot check {file} ({type(error).__name__}); see tools/live/README.md") from error
        return {(one.get("context", ""), ", ".join(filter(None, (one["message"], one.get("suggestion"))))): one["line"] for one in found["errors"] + found["warnings"]}

    def check(self, before, now, file):
        """Refuse a source with a new mistake. `pxl build` draws it all the same, only wrong."""
        mistakes = self._mistakes(now, file)
        if mistakes and file in before.texts:
            for known in self._mistakes(before, file):
                mistakes.pop(known, None)
        if mistakes:
            raise DrawError("\n".join(f"{file}, line {line}: {message}" + (f" ({where})" if where else "")
                                      for (where, message), line in mistakes.items()))

    def _images(self, checkout, folder, plan):
        config = plan.now.config | {"images": plan.images, "atlases": plan.atlases}
        self._project(folder, {file: plan.now.texts[file] for file in plan.files}, config)
        run([self.pxl, "build"], folder, self.pxl)
        for path in (folder / GEN).glob("*.json"):  # as scripts/build_pixel_assets.py does
            path.write_text(json.dumps(json.loads(path.read_text()), indent=2, sort_keys=True) + "\n")

    def _script(self, checkout, folder, plan, script, files):
        self._project(folder, {file: plan.now.texts[file] for file in files})
        # Where each frame lies in a sheet, so that a new one goes to the end and moves no other.
        for order in (checkout / GEN).rglob("*_order.txt"):
            copy = folder / order.relative_to(checkout)
            copy.parent.mkdir(parents=True, exist_ok=True)
            copy.write_bytes(order.read_bytes())
        run([sys.executable, f"scripts/{script}", str(self.pxl)], folder, self.pxl)

    def _points(self, checkout, folder, plan):
        wanted = ("palettes/", *POINT_FOLDERS)
        self._project(folder, {file: text for file, text in plan.now.texts.items() if file.startswith(wanted)})
        for path in (checkout / "assets/creatures").glob("*/points.json"):
            copy = folder / path.relative_to(checkout)
            copy.parent.mkdir(parents=True)
            copy.write_bytes(path.read_bytes())
        run([sys.executable, "-c", "import build_pixel_assets as made, pathlib\n"
             f"made.write_json(pathlib.Path('{GEN}/creature_points.json'), made.creature_points())"], folder, self.pxl)

    def draw(self, checkout, plan):
        """{"assets/gen/x.png": bytes} of all that the plan names, changed or not."""
        return {path: data for made in self.draw_in_turn(checkout, plan) for path, data in made.items()}

    def draw_in_turn(self, checkout, plan, first=frozenset()):
        """The same bit by bit, each as soon as it is there. The pictures named in `first` come first of all."""
        jobs, now = [], plan
        if first and len(plan.images) > FEW and (seen := [entry for entry in plan.images if entry["out"] in first]):
            now = copy.copy(plan)
            now.images, now.atlases = [entry for entry in plan.images if entry not in seen], plan.atlases
            soon = copy.copy(plan)
            soon.images, soon.atlases = seen, {}
            with tempfile.TemporaryDirectory(prefix="nokomon-live-") as work:
                self._images(checkout, Path(work), soon)
                yield self._made(Path(work))
        if now.images or now.atlases:
            jobs.append((self._images,))
        if plan.motions:
            # A large creature is put together from parts that lie in its other file.
            both = {name for file in plan.motions for name in (file, file.replace("_poses.pxl", ".pxl"))}
            jobs.append((self._script, "export_battle.py", both & plan.now.texts.keys()))
        jobs += [(self._script, script, files) for script, files in plan.scripts.items()]
        if plan.points:
            jobs.append((self._points,))
        if not jobs:
            return
        with tempfile.TemporaryDirectory(prefix="nokomon-live-") as work, ThreadPoolExecutor(len(jobs)) as workers:
            running = {workers.submit(job, checkout, Path(work) / str(index), now, *more): Path(work) / str(index)
                       for index, (job, *more) in enumerate(jobs)}
            for one in as_completed(running):
                one.result()
                yield self._made(running[one])

    @staticmethod
    def _made(folder):
        return {path.relative_to(folder).as_posix(): path.read_bytes()
                for path in sorted((folder / GEN).rglob("*")) if path.is_file() and not path.name.startswith(".")}


def read_sources(checkout):
    """The sources as they lie in a checkout."""
    root = checkout / ART
    return Sources({path.relative_to(root).as_posix(): path.read_text(encoding="utf-8") for path in root.rglob("*.pxl") if not path.is_symlink()},
                   tomllib.loads((checkout / "pxl.toml").read_text(encoding="utf-8")))
