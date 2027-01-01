"""Private attachments to listen. Only the installed replay tool interprets a report."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import time

from checkout import Checkout, GitError
import engine_process
from private_paths import private, private_home
import wishes

ROOT = Path(__file__).resolve().parents[2]
MOST_BYTES = 2 * 1024 * 1024
CHECK_SECONDS, REPLAY_SECONDS, IMPORT_SECONDS = 25, 100, 1800
checking, importing = threading.Lock(), threading.Lock()


class NotImported(OSError):
    """The pictures and scripts of this commit are not ready, so nothing can be checked or replayed yet."""


def _command(godot, *words):
    return [str(godot or "godot"), "--headless", "--path", str(ROOT), *words]


def _environment(folder):
    """The engine keeps its own things in this folder, and never sees the saves of whoever runs the workshop."""
    return os.environ | dict.fromkeys(("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME",
                                       "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "TMP", "TEMP", "TMPDIR"), str(folder))


# --- The import ---------------------------------------------------------------------
# An import that was cut off leaves .godot/imported behind just as a whole one does, and so does one of another
# commit. So the commit is written down beside it, and only after an import has come to its end.

def _note():
    return ROOT / ".godot/imported-for-reports"


def is_imported():
    """Whether an import has finished for exactly the commit that the project is at."""
    try:
        return (ROOT / ".godot/imported").is_dir() and _note().read_text(encoding="utf-8") == Checkout(ROOT).head
    except (OSError, ValueError, GitError):
        return False


def prepare(godot, home):
    """Import the project unless that is done, and say whether it is. It has its own time, apart from any check."""
    if is_imported():
        return True
    if not importing.acquire(blocking=False):
        return False  # One at a time, and whoever asks need not wait for it.
    folder, safe = None, True
    try:
        folder = private(private_home(home) / "import")
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(mode=0o700)
        commit, deadline = Checkout(ROOT).head, time.monotonic() + IMPORT_SECONDS
        _note().unlink(missing_ok=True)
        with tempfile.TemporaryFile(dir=folder) as log:
            # The first time it reads scripts before the pictures that they use are ready. Only the second counts.
            for _ in range(2):
                log.seek(0)
                log.truncate()
                good = engine_process.run(_command(godot, "--editor", "--import", "--quit"), deadline - time.monotonic(), cwd=folder,
                                          env=_environment(folder), stdout=log, stderr=subprocess.STDOUT)
            log.seek(0)
            # The engine can tell of an error and still end as if all were well.
            if not good or b"ERROR" in log.read():
                raise OSError("the engine told of an error")
        if Checkout(ROOT).head != commit:
            raise OSError("the project went on to another commit meanwhile")
        _note().write_text(commit, encoding="utf-8")
        return True
    except (OSError, GitError, subprocess.TimeoutExpired) as error:
        # If the engine may still be there, its folder and the place for an import stay taken.
        safe = not isinstance(error, engine_process.Uncertain)
        print(f"reports cannot be checked yet, the import did not finish: {error}", file=sys.stderr)
        return False
    finally:
        if safe:
            if folder:
                shutil.rmtree(folder, ignore_errors=True)
            importing.release()


def prepare_soon(godot, home):
    threading.Thread(target=prepare, args=(godot, home), daemon=True).start()


# --- Check and replay ---------------------------------------------------------------

def run(godot, file, folder, *, check=False):
    folder, file = private(folder), private(file)
    if not file.is_file() or not 0 < file.stat().st_size <= MOST_BYTES:
        return False
    out = private(folder / "results")
    out.mkdir(mode=0o700, exist_ok=True)
    if any(out.iterdir()):
        return False
    if not is_imported():
        raise NotImported("the project is not imported for this commit")
    with tempfile.TemporaryFile(dir=folder) as log:
        if not engine_process.run(_command(godot, "--fixed-fps", "60", "--script", str(ROOT / "tools/replay/replay.gd"),
                                           "--", str(file), str(out), *(["--check-only"] if check else [])),
                                  CHECK_SECONDS if check else REPLAY_SECONDS, cwd=folder, env=_environment(folder),
                                  stdout=log, stderr=subprocess.DEVNULL):
            return False
        log.seek(0)
        return b"Report accepted." in log.read().splitlines() if check else private(out / "summary.txt").is_file()


def receive(room, game, text):
    if not isinstance(text, str) or len(text) > MOST_BYTES:
        return False
    data = text.encode()
    if not data or len(data) > MOST_BYTES or not checking.acquire(blocking=False):
        return False
    folder, safe = None, True
    try:
        folder = Path(tempfile.mkdtemp(dir=private_home(room.wishes.home)))
        file = folder / "report.json"
        wishes.write_private(file, data)
        if not run(room.godot, file, folder, check=True):
            return False
        room.wishes.add(room.name, game.player, game.number, "a report", {}, report=file)
        return True
    except NotImported:
        # The player is told at once and can save a file. The game's line must not wait for an import.
        prepare_soon(room.godot, room.wishes.home)
        return False
    except engine_process.Uncertain:
        safe = False
        raise
    finally:
        if safe:
            if folder:
                shutil.rmtree(private(folder))
            checking.release()
