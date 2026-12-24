# The rain and the night, heard and in battle

**Nobody has listened to these sounds.** They were written and measured by an agent that
cannot hear, and no test can tell whether rain sounds like rain. A person has to listen:
to the seven sounds alone, and in the game during a shower, at night, and in the clinic
while it rains.

## The new sounds

| Sound | What it is meant to be | Seconds | Peak dB | Loudest 50 ms dB | Average dB | Above 2500 Hz |
| --- | --- | --- | --- | --- | --- | --- |
| `places/rain_light` | single drops on leaves, a thin hush behind them | 10.00 | -23.5 | -35.0 | -37.6 | 15.9 % |
| `places/rain_strong` | the rush of a downpour, on top of the light rain | 10.00 | -21.0 | -31.0 | -32.8 | 11.0 % |
| `places/drops` | drops from the leaves after a shower | 10.00 | -27.4 | -36.0 | -48.2 | 3.0 % |
| `places/night_town` | crickets by the wall, a sign that creaks, a gate | 10.00 | -24.7 | -34.0 | -37.9 | 2.0 % |
| `places/night_fernwood` | crickets near and far, and an owl that asks once | 10.00 | -25.1 | -34.0 | -40.5 | 2.7 % |
| `world/evening` | the last bird of the day, over a soft harmonium | 2.00 | -17.3 | -25.0 | -28.2 | 0.1 % |
| `world/morning` | the first bird, and leaves that stir | 2.00 | -17.0 | -25.0 | -29.3 | 0.8 % |

Levels are in dB below full scale. `scripts/make_sounds.py` makes all of them; those in
`places/` are loops. For comparison, `places/fernwood` by day has -33.0 dB in its loudest
50 ms and 15.0 % above 2500 Hz. The files add 1.3 MB to the repository.

## Battles

From the running game at 1280 x 720, with `tests/tools/capture_battle_hours.gd`.

| | Brassleaf | Fernwood |
| --- | --- | --- |
| Day, as before | ![](town-day.png) | ![](forest-day.png) |
| Morning | ![](town-morning.png) | ![](forest-morning.png) |
| Evening | ![](town-evening.png) | ![](forest-evening.png) |
| Night | ![](town-night.png) | ![](forest-night.png) |
| Rain | ![](town-rain.png) | ![](forest-rain.png) |
| Rain at night | ![](town-night-rain.png) | ![](forest-night-rain.png) |

- [The same rain](forest-rain-calm.png) with Shaking and Flashes off: rings, but no drops.
- [The Hollow](hollow-night-rain.png) in a rainy night looks as by day.
- [A wider window](wide-night.png): the picture goes on beside the view in the same light.

## Contrast

For every second row of a creature's picture, both ends of the row are compared with what
is behind them: the most different of its outer eight pixels counts, which mostly is its
outline. The number is the median, from the side where it is lower. "Lowest" is over the
lights of four whole days in steps of 30 seconds.

| Creature | Town, day | Town, lowest | Fernwood, day | Fernwood, lowest |
| --- | --- | --- | --- | --- |
| Ampust | 3.39 | 3.25 | 3.44 | 3.29 |
| Antlermoth | 2.62 | 2.53 | 2.72 | 2.67 |
| Brackenewt | 2.87 | 2.81 | 2.62 | 2.60 |
| Cindervole | 2.62 | 2.51 | 2.62 | 2.51 |
| Galewit | 2.62 | 2.51 | 2.76 | 2.65 |
| Gloamoth | 3.59 | 3.52 | 2.62 | 2.51 |
| Kilnvole | 2.62 | 2.51 | 2.62 | 2.51 |
| Lambcap | 2.62 | 2.51 | 2.62 | 2.51 |
| Levinback | 2.85 | 2.80 | 2.62 | 2.51 |
| Mirewarden | 2.87 | 2.81 | 2.87 | 2.81 |
| Mossbarrow | 2.62 | 2.51 | 2.62 | 2.60 |
| Mossling | 2.62 | 2.51 | 2.62 | 2.51 |
| Ringram | 3.08 | 3.01 | 2.62 | 2.51 |
| Sparchin | 2.62 | 2.51 | 2.85 | 2.80 |
| Srmimilghel | 4.44 | 4.36 | 4.18 | 4.08 |

The least readable creature goes from 2.62 to 2.51. The largest loss is that of Mirewarden
on one side of Fernwood, a fifth: from 3.58 to 2.85. In the plain light of the night,
without the lighter ground around the two, the lowest was 1.69.

Letters lie on opaque frames in front of the picture: 9.1 to 1 on the opponent's card and
12.4 to 1 on the player's, at every hour.

## The lane and the journal

| Without the glow | With it |
| --- | --- |
| ![](lane-night.png) | ![](lane-night-glow.png) |

| Seen asleep and in the rain, never watched | Watched, and seen at night |
| --- | --- |
| ![](hours-1-asleep-and-in-the-rain.png) | ![](hours-2-gentle-at-night.png) |

In these two pages the facts were set by the script. `tests/test_field_journal.gd` sees
the creatures in the world at the right hour and reads the same words.

## At the farms

The farms came after these measurements. Battles there have the [evening](farms-evening.png)
and [a rainy night](farms-night-rain.png), too. The least readable creature has a contrast of
2.76 to 1 by day and 2.63 at its worst hour. Antlermoth loses half of its contrast there,
but keeps 3.5 to 1. So the test allows a larger loss as long as at least 3 to 1 is left.
