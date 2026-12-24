#!/usr/bin/env python3
"""Check the Windows and Linux builds against the SteamPipe build description.

Usage: scripts/steam_depots.py [--content-root FOLDER]

A dry run: it reads steam/app_build.vdf and its depot files, then checks each
depot folder that scripts/build_game.sh wrote. It uploads nothing, never runs
steamcmd and needs no account or password. It fails when

- the build description is not the expected one: two depots, Windows and
  Linux, each mapping its own build folder; a version that is not the game's;
  the public branch set live;
- a depot folder holds anything but its start file and the game pack, or one of
  them is missing, empty, too small or too large;
- a file looks like a key, a password, source or a test;
- the start file is not an x86-64 program for its system, or the pack was not
  made by the pinned Godot version.

Run it after scripts/build_game.sh windows linux. docs/steam.md has the rest.
"""

import argparse
import hashlib
import re
import stat
import struct
import sys
from fnmatch import fnmatch
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
APP_BUILD = ROOT / "steam" / "app_build.vdf"
PLACEHOLDER_APP = "1000000"

MB = 1024 * 1024
# What each depot holds: its start file and the game pack, nothing else.
DEPOTS = {
    "windows": {"start": "nokomon.exe", "pack": "nokomon.pck"},
    "linux": {"start": "nokomon.x86_64", "pack": "nokomon.pck"},
}
# Generous bounds around the Godot 4.7 builds: a program of some tens of MB and
# a game pack of a few MB.
START_SIZE = (10 * MB, 300 * MB)
PACK_SIZE = (100 * 1024, 200 * MB)
DEPOT_SIZE = 400 * MB

# Names that must never be in a depot, case ignored.
KEY_NAMES = (
    "*.key", "*.pem", "*.p12", "*.pfx", "*.crt", "*.cer", "*.keystore", "*.jks",
    "*.gpg", "*.asc", "id_rsa*", "id_ecdsa*", "id_ed25519*", ".env", ".env.*",
    "*.env", "ssfn*", "config.vdf", "*secret*", "*password*", "*credential*",
    "*token*", ".netrc", ".npmrc", ".pypirc",
)
SOURCE_NAMES = (
    "*.gd", "*.gdc", "*.tscn", "*.tres", "*.res", "*.import", "*.uid", "*.cs",
    "*.py", "*.sh", "*.pxl", "*.aseprite", "*.vdf", "*.md", "*.cfg",
    "project.godot", ".git*", ".godot", "*.patch", "*.diff",
)
TEST_NAMES = ("test_*", "*_test.*", "*.test", "tests", "test", "fixtures")
# Text that would mean a key was packed into the game.
KEY_TEXT = (b"PRIVATE KEY-----",)


class Problem(Exception):
    pass


def parse_vdf(text):
    """The KeyValues of a SteamPipe file as nested dicts."""
    tokens = re.findall(r'"((?:[^"\\]|\\.)*)"|([{}])|(//[^\n]*)|(\S+)', text)
    items = []
    for quoted, brace, comment, bare in tokens:
        if comment:
            continue
        if brace:
            items.append(brace)
        else:
            items.append(("s", quoted if bare == "" else bare))
    position = 0

    def block(top):
        nonlocal position
        result = {}
        while position < len(items):
            item = items[position]
            if item == "}":
                if top:
                    raise Problem("an unmatched } in a build description")
                position += 1
                return result
            if item == "{":
                raise Problem("a { without a key in a build description")
            key = item[1]
            position += 1
            if position >= len(items):
                raise Problem(f"{key} has no value in a build description")
            value = items[position]
            position += 1
            if value == "{":
                value = block(False)
            elif value == "}":
                raise Problem(f"{key} has no value in a build description")
            else:
                value = value[1]
            if key in result:
                raise Problem(f"{key} is given twice in a build description")
            result[key] = value
        if not top:
            raise Problem("a { is never closed in a build description")
        return result

    return block(True)


def read_vdf(path, root_key):
    try:
        data = parse_vdf(path.read_text())
    except OSError as error:
        raise Problem(f"cannot read {path}: {error.strerror}") from error
    if list(data) != [root_key] or not isinstance(data[root_key], dict):
        raise Problem(f"{path.name} must hold one {root_key}")
    return data[root_key]


