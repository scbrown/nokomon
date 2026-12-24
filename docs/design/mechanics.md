# Gameplay mechanics: design for the first playable prototype

[`VISION.md`](../../VISION.md) is the canon. This page turns it into rules,
data shapes and a map that several people can build on at once. Anything marked
**Proposal** is a choice made here where the vision is open; the owner may
change it.

## The prototype in one play-through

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
- **First friend:** the player may walk as soon as the familiar has its name and has said
  one line. Ampust stands on their other side and tells who it is to whoever greets it, in
  three lines: it sat by the old graves, began to count the player's steps, and has not
  finished, so it comes along. Whoever goes 250 units on without a word has it with them
  all the same, and can read about it in the party screen (**Proposal**).
  Its body and its patience are taken from its
  `species_text`; the graves and the counting are for the owner to change, like all
  about how it lives.
- **Glow lesson:** the player stands still for 4 seconds in the ferns south of
  the Gloamoth grove. Light drifts from the moth to the familiar meanwhile.
  Walking starts it over; the satchel or a battle only holds it.
- **Digging lesson:** two stones have rolled off a ballast cart onto a burrow in the
  meadow by the town. The familiar runs ahead to it whenever the player comes into the
  meadow, within 200 units, which
  is how the player sees the lesson coming. The road through the town is farther off, so the
  familiar is there when the first creature is befriended. Whoever stands still for about 4 seconds
  sees a Cindervole come and dig until a stone stops it, and lifts the stone away by
  standing still for 2 more. The first time the familiar looks on, the second time it
  tries, and after the second stone it digs along and has learned it. No reason to
  hurry and nothing to lose: a step only makes the vole hide for a moment. It is one
  more creature than those in `src/data/spawns/`, never battles and cannot be
  befriended, so the lesson is there whatever became of the others (**Proposal**).
  *Why a Cindervole:* the vision asks for creatures as teachers, and this one is a
  burrower that players know as the one who runs away. *Why stones from the railway:*
  the vision's conflict in small. Nobody meant any harm.
- **Digging afterwards:** never equipped and never asked for. Within 160 units of
  something buried the familiar leaves the player's side, digs it up and comes back;
  the player picks it up. Five places hold things that are in the game already, each
  once, and can be seen before the lesson, when they are too hard for hands. Its paws
  stay brown with earth, its portrait has earth on the nose, and at rest it scratches
  the ground now and then. The glow is not touched: each look exists with and without
  it (**Proposal**).
- **The way under the stump:** the familiar opens it by itself, north of the Mossling
  clearing. It leads to a small den and to nothing else. The party can rest there as at
  the clinic, which is a long walk from there, and a drawing on its
  wall shows creatures walking where no road was yet. The vision allows a rest in
  sanctuaries. It is a place and not a shorter way, because Fernwood is one open screen
  wide and has no long way round to shorten (**Proposal**).
- **Tracking lesson:** moss has grown over the old way south of the lower path, and it
  keeps every step of the player. Whoever walks over it and then stands still for about
  8 seconds sees a Mossling come out, go from print to print and tend each one, until it
  stands before their boots. The familiar looks on first, then puts its nose down and reads
  along, and has learned it. A step makes the Mossling duck away; new prints and patience
  bring it back. It is one more than those in `src/data/spawns/`, never battles and cannot
  be befriended, as at the burrow (**Proposal**).
  *Why a Mossling:* the vision asks for creatures as teachers. Its own text says that it
  follows walkers and tends whatever they trample, so it lives by reading footprints, and
  by patience. It is also the first creature that a player meets, and has more to it than
  they thought.
- **Tracks:** Mossling, Cindervole, Srmimilghel, Kilnvole and Mossbarrow leave them where
  they really walk: green shoots, sooty paws, pressed grass, ash, and deep marks in which
  the rain stands, with a feather now and then from the birds on its back. Gloamoth flies
  and leaves none. Everybody sees them, but on the hard path only a nose finds them, and
  also when they are nearly worn away. They fade within 2 to 6 minutes, and rain washes
  them away in 20 seconds. Mossbarrow's come with the rain and dry after it (**Proposal**).
- **Tracking afterwards:** never equipped and never asked for. When the player stands
  still for a second beside a track, the familiar puts its nose down, takes the freshest
  one and goes ahead from print to print. Farther than 150 units ahead it stops and looks
  back; when the player goes elsewhere it comes back. Nothing on the screen points the
  way. It looks for nobody who is in sight anyway, nor among the ferns or while a snag comes out
  of the pool, where standing still means something else. Its snout stays green with moss, beside the light on
  its ears and the earth on its paws (**Proposal**).
- **Kilnvole's day shelter:** before each morning Kilnvole walks home from the edge of the
  Hollow, always the same way, to a gap in the south thicket. Whoever is up sees it go;
  its tracks lie there for the first minutes of the morning, also after a night that was
  slept through. They end before thick bushes. Only the familiar finds the way through, to
  a clearing with an old charcoal pit, where Kilnvole sleeps until the night.
  Each step there is loud and standing still makes it quiet again. With pauses the player
  can watch it: the Field Journal notes where it sleeps, and whoever is patient sees a
  Cindervole and a Mossling lean on it to sleep. After about a second of running the nest
  is empty, for 90 seconds. Nobody battles there, and there is nothing to
  win but to have seen it (**Proposal**).
  *Why Kilnvole:* it comes out only at night, and its own text says that smaller creatures
  sleep against its warm back. *Why a charcoal pit:* burners worked there until coal came
  by rail. What people left behind is now somebody's bed.
- **Swimming lesson:** the ice cutters of Brassleaf had a pond south of the town, dark and
  too deep for a pole. Whoever stands still on their jetty for about 5 seconds sees a clump
  of reeds come closer, then eyes under it: an old Mirewarden. It lays its head beside the
  planks, the familiar steps over, and it carries the familiar out and sinks, so slowly that
  the familiar has time to paddle. Then it swims back by itself, and has learned it. A step before
  that sends the reeds back, and patience brings them again. Nothing can be lost, nobody
  battles, and this Mirewarden cannot be befriended (**Proposal**).
  *Why a Mirewarden:* the vision asks for creatures as teachers. It is what Brackenewt grows
  into, its own texts say that reeds lean on it and that it has outlived the maps of its marsh, and
  it is the one creature of the water that is large enough to carry somebody.
- **Why the pond and not Brackenewt's pool:** by the time the pool could teach it, the newt
  there may still sit behind snags, may be a friend already, or may be gone, because the
  pool is dry once the water goes to the town. Then the choice at the sluice would take away
  a skill that it never spoke of. A price that somebody names beforehand would have been
  honest, too, but it would hang on an answer that is about the town and the wild, and
  whoever chose before the pond was there could never have heard of it. So the lesson is at a water
  that the sluice does not reach, and is the same for both answers and at any time.
  Nobody can ask why the town goes thirsty beside a pond: it lies lower than the
  town and the mill, nothing flows out of it, and it is brown and still. It is good for ice
  and not for drinking (**Proposal**).
- **How a person crosses:** never on somebody's back, and nobody here is carried by one who
  is smaller. The ice cutters had a raft on a line. It has come off the post on
  the far bank, and in boots and a long coat nobody swims after it in 1900. The familiar
  takes the end between its teeth, swims over and goes twice around the post. From
  then on the player pulls the raft over by hand, by walking along its deck, and the
  familiar swims beside it. The line stays for good; the raft always lies at the jetty when
  the player comes (**Proposal**).
- **Across the pond:** a stone stands in the water where the old route goes on. It shows
  somebody wide with reeds on their head, and a row of others on their back: so the route did
  not end here, for the big ones swam and one who lived here took the small ones over. Beside it are hollows
  in the bank where they waited, from as wide as a cart to as small as a hand. The low sun on
  the stone is a hint: whoever comes back in the evening, after reading it, sees the
  Mirewarden take somebody small across. Whoever is under way goes first: the raft stays at its
  bank until they are past, and they wait while it is on the water. In the rain the hollows fill, and two more show that
  the grass hides otherwise. There is nothing to win but to have seen it (**Proposal**).
- **Swimming afterwards:** never equipped and never asked for beyond the key at the line. Its
  tail stays dark blue, beside the light on its ears, the earth on its paws and the
  moss on its snout (**Proposal**).
- **Moving things, the lesson:** a round boulder sits in the only gap between the trees north
  of the path, a few steps out of the town, with nests to be seen behind it. Whoever tries, alone or with
  the familiar, finds it too heavy. Once the familiar glows, a Mossbarrow stands there and
  leans on it. It could push through the thorns, but three birds are asleep on its back.
  It leans for about 5 seconds and rests for 2 to 3, and only what is pushed at the same time
  and from the same side counts. Three times the boulder rolls on: the first time the
  familiar looks on, the second time it pushes from the wrong side until it notices, and the
  third time it needs all three. Whoever pushes on while the Mossbarrow rests wakes the birds, and
  waits until they sit again. Nothing can be lost, nobody battles and nobody joins (**Proposal**).
  *Why a Mossbarrow:* the vision asks for creatures as teachers, and its own page says
  that small birds ride on its back and it walks slowly so as not to wake them. So its
  strength is not the lesson; its patience is.
  *Why so early in sight, and so late:* the other skills lead to places that nobody knew. This one
  gives an answer to something that the player has walked past ever since.
- **Behind the boulder:** a glade with an old trunk and a nest in every fork. The Mossbarrow
  lies there from then on, and the birds go home. Whoever stands still there by day has one sit down on
  their hat. There is nothing to win (**Proposal**).
- **Moving things afterwards:** never equipped. Within 150 units of something heavy the
  familiar runs ahead and puts its shoulder to it; when the player leans on the same side for
  about 2.5 seconds, it gives way for good. It is no stronger than before and moves nothing alone. Its
  back stays pale with stone dust (**Proposal**). Four things can be moved, all of them there
  from the beginning and each described before the lesson:

  | What | Where | What becomes of it |
  | --- | --- | --- |
  | The boulder | the gap north of the path | the birds and the Mossbarrow have their glade |
  | A dead tree that leans | the south of the Hollow | its crown has held a lid of old leaves over the only hole in the roof of the wood. Light falls in for good, less in the evening, and at night it is the moon. Moths warm themselves on the trunk by day. In front of it five seeds that a large hoof has pressed in come up on the next day, and are small trees on the third |
  | A stone in the ditch | the farms, east of the barley | the water runs down past the field again, four frogs come back and are heard with their mouths open from the evening on, and the farmer says so |
  | A rotten log | across the path in the middle of Fernwood | *better left:* very small Mosslings sit in its moss. See below |

- **The log that is better left:** it lies in the way more than all the others, and everybody walks
  around it. Whoever looks at it sees who lives there, and the familiar takes its paws off again. It does
  not come here by itself, no hint ever names the log, and the first answer is to walk
  around it. Then the small ones are larger two days later. Whoever pushes all the same
  breaks it: the path is straight, which saves four steps, and the small ones are gone for good.
  Both answers are decisions in the Field Journal, with their price (**Proposal**).
  *Why:* the vision wants the world to be more than something to use. A skill that opens
  things needs one place where not using it is the better answer, and the player has to be
  able to see that before, not after.
- **Nobody can be shut in:** nothing that is moved comes to lie in a way. The story needs none
  of the four, and each is saved before the first word about it. A game from before that was closed
  where one of them lies now, or in the glade, goes on beside it.
- **Showing who was here:** the vision says that the world contains spiritual creatures, too.
  They are somebody who has been, no monster and no fright: pale, busy with what they always
  did, and gone when the player walks on. At certain places and hours the familiar sits down beside
  nobody, and whoever stands still there sees them. Each tells one thing about the mill, the
  railway, the farms or the old route that nobody living says, and the old wader at the
  mill shows the answer about the water from another side, whichever it was. One of
  them leads over a fen, on moss that bears only where she has just walked. Its eyes stay as pale
  as they are. Who, where, when and why:
  [spirits.md](spirits.md) (**Proposal**).
- **Gliding lesson:** by day an old Galewit and its two young stand on the railway bank at the
  farms, a few steps from the road to the mill, where the wind over the fields has nowhere to
  go but up. The young can fly already; what they learn is to wait. When the player stops on the
  grass below, the familiar climbs up beside them. Every 5 seconds a gust comes, and 0.8 seconds
  before it the grass bows. The key sends the familiar off: with the gust it is carried, a little farther each time,
  and after three times it can glide. Without it, it rolls down through soft grass, and after two
  such falls it waits for the grass by itself. So nobody needs quick fingers, whoever walks away
  takes the familiar along, and nothing can be lost (**Proposal**).
  *Why a Galewit:* the vision asks for creatures as teachers. It is the one creature
  of the air here, it lives on the plough beside the bank already, and it is known for how it looks after its young.
  This one is not the wild one at the nest: it is never battled or befriended, and at night the
  three sleep on the shelf over the sand pit, where they also stay after the lesson.
- **How a person crosses a gap:** the familiar reaches to the player's knee and cannot carry
  anybody. It carries a line. The surveyors of the railway left red and white rods with two iron
  eyes on both sides, and a coil of line in the grass where the birds are. The familiar glides over with the
  middle of it between its teeth and goes round the far rod; so there are two strands, one for the boots and one for the
  hands. From over there the player pulls at one end, and the line comes along. So nothing
  stays behind, and the way is open from both sides again (**Proposal**).
- **The three gaps** (**Proposal**):

  | Gap | What for | When |
  | --- | --- | --- |
  | The railway bank in the west of the farms | the short way between the road to the mill and the orchard; on foot it leads round by the level crossing in the east, which takes more than three times as long | always |
  | The sand pit in the north-east of the farms | a shelf of turf that nobody can climb to, with hollows of birds, the three of the lesson, and a tin of the surveyors with 4 pieces of copper and a notebook | always |
  | The cleft in the north of the Hollow | a ledge twice as high as a person, with a stone that shows the old ways from above | in the evening and at night |

  By day the cleft draws the cold air in, and leaves with it. From the evening until the morning it
  breathes out what the ground has kept of the warmth, and glowing spores rise from it, which can be seen
  from the path. Whoever tries by day sees the familiar jump, turn round in the air and stand
  where it stood; the player has not moved. The way back from the ledge goes at any hour, because it leads down.
- **Nobody can be shut in:** from the shelf and from the ledge one step over the lower edge leads
  down, without the familiar and at any hour, and below there is a way on foot. Up there is none. A
  game that is saved in the middle of a line goes on at the rod where the player stepped on.
  The story needs none of the three. No time passes on the line.
- **Gliding afterwards:** never equipped and never asked for beyond the key at a rod. Its
  ears, which are its wings, stay violet (**Proposal**).
