# Time and weather

From the running game at 1280 x 720, taken with `tests/tools/capture_weather.gd`. The
rules and their reasons are in the
[design](../../../docs/design/mechanics.md#time-and-weather).

| | Brassleaf | Fernwood |
| --- | --- | --- |
| Early morning | ![](brassleaf-morning.png) | ![](fernwood-morning.png) |
| Day | ![](brassleaf-day.png) | ![](fernwood-day.png) |
| Rain | ![](brassleaf-rain.png) | ![](fernwood-rain.png) |
| Evening | ![](brassleaf-evening.png) | ![](fernwood-evening.png) |
| Night | ![](brassleaf-night.png) | ![](fernwood-night.png) |
| Rain at night | ![](brassleaf-night-rain.png) | ![](fernwood-night-rain.png) |

- At night Mossling and Cindervole sleep, and Kilnvole is out by the entrance of the Hollow.
  In the rain Cindervole sits by the bushes, and Mossbarrow is on the lower path.
- With the water in the town [all five lamps burn](brassleaf-night-with-water.png).
- The farms west of the town have the same hour and the same rain: [night](farms-night.png), [rain](farms-rain.png).
- A glowing familiar [lights the way there, too](farms-night-glow.png).
- [Rings on the pool](pool-rain.png), and [a glowing familiar](pool-night-glow.png) at night.
- [The sanctuary in the evening](sanctuary-evening.png),
  [at night with a glowing familiar](sanctuary-night-glow.png), and [the bed asks](bed.png).
- [The same rain](fernwood-rain-less-movement.png) with Shaking and Flashes off: no falling drops.

## What the tests hold

`tests/test_time_and_weather.gd`: each day has a morning, an evening, a night and a shower;
everybody is there on each of eight days for at least 100 seconds; nobody who comes only at
night or in the rain is needed for anything; nine places of the story answer with the same
words by day, in the evening rain and in the night rain; the save brings back the hour and
the rain; the bed leads to the morning or the evening, and its first answer changes nothing;
in every second of four days creatures have a contrast of at least 2 to 1 against the
forest floor, and paths of at least 1.4 to 1; the setting stops drops, flashes and shivers, and holds
after a restart.

## The web build before and after

Processor seconds for each minute of play, in a browser that draws without a graphics
card, at 1280 x 720. In every row both builds ran at the same time, so that whatever
else the computer did met both: main by day, and this change at the hour of the row.
From row to row the numbers are not comparable, because the computer was busy with
other work.

| Scene | Main, by day | This change | Pictures per second, both |
| --- | --- | --- | --- |
| Town, day | 42 | 50 | 8 |
| Town, night | 56 | 46 | 8 |
| Town, rain | 93 | 97 | 8 |
| Town, rain at night | 109 | 106 | 9 |
| Walking in the forest, day | 127 | 130 | 9 |
| Walking in the forest, night | 88 | 86 | 8 |
| Walking in the forest, rain | 68 | 62 | 8 |
| Walking in the forest, rain at night | 39 | 40 | 8 |

The build is no slower: the change is 10 lower to 8 higher, up in four rows, down in four.
The download grows by 30 kB. By day there is no shade at all; at night only the squares of
the shade that some light reaches look up lamps.

`tests/play/play_story.py linux` plays the whole story to its end over several of these
days, without knowing of the time.
