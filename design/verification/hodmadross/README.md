# Hodmadross, and what the slag leaves behind

From the running game, 1280 x 720. Who it is and why it is of Poison:
[the design](../../../docs/design/mechanics.md#what-the-slag-leaves-behind).

| Picture | What it shows |
| --- | --- |
| [1](1-by-day.png) | the place by day: two trickles from one heap, the puddle with the snail clear, the pond behind the lime foul |
| [2](2-the-board.png) | what somebody wrote about it |
| [3](3-in-the-evening-rain.png) | the snail awake, in the evening rain |
| [4](4-the-lime.png) | the choice at the line of lime |
| [5](5-over-the-boards.png), [6](6-it-drinks.png), [7](7-clear.png) | it creeps over the ditch, drinks, and the pond is clear |
| [8](8-it-asks.png) | leave it to its work, or ask it to come along |
| [9](9-a-day-without-it.png), [10](10-two-days-without-it.png) | the same place one day and two days after it has gone along |
| [11](11-journal.png) | the page in the journal |
| [12](12-battle-strikes-and-is-hit.png), [13](13-battle-instinct-and-spent.png), [14](14-battle-dressed.png) | a battle: it winds up, strikes, is hit, uses an Instinct and is spent; with a hat and a scarf on both sides |
| [15](15-beside-the-others.png) | beside other creatures, at game size and enlarged |

![The place by day](1-by-day.png)
![The pond is clear](7-clear.png)
![Two days without it](10-two-days-without-it.png)
![It strikes and is hit](12-battle-strikes-and-is-hit.png)
![Beside the others](15-beside-the-others.png)

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_slag.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> hodmadross
```

The first script gives the game the facts and the hour that each picture needs.
`tests/test_hodmadross.gd` finds and befriends the creature from a new game with keys alone.

## Balance

From `test_encounter_balance.gd`, for three sensible friends, 200 battles for each number:

| | Rival | Guardian |
| --- | --- | --- |
| Without it | 67 % | 65 % |
| It is one of the three | 56 % | 66 % |

So it is nobody's best answer. Each of its six moves is worth a turn against somebody
(`test_move_balance_hodmadross.gd`).

## Sound

Its call takes 0.4 seconds and 13 kB. All sounds together are 6,197,964 bytes, under the limit
of 6,200,000 that `tests/test_sounds.py` holds, so no other sound had to change. Nobody has
listened to the call yet; the level is in [`../sound/measurements.md`](../sound/measurements.md).
