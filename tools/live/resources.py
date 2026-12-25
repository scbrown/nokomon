"""Read and change one property in a .tres file of src/data/, with the types of its script.

Values are written as in JSON: a color is "#aabbcc", a vector [x, y], a resource its path.
"""
import json
import re

STRING = r'"(?:[^"\\]|\\.)*"'
TOKEN = re.compile(rf'\s*(&{STRING}|{STRING}|[A-Za-z_]\w*|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?|[\[\](){{}}:,])')
EXPORT = re.compile(r"^@export[^\n]*?\bvar (\w+)\s*(?::\s*([^=\n]+?))?\s*(?::?=\s*([^\n]+))?$", re.MULTILINE)
VECTORS = {"Vector2": 2, "Vector2i": 2, "Vector3": 3, "Rect2": 4, "Rect2i": 4}
NO_VALUE = object()


class ValueRefused(Exception):
    pass


def types_of(script):
    """{property: (type, default as text or None)} of what a script exports."""
    result = {}
    enums = re.findall(r"^enum (\w+)", script, re.MULTILINE)
    for name, kind, default in EXPORT.findall(script):
        kind = kind.strip() or type_of_literal(default)
        result[name] = "int" if kind in enums else kind, default or None
    return result


def stated(project, file, script):
    """{property: [res:// paths]}: which files of data say it themselves, of those that this script or one that extends it is for."""
    names, base = types_of(script), re.search(r"^class_name (\w+)", script, re.MULTILINE)
    kin, result = {f"res://{file}"}, {}
    for other in sorted((project / "src/data").rglob("*.gd")) if names and base else ():
        if re.search(rf"^extends {base[1]}\b", other.read_text(encoding="utf-8"), re.MULTILINE):
            kin.add(f"res://{other.relative_to(project).as_posix()}")
    for path in sorted((project / "src/data").rglob("*.tres")) if names else ():
        text = path.read_text(encoding="utf-8")
        if any(f'path="{script}"' in text for script in kin):
            for name in re.findall(r"^(\w+) = ", text.partition("\n[resource]\n")[2], re.MULTILINE):
                if name in names:
                    result.setdefault(name, []).append(f"res://{path.relative_to(project).as_posix()}")
    return result


def type_of_literal(text):
    if text in ("true", "false"):
        return "bool"
    if re.fullmatch(r"-?\d+", text):
        return "int"
    if re.fullmatch(r"-?\d*\.\d+|-?\d+\.\d*", text):
        return "float"
    if text.startswith("&"):
        return "StringName"
    if text.startswith('"'):
        return "String"
    found = re.match(r"(Color|Vector2i?|Vector3|Rect2i?)\b", text)
    # Everything else is the word of an enum, which is a number in the file.
    return found[1] if found else "int"


class Reader:
    """Turns the text of a value into what JSON can say."""

    def __init__(self, text, paths):
        self.words, self.paths, self.place = TOKEN.findall(text), paths, 0

    def next(self):
        self.place += 1
        return self.words[self.place - 1]

    def peek(self):
        return self.words[self.place] if self.place < len(self.words) else ""

    def values(self, end):
        result = []
        while self.peek() != end:
            result.append(self.value())
            if self.peek() == ",":
                self.next()
        self.next()
        return result

    def value(self):
        word = self.next()
        if word[0] in '&"':
            return json.loads(word.lstrip("&"), strict=False)
        if word == "[":
            return self.values("]")
        if word == "{":
            result = {}
            while self.peek() != "}":
                key = self.value()
                self.next()
                result[key] = self.value()
                if self.peek() == ",":
                    self.next()
            self.next()
            return result
        if word in ("true", "false", "null"):
            return {"true": True, "false": False}.get(word)
        if re.match(r"[-.\d]", word):
            return float(word) if re.search(r"[.eE]", word) else int(word)
        if self.peek() == "[":  # Array[Type](...)
            self.next()
            self.values_of_type()
        self.next()
        inside = self.values(")")
        if word == "Color":
            return color_text(inside)
        if word in VECTORS:
            return inside
        if word == "ExtResource":
            return self.paths.get(inside[0], inside[0])
        if word == "SubResource":
            return f"a part of the file: {inside[0]}"
        return inside[0] if len(inside) == 1 else inside

    def values_of_type(self):
        depth = 1
        while depth:
            depth += {"[": 1, "]": -1}.get(self.next(), 0)


