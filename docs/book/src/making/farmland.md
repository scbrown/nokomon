# The farms west of Brassleaf: ground and scenery

How the new place looks, and why. [`VISION.md`](../../../../VISION.md) asks for "restoring a
migration route through farmland" as one of its dilemmas; this page only settles the
pictures for it. The map is in [The farms](farms.md); the choice itself comes later. **Everything here is
a proposal** and the owner may change it.

![The sample, field sown and embankment closed](https://scbrown.github.io/nokomon/shown/farmland-sample.png)

## What the place tells

People have made something good here: barley, fruit, flour, a line that takes it to
town. The path of the creatures is older than all of it. So nothing looks ruined or
evil. What went wrong shows only along the path, where the stones stand and the prints
end.

- **It is high summer.** Barley is ripe on one field, already cut on the next, and one is
  ploughed again. So gold, straw and ochre stand side by side, and the place is told
  from the brown of Brassleaf and the dark green of Fernwood at first sight.
- **The old path is trodden, not built.** It has the ground of every path, prints of
  different feet, and stones with one mark each: a spiral, tracks that climb, antlers,
  waves. Flanks have rubbed them pale around the marks. Nobody says what they mean.
- **The embankment is higher than anybody's head.** It cuts the path in a straight
  line. On both sides the ground is trampled where creatures turned back.

## The two states

| | Now | After the choice |
| --- | --- | --- |
| The field across the path | **Sown.** Barley from hedge to hedge, with a gate in the gap. Standing barley is solid: nobody tramples the harvest, and that is why the path ends there. | **Left as a passage.** The path goes through between strips of meadow. The rest is stubble, so the farm still has most of its field, but not this harvest. |
| The embankment | **Closed.** Three plain pieces, and trampled ground before them. | **With an underpass.** An arch of stone takes the place of the same three pieces. Whoever walks in goes under the line and comes out behind it. |

The two are independent, so a later choice can give one and not the other. Both keep
their cost in view: the field is smaller, and the arch is new masonry somebody paid for.

## Ground

`FarmGround` (`src/world/scenery/farm_ground.gd`) takes one letter for each place where
four tiles meet, as the ground of Brassleaf and Fernwood does, with four new ones:

| Letter | Ground |
| --- | --- |
| `E` `F` `P` | earth, forest floor and path, the tiles that are there already |
| `M` | meadow |
| `S` | ploughed soil |
| `T` | stubble |
| `B` | standing barley |

The new grounds lie *over* the old ones and are clear outside their soft edge. The other
way, a tile for each pair of grounds as in `scenery_ground`, would take 14 tiles for each
of 18 new pairs. This way there are 16 for each ground, 64 in all, and every ground
meets every other, also three at once. The meadow has the edge of the forest grass and the
fields that of the path, so they join the old tiles exactly.

Barley stands seven pixels high: where a field ends towards the viewer one sees its stems.

**Three new greens**, `#8a9a4e`, `#74843c` and `#a9b45f`, and `#5c6b34` for their edge. The
forest floor is too cool for a sunny meadow, and the greens of the palette are those of
Mossling and Brackenewt, who would look as if they had holes. `earthy.pxl` stays as it is;
the greens are in `farm_ground.pxl`, as the colors of the water are in `water.pxl`.

**Shadows are half clear ink** here, not a color for each ground, because the same hedge
stands on meadow, earth and forest floor.

## Things

All are in `art/pxl/world/farmland.pxl`, at the world's one pixel size. What grows has the
outline in ink, what was built one in dark timber.

| | Pictures in `assets/gen/farm/` |
| --- | --- |
| Hedges | `hedge` joins sideways, `hedge_down` downwards, `hedge_bush` stands at corners and ends |
| Dry stone walls | `wall`, `wall_down`, `wall_end`, and `wall_fallen` where one can step over |
| Ditches | `ditches`: ten pieces that `FarmScenery` chooses by itself; `ditch_boards` to cross |
| Orchard | `tree_apple`, `tree_plum`, `ladder`, `basket` |
| Farmstead | `house` under thatch, `barn` with its gate open, `cart`, `haystack`, `sheaves`, `scarecrow`, `gate` |
| Windmill | `windmill_0` to `_5`, a quarter of a turn; it takes 1.8 seconds |
| Railway | `embankment`, `_stony`, `_worn`, `_underpass`, and `_end`, where the line comes down to the rails of Brassleaf; `underpass_floor` lies below the arch |
| Old path | `waystone_spiral`, `_tracks`, `_antlers`, `_fallen`, `prints`, `prints_b`, `trampled` |
| Meadow | `poppies`, `cornflowers`, `tall_grass`, `birch` |

`FarmScenery` (`src/world/scenery/farm_scenery.gd`) draws a `FarmPlace`, which is only
data: the ground, the ditches, what always stands there and what belongs to each state.
It knows what is solid. A map of the farms needs a new `FarmPlace` and no new code.

The arch is 60 pixels wide and 45 high, and 48 between its solid sides, so a grown creature
of 48 walks through it as well as a herd of small ones. Only the top of a very tall one is
hidden for the moment in which it enters.

## The sample

`tests/farmland/farm_sample.tscn` is a place of 40 x 25 tiles to walk in, with the player,
Mossling, Cindervole and Brackenewt. Brassleaf begins at its right side and Fernwood below
that. Interact shows the next of the four states. It is no map for the game. Pictures are in
[`design/verification/farmland/`](../../../../design/verification/farmland/README.md);
`tests/test_farmland_art.gd` holds what this page says.
