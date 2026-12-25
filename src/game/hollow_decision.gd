class_name HollowDecision
extends RefCounted
## What becomes of the tinder caps in the Hollow, which a gatherer from Brassleaf picks for the
## lamps and the clinic, and which Antlermoth guards since the spring is open. One saved fact,
## read by everything it changes. Nobody is told that they chose right.
##
## Whoever decides has heard the gatherer and the doctor, and has seen with the familiar what
## Antlermoth guards. The answer in between has to be kept up, and costs more when it is not.

const FACT := &"hollow_caps"
const UNDECIDED := ""
## Lanterns on the roots: Antlermoth leaves the Hollow, and the caps are picked.
const LIGHT := "light"
## Nobody picks there any more, and the gatherer has to go.
const LEFT := "left"
## Picked only while its crown is down, by a sign that the familiar knows.
const SLEEP := "sleep"
const ANSWERS: Array[String] = [LIGHT, LEFT, SLEEP]

const GATHERER_HEARD := &"hollow_gatherer_heard"
const DOCTOR_HEARD := &"hollow_doctor_heard"
## The familiar has seen with Antlermoth what lies under the caps.
const CROWN_SEEN := &"hollow_crown_seen"
## The day on which the sign was last made on the root.
const SIGN_DAY := &"hollow_sign_day"
## A sign holds for so many days after the one it was made on.
const SIGN_DAYS := 3

## How the gatherer is, and what is in the basket by the clinic.
const HURT := "hurt"
const WELL := "well"
const GONE := "gone"
const FULL := "full"
const HALF := "half"
const EMPTY := "empty"

const _FAMILIAR := {
	LIGHT: "%s stays at the edge of the lanterns and will not go in. Then it comes back and sits on your boots.",
	LEFT: "%s goes back once more and looks at the crown over the caps for a long time.",
	SLEEP: "%s keeps one ear on the crown and one on you, as if somebody would ask it again tomorrow.",
}


## Always one of the four. Anything else in a damaged save counts as undecided.
static func made(world_state: WorldState) -> String:
	var kept := str(world_state.get_fact(FACT, UNDECIDED))
	return kept if kept in ANSWERS else UNDECIDED


## The gatherer comes to the Hollow only once its spring is open and its water given away.
static func has_begun(world_state: WorldState) -> bool:
	return bool(world_state.get_fact(&"guardian_calmed")) and WaterDecision.made(world_state) != WaterDecision.UNDECIDED


static func is_heard(world_state: WorldState) -> bool:
	return bool(world_state.get_fact(GATHERER_HEARD)) and bool(world_state.get_fact(DOCTOR_HEARD))


## Both were heard, and what Antlermoth guards was seen.
static func is_understood(world_state: WorldState) -> bool:
	return is_heard(world_state) and bool(world_state.get_fact(CROWN_SEEN))


static func is_open(world_state: WorldState) -> bool:
	return made(world_state) == UNDECIDED and has_begun(world_state) and is_understood(world_state)


## For good. The answer itself comes last.
static func make(world_state: WorldState, goes: String, day: int) -> void:
	assert(goes in ANSWERS and made(world_state) == UNDECIDED)
	if goes == SLEEP:
		keep_sign(world_state, day)
	world_state.set_fact(FACT, goes)


static func keep_sign(world_state: WorldState, day: int) -> void:
	world_state.set_fact(SIGN_DAY, day)


## True while the gatherer still finds a sign that is fresh enough.
static func is_sign_kept(world_state: WorldState, day: int) -> bool:
	var made_on: Variant = world_state.get_fact(SIGN_DAY, null)
	if typeof(made_on) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	return day - int(made_on) <= SIGN_DAYS


## HURT, WELL or GONE. Before anything is decided, and whenever the sign has faded, the
## gatherer went in alone.
static func gatherer(world_state: WorldState, day: int) -> String:
	match made(world_state):
		LIGHT:
			return WELL
		LEFT:
			return GONE
		SLEEP:
			return WELL if is_sign_kept(world_state, day) else HURT
	return HURT


## FULL, HALF or EMPTY.
static func basket(world_state: WorldState, day: int) -> String:
	match made(world_state):
		LIGHT:
			return FULL
		SLEEP:
			return HALF if is_sign_kept(world_state, day) else EMPTY
	return EMPTY


## Antlermoth stays in the Hollow unless the lanterns drove it out.
static func is_guardian_there(world_state: WorldState) -> bool:
	return made(world_state) != LIGHT


static func familiar_line(goes: String, familiar_name: String) -> String:
	return _FAMILIAR[goes] % familiar_name