def project_value(key):
    match = re.search(rf'^{re.escape(key)}="([^"]*)"$', (ROOT / "project.godot").read_text(), re.MULTILINE)
    if not match:
        raise Problem(f"project.godot has no {key}")
    return match.group(1)


def godot_version():
    match = re.search(r"^version=(\d+)\.(\d+)\.(\d+)$", (ROOT / "scripts" / "build_game.sh").read_text(), re.MULTILINE)
    if not match:
        raise Problem("scripts/build_game.sh names no Godot version")
    return tuple(int(part) for part in match.groups())


def read_build(app_build, content_root):
    """The depots of the build description, as {platform: (depot id, folder)}."""
    problems = []
    app = read_vdf(app_build, "AppBuild")
    version = project_value("config/version")
    if not re.fullmatch(r"\d+\.\d+\.\d+", version):
        problems.append(f"the game version {version!r} is not MAJOR.MINOR.PATCH")
    if not re.fullmatch(r"\d+", str(app.get("AppID", ""))):
        problems.append("the AppID is not a number")
    if app.get("Desc") != f"Nokomon {version}":
        problems.append(f'the build is described as {app.get("Desc")!r}, not "Nokomon {version}" from project.godot')
    if str(app.get("SetLive", "")).strip().lower() in {"default", "public"}:
        problems.append("the build would go live on the public branch; set a private branch by hand at upload")
    if content_root is None:
        content_root = (app_build.parent / str(app.get("ContentRoot", ""))).resolve()
    depots = app.get("Depots")
    if not isinstance(depots, dict) or len(depots) != len(DEPOTS):
        raise Problem("the build must have exactly one Windows and one Linux depot", *problems)

    found = {}
    for depot_id, name in depots.items():
        if not isinstance(name, str) or "/" in name or "\\" in name:
            problems.append(f"depot {depot_id} must name a file beside app_build.vdf")
            continue
        depot = read_vdf(app_build.parent / name, "DepotBuild")
        if depot.get("DepotID") != depot_id:
            problems.append(f"{name} is depot {depot.get('DepotID')!r}, not {depot_id}")
        if not re.fullmatch(r"\d+", depot_id) or depot_id == app.get("AppID"):
            problems.append(f"depot {depot_id} needs its own number")
        mapping = depot.get("FileMapping")
        local = mapping.get("LocalPath", "") if isinstance(mapping, dict) else ""
        platform = local[:-2] if local.endswith("/*") else ""
        if platform not in DEPOTS:
            problems.append(f"{name} must map one build folder, such as linux/*, not {local!r}")
            continue
        if platform in found:
            problems.append(f"two depots map {local}")
            continue
        if mapping.get("DepotPath") != "." or set(depot) - {"DepotID", "FileMapping", "FileExclusion"}:
            problems.append(f"{name} must put {local} at the top of the depot, and nothing else")
        found[platform] = (depot_id, content_root / platform)
    missing = sorted(set(DEPOTS) - set(found))
    if missing:
        problems.append("no depot for " + " or ".join(missing))
    if problems:
        raise Problem(*problems)
    return version, app, found


def matches(name, patterns):
    return any(fnmatch(name.lower(), pattern) for pattern in patterns)


def check_start(platform, path):
    with path.open("rb") as file:
        head = file.read(4096)
    if platform == "linux":
        # ELF, 64-bit, little-endian, machine x86-64.
        if head[:4] != b"\x7fELF" or head[4] != 2 or head[5] != 1 or struct.unpack_from("<H", head, 18)[0] != 0x3E:
            return "is not an x86-64 Linux program"
        if not path.stat().st_mode & stat.S_IXUSR:
            return "cannot be started: it is not executable"
        return None
    if head[:2] != b"MZ" or len(head) < 64:
        return "is not a Windows program"
    offset = struct.unpack_from("<I", head, 0x3C)[0]
    if offset + 6 > len(head) or head[offset:offset + 4] != b"PE\0\0" or struct.unpack_from("<H", head, offset + 4)[0] != 0x8664:
        return "is not an x86-64 Windows program"
    return None


