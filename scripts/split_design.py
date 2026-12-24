#!/usr/bin/env python3
"""Move the design pages from docs/design/ into the book and cut mechanics.md into chapters.

    python3 scripts/split_design.py

mechanics.md becomes the chapters that CUTS names, every other page moves as it is, and
every link and every mention in the repository follows. A signpost stays in
docs/design/mechanics.md. Nothing else about the words changes, so it can run again: when a
branch that still writes into the old page is joined, take the whole old page from there,

    git checkout --theirs docs/design && python3 scripts/split_design.py

and the chapters are made anew from it. Chapters that were changed by hand since then are
written over, so look at `git diff` afterwards. Without an old page there is nothing to do.
"""
from pathlib import Path
import os
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OLD = "docs/design"
NEW = "docs/book/src/making"
SIGNPOST = "The design of the game is in the book now."

# Where a new part of mechanics.md begins (the start of a line), its chapter, and its title.
# A chapter that comes again goes on there, with the title as a heading of its second part.
CUTS = [
    ("## The prototype in one play-through", "story", "The prototype in one play-through"),
    ("- **Glow lesson:**", "skills", "How the familiar learns"),
    ("- **Rival:**", "story", "Rival, guardian and pace"),
    ("## Battle rules", "battle-rules", "Battle rules"),
    ("## Progress", "progress", "Progress"),
    ("## The clinic and the sanctuary", "clinic", "The clinic and the sanctuary"),
    ("## Creatures in the world", "wild-creatures", "Creatures in the world"),
    ("## The last in the row", "drovewyrm", "The last in the row"),
    ("## The dog that was told to stay", "tarrier", "The dog that was told to stay"),
    ("## What the very old ones show", "old-ones", "What the very old ones show"),
    ("## What the slag leaves behind", "hodmadross", "What the slag leaves behind"),
    ("## Time and weather", "time-and-weather", "Time and weather"),
    ("## Habitats", "habitats", "Habitats"),
    ("## The Field Journal", "field-journal", "The Field Journal"),
    ("## Data and code: who may touch what", "data", "Data and code: who may touch what"),
    ("A save is version 2:", "saves", "Saves"),
    ("**Battle engine** (", "engine", "Engine, session and facts"),
    ("**The Field Journal.** ", "features", "Features of the world"),
    ("**Start and pause** (", "screens", "Screens, input and prompts"),
    ("**The guide** (", "guide", "The guide and the closing scene"),
    ("**Indoors** (", "features", "Places, the familiar, heavy things and gaps"),
    ("Talking and choosing go through one box,", "screens", "Talking, naming and input"),
    ("A feature starts a battle through the world", "features", "Starting a battle"),
    ("**What a battle looks like.** ", "battle-look", "What a battle looks like"),
    ("**Shaking and Flashes** is an option", "screens", "Shaking and flashes"),
    ("## Map", "map", "Map"),
    ("## Art", "art", "Art"),
    ("**Whole pixels in every window** (", "windows", "Windows and whole pixels"),
    ("A door is at least 24 source pixels high", "art", "Sizes, sight and one hand"),
    ("**Letters and frames.** ", "lettering", "Letters and frames"),
    ("Each art set is one `.pxl` file", "art", "Where new pictures go"),
    ("## Sound", "sound", "Sound"),
    ("## Proof", "proof", "Proof"),
]

TITLES = {chapter: title for _, chapter, title in reversed(CUTS)} | {
    "README": "Making it",
    "battle-animation": "How a creature moves in battle",
    "farm-creatures": "Creatures of the farmland",
    "farmland": "Ground and scenery of the farms",
    "farms": "The farms",
    "icehouse": "The icehouse and Frazel",
    "milliner": "The milliner",
    "narration": "What a voice may speak",
    "new-creature": "A new creature",
    "old-path": "The fields or the old path",
    "spirits": "Who was here before",
    "vision-check": "The vision against the game",
}

