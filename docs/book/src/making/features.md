# Features of the world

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
says from the clock and the answer where the herd is. Why it is so: [The fields or the old path](old-path.md).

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
func mark_over(player_position: Vector2) -> Vector2 # the mark over whoever answers there, or NOBODY
func answerer(player_position: Vector2) -> StringName # which one of the feature answers there; empty: the feature
func is_busy() -> bool                  # true while it keeps every press that nobody with a mark takes
func blocks(position_value: Vector2) -> bool      # true where the player may not walk now
func wakes_at(place: Vector2) -> Vector2          # a free place, if a game was closed where this stands now; the world itself then leads out of anything solid
```

`interact` answers at once, so a feature that talks does it in a second function.
Only whoever has the mark gets the interact key, the nearest of all, features and
creatures alike ([Screens, input and prompts](screens.md)). The player slides along a
blocked place, and may always walk out of one they already stand in.

## Places, the familiar, heavy things and gaps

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

## What a decision leaves with the familiar

Since each decision the familiar has one habit, for good (`src/game/familiar_habits.gd`,
`src/world/features/habits.gd`). While the player rests near the place for three seconds it goes there by itself,
without hurry, and it comes along when they walk on. All of it is a **Proposal**.

| Answer | What it does |
| --- | --- |
| The water to the town | drinks from the new stream under the mill wheel |
| The water to the pool | lies on the bank of the full pool |
| The path is open | from dusk on it waits where the gate was and looks at the arch |
| Led around | from dusk on it sits by the last cloth and looks along the stakes |
| A lane | goes along the stakes of the lane, from one end to the other and back |

Nothing hangs on it, no hint speaks of it, and only a greeting says what it does there. It goes by
`stroll_to()`, which gives way: any feature that calls `send_to()` or `hurry_to()` has the familiar at once.

**Three people wonder about it** (`src/game/wondering.gd`): the elder is afraid, the child is
curious, and the porter has seen one like it before and does not say where. Each says so once when it
has learned three things, and once more when it has learned all eight, after what they
would say anyway. Nobody knows an answer, so its origin stays open.

## Starting a battle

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
