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

## Being hit, the Instinct, being spent

![Mossling, Levinback, Cindervole and Galewit](hit-instinct-and-spent.gif)

## The outlines alone

The resting picture first, then each frame of the stance. At the top in their own size.

![Black outlines of the four](outlines.png)

## With Shaking and Flashes turned off

![The four breathe slowly](calm.gif)
