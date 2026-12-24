# The old path at the farms

From the running game, 1280 x 720. What is decided and why:
[The fields or the old path](../../../docs/book/src/making/old-path.md). In every picture with four parts:

| | |
| --- | --- |
| before | the path is opened for the herd |
| the herd is led around | a lane between two fields |

## The route

![](route.png)

The bank with its trodden ground; an arch; a fence and no fresh prints; an arch.

## The farms

![](field.png)
![](orchard.png)
![](farmyard.png)

The field; the last row of the orchard, whose trees are the props of the arch in the last
part; the yard, where the farmhand is gone once the field is.
The whole place: [before](map-before.png), [open](map-through.png),
[around](map-around.png), [a lane](map-lane.png).

## The town

![](stall.png)

A dot of copper on the board for each penny that a loaf costs, and what is left on the table.

## The herd

| | At dusk | At night |
| --- | --- | --- |
| Before | ![](herd-before-dusk.png) | ![](herd-before-night.png) |
| Open | ![](herd-through-dusk.png) | ![](herd-through-night.png) |
| Around | ![](herd-around-dusk.png) | ![](herd-around-night.png) |
| A lane | ![](herd-lane-dusk.png) | ![](herd-lane-night.png) |

## Deciding, and Corin's later battle

[`talk/`](talk) goes through each answer: the question, asking once more, the days of work,
the familiar, Corin, the herd on its new way, and Corin's battle with somebody whom this
answer has brought.

| Open | Around | A lane |
| --- | --- | --- |
| ![](talk/talk-through-8-battle.png) | ![](talk/talk-around-8-battle.png) | ![](talk/talk-lane-8-battle.png) |

## The automatic player

`tests/play/play_story.py --way paths` plays each answer from the first talk to a restart, in
the web and the Linux build. [Its report](play/report.md) has every step. It begins with a
save after the water decision; `--way all` comes to the same place from a new game.

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_old_path.gd -- <folder>
godot --path . --resolution 1280x720 --script res://tests/tools/capture_old_path.gd -- <folder> talk
tests/play/play_story.py --way paths --report <folder>
```
