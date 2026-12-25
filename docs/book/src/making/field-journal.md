# The Field Journal

USE on the Field Journal in the satchel opens it: two pages for each species, two for the
places, two for what the very old ones have shown, two for what the player has decided, two for
what people say about it, and two for those who were here before. [Ask](#asking) opens two more. Learning about creatures is worth something here,
because what a page says helps the next time (all of this is a **Proposal**).

| What the player does | What the journal then knows |
| --- | --- |
| See one | Picture, name and where it was. Until then the page has a dark outline and "?". |
| Meet one | How the first meeting came about: it came, it trusted, it charged, you kept still, you walked ahead, you came back, the rival sent it out |
| Stand still near one for 4 seconds, or win its friendship | How it behaves, what it eats and whether food wins it over, how rare it is and where it lives |
| See what the night or the rain changes for one | That it sleeps at night, sits out the rain, hunts nobody at night, or comes only then |
| Battle one, or beside one, or walk for three minutes with one in the party | Its affinities, and which ones hurt it or hardly do |
| Three battles against or beside one; the one with the guardian is enough | Its [temper](battle-rules.md#tempers), in a few words |
| Win its friendship | Its story, its trait and what it grows into |

- **Nobody has to battle for a page.** Ampust, Mossling, Lambcap, Brackenewt, Gloamoth,
  Galewit, Frazel, Drovewyrm, Hodmadross and Tarrier can be won without a battle, and so a long way together
  tells what a battle would. The others take food only once they are tired, or grow out of a friend who has
  battled, so whoever has one of them has been in a battle. Only walking counts, and only
  for those who walk along.
- **Three ways, not one.** Watching, battling and befriending each fill a part that
  the others leave open, so no page is full after one battle. Watching asks for the
  same thing that wins a wary creature: to stand still. Walking on interrupts it and
  loses nothing. A small notebook over the player's head shows that it counts.
- **The hours** are written down at first sight, without standing still, because the
  night and the rain do not wait. A page is full without them, and gives no hint that
  there is more, so nobody has to wait for them. The times in the words come from the
  spawns (`FieldJournal.HOURS`).
- **The temper** is like the hours: a page is full without it, and gives no hint that it is
  missing, so nobody has to battle for it.
- **No numbers.** The page says "Stand still for a moment", not how long, and names
  affinities instead of factors.
- **Hints in pencil.** An empty part says how to fill it, and never what will be there.
- **A pressed leaf** goes into a page once nothing is missing. Antlermoth belongs to
  nobody, so its page is full without friendship.
- **Places** have a part each: how it looked when the player was last there, and the two
  latest things they noticed. Until they have been there it says "?". What has changed
  since then is not written before they have seen it (see [Habitats](habitats.md)).
- **What the old ones showed** has a part for each of the three: the pictures of the latest
  talk and one line, in pencil until the player has shown that they understood it
  (`OldTalk.is_understood`). Until somebody has listened to them it says "?".
- **What the player decided** is told with whom it was for, what came of it and what it
  cost: the pool that was cleared, Antlermoth stood up to, and the water. It judges nothing.
- **Who knows you** has the latest words of the people of four groups about what the player did, as
  they said them ([People remember](remembrance.md)). Before anybody has spoken it is empty. It has
  no number and does not say who is missing.
- **Who was here before** has only those who were seen, with where and when, and what a later
  decision has added. It never says how many there are or that somebody is missing.
- **Open in the vision:** how Ampust and Srmimilghel live. Their habits and food in the
  journal are only a first proposal for the owner, taken from their `species_text`.
- **Older saves** know the friendships and the battles with Corin and Antlermoth from
  the facts they already have. Those pages say that they were met earlier.

## Asking

Ask (F or A on a tab, or the button at the lower edge) answers questions in the words of this book.
`src/ui/journal/ask_page.gd` shows it, and `src/game/asking.gd` has the rules.

- **Every answer is a piece of a page**, cut out by `tools/knowledge/players.py`. Nobody writes an answer. When a
  page changes, `tools/knowledge/nokomon-know answers` makes `assets/book/player_answers.json` anew; the build does it
  by itself, and `tests/test_player_answers.py` fails while the file is older than the book.
- **Every piece has a moment**: facts of the save that have to be there first. It comes from what the piece speaks
  of, a creature, a spirit, a skill or a decision, and from `tools/knowledge/players.toml` for sections and places.
  A section of "This gives something away" without a moment is told to nobody, and the test names it.
- **A hint comes first**, the rest after "Tell me more". For what is too early the journal says only
  that it does not know it yet, with a hint from an open page, and does not repeat the question in the book's words.
- **It would rather not know.** Rare words count for more than frequent ones, and those that no page has for most.
  Below a certain measure it says "I do not know that".
- **What it offers** fits what is so now: somebody is hurt, a creature is near, it is night, or the player is at the farms.
  The words under `fits` in `players.toml` are these reasons, and `Asking.reasons` knows when they are true.
- **One list for all.** `tests/asked.json` has forty questions of a beginner, others that nobody can answer, and three
  saves. The tool, the game and the [field in the book](../ask.md) are held to it.
