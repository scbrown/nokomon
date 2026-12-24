# The icehouse and Frazel

From the running game, 1280 x 720. What is behind it:
[The icehouse and Frazel](../../../docs/book/src/making/icehouse.md).

| Picture | What it shows |
| --- | --- |
| [1](1-outside.png), [2](2-outside-at-night.png) | the mound at the south edge of Brassleaf, by day and at night, with the keeper and the empty sledge |
| [3](3-lies-flat-in-the-warm-air.png) | the door is open, the day falls in, and Frazel lies flat in its corner |
| [4](4-comes-with-the-door-shut.png) | the door is shut, and it comes to a player who stands still |
| [5](5-a-step-too-soon.png) | one step, and it is off |
| [6](6-sits-up-beside-the-player.png), [7](7-a-paw-on-the-boot.png) | it sits up beside the player, and joins |
| [8](8-stops-at-the-light.png), [9](9-comes-with-the-light-in-the-sawdust.png) | it stops at the edge of the familiar's light; with the familiar in the sawdust it comes |
| [10](10-at-night-the-door-may-stand-open.png) | at night the open door does not matter |
| [11](11-afterwards-inside.png), [12](12-afterwards-outside.png) | when it has gone along: less ice, a puddle, a loaded sledge |
| [13](13-in-battle.png) | in a battle |
| [14](14-its-page.png) | its page in the Field Journal |

![Frazel comes to a player who stands still](4-comes-with-the-door-shut.png)
![Frazel in a battle](13-in-battle.png)

All its poses are in [the sheets of the battles](../battle-poses/README.md).

```sh
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_icehouse.gd -- <folder> outside meeting light night battle journal
```

`test_icehouse.gd` plays a new game with keys alone from its opening to the new friend.
`test_icehouse_changes.gd` holds the light, the night, the rain, the ways out, the marks, and a battle
in which it shows every pose.
