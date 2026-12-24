class_name RisingAir
extends RefCounted
## Where and when the air carries somebody small. Only rules: no nodes, no input, no timers.
##
## Over the railway bank at the farms the wind comes in gusts, and the grass bows before
## each of them. The cleft in the Hollow draws the cold air in by day and breathes out what
## the ground has kept of the warmth from the evening until the morning.

## From one gust to the next. The grass begins to bow after so long, and the gust lifts
## from then until the end.
const EVERY := 5.0
const BOWS := 2.2
const LIFTS := 3.0
const ENDS := 4.6
## Whoever jumps so long before the grass is up again still has the gust under them.
const LAST_JUMP := 4.2


## How strongly the wind blows up the bank after so many seconds, from 0 to 1.
static func gust(seconds: float) -> float:
	var now := fposmod(seconds, EVERY)
	return minf(smoothstep(BOWS, LIFTS, now), 1.0 - smoothstep(LAST_JUMP, ENDS, now))


## Whether somebody who jumps now is carried. The bowing grass says so beforehand.
static func carries(seconds: float) -> bool:
	var now := fposmod(seconds, EVERY)
	return now >= BOWS and now <= LAST_JUMP


## Birds sleep at night, and nobody shows anybody anything.
static func is_bird_time(clock: WorldClock) -> bool:
	return not clock.is_night()


static func rises_from_the_cleft(clock: WorldClock) -> bool:
	return clock.part() != WorldClock.Part.MORNING
