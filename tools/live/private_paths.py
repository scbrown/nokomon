"""Private workshop storage. Refuse redirects, including dangling links and Windows junctions."""
import os
from pathlib import Path
import stat


def checked(path):
    path = Path(path).absolute()
    if ".." in path.parts:
        raise OSError("relative traversal in workshop path")
    for part in (*reversed(path.parents), path):
        try:
            info = part.lstat()
        except FileNotFoundError:
            break
        if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
            raise OSError("linked workshop path")
        if not stat.S_ISDIR(info.st_mode) and (
                part != path or not stat.S_ISREG(info.st_mode) or info.st_nlink != 1):
            raise OSError("unexpected workshop file")
    return path


def private(path):
    path = checked(path)
    if path.exists() and os.name == "posix":
        info = path.stat()
        if info.st_uid != os.getuid():
            raise OSError("workshop storage must belong to its user")
    return path


def private_home(path):
    path = private(path)
    if path.exists() and os.name == "posix" and path.stat().st_mode & 0o077:
        raise OSError("The workshop home must be private. Run chmod 700 on the workshop folder and try again.")
    return path


def separate(home, build):
    home = private_home(home).resolve()
    if build:
        build = checked(build).resolve()
        if home.is_relative_to(build) or build.is_relative_to(home):
            raise OSError("keep the web build and workshop home in separate directories")
