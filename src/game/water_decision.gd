class_name WaterDecision
extends RefCounted
## Where the spring water goes: one saved fact, read by everything it changes.
## The rival and the familiar speak about it in more than one place, so their
## words are here too. Nobody is told that they chose right.

const FACT := &"water_goes_to"
const UNDECIDED := ""
const TOWN := "town"
const POOL := "pool"

const _RIVAL := {
	TOWN: [
		"My mother carried water up from the river all summer. Tonight she can stop.",
		"I came past the pool on the way here. I know what this cost. I would still ask you for it.",
	],
	POOL: [
		"So that is your answer. My family lives down there, you know.",
		"I heard the water run into the pool on my way here. I had never heard that before. I still have to go home and tell them.",
	],
}
const _FAMILIAR := {
	TOWN: "%s drinks from the new stream, then looks back toward the forest and does not follow at once.",
	POOL: "%s runs along the wet stones with both ears up and cannot stand still.",
}


## Always one of the three. Anything else in a damaged save counts as undecided.
static func made(world_state: WorldState) -> String:
	var goes_to := str(world_state.get_fact(FACT, UNDECIDED))
	return goes_to if goes_to in [TOWN, POOL] else UNDECIDED


static func rival_lines(goes_to: String) -> PackedStringArray:
	return PackedStringArray(_RIVAL[goes_to])


static func familiar_line(goes_to: String, familiar_name: String) -> String:
	return _FAMILIAR[goes_to] % familiar_name


static func familiar_name(world_state: WorldState) -> String:
	return str(world_state.get_fact(&"familiar_name", "Wick"))
