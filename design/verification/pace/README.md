# Fair stages, wild levels by place and the pace of growing

All numbers come from the real battle engine and the real EXP rules. "Before" is the
state before this change, measured with the same simulations.

| Test | What it plays |
| --- | --- |
| `tests/test_route_balance.gd` | the way from Ampust alone to Antlermoth, 30 routes for each number |
| `tests/test_encounter_balance.gd` | Corin and Antlermoth, 200 battles for each number |
| `tests/test_move_balance.gd` | each creature with all its moves against each of the six species |

The *sensible* player strikes with what works best, changes places, uses Instincts and
goes back to the clinic in time. The *careless* one strikes with any technique, never
does the rest and only heals by losing. No person has been timed; see "Minutes".

## What was wrong

- An attack stage scaled the statistic. At stage -3 a technique that dealt 16 dealt 2.
- Every wild creature was at level 4. With three creatures it took 14 wild battles,
  most of them with somebody met before, until Corin was beaten two times in three.
- Whoever befriended everybody was done after five wild battles: nobody was left to
  battle. The first new move came with the eighth battle and nothing ever evolved.
- Some moves were not worth a turn (below).

## Attack stages

The share that is left of a technique's damage, for an attacker and a defender of the
same strength (power 9 deals 16 at an advantage):

| Stage | Weak technique before | Strong technique before | Every technique now |
| --- | --- | --- | --- |
| -3 | 12 % | 27 % | 40 % |
| -2 | 12 % | 38 % | 50 % |
| -1 | 31 % | 58 % | 67 % |
| +1 | 200 % | 162 % | 150 % |
| +2 | 300 % | 223 % | 200 % |
| +3 | 400 % | 285 % | 250 % |

## Levels by place

| Place | Before | Now |
| --- | --- | --- |
| Mossling, by the path | 4 | 3 to 4 |
| the next Mossling | 4 | 4 to 5 |
| Srmimilghel | 4 | 4 to 6 |
| Cindervole | 4 | 4 to 6 |
| the next Cindervole | nobody | 5 to 7 |
| Brackenewt, joins at the pool | 4 | 5 |
| Gloamoth, by the Hollow | 4 | 5 to 7 |
| the next Gloamoth | nobody | 6 to 8 |
| Antlermoth | 10 | 13 |
| Corin | 6, 5, 6 | the same |

EXP for each level of the opponent: 140 before, 170 now. What a level needs is as before.

## Wild battles until two wins in three

| Creatures | Player | Corin before | now | then Antlermoth before | now |
| --- | --- | --- | --- | --- | --- |
| 2 | sensible | 16 | 7 | 11 | 10 |
| 3 | sensible | 14 | 7 | 9 | 7 |
| 2 | careless | more than 16 | 15 | more than 16 | more than 16 |
| 3 | careless | more than 16 | 15 | more than 16 | more than 16 |

Antlermoth is counted with the EXP that beating Corin brings.

### 2 creatures, sensible

| Wild battles | Average level before | now | Corin won before | now | then Antlermoth before | now |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 4.5 | 4.5 | 0 % | 0 % | 0 % | 0 % |
| 2 | 4.5 | 4.5 | 0 % | 0 % | 10 % | 50 % |
| 3 | 4.6 | 5.0 | 0 % | 0 % | 10 % | 50 % |
| 4 | 4.9 | 5.2 | 0 % | 0 % | 10 % | 50 % |
| 5 | 5.3 | 5.6 | 0 % | 3 % | 10 % | 50 % |
| 6 | 5.6 | 6.0 | 3 % | 53 % | 10 % | 50 % |
| 7 | 5.7 | 6.1 | 3 % | 77 % | 10 % | 50 % |
| 8 | 5.9 | 6.6 | 3 % | 80 % | 10 % | 50 % |
| 9 | 6.2 | 6.9 | 10 % | 90 % | 20 % | 63 % |
| 10 | 6.6 | 7.1 | 13 % | 90 % | 50 % | 90 % |
| 11 | 6.7 | 7.4 | 13 % | 93 % | 67 % | 87 % |
| 12 | 6.8 | 7.8 | 27 % | 93 % | 83 % | 90 % |
| 13 | 7.0 | 8.1 | 33 % | 100 % | 90 % | 93 % |
| 14 | 7.1 | 8.4 | 33 % | 100 % | 100 % | 97 % |
| 15 | 7.5 | 8.6 | 57 % | 100 % | 100 % | 100 % |
| 16 | 7.7 | 8.9 | 87 % | 100 % | 100 % | 100 % |

