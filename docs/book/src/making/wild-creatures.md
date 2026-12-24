# Creatures in the world

`CreatureDefinition.behavior` decides how a wild creature treats the player. The
numbers are constants in `src/world/behavior/` (**Proposal**).

- **Curious:** notices the player, comes over and waits within reach. If somebody
  stands in its way, it waits on their other side.
- **Wary:** watches, then runs when the player comes close, hides, and returns
  after a few seconds. Whoever stands still for a second while it watches or runs
  is trusted and may walk up to it.
- **Leading away:** Galewit alone, see [Creatures of the farmland](farm-creatures.md). Its spawn
  is wary in the data, and `nest_watch.gd` gives it a `DecoyBehavior`.
- **Keeping cool:** Frazel alone, see [The icehouse and Frazel](icehouse.md). `icehouse.gd` gives it a
  `ColdBehavior`: it lies flat in warm air, runs from warm places and quick steps, and comes
  to whoever stands still in the cold. It is never met in a battle there.
- **Last in line:** Drovewyrm alone, see [The last in the row](drovewyrm.md). It lies like a row of
  stones until its feature, `drove.gd`, gives it a `LastInLineBehavior`, or, while the
  herd passes, a `GoesWithHerdBehavior`.
- **Staying:** the Tarrier alone, see [The dog that was told to stay](tarrier.md). `tarry.gd` gives it a
  `TarryBehavior`: it works by day, waits in the evening, sleeps at its post, and goes along
  as far as the town reaches. Nobody battles it by walking up to it.
- **Drinking slowly:** Hodmadross alone, see [What the slag leaves behind](hodmadross.md). `slag.gd` gives
  it a `SlowDrinkerBehavior`. It is never met in a battle there.
- **Aggressive:** follows whoever enters its home, half hidden and behind their
  back. Then it stops in plain view, warns for 1.2 seconds and charges. Reaching
  the player starts the encounter. Stepping aside or leaving its home avoids it.

**Food from the hand.** A creature that has come over and waits, with a heart over its
head, can be offered food right there (`src/world/features/hand_feeding.gd`,
**Proposal**). It is meant before a person who stands there, such as Corin, whose place
on the road is beside the Mossling's clearing. Once the player has chosen to leave it be,
the others are meant again, until it comes over anew. The player presses the interact key and may offer a treat, battle it or
leave it be. The rules of friendship stay the same: `RecruitmentCondition.accepts_treat()`
decides here and in a battle. Mossling and Lambcap take food at full HP. The treat is
used up when the friend joins, in the same save, so closing the game in between costs
nothing. The leader gets the EXP, as at the pool. Without food the reason is given, and
the first option leaves the creature alone. The journal learns the affinities only once
the new friend has battled beside the player or has come a long way with them.

**A heart is no battle.** Whoever has come over by itself is asked about before anything
begins, also when it takes no food: Gloamoth at night, Ringram, Mossbarrow. The first answer
leaves it be. Those whom nobody can win over, such as Ringram, come to see who is stronger.
They show a lowered head with two horns instead of the heart (`VisibleCreature.wants_battle`).

**Much too strong.** A wild creature that would keep two fifths of its HP or more against the
party as it is now (`Readiness.is_hopeless()`) never begins a battle without a word, not even
when it attacks. The player hears that it is much too strong, and may leave: then nobody hunts
them for 8 seconds, as after a battle. `world.meet(creature)` asks all of this; a feature with
a wild creature of its own calls it instead of starting the battle (**Proposal**).

**A new friend stays a moment** (`src/world/features/new_friend.gd`, **Proposal**). Whoever has
just joined comes to the player's side, stands there with a heart for two and a half seconds of
walking about, and then goes along, or towards the clinic when the party is full. Whoever walks
on is not held up: the friend comes along at once. Every way of making a friend goes through
`GameSession.add_friend()`, which sends `friend_joined`, so a new one needs nothing more. A friend
who was not to be seen in the world just before is not shown.

Each state has its own sign over the creature's head; a wandering one has none.
Creatures never leave the `home` of their spawn, enter the settlement (left of
x = 864) or come within 400 of the clinic door, and nobody is attacked there.
They rest whenever the player may not move, and nobody hunts the player for
8 seconds after an encounter.

After an encounter a befriended creature is gone for good. Any other is seen at its place
again after 6 seconds, once the player is not near it. There it rests, with the sign for that,
and nobody can battle it until its `return_seconds` are over; whoever greets it hears that it is
out of breath. After a lost battle nobody is missing: whoever was only out of sight is back
before the player has left the clinic (**Proposal**). A creature that a feature moves
stays away for all of its `return_seconds`. A spawn with
`after` appears only when that other one was befriended: a second Mossling moves
in south of the path. Only friendships are saved, so after a restart every other
creature is back (**Proposal**).

Each spawn has a small range of levels, from `lowest_level` to `highest_level`: 3 to 4
by the path out of town, up to 5 to 7 in the grove by the Hollow. The first one has the
lowest. When it is defeated, the next is one level higher, up to the highest;
withdrawing or losing changes nothing. After Mossling, Cindervole and Gloamoth a
stronger one of their kind moves in. These have `always_another`: they come again even
when they were befriended, so that whoever befriends everybody can still find a battle.
Levels start again after a restart (**Proposal**).
