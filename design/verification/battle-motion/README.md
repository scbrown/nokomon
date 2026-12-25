# How creatures move in battle

On the left as it was: two resting frames and one key frame for each pose. On the right as it
is now. The pictures run at the speed of the game, in pixels of 2 x 2, and are put together
from the drawn frames by `tests/tools/draw_battle_motion.py`. How it is made is in
[How a creature moves in battle](../../../docs/book/src/making/battle-animation.md).

## Standing ready, and a strike

![Mossling, Levinback, Cindervole and Galewit](stance-and-strike.gif)

Mossling rocks on its feet with its leaves laid back. Levinback has its chin over its paw and
its quills leaning at the other one, and a spark runs over them. Cindervole hops from foot to
foot. Galewit hangs in the wind and beats its wings.

Ampust and Srmimilghel, one pixel for a pixel of their pictures. Not one pixel is new: the one
picture is squashed and leans, and their strike is the one they had.

![Ampust and Srmimilghel](hand-drawn-stance-and-strike.gif)

## Seven more

At rest first, then the frames of the stance, in color and in black:

![Seven creatures at rest and standing ready](rest-and-stance.png)

Each one stands ready, winds up, strikes, is hit, uses its Instinct and is spent, before
beside now.

| | |
| --- | --- |
| Brackenewt, stubborn, squats like a wrestler with one hand out | ![Brackenewt](brackenewt.gif) |
| Tarrier, stubborn, plants its feet and does not give way | ![Tarrier](tarrier.gif) |
| Gloamoth, fierce, points its head at the other one and beats its wings fast | ![Gloamoth](gloamoth.gif) |
| Lambcap, playful, asks for a game of butting, and its loose cap nods a moment later | ![Lambcap](lambcap.gif) |
| Sparchin, playful, wiggles its hindquarters before it pounces | ![Sparchin](sparchin.gif) |
| Frazel, fierce, dances like a stoat before its prey | ![Frazel](frazel.gif) |
| Kilnvole, careful, keeps its head in the ash and its shell high | ![Kilnvole](kilnvole.gif) |

## Being hit, the Instinct, being spent

![Mossling, Levinback, Cindervole and Galewit](hit-instinct-and-spent.gif)

## The outlines alone

The resting picture first, then each frame of the stance. At the top in their own size.

![Black outlines of the four](outlines.png)

## With Shaking and Flashes turned off

![The four breathe slowly](calm.gif)

## The large ones, and the guardian

At rest first, then each frame of the stance, and the same in black in their own size. Made
by `tests/tools/draw_battle_stances.py`.

![Antlermoth, Mirewarden, Mossbarrow, Ringram, Drovewyrm and Hodmadross at rest and ready](large-ones-at-rest-and-ready.png)

They move slowly: a stance takes 1 to 1.4 seconds. Each recording shows a strike, a hit, the
Instinct and being spent. Antlermoth's shows how it lowers its crown and waits.

**Antlermoth** leans to one side with its arms raised. When its intent is a guard, the crown
goes down in front of its face, and it looks out from behind it until it is answered.

![Antlermoth lowers its crown](antlermoth.gif)

**Mirewarden** goes down on all fours in the mud, and only its tail does not keep still.

![Mirewarden](mirewarden.gif)

**Mossbarrow** points its two leaves like horns and shifts its weight with care. The sapling
with the birds follows later.

![Mossbarrow](mossbarrow.gif)

**Ringram** stands behind its lowered horn, scrapes the ground with one hoof and nods.

![Ringram](ringram.gif)

**Drovewyrm** gets up. At rest it lies on its belly; now the belly is off the path, the head
low and the flat tail high.

![Drovewyrm](drovewyrm.gif)

**Hodmadross** tips its shell forward over its head like a shield, and one eye goes out from
below the rim.

![Hodmadross](hodmadross.gif)
