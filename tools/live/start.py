"""From a fresh copy of the project to the running game: `nokomon-live start`.

Usage: nokomon-live start [--no-ears] [--no-browser] [--home-network | --proxy ADDRESS [--no-code]] [--reports] [--port 8765] [--home FOLDER]

Fetches what is needed, builds the game once, starts the workshop, opens the game in the browser and
says how an agent is connected. The next time everything is there, and it takes a few seconds.

Everything that is fetched is compared with its checksum before it is used, and lies in the folder of
the workshop, ~/.local/state/nokomon-live unless told otherwise. Nothing is installed, nothing needs a
password or a key, and no file of the project is changed. To be rid of it all, delete that folder.
"""
import argparse
from datetime import datetime
import hashlib
import http.client
import io
import json
import os
from pathlib import Path
import platform
import re
import shlex
import shutil
import signal
import ssl
import subprocess
import sys
import tarfile
import time
import tomllib
import urllib.request
import webbrowser
import zipfile

from checkout import Checkout, GitError
import private_paths
from private_paths import private, private_home, separate

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
DOOR = HERE / "nokomon-live"
PORT = 8765
OLDEST_GIT = (2, 40)  # The first that can bring two changes together without touching a folder.

# --- What is fetched ----------------------------------------------------------------
# tests/test_live_start.py compares these with scripts/build_game.sh and the checks.

GODOT = "4.7.1"
GODOT_FROM = f"https://github.com/godotengine/godot/releases/download/{GODOT}-stable/"
# System and processor -> the archive, and the program in it. Their sha512 match SHA512-SUMS.txt of the release.
MAC_EDITOR = {
    "file": "Godot_v4.7.1-stable_macos.universal.zip",
    "sha256": "897cb7f9799796c717ae75f31446aed883dc92b1d6c3b33d893cc7843fff2fa9",
    "program": "Godot.app/Contents/MacOS/Godot",
}
EDITORS = {
    ("Darwin", "arm64"): MAC_EDITOR,
    ("Darwin", "x86_64"): MAC_EDITOR,
    ("Linux", "arm64"): {
        "file": "Godot_v4.7.1-stable_linux.arm64.zip",
        "sha256": "8f527179cd4ae58b402fa265fe817dc505e5b6b14574f309efe57113be562ac1",
        "program": "Godot_v4.7.1-stable_linux.arm64",
    },
    ("Linux", "x86_64"): {
        "file": "Godot_v4.7.1-stable_linux.x86_64.zip",
        "sha256": "c7ff14fd28472c8d4f193043de30278dcf7e5241a1dcf7566b02e27addaa33ba",
        "program": "Godot_v4.7.1-stable_linux.x86_64",
    },
    # On Windows this program starts the other one in the archive, and passes on what it prints.
    ("Windows", "arm64"): {
        "file": "Godot_v4.7.1-stable_windows_arm64.exe.zip",
        "sha256": "d9cdf49102092a2b6db4c5929002628d16eca3d7226afca2b1d03431a0a1e64b",
        "program": "Godot_v4.7.1-stable_windows_arm64_console.exe",
    },
    ("Windows", "x86_64"): {
        "file": "Godot_v4.7.1-stable_win64.exe.zip",
        "sha256": "c7a289051eaefb460b0106b60e9cd5bee0ef55fd102dcb2bed1eb356cf3d90a1",
        "program": "Godot_v4.7.1-stable_win64_console.exe",
    },
}
# Of the archive with all export templates, 1.3 GB, only this one is read: 10 MB.
TEMPLATES = f"Godot_v{GODOT}-stable_export_templates.tpz"
TEMPLATE = {
    "file": "web_nothreads_release.zip",
    "sha256": "b7b7d7da29fc6cc2f4934fdd26cc571a40e7af57f716ea3eb7e18da720dae28a",
}

