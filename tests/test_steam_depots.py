#!/usr/bin/env python3
"""The Steam dry run passes on builds that hold only the game and fails on anything else."""
import io
import os
import shutil
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import steam_depots  # noqa: E402

MB = 1024 * 1024


def linux_program(path):
    head = bytearray(64)
    head[:6] = b"\x7fELF\x02\x01"
    struct.pack_into("<H", head, 18, 0x3E)
    write(path, bytes(head), 20 * MB)
    path.chmod(0o755)


def windows_program(path):
    head = bytearray(0x100)
    head[:2] = b"MZ"
    struct.pack_into("<I", head, 0x3C, 0x80)
    head[0x80:0x84] = b"PE\0\0"
    struct.pack_into("<H", head, 0x84, 0x8664)
    write(path, bytes(head), 20 * MB)


def game_pack(path, engine=(4, 7, 1), extra=b""):
    write(path, b"GDPC" + struct.pack("<IIII", 3, *engine) + extra, 2 * MB)


def write(path, head, size):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as file:
        file.write(head)
        file.truncate(size)


class SteamDepotTests(unittest.TestCase):
    def setUp(self):
        self.folder = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.folder)
        self.builds = self.folder / "build"
        linux_program(self.builds / "linux" / "nokomon.x86_64")
        game_pack(self.builds / "linux" / "nokomon.pck")
        windows_program(self.builds / "windows" / "nokomon.exe")
        game_pack(self.builds / "windows" / "nokomon.pck")
        self.steam = self.folder / "steam"
        shutil.copytree(ROOT / "steam", self.steam)

    def problems(self):
        out = io.StringIO()
        problems = steam_depots.check(self.steam / "app_build.vdf", self.builds, out)
        self.output = out.getvalue()
        return problems

    def assertFails(self, *texts):
        problems = self.problems()
        self.assertTrue(problems, "the dry run passed")
        for text in texts:
            self.assertTrue(any(text in problem for problem in problems), f"{text!r} not in {problems}")

    def edit(self, name, old, new):
        path = self.steam / name
        text = path.read_text()
        self.assertIn(old, text)
        path.write_text(text.replace(old, new))

    def test_both_builds_pass(self):
        self.assertEqual(self.problems(), [])
        self.assertIn("Depot 1000001 (windows, start nokomon.exe)", self.output)
        self.assertIn("Depot 1000002 (linux, start nokomon.x86_64)", self.output)
        self.assertIn("app 1000000 (placeholder)", self.output)
        self.assertIn("Godot 4.7.1", self.output)

    def test_committed_description_points_at_the_builds(self):
        version, app, depots = steam_depots.read_build(steam_depots.APP_BUILD, None)
        self.assertEqual(app["Desc"], f"Nokomon {version}")
        self.assertEqual(app["Preview"], "1")
        self.assertEqual(app["SetLive"], "")
        self.assertEqual({platform: folder for platform, (_, folder) in depots.items()},
                         {"windows": ROOT / "build" / "windows", "linux": ROOT / "build" / "linux"})

    def test_planted_key_files_fail(self):
        for name in ("steam.key", ".env", "id_ed25519", "ssfn1234", "config.vdf", "upload_token.txt", "keys/build.pem"):
            with self.subTest(name=name):
                planted = self.builds / "linux" / name
                write(planted, b"secret", 6)
                self.assertFails(f"linux: {name} looks like a key or a password")
                planted.unlink()
                if planted.parent.name == "keys":
                    planted.parent.rmdir()
        self.assertEqual(self.problems(), [])

    def test_key_inside_the_pack_fails(self):
        game_pack(self.builds / "windows" / "nokomon.pck", extra=b"-----BEGIN " + b"PRIVATE KEY-----")
        self.assertFails("windows: nokomon.pck holds 'PRIVATE KEY-----'")

    def test_missing_depot_files_fail(self):
        for platform, name in (("windows", "nokomon.pck"), ("windows", "nokomon.exe"),
                               ("linux", "nokomon.pck"), ("linux", "nokomon.x86_64")):
            with self.subTest(platform=platform, name=name):
                path = self.builds / platform / name
                saved = path.read_bytes()
                path.unlink()
                self.assertFails(f"{platform}: {name} is missing")
                path.write_bytes(saved)
                path.chmod(0o755)

    def test_missing_depot_folder_fails(self):
        shutil.rmtree(self.builds / "windows")
        self.assertFails("windows: there is no")

    def test_source_and_test_files_fail(self):
        cases = {
            "main.gd": "looks like source", "project.godot": "looks like source",
            "src/world/town.tscn": "looks like source", "build_game.sh": "looks like source",
            "tests/test_pool.gd": "looks like a test", "test_build.txt": "looks like a test",
            "notes.txt": "is not part of the game",
        }
        for name, problem in cases.items():
            with self.subTest(name=name):
                planted = self.builds / "windows" / name
                write(planted, b"x", 1)
                self.assertFails(f"windows: {name} {problem}")
                if "/" in name:
                    shutil.rmtree(self.builds / "windows" / name.split("/")[0])
                else:
                    planted.unlink()
        self.assertEqual(self.problems(), [])

    def test_wrong_programs_fail(self):
        windows_program(self.builds / "linux" / "nokomon.x86_64")
        (self.builds / "linux" / "nokomon.x86_64").chmod(0o755)
        linux_program(self.builds / "windows" / "nokomon.exe")
        self.assertFails("linux: nokomon.x86_64 is not an x86-64 Linux program",
                         "windows: nokomon.exe is not a Windows program")

    def test_linux_program_must_be_executable(self):
        (self.builds / "linux" / "nokomon.x86_64").chmod(0o644)
        self.assertFails("linux: nokomon.x86_64 cannot be started")

    def test_sizes_are_checked(self):
        write(self.builds / "linux" / "nokomon.pck", b"GDPC", 10)
        write(self.builds / "windows" / "nokomon.exe", b"MZ", 1024)
        self.assertFails("linux: nokomon.pck is 10 bytes", "windows: nokomon.exe is 1024 bytes")

    def test_pack_from_another_engine_fails(self):
        game_pack(self.builds / "linux" / "nokomon.pck", engine=(4, 6, 0))
        self.assertFails("linux: nokomon.pck was made by Godot 4.6.0, not 4.7.1")

    def test_version_must_be_the_games(self):
        self.edit("app_build.vdf", '"Nokomon 0.1.0"', '"Nokomon 9.9.9"')
        self.assertFails('not "Nokomon 0.1.0" from project.godot')

    def test_public_branch_fails(self):
        self.edit("app_build.vdf", '"SetLive" ""', '"SetLive" "default"')
        self.assertFails("public branch")

    def test_depots_must_map_both_builds(self):
        self.edit("depot_windows.vdf", '"windows/*"', '"linux/*"')
        self.assertFails("two depots map linux/*", "no depot for windows")

    def test_depot_numbers_must_match(self):
        self.edit("depot_linux.vdf", '"DepotID" "1000002"', '"DepotID" "1000003"')
        self.assertFails("depot_linux.vdf is depot '1000003', not 1000002")

    def test_parser_rejects_broken_files(self):
        for text in ('"A" { "b" "c"', '"A" "b" }', '"A" { "b" "c" "b" "d" }', '"A"'):
            with self.subTest(text=text), self.assertRaises(steam_depots.Problem):
                steam_depots.parse_vdf(text)
        self.assertEqual(steam_depots.parse_vdf('// note\n"A" { "b" "c // d" e { } }'),
                         {"A": {"b": "c // d", "e": {}}})


if __name__ == "__main__":
    os.chdir(ROOT)
    unittest.main()
