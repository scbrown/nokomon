# The prototype in one play-through

1. The game starts in Brassleaf. The player names the familiar and sets out
   with Ampust.
2. The doctor in the clinic heals the party for free.
3. In Fernwood, creatures behave in their own ways. Mossling comes closer,
   Cindervole runs, Gloamoth stalks and attacks.
4. Brackenewt's pool is choked with snags. Clearing them without a battle earns
   its trust. This is the non-battle recruitment.
5. Watching Gloamoth quietly from the ferns teaches the familiar to glow. This
   is the permanent adaptation.
6. The rival waits where the path leaves the settlement and battles with three
   creatures.
7. The glow opens the dark Hollow. Its guardian, Antlermoth, blocks the spring.
8. Behind it is an old sluice. The player sends the water to the drought-stricken
   town or back to the pool. Both places visibly change, and neither choice is
   free. A short closing scene shows both and thanks the party, and the world stays
   open.

Beside this route, at any time: helping a Cindervole whose burrow is pressed shut
teaches the familiar to dig. This is the second permanent adaptation. It then turns up
what lies buried nearby and opens the way to an old den. A Mossling that reads the
player's footprints in the moss teaches it the third: it follows tracks, and one of them
leads to a sleeper whom nobody finds without it. An old Mirewarden at the ice pond south of
the town teaches it the fourth: it swims, and takes a line over deep water, on which the
player follows. The fifth opens no new way: with a Mossbarrow it learns to move the boulder that
everybody has walked past since the first minutes, and then other heavy things that have
been in plain sight. The sixth is learned at the old graves behind Fernwood, where an
Ampust counts one more than there are stones: from then on the familiar shows who was here
before. At the farms an old Galewit teaches it to glide, and then it takes a line over
three gaps, too.

Words help on the way: the signpost where the path leaves the town names what lies
west and east, the Doctor's Letter can be read in the satchel, the doctor speaks of it
once, and friends in the sanctuary look towards the shelter where they are chosen.

**Proposals**

- **Familiar:** a small soot-grey, long-eared spirit found sleeping in a cold
  locomotive firebox. Curious, loyal and wary of crowds. Default name: Wick.
  Nobody in town agrees on what it is, which keeps its origin open. It answers
  the interact key only when the player has turned to it and nothing else there
  wants the key, because it is always near. When the player may walk for the first time
  they are turned to it, so that the key it has just been said to answer does find it.
- **First friend:** the opening scene says in one line that Ampust has walked with the player
  from the start, so that nobody hears its name first when it is given EXP. The player may walk as soon as the familiar has its name and has said
  one line. Ampust stands on their other side and tells who it is to whoever greets it, in
  three lines: it sat by the old graves, began to count the player's steps, and has not
  finished, so it comes along. Whoever goes 250 units on without a word has it with them
  all the same, and can read about it in the party screen (**Proposal**).
  Its body and its patience are taken from its
  `species_text`; the graves and the counting are for the owner to change, like all
  about how it lives.

## Rival, guardian and pace