- **Listening to the very old ones:** learned from Antlermoth once it is calm.
  Whoever stands still beside it sees it lower its crown: its turn. Then it lifts it: the
  player's turn, a step and still again. After three rounds the familiar has learned to
  listen, and its face stays silver, as if from frost. A step in the wrong turn begins only that
  turn again. *Why this deed:* the very old have no sentences, so what has to be learned is not
  a word but to leave each other time. See
  "[What the very old ones show](#what-the-very-old-ones-show)" (**Proposal**).
- **Rival:** Corin Vale, a railway surveyor's apprentice. He wants the spring
  for the town because his family lives there. He is not a villain.
  His three are Lantern the Gloamoth, Clinker the Cindervole and Datum the
  Srmimilghel, at levels 6, 5 and 6. Against six that are fit to battle he brings a
  fourth, Plumb the Brackenewt at level 6, and says so: otherwise six
  friends who have only just joined would beat him at the first try. He waits on the
  path, can always be walked
  around, and only talks until the player has two creatures fit to battle. The first thing
  that he says is who he is, and to somebody with a single friend that four or five would be
  wise. The story of his family comes once it matters: when the player could win, or says yes. After
  the water is given away there is nothing left to battle about (**Proposal**).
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
  Who they are and why: [farm-creatures.md](farm-creatures.md).
- **The farms:** a region of its own with people, landmarks and a place to rest, open from
  the first minute and no part of the story: [farms.md](farms.md).
- **The icehouse:** half in the earth at the south edge of Brassleaf, with Frazel, the first
  creature of Ice, who came in with the ice. It flees from warmth. The player finds out what
  keeps it calm by watching: a shut door, stillness, and no light beside it. When it goes
  along, the ice begins to melt and people fetch it again. No part of the story and in no
  hint. Everything about it: [icehouse.md](icehouse.md) (**Proposal**).

## Battle rules

All rules are deterministic. The same state and the same choices give the same
result, so there are no misses, critical hits or damage rolls (**Proposal**).

- **Affinities:** the full table of 14 in the vision. An attack deals 2x if the
  attacker's list names the defender, and half if the *defender's* list names the
  attacker. Both can apply. With two affinities the factors multiply.
- **Damage:**
  `max(1, round(max(1, power + attack - defense) * attack stage / defense stage * affinity * other))`,
  where attack and defense include the level. Speed includes level and stage.
- **Stages:** attack, defense and speed each go from -3 to +3. The factor is
  `(2 + n) / 2` upward and `2 / (2 + n)` downward. The factor for attack multiplies
  the damage and the one for defense divides it. So one stage is worth the same
  share of the damage whichever technique is used: attack up or defense down adds
  half, attack down or defense up takes off a third (**Proposal**). They end with
  the battle or when the creature leaves the field.
- **Turn order:** withdraw, then switch, then moves by priority, then by speed.
  On an exact tie the player's side goes first (**Proposal**).
- **Moves:** three techniques and one Instinct, which never deals damage. There
  are no uses to run out of (**Proposal**).
- **Switching** uses the turn. After a faint the replacement is free. Some
  techniques strike a creature that is switching out before it leaves.
- **Withdrawing** always works in a wild encounter unless the creature is Rooted.
  It is not offered against the rival or the guardian. Losing costs nothing but
  the walk: the party wakes at the clinic, healed.
- **Offering food** uses the turn and is only possible in a wild encounter. It
  comes before all moves. The creature's recruitment condition decides; if it
  accepts, the battle is over. A refusal says why and stays until a key is pressed.
  Food can also be given in the world, see "Food from the hand".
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
  about to make (strike, guard, hinder, recover), never which one. Every technique
  is a strike; an Instinct that raises its own stages is a guard.
