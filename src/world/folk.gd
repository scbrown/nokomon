class_name Folk
extends Node2D
## Draws people where PeopleDay says that they are now, for the feature that knows what they
## say. Nobody appears or is gone in sight of the player: they walk to a door and go in.

const DOOR_SOUND := &"world/door"
## So far from the view they are not moved. Nobody would see it.
const OUT_OF_VIEW := 90.0
## In front of a door somebody is seen less and less over this distance.
const THRESHOLD := 15.0

var _world: ExplorationWorld
var _clock: WorldClock
var _people: Dictionary[StringName, AnimatedSprite2D] = {}
## Not everybody is still here. These have left for good.
var _gone: Dictionary[StringName, bool] = {}
## Whoever was spoken to goes on looking there until they walk.
var _looks: Dictionary[StringName, String] = {}
var _was_inside: Dictionary[StringName, bool] = {}


func _init(world: ExplorationWorld, clock: WorldClock, ids: Array) -> void:
	name = "Folk"
	y_sort_enabled = true
	_world = world
	_clock = clock
	for id: StringName in ids:
		_people[id] = WorldArt.person(self, id, PeopleDay.step_of(id, clock).place)
		_people[id].name = String(id).to_pascal_case()
		_was_inside[id] = PeopleDay.step_of(id, clock).is_inside()


func _ready() -> void:
	for id in _people:
		_show(id)


func _process(_delta: float) -> void:
	for id in _people:
		_show(id)


func set_here(id: StringName, is_here: bool) -> void:
	_gone[id] = not is_here
	if is_inside_tree():
		_show(id)


func is_here(id: StringName) -> bool:
	return not _gone.get(id, false)


func step_of(id: StringName) -> PeopleDay.Step:
	return PeopleDay.step_of(id, _clock)


## Whoever answers here, also from behind a door, or nobody: an empty name.
func nearest(place: Vector2, reach: float) -> StringName:
	var result := &""
	for id in _people:
		var away := step_of(id).place.distance_to(place)
		if is_here(id) and away <= reach:
			reach = away
			result = id
	return result


## All places from which one of these people, whoever is out, can be reached.
static func reached_in(ids: Array, reach: float) -> Rect2:
	var area := Rect2(PeopleDay.PEOPLE[ids[0]].way[0], Vector2.ZERO)
	for id: StringName in ids:
		for place: Vector2 in PeopleDay.PEOPLE[id].way + PeopleDay.PEOPLE[id].get("rain", []):
			area = area.expand(place)
	return area.grow(reach + 1.0)


func mark_over(place: Vector2, reach: float) -> Vector2:
	var id := nearest(place, reach)
	return WorldFeature.NOBODY if id.is_empty() else WorldArt.over_person(step_of(id).place)


func look_at_place(id: StringName, place: Vector2) -> void:
	# Shown with the next frame. By then whoever was on the way stands still.
	_looks[id] = HerdWalk.facing_along(place - step_of(id).place)


func _show(id: StringName) -> void:
	var sprite := _people[id]
	var step := step_of(id)
	var place := step.place.snappedf(ExplorationWorld.PIXEL)
	if step.is_inside() != _was_inside[id]:
		_was_inside[id] = step.is_inside()
		# After a sleep nobody has just come through the door.
		if is_here(id) and _is_in_view(place) and sprite.position.distance_to(place) <= THRESHOLD:
			Sound.play(DOOR_SOUND)
	if place != sprite.position and not _is_in_view(place) and not _is_in_view(sprite.position):
		return
	sprite.position = place
	sprite.visible = is_here(id) and not step.is_inside()
	sprite.modulate.a = clampf(step.to_door / THRESHOLD, 0.0, 1.0)
	var is_walking := step.is_walking() and _world.player.input_enabled
	if is_walking:
		_looks.erase(id)
	WorldArt.play(sprite, ("walk_" if is_walking else "idle_") + _looks.get(id, step.facing))


func _is_in_view(place: Vector2) -> bool:
	return WorldArt.is_near_view(self, place, OUT_OF_VIEW)
