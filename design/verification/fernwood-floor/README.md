# The forest floor of Fernwood

The floor under Srmimilghel was a picture without a source. Now
[`art/pxl/world/fernwood_floor.pxl`](../../../art/pxl/world/fernwood_floor.pxl) draws it, in
the pixel size of the world. All pictures are from the running game, 1280 x 720, with
nobody moving.

| | before | after | Srmimilghel against the ground around it |
| --- | --- | --- | --- |
| day | [picture](day-before.png) | [picture](day-after.png) | 8.36 → 8.72 |
| evening | [picture](evening-before.png) | [picture](evening-after.png) | 6.08 → 6.24 |
| night | [picture](night-before.png) | [picture](night-after.png) | 3.85 → 3.93 |
| rain | [picture](rain-before.png) | [picture](rain-after.png) | 6.91 → 7.19 |
| rain at night | [picture](night-rain-before.png) | [picture](night-rain-after.png) | 3.47 → 3.50 |

The numbers are contrast ratios as for text on the web (WCAG), of the middle brightness of
its body and of the ground 3 to 12 units from its edge.

![By day, after](day-after.png)
![By day, before](day-before.png)
![Rain at night, after](night-rain-after.png)

**The outline.** The three hollows with all that lies in them covered 54 446 world units
squared and cover 53 316 now. 3 278 differ, 1.9 % of the picture: 2 204 were dark only before,
1 074 are only now. No place is more than 7 units, about two source pixels, from the old
outline. [The difference](outline.png): grey is dark in both, orange only before, blue only now.
`tests/test_world_scenery.gd` holds the outline in eleven rows.

[Creatures and tracks on the old floor and on the new one](creatures-and-tracks.png) are laid
together from the pictures of the game, not taken from it.

```sh
godot --path . --script res://tests/tools/capture_fernwood_floor.gd -- <folder>
```
