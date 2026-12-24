class_name PeopleDay
extends RefCounted
## Where the people of Brassleaf and the farms are, from the clock alone: no nodes, no
## input, no timers of its own. The clock stands still while the player talks, and so does
## whoever is on the way home.
##
## In the evening, one after another, they go in, and at dawn they come out again. A shower
## sends them under a roof as well. Whoever is inside answers a knock, so nobody can ever
## be missed. The ice keeper, the milliner, Corin and the doctor have no day: they are always there.

enum Where { OUT, WALKS, INSIDE, SHELTERED }

## Homes. The windows of one are lit while somebody is in.
const OCHRE := &"ochre"
const RED := &"red"
const MILL_HOUSE := &"mill_house"
const CAB := &"cab"
const FARMHOUSE := &"farmhouse"
## No windows: the mill, and places under which one stands and is seen.
const NO_HOME := &""

## The first place of a way is where somebody stands by day, the last is the door or the
## dry place. `evening` and `morning` are when they set out. Whoever has no evening stays
## out at night, and `rain` is the way out of the rain, if it is another one.
const PEOPLE: Dictionary[StringName, Dictionary] = {
	&"elder": {
		"home": OCHRE, "speed": 36.0, "evening": 430.0, "morning": 746.0,
		"way": [Vector2(309, 408), Vector2(261, 387), Vector2(225, 372), Vector2(225, 354)],
	},
	&"child": {
		"home": RED, "speed": 90.0, "evening": 478.0, "morning": 764.0,
		"way": [Vector2(576, 408), Vector2(564, 468), Vector2(480, 501), Vector2(480, 876), Vector2(468, 912), Vector2(375, 909), Vector2(354, 894), Vector2(303, 888), Vector2(303, 855)],
	},
	&"porter": {
		"home": CAB, "speed": 60.0, "evening": 508.0, "morning": 750.0,
		"way": [Vector2(840, 543), Vector2(822, 486), Vector2(420, 486), Vector2(387, 558), Vector2(339, 561)],
	},
	&"mill_keeper": {
		"home": MILL_HOUSE, "speed": 54.0, "evening": 556.0, "morning": 742.0,
		"way": [Vector2(735, 330), Vector2(693, 336), Vector2(690, 360), Vector2(660, 378), Vector2(540, 381), Vector2(540, 354)],
		"rain": [Vector2(735, 330), Vector2(732, 303)],
	},
	&"farmer": {
		"home": FARMHOUSE, "speed": 54.0, "evening": 500.0, "morning": 744.0,
		"way": [Vector2(-2712, 234), Vector2(-2790, 186), Vector2(-2790, 147)],
	},
	&"farmhand": {
		"home": NO_HOME, "speed": 60.0, "evening": 530.0, "morning": 748.0, "stays_in_sight": true,
		"way": [Vector2(-2160, 306), Vector2(-2280, 264), Vector2(-2310, 195)],
	},
	# Whoever waits for antlers does not go to bed.
	&"orchardist": {
		"home": NO_HOME, "speed": 45.0, "stays_in_sight": true,
		"way": [Vector2(-4572, 1524), Vector2(-4647, 1530)],
	},
}
## Between the first drops and setting out, and between the last ones and coming back.
const RAIN_NOTICED := 3.0
const RAIN_OVER := 5.0
## Nobody comes out for less than this.
const WORTH_IT := 45.0


class Step:
	var where := Where.OUT
	var place := Vector2.ZERO
	## down, up, left or right.
	var facing := "down"
	var home := NO_HOME
	## How far it is from here to the door that they go through, or INF.
	var to_door := INF

	func is_inside() -> bool:
		return where == Where.INSIDE

	func is_walking() -> bool:
		return where == Where.WALKS


## What step_of() last found for each of them, and for which moment: it is asked for
## several times in every frame.
static var _now: Dictionary[StringName, Step] = {}
static var _moments: Dictionary[StringName, Vector2] = {}
## Every day with the same shower is the same, so each is thought through once.
static var _days: Dictionary[StringName, Dictionary] = {}


