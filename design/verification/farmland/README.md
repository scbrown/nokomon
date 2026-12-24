# The farms west of Brassleaf

Tiles and scenery of the farms, shown in a sample of 40 x 25 tiles that came before
[the place itself](../farms/README.md), `tests/farmland/farm_sample.tscn`. The player,
Mossling, Cindervole and Brackenewt stand in it at their real size. What is drawn and
why: [Ground and scenery of the farms](../../../docs/book/src/making/farmland.md).

All pictures come from the running game:

```bash
godot --path . --script res://tests/tools/capture_farmland.gd -- design/verification/farmland
```

## The whole sample

Field sown, embankment closed:

![](map-closed.png)

Field left as a passage, embankment with an underpass:

![](map-open.png)

## As the player sees it

| Now | After the choice |
| --- | --- |
| ![](path-closed.png) | ![](path-open.png) |
| ![](field-sown.png) | ![](field-left.png) |

| Under the line | The windmill turns |
| --- | --- |
| ![](under-the-line.png) | ![](windmill.gif) |

| Farmstead | Orchard |
| --- | --- |
| ![](farmstead.png) | ![](orchard.png) |

## Beside Brassleaf and Fernwood

![](beside.png)

Above, the edges of the sample where Brassleaf and Fernwood begin; below, the two places
themselves in the game.