- **The opponent's choice (Proposal):** it uses its Instinct when that helps now
  (heals or guards when it is hurt, ends its status, raises a stage once,
  hinders a creature that it can hinder), but never twice in a row and at most
  three times for each creature: without that limit a healer holds out for ever.
  Wild creatures do not recover, so that those battles stay short (**Proposal**).
  Otherwise it uses the technique with the most power, counting affinity and a status
  that makes it worse (Soaked against Electric), plus a few points
  if its status or lowered stage would work. How hurt, and how many points, depends on
  its [temper](#tempers). It knows only what a player could
  see. It never switches by choice, because no intent would announce that; its
  next creature is the next in its party.
- **Healing** comes from creature moves, the clinic and rest. No item heals.
  Between battles friends can tend each other, see Progress.
- **Every move is worth a turn** against somebody, and none is always the best. A
  technique that punishes a switch has the power to be used without one, because the
  opponent never switches by choice. `test_move_balance.gd` searches for the best line
  of play and holds this (**Proposal**).

### Tempers

Each species has one of four tempers, so a snail does not battle like a stoat (all of this
is a **Proposal**). It is data: `temper` in the creature's file names one in
`src/data/tempers/`. A creature in the player's party does what the player says; it has its
temper when Corin or the wild sends one like it.

| Temper | A status or lowered stage is worth | Guards from | Heals from | Likes | Once it has half its HP |
| --- | --- | --- | --- | --- | --- |
| Careful | 6 power | 3/4 HP | 3/4 HP | no blow that costs it a stage (4 less for each) | hinders even more: 8 |
| Fierce | nothing | never | never | the hardest blow | uses no Instinct any more, only strikes |
| Stubborn | 3 power | 1/2 HP | 1/2 HP | the blow it used last (4 more) | goes on as before, and guards or rests |
| Playful | 8 power | 9/10 HP | 9/10 HP | a change (6 less for the last blow) | the game is over: no Instinct, no tricks |

Wild creatures still never heal. The choice hangs only on what is on the field, so the same
position gives the same move and the shown intent stays true. `tests/test_tempers.gd` puts
every species into the same 5700 positions with each temper: any two tempers choose
differently in 31 to 65 of 100. The odds against Corin and Antlermoth stay where they were
(64 and 63 of 100 for three, before 67 and 65).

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

## Progress

- The first level takes a species value from 420 to 800 EXP, and each further
  level takes 250 more: `base + 250 * (level - 1)` to leave `level`.
- Defeating and befriending give the same EXP: `170 * level` of the opponent,
  1.5x for the rival's creatures and 2x for the guardian (**Proposal**).
- For a friend made without a battle, as at the pool, the one who leads counts as
  having fought (**Proposal**).
- Creatures that fought get all of it, the rest of the party half. Fainted ones
  get none (**Proposal**). A friend made in the battle gets none either.
  A lost battle therefore brings no EXP, whoever was beaten in it, because everybody
  has fainted. If somebody was beaten, the doctor explains it.
- HP gained by a level is added to the present HP. A fainted creature stays
  fainted.
- A learned move joins the known moves. When three techniques are equipped the
  player chooses; the choice can be changed any time outside battle.
- Evolution is offered after the battle and can be declined. It is offered again
  at the next level.
- Evolving keeps the given name, the share of HP, the EXP, the moves and every
  cosmetic the new form can wear; the rest goes back to the satchel. The new
  form also learns its own moves up to its level, so evolving late misses none
  (**Proposal**).
- In these choices the first option changes nothing, because the player may be
  hurrying through (**Proposal**).
- At the pool the snags come loose in one order, because each lies on the next:
  brush, log, stump. The count alone then says what is left. Each takes two
  seconds of standing still. Brackenewt is never battled there (**Proposal**).
- **Watching Gloamoth:** the second way to befriend it; food still works. It begins
  among the ferns of the glow lesson, but only once the familiar glows and the player
  has walked since, so the two are never open at the same time: first the moth's light
  comes to the familiar, later the moth comes for that light. After 1.5 seconds of
  standing still it takes notice, and after 9 more it has come over in three stages
  and joins. Steps faster than 120, the same limit as at the pool, or leaving the
  ferns send it home, slower ones only hold it, and so does the satchel. A battle ends
  the attempt. It can be tried again at once, as often as one likes. Only the first
  Gloamoth does this, so nobody gathers EXP by standing still (**Proposal**).
- **Tending:** in the party screen a fit creature with a healing move equipped tends
  one hurt member, itself included. That restores the share of HP that the move heals
  in a battle, all its turns together: from 25 to 50 percent. A move that cleanses also
  ends the status. Then it cannot tend again until the party rests. A fainted creature
  neither tends nor is tended. What else a move does, such as making its user Drowsy,
  is over before the next battle (**Proposal**).
- With six in the party, a new friend goes to the sanctuary behind the clinic,
  where the party can be changed (**Proposal**). Whoever stays there rests and is
  well again at once; the clinic in front is free too (**Proposal**). Someone who
  can battle always stays in the party.
- The first in the party leads. Two members change places; nobody is pushed along.
- A cosmetic is worn by one friend at a time and comes off whoever wore it. The
  familiar wears them too, and is dressed and renamed on its own card in the party
  screen. It takes no place in the party. Wild creatures wear nothing.
- After the first battle that brings a friend, the game says once how to look at the
  party and how to dress a friend (**Proposal**).
- Four cosmetics are not in a new satchel (**Proposal**). The porter gives the
  bowler hat and the elder the knitted scarf to a player who has made a friend. The
  straw boater hangs on the fence by the path, and the brass bell collar lies under
  the trees in Fernwood.
- Four more are made by the milliner in Brassleaf from what the player finds: spectacles,
  a wreath, a ribbon and a badge. Each takes a night, and then the player says who wears
  it: [milliner.md](milliner.md) (**Proposal**).

- USE in the satchel always answers in one row (`ItemUse`, `src/game/item_use.gd`): a
  cosmetic asks who wears it, a treat tells whom to offer it to and where, the compass
  points to the spring where the old paths meet, and the familiar hears the whistle.
  Nothing is used up. An item without a use has no USE button (**Proposal**).
- Every item, creature, move and trait can be reached, and every description says what
  the engine does. `test_reach.gd` works both out from the data.

## The clinic and the sanctuary

- The clinic door leads inside: one room, and behind its green back door the
  fenced sanctuary. Walking against a door or onto the mat goes through, and so
  does the interact key (**Proposal**).
- The doctor at the desk heals the whole party for free. Creatures that need care
  lie in the two nests meanwhile, two at a time (**Proposal**).
- To a player without a single treat the doctor gives one honeyed seed, so that nobody
  is out of reach for good (**Proposal**).
- Friends in `session.sanctuary` walk about there in what they wear, and answer
  when spoken to. The shelter there is the one place in the clinic that opens the
  party screen.
- The party can rest in the sanctuary as well as at the doctor's: at either heap of
  straw, after a question whose first answer changes nothing. It lies down among the
  friends who live there until the light has moved on. Like the doctor's care it is
  free, heals everything, lets everybody tend again and is saved (**Proposal**).
- A friend may be out in the evening, and a wild creature may lie in one of the nests, see
  [Habitats](#habitats).
- After a lost battle the player wakes inside, beside a bed. The same bed leads to the
  next morning or evening, see [Time and weather](#time-and-weather).
- A game saved inside continues in front of the clinic door, so that no save
  depends on where the furniture stands (**Proposal**).
- Wild creatures rest while the player is inside. The familiar comes along.

## Creatures in the world

`CreatureDefinition.behavior` decides how a wild creature treats the player. The
numbers are constants in `src/world/behavior/` (**Proposal**).

- **Curious:** notices the player, comes over and waits within reach. If somebody
  stands in its way, it waits on their other side.
- **Wary:** watches, then runs when the player comes close, hides, and returns
  after a few seconds. Whoever stands still for a second while it watches or runs
  is trusted and may walk up to it.
- **Leading away:** Galewit alone, see [farm-creatures.md](farm-creatures.md). Its spawn
  is wary in the data, and `nest_watch.gd` gives it a `DecoyBehavior`.
- **Keeping cool:** Frazel alone, see [icehouse.md](icehouse.md). `icehouse.gd` gives it a
  `ColdBehavior`: it lies flat in warm air, runs from warm places and quick steps, and comes
  to whoever stands still in the cold. It is never met in a battle there.
- **Last in line:** Drovewyrm alone, see "The last in the row". It lies like a row of
  stones until its feature, `drove.gd`, gives it a `LastInLineBehavior`, or, while the
  herd passes, a `GoesWithHerdBehavior`.
- **Staying:** the Tarrier alone, see "The dog that was told to stay". `tarry.gd` gives it a
  `TarryBehavior`: it works by day, waits in the evening, sleeps at its post, and goes along
  as far as the town reaches. Nobody battles it by walking up to it.
- **Drinking slowly:** Hodmadross alone, see "What the slag leaves behind". `slag.gd` gives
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

## The last in the row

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

**After the answer at the farms** ([old-path.md](old-path.md)) the lower path goes on, or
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
numbers](../../design/verification/drovewyrm/README.md).

## The dog that was told to stay

The Tarrier is the first creature of the Beast affinity, and the only one there is.
Everything here is a **Proposal**; the numbers are in `src/data/`, `tarry.gd` and
`TarryBehavior`.

**Who it is.** A small rough dog with one ear up and one down, "tarrier" as people there say
it. It came with the guard of the last train. When the trains stopped, the guard found work
down the line and a bed in a house that takes no dogs. So he spread his coat out before the
cold locomotive, told the dog to stay, and said that it was for a week. That was four winters
ago. Brassleaf feeds it, it keeps the rats of Brassleaf down, and it is nobody's. Around its
neck the hair is still worn thin where a collar was.

**Why Beast.** It goes by its nose. What is only enchanted has no smell and does not impress
it, so Beast is strong against Mystic. Fleas are nothing new to it: it resists Bug.
Ghost is strong against animals, but a dog that lies beside a cold train at night has got used
to such things, so it takes no more from that than from others. It is afraid of fire, and of
what is much older and larger than a dog: it is weak against Fire and Dragon. It has no power
that a dog has not.

**What it asks.** The vision asks what people owe the creatures around them. Here it is not
about land or water: what does somebody owe an animal that once belonged to a person? The
answer of the game is a deed and no sentence. The guard is no villain. He writes at
Christmas, and the porter writes back that it eats well.

**Its day**, which anybody can see from the first minute:

| Hour | Where it is |
| --- | --- |
| By day | on its round between the barrels, the wheels and its coat. It has work, and goes on to the next stop when somebody comes too near |
| By day, in the rain | under the eaves of the ochre house |
| In the evening | on the coat, looking down the line. In the rain as well |
| At night | asleep on the coat, its nose to the west |

**The deed is to come back**, on another day. There is no trick at one spot:

1. *One evening.* Whoever stays near it for about twelve seconds has kept it company. It does
   not look at them, except once. People have stopped there before.
2. *A second evening, on another day.* It knows the step, and moves over on the coat.
3. *A third.* It is not looking down the line but up the street, sees the player, gets up and
   goes along, on the player's own way through the town.
4. *At the last house it sits down.* It was told to stay once, and it is good at that.

An evening more or a week between two of them changes nothing, and no evening is ever lost.
The bed in the clinic can bring the evening. The words under the player say what the dog
does; none of them says that one has to come again.

**Two ends, and both are good.** Once the player is a few steps on, the words say that both
ways are open, and that it will not think less of anybody.

- **Go back for it.** It smells at both boots, because nobody has come back for it before,
  and walks past the player over the edge of the town. It joins at level 3 and gets a name.
  The coat at the rails is folded.
- **Go on.** It gets up and trots back into the town, but not to the rails. The next time the
  player comes, it runs to meet them. It has carried the coat to the porter's place and lives
  there. This is a friendship like any other: it brings the same EXP and fills the same page
  of the journal. By day and in the evening it goes at the player's heels as far as the last
  house. It can be scratched behind the ear, and once a day it is ready for a romp, which is a
  battle at the level of whoever leads the party. At night the porter has gone home to the
  cab, and it sleeps on the coat beside the crate. It is not waiting for anything.

The second end is final, as the first one is. Whoever leaves for the farms, rests or closes
the game while it sits there has chosen nothing: it is back on its coat, and there is another
evening.

**The porter** tells where it comes from, but only to somebody who has kept it company, and
says what they think of how it ended, at the door of the cab as well. Whoever has heard the story knows its old name, and can
give it back.

**In battle** it is quick to be glad and has little weight. *Glad to Be Called* raises its
attack whenever it enters, so it likes to be called in more than once. *Rat Shake* makes
slow, *Hold Fast* opens the defense, *Dig Out* is of Earth, and *Whole Heart*, from level 8,
is everything it has. Its Instinct *Stay Put* ends its status and answers a blow.

**Nobody's duty.** No hint, no guide and nothing in the satchel names it, and the ways through
the story are measured without it. It takes no food as payment. The [pictures and
numbers](../../design/verification/tarrier/README.md).

## What the very old ones show

Everything here is a **Proposal**. The rules are in `listening_lesson.gd`, `old_talk.gd` and
`row_walk.gd` in `src/game/`; `listening.gd` and `old_row.gd` in `src/world/features/` draw them.

**With whom.** With Antlermoth, Hodmadross and Drovewyrm, who are alive and have been here longer
than any fence. They are not the dead, and no new creature was made for it. Once
the familiar listens, the key beside one of them asks first: *Do as always* is the first answer
and leads to whatever was there before, *Listen with it* begins a talk. Hodmadross answers awake at
its puddle, or as a friend by the slag or in the sanctuary; Drovewyrm at its bed once it was
seen to get up, or in the sanctuary.

**No sentences.** The familiar lays its ears back, and the player sees what it is shown: up to
five pictures, one after the other, and one plain word with the last. Nobody explains them.
The pictures stay in the journal, with a line in pencil that says only what kind of thing it was.
It turns to ink once the player has *done* something that shows they understood.

| Who | What it shows | What it is for |
| --- | --- | --- |
| Antlermoth | where the water went, its crown, snow, and an empty place under the spring. *After?* | **A question.** Who shall be there after it? People, creatures, both or nobody; or silence, and it asks again another time. The answer is kept for good, in the journal and on a stone that comes up beside its roots. Nothing else hangs on it, and nobody calls it right or wrong |
| Hodmadross | five lines of its shell: a lake, hooves, walls, barley, and one that is still open. *Again.* | **An earlier decision looks different.** One of these years was like the player's own answer on the old path. Whoever points at it sees what came after it, finds what is left of it in the ground at the farms, and has the picture of that year on the page of the decision |
| Drovewyrm | as a friend: a fern, four stones, a low sun, somebody ahead, and a row. *Ahead.* | **Something that can now be done:** the old row, below |

- **It is the player's own world.** Before the sluice Antlermoth shows both ways of the water and
  asks nothing. Without an answer on the old path Hodmadross only shows its years. The last
  picture of Drovewyrm has many in the row, few or nobody, from [how Fernwood is](#habitats).
- **The line that is like it:** led around is the lake, which they once walked around; the open path
  is the year of the hooves; the lane is the two walls. Each of them ended, and something else
  came. That is neither comfort nor reproach: no answer is the last one, and none was the first.
- **Before it is a friend**, Drovewyrm shows somebody who goes ahead, a wave of the hand and
  silence. That is how to win its trust, for whoever has not found it out.

**The old row** (`RowWalk`). In the picture the sun is low and *behind* those who walk away from the
stones. West with the sun behind means early in the morning, in the first two and a half minutes of the
day. Whoever then sets out from the bed to the west has company: a Mossling, a young one of the
herd, Brackenewt, a Cindervole, and Drovewyrm last. The player goes ahead, not too fast, and stands
still at the stone where the tracks end until all have gone past. Nobody joins, battles or gives
anything. On the stone there are two new prints from then on, a boot and a paw.

| What the player has done | In the row |
| --- | --- |
| The path is open, or a lane | the young one with long legs walks along |
| Led around | its place stays empty, and everybody keeps the gap |
| The pool has its water | Brackenewt comes from there |
| Many battles in Fernwood lately | without the Cindervole from 5 on, without the Mossling from 12 on. A few days later they are back |

At another time of day nobody comes, and one line says how the light differs from the picture. It never
says when to come. Whoever runs ahead loses them, and can set out again at once. In the evening
the herd has the path (see [The last in the row](#the-last-in-the-row)), so the two never meet.

**Never needed.** No talk is part of the story. The guide names only the place where listening is learned,
last of all; the satchel and the people say nothing of it. Sounds are the calls that these three already have.

**Open:** where the familiar comes from. Nothing here answers it, and the very old ones show nothing of it.
**Proposal for the owner, not in the game:** each of the three could one day show the same small
picture, a fire that has gone out and two ears beside it, each with a different sky above. So it would
have been found by somebody before, more than once. The [pictures](../../design/verification/listening/README.md).

## What the slag leaves behind

Hodmadross is the first creature of the Poison affinity. Everything here is a
**Proposal**; the numbers are in `src/data/`, `slag_water.gd` and `SlowDrinkerBehavior`.

**The place.** For years the railway has tipped its slag at the head of the ditch at the
farms. Two trickles come out from under the heap, one on each side, and both have the same
colors. Each runs into a water of the same size: a puddle on the left, the pond of the
farm's geese on the right.

**Who it is.** A great snail that sits where such a trickle comes in, and drinks. What it
drinks would make others ill. It goes into the shell and stays there, turned to glass like
the slag itself, one whorl for each year. So the affinity says what it takes in and not
what it does to others: in battle it is never Poisoned, by its trait *Locked Away*.

**What one sees.** The puddle in which the snail sits is clear, with a lily and green reeds.
The pond, from which people keep it away with a line of lime, is foul. A board tells how that
came about, in dated lines: first there was the skin on the water, then the snail came,
"so that is why", and after it had been carried off the pond became worse. Whoever wrote
that lost two geese and looked for a reason. Nobody there is a villain, and nobody in
the game says who is right. The two waters do.

**The meeting.** The player can scuff a gap into the lime, or leave it. The snail feels the
gap and creeps over the boards, at an eighth of the pace of a walker, or a fifth on wet ground.
Quick steps beside it make it draw in its horns; it loses nothing by that. By day it
is shut, unless it rains. At the pond it drinks twice for 7 seconds, and each time the
water changes. Then it turns to the player, who has two answers:

| Answer | What becomes of the place |
| --- | --- |
| Leave it to its work | the pond stays clear for good; the question can be asked again at any time |
| Ask it to come along | one day later colors come back into both waters, two days later both are foul |

The words before the friendship say so: nobody will drink here while it is away. With it in the
party the player can come by and let it drink; then both waters are clear for that day, and
the board thanks whoever it was. `SlagWater` works all of it out from facts and the day,
so nothing runs while nobody looks.

**In battle** it is slow and hard to hurt. *Slag Glass* is its blow of Poison, *Slick Trail*
makes the other slower, and *Shell Roll* is a blow of Earth. Its
Instincts are *Take It In*, which softens a blow and gives it back, and, late, *Glass Lid*.
It joins at level 4, takes no food and does not evolve.

**Poisoned, with restraint.** *Let It Out* is the one move of Hodmadross that makes
others Poisoned. It learns it at level 8. The blow itself is weak, and its own defense drops,
because giving up what it has kept is not in its nature. With it among three friends Corin is a
little harder than with others, and Antlermoth, who is never Poisoned, is as hard as before: the [pictures and
numbers](../../design/verification/hodmadross/README.md).

**Nobody's duty.** The guide, the people and the satchel never mention it, and the ways
through the story are measured without it.

*Why at the farms and not at the mill:* the mill stands still while the town is thirsty, and the
water of the spring already hangs on the choice at the sluice. A second trouble in the same
water would make that choice unclear. The slag comes from the engines, which run every day.

## Time and weather

`WorldClock` (`src/game/world_clock.gd`, `session.clock`) holds the rules, without
nodes. Everything in this section is a **Proposal**; the reasons stand beside it.

- **A day** takes 13 minutes of walking: 6 of morning and daylight, 3 of evening, 4 of
  night. Time stands still in menus, talks and battles, so reading slowly costs
  nothing. A game of the first story sees about two days, and with them every light.
- **One shower each day**, for about two and a half minutes: in the evening, in the
  morning, at night, around noon, and then again. The weather follows from the day
  alone. So it is the same for everybody, needs no place in the save, and nobody can
  have bad luck with it.
- **The save** keeps two facts of the world, `clock_day` and `clock_seconds`. A save
  from before begins on the first morning; its version stays the same.
- **The story does not know the time.** Everybody who says or does something for it can
  be asked at every hour, if need be through a door, and says the same.
  `tests/test_people_day.gd` asks every person at hours all over four days, dry and wet,
  and `tests/test_time_and_weather.gd` the places that answer.
- **The people have a day**, see "The hours of the people".
- **Light:** `daylight.gd` multiplies Brassleaf, Fernwood and the farms by one color. The night is
  blue but never black: creatures and paths must be readable, and dark
  is what the Hollow is for. Over the heads of creatures the signs keep their colors.
- **Lamps:** two of the five lamps of Brassleaf burn from the evening until the morning.
  The town saves its oil while the mill stands still. When the water goes to the town
  all five burn, by day as well, as before. A window shines while somebody is at home
  behind it, see "The hours of the people". A familiar that glows lights the
  same circle as in the Hollow, at the farms, in the clearing in the thicket and in
  the sanctuary behind the clinic as well. From inside the clinic it does not shine out through the wall.
- **Rain:** drops that move in steps like the rest of the pictures, puddles on the paths
  that fill in twenty seconds and dry in fifty, and rings on both and on the pool, if it
  has water. The leaves keep the rain out of the Hollow. A shower begins and ends light
  and is strong in between (`WorldClock.downpour()`): then more drops fall, and it is louder.
- **Battles** have the light and the rain of the hour behind them, see "What a battle
  looks like". What is heard of the rain and the night stands in "Sound".
- **The bed in the clinic** whose blanket is turned back asks: not now, until the
  morning, or until the evening. The first answer changes nothing. Sleeping heals and
  saves. So whoever wants to see the night need not wait for it. A lost battle takes no
  time, because it is enough of a loss. A rest on the straw in the sanctuary or in
  the hay at the farms takes 45 seconds of the day.

| Creature | What the hour and the rain change |
| --- | --- |
| Mossling | sleeps at night. It can be woken, and meets the player as by day |
| Cindervole | sleeps at night. In the rain it sits under the trees and shivers, and does not run: rain is a good time to meet it |
| Gloamoth | hunts in its grove by day and in the evening. **At night it hunts nobody**: it comes over and stays with the player, for the night is its own time |
| Srmimilghel | nothing; it is always awake |
| Kilnvole | a wild one comes only at night, by the entrance of the Hollow |
| Mossbarrow | a wild one comes only in the rain, on the lower path south of the pool |
| Mirewarden | the old one of the ice pond takes small ones across **in the evening**, once the player has read the stone there |
| Those who were here before | the old wader from dusk until the morning, one before the cold engine in the first two minutes of the morning, one at the farms in the evening, and the first in the row on the fen from dusk until the morning, see [spirits.md](spirits.md) |
| Frazel | by day the open door of the icehouse makes it faint, at night it does not; in the rain warm air comes in half as far |
| Drovewyrm | sleeps at night, and does not get up for the first time then. On wet ground it is faster, and in the rain it casts its skin |
| Tarrier | works by day and goes under the eaves in the rain; **in the evening it waits by the rails**, in the rain as well; sleeps there at night |
| Hodmadross | shut by day, awake in the evening and at night. Rain wakes it, even by day, and it glides faster on wet ground |

Kilnvole and Mossbarrow take no food and are named in no hint, so that nobody has to wait for the
night or the rain to go on, to fill the party or to win. The world has always somebody
else to battle. In `SpawnDefinition` these are `sleeps`, `rain_shelter`, `gentle` and
`comes`.

### The hours of the people

`PeopleDay` (`src/game/people_day.gd`) says from the clock alone where each of them is;
`Folk` (`src/world/folk.gd`) draws them. All of it is a **Proposal**.

| Who | In the evening and at night | In the rain |
| --- | --- | --- |
| Elder | in the ochre house, the first to go | there, too |
| Child | in the red house by the clinic | there, too |
| Porter | in the cab of the cold locomotive, with a lantern | there, too |
| Mill keeper | in their house, the last to go; a note at the mill says so | in the mill |
| Farmer | in the farmhouse | there, too |
| Farmhand | in the open door of the barn, in sight | there, too |
| Orchard keeper | stays out: whoever waits for antlers does not go to bed | under an apple tree, in sight |
| Corin, the ice keeper, the milliner, the doctor | always where they are | always where they are |

- They set out one after another, from the first part of the evening on, and are all out again soon after
  dawn. A shower sends them in as well, and nobody comes out for less than a minute.
- **They walk**, along ways that are free, and open a door at the end. Nobody vanishes in
  sight. After a sleep they are simply where they are at that hour.
- **A knock is answered.** The mark hangs over the door, the key asks there, and after a
  word about the hour or the rain they say what they would say outside. Gifts, the biscuit,
  both sides of the old path, the farmhand's idea and the trees for the lane are all to be
  had at a door. So nobody waits for the morning to go on.
- On the way they can be spoken to. Time stands still meanwhile, and so do they.
- **A lit window means that somebody is at home**, by day in the rain as well. An empty
  house is dark: the red house by the clinic stays so until the child is in, and that of the
  mill keeper for good once the family has left.

**Shaking and Flashes** in the pause menu is also for players whom flicker and movement
in the world tire. When it is off, no drops fall, not in battles either, the rings change twice a second, nobody
shivers, a warning stands still instead of flashing, and the fireflies of the start menu
and of battles rest. All of it still tells the same: puddles and rings say that it rains, and signs keep
their shape.

## Habitats

The pool, Fernwood, the farms, the ice pond and the icehouse remember what the player did
there. The world shows it, by who is about and what grows. There is no meter and no number
(all of this is a **Proposal**).

| What the player does | What follows | How long |
| --- | --- | --- |
| Beats 11 wild creatures or more in one place on one day | Half as many small animals; wild creatures take fright sooner; trampled ground; one wild creature lies at the clinic | Until the next morning |
| Beats 15 or more there | No small animals at all, Fernwood's own sound is faint, no friend comes to visit, no mushrooms are for sale | Until the next morning |
| Beats three there on one day | A patch of trampled ground, and one more for every three after them, up to three | Green on the next morning, in flower on the one after it, and the flowers stay |
| Pulls the first snag out of the pool | One frog | |
| Pulls out all three | Frogs, kingcups at the edge, cress at the stall | From the next morning, for good |
| Lets the spring run into the pool | More of both | As before |
| Lets it run into the town | Thistles in the dry bed with goldfinches on them; the frogs live at the pond now | As before |
| Lets the old path go through the field, or in a lane | Poppies, and more larks. With cloth along the road there are fewer | As before |
| Befriends Frazel | The ice melts a little: a puddle, wagtails and something green at the icehouse, butter at the stall | As before |
| Befriends somebody who has no successor there | One small animal fewer, two at most | Until one of that kind lives in the sanctuary |
| Lets a friend live in the sanctuary | It visits the place where it comes from, and wild creatures there are braver | Every evening. Several from one place take turns |
| Picks marigolds, or takes the cocoon | One small animal fewer there, and one kingcup | Two days |

- **Normal play costs nothing.** Whoever goes where the hints say beats six to ten wild
  creatures before Corin, in all places and on all days together
  ([the numbers](../../design/verification/pace/README.md)). Every night ten are
  forgotten, and never more than twenty are counted, so one night is always enough.
- **Battles stay worth it.** EXP, levels, how soon a creature comes back and every number
  of a battle are the same in a place that has gone quiet. A wary creature runs from
  farther away then and wants a longer moment of standing still, 1.7 times as much at
  most; a curious one still comes over.
- **Visits.** The friend who is out in the evening is not in the sanctuary meanwhile. It
  can be greeted and is back at night. The next morning its prints lie there, or frost on
  the doorstep of the icehouse. When the pool is dry, its friends visit the pond.
- **Prints in the morning.** Small animals leave theirs too, where there are any, unless
  it rains.
- **At the clinic** the wild creature keeps one of the two nests. The party is healed as
  ever, free and completely, one after the other. The doctor says where it was found.
- **At the stall** the goods are only looked at, like the bread. They are not for the satchel.
- **Small animals** are no creatures for the party: finches, larks, wagtails, frogs and a
  moorhen. They fly up or dive when somebody walks up to them, come back when nobody is
  near, and block nobody. Birds sleep at night and sit out the rain.

## The Field Journal

USE on the Field Journal in the satchel opens it: two pages for each species, two for the
places, two for what the very old ones have shown, two for what the player has decided, and two
for those who were here before. Learning about creatures is worth something here,
because what a page says helps the next time (all of this is a **Proposal**).

| What the player does | What the journal then knows |
| --- | --- |
| See one | Picture, name and where it was. Until then the page has a dark outline and "?". |
| Meet one | How the first meeting came about: it came, it trusted, it charged, you kept still, you walked ahead, you came back, the rival sent it out |
| Stand still near one for 4 seconds, or win its friendship | How it behaves, what it eats and whether food wins it over, how rare it is and where it lives |
| See what the night or the rain changes for one | That it sleeps at night, sits out the rain, hunts nobody at night, or comes only then |
| Battle one, or beside one, or walk for three minutes with one in the party | Its affinities, and which ones hurt it or hardly do |
| Three battles against or beside one; the one with the guardian is enough | Its [temper](#tempers), in a few words |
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
  since then is not written before they have seen it (see [Habitats](#habitats)).
- **What the old ones showed** has a part for each of the three: the pictures of the latest
  talk and one line, in pencil until the player has shown that they understood it
  (`OldTalk.is_understood`). Until somebody has listened to them it says "?".
- **What the player decided** is told with whom it was for, what came of it and what it
  cost: the pool that was cleared, Antlermoth stood up to, and the water. It judges nothing.
- **Who was here before** has only those who were seen, with where and when, and what a later
  decision has added. It never says how many there are or that somebody is missing.
- **Open in the vision:** how Ampust and Srmimilghel live. Their habits and food in the
  journal are only a first proposal for the owner, taken from their `species_text`.
- **Older saves** know the friendships and the battles with Corin and Antlermoth from
  the facts they already have. Those pages say that they were met earlier.

## Data and code: who may touch what

Content is data. Files are found by listing their folder with
`ResourceLoader.list_directory`, so adding one never edits a shared list.

| Folder | Class | Holds |
| --- | --- | --- |
| `src/data/affinities/` | `AffinityDefinition` | `id`, `display_name`, `color`, `strong_against`, `resists`, `strike` |
| `src/data/moves/` | `MoveDefinition` | `id`, `display_name`, `description`, `affinity`, `is_instinct`, `power`, `priority`, `effects` |
| (inside moves) | `MoveEffect` | `kind`, `on_self`, `stat`, `amount`, `status`, `turns` |
| `src/data/statuses/` | `StatusDefinition` | `id`, `display_name`, `description`, `color` and its numbers |
| `src/data/traits/` | `TraitDefinition` | `id`, `display_name`, `description`, `hook`, numbers |
| `src/data/tempers/` | `TemperDefinition` | `id`, `description` (a few words for the journal) and what it counts for how much, see [Tempers](#tempers) |
| `src/data/creatures/` | `CreatureDefinition` | everything in the vision's creature list, including `species_text`, `habitat`, `rarity`, `base_exp`, `learnset` (move ID to level), `evolves_to`, `evolution_level`, `behavior`, `recruitment`, `observation` (a second way, by watching it, or none), `trait_id`, `temper`, `adaptation_id`, `voice` |
| `src/data/recruitment/` | `RecruitmentCondition` | `id`, `kind` (treat, calm_then_treat, observe, help), numbers and hint text |
| `src/data/encounters/` | `EncounterDefinition` | `id`, `kind`, `creatures`: the fixed party of the rival or the guardian, each an `EncounterCreature` with `species`, `level` and `given_name`; `against_full_party`: who else comes against six; `ready_margin` |
| `src/data/adaptations/` | `AdaptationDefinition` | `id`, `display_name`, `description` |
| `src/data/spirits/` | `SpiritDefinition` | `id`, `sort_order`, `title`, `whereabouts`, `story`, `after` (a fact) and `after_words` (what each of its values adds), `picture` |
| `src/data/items/` | `InventoryItemDefinition` | as now, plus `sort_order` |
| `src/data/spawns/` | `SpawnDefinition` | `id`, `creature`, `position`, `whereabouts`, `home`, `lowest_level`, `highest_level`, `roams`, `return_seconds`, `after`, `always_another` |

Everything is read through `ContentCatalog`: `ContentCatalog.move(id)` for one,
`ContentCatalog.moves()` for all. Content names other content by ID, except
`recruitment` and `observation`, which are the conditions themselves. IDs are the file name; affinity IDs
start with a capital (`Plant`).

What a creature must have is written once, in `workbench/creature_checks.gd`. The tests and
the workbench both ask there, so a new rule goes there. The workbench is a scene for whoever
makes creatures. It is not exported, and nothing in `src/` may use it. How to add a creature:
[new-creature.md](new-creature.md).

| `MoveEffect.kind` | Meaning |
| --- | --- |
| `STAGE` | moves `stat` by `amount` stages |
| `STATUS` | gives `status`, for `turns` turns or, when 0, the status's own length |
| `HEAL` | restores `amount` of maximum HP, at once or, with `turns`, at the end of each of the next `turns` turns |
| `CLEANSE` | ends the status |
| `GUARD` | multiplies damage taken for the rest of the turn by `amount` |
| `COUNTER` | if a technique hits the user this turn, its next technique deals `amount` times the damage. An Instinct can therefore prepare a counter without dealing damage (**Proposal**) |
| `PUNISH_SWITCH` | if the opponent is switching out, strikes it before it leaves, for `amount` times the damage |

Effects follow the damage, in order. Each species has one trait; what a trait
does is its `TraitDefinition.Hook`. Evolved creatures keep the trait of their
first form (**Proposal**). The sums are in `BattleRules`: `technique_damage`,
`stage_factor`, `effectiveness_against` and `status_hp_loss`.

`CreatureInstance` holds `experience`, `known_moves`, `equipped_moves` (the
Instinct last), `status` and `has_tended`. Change moves with `learn()` and `equip()`, which
refuse an invalid set. A new instance knows every move up to its level and equips
the latest three techniques and the latest Instinct (**Proposal**).

A save is version 2: party, sanctuary, satchel, world facts and position. `tended` may be
missing for a creature, as in saves from before friends could tend each other. A won battle
against the rival or the guardian is a fact before the summary shows, so that it is in
the same save as the EXP.

`SaveStore` never writes over a save it cannot use. Each save that loads is copied to
`save.previous.json`; when the save is damaged, the game goes on from that copy and says
so, and the damaged file stays beside it as `save.aside-1.json` (**Proposal**). A save
from a newer version is only moved aside. In a browser each tab has its own copy of the
files, so only the tab that saved or loaded last may save (`SaveTabs`); the other one
says that the page must be loaded again (**Proposal**).
Whatever happens is saved at once. A walk, on which nothing happens, is saved where the
player stops, every ten seconds, and when the window closes or loses the focus
(`Main.STOP_SECONDS`, `Main.WALK_SECONDS`): a browser tab can be gone at any time without
asking. After a save that failed it is not tried again on a walk, so that the player hears
of it once (**Proposal**).

**Battle engine** (`src/battle/engine/`, no nodes, no input, no timers):

```gdscript
class_name BattleState extends RefCounted
enum Kind { WILD, RIVAL, GUARDIAN }
static func create(player_party: Array[CreatureInstance], enemy_party: Array[CreatureInstance], kind: Kind) -> BattleState
func opening_events() -> Array[BattleEvent]         # who came in and what their traits did
func active(side: int) -> CreatureInstance          # 0 is the player, 1 the opponent
func available_actions(side: int) -> Array[BattleAction]
func enemy_intent() -> StringName                   # strike, guard, hinder, recover; "" if it will miss its turn
func submit(player_action: BattleAction) -> Array[BattleEvent]   # resolves the whole turn
func needs_replacement() -> bool
func replace_fainted(party_index: int) -> Array[BattleEvent]
func result() -> StringName                         # "", won, lost, withdrawn, befriended
func to_dict() -> Dictionary
static func from_dict(data: Dictionary) -> BattleState
```

`BattleEvent` has `kind: StringName`, `side: int` and `data: Dictionary`; its
script lists every kind. The screen only plays events back; it never computes a
result. Make a `BattleAction` with `use_move(id)`, `switch_to(index)`, `offer()`
or `withdraw()`. The battle changes the creatures it is given, so HP and lasting
statuses are theirs afterwards. It knows no items: whoever submits `offer()` takes
the treat from the satchel.

**Session** (`src/game/game_session.gd`): owns the party, the sanctuary, the
inventory and `WorldState`, and does the saving. Screens and features change the
game only through it, then call `save()`, which does nothing during a battle.

```gdscript
class_name GameSession extends RefCounted
var party: Array[CreatureInstance]
var sanctuary: Array[CreatureInstance]
var inventory: InventoryModel
var world_state: WorldState
func save() -> bool
var familiar: Familiar
signal friends_changed                                # who is where, and what anybody wears
func add_friend(creature: CreatureInstance) -> bool   # false if it went to the sanctuary
func swap_places(first: int, second: int) -> void     # in the party
func exchange(party_index: int, sanctuary_index: int) -> bool   # false if refused; the index after the last is a free place
func wearer_of(accessory_id: StringName) -> Wearer    # a creature or the familiar
func dress(who: Wearer, accessory_id: StringName) -> bool
func undress(who: Wearer, point_name: StringName) -> void
func next_fighter() -> CreatureInstance               # null when every one has fainted
func needs_care() -> bool                             # hurt, with a status, or has tended
func tend(healer: int, patient: int) -> int           # HP restored, or -1 if refused; rules in Tending
func heal_party() -> void                             # HP, status and tending
```

What goes into a save and back is decided in `_make_save` and `_read_save`.

`Wearer` (`src/data/wearer.gd`) is whoever has a given name and can wear cosmetics:
`CreatureInstance` and `Familiar` (`src/game/familiar.gd`). The familiar's name and
outfit are world facts, so an old save needs no new version.

**Progress** (`src/progress/` for the rules, `src/ui/progress/` for the screen).
`main.gd` makes one call at the end of a battle that was won or that made a
friend, after the friend has joined:

```gdscript
await progress.after_battle(fighters, opponents, kind)
```

`fighters` are the creatures that were sent out, `opponents` those defeated or
befriended, `kind` a `BattleState.Kind`. It gives the EXP, saves, and then shows
the summary, the move choices and the evolutions. It returns when the player is
done, so a test that wins a battle has to press the key.

**World state** (`src/game/world_state.gd`), exactly:

```gdscript
class_name WorldState
extends RefCounted
## Lasting facts about this play-through, by stable ID. Values are bool, int or
## String, so a save can hold them without knowing what they mean.

signal changed(key: StringName)

var _facts: Dictionary[StringName, Variant] = {}


func get_fact(key: StringName, default_value: Variant = false) -> Variant:
	return _facts.get(key, default_value)


func set_fact(key: StringName, value: Variant) -> void:
	assert(value is bool or value is int or value is String)
	if _facts.get(key) == value:
		return
	_facts[key] = value
	changed.emit(key)


func encode() -> Dictionary:
	var result := {}
	for key in _facts:
		result[String(key)] = _facts[key]
	return result


static func decode(data: Dictionary) -> WorldState:
	var state := WorldState.new()
	for key in data:
		var value = data[key]
		if value is float and value == floorf(value):
			value = int(value)
		if key is String and (value is bool or value is int or value is String):
			state._facts[StringName(key)] = value
	return state
```

Facts in use: `familiar_name`, `familiar_head` and `familiar_neck` (the ID of what
it wears there, or empty), `party_explained`, `battle_pace_explained`, `keys_used` (one
bit for each entry of `KeyLine.KEYS`), `adaptation_glow`,
`adaptation_burrow`, `burrow_stones_cleared` (0 to 2), `tunnel_open`, `den_found`,
`adaptation_track`, `shelter_open` (the way to Kilnvole's day shelter is found),
`shelter_watched` (the small ones have been seen there),
`adaptation_swim`, `pond_found`, `pond_line_across` (the line is around the far post),
`pond_stone_read`, `pond_ferry_seen` (somebody was seen being taken over in the evening),
`boulder_rolled` (0 to 3), `adaptation_move`, `glade_bird_sat` (a bird has sat on the player),
`hollow_tree_fell` (the day on which the dead tree fell), `farms_ditch_open`,
`nurse_log` (`left` or `broken`) and `nurse_log_day` (the day of that answer),
`adaptation_reveal`, `graves_found`, `graves_stone_laid`, `fen_crossed`, `fen_stone_read`, and
`spirit_seen_` with the ID of a file in `src/data/spirits/`,
`adaptation_glide`, `glided_bank`, `glided_sand`, `glided_cleft` (the player has been over
there), `surveyors_tin_found`, `birds_map_read`,
`farms_found`, `landmark_mill`, `landmark_old_path`, `landmark_split_oak`,
`landmark_ring`, `farms_field_left` and `farms_underpass_built` (both set with
`old_path_goes`: `through`, `around` or `lane`), `old_path_farmer_heard`,
`old_path_keeper_heard`, `old_path_herd_seen`, `old_path_herd_seen_again`, `lane_idea`,
`lane_props`, `lane_stone` and `lane_stakes` (what a lane needs), `stall_loaf_ready` and
`herd_spores_ready` (each rest brings one), `drove_alone_since` (the day since which no herd
will come through Fernwood; the moss grows from then on), `rival_beaten_again`,
`adaptation_listen`, `old_heard_` with `antlermoth`, `hodmadross` or `drovewyrm` (the pictures of the
latest talk, with commas between), `old_answer` (`people`, `creatures`, `both` or `nobody`),
`old_line_found` (the `old_path_goes` whose line was found) and `old_row_walked`,
`doctor_met` (the doctor has spoken of the letter),
`slag_lime_open`, `slag_pond_drunk` (0 to 2), `slag_last_drink` (the day) and `slag_tended`
(see "What the slag leaves behind"), `dug_up_` with the name of a find in `buried.gd`, `pool_snags_cleared` (0 to 3),
`milliner_met`, `milliner_making`, `milliner_since_day` and `gathered_` with the ID of a
material, see [milliner.md](milliner.md),
`brackenewt_joined`, `rival_beaten`, `guardian_calmed`, `corin_vale_lost_with` and
`hollow_guardian_lost_with` (how near a defeat there was, in percent), `water_goes_to` (`town`
or `pool`), `mill_treat_ready` (a treat waits at the mill), and `befriended_` with
the spawn ID, such as `befriended_mossling`. For the Tarrier there are `tarrier_evenings`
(0 to 2, on how many the player kept it company), `tarrier_last_day` (the day of the last
one), `tarrier_stays` (1 once it has gone back into the town by itself, 2 once it has greeted
the player there), `tarrier_told` (how much the porter has told, 0 to 2) and
`tarrier_romped` (the day of the last romp). The journal adds `journal_seen_` (a spawn
ID or a key of `FieldJournal.PLACES`), `journal_met_` (a key of `FieldJournal.WAYS`),
`journal_sheltered_` (seen asleep in its hiding place), `journal_watched_`, `journal_battled_`,
`journal_fought_` (in how many battles one was on the field, at most 3),
`journal_travelled_` (seconds of walking together, at most 180) and `journal_friend_`, each
with the species ID.

For the habitats there are `habitat_beaten_`, `habitat_beaten_day_`, `habitat_beaten_kind_`
(how many wild creatures, on which day, and the last one's species), `habitat_flowers_`
(patches in flower), `habitat_changed_day_` (the last change for good) and
`habitat_taken_day_` (something was picked), each with `pool`, `fernwood`, `farms`, `pond` or
`icehouse`. The journal keeps `journal_place_` (how it looked) and `journal_place_notes_`
(what was noticed, by ID) for each. A save without them is one where nothing happened lately,
so the version of the save stays.

**The Field Journal.** `session.journal` (`src/game/field_journal.gd`) holds the rules
and is replaced with the world state when a save is loaded. The world feature
`field_notes.gd` notes who is seen and watched: every `VisibleCreature` in the group
`VisibleCreature.WILD`. `world.creature_met` tells it of encounters, and `main.gd` notes
each battle. Friends are noted before every save. A new species gets its page
by itself; give it `habits` and `diet` in its `CreatureDefinition`, and check that they
say what the engine does. A new decision is a file in `src/data/decisions/`
(`DecisionDefinition`): the fact, its value, and the words. The screen
(`src/ui/journal/journal_screen.gd`) only shows what is there. `notice.add(line)` shows
a line on the HUD once the present one is gone.

**The water decision.** `WaterDecision` (`src/game/water_decision.gd`) reads
`water_goes_to` and holds what the rival and the familiar say about each result,
for their own features to use, too. Three features draw it, always from the fact:

- `sluice.gd`: a row of trees with one gap closes off the spring. Roots fill the
  gap until `guardian_calmed` (**Proposal**). The choice names both costs, asks
  once more and is then final. The rival comes up for a moment and speaks.
- `town_water.gd`: mill, garden, lamps, the mill keeper and their house, and
  three townspeople: elder, child and porter. With the water in town, each rest
  (`GameSession.rested`) makes one moss biscuit ready at the mill. They do not
  add up (**Proposal**).
- `pool_water.gd`: the tracks beside the pool, the dry pool, and a wild Mirewarden
  at the full one, levels 8 to 10. It refuses food, battles, and comes back after a
  while like any other wild creature (**Proposal**). `pool.gd` draws the pool as long
  as there is water. If snags are left when the water comes back, they can still be
  cleared. If it goes to the town first, Brackenewt is gone and can no longer be
  befriended.

**Habitats.** `Habitats` (`src/game/habitats.gd`) holds the rules without nodes and works out
everything from facts, the clock and the sanctuary. Nothing else counts or decides it:

- `main.gd` notes each wild creature that was beaten, in the same save as the EXP.
- `features/habitats.gd` draws what is about, and `SmallLife` (`src/world/behavior/`) moves the
  small animals. It also gives each wild creature its `nerve`, which `WaryBehavior` and
  `CuriousBehavior` multiply their distances and times by.
- `bread_stall.gd`, `clinic.gd` and `hearing.gd` ask `Habitats` for their part.
- `PlaceNotes` (`src/game/place_notes.gd`) has the words of the journal.

A new decision that changes a place is an entry in `Habitats.CHANGES`; something new to pick
is one in `Habitats.PICKED`.

**The old path.** `PathDecision` (`src/game/path_decision.gd`) reads `old_path_goes` and
says what is still missing before anybody can decide; `HerdWalk` (`src/game/herd_walk.gd`)
says from the clock and the answer where the herd is. Why it is so: [old-path.md](old-path.md).

- `old_path.gd`: the gate with the choice, and what is carried for a lane.
- `herd.gd`: draws the herd, and notes when it was watched.
- `farms.gd`, `farm_folk.gd`, `landmarks.gd`: the farms, their people and their places after it.
- `drove_herd.gd`: draws the herd on the lower path in Fernwood; `drove.gd` has Drovewyrm.
  `DroveWalk` holds the rules, and both herds are drawn as `HerdAnimal`.
- `bread_stall.gd`, `town_water.gd`: bread, and what three people in Brassleaf say.
- `rival.gd`: Corin offers one more battle, with somebody whom the answer has brought.

**Wild creatures** (`src/world/behavior/`): `CreatureBehavior` and its three
kinds are rules without nodes. `WildCreatures` moves the creatures and settles
what becomes of them. An encounter ends when `set_player_input_enabled(true)` is
called; if `GameSession.add_friend` was used meanwhile, the creature was befriended.
A feature that moves a creature itself sets `roams = false` in its spawn. `moth_watch.gd`
only lends Gloamoth another `CreatureBehavior` for a while.

**Tracks** (`src/game/track_log.gd`): `TrackLog` holds who walked where, as rules without
nodes. How worn a track is follows from the time it was made, the time now and the rain
between them, so nothing about it is saved. `footprints.gd` notes the steps of everybody
whose `CreatureDefinition` names a `track` and draws what can be seen. `tracking.gd` sends
the familiar after them. `shelter.gd` lays Kilnvole's way home for every night in advance,
and lends the Kilnvole that is out then a `HomewardBehavior`, so that it walks where
its tracks are. A new kind of track is an entry in `TrackLog.KINDS` and a picture
`track_<kind>.png`.

**World features** (`src/world/features/<name>.gd`): each extends `WorldFeature`
(`src/world/world_feature.gd`) and is found by listing the folder. A feature draws and runs one thing: the
clinic, the pool, the rival. It does not edit `exploration_world.gd` or `main.gd`.

```gdscript
class_name WorldFeature extends Node2D
var session: GameSession
var world: ExplorationWorld
var dialogue: DialogueBox
func setup() -> void                    # called once, after the save is loaded and these are set
func interact(player_position: Vector2) -> bool   # true if this feature took the key press
func blocks(position_value: Vector2) -> bool      # true where the player may not walk now
func wakes_at(place: Vector2) -> Vector2          # a free place, if a game was closed where this stands now; the world itself then leads out of anything solid
```

`interact` answers at once, so a feature that talks does it in a second function.
Features get the interact key before creatures do. The player slides along a
blocked place, and may always walk out of one they already stand in.

**Start and pause** (`src/ui/start/`, `src/ui/pause/`): the game starts in
`start_menu.tscn`, which gives `Main` its `save_store`. New Game over an existing
save asks once more and first calls `SaveStore.keep_backup()`, which renames the
save to `save.backup-1.json` and so on. The pause menu opens only while
`world.player.input_enabled`, so a feature or screen that stops the player also
keeps it shut. Leaving saves; if that fails, the menu says so and offers to leave
without saving (**Proposal**). `Main` started directly has no menu, and without a
`save_store` its pause menu has no way out to one.

**The guide** (`src/game/story_guide.gd`): `StoryGuide.line(party, world_state)`
returns one short hint for the present step, from the party and facts alone. The
steps follow the play-through above:

| Step | Present while |
| --- | --- |
| Meet the familiar | there is no `familiar_name` |
| First friend | nobody has joined yet |
| Two fit | fewer than two in the party can battle |
| The pool | not `brackenewt_joined`, and not yet past the rival |
| The lesson | not `adaptation_glow` |
| More friends | not ready for the rival, or after him for the guardian; fewer than five in the party, and somebody in the wild has not joined yet |
| Practice | not ready, and company enough |
| Rest | ready, but too tired now |
| The rival | not `rival_beaten` |
| The Hollow | not `guardian_calmed` |
| The sluice | no `water_goes_to`; needs no fit party |
| The burrow | the water is decided, or one stone is gone, and not `adaptation_burrow` |
| The stump | as the burrow, with `adaptation_burrow` and not `den_found` |
| The moss | the water is decided, the den is found, and not `adaptation_track` |
| The shelter | as the moss, with `adaptation_track` and not `shelter_open` |
| The jetty | the water is decided, `shelter_open`, and not `adaptation_swim` |
| The crossing | as the jetty, with `adaptation_swim` and not `pond_stone_read` |
| The evening | as the crossing, with `pond_stone_read` and not `pond_ferry_seen` |
| The boulder | as the evening, with `pond_ferry_seen` and not `adaptation_move` |
| The dead tree | as the boulder, with `adaptation_move` and no `hollow_tree_fell` |
| The graves | as the dead tree, with `hollow_tree_fell` and not `adaptation_reveal` |
| The seventh stone | as the graves, with `adaptation_reveal` and not `graves_stone_laid` |
| The mill, or the pool | as the stone, with `graves_stone_laid` and not `spirit_seen_wader`; it names the place where the water is |
| The fen | as that, with `spirit_seen_wader` and not `fen_crossed` |
| The farms | the water is decided, `fen_crossed`, and not `farms_found` |
| Both sides | `farms_found`, no `old_path_goes`, and the farmer or the orchard keeper is not heard |
| The old path | both are heard, and not `old_path_herd_seen` |
| The gate | the herd was seen too, and no `old_path_goes` |
| Landmarks | `old_path_goes` is set, and one of the four `landmark_` facts is missing |
| The ditch | all four are there, and not `farms_ditch_open` |
| Gliding | as the ditch, with `farms_ditch_open` and not `adaptation_glide` |
| The sand pit | as gliding, with `adaptation_glide` and not `glided_sand` |
| The cleft | as the sand pit, with `glided_sand` and not `glided_cleft` |
| Listening | the cleft is crossed too, and not `adaptation_listen` |
| Free play | all of that is done |

"Ready" is `Readiness.of(party, world_state, encounter)` (`src/game/readiness.gd`) with
the `ready_margin` of the encounter; `test_readiness.gd` compares it with real battles.
The line for more friends tells where the nearest one is.

The first one that holds counts, but a calm guardian leads straight to the sluice.
The pool may be left out (**Proposal**). The burrow, the stump, the moss, the shelter,
the pond, what can be moved, the graves, the farms, the three gaps and listening are no part of
the story. The guide names them once the story is over; before that, only to those who have
moved a stone, and then ahead of the pool and all that follows, because it is nearer and
half done (**Proposal**). A line names an act and a place, for somebody who does not
know the game (**Proposal**). It is true whoever is there at the moment, names no level
and no key, has at most 62 letters so that it fits into the satchel, and says nothing of
either decision. `test_story_guide.gd` knows act and place of every step.

**From where one stands** (**Proposal**). At the farms the line at the top speaks only of what
is there: of the steps in `StoryGuide.AT_THE_FARMS`, of Lambcap on the pasture for whoever
looks for a friend, and of the hay instead of the clinic for the tired. About everything else it
is quiet (`StoryGuide.line_at()`), and comes again in the town. Whoever asks, in the satchel or
the pause menu, hears the whole goal everywhere.

`notice.text` in `Main` (`src/ui/notice/notice_line.gd`) shows whatever is put there
for six seconds of play; when it is empty, a changed hint takes its place, and only then
the lines of `notice.add()` that wait, one after the other. News that was
seen for two seconds does not come back after a talk, a hint does (**Proposal**).

**The closing scene** (`src/world/features/closing.gd`) follows once the sluice has
had its say after `water_goes_to` is set: the town, the pool, then the party by
name. It is played once and not saved; whoever quits during it goes on in the open
world (**Proposal**). What the words speak of can be seen while they stand there: Corin
walks in before he speaks at the sluice, the familiar runs along the wet stones (or
drinks), and the view of the pool lies so low that the bank is clear of the text. That view
goes over the lower edge of the world. There the forest goes on for as long as the scene
lasts, with ground, trees and the edge of the Hollow (`WorldScenery.forest_beyond()`).

A new game is one without a save: the familiar feature then plays the opening
scene and sets `familiar_name`. A save without that fact gets the default name.
A test or tool that starts `Main` without a save and wants no opening scene sets
the fact on `main.session.world_state` before adding `Main` to the tree.

**Indoors** (`src/world/interiors/`): `ClinicInside` draws the room and the
sanctuary and knows their walls and furniture; the feature `clinic.gd` runs the
doors, the doctor and the camera. They lie far below the world, at y 2100 to 3500,
out of reach of every feature. `ClinicInside.area_at(place)` tells whether a place
is there. While the player is, `PlayerController.indoor_limits` takes the place of
the world's limits, so ask `world.player.limit_step(from, to)` where the player
may be. `world.place_player` always leads back out into the world.
`DenInside` and the feature `tunnel.gd` do the same for the den under the thicket, at
y 7800 to 8424; `DenInside.has_place(place)` tells whether a place is there. A save made
inside goes on at the stump. `GladeInside` with the feature `shelter.gd` is the same for
Kilnvole's clearing in the thicket, at y 12000 to 12624, but under the sky, so it has the
light of the hour. The trees keep the rain out.
`PondInside` with the feature `pond.gd` is the ice pond, at y 14400 to 15600: the light of the
hour and the rain are the same as in the town, and a save made there goes on in front of it.
`PondWarden` draws what shows of the Mirewarden, the top rows of its own picture, and who
stands on its head. `limit_step` keeps the player on ground and planks, and `pull` moves the
raft and the player along the line. A feature with water sets `is_deep` of the familiar's
feature: where that is true the familiar swims, whoever sent it.

`FenInside` with the feature `fen.gd` is the old graves and the fen, at y 17400 to 18840, with the
light and the rain of the hour; a save made there goes on in front of it. `limit_step` asks
`FenWalk` what bears just now.

**Places stay apart.** The camera must never show two of them at once, so
`tests/test_places_apart.gd` collects them all and fails with both names if two overlap. It
finds them by a rule: a script below `src/world` that counts from its own `ORIGIN`, or has an
`AREA`. Everything that its constants name belongs to it: `SIZE` and each rectangle, such as
`AROUND` or the views of the clinic. So a new place has to name there how far it can be seen.

**Sending the familiar** (`src/world/features/familiar.gd`): a feature calls
`send_to(self, place, pose)` in every step while it wants the familiar there, asks
`is_there(self)`, and lets it go with `call_back(self)`. Only one feature can have it at
a time; `send_to` returns false to the others. `hurry_to(self)` takes it from them first, for
when the player pushes against something heavy and it digs nearby. With `"sniff"` as a fourth argument it
goes slowly and with its nose on the ground. When the player is moved far away at
once, it is called back by itself. How it looks comes only from
`session.familiar.frames()` and `.portrait()`, so a new adaptation is added in
`src/game/familiar.gd` alone: one entry in `Familiar.MARKS`. Its mark is one palette in
`familiar.pxl` with only the colors that change, and one name in `MARKS` of
`scripts/export_familiar.py`, which writes one sheet and one portrait for it with nothing but
the pixels that it changes. `Familiar.frames_of(look)` lays them over the plain sheet when a look
is first needed, and keeps it, so one more mark is two more small pictures and not twice as many looks.
Two marks may not change the same color; the script then stops. Nobody draws a combination by hand.
While a feature has it, `fly(self, place, height, pose)` puts it somewhere in the air, and it is
drawn over whatever stands below; `call_back(self)` brings it down.

**Why the looks are put together at run time.** Each skill used to double the exported pictures.
Measured with the fifth, with Godot 4.7.1 (texture memory after the start, with every skill learned):

| | Web `.pck` | Texture memory |
| --- | --- | --- |
| 16 looks exported, before | 3,311,196 bytes | 14,505 KB |
| 32 looks exported | 3,625,804 bytes | 17,433 KB |
| 32 looks from five marks | 3,099,220 bytes | 12,664 KB |

The eyes and the wings of the ears were added in this way without a further look being exported.
Putting one look together takes about 7 ms, once for each skill that is learned. The sixteen looks that
existed before are the same pixel for pixel.

While a feature has the familiar, `fly(self, place, height, pose)` puts it somewhere in the air, and
it is drawn over whatever stands below; `call_back(self)` brings it down.

**Heavy things** (`src/world/heavy_thing.gd`, `src/world/heavy_feature.gd`): `HeavyThing` holds
the rules without nodes: what it blocks, from which side it can be pushed, and how long two
have leaned on it. `HeavyFeature` sends the familiar there, moves the thing a little while both
lean, and calls `give_way()`. A new one is a feature that extends it: set `thing` in
`_init()` and `beside`, a free place next to it for a game that was closed there (`wakes_at()`), call `begin()` at the end of `setup()`, and answer `is_moved()`. `boulder.gd` runs the
lesson by itself; `dead_tree.gd`, `ditch_stone.gd` and `nurse_log.gd` are the others.

**Gaps** (`src/world/gap_feature.gd`): a feature that extends `GapFeature` says in `_init()` where the
two rods stand, where one steps on and off, how high the familiar flies and what the rod says, and gets
the flight, the line, the way over it and the save from there. `carries(side)` says whether the air
carries now, and `why_not()` what is said if it does not. A `ledge` can only be left on foot, over its lower
edge down to `drop_to`. `bank_gap.gd`, `sand_gap.gd` and `cleft_gap.gd` are the three there are, and
`air_lesson.gd` is the lesson. `RisingAir` (`src/game/rising_air.gd`) has the rules of the wind and the
hours. While a feature moves the player itself, it sets `player.led` to the way they go and
`player.lift` to the height of their feet.

**The farms** (`src/world/features/farms.gd`) are outdoors and part of the world, at
x -5280 to -1440 and y -480 to 1920, west of the town and apart from it. The world's own
limits hold there: whoever is at the farms stays inside them, and `place_player` leaves
such a place as it is. `ExplorationWorld.is_at_farms(place)` tells whether a place is there.
The creatures are ordinary spawns, and `FarmsLayout` says where everything stands. While
the player is elsewhere the scenery is hidden and rests.

Talking and choosing go through one box, `src/ui/dialogue/dialogue_box.gd`:
`await dialogue.say(speaker, lines)` and `await dialogue.choose(question, options)`,
which returns the index of the option. `await dialogue.ask(question, suggestion)`
returns a name of at most 12 letters, never an empty one. It is typed, or written on
the board of letters below (`src/ui/naming/naming_board.gd`) with a gamepad, the
mouse or a finger. The player stands still while the box is open. `say` shows the
portrait of the doctor, the mill keeper, the milliner, Corin Vale and the familiar beside their lines;
`portrait_of(speaker)` knows whose there are.

The party screen (`src/ui/party/party_screen.gd`) opens with P or X, from USE on a
cosmetic in the satchel, at the sanctuary, where a feature sends
`world.sanctuary_requested`, and when somebody in the world has something to wear and sends
`world.outfit_requested(item_id)`. All menus accept with A and go back with B; `project.godot` adds
these to `ui_accept` and `ui_cancel`, which have no gamepad button of their own.
What the familiar has learned stands there as small signs with names, and only the chosen one is
explained. There is room for eight, and upright for nine. A sign is the picture `skill_<id>` in
`art/pxl/ui/skills.pxl`, 12 x 12, in the color of the mark that the skill leaves on the familiar.

`src/ui/naming/naming_box.gd` is a larger box with a portrait, for the familiar and
any creature: `await naming.ask(question, suggestion,
portrait)` returns a name of 1 to 12 letters. The caller adds the box beside the
dialogue box and keeps the player from walking meanwhile.

**Input and prompts.** Everything works with keyboard and mouse, with a gamepad
alone and by touch alone. Code reads the actions of the input map, never a key or
a button:

| Action | Keys | Gamepad | Touch |
| --- | --- | --- | --- |
| `move_up`, `_left`, `_down`, `_right` | W A S D | left stick, cross | ring |
| `interact` | F | A | hand |
| `open_inventory` | Tab, Backspace | Y | bag |
| `open_party` | P | X | paw |
| `pause` | Escape | Start | two bars |
| `ui_accept`, `ui_cancel` | Enter, Escape | A, B | tap, a BACK button |
| `page_previous`, `page_next` | Q, E | LB, RB | tap the page |
| `sort_items` | S | Start | a SORT button |

- No text names a key itself. `Prompts.text(&"interact")` gives `F`, `A` or `HAND`
  for the device used last, and `Prompts.fill("{interact}  CONTINUE")` puts it in
  a text. A `PromptLabel` with `show_prompt(...)` also changes when the player
  picks up another device. Both take other words for a gamepad and for touch:
  `show_prompt("{interact}  CONTINUE", "", "TAP  CONTINUE")`.
- The line at the bottom of the world (`KeyLine`) has a dark plate and names each key until
  the player has used it once in this game; in the end it is gone. It never shows beside
  a box or a screen. The pause menu names all of them (**Proposal**).
- `interact` reaches what is under the player first, and then up to 48 units farther in
  the direction they look. Whoever would answer has a small gold mark overhead
  (`InteractMark`). `world.try_interact()` and the mark ask in the same order, so a
  feature with an `interact(place)` needs a `mark_over(place)` for the same places: a
  point over what answers, or `NOBODY`. A feature that answers only when nothing else
  does, such as the familiar, says so in `answers_last()`. Whoever `answers_first()`, such
  as Corin, is not asked at all while a creature that has come over waits in reach. The mark
  asks in every frame, so a feature that is found in one part of the world only may name that
  in `marks_in`, with all of its reach.
- The player stays 60 units below the upper edge of the world and of the farms, so that
  their head stays in the picture. At the sides they may walk to the edge, where the ways
  out are.
- "There is nothing close enough" goes away as soon as anything opens.
- A key that was already down when a menu, a battle, a talk or a box for a name opened
  does nothing there until it was let go (`HeldKeys`). Whatever opens and stops the
  player gets this by itself, through `world.set_player_input_enabled(false)`; anything
  else calls `HeldKeys.let_go_first()`.
- One press too many chooses nothing: a box for a name and the question whether to give
  food take no confirming key for 0.4 seconds, a menu in a battle none for 0.25 seconds
  after the text.
- A gamepad's buttons are named as printed on the one in use: `CROSS` on a PlayStation
  gamepad, `B` for the same lowest button on a Nintendo one, `L1` and `MENU` on a
  handheld's own controls. `Prompts.gamepad_kind` tells them apart by the numbers of
  the maker or by the name; any other gamepad has A, B, X, Y as in the table. The place
  of a button decides what it does, never its letter (**Proposal**).
- The ring and the four buttons (`src/ui/controls/touch_controls.gd`) show after
  a touch, until a key or button is pressed, and only while the player may walk.
  A screen that covers the world therefore stops the player, and needs buttons of
  its own for touch. The party screen has no way back by touch, so the controls add a
  BACK button to it. A control under which the player stands lets them show through.
- Whatever is touched is at least 44 points of the phone high. `FingerSize.least(control,
  usual)` says how many units that is now, and gives the usual height to everybody who
  does not play by touch. A button in a strap that is lower is a `FingerButton`: it looks
  the same and takes a finger a little above and below as well (**Proposal**).
- On a phone the player may not see what the words are about. A feature calls
  `world._camera.show_too(part of the world)` in every step in which it has to be seen,
  and by touch the view goes aside for it, out from under the controls (**Proposal**).
- `InputGuard` lets go of what is held when the window or browser tab loses the
  focus and when a gamepad is unplugged. Without the focus the whole game stands still
  (`get_tree().paused`), also a talk or a battle, and a walking player comes back into
  the pause menu. The start menu has one too, so that the
  game begins with the prompts of the device used there.

A feature starts a battle through the world and waits for the end:
`await world.battle(opponents, kind)` with an array of `CreatureInstance` and
`BattleState.Kind`. It returns `&"won"`, `&"lost"`, `&"withdrawn"` or
`&"befriended"`. After a loss the player already stands in the clinic, so the
feature only tidies up. Wild encounters go the same way, through
`world.start_encounter(creature)` with the `VisibleCreature`. What a battle leaves
behind (a new friend, EXP, the clinic) is settled in `_settle_battle` in `main.gd`.
A feature that makes a friend without a battle calls
`await world.reward_friendship(friend)` once the friend has joined. That gives the EXP,
saves and shows the summary.

**What a battle looks like.** `ExplorationWorld.battle_place()` says where it begins,
by the place of the player and never by the opponent: `farms` at the farms, `town` up to x = 1096,
`hollow` from x = 1920, `forest` between. Each has its `backdrop_` picture. In the Hollow the
light comes from the familiar, who sits and watches (**Proposal**).
`BattleBackdrop` shows town and forest in the light of the hour, with a few drops in the
rain, the lamp and the windows of the town, and fireflies in dry nights (**Proposal**).
Around the two who battle the ground keeps the brightness of the day and only takes the
color of the hour, so half of the outline of every creature has at least 2.5 to 1 against
what is behind it at every hour; by day it is 2.6. Letters and health lie on frames of
their own that no hour reaches. Time stands still and no rule knows of it.
`tests/test_battle_hours.gd` measures this and plays the same battle at noon and in the
rainy night.
`BattleArt.effect_of(event)` names the effect of an event. A new kind of event needs
one there or a line in `BattleArt.WITHOUT_EFFECT`. Effects keep their own time, so
nobody who holds the confirm key waits for them, and a creature brightens gently at
most twice a second. Antlermoth stands roused and lowers its antlers as soon as its
intent is a guard, so the player sees it before choosing (`BattleActor.STANCES`).
Corin is seen when he sends out his first creature and when the battle ends.

**Poses and weight** (all of this is **Proposal**). Every creature has five poses,
`windup`, `strike`, `hit`, `instinct` and `spent`:

- The .pxl creatures have one key frame each, `assets/gen/poses/<creature>_<pose>.png`,
  listed in `CreatureDefinition.battle_poses`. One frame is enough, because the motion
  between them comes from the screen.
- Ampust and Srmimilghel are never redrawn. `MovedPicture` makes their poses while the
  game runs: it leaves out, repeats and moves whole pixels of the picture, so that it
  squashes, stretches and leans over its feet. No pixel in a pose is new, and the files
  stay as they are. Any creature without key frames gets its poses this way.
- Some stand ready in a loop and have frames between their poses, see [battle-animation.md](battle-animation.md).
- Cosmetics follow the poses, through the points of a key frame or through
  `MovedPicture.moved()`.

**The pace of a battle** is the reader's:

- One press goes on at once, holding the key hurries. A small sign in the corner of the
  lines shows the key, and the first battle of a game says it once.
- What a move does goes on in the line of the move, without the names again
  (`BattleText.is_result()`, `result_of()`): "Pip uses Tomb Dust. It takes 6 HP."
- Whoever presses nothing still sees every line long enough to read it, at 30 letters a
  second from the first word.
- `tests/tools/measure_rounds.gd` measures the seconds for each round.
- When a guardian is seen to hold still, a blow would come back harder. So the marked
  command is then the Instinct, or Switch, and not Techniques.
- The switch menu starts at the creature that is in, which cannot be chosen itself.

`BattleScreen` plays each event with one tween whose steps run side by side. The
motions happen while the line is read, which is why more of them cost no time:

- A strike winds up while its line is read and arrives at the very end, so that the blow
  falls exactly when the next event, the damage, begins. The attacker goes back meanwhile.
- How well a hit works is seen by shape, not by color. At 2x: a wide ring of rays, a stop
  of 0.1 seconds, a long recoil and a small shake of the view. At half: a small arc and
  three falling chips, and hardly any recoil. The effect of the affinity stays in both.
- A friend is called with **a brass tag on a ribbon**, thrown to the place where it is to
  stand. The friend knows its tag and leaps to where it lands. Nobody is kept in
  anything: that would not fit friends who come along because they want to. Wild creatures
  leap out of the wild, and the guardian falls heavily.
- No event may take longer than it did before the poses. `tests/test_battle_weight.gd`
  holds that, and `tests/tools/measure_turns.gd` prints whole turns.
- Each new press of confirm, cancel, the mouse button or a finger skips to the end of the
  present event. Holding it still hurries.

**Shaking and Flashes** is an option of the pause menu (`src/game/settings.gd`). It is not
in the start menu, which has no room for a sixth entry; nobody gets into a battle before
the pause menu can be opened. Off means that the view never shakes, nobody brightens and the
bright middle of a strong hit is left out; poses, recoil and rays stay, so nothing is
lost that a player has to know. Until the player chooses, it follows the system's wish
for less motion, where the system tells. It is kept in `settings.cfg` beside the save and
not in it, because it belongs to the device and not to the story (**Proposal**).

## Map

World size 2880 x 1088. Each feature stays inside its own area. The scenery keeps
these places free and the ways to them open; `tests/test_world_walks.gd` walks to
each of them.

| Area | Place (x, y) | Feature |
| --- | --- | --- |
| Habitats | small animals, plants and patches lie in the areas of others and are not solid; places in `features/habitats.gd` | habitats |
| Way to the farms | 0 to 15, 390 to 600; signpost at 162, 414 | farms |
| The farms | -5280 to -1440, -480 to 1920; places in [farms.md](farms.md) | farms, farm folk, landmarks, old path, herd, nest watch, wild |
| Bread stall | 852, 846; baskets at 822, 876 and 930, 861 | bread stall |
| Clinic door | 634, 800 | clinic; the room and the sanctuary lie below the world |
| Fence by the path; trees in the south | 912, 447; 1250, 1010 | keepsakes to find |
| Start, familiar | 430, 500 | familiar |
| Cold locomotive | 153 to 369, 411 to 549 | familiar |
| The dog's coat | 84, 477, its bowl at 132, 501; its round from 117, 393 to 129, 531; it goes along as far as x = 740, and may live at 750, 540 | tarry |
| Mill and garden | 672 to 864, 81 to 441 | water decision, town side |
| Townspeople by day, lamps | elder 309, 408; child 576, 408; porter 840, 543; their ways home are in `PeopleDay`; lamps at 468, 942 and 777, 936 | water decision, town side |
| Milliner; their finds | 369, 879, the table at 423, 882; 404, 622; 1467, 712; 1860, 264; 2100, 630 | milliner |
| The burrow | 954, 705 | burrow, digging lesson |
| Moss that keeps every step | 1185 to 1305, 885 to 1053 | footprints, tracking lesson |
| Way through the south thicket | 1530, 936 | shelter; the clearing lies below the world |
| Kilnvole's way home | from 1860, 500 south past the pool, and west along the lower path to 1530, 945 | shelter |
| Way to the ice pond | 690 to 756, 1057 to 1088; sign at the end of the fence, 510, 1005 | pond; it lies below the world |
| Way to the old graves | 1695 to 1755, 0 to 51; stone at 1776, 102 | fen; it lies below the world |
| Those who were here before | 828, 303 at the mill, with a bowl at 867, 312, or 1605, 720 in the pool; 84, 555 on the rails; source pixels 1186, 206 of the farms | spirits |
| Old stump | 1335, 288; the way in at 1335, 309 | tunnel; the den lies below the world |
| Buried things | 900, 627; 1128, 339; 1593, 198; 1824, 378; 2250, 768 | buried |
| Path out of town | 1014, 500; beside it at 1014, 603 | rival, west of where the Mossling lives; he stands beside the path once he is beaten |
| The boulder and the glade | 1035, 297, rolling left to 927; the glade 975 to 1185, 54 to 250 | boulder, moving lesson |
| The log across the path | 1056 to 1278, 636 to 666 | nurse log |
| The dead tree | 2280, 930; it falls to 2208 to 2460, 894 to 933; five seedlings north of it at y 828 to 837 | dead tree |
| The stone in the ditch | source pixels 720, 726 of the farms, afterwards 750, 728; below the slag heap | ditch stone |
| Mossling clearing | 1180, 430 | wild |
| Srmimilghel clearing | 1376, 512 | wild |
| Cindervole clearing | 1360, 740 | wild |
| Second Mossling, later | 1130, 770 | wild |
| The old path in Fernwood | 1080 to 1830, 876 to 930; its stone at 993, 858; a skin after rain at 1560, 903; four stones at 1752, 897. The herd comes from 1860, 1236 along y 927 to 948, 1236; the old row walks along y 912 to the stone and leaves to the south | drove, drove herd, old row |
| Gloamoth grove | 1670, 330 | wild, glow lesson |
| Ferns to watch from | 1518 to 1794, 426 to 543 | familiar |
| Pool | 1518 to 1806, 537 to 825 | Brackenewt, water decision, wild side |
| Tracks at the pool | 1824 to 1920, 663 to 735 | water decision, wild side |
| Hollow entrance | 1920, 400 to 620 | dark until the familiar glows; trees close the rest of the edge, x 1920 to 2016 |
| The cleft and its ledge | 2175 to 2544, 0 to 201; rods at 2160, 150 and 2343, 90 | cleft gap; the ledge cannot be reached on foot |
| Guardian | 2450, 512; calmed at 2436, 351, and learning within 210 of it; the kept answer on a stone at 2304, 387 | guardian, listening |
| Trees and roots | 2544 to 2640, gap 400 to 610 | way to the sluice |
| Sluice | 2720, 512 | the decision |

**Ground and scenery** (`src/world/scenery/`): `SceneryLayout` holds only data, the
ground by the corners of its tiles and one line for each thing; `WorldScenery` draws
it. Houses, trees, fences, benches, crates, barrels and signposts are solid at their
base (`WorldScenery.BASES`), for creatures as well. A house is solid so far back that
whoever stands behind it looks out over the roof (**Proposal**). Shrubs and small
plants are soft. In two thickets, north and south, the trees stand too close to get
through (**Proposal**). Nothing solid stands in the home of a creature. A feature that
draws a solid thing uses `WorldScenery.base_of` in its `blocks`.

**The farms west of town** are drawn by `FarmGround` and `FarmScenery` from the data of
`FarmsLayout`, all in the same folder. How they look is in [farmland.md](farmland.md), what
is there in [farms.md](farms.md) (**Proposal**).

Two paths leave the town. The upper one passes the rival and ends at the authored
floor of Fernwood. The lower one passes the clinic and goes around the pool to
the Hollow entrance. A third joins them at x = 1150.

## Art

One source pixel is the same size everywhere in a scene. In the world it is 3 x 3
world units, `ExplorationWorld.PIXEL := 3`, for the ground, buildings, people,
creatures and features alike: no other scale, and positions on whole multiples
of 3 for things that stand still. The player is then 72 units tall and a creature
96. In battle one whole-number scale fits both sides. The two player-authored
sprites have a finer grain; they take the whole-number scale that comes closest
in size to the creatures around them, in battle a whole number of screen pixels. Creatures are drawn looking left; in battle
the player's are mirrored, with what they wear, to face the opponent. (**Proposal**: 3 keeps the present map
and makes people readable at 1280 x 720.)

The authored floor picture of Fernwood is also the owner's. It is drawn unchanged at
its own size, one unit to a pixel, which makes its grain 3 to 4 units. Plants cover its
border.

**Whole pixels in every window** (`src/view/pixel_view.gd`). Everything is laid out for
1280 x 720, and at 1920 x 1080 a plain stretch would make a source pixel 4.5 screen
pixels: some drawn wider than others, and all of them shimmering when the view moves.
So each part takes a whole number of screen pixels that fits the window, and shows a
little more or less around it (`aspect = expand`, no black bars):

| Window | world and interface | one pixel of the battle view |
| --- | --- | --- |
| 390 x 800, 360 x 640 (upright) | 3, 2 (interface 1.5) | 1 |
| 640 x 360 | 2 (interface 1.5) | 1 |
| 1280 x 720, 1280 x 800, 1366 x 768 | 3 | 2 |
| 1600 x 900 | 3 | 2 |
| 1920 x 1080 | 4 | 3 |
| 2560 x 1440 | 6 | 4 |
| 2880 x 1800 | 6 | 4 |

- The interface goes down to the next whole pixel. In a window smaller than its layout
  it stays as large as fits instead, because words come before pixels there; its frames
  are then uneven. From 0.5 to 0.6 of the layout it is 0.5, where letters are whole. The
  window cannot be made smaller than that, 640 x 360 or 360 x 640. A browser's can, and
  there thin letters lose strokes.
- The world has the interface's pixel, so both have one grain. `WorldCamera` sets this
  with its zoom, draws larger where its limits would leave the window unfilled (the
  clinic's room at 1920 x 1080 has 5), and moves by whole screen pixels only. Use it for
  every camera in the world.
- The battle view is laid out in pixels of its own, two to a creature pixel, so it takes
  its own whole number and stands in the middle, with plain dark color around it. Only as
  far as the view shakes the backdrop goes on in its mirror image. Below 2 it goes by
  halves, and only the creatures stay whole.
- The start menu's picture fills the window at the next whole number.

**Upright windows** (**Proposal**). A window that is higher than wide has a layout of its
own, 720 x 1280. A screen calls `Upright.follow(self, _arrange)` and puts one above the
other what stands side by side otherwise; it is called again when the window is turned,
and nothing that was open closes. `BattleLayout` has every place of a battle twice, in a
view of 640 x 360 and one of 360 x 640. A new screen, command or box needs both.
`tests/test_upright.gd` opens every screen upright, and finds what is cut off or covered.

**Pictures use the free room** (**Proposal**), always in whole pixels:

- Upright, the chosen friend, or the familiar, stands large on the paper of the party screen
  and in what it wears (`LargePortrait`). The rows of the party where nobody is are folded
  away for that; at the sanctuary all are there, because a free place can be chosen.
- In the outfit lists the friend stands large in every window. While an accessory has the
  focus, the picture tries it on; nothing is worn before it is chosen.
- Upright, the picture on a page of the journal grows into what the words leave free. When a
  page is too full for the lowest windows, the words stand beside the picture instead.
- Upright, the list of the satchel is only as high as its rows, and the item below it gets
  the rest (`PictureRoom`).

`tests/test_large_pictures.gd` looks at all of them, with one friend to six and with full pages.

Godot's own `scale_mode = integer` was the other choice. It knows only whole multiples of
1280 x 720, so at 1920 x 1080 everything would be a third smaller, with half as much
again of the world on each side, and a smaller window would cut the interface off. A
camera zoom alone would leave the interface and the battle uneven.

Two things in the world stay uneven where its pixel is no multiple of 3: Srmimilghel
and the floor picture of Fernwood, whose grain is finer.

A door is at least 24 source pixels high, so that people fit through it: a house
is 96 x 88 source pixels and covers the same ground as before.

Tiles are 32 x 32,
people and the familiar 24 x 24, creatures 32 x 32, evolved creatures 48 x 48,
the guardian 64 x 64. Palettes are `earthy.pxl` in the world and `battle_ui.pxl`
in battle. `earthy.pxl` has no blue, so `world/water.pxl` adds a few muted water
colors of its own, and `world/farm_ground.pxl` four greens for the meadow. The setting is
about 1900: no robots, no modern electronics. The
Ampust and Srmimilghel sprites are the owner's work and are never redrawn.

**Nothing hides anybody.** What is tall and stands in front of the player or a creature is
see-through for as long as it covers more than a little of them (`SeeThrough`).
`WorldArt.stand()` takes care of that for every picture of 24 source pixels or more.
Whoever must be seen is in the group `SeeThrough.SEEN`. A node whose tall things stay where
they are for good joins `SeeThrough.ROOTED`: then they are looked up by their place and cost
nothing while nobody is near. All others are looked at in every frame.

**In a talk the player hides nobody** (**Proposal**). When a talk begins and the player stands
in front of somebody, they step back by themselves, to the nearest open place where no more
than a tenth of anybody is hidden, still facing them (`MakingRoom`). It is at most 24 source
pixels away, and where there is no such place they go to the best one. People are in the
group `MakingRoom.PEOPLE`, which `WorldArt.person()` puts them in.

**Words in the world lie under nothing.** They are a `WorldWords`, which is told in every step
where it belongs. It stays inside the view and goes the shortest way up, down or aside until
it is clear of the buttons, the line of keys and the notice line, and where there is room also
of people and creatures. Whatever covers a part of the world is in the group `WorldWords.COVERS`. Never draw
words into the world by hand. The automatic player reports words that are covered
(`tests/play/README.md`).

One hand drew it all, so these hold for every new picture in the world:

- Whoever lives, everything that grows as large as a bush, and the locomotive have an
  outline of one pixel in ink, `#172422`: the silhouette moved one pixel up, down, left
  and right, which leaves the corners open. Lights, feelers and glowing cracks may
  touch the edge. Grass, flowers and reeds are too thin for an outline. Buildings,
  furniture and what is made of wood have dark timber instead, `#3d281f` or `#38271f`.
- Light comes from the top left.
- The forest floor is `#396858`. No creature has that color, because it then looks as
  if it had holes; green ones are shaded with `#6f9d55` or `#285f52`.
- A shadow takes its color from the ground: `#173f39` on forest floor and grass,
  `#5a4534` in town, `#38271f` on boards. It has whole source pixels like all the rest.
  Everybody who moves about has a small one, drawn by the game (`WorldArt.cast_shadow`
  for people and the familiar), and nobody has one where no light is.
- Battles have the same ink. A color that is nearly one of the palette is that color.
- What is worn at the neck goes around its wearer. A round creature has its own cut of
  each, `<cosmetic>_<creature>` in `accessories/neckwear_cuts.pxl`; the common one in
  the middle of a round body looks like an open mouth. A new round creature, or a new
  cosmetic for the neck, needs such cuts too. Glasses sit on the eyes, which are somewhere
  else in every creature, so they have a cut for each.
- A cosmetic has to be seen on whoever wears it. The first neckerchief had the green of
  Mossling and is madder red now, a color that no creature has; its ID and its files are
  still called `green_neckerchief`, because saves know it by that (**Proposal**).
- Ampust and Srmimilghel were drawn by the owner on a finer grid, and nothing is painted
  into their pictures. Where a cosmetic sits on them is in `points.json` beside each
  picture, their cuts are in `accessories/hand_drawn_cuts.pxl`, and what lies outside
  `neck_area` is not drawn, so that a scarf ends where the body does. What they wear has
  the pixels of the creatures beside them: 3 in the world, 2 in a battle (**Proposal**).
- No row of a creature is empty between its head and its feet, in any frame.

**Letters and frames.** Every screen takes both from the project's theme,
`src/ui/theme/game_theme.tres`. A script names a look and sets no font, size, color or
frame of its own: `label.theme_type_variation = &"BrassLabel"`, or
`InventoryScreen.make_label(&"BrassLabel")`. Words that stand on the world itself use
`prompt_letters.tres` and `sign_letters.tres` beside it, which have an edge of ink.

The font is Galmuri, a free pixel font (SIL OFL 1.1; `assets/fonts/README.md`). The
battle had Open Sans without smoothing, which was never drawn for so few pixels: its
stems vary and small letters close up. Galmuri is drawn pixel by pixel at several sizes, so
small and large text are one hand, and it has the letters of all European languages for
names. At 24 it is the bold cut: the regular one has strokes of one pixel there too, which
looks thin in the long lines of the dialogue. Pixel Operator (CC0) lacks many of those, among them Ł, Ğ and Ş, and the other
free fonts looked at have one size only or are harder to read in long lines.

- A pixel of a letter is 2 x 2 units, so it is whole at 1280 x 720 and at 640 x 360;
  titles have 4 x 4 or more. Allowed sizes are therefore 16 and 32 or 40 (`galmuri7`),
  20 (`galmuri9`) and 24 (`galmuri11-bold`). The battle's view is shown at 2x and has 10 (`galmuri9`).
  At 1920 x 1080 the interface is drawn at 4/3, so there the strokes of letters are 2 or
  3 screen pixels wide. Letters of 3 units would be half as large again, and no
  screen has the room.
- The editor itself starts without the theme (`theme/custom.editor_hint`), because in a
  fresh checkout it would look for fonts and frames that it has yet to import.
- No capital is lower than those of the smooth letters that were there before.
- On a handheld at 1280 x 800 no letter is lower than 9 screen pixels, small ones such
  as `a` and `x` included. `tests/test_handheld.gd` measures every screen.
- The font has no letters outside Latin, Greek and Cyrillic; others show as a box.
- `tests/test_lettering.gd` reads the texts from the scripts and data and measures them
  where they are shown. A line of dialogue may fill four rows beside a portrait.

Each art set is one `.pxl` file and one marked block in `pxl.toml`. Add images
only under your own mark, so that sets can be made at the same time.

## Sound

`scripts/make_sounds.py` makes every file in `assets/sound/` from a few notes and
filtered noise, the same bytes on every run. Nothing is recorded or downloaded, and
CI compares the files with the script (`tests/test_sounds.py`), which also fails for any
other audio file in the repository. The tone is 1900:
wood, brass, reeds, water, leaves; soft and short, nothing electronic or shrill.

- **Nothing is told by sound alone.** Whatever is heard is also written or seen.
- **Calls:** `voice` in the creature's data. An evolved creature has the call of its
  first form two pitches (whole tones) lower, a third longer, and with the same call an
  octave below for a body (**Proposal**). It calls when it enters a battle, when it
  notices the player in the world, in the sanctuary, and after evolving.
- **Strikes:** `strike` in the affinity's data. Ghost and Mystic share one, as do Bug
  and Poison, and Beast and Dragon; the other eight have their own (**Proposal**).
- **Battle events:** `BattleSound.of(event, creature)`. A new kind of event needs a
  sound there or a line in `BattleSound.WITHOUT_SOUND`.
- **Places:** `src/world/features/hearing.gd` decides from the place in view and the
  facts, and hears steps, creatures and great moments, so no other feature has to know
  of it. Town and pool each have three loops of ten seconds:

| Where | Before the decision | Water to the town | Water to the pool |
| --- | --- | --- | --- |
| Town | `town`: wind, somebody hammers | `town_water`: brook and mill wheel | `town_still`: more wind, a loose shutter |
| Pool | `pool_low`: a slow drip; cleared, `pool_full` | `pool_dry`: dry reeds, cracking mud | `pool_full`: water, bubbles, croaks |

  Fernwood and the sanctuary share one, and the Hollow, the clinic and the farms
  (`farmland`: open wind, a lark) have their own. The first steps at the farms and each
  landmark there are heard as `world/landmark`, and the herd, when it is watched and when
  its way is decided, as `world/herd`. The nose that finds a track is `world/sniff`, and
  whoever goes through the bushes to Kilnvole hears `world/leaves`.
  At the ice pond the full pool is heard, planks sound like the clinic's floor, and whoever
  goes into the water is heard as `world/snag`, a little higher.
  The familiar's skills share `battle/friend`, because each of them means the same; only the
  glow has its own, and to see who was here before is that glow, a little lower. At the old
  graves it is the slow drip of the choked pool.
  One place fades out while the next fades in, for 1.5 seconds.
- **With closed eyes** (all of it **Proposal**): what the newer pieces of the world want the
  player to know has a sound of its own in `world/`. What comes or bears rises, and what goes
  or lets go sinks, so that the two are not taken for each other
  ([all of them, and what was heard before](../../design/verification/new-sounds/README.md)):

| What | Sounds |
| --- | --- |
| The dog | `dog_bark` when it gets up to come along; `dog_sniff` when it has its nose under something beside the player, or smells at their hand; `dog_sigh` when it lies down for the night. When it notices somebody it has its call |
| Those who once were | `spirit_comes` and `spirit_goes`, each time |
| The fen | `moss_bears` when the moss comes up, `moss_sinks` when it goes under; `stone_laid` for the seventh stone |
| Heavy things | `push_moves` for the boulder and the stone in the ditch, `tree_falls`, `log_breaks`. `push_holds` once for each push that moves nothing, after half a second: nobody helps, or it is the wrong side or the wrong moment. While both lean in time nothing is heard until it gives |
| The very old ones | in the lesson `crown_down` for "stand still" and `crown_up` for "your turn"; `old_asks` whenever one waits for a picture, `old_answers` when it has understood the answer, the year or the row. After any other picture it asks again |
| The old row | `row_comes` when they set out behind the player. When the last one falls too far behind, Drovewyrm calls |
| Gaps | `glide_carries` or `glide_drops` when the familiar jumps, in its lesson as well, and `line_holds` when the player steps on the line |

- **Rain and night** lie over the place, each as loud as the clock says (`heard_in()` in
  `hearing.gd`, all of it **Proposal**): `rain_light`, and `rain_strong` on top of it while
  it pours; `drops` from the leaves of Fernwood, the pool and the lane until the puddles
  are dry; `night_town` and `night_fernwood` with crickets, and an owl in the forest. Birds
  and people are silent meanwhile, water and a loose shutter are not. In the clinic and
  in the Hollow the rain is a fifth as loud, and the night is not heard.
- **Evening and morning** come with a short sound each, `world/evening` and
  `world/morning`. Like the places, all of this goes down behind a voice, follows the
  volume of the places, and can be replaced by a sound pack.
- **Music:** one melody in the start menu and one in the closing scene, each played once
  (**Proposal**). The world and battles have none.
- **Menus:** every button confirms, and moving between buttons is heard, without any
  code of the menu: `Sound` listens to the tree and to the focus.
- **Volume:** *Sound* in the start and pause menus opens a page for sounds, places and
  music, six steps each, and all off. With a voice in the game it has a fourth volume.
  It is kept in `user://sound.json`, apart from the save, so it holds for every game
  (**Proposal**). The choice of the full screen is kept the same way, in
  `user://screen.json`. Before the first choice the game has a window, but fills a
  screen that is hardly larger than one, such as a handheld's (**Proposal**). A browser
  always begins with the page, and one that has no full screen to give, such as Safari on
  an iPhone, gets no line for it in the menus.
- **In a browser** nothing sounds before the first key, click or touch.

```gdscript
Sound.play(&"battle/heal")          # a file in assets/sound/, by its name
Sound.play_stream(creature.voice)   # one that content names
Sound.stay_in(&"fernwood")          # the place that is heard; &"" for none
Sound.stay_among({&"fernwood": 1.0, &"rain_light": 0.4})  # several, each with its loudness
Sound.play_far(&"world/evening")    # once, as loud as the places are set
Sound.play_music(&"ending")         # &"" lets it fade
Sound.speak(&"narration/guide/pool")  # a line of Narration; &"" ends the one before
```

A new sound is a function and a line in `SOUNDS` in the script, then
`python3 scripts/make_sounds.py`.

### How much room sounds have

- **Two kinds of files.** Short sounds are `.wav`. Places and music are long, and are kept
  as `.tres`: the script packs them (QOA) into the same bytes that Godot's import makes of
  a `.wav`, a fifth of the size, or a quarter as text. The game plays the same samples
  either way. `Sound.path_of(name)` knows the ending, so code only names the sound. What is
  longer than about 2.4 seconds belongs in `PACKED`, in the script and in `Sound`.
- **The end of a loop:** Godot 4.7 plays one sample from behind it, and in a packed sound
  that is a wrong one, which clicks. So the script puts the first sample there once more.
  `tests/test_sound.gd` listens to the seam as the engine plays it. A loop therefore has to
  be among `PACKED`.
- **The limit** is 6.2 MB for all files in `assets/sound/` (`tests/test_sounds.py`). It is for
  the repository, which keeps every version of every file for ever. A short sound is about
  24 kB there, a place 65 kB.
- **The game file** holds every sound packed, so there a short sound costs about 5 kB and a
  place 49 kB, whichever file it comes from.
- **No lower rate for the places.** They have rustling up to their highest pitch. At 8000
  instead of 12000 samples a second, what lies around 8000 Hz gets 26 dB weaker as the
  engine plays it ([what was measured](../../design/verification/sound-room/README.md)).
- **With a new Godot,** `tests/test_sound.gd` asks the engine whether it still packs in
  this way.
- **In the memory of a browser** a sound is not packed: 0.4 MB for each second, and Godot 4.7
  keeps it until the page is closed. So `Sound` lets go of a line, a place and a piece of
  music when it is over (`BrowserSound`), and keeps only the short sounds. Whoever adds
  another player for something long has to end it with `_end()`.

### A sound pack

The game is complete with its own sounds. A pack may take their place, name by name, and
is the only thing that can speak. It is never in this repository.

- **What it is:** a folder with the names of `assets/sound/`, such as
  `calls/mossling.ogg` or `places/fernwood.mp3`, and `narration/...` for spoken lines;
  `.ogg`, `.mp3` or `.wav`. Or a `.pck` file that holds this folder as `res://sound_pack/`.
- **What it lacks** is heard as before. So is what is damaged, and a damaged line is
  silent. `list.json` in the pack has the length and fingerprint of every file, so that a
  file which was cut off is noticed.
- **Building with it:** `NOKOMON_SOUND_PACK=/a/folder scripts/build_game.sh web linux`
  puts the files into the game file as they are. A name that the game does not know, or a
  file that is no sound, stops the build.
- **Trying it:** the same variable, naming a folder or a `.pck`, works for the running
  game too. A finished desktop game also looks for `sound_pack/` and `sound_pack.pck`
  beside itself (**Proposal**).
- **In the repository** is only `scripts/sound_pack.json`: names, lengths and fingerprints
  of the pack that was chosen. It is empty, because none is chosen yet. The build says how
  many files differ from it.

```sh
godot --headless --path . --script res://scripts/sound_pack.gd -- list /a/folder
godot --headless --path . --script res://scripts/sound_pack.gd -- lines docs/design/narration.md
```

### The voice of the story

One storyteller speaks lines that are on the screen anyway: the opening, the guide's
hints, the first sight of the pool, the dark Hollow, the roots and the guardian, the
sluice and the closing scene. `Narration` names them and takes the words from where the
game shows them; [`narration.md`](narration.md) lists them for whoever records them.

- **Silent** stay lines with the name that the player gave the familiar, and what people
  say, such as Corin at the sluice (**Proposal**).
- Moving on ends the voice. In the world, where the guide's hint is spoken while the
  player walks, the interact key, button or hand does when nothing else wants it.
- A new line ends the one before, recorded or not. So does whatever covers the hint, like
  the pause menu, and the window losing the focus. No line is spoken twice in a row.
- A line begins a quarter of a second after its words, so whoever taps on quickly hears no
  scraps. One that is cut short fades for a tenth of a second first, because a browser ends
  a sound within one sample, which clicks. Two lines never sound at once (**Proposal**).
- Behind another tab, or on a locked phone, a browser stops the game but not its sounds. So
  the page tells `Sound` when it is hidden, and all of it is silent until the player is back.
- A hint stays on the screen for as long as it is spoken.
- Places and music go down to a third meanwhile, and calls, steps and all other sounds to
  half, because a call is as loud as the voice (**Proposal**).

`tools/sound/` asks a service for samples to compare with these sounds. It is run by
hand, and nothing that it made is in the repository. `tools/sound/new_pieces.json` is a plan
for it: the sounds of the newer pieces, each with its name, its length in the game and one
sentence of what is heard. A pack replaces them by these names, like all others. When a line gets other words, its
recording in a pack still says the old ones and has to be made again.

## Proof

`tests/test_random_walk.gd` plays with random inputs and looks for engine errors, a held
player and saves that do not load again. For a longer look:
`godot --headless --path . --fixed-fps 60 --script res://tests/tools/random_walker.gd -- SEED INPUTS`.

A rule needs a test in `tests/`. A mechanic also needs a picture or recording
from the running game in `design/verification/<name>/`. Tests never use a
player's real save.
