# Creatures of the farmland

Everything here is a **Proposal**. The vision asks for creatures of every affinity;
until now nobody was Electric, Fungus or, as its first affinity, Air. Numbers are in
`src/data/`, and `test_move_balance.gd` and `test_encounter_balance.gd` hold them.

| Creature | Affinity | Lives | Behavior | How it is befriended |
| --- | --- | --- | --- | --- |
| Sparchin, from level 8 Levinback | Electric | hedge and railway | wary | tire it, then food |
| Lambcap, from level 7 Ringram | Fungus | pasture | curious | food |
| Galewit | Air | plough | leads the player from its nest | stand still by the nest, never food |

## Who they are

- **Sparchin** is an urchin, the old word for a hedgehog. Dry barley charges its quills;
  at night it lies on the cold rails, and the iron takes the sparks. So the railway,
  which took ground from the old paths, is of use to somebody.
- **Levinback** (levin is an old word for lightning) stands on the embankment before a
  storm and draws the lightning away from the barns. The farms owe it more than they know.
- **Lambcap** carries a cap between its ears and puffballs for a fleece. Fairy rings come
  up where it has grazed, and shepherds count one too many at dusk.
- **Ringram** has two shelves of bracket fungus for horns, one more ring each autumn.
- **Galewit** nests on the bare plough like a peewit and trails a wing that is quite
  sound. Its young have flown, so nobody is left behind when it comes along.

All five are living beings of 1900: no machine, no wire. The sparks are static.

## Why a bird of the Air

Electric is strong against Air and Dragon only, so without Galewit the new affinity
would have nobody to be strong against. Air had only moves of others so far.

## What is new in battle

- **Soaked** makes Electric techniques hit half as hard again. The rule was there, but
  nobody had such a technique. Now the damage event names the status that made a blow
  worse (`weakness`), the battle says "Being Soaked makes it worse.", and an opponent
  counts it when it chooses. Brackenewt soaks, then Sparchin strikes.
- **Oiled Fleece:** Lambcap and Ringram are never Soaked. **Storm Coat:** Electric
  techniques hit harder when little health is left. **Light Feet:** Galewit takes half
  the damage from Earth.
- **Broken Wing** is the first Instinct that lowers two statistics of the opponent.

## Watching Galewit

`DecoyBehavior` has the rules. Whoever comes within 330 of the nest is led away from it,
always some steps ahead; it is a little slower than the player, so it can be caught up
with and battled. While the player stands still it walks back, settles, and after 6
seconds of stillness joins. A step begins it again, and so does standing on the nest.
There is no limit to the tries.

## The lane, for the time being

The farms are not built yet. Until then the creatures live in a lane west of Brassleaf
(`west_lane.gd`): walk out of the town along the path or the rails. Like the clinic's
rooms it is drawn far below the world, at `ExplorationWorld.LANE_CORNER`. Battles there
are in the open, a game saved there goes on at the edge of the town, and a gate that is
tied shut stands where the way to the farms will be. When the farms come, move the three
spawns and `NEST` there and delete the lane.

The satchel names the creatures of the lane after those on the way through Fernwood, so
that nobody who follows the story is sent off to the side.
