"""What the book answers to players: the right page, no secrets, and "I do not know that".
Needs only Python. The game and the book on the web are held to the same list, tests/asked.json,
by test_asking.gd and test_ask_page.py.
"""
import json
from pathlib import Path
import re
import shutil
import sys
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / "tools/knowledge"))
import facts
import players
from players import Answers, Save, both, has_come

ASKED = json.loads((ROOT / "tests/asked.json").read_text(encoding="utf-8"))
SAVES = ASKED["saves"]


def everything(answers, save):
    """All that somebody with this save can be told, whatever they ask."""
    texts = answers.questions(save)
    for number in range(len(answers.made["asks"])):
        told = answers.of(number, save)
        texts += [told["question"], told["says"], told["hint"], told["page"], *told["more"]]
    return "\n".join(texts)


class AnswersTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.found = players.graph(ROOT)
        cls.made = players.make(ROOT, cls.found)
        cls.answers = Answers(made=cls.made)

    def test_what_a_beginner_asks_brings_the_right_page(self):
        self.assertGreaterEqual(len(ASKED["beginner"]), 40)
        for words, page in ASKED["beginner"]:
            for name, save in SAVES.items():
                with self.subTest(words, save=name):
                    told = self.answers.answer(words, save)
                    self.assertEqual((told["known"], told["address"]), ("yes", page))
                    self.assertTrue(told["hint"] and told["page"])

    def test_what_nobody_wrote_down_is_not_known(self):
        for words in ASKED["unknown"]:
            for name, save in SAVES.items():
                with self.subTest(words, save=name):
                    told = self.answers.answer(words, save)
                    self.assertEqual((told["known"], told["hint"], told["more"]), ("no", "", []))
                    self.assertEqual(told["says"], self.made["say"]["unknown"])

    def test_what_is_too_early_is_told_later(self):
        for words, page, known in ASKED["later"]:
            for save, wanted in zip(SAVES.values(), known, strict=True):
                with self.subTest(words, wanted=wanted):
                    told = self.answers.answer(words, save)
                    self.assertEqual(told["known"], wanted)
                    self.assertEqual(told["address"], page if told["page"] else "")
                    if wanted == "later":
                        # Neither the question nor the page is named, for both may be a secret.
                        self.assertEqual((told["question"], told["page"], told["more"]), ("", "", []))

    def test_no_name_that_the_save_does_not_know(self):
        """Asks the graph and not players.toml, which might be wrong."""
        labels = {s: v for s, p, v, _ in self.found if p == "label"}
        known = [(labels[s], v.removeprefix("@fact:")) for s, p, v, _ in self.found
                 if p == "knownFrom" and s.partition(":")[0] in ("creature", "spirit")]
        self.assertGreater(len(known), 20)
        for name, save in SAVES.items():
            text, knows = everything(self.answers, save), Save(save)
            for label, fact in known:
                with self.subTest(label, save=name):
                    if not knows.knows(fact):
                        self.assertNotRegex(text, rf"\b{label}")
                    elif name == "end":
                        self.assertIn(label, text)

    def test_no_place_person_or_skill_before_its_time(self):
        far = "Hollow sluice icehouse fen graves seventh herd farmhand orchard windmill barley den glade raft jetty slag".split()
        skills = "Burrow Swim Reveal Glide Listen".split()
        for name, hidden in {"new": far + skills + ["Corin", "Glow", "surveyor", "Undertow"], "middle": far + skills}.items():
            text = everything(self.answers, SAVES[name])
            for word in hidden:
                with self.subTest(word, save=name):
                    self.assertNotRegex(text, rf"\b{word}\b")

    def test_which_secret_parts_each_save_hears(self):
        def heard(name):
            save = Save(SAVES[name])
            return {self.made["pages"][ask["at"]][0] for number, ask in enumerate(self.made["asks"])
                    if self.answers.told(number, save)}
        self.assertEqual({a for a in heard("new") if a.startswith("secrets/")}, {"secrets/creatures.md#ampust", "secrets/places.md#brassleaf"})
        middle = {a for a in heard("middle") if a.startswith("secrets/")}
        self.assertIn("secrets/creatures.md#brackenewt", middle)
        self.assertFalse([a for a in middle if re.search("decisions|old-ones|spirits|farms|hollow|graves|#antlermoth$", a)], middle)
        self.assertEqual(heard("end"), {address for address, *_ in self.made["pages"]})

    def test_nothing_of_the_other_answer_to_a_decision(self):
        text = everything(self.answers, SAVES["end"])
        self.assertIn("The mill turns and the garden lives.", text)
        self.assertIn("Offset, a Galewit", text)
        for other in ("had to leave", "leaves with the family", "arch in the bank", "over the hill is long", "Furlong", "Fathom", "It is full."):
            self.assertNotIn(other, text)

    def test_every_moment_is_a_fact_of_the_game(self):
        game = "\n".join(file.read_text(encoding="utf-8") for file in (ROOT / "src").rglob("*.gd"))
        names = {part for moment in self.made["moments"] for group in moment.split("&") for part in group.split("|") if part}
        names = {re.split("[=>]", part)[0] for part in names if ":" not in part}
        made_of = re.compile("(journal_(?:seen|friend|watched|battled|travelled|place)_|spirit_seen_|adaptation_|old_heard_|landmark_).+|.+(_lost_with)")
        for name in names:
            with self.subTest(name):
                start = made_of.fullmatch(name)
                self.assertIn(f'"{start[1] or "%s" + start[2] if start else name}', game)

    def test_nothing_is_left_out_unseen(self):
        self.assertEqual(players.left_out(ROOT), [])

    def test_the_file_is_as_the_book_says(self):
        text = players.text_of(self.made)
        self.assertTrue((ROOT / players.FILE).read_text(encoding="utf-8") == text, "Run: python3 tools/knowledge/nokomon-know answers")
        self.assertLess(len(text.encode()), 100_000)
        self.assertEqual(json.loads(text), self.made)
        self.assertNotRegex(text, r"\]\(|\*\*|https?:|\.md\)")

    def test_what_the_workshop_knows_of_the_game_is_enough(self):
        state = {"place": "fernwood", "party": [{"species": "mossling", "name": "Pim", "level": 4}]}
        self.assertEqual(self.answers.answer("what is Mossling like as a friend", state)["known"], "yes")
        self.assertEqual(self.answers.answer("where does Brackenewt live", state)["known"], "later")

    def test_moments(self):
        knows = {"a", "b=2"}.__contains__
        for moment, come in {"": True, "a": True, "c": False, "a|c": True, "a&c": False, "c|a&b=2": True, "b=1": False}.items():
            self.assertEqual(has_come(moment, knows), come, moment)
        self.assertEqual(both("a", "", "b & a", "a|c"), "a&b")
        self.assertEqual(both("a", "never"), "never")
        save = Save({"world": {"facts": {"yes": True, "no": False, "steps": 180, "path": "lane"}}})
        for part, so in {"yes": True, "yes=true": True, "no": False, "gone": False, "steps>=180": True, "steps>=181": False,
                         "path>=1": False, "path=lane": True, "path=open": False, "item:x": False, "move:x": False}.items():
            self.assertEqual(save.knows(part), so, part)