# Which chapter somebody means who names mechanics.md without a heading.
MEANT = {
    "README.md": "sound",
    "design/verification/burrow/README.md": "skills",
    "design/verification/four-promises/README.md": "progress",
    "design/verification/gliding/README.md": "skills",
    "design/verification/journal/README.md": "field-journal",
    "design/verification/lettering/README.md": "lettering",
    "design/verification/listening/README.md": "old-ones",
    "design/verification/moving/README.md": "skills",
    "design/verification/reader-pace/README.md": "battle-look",
    "design/verification/style/README.md": "art",
    "design/verification/swimming/README.md": "skills",
    "design/verification/tracking/README.md": "skills",
    "src/battle/engine/battle_state.gd": "battle-rules",
    "tests/play/README.md": "story",
    "tests/play/story.gd": "story",
    "tests/test_battle_engine.gd": "battle-rules",
    "tests/test_content.gd": "battle-rules",
    "tests/test_progress_rules.gd": "progress",
    "tests/test_world_walks.gd": "map",
    f"{OLD}/icehouse.md": "wild-creatures",
}

# What the words around a cut have to say differently, as (chapter, before, after).
WORDS = [
    ("battle-rules", '"Food from the hand"', "[Food from the hand](#creatures-in-the-world)"),
    ("guide", "follow the play-through above:", "follow [the play-through](#the-prototype-in-one-play-through):"),
    ("battle-rules", "tend each other, see Progress.", "tend each other, see [Progress](#progress)."),
    # This was in the page twice, a few lines apart.
    ("features", "\nWhile a feature has the familiar, `fly(self, place, height, pose)` puts it somewhere in the air, and\n"
     "it is drawn over whatever stands below; `call_back(self)` brings it down.\n", ""),
]

# A part of a page that has a place of its own in the book, by hand.
ELSEWHERE = {
    "vision-check": (
        "## More than the vision, or something else", "## Left out on purpose",
        "## More than the vision\n\n[What the game does beyond the vision](../book/src/beyond/README.md) has all of it, with the reasons.\n\n"),
}
KNOWN = {"vision-check": 35}  # how many lines that part had when it was moved by hand


def anchor(heading):
    """The anchor that GitHub and mdBook give to a heading."""
    return re.sub(r"[^\w\- ]", "", heading.strip().lower()).replace(" ", "-")


def outside_code(lines):
    """Each line, and whether it is outside a block of code."""
    code = False
    for line in lines:
        if line.startswith("```"):
            code = not code
            yield line, False
        else:
            yield line, not code


def cut(text):
    """The chapters of mechanics.md, and where each of its headings went."""
    marks = iter(CUTS + [(None, None, None)])
    mark, following, following_title = next(marks)
    chapters, where, chapter = {}, {}, None
    for line, prose in outside_code(text.splitlines()):
        if prose and mark and line.startswith(mark):
            chapter, title = following, following_title
            again = chapter in chapters
            body = chapters.setdefault(chapter, [])
            while body and not body[-1]:
                body.pop()
            body += (["", f"## {title}", ""] if again else [f"# {title}"] + ([] if mark.startswith("## ") else [""]))
            where[anchor(title)] = (chapter, anchor(title) if again else "")
            mark, following, following_title = next(marks)
            if line.startswith("## "):
                continue
            line = line.removeprefix(f"**{title}.** ")
        elif prose and re.match(r"##+ ", line):
            if line.startswith("## "):
                sys.exit(f"mechanics.md has a new part, give it a chapter in CUTS: {line}")
            line = line[1:]
            where[anchor(line.lstrip("#"))] = (chapter, anchor(line.lstrip("#")))
        if chapter:
            chapters[chapter].append(line)
    if mark:
        sys.exit(f"mechanics.md has no line any more that begins with: {mark}")
    return {name: "\n".join(lines).rstrip() + "\n" for name, lines in chapters.items()}, where


def quoted(text, chapter, where):
    """Makes links of the headings that the page named in quotation marks."""
    parts = re.split(r"(^```.*?^```$)", text, flags=re.MULTILINE | re.DOTALL)
    for title in [title for _, _, title in CUTS] + ["The hours of the people"]:
        if where[anchor(title)] != (chapter, ""):
            named = rf'"{r"\s+".join(map(re.escape, title.split()))}"'
            for i in range(0, len(parts), 2):
                parts[i] = re.sub(named, f"[{title}](#{anchor(title)})", parts[i])
    return "".join(parts)


