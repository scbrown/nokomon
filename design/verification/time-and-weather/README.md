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
- The lane west of the town has the same hour and the same rain: [night](lane-night.png), [rain](lane-rain.png).
- [Rings on the pool](pool-rain.png), and [a glowing familiar](pool-night-glow.png) at night.
- [The sanctuary in the evening](sanctuary-evening.png), and [the bed asks](bed.png).
- [The same rain](fernwood-rain-less-movement.png) with Shaking and Flashes off: no falling drops.

## What the tests hold

`tests/test_time_and_weather.gd`: each day has a morning, an evening, a night and a shower;
everybody is there on each of eight days for at least 100 seconds; nobody who comes only at
night or in the rain is needed for anything; eight places of the story answer with the same
words by day, in the evening rain and in the night rain; the save brings back the hour and
the rain; the bed leads to the morning or the evening, and its first answer changes nothing;
in every second of four days creatures have a contrast of at least 2 to 1 against the
forest floor, and paths of at least 1.4 to 1; the setting stops drops, flashes and shivers, and holds
after a restart.
