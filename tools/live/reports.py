"""Private attachments to listen. Only the installed replay tool interprets a report."""
import os
from pathlib import Path
import subprocess
import tempfile
import threading

import wishes

REPLAY = Path(__file__).resolve().parents[1] / "replay/nokomon-replay"
MOST_BYTES = 2 * 1024 * 1024
# A burst of messages must not start a burst of editors or simultaneous project imports.
checking = threading.Lock()


def run(godot, file, folder, *, check=False):
    # Use the workshop's own code, never a script from a player's editable checkout.
    # Keep saves, logs and settings away from the ordinary game.
    env = dict(os.environ, GODOT=str(godot or "godot"), HOME=str(folder),
               XDG_DATA_HOME=str(folder / "data"), XDG_CONFIG_HOME=str(folder / "config"),
               XDG_CACHE_HOME=str(folder / "cache"))
    out = folder / "results"
    with tempfile.TemporaryFile(dir=folder) as log:
        result = subprocess.run([REPLAY, file, out, *(["--check-only"] if check else [])],
                                cwd=folder, env=env, stdin=subprocess.DEVNULL, stdout=log,
                                stderr=subprocess.DEVNULL, timeout=25 if check else 120)
        if result.returncode:
            return False
        log.seek(0)
        return b"Report accepted." in log.read().splitlines() if check else (out / "summary.txt").is_file()


def receive(room, game, text):
    if not isinstance(text, str) or len(text) > MOST_BYTES:
        return False
    data = text.encode()
    if not data or len(data) > MOST_BYTES or not checking.acquire(blocking=False):
        return False
    try:
        with tempfile.TemporaryDirectory(dir=room.home) as temp:
            folder = Path(temp).resolve()
            file = folder / "report.json"
            wishes.write_private(file, data)
            if not run(room.godot, file, folder, check=True):
                return False
            room.wishes.add(room.name, game.player, game.number, "a report", {}, report=file)
            return True
    finally:
        checking.release()
