"""The ready questions of tools/knowledge, asked of the real project: each with an answer that
has to be there and one that must not be. Also holes made on purpose, one changed file, and the
pendant. Needs the program quipu, and says so where it is missing.
"""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path[:0] = [str(ROOT / "tools/knowledge"), str(ROOT / "tests")]
import knowledge
from test_knowledge import copy_of_the_project

CAP = '"cap"'
PEOPLE = "art/pxl/characters/people.pxl"


def line(path, text, after="", root=ROOT):
    """The line where `text` stands, the first one after `after`: files grow."""
    whole = (root / path).read_text()
    return whole.count("\n", 0, whole.index(text, whole.index(after))) + 1


# question: what it is asked about, a row that has to be there, a row that must not.
# "?" stands for any value, and "...x" for any text with x in it.
WANTED = {
    "who-is": ("porter", {"thing": "figure:porter", "kind": "Figure"}, {"thing": "item:bowler_hat"}),
    "everything-about": (
        "creature:mossling",
        {"fact": "affinity", "value": "affinity:Plant", "where": "...src/data/creatures/mossling.tres:"},
        {"value": "affinity:Fire"},
    ),
    "what-draws": (
        "figure:porter",
        {"drawing": "sprite:porter_down", "picture": "file:assets/gen/porter_sheet.png", "regions": f"...cap:{line(PEOPLE, CAP, 'porter_down')}"},
        {"drawing": "sprite:elder_down"},
    ),
    "which-colors": ("figure:porter", {"palette": "palette:porter", "colors": "...cap=#302c27:"}, {"palette": "palette:elder"}),
    "what-uses": (
        "item:bowler_hat",
        {"user": "file:src/world/features/keepsakes.gd", "where": f"src/world/features/keepsakes.gd:{line('src/world/features/keepsakes.gd', 'bowler_hat')}"},
        {"user": "file:src/game/world_clock.gd"},
    ),
    "what-changes": (
        "sprite:porter_down",
        {"changes": "file:assets/gen/porter_sheet.png", "kind": "Picture"},
        {"changes": "file:assets/gen/elder_sheet.png"},
    ),
    "which-tests": ("creature:tarrier", {"test": "file:tests/test_field_journal.gd", "how": "by name"}, {"test": "file:tests/test_settings.gd"}),
    "in-the-book": (
        "figure:porter",
        {"part": "Making it", "heading": "Map", "where": "...docs/book/src/making/map.md:"},
        {"says": "...Nokomon has no potions"},
    ),
    "what-the-vision-says": (
        "potions",
        {"heading": "Recovery and endurance", "says": "...no potions", "standing": "settled"},
        {"where": "...docs/book"},
    ),
    "only-proposed": ("porter", {"heading": "Progress", "says": "...bowler hat"}, {"where": "...VISION.md"}),
    "decisions": ("", {"decision": "decision:water_to_town", "price": "...Brackenewts are gone"}, {"title": "Bowler Hat"}),
    "where-a-decision-leads": (
        "decision:water_to_town",
        {"looks": "file:src/game/habitats.gd", "fact": "fact:water_goes_to", "where": "...src/game/habitats.gd:"},
        {"looks": "decision:water_to_town"},
    ),
    "where-a-text-is-from": (
        "every Sunday",
        {"of": "item:bowler_hat", "where": f"src/data/items/bowler_hat.tres:{line('src/data/items/bowler_hat.tres', 'every Sunday')}"},
        {"of": "item:straw_boater"},
    ),
    "where-to-meet": ("creature:mossling", {"spawn": "spawn:mossling", "lowest": 3, "highest": 4}, {"spawn": "spawn:gloamoth"}),
    "who-learns": (
        "move:leaf_flick",
        {"creature": "creature:mossling", "learns": "leaf_flick at level 1", "where": f"src/data/creatures/mossling.tres:{line('src/data/creatures/mossling.tres', 'leaf_flick')}"},
        {"creature": "creature:cindervole"},
    ),
    "what-is-in": ("src/battle/battle_rules.gd", {"name": "technique_damage", "kind": "CodeSymbol"}, {"name": "open_journal"}),
    "when-it-may-be-told": (
        "decision:water_to_town",
        {"fact": "fact:water_goes_to", "value": "town", "part": "This gives something away"},
        {"fact": "fact:guardian_calmed"},
    ),
}


def fits(row, wanted):
    return all(
        key in row and (value == "?" or row[key] == value or isinstance(value, str) and value.startswith("...") and value[3:] in str(row[key]))
        for key, value in wanted.items()
    )


