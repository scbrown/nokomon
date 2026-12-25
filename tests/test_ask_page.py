"""The question field in the book on the web: the same answers as tests/asked.json asks for, in a
page that needs nothing else. Node runs the script of the page; without Node only the page is read.
"""
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import unittest

ROOT = Path(__file__).resolve().parents[1]
sys.dont_write_bytecode = True
sys.path[:0] = [str(ROOT / "tools/knowledge"), str(ROOT / "scripts")]
import book_links
import facts
import players

ASKED = json.loads((ROOT / "tests/asked.json").read_text(encoding="utf-8"))
RUN = """
const book = require(process.argv[1]);
const [made, asked] = JSON.parse(require("fs").readFileSync(0, "utf8"));
const ask = book(made);
const all = isOpen => made.asks.map((_, number) => ask.of(number, isOpen));
console.log(JSON.stringify({
    answers: asked.map(words => ask.answer(words, false)), open: asked.map(words => ask.answer(words, true)),
    told: all(false), everything: all(true), first: ask.first().map(ask.question),
}));
"""


class AskPageTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.made = players.make(ROOT)
        cls.page = book_links.with_field((ROOT / "docs/book/src/ask.md").read_text(encoding="utf-8"))
        cls.asked = [entry[0] for entry in ASKED["beginner"]] + ASKED["unknown"] + [entry[0] for entry in ASKED["later"]]
        cls.node = shutil.which("node")
        if cls.node:
            script = str(ROOT / "docs/book/theme/ask.js")
            done = subprocess.run([cls.node, "-e", RUN, script], input=json.dumps([cls.made, cls.asked]),
                                  capture_output=True, text=True, timeout=60, check=True)
            cls.said = json.loads(done.stdout)

    def setUp(self):
        if not self.node and "script" in self._testMethodName:
            self.skipTest("Node is not here")

    def test_the_page_has_everything_in_itself(self):
        answers = re.search(r'id="ask-answers">\n(.*?)\n</script>', self.page, re.DOTALL)[1]
        self.assertNotIn("<", answers)
        self.assertEqual(json.loads(answers), self.made)
        self.assertIn((ROOT / "docs/book/theme/ask.js").read_text(encoding="utf-8").strip(), self.page)
        self.assertNotIn("only in the built book", self.page)
        # The headings of the page have an id, too, and the script looks for its own.
        headings = {facts.slug(title) for title in re.findall(r"^#+ (.*)", self.page, re.MULTILINE)}
        ids = re.findall(r' id="([^"]+)"', self.page)
        self.assertEqual(ids, ["question-field", "ask-answers"])
        self.assertFalse(headings & set(ids))
        self.assertNotRegex(self.page, r"\bfetch\(|https?:|\bimport\b|<script[^>]* src=|innerHTML|XMLHttp")
        self.assertEqual(book_links.with_field("# Another page\n"), "# Another page\n")

    def test_every_answer_leads_to_a_page_that_is_there(self):
        for address, *_ in self.made["pages"]:
            self.assertTrue((ROOT / "docs/book/src" / address.partition("#")[0]).is_file(), address)

    def test_the_script_answers_like_the_knowledge_tool(self):
        """The reader has no save, so they hear what a new save hears."""
        answers = players.Answers(made=self.made)
        for words, said in zip(self.asked, self.said["answers"], strict=True):
            with self.subTest(words):
                wanted = answers.answer(words)
                for part in ("known", "question", "hint", "more", "address", "others"):
                    if wanted["known"] == "later" and part == "hint":
                        continue
                    got = said[part] if part != "others" else [answers.title(self.made["asks"][number]) for number in said[part]]
                    self.assertEqual(got, wanted[part], part)

    def test_the_script_finds_the_right_page(self):
        pages = [entry[1] for entry in ASKED["beginner"]] + [""] * len(ASKED["unknown"]) + [entry[1] for entry in ASKED["later"]]
        for words, said, page in zip(self.asked, self.said["open"], pages, strict=True):
            self.assertEqual(said["address"], page, words)

    def test_the_script_gives_nothing_away_by_itself(self):
        told = json.dumps(self.said["told"])
        everything = json.dumps(self.said["everything"])
        for word in ("Brackenewt", "Antlermoth", "Corin", "Hollow", "sluice", "icehouse", "Reveal"):
            self.assertNotIn(word, told)
            self.assertIn(word, everything)
        self.assertGreaterEqual(len(self.said["first"]), 5)


if __name__ == "__main__":
    unittest.main()
