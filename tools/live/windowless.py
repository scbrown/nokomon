#!/usr/bin/env python3
"""Runs one game without a window, and leaves no process behind however it ends.

Usage: tools/live/windowless.py WIDTHxHEIGHT DATA PROGRAM [ARGUMENT ...]

rooms start it; nobody else needs to. PROGRAM is the Linux build of the game. It draws, in software, on a virtual
display of its own, plays no sound, and keeps its save in the folder DATA. What it prints comes out here.

It ends when its input ends. So when the workshop goes, even without a word, the games go with it. Needs Linux
and Xvfb.
"""
import ctypes
import os
from pathlib import Path
import pty
import select
import signal
import subprocess
import sys
import time

DIE_WITH_PARENT, TAKE_ORPHANS = 1, 36  # PR_SET_PDEATHSIG and PR_SET_CHILD_SUBREAPER
# Nothing that leads to the desktop of whoever runs the workshop.
HIDDEN = ("WAYLAND_DISPLAY", "XDG_RUNTIME_DIR", "XAUTHORITY", "DBUS_SESSION_BUS_ADDRESS")
SECONDS_TO_END = 3
LIBC = ctypes.CDLL(None)


def start(command, **more):
    """A process that dies when this one does."""
    return subprocess.Popen(command, stdin=subprocess.DEVNULL, preexec_fn=lambda: LIBC.prctl(DIE_WITH_PARENT, signal.SIGKILL), **more)


def start_display(size):
    read, write = os.pipe()
    display = start(["Xvfb", "-displayfd", str(write), "-screen", "0", f"{size}x24", "-nolisten", "tcp"], pass_fds=[write], stderr=subprocess.DEVNULL)
    os.close(write)
    with os.fdopen(read) as pipe:
        number = pipe.readline().strip()
    if not number:
        sys.exit("Xvfb did not start")
    return display, f":{number}"


def start_game(display, size, data, program, arguments):
    environment = {key: value for key, value in os.environ.items() if key not in HIDDEN}
    environment |= {"DISPLAY": display, "LIBGL_ALWAYS_SOFTWARE": "1", "XDG_SESSION_TYPE": "x11"}
    environment |= dict.fromkeys(("XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"), data)
    # A release build holds back what it prints to a pipe, but not to a terminal.
    terminal, output = pty.openpty()
    game = start([program, "--display-driver", "x11", "--audio-driver", "Dummy", "--resolution", size, *arguments],
                 env=environment, stdout=output, stderr=output)
    os.close(output)
    return game, terminal


def pass_on(terminal):
    """Everything that the game prints, until it ends or nobody wants it any more."""
    while True:
        ready, _, _ = select.select([terminal, sys.stdin], [], [])
        if terminal in ready:
            try:
                said = os.read(terminal, 1 << 16)
            except OSError:  # How a terminal reports that the game has ended.
                return
            sys.stdout.buffer.write(said)
            sys.stdout.buffer.flush()
        elif not os.read(sys.stdin.fileno(), 1 << 10):
            return


def children():
    try:
        return [int(number) for number in Path(f"/proc/self/task/{os.getpid()}/children").read_text().split()]
    except OSError:
        return []


def end_all():
    """First kindly, then not. What a child has started comes to this process when the child ends."""
    begun = time.monotonic()
    while left := children():
        for number in left:
            os.kill(number, signal.SIGTERM if time.monotonic() - begun < SECONDS_TO_END else signal.SIGKILL)
        time.sleep(0.05)
        try:
            while os.waitpid(-1, os.WNOHANG)[0]:
                pass
        except ChildProcessError:
            return


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    size, data, program, *arguments = sys.argv[1:]
    LIBC.prctl(TAKE_ORPHANS, 1)
    for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(number, lambda *_: sys.exit(0))
    code = None
    try:
        _, display = start_display(size)
        game, terminal = start_game(display, size, data, program, arguments)
        pass_on(terminal)
        try:
            code = game.wait(0.5)
        except subprocess.TimeoutExpired:
            pass  # The workshop wants it to end.
    except BrokenPipeError:
        os.dup2(os.open(os.devnull, os.O_WRONLY), sys.stdout.fileno())
    finally:
        for number in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
            signal.signal(number, signal.SIG_IGN)
        end_all()
    if code:
        sys.exit(f"the game ended by itself with {code}")


if __name__ == "__main__":
    main()
