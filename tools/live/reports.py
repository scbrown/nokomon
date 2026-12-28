"""Private attachments to listen. Only the installed replay tool interprets a report."""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import threading
import time

import engine_process
from private_paths import private, private_home
import wishes

ROOT = Path(__file__).resolve().parents[2]
MOST_BYTES = 2 * 1024 * 1024
CHECK_SECONDS, REPLAY_SECONDS = 25, 100
checking = threading.Lock()


def run(godot, file, folder, *, check=False):
    folder, file = private(folder), private(file)
    if not file.is_file() or not 0 < file.stat().st_size <= MOST_BYTES:
        return False
    env = os.environ | dict.fromkeys(("HOME", "USERPROFILE", "APPDATA", "LOCALAPPDATA", "XDG_DATA_HOME",
                                      "XDG_CONFIG_HOME", "XDG_CACHE_HOME", "TMP", "TEMP", "TMPDIR"), str(folder))
    out = private(folder / "results")
    out.mkdir(mode=0o700, exist_ok=True)
    if any(out.iterdir()):
        return False
    engine = [str(godot or "godot"), "--headless", "--path", str(ROOT)]
    deadline = time.monotonic() + (CHECK_SECONDS if check else REPLAY_SECONDS)

    def invoke(arguments, log=subprocess.DEVNULL):
        return engine_process.run(engine + arguments, deadline - time.monotonic(), cwd=folder,
                                  env=env, stdout=log, stderr=subprocess.DEVNULL)

    if not (ROOT / ".godot/imported").is_dir() and not invoke(["--editor", "--import", "--quit"]):
        return False
    with tempfile.TemporaryFile(dir=folder) as log:
        if not invoke(["--fixed-fps", "60", "--script", str(ROOT / "tools/replay/replay.gd"),
                       "--", str(file), str(out), *(["--check-only"] if check else [])], log):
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
    except engine_process.Uncertain:
        safe = False
        raise
    finally:
        if safe:
            if folder:
                shutil.rmtree(private(folder))
            checking.release()
