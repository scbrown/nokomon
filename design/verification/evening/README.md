# The hours of the people, and the old path in Fernwood

From the running game, 1280 x 720, with `tests/tools/capture_evening.gd`. How it is:
[Time and weather](../../../docs/book/src/making/time-and-weather.md#the-hours-of-the-people) and
[The last in the row](../../../docs/book/src/making/drovewyrm.md).

## People go home

| | Before | Now |
| --- | --- | --- |
| Brassleaf in the evening | ![](before/town-evening.png) | ![](town-evening.png) |
| At night | ![](before/town-night.png) | ![](town-night.png) |
| In the rain by day | ![](before/town-rain.png) | ![](town-rain.png) |
| The mill at night | ![](before/mill-night.png) | ![](mill-night.png) |
| The red house at night | ![](before/clinic-night.png) | ![](clinic-night.png) |
| The farmyard by day | ![](before/farm-day.png) | ![](farm-day.png) |
| In the rain | ![](before/farm-rain.png) | ![](farm-rain.png) |
| At night | ![](before/farm-night.png) | ![](farm-night.png) |
| The orchard in the rain | ![](before/orchard-rain.png) | ![](orchard-rain.png) |

Before, everybody stood out in the rain and all night, and all windows were lit at noon.
Now a window is lit while somebody is at home. In the evening the elder is in already, and
the child is not yet. The porter has a lantern in the cab of the cold locomotive, the
farmhand stands in the door of the barn, and the orchard keeper under a tree.

| The porter on the way home | A knock at night |
| --- | --- |
| ![](town-walks.png) | ![](town-knock.png) |

## The old path in Fernwood

Nothing is decided, or, before this change, whatever was decided:

![](drove-undecided.png)

| The path is open: the herd comes | Drovewyrm goes last | Whoever went with them |
| --- | --- | --- |
| ![](drove-through-1.png) | ![](drove-through-2.png) | ![](drove-through-3.png) |

| Led around: after four days | After eleven |
| --- | --- |
| ![](drove-around-1.png) | ![](drove-around-2.png) |

| A lane: they hurry by | It gets up too late |
| --- | --- |
| ![](drove-lane-1.png) | ![](drove-lane-2.png) |

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_evening.gd -- <folder>
```
