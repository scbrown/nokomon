# Every move is the best one somewhere

`tests/test_move_balance.gd` and the files named after it prove it, without a seed. What that
means, and what it does not, stands in
[Battle rules](../../../docs/book/src/making/battle-rules.md#what-the-tests-prove).

## Before

The test tried lines of play at random from one seed. The same test from six seeds, with
nothing changed but that Swarm Descent strikes first:

| Seed | Moves that it called worthless |
| --- | --- |
| 1, the one in the test | Still Pool of Brackenewt, Ivy Snare of Mossbarrow |
| 2 | Tomb Dust of Ampust, Scamper of Cindervole, Lullwing of Gloamoth |
| 3 | Tomb Dust, Scamper |
| 4 | Tomb Dust, Still Pool, Scamper, Lullwing |
| 5 | Tomb Dust, Scamper |
| 6 | none |

None of them is worthless; see the table below. The one that was, it never named.

## The one move that was never the best

Swarm Descent of Ampust. It had the power of Wraith Pounce, 11, and its other effect waits for a
switch. All 608 duels of Ampust from level 6 to 13 were searched to the end, against all 19
creatures, each side fresh or at half HP: none needed it.

| Change | Duels at level 6 to 8 that need it | Three against Corin | Against Antlermoth | Corin after the old path: through, around, lane |
| --- | --- | --- | --- | --- |
| none | 0 of 228 | 66 % | 63 % | 69, 72, 81 % |
| power 12 | 69 of 228, 5 not searched to the end | 68 % | 58 %, too low | 53, 68, 78 %, too low |
| strikes first | 45 of 228 | 66 % | 74 % | 69, 72, 83 % |

So it strikes first. The ranges of `test_encounter_balance.gd` and `test_route_balance.gd` are
as they were, and both tests pass.

![Swarm Descent among the techniques](swarm-descent.png)

## The proof for each move

The result is the part of its HP that the winner has left, less than 0 for a loss, and the number of
turns. "Not so soon" means that without the move no duel ends as early. The HP at the start is that
of the creature, then of its opponent.

| Creature | Move | Power | Best against | At level | HP at the start | Result | Without it |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Ampust | Wraith Pounce | 11 | Ampust | 5 | 100 %, 100 % | 0.50 in 3 | 0.35 |
| Ampust | Locust Rasp | 8 | Cindervole | 5 | 100 %, 100 % | 0.72 in 3 | 0.55 |
| Ampust | Tomb Dust | 7 | Frazel | 5 | 100 %, 100 % | 0.10 in 4 | -0.62 |
| Ampust | Shed Husk | Instinct | Mossling | 5 | 100 %, 100 % | 0.93 in 2 | 0.82 |
| Ampust | Swarm Descent | 11 | Frazel | 6 | 100 %, 100 % | 0.38 in 3 | -0.17 |
| Ampust | Weighing Gaze | Instinct | Brackenewt | 10 | 100 %, 100 % | -0.39 in 2 | -0.59 |
| Brackenewt | Pond Slap | 9 | Ampust | 5 | 100 %, 100 % | 0.75 in 1 | not so soon |
| Brackenewt | Reed Lash | 8 | Mossbarrow | 5 | 100 %, 100 % | -0.81 in 3 | not so soon |
| Brackenewt | Brook Spout | 6 | Cindervole | 5 | 100 %, 100 % | 1.00 in 2 | not so soon |
| Brackenewt | Still Pool | Instinct | Cindervole | 5 | 50 %, 50 %, Scorched | 0.30 in 3 | 0.27 |
| Brackenewt | Undertow | 11 | Ampust | 6 | 100 %, 100 % | 0.85 in 1 | not so soon |
| Brackenewt | Spring Sip | Instinct | Ampust | 8 | 50 %, 25 % | 0.64 in 2 | 0.50 |
| Cindervole | Ember Nip | 9 | Frazel | 5 | 100 %, 100 % | 0.37 in 2 | 0.05 |
| Cindervole | Soot Kick | 7 | Ampust | 5 | 100 %, 100 % | 0.45 in 4 | 0.16 |
| Cindervole | Scamper | 6 | Sparchin | 5 | 100 %, 50 % | 0.71 in 3 | not so soon |
| Cindervole | Stoke | Instinct | Kilnvole | 5 | 100 %, 50 % | -0.15 in 3 | -0.20 |
| Cindervole | Firebox Breath | 7 | Mossling | 6 | 100 %, 100 % | 0.82 in 3 | 0.78 |
| Cindervole | Flue Gust | 10 | Mirewarden | 8 | 100 %, 100 % | -0.65 in 3 | -0.90 |
| Gloamoth | Dusk Wing | 9 | Ampust | 5 | 100 %, 100 % | 0.50 in 3 | -0.40 |
| Gloamoth | Scale Dust | 6 | Brackenewt | 5 | 100 %, 100 % | 0.21 in 4 | -0.32 |
| Gloamoth | Lamp Rush | 7 | Antlermoth | 5 | 100 %, 100 % | -0.67 in 3 | -0.77 |
| Gloamoth | Lullwing | Instinct | Drovewyrm | 5 | 100 %, 50 % | 0.82 in 3 | 0.71 |
| Gloamoth | Stalking Shade | 11 | Ampust | 6 | 100 %, 50 % | 1.00 in 2 | 0.50 |
| Gloamoth | Night Draught | 10 | Brackenewt | 9 | 100 %, 100 % | 0.26 in 3 | -0.27 |
| Mossling | Leaf Flick | 9 | Ampust | 5 | 100 %, 100 % | -0.78 in 2 | -0.82 |
| Mossling | Burr Toss | 7 | Cindervole | 5 | 100 %, 100 % | -0.32 in 4 | -0.53 |
| Mossling | Stump Bump | 8 | Cindervole | 5 | 100 %, 100 % | -0.32 in 4 | -0.53 |
| Mossling | Dew Rest | Instinct | Brackenewt | 5 | 50 %, 25 % | 0.79 in 5 | 0.50 |
| Mossling | Ivy Snare | 7 | Brackenewt | 6 | 100 %, 50 % | 1.00 in 4 | 0.82 |
| Mossling | Moss Poultice | Instinct | Gloamoth | 7 | 50 %, 50 %, Scorched | -0.33 in 2 | -0.38 |
| Srmimilghel | Loam Shove | 10 | Sparchin | 5 | 100 %, 100 % | 0.78 in 2 | not so soon |
| Srmimilghel | Gravel Spit | 6 | Sparchin | 5 | 100 %, 100 % | 0.78 in 2 | 0.57 |
| Srmimilghel | Sinkhole Grip | 6 | Tarrier | 5 | 100 %, 50 % | 0.83 in 3 | 0.72 |
| Srmimilghel | Settle In | Instinct | Levinback | 5 | 100 %, 100 % | 0.41 in 4 | 0.30 |
| Srmimilghel | Quarry Fall | 14 | Sparchin | 7 | 100 %, 100 % | 0.88 in 3 | 0.80 |
| Srmimilghel | Deep Rest | Instinct | Sparchin | 9 | 50 %, 25 % | 0.93 in 8 | 0.50 |
| Kilnvole | Ember Nip | 9 | Gloamoth | 8 | 100 %, 50 % | 0.81 in 2 | 0.67 |
| Kilnvole | Soot Kick | 7 | Frazel | 8 | 100 %, 100 % | 0.62 in 2 | 0.56 |
| Kilnvole | Firebox Breath | 7 | Mossbarrow | 8 | 100 %, 100 % | 0.69 in 4 | 0.52 |
| Kilnvole | Stoke | Instinct | Ampust | 8 | 100 %, 100 % | 0.83 in 3 | 0.67 |
| Kilnvole | Kiln Burst | 14 | Ampust | 9 | 100 %, 100 % | 0.83 in 2 | not so soon |
| Kilnvole | Bank the Fire | Instinct | Frazel | 12 | 100 %, 100 % | 0.78 in 3 | 0.67 |
| Mirewarden | Pond Slap | 9 | Ampust | 8 | 100 %, 100 % | 0.93 in 1 | not so soon |
| Mirewarden | Reed Lash | 8 | Brackenewt | 8 | 100 %, 100 % | 0.75 in 4 | not so soon |
| Mirewarden | Brook Spout | 6 | Cindervole | 8 | 100 %, 100 % | 1.00 in 2 | 0.75 |
| Mirewarden | Still Pool | Instinct | Ampust | 8 | 50 %, 50 %, Scorched | 0.43 in 2 | 0.42 |
| Mirewarden | Mire Heave | 12 | Levinback | 9 | 100 %, 100 % | 0.55 in 2 | not so soon |
| Mirewarden | Clear Water | Instinct | Ampust | 12 | 50 %, 25 % | 0.72 in 4 | 0.50 |
| Mossbarrow | Leaf Flick | 9 | Brackenewt | 7 | 100 %, 100 % | 1.00 in 3 | 0.92 |
| Mossbarrow | Burr Toss | 7 | Frazel | 7 | 100 %, 50 % | 0.46 in 4 | 0.37 |
| Mossbarrow | Ivy Snare | 7 | Brackenewt | 7 | 100 %, 100 % | 1.00 in 3 | 0.92 |
| Mossbarrow | Dew Rest | Instinct | Brackenewt | 7 | 50 %, 25 % | 0.96 in 3 | 0.50 |
| Mossbarrow | Barrow Slam | 12 | Sparchin | 8 | 100 %, 100 % | 1.00 in 3 | not so soon |
| Mossbarrow | Old Growth | Instinct | Brackenewt | 11 | 50 %, 25 % | 1.00 in 4 | 0.97 |
| Sparchin | Static Prick | 9 | Drovewyrm | 5 | 100 %, 100 % | 0.29 in 3 | -0.12 |
| Sparchin | Burr Toss | 7 | Srmimilghel | 5 | 100 %, 100 % | -0.46 in 3 | -0.74 |
| Sparchin | Rail Spark | 7 | Drovewyrm | 5 | 100 %, 100 % | 0.29 in 3 | -0.17 |
| Sparchin | Bristle | Instinct | Galewit | 5 | 100 %, 100 % | 0.39 in 4 | 0.21 |
| Sparchin | Near Thunder | 7 | Drovewyrm | 6 | 50 %, 100 % | 0.05 in 3 | -0.14 |
| Galewit | Tumbling Dive | 9 | Frazel | 5 | 100 %, 100 % | 0.40 in 3 | -0.08 |
| Galewit | Headwind | 7 | Cindervole | 5 | 100 %, 100 % | 1.00 in 2 | 0.78 |
| Galewit | Furrow Flick | 6 | Levinback | 5 | 100 %, 100 % | -0.48 in 2 | -0.75 |
| Galewit | Broken Wing | Instinct | Sparchin | 5 | 100 %, 100 % | 0.42 in 4 | 0.28 |
| Galewit | Gale Stoop | 13 | Brackenewt | 7 | 100 %, 100 % | 0.70 in 2 | not so soon |
| Frazel | Needle Coat | 8 | Brackenewt | 5 | 100 %, 100 % | 0.69 in 3 | not so soon |
| Frazel | Hoar Bite | 6 | Galewit | 5 | 100 %, 100 % | 0.54 in 3 | -0.20 |
| Frazel | Under the Ice | 8 | Cindervole | 5 | 100 %, 100 % | 0.31 in 2 | not so soon |
| Frazel | Black Ice | Instinct | Kilnvole | 5 | 100 %, 100 % | -0.35 in 2 | -0.48 |
| Frazel | Ice Drift | 12 | Brackenewt | 7 | 100 %, 100 % | 0.67 in 2 | not so soon |
| Levinback | Static Prick | 9 | Frazel | 8 | 100 %, 100 % | 0.70 in 3 | not so soon |
| Levinback | Burr Toss | 7 | Srmimilghel | 8 | 100 %, 100 % | -0.23 in 3 | -0.69 |
| Levinback | Near Thunder | 7 | Frazel | 8 | 100 %, 100 % | 0.70 in 3 | 0.54 |
| Levinback | Bristle | Instinct | Brackenewt | 8 | 100 %, 100 % | 0.64 in 3 | 0.52 |
| Levinback | Levin Bolt | 14 | Frazel | 9 | 100 %, 100 % | 0.79 in 3 | 0.56 |
| Levinback | Earthing | Instinct | Drovewyrm | 12 | 50 %, 50 %, Scorched | 0.22 in 2 | 0.16 |
| Lambcap | Puffball | 9 | Mossling | 5 | 100 %, 50 % | 1.00 in 3 | 0.86 |
| Lambcap | Stump Bump | 8 | Hodmadross | 5 | 100 %, 25 % | 1.00 in 5 | 0.30 |
| Lambcap | Bitter Cap | 6 | Ampust | 5 | 100 %, 50 % | 1.00 in 3 | 0.88 |
| Lambcap | Quiet Grazing | Instinct | Gloamoth | 5 | 50 %, 25 % | 0.19 in 2 | 0.09 |
| Lambcap | Fairy Ring | 7 | Mirewarden | 6 | 100 %, 25 % | 1.00 in 8 | 0.98 |
| Ringram | Puffball | 9 | Mossling | 7 | 100 %, 50 % | 1.00 in 3 | 0.95 |
| Ringram | Stump Bump | 8 | Hodmadross | 7 | 100 %, 25 % | 1.00 in 5 | 0.93 |
| Ringram | Fairy Ring | 7 | Tarrier | 7 | 100 %, 50 % | 1.00 in 6 | 0.95 |
| Ringram | Quiet Grazing | Instinct | Gloamoth | 7 | 50 %, 25 % | 0.32 in 3 | 0.27 |
| Ringram | Shelf Charge | 12 | Ampust | 9 | 100 %, 50 % | 1.00 in 3 | 0.95 |
| Ringram | Night Growth | Instinct | Lambcap | 12 | 50 %, 25 % | 1.00 in 4 | 0.79 |
| Drovewyrm | Path Press | 8 | Brackenewt | 5 | 100 %, 100 % | 0.71 in 3 | not so soon |
| Drovewyrm | Gravel Spit | 6 | Levinback | 5 | 100 %, 100 % | 0.08 in 3 | -0.55 |
| Drovewyrm | Herd Back | 7 | Frazel | 5 | 100 %, 100 % | 0.42 in 4 | -0.13 |
| Drovewyrm | Long Look | Instinct | Cindervole | 5 | 100 %, 100 % | 0.96 in 4 | 0.90 |
| Drovewyrm | Wear Smooth | 12 | Cindervole | 10 | 100 %, 100 % | 0.91 in 2 | not so soon |
| Drovewyrm | Cast Skin | Instinct | Sparchin | 12 | 50 %, 25 % | 0.53 in 3 | 0.21 |
| Hodmadross | Slag Glass | 8 | Brackenewt | 5 | 100 %, 100 % | 0.64 in 4 | not so soon |
| Hodmadross | Slick Trail | 6 | Ampust | 5 | 100 %, 100 % | 0.87 in 3 | not so soon |
| Hodmadross | Shell Roll | 9 | Levinback | 5 | 100 %, 100 % | 0.42 in 3 | not so soon |
| Hodmadross | Take It In | Instinct | Sparchin | 5 | 100 %, 100 % | 0.78 in 2 | 0.73 |
| Hodmadross | Let It Out | 5 | Frazel | 8 | 100 %, 50 % | 0.84 in 2 | 0.78 |
| Hodmadross | Glass Lid | Instinct | Sparchin | 11 | 50 %, 25 % | 1.00 in 5 | 0.42 |
| Tarrier | Rat Shake | 8 | Cindervole | 5 | 100 %, 100 % | 0.34 in 3 | -0.08 |
| Tarrier | Hold Fast | 6 | Brackenewt | 5 | 100 %, 100 % | 0.51 in 3 | not so soon |
| Tarrier | Dig Out | 8 | Ampust | 5 | 100 %, 100 % | 0.37 in 2 | not so soon |
| Tarrier | Stay Put | Instinct | Hodmadross | 5 | 50 %, 50 %, Scorched | 0.34 in 3 | 0.02 |
| Tarrier | Whole Heart | 13 | Brackenewt | 8 | 100 %, 100 % | 0.74 in 2 | not so soon |
