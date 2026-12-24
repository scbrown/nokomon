class_name PathDecision
extends RefCounted
## What becomes of the old path at the farms, where a herd wants to go and barley grows.
## One saved fact, read by everything it changes. Nobody is told that they chose right.
##
## Whoever decides has heard both sides and has seen the herd. The lane between the two
## answers has to be asked for and worked for, and it costs somebody else something.

const FACT := &"old_path_goes"
const UNDECIDED := ""
## The field is left to the herd, and there is an arch through the bank.
const THROUGH := "through"
## The field stays, and the herd has learned another way.
const AROUND := "around"
## An arch, and a lane between two strips of barley.
const LANE := "lane"
const ANSWERS: Array[String] = [THROUGH, AROUND, LANE]

const FARMER_HEARD := &"old_path_farmer_heard"
const KEEPER_HEARD := &"old_path_keeper_heard"
## The herd was watched at the bank, and later, once more, on the way that it goes now.
const HERD_SEEN := &"old_path_herd_seen"
const HERD_SEEN_AGAIN := &"old_path_herd_seen_again"
## The farmhand has told of a lane; and what has been got together for it.
const LANE_IDEA := &"lane_idea"
const PROPS := &"lane_props"
const STONE := &"lane_stone"
const STAKES := &"lane_stakes"
const LANE_PARTS: Array[StringName] = [PROPS, STONE, STAKES]

const _RIVAL := {
	THROUGH: [
		"I drew that arch two winters ago, for nobody. They asked me who would ever pay for a hole in a good bank.",
		"My mother cuts the bread thinner now. She asked me if they are beautiful. I said yes, and she cut me a slice.",
	],
	AROUND: [
		"I put your stakes on the map. It is a good line. It looks so short on paper.",
		"The old path is on it, too. I have not taken it out. Somebody should be able to read where it went.",
	],
	LANE: [
		"Six feet to each side, measured twice. Nobody got what they asked for, and everybody came to dig.",
		"The orchard keeper held the rope while the trees came down, and did not say a word. I think of that more than of the arch.",
	],
}
const _FAMILIAR := {
	THROUGH: "%s stood in the new arch all day and called. The stones called back, and it called again.",
	AROUND: "%s pulled at the cloth on every stake until you said no. Now it only looks at them.",
	LANE: "%s has been to the end of the lane, and has brought you an apple twig that still has a leaf on it.",
}


## Always one of the four. Anything else in a damaged save counts as undecided.
static func made(world_state: WorldState) -> String:
	var goes := str(world_state.get_fact(FACT, UNDECIDED))
	return goes if goes in ANSWERS else UNDECIDED


## Both sides were heard, and the herd was seen.
static func is_understood(world_state: WorldState) -> bool:
	return is_heard(world_state) and bool(world_state.get_fact(HERD_SEEN))


static func is_heard(world_state: WorldState) -> bool:
	return bool(world_state.get_fact(FARMER_HEARD)) and bool(world_state.get_fact(KEEPER_HEARD))


## Until the water is given away nobody at the farms can say what a field is worth.
static func is_open(world_state: WorldState) -> bool:
	return (
		made(world_state) == UNDECIDED and is_understood(world_state)
		and WaterDecision.made(world_state) != WaterDecision.UNDECIDED
	)


static func has_lane_parts(world_state: WorldState) -> bool:
	return LANE_PARTS.all(func(part: StringName) -> bool: return bool(world_state.get_fact(part)))


## For good. The answer itself comes last, so whoever waits for it finds all of it done.
static func make(world_state: WorldState, goes: String) -> void:
	assert(goes in ANSWERS and made(world_state) == UNDECIDED)
	world_state.set_fact(FarmsLayout.UNDERPASS_BUILT, goes != AROUND)
	world_state.set_fact(FarmsLayout.FIELD_LEFT, goes == THROUGH)
	world_state.set_fact(FACT, goes)


static func rival_lines(goes: String) -> PackedStringArray:
	return PackedStringArray(_RIVAL[goes])


static func familiar_line(goes: String, familiar_name: String) -> String:
	return _FAMILIAR[goes] % familiar_name
