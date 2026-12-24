# The whole story, played from start to finish

**Can everything that is in the game be played in one go, from a new game to the end, in the
web build and in the Linux build?** **All but one thing.** In both builds the steps `snail` and `snail_joins` are not done, and the fault is the player's, not the game's. Everything else is done, without an error of the engine.

Both builds were made from commit `1bb77e16304693491948052f8f4c1cec5a8987c2` and played by
`tests/play/play_story.py`, which only presses keys: it sets no fact, moves nobody and
changes no save. How it works: [`tests/play/README.md`](../../../tests/play/README.md).

| | Linux | Web |
| --- | --- | --- |
| Steps done | 111 of 113 | 111 of 113 |
| Skipped, failed | 1, 1 | 1, 1 |
| Battles | 20 | 20 |
| Time in the game | 88 minutes | 88 minutes |
| Time that it took | 20 minutes | 27 minutes |
| Engine errors and warnings | none | none |

[report.md](report.md) has every step of both plays with time, battles, levels and hint.
Nothing is tried a second time: a step that fails stays failed, and an error of the engine
is counted wherever it comes up.

**How long it takes.** Both builds at the same time, with building them, took 28 minutes. The game says 88 minutes of play; the play of 74 steps before had 70. That is less than a third longer.

**What was not done.** Hodmadross waits for dusk or for rain, and then for nobody. In this play it had
crept over and drunk the pond clear before the player stood beside it; the player waited for
the moment in which it sets out, and gave up. The save says that the pond had been drunk from twice,
and [the picture](web/snail-failed.png) shows it clear. The player knows this now. The two steps were then **played
separately from the project, not from the builds**, from the save of this same play: both
are done, [it has drunk](snail/snail-it-drinks.png) and [comes along](snail/snail_joins-it-looks-up.png).
Two more steps, `through_waters` and `around_waters`, are offered only to somebody whom the snail
has joined, so they are missing here and not in the count. They were done in both builds in the
second play below.

**What went before.** Three plays, and none of them is counted here:

1. Both builds stopped after 32 steps. The player stood in the forest in silence until it rained,
   for longer than the three minutes after which the runner takes a game for stuck. It sleeps
   until then now.
2. Commit `b36fc53dc8f68fff853078676b205499d726c3e0`: all of its 102 steps done in both builds,
   without an error. Then the graves, the heavy things and the talks with the very old ones came to
   the game, so it was played again with 13 more steps.
3. The step `boulder` failed in both builds, and three that need it were left out. The player
   had stopped a few pixels too low and walked past under the boulder instead of leaning on
   it. That play was ended by hand.

This one began anew, from a new game.

## What is new since the play before

The play before had 74 steps. These have come to it, in the order in which somebody who looks
around would meet them. Each one ends only when the game itself says that it has happened.

