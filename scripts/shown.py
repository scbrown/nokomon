#!/usr/bin/env python3
"""Film the game for its README and its book, and build the book beside the game.

Usage: scripts/shown.py [--godot GODOT] [--jobs 2] [--only NAME...] [--list] [--no-book]

Pictures of the game in the README and in the book are not in the repository, because nobody
remembers to take them again. They are made here from the running game each time the public
page is made, and are shown from there: https://scbrown.github.io/nokomon/shown/NAME. So they
show the same version as the game beside them.

Writes build/shown/ and build/book/, and in build/shown.json what they were made from.
scripts/public_page.py takes both along, and refuses them when the game has changed since. Needs Godot,
ffmpeg and mdbook, and a display or xvfb-run. tests/test_shown.py holds that every name in a
page is one of MOMENTS or STILLS, and that the README has no other pictures.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]
SHOWN = ROOT / "build/shown"
BOOK = ROOT / "build/book"
MADE_FROM = ROOT / "build/shown.json"
# Whatever can change a picture or a page.
SOURCES = ("project.godot", "README.md", "ROADMAP.md", "VISION.md", "assets", "design", "docs", "scripts", "src", "tests/tools")
ADDRESS = "https://scbrown.github.io/nokomon/shown/"
FRAMES_A_SECOND = 15
# Moving pictures: the moments of tests/tools/record_moments.gd.
MOMENTS = ("day", "friend", "battle")
# Still pictures: a tool in tests/tools/ and what it is told after the folder -> the name here, and
# the file that it writes there. A tool that starts DrawSeldom is quick.
STILLS = {
    ("capture_reader_pace", "hand"): {"offer": "8-offer.png"},
    ("capture_weather", "pool-night-glow"): {"glow": "pool-night-glow.png"},
    ("capture_weather", "brassleaf-day", "brassleaf-evening", "brassleaf-night", "brassleaf-rain"): {
        "town-day": "brassleaf-day.png", "town-evening": "brassleaf-evening.png",
        "town-night": "brassleaf-night.png", "town-rain": "brassleaf-rain.png",
    },
}
# From the frames of a moment to one file: 256 colors of its own, and only what has changed.
PALETTE = "split[a][b];[a]palettegen=stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle"


class Failed(Exception):
    """Something to say in one line."""


def fingerprint():
    """What the pictures and the book are made from, as one number."""
    result = hashlib.sha256()
    for source in SOURCES:
        path = ROOT / source
        for file in sorted(path.rglob("*")) if path.is_dir() else [path]:
            # Godot and Python write the others by themselves.
            if file.is_file() and file.suffix not in (".import", ".uid", ".pyc"):
                content = file.read_bytes()
                result.update(f"{file.relative_to(ROOT).as_posix()}:{len(content)}:".encode() + content)
    return result.hexdigest()


def for_the_page():
    """Name -> contents of what the public page takes along. Nothing is old, and nothing is missing."""
    if not MADE_FROM.is_file() or json.loads(MADE_FROM.read_text()) != fingerprint():
        raise Failed("the pictures and the book are not of this version; run scripts/shown.py")
    files = {f"shown/{name}": (SHOWN / name).read_bytes() for name in names()}
    return files | {
        f"book/{file.relative_to(BOOK).as_posix()}": file.read_bytes() for file in sorted(BOOK.rglob("*")) if file.is_file()
    }


def play(godot, tool, *told, size="1280x720"):
    """Run one of the picture tools in the game, on a display of its own if there is none."""
    command = [godot, "--path", str(ROOT), "--resolution", size, "--fixed-fps", "60", "--disable-vsync",
               "--script", f"res://tests/tools/{tool}.gd", "--", *map(str, told)]
    if shutil.which("xvfb-run"):
        command = ["xvfb-run", "-a", "-s", "-screen 0 1280x720x24", *command]
    with tempfile.TemporaryDirectory(prefix="nokomon-shown-") as home:
        done = subprocess.run(command, env={**os.environ, "XDG_DATA_HOME": home}, capture_output=True, text=True, timeout=900)
    if done.returncode:
        raise Failed(f"{tool} {' '.join(map(str, told[1:]))} ended with {done.returncode}: {(done.stdout + done.stderr)[-600:]}")


def moment(godot, name):
    with tempfile.TemporaryDirectory(prefix="nokomon-moment-") as folder:
        play(godot, "record_moments", folder, name, size="640x360")
        frames = len(list(Path(folder).glob("*.png")))
        if frames < FRAMES_A_SECOND:
            raise Failed(f"{name} has only {frames} frames")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-framerate", str(FRAMES_A_SECOND), "-i", f"{folder}/%04d.png",
                        "-vf", PALETTE, "-loop", "0", str(SHOWN / f"{name}.gif")], check=True)
    return [f"{name}.gif"]


def stills(godot, run):
    tool, *told = run
    with tempfile.TemporaryDirectory(prefix="nokomon-stills-") as folder:
        play(godot, tool, folder, *told)
        for name, file in STILLS[run].items():
            shutil.copyfile(Path(folder) / file, SHOWN / f"{name}.png")
    return [f"{name}.png" for name in STILLS[run]]


def names():
    """Every file that a page may show."""
    return [f"{name}.gif" for name in MOMENTS] + [f"{name}.png" for files in STILLS.values() for name in files]


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    parser.add_argument("--jobs", type=int, default=2, help="so many at the same time")
    parser.add_argument("--only", nargs="+", metavar="NAME", help="names without their ending")
    parser.add_argument("--no-book", action="store_true")
    parser.add_argument("--list", action="store_true", help="only say what there is")
    options = parser.parse_args()
    if options.list:
        print("\n".join(names()))
        return 0
    only = set(options.only or [])
    if only - {Path(name).stem for name in names()}:
        parser.error("--list says which names there are")
    jobs = [(moment, name) for name in MOMENTS if not only or name in only]
    jobs += [(stills, run) for run, files in STILLS.items() if not only or only & set(files)]
    whole = not only and not options.no_book
    made_from = fingerprint()
    if whole:
        shutil.rmtree(SHOWN, ignore_errors=True)
    MADE_FROM.unlink(missing_ok=True)
    SHOWN.mkdir(parents=True, exist_ok=True)
    began = time.monotonic()
    try:
        with ThreadPoolExecutor(options.jobs) as pool:
            for files in pool.map(lambda job: job[0](options.godot, job[1]), jobs):
                for file in files:
                    print(f"{(SHOWN / file).stat().st_size:>9} {file}  after {time.monotonic() - began:.0f} s", flush=True)
        if not options.no_book:
            shutil.rmtree(BOOK, ignore_errors=True)
            subprocess.run(["mdbook", "build", str(ROOT / "docs/book")], check=True)
        if whole:
            MADE_FROM.write_text(json.dumps(made_from))
    except (Failed, OSError, subprocess.SubprocessError) as reason:
        print(f"Not all pictures were made: {reason}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