def main():
    old = ROOT / OLD
    new = ROOT / NEW
    pages = {path.stem: path.read_text() for path in sorted(old.glob("*.md"))}
    mechanics = pages.pop("mechanics", "")
    if SIGNPOST in mechanics:
        mechanics = ""
    where = {}
    texts = {}  # chapter -> its text, and the file that its links were written in
    if mechanics:
        chapters, where = cut(mechanics)
        for name, text in chapters.items():
            for chapter, before, after in WORDS:
                if chapter == name:
                    if before not in text:
                        print(f"look at {name}.md, these words were not found: {before.strip()[:70]}")
                    text = text.replace(before, after)
            texts[name] = (quoted(text, name, where), f"{OLD}/mechanics.md")
    for name, text in pages.items():
        if name not in TITLES:
            print(f"a new page, give it a title in TITLES and a line in SUMMARY.md: {name}.md")
        if name in ELSEWHERE:
            begin, end, instead = ELSEWHERE[name]
            before, _, rest = text.partition(begin)
            part, _, after = rest.partition(end)
            if len(part.strip().splitlines()) != KNOWN[name]:
                print(f"look at {name}.md, this part has changed and stands in the book by hand: {begin}")
            text = f"{before}{instead}{end}{after}"
        texts[name] = (text, f"{OLD}/{name}.md")

    def goes_to(path, place, meant):
        """The new path and heading of a page of docs/design."""
        name = Path(path).stem
        if name != "mechanics":
            return f"{NEW}/{name}.md", place
        if place in where:
            chapter, place = where[place]
            return f"{NEW}/{chapter}.md", place
        if place and where:
            print(f"nobody knows the heading {path}#{place}")
        return f"{NEW}/{meant}.md", ""

    def follow(text, was, now):
        """Corrects what a text that was at one path and is now at another says about files."""
        meant = MEANT.get(was, "README")

        def link(match):
            label, target = match.groups()
            if re.match(r"[a-z]+:", target) or (was == now and OLD not in target):
                return match[0]
            path, _, place = target.partition("#")
            path = os.path.normpath(os.path.join(os.path.dirname(was), path)) if path else was
            # A place in a chapter that was cut out of the same page.
            if re.fullmatch(rf"{OLD}/[\w-]+\.md", path):
                path, place = goes_to(path, place, meant)
                if re.fullmatch(r"`?[\w/-]+\.md`?", label):
                    label = TITLES[Path(path).stem]
            elif path.startswith(OLD):
                path = NEW + path[len(OLD):]
            slash = "/" if target.partition("#")[0].endswith("/") else ""
            path = "" if path == now else os.path.relpath(path, os.path.dirname(now) or ".") + slash
            return f"[{label}]({path}{'#' + place if place else ''})"

        text = re.sub(r"\[([^\]]*)\]\(([^)\s]+)\)", link, text)
        return re.sub(rf"{OLD}/([\w-]+)\.md", lambda match: goes_to(match[0], "", meant)[0], text)

    new.mkdir(parents=True, exist_ok=True)
    for name, (text, was) in texts.items():
        (new / f"{name}.md").write_text(follow(text, was, f"{NEW}/{name}.md"))
    for name in pages:
        (old / f"{name}.md").unlink()
    if mechanics:
        (old / "mechanics.md").write_text(signpost())

    files = subprocess.run(["git", "ls-files", "-z"], cwd=ROOT, capture_output=True, text=True, check=True)
    for path in files.stdout.split("\0"):
        file = ROOT / path
        if (
            path.startswith((OLD, "docs/book/")) or path in ("scripts/split_design.py", "tests/test_book.py")
            or file.suffix not in (".md", ".gd", ".py", ".sh", ".toml", ".json") or not file.is_file()
        ):
            continue
        text = file.read_text()
        if OLD in text:
            print(f"corrected {path}")
            file.write_text(follow(text, path, path))
    print(f"{len(texts)} chapters written")


def signpost():
    """What stays in docs/design/mechanics.md."""
    lines = [
        "# The design has moved", "", f"{SIGNPOST} [Making it](../book/src/making/README.md) has everything that",
        "stood here, cut into chapters. Nothing belongs on this page any more: change the chapter.", "",
        "| What stood here | Where it is now |", "| --- | --- |",
    ]
    for mark, chapter, title in CUTS:
        first = next(c for c in CUTS if c[1] == chapter)[0] == mark
        place = "" if first else f"#{anchor(title)}"
        lines.append(f"| {title} | [{chapter}.md](../book/src/making/{chapter}.md{place}) |")
    return "\n".join(lines) + "\n"


if __name__ == "__main__":
    main()