| Step | What happens | Pictures |
| --- | --- | --- |
| `milliner` | Old bottles from the end of the rails; the milliner makes spectacles of them | [the milliner](web/milliner-the-milliner.png) |
| `trampled` | Eleven battles in Fernwood leave three bare patches, and only small ones come out | [the ground](web/trampled.png) |
| `pond`, `swim`, `across`, `stone`, `evening`, `back` | The ice pond: the familiar learns to swim, pulls the raft over, and in the evening somebody is taken across | [the raft](web/back-the-familiar-swims.png) [the ferry](web/evening.png) |
| `homeward` | The people of Brassleaf go in at dusk, one after another; a window is lit, and somebody answers a knock | [on the way](web/homeward-on-the-way.png) [the window](web/homeward-a-light-in-the-window.png) [the knock](web/homeward-a-knock.png) |
| `fitting` | The spectacles are ready, and somebody wears them | [ready](web/fitting-ready.png) [worn](web/fitting-worn.png) |
| `pool_life` | Frogs, kingcups and cress are back at the pool, and the stall sells the cress | [the pool](web/pool_life.png) |
| `slag`, `snail`, `snail_joins` | A gap in the lime; at dusk Hodmadross creeps over, drinks the pond clear, and comes along | [the gap](web/slag-a-gap.png). The snail itself: [separately](snail/snail-the-pond-is-clear.png) |
| `glide`, `bank` | On the railway bank the birds teach the familiar to glide: one jump comes too early, three are carried. Then over the bank on a line, and back | [it is carried](web/glide-it-is-carried.png) [on the line](web/bank-on-the-line.png) |
| `graves`, `seventh`, `laid`, `over`, `far_stone`, `fen_back`, `wader`, `written` | Six low stones and somebody small at the end of the row. After dusk the first of the herd leads over the fen and back, and an old wader stands under the mill wheel | [the seventh](web/seventh-the-seventh.png) [on the fen](web/over-on-the-way.png) [the wader](web/wader.png) [the journal](web/written.png) |
| `boulder` | A Mossbarrow leans on the boulder, and the familiar learns to: first it looks on, then it pushes from the wrong side, then all three push. Behind it a bird sits down on the hat | [somebody leans](web/boulder-somebody-leans.png) [the wrong side](web/boulder-from-the-wrong-side.png) [behind it](web/boulder-behind-it.png) |
| `log`, `tree`, `ditch` | The log with the small ones in it stays where it is; the dead tree falls and lets light in; the stone rolls out of the ditch, and the water runs | [the log](web/log-the-question.png) [the tree](web/tree.png) [the ditch](web/ditch.png) |
| `turns` | Still in its turn, a step in one's own: the familiar learns to listen to Antlermoth | [its turn](web/turns-its-turn.png) [learned](web/turns-it-has-learned.png) |
| `sounds` | The place where the player stands is heard, and so was every other one on the way | [the pause menu](web/sounds.png) |
| `through_`, `around_`, `lane_drove` | The evening after the answer: the herd goes on through Fernwood, or nobody comes | [through](web/through_drove-they-pass.png) [around](web/around_drove-nobody.png) [the lane](web/lane_drove-they-pass.png) |
| `…_morning` | The pool, the stall and the field on the next morning, after each pair of decisions | [dry pool](web/through_morning-the-pool.png) [full pool](web/lane_morning-the-pool.png) |
| `…_waters` | Nobody has drunk for some days, and the pond turns again. Missing in this play, see above | |
| `…_places` | What the journal says of the places and of all decisions | [places](web/lane_places-places.png) [decisions](web/lane_places-decisions.png) |

## Every line of the prototype