PXL = "0.14.1"
PXL_FROM = f"https://github.com/scbrown/pixelsrc/releases/download/v{PXL}/"
DRAWERS = {
    ("Darwin", "arm64"): {
        "file": "pxl-v0.14.1-aarch64-apple-darwin.tar.gz",
        "sha256": "e1c2c5f8bbbd549972598137762f587a94dee7d55442fc3fd0361cc01d101f7a",
    },
    ("Darwin", "x86_64"): {
        "file": "pxl-v0.14.1-x86_64-apple-darwin.tar.gz",
        "sha256": "6f68814d398fdf4e4a96f8cce780102042d259097d5022c798af4cd2e72d852c",
    },
    ("Linux", "arm64"): {
        "file": "pxl-v0.14.1-aarch64-unknown-linux-gnu.tar.gz",
        "sha256": "0278be09152bdc824fe737a3cd30c993a3b6a339fbca1ee6b246507053745633",
    },
    ("Linux", "x86_64"): {
        "file": "pxl-v0.14.1-x86_64-unknown-linux-gnu.tar.gz",
        "sha256": "713bee5fd0c07af02065569efca2c8a6387afcd74b8adf103abd7c1eff29a348",
    },
    ("Windows", "arm64"): {
        "file": "pxl-v0.14.1-aarch64-pc-windows-msvc.zip",
        "sha256": "83e446d29f779991b8a3eddcb35677dfe26d71c75c3e7dac4e13cdee9a18dae5",
    },
    ("Windows", "x86_64"): {
        "file": "pxl-v0.14.1-x86_64-pc-windows-msvc.zip",
        "sha256": "acaa5607a5c381042ee1aeda1a591f379af7f788b4093640e36988f181ef40ab",
    },
}

# The recogniser that writes down what somebody says. Its packages are in ears/uv.lock, each with its checksum.
EARS_FROM = "https://huggingface.co/Systran/faster-whisper-base.en/resolve/3d3d5dee26484f91867d81cb899cfcf72b96be6c/"
EARS = [
    {
        "file": "config.json",
        "sha256": "f3bc3821e9fc76a27bae538e11ae5b677dcdd352b4600429ce7951d398569aeb",
    },
    {
        "file": "tokenizer.json",
        "sha256": "929c5252409436dce1b38a75d1abbcb5e132d170d8e324e4e04ed915fa2d22df",
    },
    {
        "file": "vocabulary.txt",
        "sha256": "ff77588746d3a2595d32ab5b69ffd7b95ce2441ac57533cb66fc3eb575a115cf",
    },
    {
        "file": "model.bin",
        "sha256": "2a166925539a16005f14ff328359f9b9adb9dc4fb631bb3b227526862e93e2ef",
    },
]


class Trouble(Exception):
    """What is wrong, and what whoever started it can do."""


def say(words):
    print(words, flush=True)


def machine():
    """This computer as in the tables above."""
    processor = platform.machine().lower()
    return platform.system(), {"amd64": "x86_64", "aarch64": "arm64"}.get(processor, processor)


# --- Fetching -----------------------------------------------------------------------

def _trust():
    trust = ssl.create_default_context()
    # The Python of python.org knows no certificates on a Mac until somebody runs a program for it.
    if sys.platform == "darwin" and Path("/etc/ssl/cert.pem").exists():
        trust.load_verify_locations("/etc/ssl/cert.pem")
    return trust


def ask(address, part=None):
    """Open an address. `part` is the first and the last byte that is wanted."""
    headers = {"User-Agent": "nokomon-live"} | ({"Range": f"bytes={part[0]}-{part[1]}"} if part else {})
    for again in (2, 5, None):
        try:
            return urllib.request.urlopen(urllib.request.Request(address, headers=headers), timeout=60, context=_trust())
        except OSError as error:
            if again is None or getattr(error, "code", 500) < 500:
                raise Trouble(f"{address}\ncannot be fetched ({error}). Is this computer online? Then start again") from error
            time.sleep(again)


def _compare(one, found):
    if found != one["sha256"]:
        raise Trouble(f"{one['file']} is not what it should be: its checksum is {found} and not {one['sha256']}. "
                      "It was thrown away. Start again; if it stays like this, tell the project")


def fetch(place, one, folder):
    """Fetch a file of the tables above, and leave it in the folder only if its checksum is right."""
    file = folder / one["file"]
    if file.is_file():
        return file
    folder.mkdir(parents=True, exist_ok=True)
    new, digest, done, told = file.with_name(file.name + ".new"), hashlib.sha256(), 0, time.monotonic()
    try:
        with ask(place + file.name) as answer, open(new, "wb") as out:
            size = int(answer.headers.get("Content-Length") or 0)
            say(f"  fetch {file.name}" + (f", {size / 1e6:.0f} MB" if size > 1e6 else ""))
            while data := answer.read(1 << 18):
                out.write(data)
                digest.update(data)
                done += len(data)
                if size and time.monotonic() - told > 10:
                    told = time.monotonic()
                    say(f"    {done * 100 // size} %")
        _compare(one, digest.hexdigest())
        new.replace(file)
        return file
    except (OSError, http.client.HTTPException) as error:
        raise Trouble(f"{file.name} broke off ({error}). Start again") from error
    finally:
        new.unlink(missing_ok=True)


