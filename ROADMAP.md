# Where Nokomon is going

Last updated 2026-12-24. Dates are targets, and they will move.

It is about 1900. Railways, mills and farms spread over the old paths of the
creatures. You explore, make friends by understanding who lives there, and travel with
a familiar that learns as you go. Your decisions change both the towns and the wild, and
none of them is free. The whole idea is in [VISION.md](VISION.md).

<p align="center">
  <picture>
    <source media="(max-width: 640px)" srcset="docs/assets/roadmap/timeline-narrow.svg">
    <img src="docs/assets/roadmap/timeline.svg" width="1200" alt="Animated timeline, December 2026 to May 2027, drawn with the game's own pixel art. The player and the familiar walk along a path from month to month. Now, December, in front of the clinic in Brassleaf beside Srmimilghel: prompts for touch and gamepad, one lettering everywhere, sound, cosmetics for Ampust and Srmimilghel, healing between battles, and friends made by observing. Next, January and February, past a mill, garden beds and old tracks into a rainy night with a lamp and a Gloamoth: the old migration route through the farms. Later, March to May, past a signpost, trees and a Mossbarrow to a house further on: the choice between the farms and the migration route, what that choice changes, more for the familiar to learn, and more settlements and regions.">
  </picture>
</p>

The order inside a part is open. The pictures along the path show art that is already in
the game, not what the new places will look like.

## Already here

The first story can be played from beginning to end, on the desktop and in the browser.
There is no download yet; [build it yourself](README.md#build-the-game). Nobody has run
the Windows build so far. All of these pictures come from the running game.

**A town and a forest.** Walk through Brassleaf and Fernwood, talk to people, and have
your party healed at the clinic for free.

<img src="design/verification/play-through/web/town_before.png" width="560" alt="Brassleaf from above: three houses with lit windows, a mill, a cold locomotive on its rails, the clinic, and townspeople on the path beside a forest.">

**Days, nights and rain.** The light changes while you walk, lamps come on, and showers
leave puddles. Some creatures sleep at night, others come only then or in the rain.

<img src="design/verification/time-and-weather/fernwood-night-rain.png" width="560" alt="Fernwood on a rainy night, in blue light: puddles on the path, rain falling, and creatures asleep.">

**Friends without a battle.** Brackenewt trusts you once you have cleared its pool. A
curious Mossling eats out of your hand. Others come closer, run away or stalk you, each
in its own way.

<img src="design/verification/play-through/web/pool_before-choked.png" width="560" alt="The player and the familiar stand below a forest pool choked with logs and branches. Brackenewt hides in its reeds.">

**The farms.** Walk west out of Brassleaf, past barley, a windmill and an orchard. Hear what
the people there say about the old path under their field, look into the corners nobody
shows you, and sleep in the hay for free.

<img src="design/verification/farms/1-arrival.png" width="560" alt="The road into the farms: a barn, a cart with hay and a haystack beside a wide road. A farmhand with a hay fork stands by the yard, and the player has just come in from the right.">

**Creatures of the fields.** Sparchin, Lambcap and Galewit live there, the first Electric
and Fungus creatures and the first bird. Two of them evolve, and one cares nothing for food.

<img src="design/verification/farm-creatures/4-leads-away.png" width="560" alt="Galewit on the ploughed field trails a wing and leads the player away from its nest.">

**Battles you can read.** You take turns, and you see what kind of move the opponent is
about to make. Every creature winds up, strikes and is hit in its own way, and you see
how well a hit works. Healing comes from your creatures, never from a potion.

<img src="design/verification/play-through/web/mossling-battle-mossling.png" width="560" alt="A battle at the edge of town: Ampust against a wild Mossling. A sign over Mossling shows that it is about to strike. Below are the commands Techniques, Instinct, Switch, Offer Food and Withdraw.">

**A party of your own.** Up to six friends with names, levels, moves and outfits. Some
of them evolve.

<img src="design/verification/play-through/web/full_party.png" width="560" alt="The party screen with six friends, among them Tuffet the Mossbarrow, Ampust and Srmimilghel, each with level, health and experience.">

**A familiar that learns.** Watch a Gloamoth quietly, and your familiar begins to glow.
Only then can you enter the dark Hollow.

<img src="design/verification/play-through/web/hollow.png" width="560" alt="The glowing familiar lights a circle of forest floor in the dark Hollow. Antlermoth, the guardian, waits at its edge.">

**And learns again.** Help a Cindervole back into its burrow, and your familiar learns to
dig. From then on it finds what lies buried near your path, and it knows of a way under
an old stump.

<img src="design/verification/burrow/5-digging-along.png" width="560" alt="The familiar and a Cindervole dig side by side at a burrow in the meadow. Earth flies, and the two stones that had shut the burrow lie beside it.">

**A field journal.** It fills with whom you saw, watched, battled and befriended, and
with what you decided. Creatures that you have not met are only an outline.

<img src="design/verification/journal/half-1-full-page.png" width="560" alt="The open field journal at the page of Mossling: its picture with a pressed leaf, where it was met and its name on the left, and how it lives, what hurts it and what it grows into on the right.">

**A choice with a price.** The spring can fill the mill stream or the pool, not both.
Here the town got the water, and the pool is dry.

<img src="design/verification/play-through/web/pool_after.png" width="560" alt="The same pool after the water went to the town: cracked, dry ground without Brackenewt.">

More pictures, step by step, are in [the play-through](design/verification/play-through/report.md).

## Now: December 2026

| Area | What you will notice | More |
| --- | --- | --- |
| Prompts | Hints for the gamepad or the touch screen you are using. Today they list keys and gamepad buttons side by side, and nothing for touch. | [screens](src/ui) |
| Lettering | The same letters everywhere. Today battles have their own. | [code](src/battle/battle_art.gd) |
| Sound | The first sounds. Today the game is silent. | [gaps](design/verification/rules/README.md#missing) |
| Outfits | Ampust and Srmimilghel can wear cosmetics, too. Their own pictures stay as they are. | [vision](VISION.md#customization) |
| Healing | Friends who can heal are of use between battles as well. | [vision](VISION.md#recovery-and-endurance) |
| Friends | Some creatures become friends because you watched them well. | [vision](VISION.md#exploration) |

## Next: January and February 2027

| Area | What you will notice | More |
| --- | --- | --- |
| Old path | An old migration route runs through the farms. A field and the railway cut it off today; next it becomes part of a story. | [the place](docs/design/farms.md) |

## Later: March to May 2027

| Area | What you will notice | More |
| --- | --- | --- |
| Choice | A second big choice, between the farms and the migration route. | [vision](VISION.md#choices-carry-visible-consequences) |
| Results | You see the result in the places, the paths and the creatures. | [vision](VISION.md#narrative-foundation) |
| Familiar | More to learn after glowing and digging. The vision names swimming, gliding, tracking and talking with ancient creatures, among others. Which comes first is open. | [vision](VISION.md#the-familiar) |
| World | More settlements and regions, joined to the ones you know. | [vision](VISION.md#exploration) |

## Open questions

- **Does the first story feel right to somebody who plays it by hand?** So far a program
  has played it from beginning to end, and the times and the difficulty are
  [worked out by simulation](design/verification/pace/README.md). If you play it, please
  [tell us how it went](https://github.com/scbrown/nokomon/issues).
- The vision keeps [a list of its own](VISION.md#open-design-questions), for example
  where the familiar comes from.