### 3 creatures, sensible

| Wild battles | Average level before | now | Corin won before | now | then Antlermoth before | now |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 4.4 | 4.2 | 0 % | 0 % | 7 % | 0 % |
| 2 | 4.3 | 4.2 | 0 % | 0 % | 17 % | 23 % |
| 3 | 4.4 | 4.3 | 0 % | 7 % | 30 % | 50 % |
| 4 | 4.7 | 4.8 | 0 % | 17 % | 30 % | 57 % |
| 5 | 5.1 | 5.2 | 0 % | 17 % | 30 % | 57 % |
| 6 | 5.2 | 5.5 | 0 % | 37 % | 30 % | 57 % |
| 7 | 5.4 | 5.8 | 0 % | 80 % | 30 % | 80 % |
| 8 | 5.6 | 6.0 | 20 % | 93 % | 53 % | 100 % |
| 9 | 5.9 | 6.5 | 20 % | 100 % | 73 % | 100 % |
| 10 | 6.1 | 6.7 | 20 % | 100 % | 83 % | 100 % |
| 11 | 6.3 | 7.0 | 37 % | 100 % | 100 % | 100 % |
| 12 | 6.5 | 7.4 | 57 % | 100 % | 100 % | 100 % |
| 13 | 6.7 | 7.6 | 53 % | 100 % | 100 % | 100 % |
| 14 | 6.8 | 7.8 | 90 % | 100 % | 100 % | 100 % |
| 15 | 7.0 | 8.3 | 77 % | 100 % | 100 % | 100 % |
| 16 | 7.3 | 8.5 | 93 % | 100 % | 100 % | 100 % |

### 2 creatures, careless

| Wild battles | Average level before | now | Corin won before | now | then Antlermoth before | now |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 4.5 | 4.5 | 0 % | 0 % | 3 % | 0 % |
| 2 | 4.5 | 4.5 | 0 % | 0 % | 0 % | 0 % |
| 3 | 4.5 | 4.7 | 0 % | 0 % | 0 % | 0 % |
| 4 | 4.6 | 4.9 | 0 % | 0 % | 7 % | 3 % |
| 5 | 5.0 | 5.2 | 0 % | 7 % | 3 % | 0 % |
| 6 | 5.1 | 5.3 | 0 % | 0 % | 3 % | 7 % |
| 7 | 5.3 | 5.6 | 0 % | 10 % | 10 % | 10 % |
| 8 | 5.4 | 5.8 | 0 % | 13 % | 7 % | 17 % |
| 9 | 5.6 | 6.0 | 0 % | 7 % | 3 % | 17 % |
| 10 | 5.8 | 6.2 | 0 % | 10 % | 7 % | 17 % |
| 11 | 5.8 | 6.4 | 0 % | 30 % | 10 % | 13 % |
| 12 | 5.9 | 6.5 | 0 % | 40 % | 7 % | 20 % |
| 13 | 6.1 | 6.7 | 0 % | 47 % | 3 % | 20 % |
| 14 | 6.2 | 6.9 | 17 % | 53 % | 10 % | 20 % |
| 15 | 6.4 | 7.2 | 7 % | 77 % | 27 % | 30 % |
| 16 | 6.5 | 7.4 | 10 % | 87 % | 40 % | 40 % |

### 3 creatures, careless