class FarFile(io.RawIOBase):
    """A file on a server of which only the parts that are read are fetched."""

    def __init__(self, address):
        self.at = 0
        with ask(address, (0, 0)) as answer:
            # Where it really lies: asked once, and not for every part.
            self.address, whole = answer.geturl(), answer.headers.get("Content-Range", "")
        if not whole:
            raise Trouble(f"{address}\ncannot be read in parts. Is there a proxy in between?")
        self.size = int(whole.rpartition("/")[2])

    def readable(self):
        return True

    def seekable(self):
        return True

    def tell(self):
        return self.at

    def seek(self, offset, whence=0):
        self.at = offset + (0, self.at, self.size)[whence]
        return self.at

    def readinto(self, room):
        last = min(self.size, self.at + len(room)) - 1
        if last < self.at:
            return 0
        with ask(self.address, (self.at, last)) as answer:
            data = answer.read()
        room[:len(data)] = data
        self.at += len(data)
        return len(data)


def engine_data(tools, system=None):
    """What tells the engine to keep its settings and export templates in the folder of the workshop, and the folder of
    its own in there. A Mac knows no XDG_ names: there only HOME counts, and the folder is Library/Application Support."""
    own, system = tools / "xdg", system or platform.system()
    told = dict.fromkeys(("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"), str(own))
    if system == "Darwin":
        return told | {"HOME": str(own)}, own / "Library/Application Support/Godot"
    if system == "Windows":
        return told | dict.fromkeys(("APPDATA", "LOCALAPPDATA"), str(own)), own / "Godot"
    return told, own / "godot"


def get_editor(tools):
    """Godot, which builds the game and runs its tests."""
    editor, folder = EDITORS[machine()], tools / f"godot-{GODOT}"
    if not folder.is_dir():
        packed = fetch(GODOT_FROM, editor, tools)
        _unpack(packed, folder)
        packed.unlink()
    template = engine_data(tools)[1] / f"export_templates/{GODOT}.stable" / TEMPLATE["file"]
    if not template.is_file():
        say("  fetch what makes a page of the game, 10 MB")
        with zipfile.ZipFile(io.BufferedReader(FarFile(GODOT_FROM + TEMPLATES), 1 << 22)) as files:
            data = files.read("templates/" + TEMPLATE["file"])
        _compare(TEMPLATE, hashlib.sha256(data).hexdigest())
        template.parent.mkdir(parents=True, exist_ok=True)
        new = template.with_suffix(".new")
        new.write_bytes(data)
        new.replace(template)
    return folder / editor["program"]


def get_drawer(tools):
    """Pixelsrc, which makes pictures of the text files in art/pxl/."""
    folder = tools / f"pixelsrc-{PXL}"
    if not folder.is_dir():
        packed = fetch(PXL_FROM, DRAWERS[machine()], tools)
        _unpack(packed, folder)
        packed.unlink()
    return folder / ("pxl.exe" if os.name == "nt" else "pxl")


def _unpack(packed, folder):
    """All or nothing: the folder is there only when everything is in it."""
    new = folder.with_name(folder.name + ".new")
    shutil.rmtree(new, ignore_errors=True)
    if packed.name.endswith(".tar.gz"):
        with tarfile.open(packed) as files:
            files.extractall(new, filter="data")
    else:
        with zipfile.ZipFile(packed) as files:
            files.extractall(new)
            for one in files.infolist():  # which zipfile leaves out
                if one.external_attr >> 16 & 0o111 and not one.is_dir():
                    (new / one.filename).chmod(0o755)
    new.replace(folder)


