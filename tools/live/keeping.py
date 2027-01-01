"""From changes made while playing to a pull request: the nearest tests, the generated files anew."""
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time

from checkout import GitError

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


def what_failed(said):
    """Of the output of a test each error once, without the way that led to it."""
    found = [line.strip() for line in said.splitlines() if re.match(r"\s*(SCRIPT ERROR|ERROR|FAIL|\w*Error\b)", line)]
    return "\n".join(dict.fromkeys(found))[:1500] or said[-1500:]


def run_tests(folder, paths, godot=None, tell=lambda step: None):
    """[(name, "passed", "failed" or "not run", the last lines)] of the nearest tests, one after the other.
    `tell` hears how far it is: this can take minutes."""
    folder, result = Path(folder), []
    names = nearest_tests(folder, paths)
    polite = ["nice", "-n", "10"] if shutil.which("nice") else []

    def run(command, seconds):
        try:
            done = subprocess.run([*polite, *command], cwd=folder, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
                                  stderr=subprocess.STDOUT, text=True, errors="replace", timeout=seconds)
        except subprocess.TimeoutExpired:
            return False, f"no end after {seconds} seconds"
        return done.returncode == 0 and not (command[0] == godot and ERRORS.search(done.stdout)), what_failed(done.stdout)

    godot = godot and shutil.which(godot)
    ready = False
    if godot and any(name.endswith(".gd") for name in names):
        tell("get the game ready for the tests")
        ready, said = run([godot, "--headless", "--path", ".", "--editor", "--import", "--quit"], 600)
        if not ready:
            result.append(("import of the project", "failed", said))
    for number, name in enumerate(names, 1):
        tell(f"run the nearest tests, {number} of {len(names)}: {name}")
        if name.endswith(".gd") and not ready:
            result.append((name, "not run", "" if godot else "there is no Godot here"))
            continue
        command = [sys.executable, f"tests/{name}"] if name.endswith(".py") else [
            godot, "--headless", "--path", ".", "--script", f"res://tests/{name}"]
        good, said = run(command, TEST_SECONDS)
        result.append((name, "passed" if good else "failed", said))
    return result


NEEDS_LOGIN = 4  # What gh ends with when a command needs an account.


class NoAccount(Exception):
    """Nobody is known to GitHub here, so there is no pull request. Says what is missing."""


def _gh(folder, *words, given=None):
    return subprocess.run(["gh", *words], cwd=folder, input=given or "", capture_output=True, text=True,
                          env=os.environ | {"GH_PROMPT_DISABLED": "1"})


def _asked(folder, what, *words, given=None):
    done = _gh(folder, *words, given=given)
    if done.returncode:
        raise RuntimeError(f"{what}: {(done.stderr or done.stdout).strip()[-400:]}")
    return done


def open_pull_request(checkout, branch, title, body):
    """Push the branch and open the pull request. Returns its address. Tests put another function here.

    Whoever may not write to the project gets a copy of it under their own name, a fork, and the
    branch goes there. Raises NoAccount if there is no way at all."""
    folder, project = checkout.folder, checkout.repository()
    if not project:
        raise NoAccount("this copy of the project does not come from GitHub")
    if not shutil.which("gh"):
        raise NoAccount("the program gh of GitHub is not here (https://cli.github.com)")
    # `gh auth token` is no answer: it may find an old one in the keyring that the other commands do not use.
    seen = _gh(folder, "repo", "view", project, "--json", "viewerPermission,parent")
    if seen.returncode == NEEDS_LOGIN or "gh auth login" in seen.stderr:
        raise NoAccount("nobody is logged in to GitHub here (gh auth login)")
    if seen.returncode:
        raise RuntimeError(f"{project} cannot be read: {seen.stderr.strip()[-400:]}")
    about = json.loads(seen.stdout)
    head, parent = branch, about.get("parent")
    if about["viewerPermission"] in ("ADMIN", "MAINTAIN", "WRITE"):
        checkout.git("push", "--set-upstream", "origin", branch, far=True)
        if parent:  # The copy came from their own fork.
            head = f"{project.partition('/')[0]}:{branch}"
            project = f"{parent['owner']['login']}/{parent['name']}"
    else:
        # If they have one already, it is named, and it may be called otherwise.
        done = _asked(folder, "there is no fork", "repo", "fork", project, "--clone=false")
        found = re.search(r"([\w.-]+)/([\w.-]+?)(?: already exists|(?:\.git)?\s*$)", (done.stdout.strip() or done.stderr.strip()))
        if not found:
            raise RuntimeError(f"GitHub does not say where the fork is: {(done.stdout + done.stderr).strip()[-200:]}")
        head = f"{found[1]}:{branch}"
        if checkout.git("rev-parse", "--is-shallow-repository") == "true":
            # A fork from long ago would refuse a branch of which the older commits are missing here.
            checkout.git("fetch", "--quiet", "--unshallow", "origin", far=True)
        # The password for git is the one of gh, whatever else is set up on this computer.
        push = ("-c", "credential.helper=", "-c", "credential.helper=!gh auth git-credential", "push",
                f"https://github.com/{found[1]}/{found[2]}.git", f"HEAD:refs/heads/{branch}")
        for wait in (3, 6, 12, None):  # A new fork takes a moment.
            try:
                checkout.git(*push, far=True)
                break
            except GitError:
                if wait is None:
                    raise
                time.sleep(wait)
    done = _asked(folder, f"the branch {head} is pushed, but there is no pull request",
                  "pr", "create", "--repo", project, "--base", "main", "--head", head, "--title", title, "--body-file", "-", given=body)
    return done.stdout.strip().splitlines()[-1]


def write_patch(checkout, main, file, title, body):
    """The same as a file that can be sent to somebody. What it is about stands beside it."""
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_bytes(checkout.git("format-patch", "--stdout", "--binary", f"{main}..HEAD", raw=True))
    file.with_suffix(".md").write_text(f"# {title}\n\n{body}", encoding="utf-8")
    return file


def body_of(changes, pictures, tests, repository, before, after):
    """The text of the pull request. `pictures` are paths that differ between two commits."""
    lines = ["Changed while playing, with the live workshop (`tools/live/`).", ""]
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