- **Rival:** Corin Vale, a railway surveyor's apprentice. He wants the spring
  for the town because his family lives there. He is not a villain.
  His three are Lantern the Gloamoth, Clinker the Cindervole and Datum the
  Srmimilghel, at levels 6, 5 and 6. Against six that are fit to battle he brings a
  fourth, Plumb the Brackenewt at level 8, and says so: otherwise six
  friends who have only just joined would beat him at the first try. Once in a battle he
  [calls somebody back](battle-rules.md#changing-places) who is badly matched. He waits on the
  path, can always be walked
  around, and only talks until the player has two creatures fit to battle. The first thing
  that he says is who he is, and to somebody with a single friend that four or five would be
  wise. The story of his family comes once it matters: when the player could win, or says yes. After
  the water is given away there is nothing left to battle about (**Proposal**).
- **The full match:** after all three decisions Corin asks for all of his against all of
  the player's, four to six at the level of the player's party and never below 10, the two
  who joined him last one level lower; see
  [the full match](../secrets/corin-and-antlermoth.md#the-full-match). Measured with
  3600 matches, 200 for each of the eighteen ways the story can go, each way with parties
  of its own at levels 10, 12 and 14, on seeds that were not used to choose his six:
  sensible play wins about 50 in a hundred, 45 to 54 by the answer to the old path and 39
  to 57 by the way (before, 39 in a hundred, 21 to 56 by the way). Such a match takes
  about 88 turns; about 3 in a hundred reach 200 turns without an end, because the
  simulated player lets a Srmimilghel rest and miss while drowsy against a Mirewarden,
  where a person would change places. `test_full_match_balance.gd` plays 60 for each way
  with fixed seeds and asks for 42 to 60 in a hundred, and 35 to 65 for each answer to the
  old path; pressing anything almost never wins. Played by the story player, one took 67
  turns and about six minutes of play, with reading (**Proposal**).
- **Guardian:** Antlermoth, from the existing concept art. It cannot be
  befriended in the prototype. After it is calmed it stays in the Hollow.
- **Antlermoth in battle:** Mystic and Bug, level 13. It only strikes until half
  its HP is gone. From then on it also uses Lowered Crown: for one turn it takes
  half the damage and deals none, and if a technique lands, its next one hits
  three times as hard. The intent shows this turn as a guard, and the world tells
  of it before the battle. It is never Poisoned, because that status would take a
  quarter of its large HP each turn (**Proposal**).
- **How hard:** at the levels players arrive with, 5 to 7 for Corin and 7 to 9 for
  Antlermoth, three creatures and sensible choices win about two times in three or a
  little more, two about one time in three, one never. The test
  `test_encounter_balance.gd` plays this and prints the table (**Proposal**).
- **Ready or not:** whoever follows the hints should arrive ready. `Readiness`
  works out how a plain exchange of the hardest blows would end, from what the party
  can do now and never from a level. Ready means that even somebody who strikes with
  anything mostly wins. Until then the guide leads to friends,
  to practice or, when the party is only tired, to the clinic. Corin says kindly that
  he would wait, and at Antlermoth the familiar shows it. Both name how many friends like
  these would be enough, or say that they have to grow stronger. Neither turns anybody away
  who has two fit creatures, and a party that is strong enough hears nothing of it.
  After a defeat the guide waits for a party that is clearly stronger than the one that
  lost (**Proposal**).
- **How long:** 60 to 90 minutes to the sluice. Sensible players are ready for Corin
  after about 7 wild battles and for Antlermoth soon after him, most of them against
  somebody new. A new move comes with the first levels, the first evolution around
  the two battles. `test_route_balance.gd` plays the whole way; its minutes are an
  estimate (**Proposal**).
- **Evolutions:** Mossling to Mossbarrow at level 7, Cindervole to Kilnvole at
  level 8, Brackenewt to Mirewarden at level 8, Sparchin to Levinback at level 8,
  Lambcap to Ringram at level 7. Ampust, Srmimilghel, Gloamoth, Galewit, Frazel,
  Drovewyrm and Tarrier have none yet; the first two are the owner's own designs.
- **Creatures of the farmland:** Electric, Fungus and Air, at the farms west of the town.
  Who they are and why: [Creatures of the farmland](farm-creatures.md).
- **The farms:** a region of its own with people, landmarks and a place to rest, open from
  the first minute and no part of the story: [The farms](farms.md).
- **The icehouse:** half in the earth at the south edge of Brassleaf, with Frazel, the first
  creature of Ice, who came in with the ice. It flees from warmth. The player finds out what
  keeps it calm by watching: a shut door, stillness, and no light beside it. When it goes
  along, the ice begins to melt and people fetch it again. No part of the story and in no
  hint. Everything about it: [The icehouse and Frazel](icehouse.md) (**Proposal**).