| Wild battles | Average level before | now | Corin won before | now | then Antlermoth before | now |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 4.4 | 4.2 | 0 % | 0 % | 10 % | 0 % |
| 2 | 4.3 | 4.2 | 0 % | 0 % | 10 % | 0 % |
| 3 | 4.4 | 4.4 | 0 % | 0 % | 7 % | 3 % |
| 4 | 4.5 | 4.6 | 0 % | 3 % | 13 % | 10 % |
| 5 | 4.7 | 4.9 | 0 % | 0 % | 20 % | 7 % |
| 6 | 4.9 | 5.0 | 0 % | 10 % | 20 % | 20 % |
| 7 | 5.1 | 5.2 | 0 % | 7 % | 10 % | 13 % |
| 8 | 5.1 | 5.5 | 0 % | 7 % | 10 % | 17 % |
| 9 | 5.2 | 5.7 | 0 % | 10 % | 13 % | 30 % |
| 10 | 5.3 | 5.9 | 0 % | 27 % | 33 % | 27 % |
| 11 | 5.6 | 6.1 | 7 % | 30 % | 40 % | 37 % |
| 12 | 5.7 | 6.4 | 3 % | 53 % | 43 % | 27 % |
| 13 | 5.9 | 6.5 | 3 % | 50 % | 50 % | 47 % |
| 14 | 5.9 | 6.7 | 0 % | 63 % | 57 % | 37 % |
| 15 | 6.0 | 6.9 | 0 % | 83 % | 50 % | 63 % |
| 16 | 6.1 | 7.1 | 7 % | 93 % | 50 % | 63 % |

## Whole play-throughs

Everybody may join; after a defeat the player meets two more creatures and tries again.
The middle of 30 routes and, in brackets, the tenth from below and from above.

| | Sensible before | now | Careless before | now |
| --- | --- | --- | --- | --- |
| Finished | 30 of 30 | 30 of 30 | 30 of 30 | 30 of 30 |
| Wild battles | 5 (4 to 5) | 8 (6 to 10) | 5 (5 to 6) | 13 (9 to 15) |
| All battles | 9 (7 to 10) | 13 (10 to 16) | 13 (11 to 17) | 21 (15 to 24) |
| Wild ones before Corin | 5 (4 to 5) | 4 (4 to 6) | 5 (5 to 6) | 9 (7 to 13) |
| Wild ones with somebody met before | 0 (0 to 0) | 1 (0 to 3) | 0 (0 to 1) | 6 (2 to 8) |
| Battles lost | 2 (1 to 3) | 3 (2 to 4) | 6 (4 to 10) | 6 (4 to 7) |
| First new move, after battle | 8 (6 to 9) | 5 (4 to 5) | 11 (9 to 15) | 4 (4 to 7) |
| First evolution, after battle | none (none to none) | 9 (6 to none) | none (none to none) | 16 (11 to 23) |
| Average level at the end | 5 (5 to 5) | 7 (6 to 7) | 5 (4 to 5) | 7 (7 to 8) |
| Minutes, estimated | 51 (42 to 57) | 63 (49 to 78) | 60 (47 to 76) | 72 (52 to 80) |

**Minutes** are an estimate, not a measurement: 1.2 seconds for each line the battle
screen shows, 6 to choose a move, 50 to find a creature and read the summary, 60 for a
visit to the clinic, and 20 minutes for the story and everything that is not a battle.
Only a person playing can confirm them.

## Corin and Antlermoth

At the levels players arrive with now (before: every party at level 6 to 8).

| Creatures | Player | Corin before | now | Antlermoth before | now |
| --- | --- | --- | --- | --- | --- |
| 1 | sensible | 0 % | 0 % | 0 % | 0 % |
| 2 | sensible | 34 % | 25 % | 44 % | 34 % |
| 3 | sensible | 89 % | 74 % | 89 % | 71 % |
| 4 | sensible | 100 % | 95 % | 100 % | 93 % |
| 3 | heedless | 89 % | 74 % | 76 % | 43 % |
| 3 | random | 15 % | 13 % | 55 % | 19 % |

*Heedless* is sensible but strikes Antlermoth while it waits for a blow.

## Moves

A search looks for the best line of play. *Share* is how many of its turns a move
takes, *lost* how much worse the result is without it, as a part of all HP. The
opponent never switches by choice, so the bonus of the three techniques that punish a
switch never works for a player. Without it Undertow was a weaker Pond Slap, Stalking
Shade the same as Dusk Wing, and Swarm Descent hardly better than Locust Rasp.