def check_pack(path, engine):
    with path.open("rb") as file:
        head = file.read(20)
        if len(head) < 20 or head[:4] != b"GDPC":
            return ["is not a Godot game pack"]
        built = struct.unpack_from("<III", head, 8)
        problems = []
        if built != engine:
            problems.append("was made by Godot %d.%d.%d, not %d.%d.%d" % (*built, *engine))
        file.seek(0)
        data = file.read()
    for text in KEY_TEXT:
        if text in data:
            problems.append(f"holds {text.decode()!r}, which looks like a key")
    return problems


def check_depot(platform, folder, engine):
    """The problems of one depot folder and its manifest lines."""
    expected = DEPOTS[platform]
    if not folder.is_dir():
        return [f"{platform}: there is no {folder}; run scripts/build_game.sh {platform}"], []
    problems = []
    files = sorted(path for path in folder.rglob("*"))
    total = 0
    manifest = []
    for path in files:
        relative = path.relative_to(folder).as_posix()
        parts = relative.split("/")
        what = f"{platform}: {relative}"
        if any(matches(part, KEY_NAMES) for part in parts):
            problems.append(f"{what} looks like a key or a password")
        elif any(matches(part, TEST_NAMES) for part in parts):
            problems.append(f"{what} looks like a test")
        elif any(matches(part, SOURCE_NAMES) for part in parts):
            problems.append(f"{what} looks like source")
        elif path.is_symlink() or not path.is_file():
            problems.append(f"{what} is not a plain file")
        elif relative not in expected.values():
            problems.append(f"{what} is not part of the game")
        if path.is_file() and not path.is_symlink():
            size = path.stat().st_size
            total += size
            digest = hashlib.sha256(path.read_bytes()).hexdigest()
            manifest.append(f"  {digest}  {size:>11}  {relative}")
    for role, name in expected.items():
        path = folder / name
        what = f"{platform}: {name}"
        if not path.is_file() or path.is_symlink():
            problems.append(f"{what} is missing")
            continue
        low, high = START_SIZE if role == "start" else PACK_SIZE
        size = path.stat().st_size
        if not low <= size <= high:
            problems.append(f"{what} is {size} bytes, outside {low}..{high}")
            continue
        if role == "start":
            problem = check_start(platform, path)
            problems += [f"{what} {problem}"] if problem else []
        else:
            problems += [f"{what} {problem}" for problem in check_pack(path, engine)]
    if total > DEPOT_SIZE:
        problems.append(f"{platform}: the depot is {total} bytes, more than {DEPOT_SIZE}")
    manifest.append(f"  {total} bytes in {len(manifest)} files")
    return problems, manifest


def check(app_build=APP_BUILD, content_root=None, out=sys.stdout):
    """Every problem of the build, or none. Prints what would be uploaded."""
    try:
        version, app, depots = read_build(app_build, content_root)
        engine = godot_version()
    except Problem as problem:
        return list(problem.args)
    problems = []
    placeholder = " (placeholder)" if app["AppID"] == PLACEHOLDER_APP else ""
    print(f"Nokomon {version} for app {app['AppID']}{placeholder}, Godot %d.%d.%d" % engine, file=out)
    print(f"Branch set live: {app.get('SetLive') or 'none'}; preview only: {app.get('Preview') == '1'}", file=out)
    for platform, (depot_id, folder) in sorted(depots.items()):
        found, manifest = check_depot(platform, folder, engine)
        problems += found
        print(f"Depot {depot_id} ({platform}, start {DEPOTS[platform]['start']}) from {folder}:", file=out)
        if manifest:
            print("\n".join(manifest), file=out)
    return problems


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--content-root", type=Path, help="the folder that holds windows/ and linux/ (default: build/)")
    args = parser.parse_args()
    content_root = args.content_root.resolve() if args.content_root else None
    problems = check(content_root=content_root)
    if problems:
        print("\nThe depots cannot be uploaded:", file=sys.stderr)
        for problem in problems:
            print(f"  {problem}", file=sys.stderr)
        return 1
    print("\nDry run passed: both depots hold only the game. Nothing was uploaded.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
