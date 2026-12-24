# Who was here before

How the familiar shows those who once lived or walked in the valley, and a way that is
there only while one of them walks it. The rules, names and folders are in
[mechanics.md](mechanics.md); this page says what there is and why. All of it is a
**Proposal**, and what it adds about Ampust is for its owner to change: its pictures and
its `species_text` are untouched.

## What a spirit is

Somebody who has been. No monster and no fright: nobody here haunts, warns, attacks or wants
something back. They do what they did, look up once, and go on. So there is no battle with
them, nobody joins, nothing is given and nothing can be missed: each is back at the same hour
of the next day. What there is to have is one thing about the valley that nobody living says.

They are pale and see-through, with light around the feet where the living have a shadow,
and what they carry with them has its color: mud, flour, a collar, a bell.

## Learning it

North of the Gloamoth's grove a low stone stands beside a gap in the trees. Behind it six stones
stand in a row at the edge of a fen, from the tallest to the smallest: hoof, paw, boot, wing,
fish, tail. An Ampust goes from one to the next and counts. It comes to *seven*, at a place where
there is only grass, and waits there.

Whoever stands still there with it for about 3 seconds sees whom it counts: a young one of the
herd, for whom nobody had a stone that was small enough. From then on the familiar shows them,
for good. A step before that, and there is only grass; it counts again after a moment.

- **Why Ampust:** its own page says that it is seen where the old dead lie and seems to be
  counting. Here it does just that, and turns out to be right. It is the player's own, if
  it is a friend, wherever it waits otherwise; for anybody else one is there that nobody knows. The
  first friend was found counting by the old graves, so this is where it comes from. What
  it counts, and that it goes on afterwards, stays its own affair.
- **Why not Gloamoth:** it has taught the glow, and each teacher teaches one thing.
- **The seventh stone:** a flat one lies at the edge of the fen, no longer than a hand. The game
  asks, and the first answer changes nothing. It does not judge whoever leaves it.

## Seeing somebody

Never equipped, and no key. Where somebody can be seen the familiar runs ahead and sits down
beside nobody. Whoever then stands still for about 2 seconds sees them come; whoever walks on is
not held up. The first time a few lines tell it, afterwards one line over the world is enough.

At another hour the familiar, when it is greeted there, says that somebody comes and about when.
It stops once they were seen.

| Who | Where | When | What nobody living says |
| --- | --- | --- | --- |
| The seventh | the old graves | after the lesson, and from dusk until the morning | somebody was too small for a stone, and was counted all the same |
| The old wader | see below | from dusk until the morning | the spring ran to the pool once, before there was a mill |
| Before the engine | on the rails in Brassleaf | the first two minutes of the morning | the first engine was pulled into town, by somebody who took the way they had always walked. The rails were laid behind their steps, and so meet the old path |
| The one too many | the farms, at the fence behind the hay | in the evening | somebody stayed with one sheep that could not go on, and that was the first roof at the farms |
| The first in the row | the fen | from dusk until the morning | she stood before the railway bank until the snow came, and got no farther than this |

**The wader and the water.** It lived in the pool and came down to Brassleaf when the first miller
turned the spring. So whoever has decided about the water sees their own answer in it:

| `water_goes_to` | Where it is | What it says about the answer |
| --- | --- | --- |
| not yet | in the dry race under the wheel, with black mud on its legs. It looks up the race and back to the trees | the town's water was somebody's pool. Nothing is advised |
| `town` | in the new stream under the wheel, with the same mud | the water has been taken from there once before. Somebody lost a pool by it, and somebody in town was sorry and filled a bowl for it, for years |
| `pool` | in the pool, up to its knees, with flour on its legs | the pool was not given anything. It has got something back |

Neither answer turns out to be wrong. The bowl beside the wheel is real and always there, for
everybody, and nobody in town says what it is for.

## The way over the fen

By day there is none, and nobody can see that there was one, except by the bank: it is worn down
as wide as a cart. Once the seventh has a stone, the first in the row comes for it at dusk. She
has gone in front for forty years. Whoever comes to her is taken along.

- **It is there only while she walks it.** The moss bears whoever steps where she has just
  stepped, from the bank up to her, and nowhere else. Behind the last one it goes under again.
- **She waits** for whoever falls behind and looks round. If they stay on the bank, she comes
  back after a few seconds.
- **Nobody is left over there.** She fetches everybody back at any hour, also when it has
  become day meanwhile, and whoever saves over there goes on in front of the graves. Nobody can fall in.
- **Before the stone** she stands there at dusk too, looks at the end of the row and does not set
  out. So the way is not a prize for the stone: she does not leave without the small one.
- **On the far bank** are two hollows, a wide one and a small one beside it, and both lie down. A
  stone has four rows of ten notches, a long bar, and nothing below it. What is said last
  depends on the answer about the old path. Whoever has a Drovewyrm as a friend finds one more
  in the stone, last in the row.

There is nothing to win but to have been there.

## The journal

The last page is "Who was here before": those who were seen, with their picture, where and when,
and what a later decision has added. While it is empty one line in pencil says that a familiar may
learn to show somebody. It never says how many there are, or that somebody is missing.

## In the code

| File | What it holds |
| --- | --- |
| `src/game/spirit_sights.gd` | who is where, at which hour, and all their words. No nodes |
| `src/world/features/spirits.gd` | the familiar goes there, the player stands still, somebody comes |
| `src/world/spirit_shape.gd` | how one of them is drawn, comes and goes |
| `src/game/fen_walk.gd` | the way over the fen: where she is, whom she waits for, what bears. No nodes |
| `src/world/interiors/fen_inside.gd` | the graves, the fen and the far bank, at y 17400 to 18840 |
| `src/world/features/fen.gd` | the count, the lesson, the stone, the walk, and in and out |
| `src/data/spirits/` | the page in the journal, one file each (`SpiritDefinition`) |
| `art/pxl/world/spirits.pxl` | all the pictures; the block "spirits and the fen" in `pxl.toml` |

**One more spirit in the valley** is a file in `src/data/spirits/`, a sight in `SpiritSights.now()`
with its words, and a sheet of two pictures side by side in `SHEETS` of `spirits.gd`, looking to the right.

Facts: `graves_found`, `adaptation_reveal`, `graves_stone_laid`, `fen_crossed`, `fen_stone_read`, and
`spirit_seen_` with the ID of each. All are saved before the first word about them.

What the familiar has learned shows in its eyes, which stay pale: the mark `familiar_reveal` in
`art/pxl/characters/familiar.pxl`, beside the marks of the other five.

The boulder lies close to the mill, and the Mossbarrow wants the familiar there, too. `Boulder.calls()`
decides between the two: within 170 units of the boulder it belongs there, anywhere else to the wader.

There is no new sound file: `world/glow`, `world/landmark` and `world/herd` are heard deeper.

Played by `tests/test_fen.gd` and `tests/test_spirits.gd`, and from a new game by
`tests/play/play_story.py --way spirits`. Pictures: `design/verification/spirits/`.
