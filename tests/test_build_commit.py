"""A built game knows the commit it was made from: scripts/build_game.sh puts commit.txt into the
game file, and leaves nothing of it in the checkout.

Run: python3 tests/test_build_commit.py

The build runs in a copy of the script and the export presets, in a git repository of its own, with a
stand-in for Godot that packs what the presets would pack, so nothing is fetched and no game is built.
"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
EDITOR = "Godot_v4.7.1-stable_linux.x86_64"

# Packs the files that the preset's include_filter names, as Godot does, into the pack beside the game.
GODOT = r"""#!/usr/bin/env bash
set -eu
target=""
while [[ $# -gt 0 ]]; do
	case $1 in
		--export-release) target="$3"; shift 3 ;;
		*) shift ;;
	esac
done
[[ -n $target ]] || exit 0
folder="$(dirname "$target")"
echo game > "$target"
case $target in *.html) pack="$folder/index.pck" ;; *) pack="$folder/nokomon.pck" ;; esac
: > "$pack"
filter="$(grep -m1 '^include_filter=' export_presets.cfg)"
for name in commit.txt NOTICES.txt; do
	if [[ $filter == *"$name"* && -f $name ]]; then
		printf '%s\n' "$name" >> "$pack"
		cat "$name" >> "$pack"
	fi
done
echo "pack: $pack"
"""

STAND_INS = {
    "uname": "#!/bin/sh\necho Linux\n",
    # The tools are stand-ins, so their checksums cannot match.
    "sha256sum": "#!/bin/sh\nexit 0\n",
    "timeout": '#!/bin/sh\nshift\nexec "$@"\n',
    "du": "#!/bin/sh\necho '0 total'\n",
}


def run(*words, cwd, env=None):
    return subprocess.run(list(words), cwd=cwd, env=env, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=120)


class CommitInTheBuild(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.work = Path(work.name)
        self.project = self.work / "project"
        (self.project / "scripts").mkdir(parents=True)
        (self.project / "tools/knowledge").mkdir(parents=True)
        shutil.copy(ROOT / "scripts/build_game.sh", self.project / "scripts/build_game.sh")
        shutil.copy(ROOT / "export_presets.cfg", self.project / "export_presets.cfg")
        shutil.copy(ROOT / ".gitignore", self.project / ".gitignore")
        (self.project / "NOTICES.txt").write_text("notices\n")
        (self.project / "tools/knowledge/nokomon-know").write_text("print('answers')\n")
        self.bin = self.work / "bin"
        self.bin.mkdir()
        for name, text in STAND_INS.items():
            (self.bin / name).write_text(text)
            (self.bin / name).chmod(0o755)
        self.tools = self.work / "tools"
        self.tools.mkdir()
        (self.tools / EDITOR).write_text(GODOT)
        (self.tools / EDITOR).chmod(0o755)
        (self.project / ".godot/imported").mkdir(parents=True)
        git = ["git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", "-c", "commit.gpgsign=false"]
        for words in (["git", "init", "-q"], ["git", "add", "-A"], git + ["commit", "-q", "-m", "a"]):
            done = run(*words, cwd=self.project)
            self.assertEqual(done.returncode, 0, done.stderr)
        self.commit = run("git", "rev-parse", "HEAD", cwd=self.project).stdout.strip()
        self.env = os.environ | {"PATH": str(self.bin) + os.pathsep + os.environ["PATH"], "NOKOMON_BUILD_TOOLS": str(self.tools)}

    def build(self, *targets):
        done = run("bash", "scripts/build_game.sh", *targets, cwd=self.project, env=self.env)
        self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
        return done

    def test_the_game_file_carries_the_commit(self):
        self.build("web", "linux")
        for pack in ("build/web/index.pck", "build/linux/nokomon.pck"):
            packed = (self.project / pack).read_text()
            self.assertIn("commit.txt\n" + self.commit + "\n", packed, pack)

    def test_the_checkout_is_left_as_it_was(self):
        self.build("web")
        self.assertFalse((self.project / "commit.txt").exists())
        status = run("git", "status", "--porcelain", "--ignored", "--", "commit.txt", cwd=self.project).stdout
        self.assertEqual(status, "")

    def test_a_build_that_fails_leaves_no_commit_txt_either(self):
        (self.tools / EDITOR).write_text("#!/bin/sh\necho ERROR: broken\nexit 1\n")
        done = run("bash", "scripts/build_game.sh", "web", cwd=self.project, env=self.env)
        self.assertNotEqual(done.returncode, 0)
        self.assertFalse((self.project / "commit.txt").exists())

    def test_every_preset_packs_it(self):
        for line in (ROOT / "export_presets.cfg").read_text().splitlines():
            if line.startswith("include_filter="):
                self.assertIn("commit.txt", line)


if __name__ == "__main__":
    unittest.main()
