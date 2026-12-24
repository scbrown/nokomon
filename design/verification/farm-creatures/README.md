# Creatures of the farmland

From the running game, 1280 x 720. Who they are and why:
[Creatures of the farmland](../../../docs/book/src/making/farm-creatures.md).

Where they live is in [the pictures of the farms](../farms/README.md).

| Picture | What it shows |
| --- | --- |
| [4](4-leads-away.png), [5](5-comes-back.png) | Galewit leads away from the nest, and settles while nobody moves |
| [6](6-everybody-at-one-scale.png) | everybody at one scale, first forms above and grown ones below |
| [7](7-grown-in-battle.png) | Ringram, dressed, against Levinback |
| [8](8-soaked-and-electric.png) | the weakness of a soaked creature, seen for the first time |
| [9](9-dressed.png) | all five with a hat or something round the neck |

![Everybody at one scale](6-everybody-at-one-scale.png)
![Soaked and Electric](8-soaked-and-electric.png)

```sh
godot --path . --resolution 1280x720 --script res://tests/tools/capture_farm_creatures.gd -- <folder>
```

## Balance

From `test_encounter_balance.gd`, `test_route_balance.gd` and `test_move_balance_farm.gd`,
with the new creatures among the possible friends:

| | Result | Wanted |
| --- | --- | --- |
| Three sensible friends against the rival | 71 % | 60 to 80 % |
| Three sensible friends against the guardian | 64 % | 60 to 80 % |
| The way through the story, sensible and careless | 61 and 72 minutes | 60 to 90 |
| Moves of the five that are worth a turn against somebody | all | all |

The way through the story is measured without the farms, which are a detour.

Nobody has listened to the new calls and the wind of the farms yet. Their levels are in
[`../sound/measurements.md`](../sound/measurements.md).
