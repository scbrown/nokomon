"""A first import that ends early does not stop the build: scripts/build_game.sh says so and imports
once more, before the import that counts. What is still wrong in that one stops the build.

Run: python3 tests/test_build_import.py

The build runs in a copy of the script, with a stand-in for Godot, so nothing is fetched and no game is built.
"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
EDITOR = "Godot_v4.7.1-stable_linux.x86_64"

# As Godot does, it reports errors while nothing is imported yet, also when the import then goes well.
# The file "ends" has a line for each import: the exit code of one that ends early, or "good".
# With a file "fault" every import reports a real error.
GODOT = r"""#!/usr/bin/env bash
set -eu
here="$(dirname "$0")"
target=""
import=""
while [[ $# -gt 0 ]]; do
	case $1 in
		--import) import=yes; shift ;;
		--export-release) target="$3"; shift 3 ;;
		*) shift ;;
	esac
done
if [[ -n $import ]]; then
	echo import >> "$here/imports"
	number="$(wc -l < "$here/imports")"
	end="$(sed -n "${number}p" "$here/ends")"
	echo "import $number begins"
	[[ -e .godot/imported/picture ]] || echo "ERROR: Failed loading resource: picture"
	[[ ! -e $here/fault ]] || echo "ERROR: a real fault"
	if [[ ${end:-good} != good ]]; then
		for step in {1..200}; do echo "step $step"; done
		echo "Program crashed"
		for frame in {1..30}; do echo "frame $frame"; done
		echo "the last words of import $number"
		exit "$end"
	fi
	mkdir -p .godot/imported
	touch .godot/imported/picture
fi
if [[ -n $target ]]; then
	echo game > "$target"
	echo pack > "$(dirname "$target")/index.pck"
fi
"""

STAND_INS = {
    "uname": "#!/bin/sh\necho Linux\n",
    # The tools are stand-ins, so their checksums cannot match.
    "sha256sum": "#!/bin/sh\nexit 0\n",
    "timeout": '#!/bin/sh\nshift\nexec "$@"\n',
    "du": "#!/bin/sh\necho '0 total'\n",
    # The folder is no checkout, whatever lies around it.
    "git": "#!/bin/sh\nexit 1\n",
}


class FirstImport(unittest.TestCase):
    def setUp(self):
        self.fresh()

    def fresh(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.project = Path(work.name, "project")
        (self.project / "scripts").mkdir(parents=True)
        (self.project / "tools/knowledge").mkdir(parents=True)
        shutil.copy(ROOT / "scripts/build_game.sh", self.project / "scripts/build_game.sh")
        (self.project / "tools/knowledge/nokomon-know").write_text("print('answers')\n")
        self.bin = Path(work.name, "bin")
        self.tools = Path(work.name, "tools")
        for folder, files in ((self.bin, STAND_INS), (self.tools, {EDITOR: GODOT})):
            folder.mkdir()
            for name, text in files.items():
                (folder / name).write_text(text)
                (folder / name).chmod(0o755)

    def build(self, *ends, fault=False):
        """Builds with imports that end like this, and gives the run and the number of imports."""
        (self.tools / "ends").write_text("".join(f"{end}\n" for end in ends))
        if fault:
            (self.tools / "fault").touch()
        env = os.environ | {"PATH": str(self.bin) + os.pathsep + os.environ["PATH"], "NOKOMON_BUILD_TOOLS": str(self.tools)}
        env.pop("NOKOMON_SOUND_PACK", None)
        done = subprocess.run(["bash", "scripts/build_game.sh", "web"], cwd=self.project, env=env, stdin=subprocess.DEVNULL,
                              capture_output=True, text=True, timeout=120)
        return done, len((self.tools / "imports").read_text().splitlines())

    def assert_built(self, done):
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertTrue((self.project / "build/web/index.html").exists())

    def assert_stopped(self, done):
        self.assertNotEqual(done.returncode, 0, done.stdout + done.stderr)
        self.assertIn("Godot failed (exit ", done.stderr)
        self.assertFalse((self.project / "build/web/index.html").exists())

    def test_one_that_ends_early_is_said_and_made_again(self):
        # A crash, the end of the time limit, and an error.
        for code in (139, 124, 1):
            with self.subTest(code=code):
                self.fresh()
                done, imports = self.build(code)
                self.assert_built(done)
                self.assertEqual(imports, 3)
                said = [line for line in done.stderr.splitlines() if "did not finish" in line]
                self.assertEqual(len(said), 1, done.stderr)
                self.assertIn(f"exit {code}", said[0])
                self.assertIn("the last words of import 1", done.stderr)
                self.assertNotIn("import 2", done.stderr)
                # The report of a crash is there whole, and the long way to it is not.
                self.assertIn("step 200\nProgram crashed\nframe 1\n", done.stderr)
                self.assertNotIn("step 1\n", done.stderr)

    def test_one_that_finishes_is_passed_over_in_silence(self):
        done, imports = self.build()
        self.assert_built(done)
        self.assertEqual(imports, 2)
        self.assertEqual([line for line in done.stderr.splitlines() if "import" in line or "ERROR" in line], [])

    def test_a_real_error_still_stops_the_build(self):
        for ends in ((), (139,)):
            with self.subTest(ends=ends):
                self.fresh()
                done, _ = self.build(*ends, fault=True)
                self.assert_stopped(done)
                self.assertIn("ERROR: a real fault", done.stderr)

    def test_imports_that_all_end_early_stop_the_build(self):
        done, imports = self.build(139, 139, 139, 139)
        self.assert_stopped(done)
        self.assertEqual(imports, 3)
        for number in (1, 2, 3):
            self.assertIn(f"the last words of import {number}", done.stderr)

    def test_an_imported_project_has_only_the_import_that_counts(self):
        (self.project / ".godot/imported").mkdir(parents=True)
        (self.project / ".godot/imported/picture").touch()
        done, imports = self.build(139)
        self.assert_stopped(done)
        self.assertEqual(imports, 1)

    def test_no_log_is_left_behind(self):
        self.build(139)
        self.assertEqual(sorted(path.name for path in self.tools.iterdir() if path.name.startswith("tmp.")), [])


if __name__ == "__main__":
    unittest.main()
