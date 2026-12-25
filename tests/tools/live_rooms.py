#!/usr/bin/env python3
"""Tries rooms of the live workshop with the finished Linux build, and says what they take.

Usage: tests/tools/live_rooms.py [apart] [plays] [--pictures FOLDER] [--pxl PATH]

Run scripts/build_game.sh linux first. There are two parts, which can run at the same time:

    apart  Two rooms change the same creature in different ways, the pictures of their games have to show it, and
           both versions stand beside each other. Then one game is killed, and the other one does not notice.
    plays  A room whose game has been somewhere plays the beginning of the story by itself.

At the end no process and no worktree may be left. tests/test_live_isolated.py tries the rules with a small game.
Needs Xvfb, and pxl in PATH or in PXL.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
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
    parser.add_argument("parts", nargs="*", metavar="PART", help="apart or plays, both if none is named")
    parser.add_argument("--pictures", type=Path)
    parser.add_argument("--pxl", default=os.environ.get("PXL") or shutil.which("pxl") or "pxl")
    options = parser.parse_args()
    if not set(options.parts) <= {"apart", "plays"}:
        parser.error("the parts are apart and plays")
    signal.signal(signal.SIGTERM, lambda *_: sys.exit("stopped"))  # and everything is put away
    work = Path(tempfile.mkdtemp(prefix="nokomon-rooms-"))
    first = workshop.make_room(work / "home", ROOT, pxl=options.pxl)
    server = workshop.make_server(first, port=0, linux_build=ROOT / "build/linux", places=2)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    def do(name, **told):
        begun = time.monotonic()
        answer = server.house.do(name, commands.checked(name, {key.replace("_", "-"): value for key, value in told.items()}))
        print(f"{time.monotonic() - begun:6.2f} s  {name} {told or ''}", flush=True)
        return answer

    def see(room, of=""):
        return do("see", of=of, room=room.name).pictures[0]

    def keep(png, name):
        if options.pictures:
            options.pictures.mkdir(parents=True, exist_ok=True)
            (options.pictures / f"{name}.png").write_bytes(png)

    def opened(count):
        """The rooms, and the processes of their games."""
        answer = do("open", count=count).data
        print(f"    {count} with a game:", answer["seconds"]["with_games"], "s")
        rooms = [server.rooms.rooms[room["room"]] for room in answer["rooms"]]
        return rooms, processes(rooms)

    def processes(rooms):
        return [number for room in rooms if room.unseen.process for number in unseen.with_children(room.unseen.process.pid)]

    def change(room, color, attack):
        source = room.checkout.folder / SOURCE
        source.write_text(source.read_text().replace(COAT, color))
        do("draw", file=CREATURE, room=room.name)
        do("set", file=CREATURE, property="attack", value=attack, room=room.name)
        do("go", place="town", hour=12, room=room.name)

    def closed(rooms, inside):
        inside = inside + processes(rooms)
        do("close", rooms=" ".join(room.name for room in rooms))
        left = [number for number in inside if Path(f"/proc/{number}").exists()]
        expect(not left, f"processes are left: {left}")
        expect(str(work / "home/isolated") not in first.checkout.git("worktree", "list"), "a worktree is left")

    def apart():
        answer = do("open", no_game=True).data
        print("    without a game:", answer["seconds"]["rooms"], "s")
        do("close", rooms=answer["rooms"][0]["room"])
        rooms, inside = opened(2)
        with ThreadPoolExecutor() as workers:
            list(workers.map(change, rooms, COLORS, ("14", "3")))
        for room, color, other in zip(rooms, COLORS, reversed(COLORS)):
            seen = see(room)
            keep(seen, room.name)
            print(f"    {room.name} shows {share(seen, color):.4f} of its color and {share(seen, other):.4f} of the other")
            expect(share(seen, color) > 0.0003 and share(seen, other) == 0, f"{room.name} shows its own version")
        time.sleep(4)
        for told in do("rooms").data["rooms"][1:]:
            print("   ", json.dumps(told["takes"]))
        shown = do("show", rooms=" ".join(room.name for room in rooms), of=CREATURE)
        for picture, name in zip(shown.pictures, ("on-their-screens", "beside-each-other")):
            keep(picture, name)

        dead, alive = rooms
        game = next(number for number in processes([dead]) if b"nokomon" in Path(f"/proc/{number}/cmdline").read_bytes().split(b"\0")[0])
        os.kill(game, signal.SIGSEGV)
        while dead.unseen.state == "runs":
            time.sleep(0.05)
        expect(dead.unseen.state == "crashed" and alive.unseen.state == "runs", "one crashed, the other did not")
        do("state", room=alive.name)
        see(dead)
        expect(dead.unseen.state == "runs", "it comes back when it is needed")
        closed(rooms, inside)

    def plays():
        rooms, inside = opened(1)
        change(rooms[0], COLORS[0], "14")
        played = do("play", steps="familiar", room=rooms[0].name)
        print("   ", played.short, played.data.get("errors", ""))
        expect([step["result"] for step in played.data["steps"]] == ["done", "done"] and "errors" not in played.data, "it plays by itself")
        closed(rooms, inside)

    try:
        for part in options.parts or ("apart", "plays"):
            {"apart": apart, "plays": plays}[part]()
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
