# The player is always seen, and the words are readable on a phone

Rows 5 and 11 of [the first half hour by somebody new](../half-hour-new/README.md). The
pictures come from the running game, before (`before/`) and after (`after/`) the change, with
the same captures:

```sh
godot --path . --fixed-fps 60 --script res://tests/tools/capture_always_seen.gd -- <folder> 1280x720
godot --path . --fixed-fps 60 --script res://tests/tools/capture_always_seen.gd -- <folder> 844x390 --touch
godot --path . --fixed-fps 60 --script res://tests/tools/capture_upright.gd -- <folder> 844x390 667x375 390x844 1280x720 --touch
godot --path . --fixed-fps 60 --script res://tests/tools/capture_upright.gd -- <folder> 844x390
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_tags.gd -- <folder>
godot --path . --fixed-fps 60 --script res://tests/tools/capture_battle_tags.gd -- <folder> --touch
```

The names say the window and the device: `-touch` by touch, `-keys` by keys.

## Row 5: the player is always seen

| Picture | Before | After |
| --- | --- | --- |
| `lower-edge-*` | At the lower edge of the town the player stood under the line with the keys, and by touch also under the ring. | The view goes on below the world into the forest beyond, so the player stands above the line. |
| `lower-edge-hollow-*` | The same in the Hollow. | The same: the forest beyond is now below the Hollow too. |
| `behind-the-trunk-*` | Behind the great trunk at the edge of the dark wood, two trees that stand in front of one another each faded to 0.3. Together they covered more than 80 %, and the player was hardly there. | Things in front of one another fade together, so that the player is seen through them as through one. |
| `behind-the-sluice-*` | Another tall thing, for comparison. | Unchanged where a single thing covers the player. |
| `behind-mossbarrow-*` | In the rain, 40 north of a wide creature: only a bit of the hat and the mark over it were left. | The creature is see-through while it covers the player, as a tree is. |
| `behind-mossling-*` | 20 north of a narrow creature: the head was left. | The same. |

**Causes.** At the lower edge the camera stopped at the edge of the world, where the line with
the keys lies over the lowest part of the world. `see_through.gd` faded every tall thing over
the player to the same opacity, and a hollow tree is drawn in two layers, so where two trees
stood in front of each other four layers lay over the player. Both were proven with
`tests/test_always_seen.gd` before they were repaired. It walks behind every tall thing in the
world, at nine places behind each, and to the lower edge of the town, the forest, the Hollow and
the farms, by keys, gamepad and touch, in four windows.

The two creatures came later. `see_through.gd` looked only at tall things, and creatures are not
among them. The test now also stands behind every wild creature and a friend with a hat, each
where it lives and on open ground, looking left and right. A creature lets only the player
through: two creatures in front of one another stay whole. The familiar, people, the herd of the
old path, spirits and small animals do not fade.

At the lower edge of the farms the world does not go on: there the line with the keys lets the
world show through while the player is behind it.

## Row 11: words on a phone

| Picture | Before | After |
| --- | --- | --- |
| `town-*` | The goal at the top had letters ten screen pixels high at 844 x 390, 667 x 375 and 390 x 844. | Twenty: each pixel of a letter is two whole screen pixels, so the letters stay sharp. |
| `talk-*` | The same for the name and the words of a talk. | Twice as large. Upright, the portrait is left out to make room. |
| `choice-*` | The same for the question and the answers. | Twice as large by keys. More than two answers stand in two columns. |
| `name-*` | The letters for a name, ten pixels. | Twice as large where they fit. Upright they do not, and stay as they were. |
| `battle-*`, `battle-turn-*` | The hint and the events of a battle, ten pixels. | Twenty, in larger boxes: the player's card moves up beside the opponent's. A line too long for three rows is drawn as before. |
| every touch picture | The round buttons at the right covered the world. | They are half see-through until a finger is on one. |
| `battle-tags-*` | Both creatures fresh, with the status of the longest name and all three stages. The player's card stood under the opponent's, but each card drew its tags at a fixed place, 20 above the player's card and 42 below the opponent's, so the tags of each lay on the other card. | The layout says where each card shows its tags. The opponent's stay below its card; the player's go beside its card side by side, and below it upright. A row wider than its room goes on in the next row. |
| `battle-tags-techniques-*`, `battle-tags-next-*` | The same with the techniques and the choice of who comes in open. | Nothing of one card touches the other card, a box or a list. At 1280 x 720 the player's tags no longer reach under the techniques: there they go on in a second row. |

At 1280 x 720 nothing changes: there the interface is drawn at its full size.

**On these pictures.** They were made on a screen with two pixels to a point. By touch every
button is then 88 screen pixels high, and in `choice-844x390-touch` the box with large letters
would not fit, so it is drawn as before; `choice-844x390-keys` shows it large. On a phone
browser with a window of 844 x 390 pixels a point is one pixel, as in
`tests/test_phone_words.gd`, which checks every one of these at 844 x 390, 667 x 375, 390 x 844
and 1280 x 720, by keys and by touch: at least 14 screen pixels to a capital, whole screen
pixels to each pixel of a letter, every line shown and everything in the window.

## Not tried

A real phone. The story play in a browser and in the Linux build is run on the pull request;
this machine has no export templates and no browser for it.