| Line of the vision | Where in the play | Web | Linux | Works |
| --- | --- | --- | --- | --- |
| One settlement with a working clinic | `town_before`, `heal`. Brassleaf from the start; the doctor puts the hurt party into the nests | [town_before](web/town_before.png) [heal-doctor](web/heal-doctor.png) | [town_before](linux/town_before.png) [heal-doctor](linux/heal-doctor.png) | yes |
| One nearby biome | `pool_before`, `glow`. Fernwood: the pool, the ferns, the dark Hollow | [glow-learned](web/glow-learned.png) | [glow-learned](linux/glow-learned.png) | yes |
| Approximately six battle-capable creatures | `six_species`. Seven kinds were met in battle or are friends by then | [six_species](web/six_species.png) | [six_species](linux/six_species.png) | yes |
| A representative subset of the initial affinities | `four_moves`, `six_species`. Fire, Ghost, Bug, Plant, Earth and Water; each technique names its own | [four_moves-techniques](web/four_moves-techniques.png) | [four_moves-techniques](linux/four_moves-techniques.png) | yes |
| A party of up to six, with one active creature at a time | `full_party`. Six friends; one of them is in the battle | [full_party](web/full_party.png) [corin-begins](web/corin-begins.png) | [full_party](linux/full_party.png) [corin-begins](linux/corin-begins.png) | yes |
| Four-move battles, including Instincts and creature-based healing | `four_moves`. Three techniques and an Instinct; Mossling recovers by itself | [four_moves-techniques](web/four_moves-techniques.png) [four_moves-healing](web/four_moves-healing.png) | [four_moves-techniques](linux/four_moves-techniques.png) [four_moves-healing](linux/four_moves-healing.png) | yes |
| One meaningful non-battle recruitment encounter | `pool_before`, `brackenewt`. Free the choked pool, and Brackenewt comes along | [pool_before-free](web/pool_before-free.png) [brackenewt](web/brackenewt.png) | [pool_before-free](linux/pool_before-free.png) [brackenewt](linux/brackenewt.png) | yes |
| The named familiar and one permanently unlocked adaptation | `familiar`, `glow`, `hollow`. It gets its name at the locomotive, learns to glow in the ferns, and lights the Hollow | [familiar-naming](web/familiar-naming.png) [hollow](web/hollow.png) | [familiar-naming](linux/familiar-naming.png) [hollow](linux/hollow.png) | yes |
| Creature naming and a small set of head or neck cosmetics | `name_friend`, `dress`. Mossling becomes Tuffet, with goggles and a neckerchief | [name_friend](web/name_friend.png) [dress-neck](web/dress-neck.png) | [name_friend](linux/name_friend.png) [dress-neck](linux/dress-neck.png) | yes |
| One rival battle and one guardian encounter | `corin`, `antlermoth`. Corin Vale at the edge of town, Antlermoth in the Hollow | [corin-begins](web/corin-begins.png) [antlermoth-begins](web/antlermoth-begins.png) | [corin-begins](linux/corin-begins.png) [antlermoth-begins](linux/antlermoth-begins.png) | yes |
| One decision that visibly affects both the settlement and its ecosystem | `decide`, `town_after`, `pool_after`. The water goes to the town: the wheel turns, the garden is green, the pool is dry | [town_after](web/town_after.png) [pool_after](web/pool_after.png) | [town_after](linux/town_after.png) [pool_after](linux/pool_after.png) | yes |
| Desktop and browser builds | `reopened`, `kept`. Both play the same story, and both open it again after closing | [reopened](web/reopened.png) [kept-world](web/kept-world.png) | [reopened](linux/reopened.png) [kept-world](linux/kept-world.png) | yes |

The decision is played both ways: after the end the player goes back to the sluice in a
copy of the save and gives the water to the pool ([the town then](web/town_other.png),
[the pool](web/pool_other.png)).

## Closing the game

| | What was done | What was missing after opening it again |
| --- | --- | --- |
| In the middle, `walk_on` | The window or the tab was closed on a walk, without saving and without a menu ([before](web/walk_on.png), [after](web/reopened.png)) | Linux: 0 units and 0 s of the last walk. Web: 0 units and 0 s of the last walk. |
| At the end, `save` | "Save and Go to the Start Menu" ([picture](web/save-start-menu.png)), then closed | Nothing ([the world](web/kept-world.png), [the party](web/kept-party.png)). The same after each of the three answers to the old path. |

A browser says nothing when a tab is closed, so somebody who closes it while still walking
can lose up to ten seconds of that walk.

## Repaired on the way

What the play said to somebody who sees it for the first time, and does not any more:

1. **A dry pool with frogs.** After the water had gone to the town, the page of the pool still
   had frogs and kingcups on it, and the prints at its edge were those of a frog. The page
   says what there is now, and the prints are those of [birds](web/through_morning-the-pool.png).
2. **Words about things that are not there.** In the rain the farmer was glad for barley that
   they had given up, and the mill keeper worried about flour before the mill had any water.
   The board at the goose pond said that there is no snail far and
   wide, a few steps from a player who may have one along.
3. **An old line over a new scene.** "It draws in its horns" still stood there while the
   snail crept on. It ends with the fright now.
4. **The page of decisions ran out of the window** as soon as the old path was on it. Meanwhile
   four of them had room, but the log on the path makes five. Then the two oldest are told in
   short now, and [all five fit](web/lane_places-decisions.png).
5. **A page of the journal stood far out of the window** on an upright phone, after a turn or when
   the bar of the browser went away while the page was open. It was measured while every line was
   as narrow as a letter, and kept that height. For one frame it is still too high.
6. **The raft went through the Mirewarden** that was taking somebody across the ice pond: it had
   stopped for the raft, in the middle of its way. Now whoever is under way goes first, and the
   raft waits ([picture](web/back-the-familiar-swims.png)).
