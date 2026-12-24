# Drovewyrm, the last in the row

From the running game, 1280 x 720. Who it is and why it is a Dragon:
[the design](../../../docs/design/mechanics.md#the-last-in-the-row).

| Picture | What it shows |
| --- | --- |
| [1](1-stone.png), [2](2-stone-read.png) | the first sign, the stone at the west end of the lower path |
| [3](3-four-stones.png) | what everybody can see from the first day: four stones in the moss |
| [4](4-skin-after-rain.png) | the skin, which lies there after rain |
| [5](5-den-wall.png) | the drawings in the den |
| [6](6-it-gets-up.png), [7](7-it-looks-past-you.png) | whoever has read all three sees the stones get up |
| [8](8-it-comes-along.png), [9](9-at-the-stone.png) | it goes behind whoever walks ahead, to the stone |
| [10](10-it-stays.png), [11](11-journal.png) | it stays, and the page in the journal |
| [12](12-battle-strikes-and-is-hit.png), [13](13-battle-instinct-and-spent.png), [14](14-battle-dressed.png) | a battle: it winds up, strikes, is hit, uses an Instinct and is spent; with a hat and a scarf on both sides |
| [15](15-beside-the-others.png) | beside other creatures, at game size and enlarged |

![It gets up](6-it-gets-up.png)
![It comes along](8-it-comes-along.png)
![It stays](10-it-stays.png)
![It strikes and is hit](12-battle-strikes-and-is-hit.png)
![Beside the others](15-beside-the-others.png)

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_drovewyrm.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> drovewyrm
```

The first script gives the game the facts and the hour that each picture needs.
`tests/test_drovewyrm.gd` finds and befriends the creature from a new game with keys alone.

## Balance

From `test_encounter_balance.gd`, for three sensible friends, 200 battles for each number:

| | Rival | Guardian |
| --- | --- | --- |
| Without it | 67 % | 65 % |
| It is one of the three | 71 % | 32 % |

So it is a good friend against Corin, who does not become easy, and the wrong one against
Antlermoth, whose Mystic resists Dragon and is strong against it. Each of its six moves is
worth a turn against somebody (`test_move_balance_drovewyrm.gd`). It needs 800 EXP for its
first level and more for each later one, the most of all creatures.

[The simulations of the way through the story](../pace/README.md) do not have it in the
party, and they still pass.

Nobody has listened to its call yet. The level is in
[`../sound/measurements.md`](../sound/measurements.md).
