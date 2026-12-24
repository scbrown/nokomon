# The farms, walked to from the town

From the running game, 1280 x 720. What is there and why:
[The farms](../../../docs/book/src/making/farms.md).

| Picture | What it shows |
| --- | --- |
| [0](0-way-out-of-town.png) | the way out of Brassleaf, with its signpost |
| [1](1-arrival.png), [2](2-farmyard.png) | the road into the farms, and the farmyard |
| [3](3-farmer.png), [10](10-orchard.png) | the farmer, and the keeper of the orchard |
| [4](4-hay.png) | the hay, where everybody may sleep |
| [7](7-crossing.png) | the level crossing, and Levinback by the rails |
| [11](11-gate.png), [12](12-plough.png) | the gate on the old path; Galewit and its nest |
| [13](13-battle.png) | a battle among open fields |

## The landmarks

| The windmill | The old path |
| --- | --- |
| ![](5-windmill.png) | ![](6-old-path.png) |

| The split oak | The mushroom ring |
| --- | --- |
| ![](8-split-oak.png) | ![](9-mushroom-ring.png) |

## The whole place

As it is now, and with the field left and an underpass, which a later choice may bring:

![](map-closed.png)
![](map-open.png)

At 1280 x 800, the window of a handheld: [handheld/](handheld). At both sizes the line of
keys and the notice cover no person and no sign on the way.

## The automatic player

`tests/play/play_story.py --way farms` begins a new game, walks there, listens to everybody,
meets the five creatures, finds the four landmarks, sleeps in the hay, comes back to
Brassleaf, goes once more and saves there. [Its report](play/report.md) has every step in
the web and the Linux build.

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_farms.gd -- <folder>
godot --path . --script res://tests/tools/capture_farms.gd -- <folder> map
tests/play/play_story.py --way farms --report <folder>
```
