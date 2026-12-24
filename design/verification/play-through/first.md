# The whole story, played by itself for the first time

This is how it was then. [The newest play](README.md) is on its own page.

`tests/play/play_story.py` played the web and the Linux build from the start menu to
both water decisions with key events alone. How it works: `tests/play/README.md`.

- [first-report.md](first-report.md): all 28 steps done in both builds, every line of "First
  playable prototype" seen, no engine error or warning. 28 minutes of play each.
- [broken-step/report.md](broken-step/report.md): the same with one step broken on
  purpose. It is reported as failed, and what builds on it as skipped.

- [after/](after/README.md): played again with new hints and balance, with a table of
  before and after, and what became of each finding below.

## What felt wrong

This is how it was at the first play-through. Places are world coordinates.

1. **The hint sends the player to Corin too early.** After the pool and the glow it
   says "Corin Vale waits where the path leaves Brassleaf". A player who follows it
   without training has levels 5, 4 and 4, and loses. They lost again at 6, 4, 5 and
   at 7, 5, 6, and won after 12 battles in between. Nothing says that the party is
   not ready. Place: (1014, 501). ![After the first defeat](findings/corin-too-early.png)
2. **Wild creatures run out.** Each of the five that can be befriended in the grass is
   gone for good, and nobody follows. After five friends no wild creature was left,
   also not five minutes later. From then on only Corin and Antlermoth give EXP, so
   a creature may never evolve. Place: all of Fernwood.
3. **Friends beat training by far.** With six friends of level 4 to 6 Corin lost at
   the first try, after 4 short battles. With three friends it took 12 battles.
4. **Long training for the first evolution.** Mossling came from level 4 to 8 in 13
   battles, 15 of the 28 minutes, against the same four kinds at level 4 each time.
   [The party then](findings/first-evolve.png).
5. **Mossling against Mossling is slow.** 16 turns and two minutes at level 4, because
   both resist each other's leaves and heal. Other wild battles take 4 to 9 turns.
6. **The line with the keys is hard to read** over roofs, grass and flowers. The notice
   at the top has a dark plate, this line has none. [In town](findings/first-town_after.png),
   [at the pool](findings/first-pool_before-choked.png).
7. **The back door of the clinic does not answer where one comes in through it.** The
   interact key says "There is nothing close enough to interact with", as that spot is
   just outside the door's area. Walking up works. Place: room (302, 202) in source
   pixels, `BY_BACK_DOOR` and `BACK_DOORWAY` in `clinic_inside.gd`.

No text was found cut off in any screen that was open on the way.

Findings 1 to 3 come from two extra runs of the Linux build with a shortened list of
steps, which is not kept: one without training, one that befriends everybody first.
