"""One engine invocation. Only return a normal outcome after its entire tree is gone."""
import ctypes
import os
from pathlib import Path
import signal
import subprocess
import sys
import time


class Uncertain(OSError):
    """The caller must keep the directory and reservation."""


OK, FAILED, EXPIRED = 10, 11, 12


def linux_child(command, deadline):
    # Only this single-purpose supervisor adopts orphans. A process group alone
    # misses grandchildren that start a new session.
    os.umask(0o077)
    children = Path(f"/proc/self/task/{os.getpid()}/children")
    if ctypes.CDLL(None).prctl(36, 1, 0, 0, 0) or not children.is_file():  # PR_SET_CHILD_SUBREAPER
        return FAILED
    try:
        process = subprocess.Popen(command, stdin=subprocess.DEVNULL)
    except OSError:
        return FAILED
    workshop, outcome = os.getppid(), None
    while outcome is None:
        try:
            outcome = FAILED if process.wait(min(1, max(0, deadline - time.monotonic()))) else OK
        except subprocess.TimeoutExpired:
            # An import may take long. It ends with the workshop that wanted it, even if that was killed.
            if time.monotonic() >= deadline or os.getppid() != workshop:
                outcome = EXPIRED
                process.kill()
                process.wait(2)
    # A child cannot be recycled until we reap it. Each generation becomes
    # our direct children as its parents exit, including detached processes.
    deadline = time.monotonic() + 3
    while time.monotonic() < deadline:
        try:
            if os.waitpid(-1, os.WNOHANG)[0]:
                continue
        except ChildProcessError:
            return outcome
        for pid in children.read_text().split():
            try:
                os.kill(int(pid), signal.SIGKILL)
            except ProcessLookupError:
                pass
        time.sleep(0.01)
    raise Uncertain("engine children remain")


def windows(command, seconds, options):
    from ctypes import wintypes
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    handle, word = wintypes.HANDLE, wintypes.DWORD
    kernel.CreateJobObjectW.restype = handle
    job = kernel.CreateJobObjectW(None, None)
    if not job:
        raise OSError("cannot create engine job")
    job = handle(job)
    try:
        # JOB_OBJECT_EXTENDED_LIMIT_INFORMATION starts with two LARGE_INTEGERs
        # and LimitFlags. Kill on close also covers an interrupted workshop.
        size = 144 if ctypes.sizeof(handle) == 8 else 112
        limits = (word * (size // 4))()
        limits[4] = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        if not kernel.SetInformationJobObject(job, 9, ctypes.byref(limits), size):
            raise OSError("cannot protect engine job")
        # A fresh interpreter cannot launch Godot until assigned to the job.
        child = subprocess.Popen([sys.executable, "-I", __file__, *command], stdin=subprocess.PIPE, **options)
        try:
            if not kernel.AssignProcessToJobObject(job, handle(int(child._handle))):
                child.kill()
                raise OSError("cannot contain engine")
            try:
                child.stdin.write(b"go")
                child.stdin.close()
                outcome = OK if child.wait(seconds) == OK else FAILED
            except subprocess.TimeoutExpired:
                outcome = EXPIRED
        finally:
            if not kernel.TerminateJobObject(job, 1):
                raise Uncertain("engine job termination failed")
            try:
                child.wait(timeout=2)
            except subprocess.TimeoutExpired as error:
                raise Uncertain("engine launcher remains") from error
            child.stdin.close()
            # JOBOBJECT_BASIC_ACCOUNTING_INFORMATION has four LARGE_INTEGERs
            # followed by page faults, total, active and terminated process counts.
            accounting = (word * 12)()
            deadline = time.monotonic() + 3
            while True:
                if not kernel.QueryInformationJobObject(job, 1, ctypes.byref(accounting), ctypes.sizeof(accounting), None):
                    raise Uncertain("cannot check engine job")
                if not accounting[10]:
                    break
                if time.monotonic() >= deadline:
                    raise Uncertain("engine job still active")
                time.sleep(0.01)
        return outcome
    finally:
        kernel.CloseHandle(job)


def run(command, seconds, **options):
    if seconds <= 0:
        raise subprocess.TimeoutExpired(command, seconds)
    if sys.platform == "linux":
        helper = subprocess.Popen([sys.executable, "-I", __file__, str(time.monotonic() + seconds), *command],
                                  start_new_session=True, stdin=subprocess.DEVNULL, **options)
        try:
            outcome = helper.wait(seconds + 7)
        except subprocess.TimeoutExpired as error:
            raise Uncertain("engine supervisor did not finish") from error
    elif os.name == "nt":
        outcome = windows(command, seconds, options)
    else:
        raise OSError("engine tree supervision unavailable")
    if outcome == EXPIRED:
        raise subprocess.TimeoutExpired(command, seconds)
    if outcome not in (OK, FAILED):
        raise Uncertain("engine supervisor lost")
    return outcome == OK


if __name__ == "__main__":
    if os.name == "nt":
        if sys.stdin.buffer.read() != b"go":
            sys.exit(FAILED)
        sys.exit(FAILED if subprocess.call(sys.argv[1:], stdin=subprocess.DEVNULL) else OK)
    sys.exit(linux_child(sys.argv[2:], float(sys.argv[1])))