class WithQuipu(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        try:
            knowledge.quipu()
        except knowledge.Trouble as trouble:
            raise unittest.SkipTest(str(trouble))
        folder = tempfile.TemporaryDirectory()
        cls.addClassCleanup(folder.cleanup)
        cls.folder = Path(folder.name)


class QuestionTest(WithQuipu):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.know = knowledge.Knowledge(ROOT, cls.folder / "know")
        cls.know.build()

    def test_every_question(self):
        self.assertEqual(set(WANTED), set(knowledge.questions()))
        with self.know.open() as session:
            for name, (about, wanted, unwanted) in WANTED.items():
                with self.subTest(name):
                    answer = self.know.ask(name, about, session)
                    self.assertTrue(answer["whole"])
                    self.assertTrue(any(fits(row, wanted) for row in answer["rows"]), answer["rows"][:12])
                    # A wrong key in `unwanted` would let any answer pass.
                    self.assertLessEqual(set(unwanted), set(answer["rows"][0]))
                    self.assertFalse([row for row in answer["rows"] if fits(row, unwanted)])

    def test_nothing_known_is_no_row_and_nonsense_is_trouble(self):
        with self.know.open() as session:
            self.assertEqual(self.know.ask("who-is", "zxqv", session)["rows"], [])
            self.assertEqual(self.know.ask("where-to-meet", "item:bowler_hat", session)["rows"], [])
            for name, about in (("no-question", "porter"), ("what-draws", ""), ("what-draws", "zxqv")):
                self.assertRaises(knowledge.Trouble, self.know.ask, name, about, session)
            self.assertFalse(self.know.ask("who-learns", "Leaf Flick", session)["guessed"])
            self.assertTrue(self.know.ask("who-learns", "Leaf Flock of leaves", session)["guessed"])
            # Most tests of a decision never name its fact, but the script that keeps it.
            through = {"test": "file:tests/test_swimming.gd", "how": "through src/game/water_decision.gd"}
            for thing in ("fact:water_goes_to", "decision:water_to_town"):
                self.assertTrue(any(fits(row, through) for row in self.know.ask("which-tests", thing, session)["rows"]), thing)
            # What somebody types stays a word, whatever is in it.
            self.assertEqual(self.know.ask("who-is", 'porter") || ("a" = "a', session)["rows"], [])

    def test_over_mcp(self):
        asked = [
            {"id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26"}},
            {"method": "notifications/initialized"},
            {"id": 2, "method": "tools/list"},
            {"id": 3, "method": "tools/call", "params": {"name": "know_find", "arguments": {"words": "the hat of the porter"}}},
            {"id": 4, "method": "tools/call", "params": {"name": "know_ask", "arguments": {"name": "who-learns", "about": "Leaf Flick"}}},
            {"id": 5, "method": "tools/call", "params": {"name": "know_ask", "arguments": {}}},
            {"id": 6, "method": "nonsense"},
        ]
        done = subprocess.run(
            [ROOT / "tools/knowledge/nokomon-know", "mcp"], input="".join(json.dumps({"jsonrpc": "2.0", **a}) + "\n" for a in asked),
            capture_output=True, text=True, timeout=120, env=knowledge.os.environ | {"NOKOMON_KNOWLEDGE": str(self.know.folder)},
        )
        answers = {a["id"]: a for a in map(json.loads, done.stdout.splitlines())}
        self.assertEqual(sorted(answers), [1, 2, 3, 4, 5, 6], done.stderr)
        self.assertEqual([tool["name"] for tool in answers[2]["result"]["tools"]], ["know_find", "know_ask", "know_answer", "know_questions"])
        self.assertTrue(json.loads(answers[3]["result"]["content"][0]["text"])[0]["where"].startswith("art/pxl/characters/people.pxl:"))
        self.assertIn("creature:mossling", answers[4]["result"]["content"][0]["text"])
        self.assertTrue(answers[5]["result"]["isError"])
        self.assertIn("error", answers[6])


class ChangeTest(WithQuipu):
    def test_one_changed_file_makes_the_same_store_as_all_of_them(self):
        root = copy_of_the_project(self.folder)
        know = knowledge.Knowledge(root, self.folder / "know")
        self.assertEqual(know.build()["store"], "made anew")
        for name, before, after in (
            ("src/data/items/bowler_hat.tres", "Bowler Hat", "Melon \\\"Hat\\\" of the “porter”"),
            ("art/pxl/characters/people.pxl", '"cap"', '"lid"'),
        ):
            path = root / name
            text = path.read_text()
            self.assertIn(before, text)
            path.write_text(text.replace(before, after))
            done = know.build()
            self.assertEqual(done["read"], [name])
            self.assertRegex(done["store"], r"^\d+ facts out, \d+ in$")
        self.assertEqual(know.build()["store"], "as it was")
        with knowledge.quick_folder() as quick:
            shutil.copyfile(know.store, quick / "store.db")
            held = knowledge.run(quick, "export", "--format", "ntriples", "--db", quick / "store.db")
        self.assertTrue(sorted(held.splitlines()) == sorted(know.folder.joinpath("facts.nt").read_text().splitlines()), "the store holds something else")
        self.assertEqual(know.ask("who-is", "melon \"hat\" of the “porter”")["rows"][0]["thing"], "item:bowler_hat")


