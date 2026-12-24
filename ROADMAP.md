# Where Nokomon is going

Last updated 2026-12-24. Dates are targets, and they will move.

It is about 1900. Railways, mills and farms spread over the old paths of the
creatures. You explore, make friends by understanding who lives there, and travel with
a familiar that learns as you go. Your decisions change both the towns and the wild, and
none of them is free. The whole idea is in [VISION.md](VISION.md).

<p align="center">
  <picture>
    <source media="(max-width: 767px)" srcset="docs/assets/roadmap/timeline-narrow.svg">
    <img src="docs/assets/roadmap/timeline.svg" width="1200" alt="Animated timeline, December 2026 to May 2027, drawn with the game's own pixel art. The player and the familiar walk along a path from month to month. Now, December, in front of the clinic in Brassleaf beside Srmimilghel: prompts for touch and gamepad, one lettering everywhere, sound, cosmetics for Ampust and Srmimilghel, healing between battles, and friends made by observing. Next, January and February, past a mill, garden beds and old tracks into a rainy night with a lamp and a Gloamoth: farmland with an old migration route, the first Electric and Fungus creatures, a familiar that learns to dig, day, night and rain, a field journal, and more poses and weight in battle. Later, March to May, past a signpost, trees and a Mossbarrow to a house further on: the choice between the farms and the migration route, what that choice changes, more for the familiar to learn, and more settlements and regions.">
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
**Friends without a battle.** Brackenewt trusts you once you have cleared its pool.
Others come closer, run away or stalk you, each in its own way.

<img src="design/verification/play-through/web/town_before.png" width="400" alt="Brassleaf from above: three houses with lit windows, a mill, a cold locomotive on its rails, the clinic, and townspeople on the path beside a forest.">
<img src="design/verification/play-through/web/pool_before-choked.png" width="400" alt="The player and the familiar stand below a forest pool choked with logs and branches. Brackenewt hides in its reeds.">

**Battles you can read.** You take turns, and you see what kind of move the opponent is
about to make. Healing comes from your creatures, never from a potion.
**A party of your own.** Up to six friends with names, levels, moves and outfits. Some
of them evolve.

<img src="design/verification/play-through/web/mossling-battle-mossling.png" width="400" alt="A battle at the edge of town: Ampust against a wild Mossling. A sign over Mossling shows that it is about to strike. Below are the commands Techniques, Instinct, Switch, Offer Food and Withdraw.">
<img src="design/verification/play-through/web/full_party.png" width="400" alt="The party screen with six friends, among them Tuffet the Mossbarrow, Ampust and Srmimilghel, each with level, health and experience.">

**A familiar that learns.** Watch a Gloamoth quietly, and your familiar begins to glow.
Only then can you enter the dark Hollow.
**A choice with a price.** The spring can fill the mill stream or the pool, not both.
Here the town got the water, and the pool is dry.

<img src="design/verification/play-through/web/hollow.png" width="400" alt="The glowing familiar lights a circle of forest floor in the dark Hollow. Antlermoth, the guardian, waits at its edge.">
<img src="design/verification/play-through/web/pool_after.png" width="400" alt="The same pool after the water went to the town: cracked, dry ground without Brackenewt.">

More pictures, step by step, are in [the play-through](design/verification/play-through/report.md).

## Now: December 2026

| Area | What you will notice | More |
| --- | --- | --- |
| Prompts | Hints for the gamepad or the touch screen you are using. Today they list keys and gamepad buttons side by side, and nothing for touch. | [vision](VISION.md#inventory-interface), [screens](src/ui) |
| Lettering | The same letters in battles, menus and conversations. Today battles have their own. | [battle art](src/battle/battle_art.gd) |
| Sound | The first sounds. Today the game is silent. | [what is missing](design/verification/rules/README.md#missing) |
| Outfits | Ampust and Srmimilghel can wear cosmetics, too. Their own pictures stay as they are. | [vision](VISION.md#customization), [attachment points](README.md#attachment-points-for-cosmetics) |
| Healing | Friends who can heal are of use between battles as well. | [vision](VISION.md#recovery-and-endurance) |
| New friends | Some creatures become friends because you watched them well. | [vision](VISION.md#exploration), [conditions](src/data/recruitment) |

## Next: January and February 2027

| Area | What you will notice | More |
| --- | --- | --- |
| Farmland | A new place west of town, with an old migration route running through it. | [vision](VISION.md#choices-carry-visible-consequences) |
| Creatures | New ones to meet, Electric and Fungus first. Nobody in the game has these affinities yet. | [affinities](VISION.md#creatures-and-affinities) |
| Familiar | It learns to dig: into tunnels, and for what lies buried. | [vision](VISION.md#the-familiar) |
| Day and weather | Day, night and rain. Creatures behave to match. | [vision](VISION.md#exploration) |
| Field journal | A journal that you can open and read. Today it is only an item in the satchel. | [the item](src/data/items/field_journal.tres) |
| Battles | More poses, and hits with more weight. | [how battles look now](design/verification/battle-look) |

## Later: March to May 2027

| Area | What you will notice | More |
| --- | --- | --- |
| The farms or the route | A second big choice, between the farms and the migration route. | [vision](VISION.md#choices-carry-visible-consequences) |
| What it changes | You see the result in the places, the paths and the creatures. | [vision](VISION.md#narrative-foundation) |
| Familiar | More to learn. The vision names swimming, gliding, tracking and talking with ancient creatures, among others. Which comes first is open. | [vision](VISION.md#the-familiar) |
| World | More settlements and regions, joined to the ones you know. | [vision](VISION.md#exploration) |

## Open questions

- **Does the first story feel right to somebody who plays it by hand?** So far a program
  has played it from beginning to end, and the times and the difficulty are
  [worked out by simulation](design/verification/pace/README.md). If you play it, please
  [tell us how it went](https://github.com/scbrown/nokomon/issues).
- The vision keeps [a list of its own](VISION.md#open-design-questions), for example
  where the familiar comes from.