| Move | Change |
| --- | --- |
| Undertow | power 8 to 11 |
| Stalking Shade | power 9 to 11 |
| Swarm Descent | power 9 to 11, learned at level 6 instead of 7 |
| Shed Husk | also raises attack by one stage |
| Weighing Gaze | the next technique hits three times as hard instead of twice |
| Moss Poultice | restores 25 % instead of 15 % |

No move was always best. The largest share was 62 % (Quarry Fall) before and is 55 % (Leaf Flick) now.

| Creature | Move | Share before | now | Used against, before | now | Lost before | now |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Ampust | Wraith Pounce | 53 % | 44 % | 5 of 6 | 5 of 6 | 0.36 | 0.10 |
| Ampust | Locust Rasp | 26 % | 6 % | 3 of 6 | 1 of 6 | 0.20 | 0.00 |
| Ampust | Tomb Dust | 11 % | 6 % | 2 of 6 | 1 of 6 | 0.12 | 0.01 |
| Ampust | Shed Husk | 0 % | 22 % | 0 of 6 | 3 of 6 | 0.00 | 0.14 |
| Ampust | Swarm Descent | 5 % | 11 % | 1 of 6 | 2 of 6 | 0.00 | 0.05 |
| Ampust | Weighing Gaze | 5 % | 11 % | 1 of 6 | 2 of 6 | 0.05 | 0.05 |
| Brackenewt | Pond Slap | 37 % | 10 % | 3 of 6 | 2 of 6 | 0.03 | 0.00 |
| Brackenewt | Reed Lash | 39 % | 31 % | 3 of 6 | 2 of 6 | 0.17 | 0.10 |
| Brackenewt | Brook Spout | 11 % | 19 % | 2 of 6 | 3 of 6 | 0.07 | 0.08 |
| Brackenewt | Still Pool | 3 % | 5 % | 1 of 6 | 1 of 6 | 0.01 | 0.04 |
| Brackenewt | Undertow | 5 % | 24 % | 2 of 6 | 2 of 6 | 0.00 | 0.13 |
| Brackenewt | Spring Sip | 5 % | 12 % | 1 of 6 | 2 of 6 | 0.00 | 0.06 |
| Cindervole | Ember Nip | 3 % | 13 % | 1 of 6 | 2 of 6 | 0.00 | 0.00 |
| Cindervole | Soot Kick | 42 % | 13 % | 6 of 6 | 3 of 6 | 0.37 | 0.01 |
| Cindervole | Scamper | 9 % | 9 % | 2 of 6 | 1 of 6 | 0.00 | 0.00 |
| Cindervole | Stoke | 27 % | 9 % | 5 of 6 | 2 of 6 | 0.23 | 0.04 |
| Cindervole | Firebox Breath | 6 % | 43 % | 1 of 6 | 3 of 6 | 0.02 | 0.03 |
| Cindervole | Flue Gust | 12 % | 13 % | 3 of 6 | 2 of 6 | 0.07 | 0.09 |
| Gloamoth | Dusk Wing | 19 % | 38 % | 3 of 6 | 4 of 6 | 0.00 | 0.00 |
| Gloamoth | Scale Dust | 37 % | 21 % | 4 of 6 | 2 of 6 | 0.18 | 0.06 |
| Gloamoth | Lamp Rush | 4 % | 4 % | 1 of 6 | 1 of 6 | 0.00 | 0.05 |
| Gloamoth | Lullwing | 11 % | 8 % | 2 of 6 | 2 of 6 | 0.07 | 0.00 |
| Gloamoth | Stalking Shade | 19 % | 21 % | 2 of 6 | 3 of 6 | 0.03 | 0.12 |
| Gloamoth | Night Draught | 11 % | 8 % | 1 of 6 | 1 of 6 | 0.03 | 0.06 |
| Mossling | Leaf Flick | 41 % | 55 % | 5 of 6 | 4 of 6 | 0.10 | 0.10 |
| Mossling | Burr Toss | 7 % | 12 % | 3 of 6 | 4 of 6 | 0.05 | 0.06 |
| Mossling | Stump Bump | 12 % | 7 % | 2 of 6 | 2 of 6 | 0.02 | 0.03 |
| Mossling | Dew Rest | 17 % | 5 % | 3 of 6 | 2 of 6 | 0.03 | 0.00 |
| Mossling | Ivy Snare | 22 % | 7 % | 3 of 6 | 2 of 6 | 0.00 | 0.01 |
| Mossling | Moss Poultice | 0 % | 14 % | 0 of 6 | 3 of 6 | 0.00 | 0.00 |
| Srmimilghel | Loam Shove | 7 % | 14 % | 3 of 6 | 3 of 6 | 0.00 | 0.00 |
| Srmimilghel | Gravel Spit | 3 % | 13 % | 2 of 6 | 4 of 6 | 0.01 | 0.03 |
| Srmimilghel | Sinkhole Grip | 7 % | 8 % | 3 of 6 | 3 of 6 | 0.01 | 0.02 |
| Srmimilghel | Settle In | 12 % | 9 % | 4 of 6 | 3 of 6 | 0.09 | 0.04 |
| Srmimilghel | Quarry Fall | 62 % | 44 % | 6 of 6 | 6 of 6 | 0.42 | 0.19 |
| Srmimilghel | Deep Rest | 10 % | 13 % | 4 of 6 | 3 of 6 | 0.15 | 0.10 |
| Kilnvole | Ember Nip | 13 % | 5 % | 3 of 6 | 1 of 6 | 0.00 | 0.01 |
| Kilnvole | Soot Kick | 34 % | 15 % | 5 of 6 | 2 of 6 | 0.21 | 0.00 |
| Kilnvole | Firebox Breath | 9 % | 35 % | 1 of 6 | 3 of 6 | 0.00 | 0.08 |
| Kilnvole | Stoke | 19 % | 15 % | 4 of 6 | 3 of 6 | 0.13 | 0.12 |
| Kilnvole | Kiln Burst | 13 % | 25 % | 2 of 6 | 3 of 6 | 0.00 | 0.04 |
| Kilnvole | Bank the Fire | 13 % | 5 % | 2 of 6 | 1 of 6 | 0.02 | 0.07 |
| Mirewarden | Pond Slap | 34 % | 39 % | 6 of 6 | 5 of 6 | 0.13 | 0.02 |
| Mirewarden | Reed Lash | 6 % | 12 % | 2 of 6 | 2 of 6 | 0.00 | 0.01 |
| Mirewarden | Brook Spout | 13 % | 3 % | 5 of 6 | 1 of 6 | 0.08 | 0.00 |
| Mirewarden | Still Pool | 11 % | 6 % | 2 of 6 | 2 of 6 | 0.07 | 0.01 |
| Mirewarden | Mire Heave | 13 % | 21 % | 4 of 6 | 3 of 6 | 0.01 | 0.00 |
| Mirewarden | Clear Water | 23 % | 18 % | 4 of 6 | 4 of 6 | 0.20 | 0.14 |
| Mossbarrow | Leaf Flick | 25 % | 25 % | 4 of 6 | 3 of 6 | 0.04 | 0.04 |
| Mossbarrow | Burr Toss | 26 % | 31 % | 5 of 6 | 5 of 6 | 0.00 | 0.05 |
| Mossbarrow | Ivy Snare | 8 % | 12 % | 3 of 6 | 3 of 6 | 0.00 | 0.00 |
| Mossbarrow | Dew Rest | 4 % | 4 % | 2 of 6 | 1 of 6 | 0.01 | 0.00 |
| Mossbarrow | Barrow Slam | 26 % | 19 % | 5 of 6 | 3 of 6 | 0.15 | 0.10 |
| Mossbarrow | Old Growth | 11 % | 10 % | 3 of 6 | 4 of 6 | 0.01 | 0.06 |

## Pictures

From the running game (`tests/tools/capture_pace.gd`): `near-the-town.png`,
`near-the-hollow.png` and `guardian.png` show the levels 3, 5 and 13.