class HoleTest(WithQuipu):
    def test_the_project_has_none(self):
        self.assertEqual(knowledge.Knowledge(ROOT, self.folder / "real").holes(), [])

    def test_holes_made_on_purpose(self):
        root = copy_of_the_project(self.folder)

        def change(name, before, after):
            path = root / name
            text = path.read_text()
            self.assertIn(before, text)
            path.write_text(text.replace(before, after, 1))

        change("src/data/creatures/tarrier.tres", "battle_texture = ", "other_texture = ")
        change("src/data/items/bowler_hat.tres", 'display_name = "Bowler Hat"', 'display_name = "Leaf Flick"')
        change("src/data/creatures/mossling.tres", '&"leaf_flick"', '&"leaf_flock"')
        with open(root / "src/game/world_clock.gd", "a") as script:
            script.write('\nconst GONE := preload("res://assets/gen/gone_for_good.png")\n')
        last = len((root / "src/game/world_clock.gd").read_text().splitlines())
        know = knowledge.Knowledge(root, self.folder / "know")
        found = {(hole["what"], hole["thing"]): hole["where"] for hole in know.holes()}
        self.assertEqual(set(found), {
            ("a creature without a picture", "creature:tarrier"),
            ("one word for two things", "word:leaf-flick"),
            ("named, but not there", "move:leaf_flock"),
            ("named, but not there", "file:assets/gen/gone_for_good.png"),
        })
        self.assertEqual(found["named, but not there", "file:assets/gen/gone_for_good.png"], [f"src/game/world_clock.gd:{last}"])
        self.assertEqual(found["named, but not there", "move:leaf_flock"], [f"src/data/creatures/mossling.tres:{line('src/data/creatures/mossling.tres', 'leaf_flock', root=root)}"])
        self.assertTrue(all(found.values()), found)
        with self.assertRaisesRegex(knowledge.Trouble, "no pendant with holes"):
            know.pendant(self.folder / "pendant")
        self.assertFalse((self.folder / "pendant").exists())


class PendantTest(WithQuipu):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        cls.know = knowledge.Knowledge(ROOT, cls.folder / "know")
        cls.know.pendant(cls.folder / "pendant")

    def test_a_stranger_loads_it_and_asks(self):
        taken = knowledge.try_pendant(self.folder / "pendant", "who-learns", "move:leaf_flick")
        self.assertEqual(taken["outcome"], "staged")
        self.assertEqual(sorted(taken["questions"]), sorted(f"nokomon/{name}" for name in knowledge.questions()))
        self.assertIn(knowledge.maker.iri("creature:mossling"), [row["creature"] for row in taken["rows"]])

    def test_two_of_them_are_the_same(self):
        knowledge.Knowledge(ROOT, self.folder / "again").pendant(self.folder / "second")
        one, two = self.folder / "pendant", self.folder / "second"
        self.assertEqual({f.name for f in one.iterdir()}, {f.name for f in two.iterdir()})
        for file in one.iterdir():
            if not file.name.startswith("manifest"):
                self.assertTrue(file.read_bytes() == (two / file.name).read_bytes(), file.name)
        # The manifest also names the store that made it, each store has a name of its own, and
        # share_id is a hash of the manifest.
        first, second = (json.loads((folder / "manifest.json").read_text()) for folder in (one, two))
        self.assertEqual({key for key in first if first[key] != second[key]}, {"store_id", "share_id"})

    def test_a_private_word_stops_it(self):
        keep = self.folder / "keep.toml"
        keep.write_text("[rules]\n\"a name to keep\" = 'Mossling'\n")
        with self.assertRaisesRegex(knowledge.Trouble, "a name to keep"):
            self.know.pendant(self.folder / "leak", [keep])
        self.assertFalse((self.folder / "leak").exists())
        keep.write_text("[rules]\n")
        with self.assertRaisesRegex(knowledge.Trouble, "holds no rules"):
            self.know.pendant(self.folder / "leak", [keep])

    def test_it_writes_over_nothing(self):
        self.assertRaises(knowledge.Trouble, self.know.pendant, self.folder / "pendant")


if __name__ == "__main__":
    unittest.main()
