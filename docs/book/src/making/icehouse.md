# The icehouse and Frazel

The first creature of Ice, and the place where it lives. All of this is a **Proposal**.
What the engine does with it is in [Creatures in the world](wild-creatures.md); pictures are in
[`design/verification/icehouse/`](../../../../design/verification/icehouse/README.md).

## The place

At the south edge of Brassleaf, below the clinic: a mound under turf, half in the earth,
with a front of stone and a thick door. The ice was cut on the pond in February and lies
in sawdust. One room, entered like the den: walking up to the door or the interact key.
A saved game goes on in front of the door, as with the clinic and the den.

It is open from the first minute, belongs to no step of the story, and no hint names it.
Whoever sees the door may be curious.

## Who Frazel is

*Frazil* is the first ice of a river: needles that float in water too quick to freeze. A
**Frazel** is a stoat that hunts fish under the ice.

- **Why Ice:** the needles stay in its coat. They draw the warmth out of whatever it lies
  on, which keeps it cool on a long hunt, and so where it sleeps nothing melts. Warmth makes
  it faint. It is an animal with a winter coat, not a thing made of ice.
- **How it came here:** it lay asleep in the pond when the ice was cut, and came in with a
  block. It is the coldest place for a day's walk, so it stayed.
- **Silhouette:** a tall thin post with a black tip at its tail. Everybody else is round,
  broad or winged. In a strike it is as long as it was tall.
- **Trait, Rime Coat:** water freezes before it gets through, so Water techniques do half
  the damage. **Instinct, Black Ice:** it breathes along the ground; whoever slips stands
  open. Lowers speed and defense by one stage each. From level 11 also **Breathing Hole:** it goes
  under the ice, so a blow does half, and its next technique comes before anything else.
- **Techniques:** Needle Coat, Hoar Bite (lowers speed) and Under the Ice (Water), and from
  level 7 Ice Drift, strong and slow. The vision makes Ice strong against seven affinities,
  so its own numbers stay modest, and its defense is low.
- It grows into nobody yet, and takes no food.

## The meeting

Never a battle: it cannot be touched. It joins whoever understands what it runs from.
The words below the player say what it *does*. They never say why, nor what to do.

| What the player sees | What is behind it |
| --- | --- |
| By day it lies flat, and water runs out of its coat, however long one stands still | The door is open, and warm air comes in. The day on the floor shows how far |
| With the door shut it lifts its head and shakes itself | The interact key at the door shuts it. The player is never locked in: pushing against it opens it |
| A step near it, and it is in the farthest cold corner | The player is warm, too, and quick |
| To somebody who stands still it comes over, sits up and waits three seconds | Then it joins, with EXP as at the pool |
| It stops at the edge of the familiar's light, and shrinks back when that comes nearer | Only for a familiar that glows. In the heap of sawdust nobody feels its light: it digs in when asked, and comes out when called or when the player leaves |

A new game has no glow yet, so then it is only the door and patience. The light makes it
harder for somebody who comes later and knows more. Every attempt can be repeated at once.

**The hours and the rain:** at night the air outside is as cold as in here, so the door may
stand open. In the rain by day the warm air reaches half as far: it stands up, and comes to
whoever waits farther in than that. The keeper has noticed the nights and tells of them.

## The keeper, and the price

The ice keeper likes it and worries: with it nobody dares to fetch ice, without it the ice
melts. When it goes along, both come true. The upper layers are gone, there is a puddle, and
the edges are round. The sledge outside is loaded, because people come again. The ice will
last until the pears are in, and not longer.

## Data and code

`src/world/features/icehouse.gd` is the feature, `src/world/interiors/icehouse_inside.gd`
the room, below the den at (900, 9900). `src/world/behavior/cold_behavior.gd` is general: it
knows warm places, corners and a still player, and nothing of doors or light. The spawn has
`roams = false`, so the feature gives it those rules, and hints and practice leave it out.
Facts of the world: `icehouse_found` and `befriended_frazel`. No battle code was added.
