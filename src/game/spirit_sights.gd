class_name SpiritSights
extends RefCounted
## Who can be seen where, at which hours and with which words, as rules without nodes: the
## clock and the facts decide it. Only a familiar that has learned it shows anybody.
##
## A spirit is somebody who has been, no monster and no fright. Each of them tells something
## that nobody living says.

const WADER := &"wader"
const PULLER := &"puller"
const WETHER := &"wether"
## These two are at the graves and on the fen, see fen.gd.
const YOUNG := &"young"
const LEAD := &"lead"

## The first hour of the day, in seconds of the clock.
const EARLY := 130.0

## Before the wheel of the mill, and in the shallows of the pool.
const AT_MILL := Vector2(828, 303)
const AT_POOL := Vector2(1605, 720)
## On the rails, before the cold engine.
const AT_ENGINE := Vector2(84, 555)
## Behind the hay, from the corner of the farms.
const AT_FENCE := Vector2(1186, 206)

## From here the familiar has something to say about them, in world units.
const HINT_REACH := 210.0
const HINTS: Dictionary[StringName, String] = {
	WADER: "{name} sits down near the water's edge, looks at the sky, and gets up again. It would rather come back after dusk.",
	PULLER: "{name} walks between the rails before the cold engine, step by step, as one walks behind somebody. It was very early in the morning.",
	WETHER: "{name} sits down at the fence, and looks from the sun to you. In the evening, perhaps.",
}


## One place where somebody can be seen now.
class Sight:
	var id: StringName
	var feet: Vector2
	## Where the familiar sits down beside them, and how.
	var beside: Vector2
	var pose: String
	var faces_right := true


## Everybody who is about at this moment.
static func now(facts: WorldState, clock: WorldClock) -> Array[Sight]:
	var result: Array[Sight] = []
	if clock.part() != WorldClock.Part.MORNING:
		if WaterDecision.made(facts) == WaterDecision.POOL:
			result.append(_sight(WADER, AT_POOL, Vector2(-111, 21), "rest_right", true))
		else:
			result.append(_sight(WADER, AT_MILL, Vector2(-51, 33), "rest_right", WaterDecision.made(facts) == WaterDecision.TOWN))
	elif clock.seconds < EARLY:
		result.append(_sight(PULLER, AT_ENGINE, Vector2(108, 45), "rest_left", false))
	if clock.part() == WorldClock.Part.EVENING:
		result.append(_sight(WETHER, FarmsLayout.at(AT_FENCE), Vector2(-90, 12), "rest_right", false))
	return result


static func _sight(id: StringName, feet: Vector2, beside: Vector2, pose: String, faces_right: bool) -> Sight:
	var sight := Sight.new()
	sight.id = id
	sight.feet = feet
	sight.beside = feet + beside
	sight.pose = pose
	sight.faces_right = faces_right
	return sight


## What the familiar does at another hour where somebody can be seen whom the player has not
## seen yet, or nothing.
static func hint(place: Vector2, facts: WorldState) -> String:
	var at_pool := WaterDecision.made(facts) == WaterDecision.POOL
	var places: Dictionary[StringName, Vector2] = {
		WADER: AT_POOL if at_pool else AT_MILL, PULLER: AT_ENGINE, WETHER: FarmsLayout.at(AT_FENCE),
	}
	for id in places:
		if place.distance_to(places[id]) <= HINT_REACH and facts.get_fact(ContentCatalog.spirit(id).fact()) != true:
			return HINTS[id]
	return ""


## What is told the first time. {name} is the familiar.
static func words(id: StringName, facts: WorldState) -> PackedStringArray:
	match id:
		WADER:
			return PackedStringArray(WADER_WORDS[WaterDecision.made(facts)])
		PULLER:
			return PULLER_WORDS
		WETHER:
			return WETHER_WORDS
	return []


## What stands on the world for a moment when they are seen again.
static func again(id: StringName, facts: WorldState) -> String:
	match id:
		WADER:
			return WADER_AGAIN[WaterDecision.made(facts)]
		PULLER:
			return "It leans into the collar. Nothing behind it moves, and it does not mind."
		WETHER:
			return "It chews, and looks over the yard as if somebody were still to come."
	return ""


## The water has been taken from the pool once before. What that means depends on where it
## goes now, so whoever has decided sees their own answer in it.
const WADER_WORDS: Dictionary[String, Array] = {
	WaterDecision.UNDECIDED: [
		"An old wader stands in the dry race, under the wheel. There is mud on its legs, black mud, as only the pool in Fernwood has it.",
		"So the spring ran to the pool once, before there was a mill. When somebody turned the water, this one came down with it.",
		"It looks up to where the water should come from, and then back toward the trees. A clay bowl stands beside the wheel, and nobody in town says what for.",
	],
	WaterDecision.TOWN: [
		"An old wader stands in the new stream, under the wheel. There is mud on its legs, black mud, as only the pool in Fernwood has it.",
		"So the water was brought here once before you did it, and somebody lost a pool by it, and came along.",
		"A clay bowl stands beside the wheel, worn thin at the rim. Somebody in Brassleaf was sorry, and filled it, for years. The wader bends down and drinks.",
	],
	WaterDecision.POOL: [
		"An old wader walks out into the pool, up to its knees, and stands there as one stands in one's own doorway.",
		"There is flour on its legs. It has lived under the wheel in Brassleaf, ever since the first miller turned the water away from here.",
		"So the pool was not given anything. It has got something back. At the mill a clay bowl stands beside the wheel, and nobody needs it now.",
	],
}
const WADER_AGAIN: Dictionary[String, String] = {
	WaterDecision.UNDECIDED: "It looks up the dry race, and then back toward the trees.",
	WaterDecision.TOWN: "It stands in the stream and lets the water run between its toes.",
	WaterDecision.POOL: "It stands in the pool, and nothing about it is in a hurry.",
}
const PULLER_WORDS: PackedStringArray = [
	"Somebody as heavy as a cart stands between the rails, before the cold engine, in a collar as wide as a barrel.",
	"It leans forward, and the bell at its neck makes no sound. So the first engine did not come to Brassleaf by steam. It was pulled.",
	"There are old prints under the sleepers, hoof, paw and boot. It had walked here long before, in a row with others, and took the way that it knew.",
	"They laid the rails behind its steps. That is why the line and the old path meet at the farms: they were one way.",
]
const WETHER_WORDS: PackedStringArray = [
	"An old wether lies at the fence with a bell at its neck. One foreleg is stretched out before it, and will not bend.",
	"So this is the one too many. It could not go on with the flock, and somebody put down their bundle here and stayed with it.",
	"The oldest posts of the fence stand close around it, as one builds for a single winter. The house came later.",
]