## Some time in a day during which somebody is under a roof, with the way there and back.
class Stay:
	var from: float
	var until: float
	var way: Array
	var home: StringName


## Not to be changed by who asks: others get the same one.
static func step_of(id: StringName, clock: WorldClock) -> Step:
	var moment := Vector2(clock.seconds, clock.shower().x)
	if not _now.has(id) or _moments[id] != moment:
		_now[id] = _find_step(id, clock)
		_moments[id] = moment
	return _now[id]


static func _find_step(id: StringName, clock: WorldClock) -> Step:
	var person := PEOPLE[id]
	var step := Step.new()
	step.place = person.way[0]
	for stay: Stay in _day_of(id, clock.shower()):
		var needed := length_of(stay.way) / float(person.speed)
		if clock.seconds < stay.from or clock.seconds >= stay.until + needed:
			continue
		var gone: float = (clock.seconds - stay.from) * person.speed
		if clock.seconds >= stay.until:
			gone = length_of(stay.way) - (clock.seconds - stay.until) * person.speed
			_walk(step, stay.way, gone, true)
		elif clock.seconds < stay.from + needed:
			_walk(step, stay.way, gone, false)
		else:
			step.where = Where.SHELTERED if person.has("stays_in_sight") else Where.INSIDE
			step.place = stay.way[-1]
			step.home = stay.home
		if step.is_walking() and not person.has("stays_in_sight"):
			step.to_door = length_of(stay.way) - gone
		return step
	return step


## The windows that are lit now.
static func lit_homes(clock: WorldClock, facts: WorldState) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in PEOPLE:
		var step := step_of(id, clock)
		if step.is_inside() and step.home != NO_HOME and lives_here(id, facts):
			result.append(step.home)
	return result


## The mill keeper goes away for good when the water goes to the pool.
static func lives_here(id: StringName, facts: WorldState) -> bool:
	return id != &"mill_keeper" or WaterDecision.made(facts) != WaterDecision.POOL


static func _day_of(id: StringName, shower: Vector2) -> Array[Stay]:
	var days: Dictionary = _days.get_or_add(id, {})
	if not days.has(shower):
		days[shower] = stays_of(id, shower)
	return days[shower]


## All of a day with this shower, in order and apart from each other.
static func stays_of(id: StringName, shower: Vector2) -> Array[Stay]:
	var person := PEOPLE[id]
	var in_rain := Stay.new()
	in_rain.from = shower.x + RAIN_NOTICED
	in_rain.until = shower.y + RAIN_OVER
	in_rain.way = person.get("rain", person.way)
	in_rain.home = NO_HOME if person.has("rain") else person.home
	if not person.has("evening"):
		return [in_rain]
	var at_night := Stay.new()
	at_night.from = person.evening
	at_night.until = person.morning
	at_night.way = person.way
	at_night.home = person.home
	if in_rain.from >= at_night.from:
		return [at_night]
	if in_rain.until + WORTH_IT < at_night.from:
		return [in_rain, at_night]
	if in_rain.way == at_night.way:
		at_night.from = in_rain.from
		return [at_night]
	# To another roof only when it is dry, or for the night.
	var back := length_of(in_rain.way) / float(person.speed)
	at_night.from = maxf(at_night.from, in_rain.until + back)
	return [in_rain, at_night]


static func length_of(way: Array) -> float:
	var length := 0.0
	for index in range(1, way.size()):
		length += way[index - 1].distance_to(way[index])
	return length


static func _walk(step: Step, way: Array, gone: float, is_coming_back: bool) -> void:
	step.where = Where.WALKS
	step.place = way[-1]
	for index in range(1, way.size()):
		var from: Vector2 = way[index - 1]
		var to: Vector2 = way[index]
		var length := from.distance_to(to)
		step.facing = HerdWalk.facing_along(from - to if is_coming_back else to - from)
		if gone < length:
			step.place = from.lerp(to, gone / length)
			return
		gone -= length
