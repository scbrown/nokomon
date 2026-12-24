# The Tarrier, a dog that was told to stay

From the running game, 1280 x 720. Who it is, why it is a Beast and what it asks:
[the design](../../../docs/design/mechanics.md#the-dog-that-was-told-to-stay).

| Picture | What it shows |
| --- | --- |
| [1](1-by-day.png) | by day it works at the barrels; its coat and its bowl lie by the locomotive |
| [2](2-evening-in-the-rain.png) | the first evening, in the rain: it looks down the line and not at the player |
| [3](3-second-evening.png) | the second evening: it moves over |
| [4](4-night.png) | at night it sleeps on the coat |
| [5](5-what-the-porter-knows.png) | the porter tells whoever has kept it company |
| [6](6-third-evening.png), [7](7-it-goes-along.png) | the third evening: it has looked out for the player, and goes along |
| [8](8-it-sits-down.png), [9](9-both-ways-are-open.png) | at the last house it sits down, and both ways are open |
| [10](10-somebody-came-back.png), [11](11-the-coat-is-folded.png), [12](12-journal.png) | the first end: somebody came back for it. The coat is folded, and the page in the journal is full |
| [13](13-the-other-end.png), [14](14-a-friend-in-brassleaf.png), [15](15-nobody-waits.png) | the other end: it lives beside the porter, and at night it waits for nobody |
| [18](18-battle-strikes-and-is-hit.png), [19](19-battle-instinct-and-spent.png), [20](20-battle-dressed.png) | a battle: it winds up, strikes, is hit, uses its Instinct and is spent; with a hat and a scarf on both sides |
| [21](21-beside-the-others.png) | beside other creatures |

![The second evening](3-second-evening.png)
![It sits down](9-both-ways-are-open.png)
![Somebody came back](10-somebody-came-back.png)
![The other end](13-the-other-end.png)
![It strikes and is hit](18-battle-strikes-and-is-hit.png)
![Beside the others](21-beside-the-others.png)

```sh
godot --path . --resolution 1280x720 --fixed-fps 60 --script res://tests/tools/capture_tarrier.gd -- <folder>
godot --path . --resolution 640x360 --fixed-fps 60 --script tests/tools/capture_battle_poses.gd -- <folder> tarrier
```

The first script gives the game the facts and the hour that each picture needs.
`tests/test_tarrier.gd` meets and befriends the dog from a new game with keys alone, and
then plays the other end and the evenings that somebody misses.

## Balance

From `test_encounter_balance.gd`, for three sensible friends, 200 battles for each number:

| | Rival | Guardian |
| --- | --- | --- |
| Without it | 67 % | 65 % |
| It is one of the three | 66 % | 56 % |

So it is worth as much as any other against Corin, and a little less against Antlermoth.
Each of its five moves is worth a turn against somebody (`test_move_balance_tarrier.gd`).

## Sound

Its call takes 0.54 seconds and 17 kB. With it, and with the call of the herd at the farms, all
sounds together would have been 6 202 444 bytes, and 6.2 MB is the limit. So `rain_light` is
a loop of 9 seconds now and not of 10, with as many drops in each second as before. All
sounds are 6 178 444 bytes. Nobody has listened to it; this is measured:

| Light rain | Before, 10 s | After, 9 s |
| --- | --- | --- |
| Loudest 50 ms | -35.0 dB | -35.0 dB |
| Average | -37.6 dB | -37.8 dB |
| Quietest to loudest half second | -39.5 to -35.8 dB | -40.0 to -36.0 dB |
| Middle of the spectrum | 1615 Hz | 1635 Hz |
| Below 500, 500 to 1000, 1000 to 2000, above 2000 Hz | 4.7, 23.3, 45.1, 26.9 % | 4.6, 22.4, 45.4, 27.7 % |
| Step at the seam / 99 % of all steps | 0.0073 / 0.0301 | 0.0070 / 0.0294 |

All levels are in [`../sound/measurements.md`](../sound/measurements.md).
