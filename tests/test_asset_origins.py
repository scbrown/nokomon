"""Offline inventory checks on synthetic tracked files, and one on this repository itself."""
import hashlib
import json
import importlib.util
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/asset_origins.py"
spec = importlib.util.spec_from_file_location("asset_origins", SCRIPT)
origins = importlib.util.module_from_spec(spec)
spec.loader.exec_module(origins)


class InventoryTests(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        self.git("init", "-q")
        self.write("tests/test_picture_sources.py", """
raise AssertionError("metadata must never execute")
PICTURES = {".png", ".svg"}
MADE_BY_SCRIPTS = {"scripts/make.py": "assets/fonts/*.png"}
DRAWN_BY_HAND = {"art.svg": "sketch"}
""")
        self.write("export_presets.cfg", """
[preset.0]
exclude_filter="design/*,assets/*"
[preset.1]
exclude_filter="design/*"
""")
        self.write("pxl.toml", """
[project]
src = "art/pxl"
out = "assets"
[[images]]
sprite = "bud"
out = "assets/bud.png"
[atlases.leaves]
sources = ["tree.pxl"]
""")
        self.write("assets/fonts/README.md", """Test 1 by Author, from <https://example.invalid/test>,
| `tiny.fnt` | 4 |
""")
        for path in ["assets/bud.png", "assets/leaves.png", "art.svg", "scripts/make.py",
                     "assets/fonts/tiny.fnt", "assets/fonts/tiny.png", "design/a.PNG",
                     ".hidden/a.png", "docs/.gdignore", "docs/sub/a.png"]:
            self.write(path, "sample")
        self.git("add", "-f", ".")
        self.write("loose.png", "untracked")

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.root, check=True)

    def write(self, path, text):
        file = self.root / path
        file.parent.mkdir(exist_ok=True, parents=True)
        file.write_text(text, encoding="utf-8")

    def test_stable_tracked_rows(self):
        rows, errors = origins.inventory(self.root)
        self.assertEqual(errors, [])
        self.assertEqual(origins.inventory(self.root)[0], rows)
        by_path = {row["path"]: row for row in rows}
        self.assertEqual([r["path"] for r in rows], sorted(by_path))
        self.assertEqual(len(rows), 8)
        self.assertNotIn("loose.png", by_path)
        for path in ["design/a.PNG", ".hidden/a.png", "docs/sub/a.png"]:
            self.assertFalse(by_path[path]["exported"])
            self.assertEqual(by_path[path]["source"], "unknown")
        self.assertTrue(by_path["assets/bud.png"]["exported"])
        self.assertEqual(by_path["art.svg"]["sha256"], hashlib.sha256(b"sample").hexdigest())
        self.assertEqual(by_path["art.svg"]["source"], {"drawing": "sketch"})
        self.assertIn("atlas", by_path["assets/leaves.png"]["source"])
        page = by_path["assets/fonts/tiny.png"]
        self.assertEqual(page["source"]["script"], "scripts/make.py")
        self.assertIn("Test 1", by_path[page["descriptor"]]["source"]["font"])

    def test_one_preset_exports_an_unmapped_picture(self):
        def presets(last_filter):
            self.write("export_presets.cfg", f"""
[preset.0]
exclude_filter="design/*,build/*"
[preset.1]
exclude_filter="design/*,build/*"
[preset.2]
exclude_filter="{last_filter}"
""")

        presets("design/*,build/*")
        before, errors = origins.inventory(self.root)
        self.assertEqual(errors, [])
        presets("build/*")
        after, errors = origins.inventory(self.root)
        self.assertEqual(errors, ["design/a.PNG: unknown source"])
        self.assertEqual(list(origins.differences(before, after)), [
            "design/a.PNG: changed exported",
        ])
        picture = next(row for row in after if row["path"] == "design/a.PNG")
        self.assertTrue(picture["exported"])
        self.assertEqual(picture["source"], "unknown")

    def test_new_nested_ignore_only_excludes_its_subtree(self):
        self.write("assets/drafts/sub/a.png", "draft")
        self.write("assets/live/a.png", "live")
        self.git("add", "-f", "assets")
        before, errors = origins.inventory(self.root)
        self.assertEqual(errors, [
            "assets/drafts/sub/a.png: unknown source", "assets/live/a.png: unknown source",
        ])

        self.write("assets/drafts/.gdignore", "")
        self.git("add", "-f", "assets/drafts/.gdignore")
        after, errors = origins.inventory(self.root)
        self.assertEqual(errors, ["assets/live/a.png: unknown source"])
        self.assertEqual(list(origins.differences(before, after)), [
            "assets/drafts/sub/a.png: changed exported",
        ])
        by_path = {row["path"]: row for row in after}
        self.assertFalse(by_path["assets/drafts/sub/a.png"]["exported"])
        self.assertTrue(by_path["assets/live/a.png"]["exported"])

    def test_unknown_ambiguous_and_missing(self):
        self.write("new.png", "new")
        self.git("add", "-f", "new.png")
        (self.root / "art.svg").unlink()
        with (self.root / "pxl.toml").open("a") as file:
            file.write('[[images]]\nsprite="other"\nout="assets/bud.png"\n')
        rows, errors = origins.inventory(self.root)
        self.assertEqual(errors, [
            "art.svg: missing tracked regular file",
            "assets/bud.png: ambiguous source",
            "new.png: unknown source",
        ])
        by_path = {r["path"]: r for r in rows}
        self.assertEqual(by_path["new.png"]["source"], "unknown")
        self.assertEqual(len(by_path["assets/bud.png"]["source"]["ambiguous"]), 2)
        self.assertEqual(by_path["art.svg"]["sha256"], "unknown")

    def test_mapping_and_bytes_change_independently(self):
        before, _ = origins.inventory(self.root)
        self.assertEqual(list(origins.differences(before, before)), [])
        config = (self.root / "pxl.toml").read_text()
        self.write("pxl.toml", config.replace('"bud"', '"flower"'))
        self.write("art.svg", "different")
        self.git("rm", "--cached", "-q", "design/a.PNG")
        after, errors = origins.inventory(self.root)
        self.assertEqual(errors, [])
        self.assertEqual(list(origins.differences(before, after)), [
            "art.svg: changed sha256", "assets/bud.png: changed source", "design/a.PNG: removed",
        ])

    def run_cli(self, *args):
        script = self.root / "scripts/asset_origins.py"
        script.write_bytes(SCRIPT.read_bytes())
        return subprocess.run([sys.executable, script, *args], cwd=self.root,
                              text=True, capture_output=True)

    def test_missing_filter_is_an_error_but_empty_filter_exports(self):
        config = (self.root / "export_presets.cfg").read_text() + """
[preset.1.options]
[preset.2]
name="Web"
"""
        self.write("export_presets.cfg", config)
        missing = self.run_cli()
        self.assertNotEqual(missing.returncode, 0)
        self.assertIn("preset.2", missing.stderr)
        self.assertIn("exclude_filter", missing.stderr)
        self.assertEqual(missing.stdout, "")

        self.write("export_presets.cfg", config + 'exclude_filter=""\n')
        empty = self.run_cli()
        self.assertEqual(empty.returncode, 1)
        self.assertEqual(empty.stderr.splitlines(), ["design/a.PNG: unknown source"])
        rows = {row["path"]: row for row in json.loads(empty.stdout)}
        self.assertTrue(rows["design/a.PNG"]["exported"])

    def test_cli_compares_saved_report_and_source_directory(self):
        first = self.run_cli()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(json.loads(first.stdout), origins.inventory(self.root)[0])
        self.write("origins.json", first.stdout)
        same = self.run_cli("--check", "origins.json")
        self.assertEqual(same.returncode, 0, same.stderr)
        self.assertEqual(first.stdout, same.stdout)
        config = (self.root / "pxl.toml").read_text()
        self.write("pxl.toml", config.replace("art/pxl", "art/new"))
        changed = self.run_cli("--check", "origins.json")
        self.assertEqual(changed.returncode, 1)
        self.assertEqual(changed.stderr.splitlines(), [
            "assets/bud.png: changed source", "assets/leaves.png: changed source",
        ])

    def test_unavailable_font_source_and_script(self):
        self.write("assets/fonts/README.md", "")
        (self.root / "scripts/make.py").unlink()
        _, errors = origins.inventory(self.root)
        self.assertIn("assets/fonts/tiny.fnt: unknown source", errors)
        self.assertIn("assets/fonts/tiny.png: unknown source", errors)
        self.assertIn("scripts/make.py: missing tracked regular file", errors)


class RepositoryTests(unittest.TestCase):
    def test_every_exported_image_and_font_has_one_origin(self):
        rows, errors = origins.inventory(origins.ROOT)
        self.assertEqual(errors, [])
        # An inventory that sees almost nothing must not pass.
        self.assertGreater(sum(row["exported"] for row in rows), 400)


if __name__ == "__main__":
    unittest.main()