class DataFile:
    """The text of one .tres, of which the [resource] part can be changed."""

    def __init__(self, text):
        self.text = text
        self.paths = {}
        for line in re.findall(r"^\[ext_resource [^\n]*\]$", text, re.MULTILINE):
            fields = dict(re.findall(r'(\w+)="([^"]*)"', line))
            self.paths[fields.get("id")] = fields.get("path")
        found = re.search(r"^\[resource\]\n", text, re.MULTILINE)
        if not found:
            raise ValueRefused("this file has no [resource] part")
        self.start = found.end()
        script = self.get("script")
        self.script = None if script is NO_VALUE else script

    def _span(self, name):
        """Where the text of a value begins and ends, or None."""
        found = re.compile(rf"^{re.escape(name)} = ", re.MULTILINE).search(self.text, self.start)
        if not found:
            return None
        place = begin = found.end()
        depth = 0
        while place < len(self.text):
            string = re.compile(STRING).match(self.text, place)
            if string:
                place = string.end()
                continue
            letter = self.text[place]
            if letter == "\n" and depth <= 0:
                break
            depth += {"[": 1, "{": 1, "(": 1, "]": -1, "}": -1, ")": -1}.get(letter, 0)
            place += 1
        return begin, place

    def get(self, name):
        span = self._span(name)
        return Reader(self.text[slice(*span)], self.paths).value() if span else NO_VALUE

    def with_value(self, name, value, kind):
        """The new text of the file."""
        text, added = self.text, []
        written = self._write(value, kind, added)
        span = self._span(name)
        if span:
            text = text[:span[0]] + written + text[span[1]:]
        else:
            text = text.rstrip("\n") + f"\n{name} = {written}\n"
        return self._with_paths(text, added)

    def with_text_of(self, name, other):
        """The new text of the file with a property as it is in another state of the same file."""
        here, there = self._span(name), other._span(name)
        if there is None:
            return self.text if here is None else self.text[:here[0] - len(f"{name} = ")] + self.text[here[1] + 1:]
        text = other.text[slice(*there)]
        added = []
        for number in re.findall(r'ExtResource\("([^"]+)"\)', text):
            if number not in self.paths:
                added += re.findall(rf'^\[ext_resource [^\n]*id="{re.escape(number)}"\]\n', other.text, re.MULTILINE)
        whole = self.text[:here[0]] + text + self.text[here[1]:] if here else self.text.rstrip("\n") + f"\n{name} = {text}\n"
        return self._with_paths(whole, added)

    @staticmethod
    def _with_paths(text, added):
        if not added:
            return text
        place = max((m.end() for m in re.finditer(r"^\[ext_resource [^\n]*\]\n", text, re.MULTILINE)), default=text.index("\n") + 1)
        text = text[:place] + "".join(added) + text[place:]
        return re.sub(r"load_steps=(\d+)", lambda m: f"load_steps={int(m[1]) + len(added)}", text, count=1)

    def _write(self, value, kind, added):
        def refuse(wanted):
            raise ValueRefused(f"{json.dumps(value)} is not {wanted}")

        inside = re.fullmatch(r"(Array|Dictionary)\[(.*)\]", kind)
        if kind == "bool":
            return json.dumps(value) if isinstance(value, bool) else refuse("true or false")
        if kind in ("int", "float"):
            if isinstance(value, bool) or not isinstance(value, (int, float)) or kind == "int" and value != int(value):
                refuse("a whole number" if kind == "int" else "a number")
            return str(int(value)) if kind == "int" else repr(float(value))
        if kind in ("String", "StringName"):
            if not isinstance(value, str):
                refuse("a text")
            return ("&" if kind == "StringName" else "") + '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'
        if kind == "Color":
            if not isinstance(value, str) or not re.fullmatch(r"#(?:[0-9a-fA-F]{6}|[0-9a-fA-F]{8})", value):
                refuse('a color such as "#aabbcc"')
            parts = [int(value[i:i + 2], 16) / 255 for i in range(1, len(value), 2)]
            return "Color(" + ", ".join(f"{part:.6g}" for part in [*parts, 1][:4]) + ")"
        if kind in VECTORS:
            count = VECTORS[kind]
            if not isinstance(value, list) or len(value) != count or not all(type(part) in (int, float) for part in value):
                refuse(f"a list of {count} numbers")
            return f"{kind}(" + ", ".join(str(int(part) if kind.endswith("i") else part) for part in value) + ")"
        if inside and inside[1] == "Array":
            if not isinstance(value, list):
                refuse("a list")
            return f"{kind}([" + ", ".join(self._write(part, inside[2], added) for part in value) + "])"
        if inside:
            if not isinstance(value, dict):
                refuse("an object with keys and values")
            keys, values = (part.strip() for part in inside[2].split(",", 1))
            lines = ",\n".join(f"{self._write(key, keys, added)}: {self._write(what, values, added)}" for key, what in value.items())
            return f"{kind}({{\n{lines}\n}})" if value else f"{kind}({{}})"
        # Anything else is a resource, by its path.
        if value is None:
            return "null"
        if not isinstance(value, str) or not value.startswith("res://"):
            refuse(f'the path of a {kind}, such as "res://src/data/x.tres"')
        for number, path in self.paths.items():
            if path == value:
                return f'ExtResource("{number}")'
        number = "live_" + re.sub(r"\W", "_", value.rsplit("/", 1)[-1])
        self.paths[number] = value
        built_in = kind if kind in ("Texture2D", "SpriteFrames", "AudioStream", "AtlasTexture") else "Resource"
        added.append(f'[ext_resource type="{built_in}" path="{value}" id="{number}"]\n')
        return f'ExtResource("{number}")'


def color_text(parts):
    """The parts of a Color from 0 to 1 as "#aabbcc", with a fourth pair only if it lets light through."""
    pairs = [f"{round(min(max(part, 0), 1) * 255):02x}" for part in parts]
    return "#" + "".join(pairs[:3] if pairs[3:] in ([], ["ff"]) else pairs)