7. **The journal said the same twice** about the lane and its poppies.

In the player itself: it listens to whoever speaks to it while it waits, because time stands
still until then. And it no longer takes a creature that charges for an answer to a key. That
was the one thing noticed in the [Windows play](windows.md) as well.

## Left alone, most important first

Numbers 1 to 5 are done since: [words apart](../words-apart/README.md).

1. **The box with the words covers those who speak**, wherever the world ends in the south and
   the view cannot go further down: at [the milliner](web/milliner-the-milliner.png), at
   [the red house](web/homeward-a-knock.png), at the sign to the pond. *Proposal:* the box goes
   to the top of the window when the player's feet would be under it.
2. **"Pip floats"** say the words when it has learned to swim, and the picture shows it on the
   jetty again ([picture](web/swim-learned.png)). *Proposal:* it stays in the water until the
   words are over.
3. **The end of the gliding lesson hides who has learned it.** "It lands beside your boots", and
   the familiar stands behind the railway bank, pale, because the bank is drawn over it again
   ([picture](web/glide-it-has-learned.png)). *Proposal:* it flies on to the player, in front
   of the bank, and only then the words come.

4. **Words over the world stay under a talk that says the same.** "The boulder does not move at
   all" is there twice when the familiar pushes from the wrong side
   ([picture](web/boulder-from-the-wrong-side.png)). *Proposal:* a talk takes such words away.
5. **The box also covers what it speaks of:** the small one at the end of the row
   ([picture](web/seventh-the-seventh.png)) and the falling tree
   ([picture](web/tree-it-is-told.png)). The proposal is that of number 1.
6. **A step whose script breaks off counts as done** in the list of the player. The error of the
   engine is counted, so the play fails all the same. *Proposal:* such a step is a failed one.

## What this does not tell

- The player is a program. It does not say whether the story is fun, clear or too hard.
- It hears which sounds begin, but nobody listened to them.
- The browser never saw a person touch the page, so it may have kept all sound back; that one
  warning is left out of the count. And what lets go of long sounds in a browser is silent when it fails.
  No error about a sound was reported, but that does not show that it works.
- The steps that are new were played with keys only: not with fingers, a gamepad or in an
  upright window. Neither Firefox nor Safari was tried.
- The Windows build has [a page of its own](windows.md), from before these steps.
- The Tarrier is not in it. It wants to be visited on three evenings, and has a test of its own.
- Antlermoth asks its question only after the decision about the water. The player listens to
  it before, so that question was not seen here. The log was left alone, never pushed.
- Main went on while this was played: that a game from an older version goes on in the open is
  not in it.
- At the places beside the story it does what was asked of it once. The icehouse, the tracks
  and the friends at the farms have ways and tests of their own.

## Played again in the browser, up to the last word

What the game says while its tab is closed was not looked at in the play above. It is now, so
the web build of commit `7dda2fc620f2` was played once more from a new game to the end, with
keys. **The engine reported no error and no warning, not while playing and none of the times
that the tab was closed.** 73 of 74 steps are done, in 71 minutes of play and 20 battles, none
of them lost. [web-report.md](web-report.md) has every step.

The one that is not done is no fault of the game. It rained when the player asked at the mill
what the water has changed, so the mill keeper spoke
[from behind the door](web-again/town_after-words.png), first of the rain. The player reads only
the first line and took that for the answer. It has to read on.

## With fingers, upright

From an older play of 37 steps, not from this one: the web build in a window of 390 x 800, with touch events and nothing else. Asked for were
the first friend, the clinic and one battle won; it played the whole story.

| Naming the familiar | The first friend | The clinic | A battle |
| --- | --- | --- | --- |
| ![The board with the letters](touch/familiar-naming.png) | ![Mossling, large above its words](touch/name_friend.png) | ![The room of the clinic](touch/clinic_room-room.png) | ![The techniques of Mossling](touch/four_moves-techniques.png) |

## Earlier plays

- [first.md](first.md): the first play, and what felt wrong in it
- [after/](after/README.md): played again with new hints and balance
- [broken-step/report.md](broken-step/report.md): one step broken on purpose, which has to
  be reported as failed
