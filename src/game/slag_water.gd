class_name SlagWater
extends RefCounted
## How the two waters below the slag heap are, from facts and the day alone: no nodes, no
## input, no timers. The heap never stops, so each of them is as clean as the last time
## that somebody drank there. The puddle lies on this side of the ditch and the pond of
## the geese on the other.

enum Kind { FOUL, CLEARING, CLEAR }

## There is a gap in the line of lime.
const LIME_OPEN := &"slag_lime_open"
## How far the pond has been drunk clear, a number of Kind.
const DRUNK := &"slag_pond_drunk"
## The day on which Hodmadross drank here for the last time, once it has gone along.
const LAST_DRINK := &"slag_last_drink"
## It came back at least once, to drink.
const TENDED := &"slag_tended"
const BEFRIENDED := &"befriended_hodmadross"


## The puddle was clear before anybody came.
static func puddle(facts: WorldState, day: int) -> Kind:
	return _left_alone(facts, day) if facts.get_fact(BEFRIENDED) else Kind.CLEAR


static func pond(facts: WorldState, day: int) -> Kind:
	if facts.get_fact(BEFRIENDED):
		return _left_alone(facts, day)
	return clampi(facts.get_fact(DRUNK, 0), Kind.FOUL, Kind.CLEAR) as Kind


## One day later the skin is coming back, and on the next it has closed.
static func _left_alone(facts: WorldState, day: int) -> Kind:
	return clampi(Kind.CLEAR - (day - int(facts.get_fact(LAST_DRINK, day))), Kind.FOUL, Kind.CLEAR) as Kind
