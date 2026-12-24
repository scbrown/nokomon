# How quick the web build is at night and in the rain

Measured with `tests/tools/measure_web.py` in a browser that draws without a graphics
card, at 1280 x 720. The familiar glows in every scene, which shows at night only. Both
builds and both hours of a scene ran at the same time, three times in turn, and each
figure is the median. So "before" and "after" in one row can be compared, and so can the two
rows of one scene. From scene to scene the numbers say less, because the computer was busy
with other work: the battle in the rain took from 29 to 148 seconds in different rounds.

"Before" is the game with the icehouse and without this change, "after" is the same with it.
Processor time is in seconds for each minute of play.

| Scene | Hour | Processor, before | after | ms for each picture, before | after | Pictures per s, before | after | Draw calls, before | after |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Town | day | 47 | 43 | 139 | 114 | 6 | 6 | 119 | 118 |
| Town | night, rain | 45 | 43 | 100 | 96 | 8 | 8 | 154 | 156 |
| Town, walking | day | 41 | 48 | 91 | 120 | 8 | 8 | 118 | 117 |
| Town, walking | night, rain | 39 | 36 | 86 | 80 | 8 | 8 | 161 | 162 |
| Fernwood | day | 53 | 58 | 117 | 128 | 8 | 8 | 166 | 166 |
| Fernwood | night, glow | 58 | 52 | 130 | 117 | 8 | 8 | 171 | 171 |
| Fernwood, walking | day | 45 | 43 | 101 | 96 | 8 | 8 | 164 | 163 |
| Fernwood, walking | night, glow | 40 | 51 | 89 | 113 | 8 | 8 | 169 | 167 |
| Farms | day | 33 | 35 | 120 | 133 | 5 | 4 | 43 | 43 |
| Farms | night, rain | 45 | 45 | 98 | 99 | 8 | 8 | 62 | 62 |
| Farms, walking | day | 29 | 29 | 76 | 80 | 6 | 7 | 51 | 46 |
| Farms, walking | night, rain | 28 | 33 | 63 | 75 | 8 | 8 | 66 | 66 |
| Battle | day | 15 | 16 | - | - | 0 | 0 | 202 | 202 |
| Battle | night, rain | 55 | 48 | 123 | 107 | 8 | 8 | 260 | 259 |
| Sanctuary | day | 39 | 37 | 191 | 184 | 3 | 4 | 26 | 26 |
| Sanctuary | night, glow | 44 | 38 | 206 | 199 | 4 | 4 | 27 | 29 |

## What it says

- **Town, forest, farms and sanctuary are fine.** At night, in the rain and with the
  circle of light a picture costs about what it costs by day. The farms by day draw fewer
  pictures, because less moves there; each one is not cheaper.
- **The light in the sanctuary costs nothing that can be measured.** Before, there was
  [no circle](sanctuary-before.png); now there [is one](sanctuary-after.png). Both are from
  the web build.
- **The battle is the only scene that costs clearly more than by day**: 55 seconds instead
  of 15. By day nothing moves while the player chooses, so nothing is drawn. In the rain
  the whole picture is drawn at every step of the drops, and one picture costs as much as one
  of the forest. The rain has to move, so most of that stays.

## What was made cheaper

The picture behind a battle was drawn twice each time: once by itself, and once more on top
for the three pixels at each side that show when the view shakes. At night the light of the
hour was worked out for each pixel both times. Now only those edges are added.

- In eleven rounds side by side, the three of the table among them, the battle in the
  [rain at night](battle-night-rain.png) was cheaper in eight, by 4 % in the median. That is
  little, and one round alone does not show it.
- Drawn in software outside a browser, one picture took 153 ms of processor time instead of
  163 in the median of five rounds, and 115 instead of 134 in the best.
- Nothing looks different: in the forest, the town and at the farms, in a wide and in an
  upright window, at rest and shaken to either side, not one pixel of 18 pictures differs.
- To light the picture once and keep it was tried, too. It was not cheaper than this.

`tests/test_battle_hours.gd` holds that nothing of the picture is drawn twice.

## Again

    scripts/build_game.sh web
    tests/tools/measure_web.py --size 1280x720 --rounds 3 --scene battle --scene battle-night-rain

A graphics card makes all of this much quicker. On one, nothing was measured.
