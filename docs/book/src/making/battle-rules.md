# Battle rules

All rules are deterministic. The same state and the same choices give the same
result, so there are no misses, critical hits or damage rolls (**Proposal**).

- **Affinities:** the full table of 14 in the vision. An attack deals 2x if the
  attacker's list names the defender, and half if the *defender's* list names the
  attacker. Both can apply. With two affinities the factors multiply.
- **Damage:**
  `max(1, round(max(1, power + attack - defense) * attack stage / defense stage * affinity * other))`,
  where attack and defense are those of its level. Speed is that of its level, with its stage.
- **Growth:** what a level adds comes from the species: each statistic has a growth in
  whole points per ten levels, and the four together are 50 for every species, as two health
  and one of each other a level were before. By any level it has gained five points a level,
  shared out by those growths: the whole parts first, then the points left, one each to the
  largest parts left over. So nobody is simply better; a heavy one grows in health, a quick one in speed, and a form it grows into
  grows the same way, only more so. Nothing of it is chance or in a save. The
  [creatures](../secrets/creatures.md) say each one's growth.
- **Stages:** attack, defense and speed each go from -3 to +3. The factor is
  `(2 + n) / 2` upward and `2 / (2 + n)` downward. The factor for attack multiplies
  the damage and the one for defense divides it. So one stage is worth the same
  share of the damage whichever technique is used: attack up or defense down adds
  half, attack down or defense up takes off a third (**Proposal**). They end with
  the battle or when the creature leaves the field.
- **Turn order:** withdraw, then switch, the player before the rival, then moves by priority,
  then by speed.
  On an exact tie the player's side goes first (**Proposal**).
- **Moves:** three techniques and one Instinct, which never deals damage. There
  are no uses to run out of (**Proposal**).
