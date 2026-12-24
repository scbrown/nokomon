class_name FamiliarHabits
extends RefCounted
## What the familiar does by itself since a decision, for good: one habit for each answer
## about the water and about the old path. Only rules: no nodes, no input, no timers. Nothing
## hangs on any of it, and nobody is told that it is there.

## So near its place the player has to be.
const NEAR := 240.0


class Habit:
	var id: StringName
	## Places of the world. With more than one it goes from one to the next, and back again.
	var places: Array[Vector2]
	var pose: String
	## What it does when it is greeted there.
	var line: String
	var only_from_dusk: bool

	func _init(its_id: StringName, its_places: Array[Vector2], its_pose: String, its_line: String, from_dusk := false) -> void:
		id = its_id
		places = its_places
		pose = its_pose
		line = its_line
		only_from_dusk = from_dusk

	func is_near(place: Vector2) -> bool:
		return places.any(func(own: Vector2) -> bool: return own.distance_to(place) <= NEAR)


static func of_water(goes_to: String) -> Habit:
	match goes_to:
		WaterDecision.TOWN:
			return Habit.new(
				&"stream", [Vector2(804, 309)], "sniff_up",
				"{name} drinks from the new stream. After every few sips it lifts its head and looks east, to the trees."
			)
		WaterDecision.POOL:
			return Habit.new(
				&"pool", [Vector2(1830, 693)], "rest_left",
				"{name} lies with its chin on the bank, and its ears go after every ring on the water."
			)
	return null


static func of_path(goes: String) -> Habit:
	match goes:
		PathDecision.THROUGH:
			return Habit.new(
				&"gateway", [FarmsLayout.at(Vector2(514, 540))], "idle_up",
				"{name} waits where the gate was and looks at the arch, with both ears up. Nobody has asked it to.", true
			)
		PathDecision.AROUND:
			return Habit.new(
				&"stakes", [FarmsLayout.at(Vector2(430, 268))], "rest_left",
				"{name} sits by the cloth and does not pull at it. It looks along the stakes, up to the hill road.", true
			)
		PathDecision.LANE:
			return Habit.new(
				&"lane", [FarmsLayout.at(Vector2(452, 574)), FarmsLayout.at(Vector2(452, 704))], "idle_right",
				"{name} goes along the stakes from one end to the other, as if it had been asked to count them."
			)
	return null


## What it would do now for a player who rests here, or null.
static func here(facts: WorldState, clock: WorldClock, place: Vector2) -> Habit:
	for habit: Habit in [of_water(WaterDecision.made(facts)), of_path(PathDecision.made(facts))]:
		if habit != null and habit.is_near(place) and (not habit.only_from_dusk or HerdWalk.is_time(clock)):
			return habit
	return null
