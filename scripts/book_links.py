#!/usr/bin/env python3
"""What mdBook asks before it builds docs/book/: links and pictures from outside of the book.

The pages are plain Markdown that reads well on GitHub, so they link to files anywhere in the
repository. A built book has only its own files. So here a link to another file becomes one
to that file on GitHub, and a picture is put into the page itself. The pictures that
scripts/shown.py takes of the game lie beside the book, in shown/. The book then needs
nothing from another host to be read. A file that does not exist stops the build.

The page ask.md gets its field here, with the answers from all pages as they are now and the
script that searches them (docs/book/theme/ask.js). Both stand in the page itself.

docs/book/book.toml names this script; nobody has to call it by hand.
"""
import base64
import json
import os
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "docs/book/src"
ASK = re.compile(r"<!-- ask the book -->.*?<!-- end of asking -->", re.DOTALL)
FIELD = """<div id="question-field" hidden>
<form><input type="text" maxlength="200" aria-label="Your question" placeholder="How do I heal my friends?" autocomplete="off"><button>Ask</button></form>
<div data-answer aria-live="polite"></div>
<p>You can also ask:</p>
<ul data-questions></ul>
</div>

<script type="application/json" id="ask-answers">
%s
</script>

<script>
%s
</script>
"""
GITHUB = "https://github.com/scbrown/nokomon"
GITHUB_PAGES = "https://scbrown.github.io/nokomon/"
KINDS = {".png": "png", ".gif": "gif", ".svg": "svg+xml"}
SHOWN = GITHUB_PAGES + "shown/"
LINK = re.compile(r"(!?)\[([^\]]*)\]\(([^)\s]+)\)")


def outside(page, target):
    """The file that a link means and its heading, or None for what mdBook knows itself."""
    if re.match(r"[a-z]+:|#", target):
        return None
    path, _, place = target.partition("#")
    file = Path(os.path.normpath(SRC / Path(page).parent / path))
    if not file.exists():
        sys.exit(f"{page} links to {target}, which does not exist")
    return None if file.is_relative_to(SRC) else (file, place)


def corrected(page, text):
    def link(match):
        shown, label, target = match.groups()
        if target.startswith(SHOWN):
            return f"![{label}]({'../' * len(Path(page).parts)}shown/{target.removeprefix(SHOWN)})"
        found = outside(page, target)
        if not found:
            # mdBook makes index.html of a README.md, but does not correct the links to it.
            return re.sub(r"\bREADME\.md(?=[)#])", "index.md", match[0])
        file, place = found
        if shown:
            data = base64.b64encode(file.read_bytes()).decode()
            return f"![{label}](data:image/{KINDS[file.suffix]};base64,{data})"
        kind = "tree" if file.is_dir() else "blob"
        return f"[{label}]({GITHUB}/{kind}/main/{file.relative_to(ROOT)}{'#' + place if place else ''})"

    # Blocks of code stay as they are.
    parts = re.split(r"(^```.*?^```$)", text, flags=re.MULTILINE | re.DOTALL)
    return "".join(part if i % 2 else LINK.sub(link, part) for i, part in enumerate(parts))


def with_field(text):
    """Only for the page that has a place for it."""
    if not ASK.search(text):
        return text
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(ROOT / "tools/knowledge"))
    import players
    # Nothing in the answers can end the script.
    answers = players.text_of(players.make(ROOT)).replace("<", "\\u003c")
    field = FIELD % (answers.strip(), (ROOT / "docs/book/theme/ask.js").read_text(encoding="utf-8").strip())
    return ASK.sub(lambda _: field, text)


def chapters(items):
    for item in items:
        chapter = item.get("Chapter") if isinstance(item, dict) else None
        if chapter:
            yield chapter
            yield from chapters(chapter["sub_items"])


if __name__ == "__main__":
    if sys.argv[1:2] == ["supports"]:
        sys.exit(0 if sys.argv[2:3] == ["html"] else 1)
    _, book = json.load(sys.stdin)
    for chapter in chapters(book.get("items", book.get("sections"))):
        if chapter["path"]:
            chapter["content"] = with_field(corrected(chapter["path"], chapter["content"]))
    json.dump(book, sys.stdout)
