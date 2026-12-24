# The last in the row

Drovewyrm is the first creature of the Dragon affinity, and the only one there is.
Everything here is a **Proposal**; the numbers are in `src/data/`, `drove.gd` and
`LastInLineBehavior`.

**Who it is.** When the creatures still moved with the seasons, one always walked last, so
that nobody was left behind. It is long, low and heavy, and its belly has pressed the old
paths smooth: the ways at the farms and through Fernwood are its work as much as that of
the hooves before it. On its back stand four plates like way stones, the smallest last,
with moss between them. No herd has come through since the railway cut the path, three
summers ago, as the newest antlers on the stone at the farms say too. So it lies down where
the last herd left it, and waits. People take its back for four stones.

**Why Dragon.** Not for fire or wings, of which it has neither. Water, fire, earth and
beasts all follow ways that something older has laid, and the Dragon affinity is strong
against just these. Its horny skin does not burn and no sting goes through it, which is
what the affinity resists. It has cold blood: frost makes it stiff, and Ice is what a
Dragon is weak against. It is a living being, and nothing about it is a machine.

**Three signs**, in any order, each a world fact. None is behind a battle:

| Sign | Where | What it tells |
| --- | --- | --- |
| `drove_stone_read` | the stone at the west end of the lower path | all tracks go west, and behind the last runs one long wave |
| `drove_wall_read` | the drawings in the den | the last in the row is long and low, has four stones on its back and looks at the others |
| `drove_skin_read` | the skin on the lower path, from the end of each day's rain until the day is over | as long as a cart, with four plates, the smallest last |

The fourth thing to see is the row of four stones itself. It lies at the path from the
first day and can be looked at: the smallest last, and warm. Until all three signs are read
it is a row of stones for the player, the journal and the satchel alike.

**The meeting.** For somebody who has read all three, the stones get up as soon as they
come into sight, about a third of the view away. That never happens at night or behind the
player's back. From then on it decides:

1. It looks past the player, down the path to the west. Whoever walks up to it finds
   stones again. Nothing is lost: it gets up again once they have gone on.
2. Whoever turns round and walks ahead has it behind them, slower than they are. It stops
   when they stop. If they run away from it, it lies down where it is.
3. At the west end, by the stone with the tracks, the player stands still until the last
   one is there. It comes up to them, lays its chin on the ground, and stays.

So the player does what the herd did, and no more: walk ahead, and wait for the last. The
words under the player say what it does, and only at the end of the path what to do.

**After the answer at the farms** ([The fields or the old path](old-path.md)) the lower path goes on, or
does not. `DroveWalk` (`src/game/drove_walk.gd`) says from the clock and the answer where
everybody is; the numbers are a **Proposal**. The herd comes only in the evening, three
times, about a minute apart: out of the thicket in the southeast, west past the four
stones, and away to the south by the stone with the tracks.

| Answer | In Fernwood |
| --- | --- |
| none yet | nothing passes. Three signs, as above |
| The path is open | five of them walk by slowly. As the last one passes, Drovewyrm gets up by itself, goes last as far as the stone, looks after them and comes back alone. Whoever is with it for most of that way, and there at its end, has its trust |
| Led around | nobody comes. It lies there alone, and the moss grows over it: a little after three days, nearly all of it after eight |
| A lane | four of them hurry by without a stop. When it is up, the last one is far ahead. It looks after them and lies down again |

- The three signs lead to its trust after every answer, so no answer takes Drovewyrm away
  from anybody. The one thing that waits is an evening on which the herd walks by slowly:
  then it gets up for the herd, not for the player.
- Whoever comes nearer to the animals than a few steps makes them run, and whoever stands
  in the way of Drovewyrm makes it turn round. Both are over by the next time.
- Whoever only looks on wins nothing and loses nothing, but has now seen the stones get up.
- **As a friend** it goes ahead to its old bed for such an evening and looks after them
  until the last one is gone. It comes and goes while nobody sees the place, and stays in
  the party all the while.
- By day prints of hooves lie on the path and beside the stones, where the herd passes.
- The page about the decision in the journal says what has become of the path in Fernwood.

**A battle** is possible. The key beside the stones, once they have been seen to get up,
asks first, and the first answer leaves it in peace. It takes no food, a battle does not
make it a friend, and afterwards it rests for four minutes.

**In battle** it is the slowest of all and hard to move. *Path Press* is steady, and
*Wear Smooth* puts its whole weight into one blow and leaves it open. *Herd Back* pushes
whoever strays back into the row. Its Instincts are *Long Look* and, late, *Cast Skin*.
*Keeps Walking* means that nothing holds it: it is never Rooted. No creature needs more EXP
for a level. It joins at level 5 and does not evolve.

**Seldom, and nobody's duty.** The guide, the townspeople and the satchel never mention it,
and the ways through the story are measured without it. With it among three friends
Corin is hardly easier and Antlermoth is harder than with others, because Mystic resists
Dragon and is strong against it. The [pictures and
numbers](../../../../design/verification/drovewyrm/README.md).
