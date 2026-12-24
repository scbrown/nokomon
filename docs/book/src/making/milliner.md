# The milliner of Brassleaf

Something to do with what one finds: a person in the town who makes things to wear from it.
All of this is a **Proposal**. Pictures are in
[`design/verification/milliner/`](../../../../design/verification/milliner/README.md).

## Who it is, and why here

About 1900 the trains brought summer visitors, and visitors wanted hats. The milliner trimmed
them, with ribbon and wax flowers and, because that was the fashion, with whole birds. One
spring the reeds were quiet. The milliner stopped, a little before the last train did, and
stayed. Now there is a table in front of the red house, with a wooden head on it, and hands
that want work.

So everything here is made from what somebody has let go: thrown away, left behind or shed.
That is the rule for later pieces, too.

## The four pieces

The vision names hats, scarves, glasses, badges, flowers, bells, ribbons and more. The game
had hats, neckwear, a bell and a pair of workshop goggles. These kinds were missing:

| Piece | For the | Made of | What it tells about the place |
| --- | --- | --- | --- |
| Railway Spectacles | head | Bottle Glass, where the rails end (404, 622) | before there was a clinic, medicine came by train, and most of it was water |
| Marigold Wreath | head | Marsh Marigolds, on dry ground west of the pool (1467, 712) | they want wet feet, so the shore of the pool was once here |
| Moth-Silk Ribbon | neck | an Empty Cocoon, east of the moth grove (1860, 264), and 2 ghostcap spores for the violet | who grew up there and has flown |
| Antler Badge | neck | a Shed Antler in the Hollow (2100, 630) and 3 copper scrap for the rim | somebody there puts its crown down every year |

Copper scrap and ghostcap spores were in the satchel from the start and good for nothing.

**What it costs.** The player reads it before or while taking something, and what is left
stays to be seen in the world.

- Bottles: nobody misses them. The player picks up the shards before a paw finds one.
- Marigolds: two bees live on them, and there are not many. The only find that asks first,
  and the first answer leaves them. Whoever picks some leaves the roots and two flowers.
- Cocoons: both are open at the end, so no moth dies for the silk. An earwig lives in one of
  them, and the player takes the other.
- Antlers: shed, so nobody was hurt. Mice gnaw them for the lime. The player takes one tine.

## How it goes

1. Walk up to something and look at it. Each find is there once. No drops, no money.
2. Talk to the milliner (369, 879). Whoever carries something is asked what they will give;
   the first answer gives nothing. One piece is made at a time.
3. It is done when the next morning has come, by sleeping or by walking about. Then it stands
   on the wooden head.
4. The milliner hands it over and asks who it is for. The party screen opens and asks the
   same; no answer leaves the piece in the satchel. Later the milliner has seen who wears it.

Without copper or spores nothing is taken, and the milliner says what is missing. With
nothing in hand the milliner tells about the place of something that still waits. That is
all the guidance there is: no step of the story needs any of this, and the guide's hints do
not name it. What is worn changes nothing in a battle.

## Data and code

`Millinery` (`src/game/millinery.gd`) has the rules: what is made of what, and how far it is.
`src/world/features/milliner.gd` has the places, the pictures and the words. A new piece is an
entry in `Millinery.PIECES`, one in `WORDS` and one in `FINDS`, two items, and a sprite with
its cuts in `art/pxl/accessories/millinery.pxl`.

Facts of the world: `milliner_met`, `milliner_making` (the ID of the piece in work, or empty),
`milliner_since_day`, and `gathered_` with the ID of each material. A save without them is one
where nothing of this has happened, so the version of the save stays.

`world.outfit_requested(item_id)` asks who wears something that is in the satchel already.
`main.gd` opens the party screen for it and goes back to the world, not to the satchel.

Spectacles have a cut for every creature, because everybody has eyes somewhere else. The
wooden head uses the same origins as the wearers do.
