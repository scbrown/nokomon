"""From changes made while playing to a pull request: the nearest tests, the generated files anew."""
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

MOST_TESTS = 8
TEST_SECONDS = 180
# What tells of nothing but itself: these are run for every change of that kind.
FOR_ART = ("test_picture_sources.py", "test_palettes.py", "test_book.py")
FOR_CREATURES = ("test_attachment_points.gd", "test_pixel_creatures.gd", "test_battle_motion.gd")
FOR_DATA = ("test_content.gd", "test_book.py")
ERRORS = re.compile(r"SCRIPT ERROR|Parse Error|Assertion failed|Failed to load script|Can't load script|^FAIL", re.MULTILINE)


def nearest_tests(folder, paths):
    """The names of the tests in tests/ that say most about these files."""
    sources = [path for path in paths if not path.startswith(("assets/gen/", "docs/"))]
    always = []
    if any(path.startswith("art/") for path in sources):
        always += FOR_ART
    if any(path.startswith("art/pxl/creatures/") for path in sources):
        always += FOR_CREATURES
    if any(path.startswith("src/data/") for path in sources):
        always += FOR_DATA
    if any(path.startswith("assets/sound/") for path in sources):
        always += ("test_sounds.py", "test_sound.gd")
    names = {Path(path).stem.removesuffix("_poses") for path in sources}
    tests = Path(folder) / "tests"
    counted = []
    for test in sorted(tests.glob("test_*.*")):
        if test.suffix in (".gd", ".py"):
            text = test.read_text(encoding="utf-8")
            counted.append((-sum(5 * (name in test.name) + min(len(re.findall(rf"\b{name}\b", text, re.IGNORECASE)), 5)
                                 for name in names), test.name))
    near = [name for count, name in sorted(counted) if count]
    return [name for name in dict.fromkeys([*always, *near]) if (tests / name).is_file()][:MOST_TESTS]


def run_tests(folder, paths, godot=None):
    """[(name, "passed", "failed" or "not run", the last lines)] of the nearest tests, one after the other."""
    folder, result = Path(folder), []
    names = nearest_tests(folder, paths)
    polite = ["nice", "-n", "10"] if shutil.which("nice") else []

    def run(command, seconds):
        try:
            done = subprocess.run([*polite, *command], cwd=folder, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, errors="replace", timeout=seconds)
        except subprocess.TimeoutExpired:
            return False, f"no end after {seconds} seconds"
        return done.returncode == 0 and not (command[0] == godot and ERRORS.search(done.stdout)), done.stdout[-1500:]

    godot = godot and shutil.which(godot)
    ready = False
    if godot and any(name.endswith(".gd") for name in names):
        ready, said = run([godot, "--headless", "--path", ".", "--editor", "--import", "--quit"], 600)
        if not ready:
            result.append(("import of the project", "failed", said))
    for name in names:
        if name.endswith(".gd") and not ready:
            result.append((name, "not run", "" if godot else "there is no Godot here"))
            continue
        command = [sys.executable, f"tests/{name}"] if name.endswith(".py") else [
            godot, "--headless", "--path", ".", "--script", f"res://tests/{name}"]
        good, said = run(command, TEST_SECONDS)
        result.append((name, "passed" if good else "failed", said))
    return result


def open_pull_request(checkout, branch, title, body):
    """Push the branch and open the pull request. Returns its address. Tests put another function here."""
    checkout.git("push", "--set-upstream", "origin", branch)
    done = subprocess.run(["gh", "pr", "create", "--head", branch, "--title", title, "--body-file", "-"], cwd=checkout.folder,
                          input=body, capture_output=True, text=True, env=os.environ | {"GH_PROMPT_DISABLED": "1"})
    if done.returncode:
        raise RuntimeError(f"the branch {branch} is pushed, but there is no pull request: {done.stderr.strip()[-400:]}")
    return done.stdout.strip().splitlines()[-1]


def body_of(changes, pictures, tests, repository, before, after):
    """The text of the pull request. `pictures` are paths that differ between two commits."""
    lines = ["Changed while playing, with the live workshop (`tools/live/`), and looked at in the running game.", ""]
    lines += [f"- {change['about']}" for change in changes]
    if pictures and repository:
        lines += ["", "| Picture | Before | After |", "| --- | --- | --- |"]
        for path, was_there, width in pictures:
            shown = [f'<img src="https://github.com/{repository}/raw/{commit}/{path}" width="{width}">' if there else "none"
                     for commit, there in ((before, was_there), (after, True))]
            lines.append(f"| `{path.removeprefix('assets/gen/')}` | {shown[0]} | {shown[1]} |")
    lines += ["", "**Nearest tests**, run before this was opened:", ""]
    lines += [f"- `{name}`: {result}" for name, result, _ in tests] or ["- none is near"]
    return "\n".join(lines) + "\n"
