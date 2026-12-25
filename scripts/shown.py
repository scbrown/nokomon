#!/usr/bin/env python3
"""Film the game for its README and its book, and build the book beside the game.

Usage: scripts/shown.py [--godot GODOT] [--jobs 2] [--only NAME...] [--list] [--no-book]

Pictures of the game in the README and in the book are not in the repository, because nobody
remembers to take them again. They are made here from the running game each time the public
page is made, and are shown from there: https://scbrown.github.io/nokomon/shown/NAME. So they
show the same version as the game beside them.

Writes build/shown/ and build/book/, and in build/shown.json what they were made from.
scripts/public_page.py takes both along, and refuses them when the game has changed since. Needs Godot,
ffmpeg, mdbook and Pillow, and a display or xvfb-run. tests/test_shown.py holds that every name in a
page is one of MOMENTS, STILLS or SHEETS, and that no page for players has other pictures of it.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
from functools import partial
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
# No moving picture is larger than this, so that a page with some of them still comes quickly.
MOST_BYTES = 1_700_000
# Moving pictures: the moments of tests/tools/record_moments.gd.
MOMENTS = (
    "day", "friend", "battle", "feed", "charge", "track", "meadow", "befriend",
    "raft", "cleft", "along", "crown", "herd", "fen", "asks",
)
# Still pictures: a tool in tests/tools/ and what it is told after the folder -> the name here, and
# the file that it writes there. The tool starts DrawSeldom, which makes it quick, and is told
# which pictures are wanted, so that it ends after the last of them.
STILLS = {
    ("capture_asking", "1280", "720"): {"ask": "2-questions.png"},
    ("capture_battle_poses", "blows_1", "blows_3"): {
        "strikes": "strikes-and-is-hit-1.png", "strikes-farmland": "strikes-and-is-hit-3.png",
    },
    ("capture_battle_poses", "worn"): {"worn": "worn.png"},
    ("capture_burrow",): {"den": "11-den.png"},
    ("capture_clinic",): {"wake": "2-wake-at-clinic.png"},
    ("capture_clinic_walk",): {"nests": "2-nests.png", "sanctuary": "4-sanctuary.png"},
    ("capture_controls", "1280x720"): {"touch": "touch-world-1280x720.png"},
    ("capture_cosmetics", "1280", "720"): {"dressed": "friend-and-wild-battle-1280.png"},
    ("capture_encounters", "guardian"): {"hollow": "guardian-1-on-watch.png"},
    ("capture_evening",): {
        "row-undecided": "drove-undecided.png", "row-through": "drove-through-2.png",
        "row-around": "drove-around-2.png", "row-lane": "drove-lane-2.png",
    },
    ("capture_farmland",): {"farmland-sample": "map-closed.png"},
    ("capture_farms",): {"farms-arrival": "1-arrival.png"},
    ("capture_farms", "map"): {"farms-closed": "map-closed.png", "farms-open": "map-open.png"},
    ("capture_handheld",): {"gamepad": "world-letters.png"},
    ("capture_icehouse", "outside", "meeting"): {"icehouse": "1-outside.png", "stoat": "4-comes-with-the-door-shut.png"},
    ("capture_journal", "1280", "720", "half", "full"): {"journal-begun": "half-1-full-page.png", "journal": "full-mossling.png"},
    ("capture_menus",): {
        "start-menu": "1-start-first-time.png", "start-continue": "2-start-continue.png",
        "water-town": "7-closing-town-brassleaf.png", "water-pool": "8-closing-pool-pool.png",
    },
    ("capture_hollow",): {
        "caps-before": "caps-before-1280x720.png", "caps-light": "caps-light-1280x720.png",
        "caps-left": "caps-left-1280x720.png", "caps-sleep": "caps-sleep-1280x720.png",
    },
    ("capture_moving", "lesson"): {"boulder": "5-together.png"},
    ("capture_old_path",): {
        "herd-before": "herd-before-dusk.png", "herd-through": "herd-through-dusk.png",
        "herd-around": "herd-around-dusk.png", "herd-lane": "herd-lane-dusk.png",
    },
    ("capture_party", "1280", "720"): {"outfit": "5-outfit.png"},
    ("capture_reader_pace", "hand"): {"offer": "8-offer.png"},
    ("capture_readiness",): {"corin-waits": "5-corin-would-wait.png"},
    ("capture_satchel",): {"satchel": "satchel-treats.png"},
    ("capture_slag",): {"slag": "1-by-day.png"},
    ("capture_swimming", "evening"): {"ferry": "14-in-the-evening.png"},
    ("capture_tarrier",): {"dog": "3-second-evening.png"},
    ("capture_tracking", "clearing"): {"asleep": "13-asleep.png"},
    ("capture_upright", "1280x720"): {"battle-choice": "battle-1280x720.png", "party": "party-1280x720.png"},
    ("capture_weather",): {
        "glow": "pool-night-glow.png", "pool-choked": "pool-choked.png", "pool-dry": "pool-without-water.png",
        "town-day": "brassleaf-day.png", "town-evening": "brassleaf-evening.png", "town-night": "brassleaf-night.png",
        "town-rain": "brassleaf-rain.png", "town-night-rain": "brassleaf-night-rain.png",
    },
    ("capture_workbench",): {
        "bench-looks": "frazel-looks.png", "bench-form": "new-1-form.png", "bench-missing": "new-2-what-is-missing.png",
        "bench-battle": "new-4-battle.png", "bench-mistakes": "with-an-error.png",
    },
    ("capture_world", "map"): {"map": "map.png"},
}
# Sheets that tests/tools/roadmap_pictures.py puts together from the others -> what they need.
SHEETS = {
    "hours": ("town-day", "town-evening", "town-night", "town-night-rain"),
    "poses": ("strikes", "strikes-farmland"),
}
# Only in the sheets, and on no page by themselves.
PARTS = ("town-night-rain", "strikes-farmland")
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
    if (SHOWN / f"{name}.gif").stat().st_size > MOST_BYTES:
        raise Failed(f"{name} is larger than {MOST_BYTES} bytes")
    return [f"{name}.gif"]


def stills(godot, run):
    tool, *told = run
    with tempfile.TemporaryDirectory(prefix="nokomon-stills-") as folder:
        play(godot, tool, folder, *told, "--only=" + ",".join(Path(file).stem for file in STILLS[run].values()))
        for name, file in STILLS[run].items():
            shutil.copyfile(Path(folder) / file, SHOWN / f"{name}.png")
    return [f"{name}.png" for name in STILLS[run]]


def sheets():
    subprocess.run([sys.executable, str(ROOT / "tests/tools/roadmap_pictures.py"), str(SHOWN)], check=True)
    return [f"{name}.png" for name in SHEETS]


def timed(job):
    """Which files a job has made, and in how many seconds."""
    began = time.monotonic()
    return job(), time.monotonic() - began


def names():
    """Every file that a page may show."""
    alone = [name for files in STILLS.values() for name in files if name not in PARTS]
    return [f"{name}.gif" for name in MOMENTS] + [f"{name}.png" for name in [*alone, *SHEETS]]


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
    wanted_sheets = not only or only & set(SHEETS)
    only |= {part for sheet in only & set(SHEETS) for part in SHEETS[sheet]}
    jobs = [partial(stills, options.godot, run) for run, files in STILLS.items() if not only or only & set(files)]
    jobs += [partial(moment, options.godot, name) for name in MOMENTS if not only or name in only]
    whole = not only and not options.no_book
    made_from = fingerprint()
    if whole:
        shutil.rmtree(SHOWN, ignore_errors=True)
    MADE_FROM.unlink(missing_ok=True)
    SHOWN.mkdir(parents=True, exist_ok=True)
    began = time.monotonic()
    try:
        with ThreadPoolExecutor(options.jobs) as pool:
            for files, seconds in pool.map(timed, jobs):
                made = ", ".join(f"{file} ({(SHOWN / file).stat().st_size // 1000} kB)" for file in files)
                print(f"{seconds:4.0f} s  {made}", flush=True)
        if wanted_sheets:
            print("        " + ", ".join(sheets()))
        print(f"{time.monotonic() - began:4.0f} s  for all of them, {options.jobs} at a time", flush=True)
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
