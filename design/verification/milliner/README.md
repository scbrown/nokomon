# The milliner of Brassleaf

From the running game, 1280 x 720. Who it is, what everything is made of and what it costs:
[`docs/design/milliner.md`](../../../docs/design/milliner.md).

| Picture | What it shows |
| --- | --- |
| [1](1-in-front-of-the-red-house.png) | the milliner and the table in front of the red house |
| [2](2-the-talk.png), [3](3-the-choice.png), [4](4-the-milliner-takes-it.png) | the talk, the choice of what to give, and what the milliner says to it |
| [5](5-ready-in-the-morning.png) | the next morning: the piece stands on the wooden head |
| [6](6-who-wears-it.png), [7](7-worn.png) | the player says who wears it, and is back in the world |
| find-… | each find, the words about it, and what is left there afterwards |
| [upright 1](upright-1-town.png), [2](upright-2-talk.png), [3](upright-3-choice.png), [4](upright-4-who-wears-it.png) | the same in a window of 390 x 800 |

Every piece on every creature, as large as in the world:

![Railway Spectacles on every creature](worn-railway_spectacles.png)
![Marigold Wreath on every creature](worn-marigold_wreath.png)
![Moth-Silk Ribbon on every creature](worn-moth_silk_ribbon.png)
![Antler Badge on every creature](worn-antler_badge.png)

The familiar in everything there is to wear, standing, walking and resting in each direction;
the last four rows are the new ones:

![The familiar in ten cosmetics](familiar.png)

Ampust and Srmimilghel in a battle, where their pictures are drawn finer:

![Ampust and Srmimilghel in ten cosmetics](hand-drawn-battle.png)

```sh
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_milliner.gd -- <folder> town finds upright worn
```

`test_milliner.gd` plays it with keys alone: from the bottles at the end of the rails to a
friend who wears the spectacles, and on from the save.