- **Switching** uses the turn, and whoever is sent in is *fresh*, see
  [Changing places](#changing-places). After a faint the replacement is free, and not
  fresh. Some techniques strike a creature that is switching out before it leaves.
- **Withdrawing** always works in a wild encounter unless the creature is Rooted.
  It is not offered against the rival or the guardian. Losing costs nothing but
  the walk: the party wakes at the clinic, healed.
- **Offering food** uses the turn and is only possible in a wild encounter. It
  comes before all moves. The creature's recruitment condition decides; if it
  accepts, the battle is over. A refusal says why and stays until a key is pressed.
  Food can also be given in the world, see [Food from the hand](wild-creatures.md).
- **End of a turn:** the player's creature first, then the opponent's: healing,
  then what the status takes. If both parties are then down, the player has lost.
- **Status:** one at a time. A new one does not replace the old. Its turns, and
  the growth of Poisoned, count only on the field. The turn in which it is given
  counts only if it already cost a move (**Proposal**).

| Status | Effect |
| --- | --- |
| Scorched | Loses 1/12 of maximum HP each turn; its techniques deal 3/4 of the damage |
| Poisoned | Loses 1/16, then 2/16, then 3/16 each turn, at most 4/16 |
| Soaked | Speed is halved; takes 1.5x from Electric, and the battle says so. Ends Scorched |
| Rooted | Cannot switch or withdraw for 3 turns |
| Dazed | Cannot use an Instinct for 3 turns |
| Drowsy | Misses its next turn, then recovers |

  Scorched and Poisoned last after the battle until the clinic, a rest or a
  cleansing move. The others end with it (**Proposal**).
- **Enemy intent (Proposal):** the game shows the kind of move the opponent is
  about to make (strike, guard, hinder, recover), never which one, or that it is about to be
  called back. Every technique is a strike; an Instinct that raises its own stages is a guard.
- **The opponent's choice (Proposal):** it uses its Instinct when that helps now
  (heals or guards when it is hurt, ends its status, raises a stage once,
  hinders a creature that it can hinder), but never twice in a row and at most
  three times for each creature: without that limit a healer holds out for ever.
  Wild creatures do not recover, so that those battles stay short (**Proposal**).
  Otherwise it uses the technique with the most power, counting affinity and a status
  that makes it worse (Soaked against Electric), plus a few points
  if its status or lowered stage would work. How hurt, and how many points, depends on
  its [temper](#tempers). It knows only what a player could
  see. After a faint its next creature is the next in its party. Only a rival
  [calls somebody back](#changing-places).
- **Healing** comes from creature moves, the clinic and rest. No item heals.
  Between battles friends can tend each other, see [Progress](progress.md).
- **Every move is worth a turn** against somebody, and none is always the best. A
  technique that punishes a switch has to be worth using without one, because a rival
  switches once at most and the others never. [Tests prove it](#what-the-tests-prove)
  (**Proposal**).

## Changing places

All of this is a **Proposal**. It settles what the vision asks for: that switching matters.

- **Fresh.** Whoever is sent in by choice takes a quarter of the damage in that turn, and its
  first technique does half as much again. That is one sentence, and Switch says it before
  the player chooses: "Who comes in is fresh: hurt less now, and hits harder at first." The
  tag FRESH stays on its card until that technique, and Techniques says it once more. It holds
  for both sides. Nobody is fresh who begins, or who comes in for one that fell.
- **The rival calls somebody back**, once in a battle: somebody who has the worse of the
  player's creature by affinity, for one who has the better of it. Whoever is hopeless there,
  like Fire against Water, goes back for anybody who suits at least twice as well. Both must
  have more than a third of their HP. The intent shows two arrows and says so.
  A technique that punishes a switch then strikes twice as hard, before anybody leaves. Any
  other one meets whoever comes in, who is fresh. Wild creatures and guardians never switch,
  and nobody who is Rooted.
- **Two effects for Instincts.** *Hurry*: the user's next technique comes before every other
  move (Breathing Hole, Frazel at level 11). *Welcome*: whoever comes in next on the user's
  side, by choice or not, recovers a part of its HP (Warm Place, Tarrier at level 11).

**Is it worth it?** `tests/test_switching.gd` plays the same 400 battles with a player who never
changes places while somebody can battle, and with one who does it when it is better. That one
compares how many of the opponent's hardest blows each friend can take, for each of its own
that the opponent can. It changes when another is twice as well off, or no worse off while the
opponent does not strike. It stays when one blow ends it, or when it is nearly spent. The other
two change in every second turn or in every turn, whatever stands there.

| Won of 100 | Friends | never | when it is better | every second turn | every turn |
| --- | --- | --- | --- | --- | --- |
| Corin | 3 | 46 | 60 | 2 | 2 |
| Corin | 4 | 77 | 86 | 6 | 0 |
| Antlermoth | 3 | 50 | 61 | 29 | 2 |
| Antlermoth | 4 | 82 | 90 | 64 | 10 |

Before, the first two columns were 65 and 64 of 100 with three against Corin, and 78 and 73
against Antlermoth. So both battles are a little harder than they were for whoever switches,
and clearly harder for whoever never does. `tests/tools/measure_switching.gd` prints the table for
[every party size](../../../../design/verification/switching/README.md).

**Rules that were tried first**, in 200 battles each:

| Rule for whoever comes in | What came of it |
| --- | --- |
| takes half of the first blow | nothing gained: 67 and 67 against Corin, 78 and 77 against Antlermoth |
| also acts first in the next turn | nothing gained |
| the blow misses it altogether | whoever changes in every turn is never hurt, and battles do not end |
| its first technique does twice as much, and nothing else | good against Corin, next to nothing against Antlermoth |
| half of the blow, and twice as much | 29 more in 100 against Corin. Two friends who take turns are then better than one who stays |
| **a quarter of the blow, and half as much again** | chosen |

What had to change with it, so that the battles stay as hard as they were: Spiral Stare lowers
attack and no longer speed, so that staying before Antlermoth costs something. Antlermoth has
106 HP at level 1 in place of 110. Corin's Datum is one level higher and has Quarry Fall,
Clinker is two lower, Plumb two higher, without Undertow and Spring Sip. Offset is at level 9.
Drovewyrm has 12 defense in place of 13.

A rival who only calls somebody back for one who has the better of it plays a little stronger.
But then no creature that has a punishing technique would ever see it in the first battle.

## What the tests prove

`tests/test_move_balance.gd` and the files named after it look at every creature that can
join, one move at a time. A battle has no chance in it and the opponent chooses only by what
is on the field, so a duel has a limited number of positions, and the search
(`tests/fixtures/duel_search.gd`) goes through all of them. It uses no random numbers and no
seed: every run gives the same answer.

A move passes when there is one duel in which it is **needed**: with all the moves that the
creature knows at that level there is a best result, and without this one no line of play
gets as much HP out of it in as few turns, not even one that waits instead. So

- every move is the best one somewhere, at a level at which the creature really has it;
- none is always the best: where another move is needed, this one alone is not enough;
- a move that is made useless fails. `test_move_balance_useless.gd` takes the power and the
  effects from some moves and expects just that.

`test_duel_search.gd` plays short duels in every possible way and compares the answers.

What they do **not** prove:

- that a move is needed often, or by much. One duel is enough, and one HP;
- anything about four chosen moves: the search may use all that the creature knows;
- anything about switching or a whole party. The duels are one against one, at the same level,
  from the level of the move to two levels above it, fresh, at half HP, against an opponent
  at a quarter, and for moves that heal also hurt, Scorched or Poisoned;
- that a move which fails is useless everywhere. Duels that take more than 1600 turns to
  search (6400 against an opponent at a quarter) are left out. The table says "nobody" for such
  a move, and then somebody has to look.

When a move fails, change the smallest number that makes it needed, and keep to the ranges of
`test_encounter_balance.gd` and `test_route_balance.gd`. That happened once: Swarm Descent had
the power of Wraith Pounce, and its other effect waits for a switch, so no duel needed it. It
strikes first now. Power 12 would make it needed as well, but then three creatures win only 58
of 100 battles against Antlermoth, and 53 against Corin after the path is laid through the
Hollow, which is too few for the ranges.

## Tempers

Each species has one of four tempers, so a snail does not battle like a stoat (all of this
is a **Proposal**). It is data: `temper` in the creature's file names one in
`src/data/tempers/`. A creature in the player's party does what the player says; it has its
temper when Corin or the wild sends one like it.

| Temper | A status or lowered stage is worth | Guards from | Heals from | Likes | Once it has half its HP |
| --- | --- | --- | --- | --- | --- |
| Careful | 4 power | 3/4 HP | 6/10 HP | no blow that costs it a stage (4 less for each) | hinders more: 8 |
| Fierce | nothing | never | never | the hardest blow | uses no Instinct any more, only strikes |
| Stubborn | 3 power | 1/2 HP | 1/2 HP | the blow it used last (4 more) | goes on as before, and guards or rests |
| Playful | 8 power | 9/10 HP | 9/10 HP | a change (6 less for the last blow) | the game is over: no Instinct, no tricks |

Wild creatures still never heal. The choice hangs only on what is on the field, so the same
position gives the same move and the shown intent stays true. `tests/test_tempers.gd` puts
every species into the same 5700 positions with each temper: any two tempers choose
differently in 27 to 65 of 100. The odds against Corin and Antlermoth stayed where they were
(66 and 63 of 100 for three, before 67 and 65). Since Swarm Descent strikes first they are 66
and 74.

| Species | Temper | Because |
| --- | --- | --- |
| Ampust | careful | It has a jackal's patience, and seems to be counting |
| Antlermoth | stubborn | It drank from the spring before anyone had named it, and stays |
| Brackenewt | stubborn | It keeps one pool all its life |
| Cindervole | careful | It runs from every footstep |
| Drovewyrm | stubborn | Where no herd comes any more, it waits |
| Frazel | fierce | It hunts under the ice |
| Galewit | playful | It leads others astray with a wing that is quite sound |
| Gloamoth | fierce | It hunts the edges of lamplight |
| Hodmadross | careful | It keeps what it drinks, shut in its shell |
| Kilnvole | careful | Smaller creatures sleep against it |
| Lambcap | playful | It slips in among the flock, and the shepherd counts one too many |
| Levinback | fierce | It climbs up to meet the storm |
| Mirewarden | stubborn | Streams bend to pass the place where it lies |
| Mossbarrow | careful | It moves carefully because of the birds on its back |
| Mossling | careful | It tends whatever others trample |
| Ringram | stubborn | It adds one ring each autumn, and foxes walk around it |
| Sparchin | playful | It brushes through dry barley until its quills crackle |
| Srmimilghel | stubborn | It sits so long in one place that the ground grows over it |
| Tarrier | stubborn | It was told to stay |

**How the player learns it.** After three battles against or beside one, the Field Journal
has a few words about it. Before that, the way it stands in a battle is a hint: the fierce
breathe almost three times as fast as the stubborn, the others in between (`idle_pace`).
Whoever has a [stance of its own](battle-animation.md) keeps the time of that one, because
its sparks must not come faster; its stance can show the temper instead.
