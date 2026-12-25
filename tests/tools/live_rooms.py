#!/usr/bin/env python3
"""Tries rooms of the live workshop with the finished Linux build, and says what they take.

Usage: tests/tools/live_rooms.py [--games N] [--pictures FOLDER] [--pxl PATH]

Run scripts/build_game.sh linux first. Two rooms change the same creature in different ways, and the pictures of
their games have to show it. Then one game is killed, the other one plays by itself, both versions stand beside
each other, and at the end no process, port or worktree may be left. tests/test_live_isolated.py tries the rules
with a small game. Needs Xvfb, and pxl in PATH or in PXL.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import re
import shutil
import signal
import sys
import tempfile
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/live"))
import commands  # noqa: E402
import unseen  # noqa: E402
import workshop  # noqa: E402

CREATURE = "tarrier"  # stands in the town
SOURCE = f"art/pxl/creatures/{CREATURE}.pxl"
COAT, COLORS = "#e7d59e", ("#c04fa0", "#3f6fd0")


def expect(condition, message):
    if not condition:
        sys.exit(f"FAIL: {message}")


def share(png, color):
    """How much of a picture has nearly this color."""
    _, _, rows = workshop.pixels.read(png)
    wanted = [int(color[at:at + 2], 16) for at in (1, 3, 5)]
    near = sum(all(abs(a - b) < 14 for a, b in zip(row[at:at + 3], wanted)) for row in rows for at in range(0, len(row), 4))
    return near / sum(len(row) // 4 for row in rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--games", type=int, default=2)
    parser.add_argument("--pictures", type=Path)
    parser.add_argument("--pxl", default=os.environ.get("PXL") or shutil.which("pxl") or "pxl")
    options = parser.parse_args()
    work = Path(tempfile.mkdtemp(prefix="nokomon-rooms-"))
    first = workshop.make_room(work / "home", ROOT, pxl=options.pxl)
    server = workshop.make_server(first, port=0, linux_build=ROOT / "build/linux", places=options.games)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    def do(name, **told):
        begun = time.monotonic()
        answer = server.rooms.do(name, commands.checked(name, {key.replace("_", "-"): value for key, value in told.items()}))
        print(f"{time.monotonic() - begun:6.2f} s  {name} {told or ''}", flush=True)
        return answer

    def see(room, of=""):
        return do("see", of=of, room=room.name).pictures[0]

    def keep(png, name):
        if options.pictures:
            options.pictures.mkdir(parents=True, exist_ok=True)
            (options.pictures / f"{name}.png").write_bytes(png)

    try:
        opened = do("open", no_game=True).data
        print("    without a game:", opened["seconds"]["rooms"], "s")
        do("close", rooms=opened["rooms"][0]["room"])
        opened = do("open", count=2).data
        print("    two with games:", opened["seconds"]["with_games"], "s")
        names = [room["room"] for room in opened["rooms"]]
        rooms = [server.rooms.rooms[name] for name in names]
        inside = [number for room in rooms for number in unseen.with_children(room.unseen.process.pid)]

        def change(name, room, color, attack):
            source = room.checkout.folder / SOURCE
            source.write_text(source.read_text().replace(COAT, color))
            do("draw", file=CREATURE, room=name)
            do("set", file=CREATURE, property="attack", value=attack, room=name)
            do("go", place="town", hour=12, room=name)

        with ThreadPoolExecutor() as workers:
            list(workers.map(change, names, rooms, COLORS, ("14", "3")))
        for name, room, color, other in zip(names, rooms, COLORS, reversed(COLORS)):
            seen = see(room)
            keep(seen, name)
            print("   ", name, "shows", f"{share(seen, color):.4f} of its color and {share(seen, other):.4f} of the other")
            expect(share(seen, color) > 0.0003 and share(seen, other) == 0, f"{name} shows its own version")
        time.sleep(4)
        for room in do("rooms").data["rooms"][1:]:
            print("   ", json.dumps(room["takes"]))
        shown = do("show", rooms=" ".join(names), of=CREATURE)
        for picture, name in zip(shown.pictures, ("on-their-screens", "beside-each-other")):
            keep(picture, name)

        game = next(number for number in inside if b"nokomon" in Path(f"/proc/{number}/cmdline").read_bytes().split(b"\0")[0])
        os.kill(game, signal.SIGSEGV)
        dead, alive = rooms if game in unseen.with_children(rooms[0].unseen.process.pid) else reversed(rooms)
        while dead.unseen.state == "runs":
            time.sleep(0.05)
        expect(dead.unseen.state == "crashed" and alive.unseen.state == "runs", "one crashed, the other did not")
        do("state", room=alive.name)
        expect(share(see(dead), "#000000") < 1, "it comes back")
        played = do("play", steps="familiar", room=alive.name)
        print("   ", played.short, played.data.get("errors", ""))
        expect([step["result"] for step in played.data["steps"]] == ["done", "done"] and "errors" not in played.data, "it plays by itself")
        inside += [number for room in rooms if room.unseen.process for number in unseen.with_children(room.unseen.process.pid)]
        do("close", rooms=" ".join(names))
        left = [number for number in inside if Path(f"/proc/{number}").exists()]
        expect(not left, f"processes are left: {left}")
        expect(not re.search(re.escape(str(work / "home/isolated")), first.checkout.git("worktree", "list")), "a worktree is left")
        print("all is well")
    finally:
        if server.rooms.rooms:
            do("close", rooms=" ".join(server.rooms.rooms))
        server.shutdown()
        server.server_close()
        branch = first.checkout.branch
        project = workshop.Checkout(ROOT)
        project.git("worktree", "remove", "--force", str(first.checkout.folder))
        project.git("branch", "-D", branch)
        shutil.rmtree(work)


if __name__ == "__main__":
    main()
