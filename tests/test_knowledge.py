"""The facts that tools/knowledge reads from the project, and finding things by ordinary words.
Needs only Python. What is asked of Quipu is in test_knowledge_questions.py.
"""
import json
import os
from pathlib import Path
import re
import shutil
import sys
import tempfile
import tomllib
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/knowledge"))
import facts
import knowledge


def copy_of_the_project(folder):
    """A project to change: what is read is copied, and everything else is there by its name."""
    root = Path(folder) / "project"
    for name in facts.project_files(ROOT):
        target = root / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name.endswith(facts.READ):
            shutil.copyfile(ROOT / name, target)
        else:
            target.touch()
    return root


class FactsTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.folder = Path(folder.name)
        cls.know = knowledge.Knowledge(ROOT, cls.folder / "know")
        cls.know.make_facts()
        cls.text = (cls.folder / "know/facts.nt").read_text()
        names, read, _, _ = cls.know._look()
        cls.facts = facts.link(names, read)

    def test_same_project_same_bytes(self):
        again = knowledge.Knowledge(ROOT, self.folder / "again")
        again.find("Mossling")
        self.know.find("Mossling")
        for name in ("facts.nt", "index.json"):
            self.assertTrue((self.folder / "know" / name).read_bytes() == (self.folder / "again" / name).read_bytes(), name)

    def test_every_fact_has_a_line_that_is_there(self):
        lines = {}
        for subject, predicate, value, place in self.facts:
            path, _, line = place.rpartition(":")
            if path not in lines:
                self.assertTrue((ROOT / path).is_file(), place)
                lines[path] = (ROOT / path).read_bytes().count(b"\n") + 1 if path.endswith(facts.READ) else 1
            self.assertTrue(1 <= int(line) <= lines[path], f"{subject} {predicate} {value}: {place}")

    def test_far_from_the_most_that_quipu_takes(self):
        # It checks no more than 100,000 facts at once when somebody loads the pendant.
        self.assertLess(self.text.count("\n"), 90_000)

    def test_pages_know_their_part_of_the_book(self):
        parts = {subject: value for subject, predicate, value, _ in self.facts if predicate == "part"}
        pages = {f"file:{p.relative_to(ROOT).as_posix()}" for p in (ROOT / "docs/book/src").rglob("*.md")} - {"file:docs/book/src/SUMMARY.md"}
        self.assertEqual(pages - set(parts), set())
        for part in ("Playing", "This gives something away", "Beyond the vision", "Making it"):
            self.assertIn(part, parts.values())

    def test_nothing_private_in_it(self):
        for name, rule in tomllib.loads((ROOT / "tools/knowledge/private.toml").read_text())["rules"].items():
            self.assertIsNone(re.search(rule, self.text), name)

    def test_one_changed_file(self):
        root = copy_of_the_project(self.folder)
        # What is read already is told by its content, so the copy need not be read again.
        shutil.copytree(self.folder / "know", self.folder / "changed")
        know = knowledge.Knowledge(root, self.folder / "changed")
        know.make_facts()
        self.assertTrue((self.folder / "changed/facts.nt").read_text() == self.text, "the copy says something else")
        path = root / "src/data/items/bowler_hat.tres"
        path.write_text(path.read_text().replace("Bowler Hat", "Melon Hat"))
        os.utime(path, ns=(1, 1))
        self.assertEqual(know.make_facts()["read"], ["src/data/items/bowler_hat.tres"])
        whole = knowledge.Knowledge(root, self.folder / "whole")
        whole.make_facts()
        changed = (self.folder / "changed/facts.nt").read_text()
        self.assertTrue(changed == (self.folder / "whole/facts.nt").read_text(), "not the same as when all is read anew")
        self.assertTrue('"Melon Hat"' in changed and '"Bowler Hat"' not in changed)
        self.assertEqual(know.make_facts()["read"], [])
        # A file that is gone takes its facts with it.
        path.unlink()
        know.make_facts()
        self.assertFalse("Melon Hat" in (self.folder / "changed/facts.nt").read_text())


class FindTest(unittest.TestCase):
    """Ordinary words -> the place that has to be among the first of the answers."""

    WANTED = {
        "the hat of the porter": (1, "art/pxl/characters/people.pxl", "cap"),
        "Mossling": (1, "src/data/creatures/mossling.tres", None),
        "bowler hat": (1, "src/data/items/bowler_hat.tres", None),
        "damage of a technique": (1, "src/battle/battle_rules.gd", None),
        "raft on the pond": (2, "art/pxl/world/pond.pxl", None),
        "the ears of the familiar": (1, "art/pxl/characters/familiar.pxl", "ear"),
        "who brushed it every Sunday": (2, "src/data/items/bowler_hat.tres", None),
        "water of the spring for the town": (3, "src/data/decisions/water_to_town.tres", None),
    }

    @classmethod
    def setUpClass(cls):
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.know = knowledge.Knowledge(ROOT, folder.name)
        cls.know.find("Mossling")

    def test_words_lead_to_the_file(self):
        for words, (best, path, region) in self.WANTED.items():
            with self.subTest(words):
                hits = [hit for hit in self.know.find(words)[:best] if hit["where"].startswith(path + ":")]
                self.assertTrue(hits, [hit["where"] for hit in self.know.find(words)])
                if region:
                    line = int(hits[0]["where"].rpartition(":")[2])
                    self.assertIn(f'"{region}', (ROOT / path).read_text().splitlines()[line - 1])

    def test_nothing_for_words_that_mean_nothing_here(self):
        self.assertEqual(self.know.find("zxqv"), [])
        self.assertEqual(self.know.find("the of and"), [])
        self.assertRaises(knowledge.Trouble, self.know.thing, "zxqv")

    def test_a_thing_by_any_of_its_names(self):
        for said in ("creature:mossling", "Mossling", "the Mossling", "<urn:nokomon:creature:mossling>"):
            self.assertEqual(self.know.thing(said), "creature:mossling", said)
        self.assertEqual(self.know.thing("res://pxl.toml"), "file:pxl.toml")
        self.assertEqual(self.know.thing("porter"), "figure:porter")

    def test_other_words_are_words_of_the_project(self):
        known = json.loads((self.know.folder / "index.json").read_text())["postings"].keys()
        for word, others in tomllib.loads((ROOT / "tools/knowledge/words.toml").read_text()).items():
            for other in others:
                self.assertTrue(knowledge._stem(other) in known, f"{word} = {other}: the project has no such word")


if __name__ == "__main__":
    unittest.main()