def get_ears(tools):
    """What writes down what somebody says: where its packages are, and its model. It needs no key and tells nobody."""
    lock, model = HERE / "ears/uv.lock", tools / "ears-base.en"
    version = f"{sys.version_info[0]}.{sys.version_info[1]}"
    folder = tools / f"ears-{version}-{hashlib.sha256(lock.read_bytes()).hexdigest()[:8]}"
    if not folder.is_dir():
        say("  fetch the recogniser of speech, about 120 MB. It is quiet meanwhile")
        new = folder.with_name(folder.name + ".new")
        shutil.rmtree(new, ignore_errors=True)
        if _quiet([sys.executable, "-m", "venv", str(new)]).returncode:
            shutil.rmtree(new, ignore_errors=True)
            raise Trouble("Python cannot make a folder for packages here. On Debian and Ubuntu this helps: sudo apt install python3-venv")
        # The lock names every package that is needed, so pip has nothing to look for by itself.
        packages = [one for one in tomllib.loads(lock.read_text(encoding="utf-8"))["package"] if "wheels" in one]
        wanted = new / "packages.txt"
        wanted.write_text("".join(" ".join([one["name"] + "==" + one["version"], *("--hash=" + wheel["hash"] for wheel in one["wheels"])]) + "\n"
                                  for one in packages), encoding="utf-8")
        python = new / ("Scripts/python.exe" if os.name == "nt" else "bin/python")
        done = _quiet([str(python), "-m", "pip", "install", "--quiet", "--disable-pip-version-check", "--no-input", "--no-cache-dir",
                       "--no-deps", "--require-hashes", "--only-binary", ":all:", "-r", str(wanted)])
        if done.returncode:
            shutil.rmtree(new, ignore_errors=True)
            said = [line for line in done.stdout.splitlines() if "ERROR" in line]
            raise Trouble(f"the packages of the recogniser do not fit this computer or did not arrive ({' '.join(said)[:300]})")
        new.replace(folder)
    for one in EARS:
        fetch(EARS_FROM, one, model)
    return next(folder.rglob("site-packages")), model


