# What there is to know about the game

Ask first, then search. `nokomon-know` knows the data, the scripts and scenes, the drawings,
the pictures, the tests, the book and the vision, and says for everything the file and the line.

```sh
tools/knowledge/nokomon-know find the hat of the porter
```

```text
art/pxl/characters/people.pxl:756
    sprite:porter_down, and 4 more like it  (cap, porter)
```

`find` takes ordinary words. It knows that a hat may be called a cap ([`words.toml`](words.toml)
has more of these), and the best answer comes first. It needs only Python.

## Ready questions

```sh
tools/knowledge/nokomon-know ask what-draws porter
```

A question takes a thing or words. A thing is `creature:mossling`, a path, or simply its name.
`nokomon-know ask` without a name lists them all.

| You want to know | Ask |
| --- | --- |
| what is called this | `who-is NAME` |
| everything about a creature, a person, a place or an item | `everything-about THING` |
| which drawing makes it, and in which line each region stands | `what-draws THING` |
| its colors, and their lines | `which-colors THING` |
| who uses it, and where | `what-uses THING` |
| what changes when it changes | `what-changes THING` |
| which tests hold it | `which-tests THING` |
| what the book and the vision say about it | `in-the-book THING` |
| what the vision says about some words | `what-the-vision-says WORDS` |
| what of it is only a proposal | `only-proposed WORDS` |
| what a player can decide | `decisions` |
| what looks at a decision later | `where-a-decision-leads DECISION` |
| where a text on the screen comes from | `where-a-text-is-from WORDS` |
| where a creature lives | `where-to-meet CREATURE` |
| who learns a technique | `who-learns MOVE` |
| what is in a file | `what-is-in FILE` |
| from when on a player may be told of it | `when-it-may-be-told THING` |

These need the program [Quipu](https://github.com/scbrown/quipu); `QUIPU` can hold its path.
An answer is as good as what is written in the project: a name that a script puts together
while the game runs is not in it. No row means that nothing is written, not that there is nothing.

When nothing is called just like that, the answer is about the nearest thing and says so.

## Compared with grep

Five things, each looked for with one call of `nokomon-know`, and with the calls of `grep` that
somebody would make who knows the game but not its files. What counts is how much has to be read.

| Looked for | nokomon-know | grep |
| --- | --- | --- |
| the hat of the porter | 16 lines, the first is right | 3 calls, 1,643 lines: the drawing says "cap" |
| where "spread on the ground with care" comes from | 3 lines | 1 call, 1 line: as good |
| what draws `item_bowler_hat.png` | 3 lines, with every region | 1 call, 5 lines: as good, without regions |
| who learns Leaf Flick | 5 lines | 2 calls, 3 lines: the first call finds its ID |
| which tests hold the decision about the water | 29 tests and what each is about | 2 calls find 2 of them: the others go through `WaterDecision` |

So for a name or a sentence that stands in the project word for word, `grep` is just as good.
`nokomon-know` is better where the words differ or where the answer lies one step further.

## Answers for players

```sh
tools/knowledge/nokomon-know answer how do I heal my friends
tools/knowledge/nokomon-know answer where does Brackenewt live --save save.json
```

It answers in the words of the pages for players, a hint first, and gives nothing away that the save
does not know. Without a save the player counts as new. It needs only Python 3.11.

For the live workshop, or any other program with an agent that talks to a player:

```python
import players                               # tools/knowledge has to be in sys.path
answers = players.Answers()                  # reads the pages, about a second; keep it
told = answers.answer("where is Corin", save)
```

`save` is a save of the game (a path or the object) or the `state` that the workshop has from the running
game. That state names the party but not the facts of the save, so with it only the party
is known and every other secret waits. `told` has `known` ("yes", "later" or "no"), `says`, `hint`, `more`, `page`,
`address` and `others`, further questions. The agent says `hint`, and `more` only if the player asks for it;
with "later" and "no" it says `says` and adds nothing. Over MCP this is `know_answer`.

[`players.toml`](players.toml) has the questions, where each answer stands, words that mean the same, and from which
moment on a part of a page may be told. It holds no answers. After a change of it or of a page:

```sh
tools/knowledge/nokomon-know answers         # writes assets/book/player_answers.json for the game
python3 tests/test_player_answers.py         # the right pages, no secrets, and nothing forgotten
```

## For programs

- `--json` gives every answer as JSON.
- `nokomon-know mcp` offers `know_find`, `know_ask`, `know_answer` and `know_questions` over MCP.
- In Python: `Knowledge(root, folder)` in [`knowledge.py`](knowledge.py) has `find`, `ask`,
  `build`, `holes` and `pendant`. `open()` gives a session for many questions in a row.

`find` and `ask` first look for changed files by themselves. The store lies in `build/knowledge`,
or where `NOKOMON_KNOWLEDGE` says. It is made from the project, so it may be deleted at any time.

## Holes

`nokomon-know holes` finds a creature without a picture, something named that is not there, one
word for two things, and one ID in two files. [`shapes.ttl`](shapes.ttl) holds these rules.

## The pendant

`nokomon-know pendant FOLDER` writes everything with its questions and shapes into a folder that
another Quipu can load; `nokomon-know try FOLDER` loads it into an empty store and asks. It is
not committed. Quipu checks every byte against [`private.toml`](private.toml) first and writes
nothing when a rule fits. `--private FILE` adds rules of your own. To load it by hand, give
`--query-namespace nokomon`, so that the questions are called `nokomon/what-draws` and so on.

The same project gives the same pendant, apart from `store_id` in the manifest, which names the
store that made it, and `share_id`, which is a hash of the manifest.

## Changing it

[`facts.py`](facts.py) reads each kind of file and names the words it uses. A new question goes
into [`questions.toml`](questions.toml), with an answer that must be there and one that must not
in `tests/test_knowledge_questions.py`.