class ChangedPageTest(unittest.TestCase):
    """The pages are changed, and nobody touches anything else."""

    def setUp(self):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name)
        for name in facts.project_files(ROOT):
            if name.startswith(("docs/book/src/", "src/data/")) and name.endswith((".md", ".tres")):
                (self.root / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, self.root / name)
        (self.root / "assets/gen").mkdir(parents=True)

    def change(self, page, old, new):
        file = self.root / "docs/book/src" / page
        text = file.read_text(encoding="utf-8")
        self.assertIn(old, text)
        file.write_text(text.replace(old, new), encoding="utf-8")

    def test_the_answer_is_what_the_page_says_now(self):
        ask = "how many creatures can I have in my party"
        self.assertIn("Up to six friends", Answers(self.root).answer(ask)["hint"])
        self.assertTrue(players.write(self.root))
        self.assertFalse(players.write(self.root))
        self.change("playing/party.md", "Up to six friends", "Up to nine friends")
        self.assertIn("Up to nine friends", Answers(self.root).answer(ask)["hint"])
        self.assertTrue(players.write(self.root))
        self.assertIn("Up to nine friends", (self.root / players.FILE).read_text(encoding="utf-8"))

    def test_a_new_name_on_an_open_page_waits_for_its_time(self):
        self.change("playing/party.md", "Up to six friends walk with you.", "Up to six friends walk with you. Even a Hodmadross does.")
        answers = Answers(self.root)
        self.assertNotIn("Hodmadross", everything(answers, SAVES["new"]))
        self.assertIn("Even a Hodmadross does.", everything(answers, SAVES["end"]))

    def test_a_new_secret_is_told_to_nobody_until_it_has_a_moment(self):
        file = self.root / "docs/book/src/secrets/places.md"
        file.write_text(file.read_text(encoding="utf-8") + "\n## The tower\n\nA purple bell hangs in it.\n", encoding="utf-8")
        self.assertNotIn("purple", players.text_of(players.make(self.root)))
        self.assertTrue(any("#the-tower" in problem for problem in players.left_out(self.root)))


if __name__ == "__main__":
    unittest.main()