def _quiet(command):
    return subprocess.run(command, stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")


# --- The game -----------------------------------------------------------------------

def folder_for_builds(project, home, commit):
    """The project as it is in this commit, beside the one that somebody may be working in. `keep` uses the
    same folder, so it finds the pictures and sounds that the engine has imported here."""
    folder = home / "keep"
    if not (folder / ".git").exists():
        project.git("worktree", "prune")
        project.git("worktree", "add", "--quiet", "--detach", str(folder), commit)
    copy = Checkout.beside(project, folder, "", commit)
    copy.git("checkout", "--quiet", "--force", "--detach", commit)
    copy.git("clean", "--quiet", "-fd")
    return copy.folder


# Lies in every build that was made here, with the name of its folder. What has none is somebody else's.
OURS = ".made-by-nokomon-live"


def is_ours(folder):
    try:
        return not folder.is_symlink() and not folder.is_junction() and (folder / OURS).read_text(encoding="utf-8") == folder.name
    except (OSError, ValueError):
        return False


def throw_away(folder):
    """A build that was made here. If this is cut off, what is left cannot be taken for a build and is still ours."""
    for one in sorted(folder.iterdir(), key=lambda one: (one.name == OURS, one.name != "index.html")):
        if one.is_dir() and not one.is_symlink():
            shutil.rmtree(one)
        else:
            one.unlink()
    folder.rmdir()


def make_way(folder):
    """Nothing lies where a build is going to be. What was not made here is put aside and not thrown away."""
    if is_ours(folder):
        throw_away(folder)
    elif folder.exists():
        folder.replace(folder.with_name(f"{folder.name}-{datetime.now():%Y%m%d-%H%M%S-%f}"))


def only(page):
    """The build that is used from now on. The others that were made here are of no use any more, at 42 MB each."""
    for folder in list(page.parent.iterdir()):
        if folder != page and is_ours(folder):
            try:
                throw_away(folder)
            except OSError as error:  # The game can be played all the same, and the next start tries again.
                say(f"  an older build is still there: {error}")
    return page


def build(project, home, tools, godot, commit):
    """Prefer a checked build supplied for this start, otherwise export once."""
    supplied = home / "game" / commit[:12]
    # With reports there are private files in the home. Then nothing in it is served, and the builds lie beside it.
    made = private(home.with_name(home.name + "-web")) / commit[:12] if private_paths.takes_reports else supplied
    separate(home, made)
    home.mkdir(mode=0o700, parents=True, exist_ok=True)
    if made != supplied and all(private(supplied / name).is_file() for name in ("index.html", "index.pck", "index.js", "index.wasm")):
        # A new export can replace the same commit. Refresh a separate copy, never
        # serve from the private home or mix old files into the caller's build.
        page = private(made.with_name("checked-" + made.name))
        made.parent.mkdir(mode=0o700, parents=True, exist_ok=True)

        def check_entries(folder, names):
            for name in names:
                private(Path(folder) / name)
            return [OURS]

        make_way(page)
        page.mkdir(mode=0o700)
        (page / OURS).write_text(page.name, encoding="utf-8")  # First, so that a copy that is cut off is known as ours.
        return only(shutil.copytree(supplied, page, symlinks=True, ignore=check_entries, dirs_exist_ok=True))
    private(made / "index.html")
    if (made / "index.html").is_file():
        return only(made)
    say("Build the game. This happens once and takes a few minutes")
    folder, log = folder_for_builds(project, home, commit), home / "build.log"
    environment = os.environ | engine_data(tools)[0]
    for name in ("DISPLAY", "WAYLAND_DISPLAY"):  # Then not even an error opens a window.
        environment.pop(name, None)

    def run(*words):
        with open(log, "a", encoding="utf-8") as file:
            begun = file.tell()
            try:
                status = subprocess.run([str(godot), "--headless", "--path", ".", *words], cwd=folder, env=environment, stdin=subprocess.DEVNULL,
                                        stdout=file, stderr=subprocess.STDOUT, timeout=1800).returncode
            except subprocess.TimeoutExpired:
                status = "no end after half an hour"
        # The engine can tell of an error and still end as if all were well.
        said = log.read_bytes()[begun:].decode(errors="replace")
        return status == 0 and "ERROR" not in said

    log.unlink(missing_ok=True)
    say("  prepare the pictures and sounds")
    if not (folder / ".godot/imported").is_dir():
        # The first time it reads scripts before the pictures that they use are ready, and says so. Only the second counts.
        run("--editor", "--import", "--quit")
    good = run("--editor", "--import", "--quit")
    say("  make the page")
    new = folder / "build/web"
    shutil.rmtree(new, ignore_errors=True)
    new.mkdir(parents=True)
    (folder / "build/.gdignore").touch()
    if not (good and run("--export-release", "Web", "build/web/index.html") and (new / "index.pck").is_file()):
        raise Trouble(f"the game could not be built. {log} says why; whoever helps you needs that file")
    made.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    make_way(made)
    (new / OURS).write_text(made.name, encoding="utf-8")
    shutil.move(new, made)
    return only(made)


def changes_in(home):
    listed = home / "changes.json"
    return json.loads(listed.read_text(encoding="utf-8")) if listed.exists() else []


def open_work(home, checkout):
    """What would be lost if the checkout of the workshop began anew: how many changes, and files that are no change yet."""
    return sum(change["state"] == "open" for change in changes_in(home)), checkout.dirty()


def choose_base(project, home):
    """The commit that the game is built of: the present one, or that of the open changes from before."""
    project.take_along(home)
    present, folder = project.git("rev-parse", "HEAD"), home / "checkout"
    if not (folder / ".git").exists():
        return present
    where = Path((folder / ".git").read_text(encoding="utf-8").strip().removeprefix("gitdir: "))
    shared = Path(project.git("rev-parse", "--path-format=absolute", "--git-common-dir")).resolve()
    if where.resolve().parent != shared / "worktrees":
        if where.exists():
            raise Trouble(f"The workshop in {home} belongs to another copy of the project, the one in {where.parents[2]}.\n"
                          "Start it there, or give this copy a folder of its own with --home FOLDER")
        aside = home / f"before-{datetime.now():%Y%m%d-%H%M%S}"
        aside.mkdir()
        for name in ("checkout", "keep", "changes.json", "rooms"):
            if (home / name).exists():
                (home / name).replace(aside / name)
        say(f"The copy of the project that was used before is gone. What the workshop had made of it is now in {aside}")
        return present
    checkout = Checkout.beside(project, folder, "", present)
    base = project.git("merge-base", present, checkout.head)
    if base == present:
        return present
    # Other players may have rooms of their own, which began at the same version. The first one is the last to go on,
    # so that this begins again if it is interrupted.
    rooms = sorted(path.parent.parent for path in home.glob("rooms/*/checkout/.git"))
    places = [(room, Checkout.beside(project, room / "checkout", "", present)) for room in rooms] + [(home, checkout)]
    work = [(*open_work(*place), place[1].folder) for place in places]
    count, unsaved = sum(count for count, _, _ in work), [str(where) for _, files, where in work if files]
    if count or unsaved:
        what = f"{count} open change{'' if count == 1 else 's'}" if count else f"changed files in {' and '.join(unsaved)}"
        say(f"There is a newer version of the project, but also {what}. So this goes on with the version from before.\n"
            "Keep or drop what is open, and start again to get the new one")
        return base
    files = [change["kept_in"] for place, _ in places for change in changes_in(place) if change.get("only_file")]
    if files:
        say("This is the newest version of the game. What you kept as a file is in it only if the project has taken it. You still have it:\n  "
            + "\n  ".join(dict.fromkeys(files)))
    for place, checkout in places:
        now = f"{datetime.now():%Y%m%d-%H%M%S}"
        checkout.git("checkout", "--quiet", "-B", f"live/{now}" if place == home else f"live/{place.name}-{now}", present)
        if (place / "changes.json").exists():  # All of them are kept or undone, and belong to the version from before.
            (place / "changes.json").replace(place / f"changes-{now}.json")
    return present


# --- The workshop -------------------------------------------------------------------

def is_running(home):
    """Whether a workshop with this folder answers."""
    try:
        port, token = int((home / "port").read_text()), (home / "token").read_text().strip()
        line = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
        line.request("POST", "/agent/games", "{}", {"Authorization": f"Bearer {token}"})
        return json.loads(line.getresponse().read()).get("ok") is True
    except (OSError, http.client.HTTPException, ValueError):
        return False


def quoted(words):
    """A line that can be copied into the shell of this computer."""
    return subprocess.list2cmdline(words) if os.name == "nt" else shlex.join(words)


FIRST_WORDS = "Listen to the player of Nokomon with live_listen, and do what they wish for in the game."


def lines_for_agents(home):
    """What somebody copies to connect an agent, and the file for every other client."""
    checkout, settings = home / "checkout", home / "mcp.json"
    door, place = [sys.executable, str(DOOR), "mcp"], {"NOKOMON_LIVE_HOME": str(home)}
    settings.write_text(json.dumps({"mcpServers": {"nokomon-live": {"command": door[0], "args": door[1:], "env": place}}}, indent=2) + "\n",
                        encoding="utf-8")
    go = quoted(["cd", str(checkout)])
    return f"""
Your agent. Open a second window like this one, and copy the lines for the one that you have:

  Claude Code
    {go}
    {quoted(["claude", FIRST_WORDS, "--mcp-config", str(settings), "--allowedTools", "mcp__nokomon-live", "--permission-mode", "acceptEdits"])}

  Codex
    {quoted(["codex", "mcp", "add", "nokomon-live", "--env", f"NOKOMON_LIVE_HOME={home}", "--", *door])}
    {quoted(["codex", "-C", str(checkout), FIRST_WORDS])}

  Any other agent with MCP
    its settings are in {settings}
    use live_get and live_put to edit from your own folder, or edit directly in {checkout} if allowed
"""


def tell(home, browser):
    port, code = (home / "port").read_text().strip(), (home / "code").read_text().strip()
    address = f"http://127.0.0.1:{port}/#code={code}"
    say(f"\nThe game is ready:  {address}")
    say(lines_for_agents(home))
    say("In the game press Enter and write, or hold V and speak.")
    # Where there is no screen, Python would open a browser made of text in this very window.
    if browser and (sys.platform in ("darwin", "win32") or os.environ.get("DISPLAY") or os.environ.get("WAYLAND_DISPLAY")):
        webbrowser.open(address)


def check_computer():
    if machine() not in EDITORS:
        raise Trouble(f"There is no Godot or Pixelsrc for this computer ({' '.join(machine())})")
    try:
        said = subprocess.run(["git", "--version"], capture_output=True, text=True).stdout
    except FileNotFoundError:
        said = ""
    found = re.search(r"(\d+)\.(\d+)", said)
    if not found or tuple(map(int, found.groups())) < OLDEST_GIT:
        raise Trouble(f"This needs git {'.'.join(map(str, OLDEST_GIT))} or newer, and here is {said.strip() or 'none'}. "
                      "https://git-scm.com/downloads has it")
    # Git for Windows changes the ends of lines, unless told otherwise. Only what is started here is told.
    count = int(os.environ.get("GIT_CONFIG_COUNT") or 0)
    os.environ |= {"GIT_CONFIG_COUNT": str(count + 1), f"GIT_CONFIG_KEY_{count}": "core.autocrlf", f"GIT_CONFIG_VALUE_{count}": "false"}


def start(options):
    private_paths.takes_reports = options.reports
    home, browser = private_home(options.home.expanduser()).resolve(), not options.no_browser
    if is_running(home):
        say("The workshop is running already.")
        tell(home, browser)
        return 0
    check_computer()
    home.mkdir(parents=True, exist_ok=True, mode=0o700)
    tools, project = home / "tools", Checkout(PROJECT)
    base = choose_base(project, home)
    say("Get the tools. The first time this takes a few minutes")
    pxl, godot = get_drawer(tools), get_editor(tools)
    environment = os.environ | {"PYTHONUTF8": "1", "PYTHONUNBUFFERED": "1"}
    if not options.no_ears:
        try:
            packages, model = get_ears(tools)
            environment |= {"PYTHONPATH": os.pathsep.join(filter(None, (str(packages), os.environ.get("PYTHONPATH")))),
                            "NOKOMON_EARS_MODEL": os.environ.get("NOKOMON_EARS_MODEL") or str(model),
                            # A graphics card needs more packages, which voice.md names. Without them it is not even tried.
                            "CUDA_VISIBLE_DEVICES": os.environ.get("CUDA_VISIBLE_DEVICES", "")}
        except Trouble as trouble:
            say(f"The workshop will not hear you, but everything can be written: {trouble}")
    page = build(project, home, tools, godot, base)
    say("Start the workshop")
    (home / "port").unlink(missing_ok=True)
    command = [sys.executable, str(HERE / "workshop.py"), "--build", str(page), "--base", base, "--home", str(home),
               "--pxl", str(pxl), "--godot", str(godot), "--port", str(options.port)]
    workshop = subprocess.Popen([*command, *(["--home-network"] if options.home_network else []), *(["--proxy", options.proxy] if options.proxy else []),
                                 *(["--no-code"] if options.no_code else []),
                                 *(["--agent-comes"] if options.agent_comes else []),
                                 *(["--reports"] if options.reports else [])], env=environment, stdout=subprocess.PIPE, text=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(1))  # Then the workshop ends, too.
    try:
        # It says where it is once it listens. If it cannot, it has said why.
        if not any(line.startswith("Agents come in by") for line in iter(workshop.stdout.readline, "")):
            return workshop.wait() or 1
        tell(home, browser)
        say("Leave this window open while you play. Ctrl+C ends the workshop; what is changed stays.\n")
        for line in workshop.stdout:
            say(line.rstrip())
        return workshop.wait()
    except KeyboardInterrupt:
        close(workshop)
        say("\nThe workshop is closed. The same command starts it again.")
        return 0
    finally:
        if workshop.poll() is None:
            workshop.terminate()


def close(workshop, seconds=20):
    """Ctrl+C reaches the workshop as well, and it ends by itself. If it has not ended after a while, it is told to."""
    try:
        workshop.wait(seconds)
    except subprocess.TimeoutExpired:
        workshop.terminate()
        workshop.wait(seconds)


def main(words, home):
    parser = argparse.ArgumentParser(prog="nokomon-live start", description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
                                     usage=argparse.SUPPRESS)
    parser.add_argument("--no-ears", action="store_true", help="do not fetch the recogniser of speech, 280 MB; then you write")
    parser.add_argument("--no-browser", action="store_true", help="only say where the game is")
    parser.add_argument("--home-network", action="store_true", help="let the devices of the home network in; without it only this computer")
    parser.add_argument("--proxy", metavar="ADDRESS", help="let in only the web server with this address, which passes the devices of the home network on")
    parser.add_argument("--no-code", action="store_true", help="let every device in that comes by way of --proxy, without a code")
    parser.add_argument("--agent-comes", action="store_true", help="somebody sees to it that an agent comes when a player speaks, so the player is told that")
    parser.add_argument("--reports", action="store_true", help="take bug reports from the game for the agent; without it the workshop has nothing to do with them")
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument("--home", type=Path, default=home, help="where everything is kept")
    options = parser.parse_args(words)
    if options.no_code and not options.proxy:
        parser.error("--no-code needs --proxy: a workshop that is open to a network by itself keeps its code")
    try:
        return start(options)
    except (Trouble, GitError, OSError) as trouble:
        print(f"\n{trouble}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\nStopped. The same command goes on from here.", file=sys.stderr)
        return 1
