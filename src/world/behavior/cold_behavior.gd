class_name ColdBehavior
extends CreatureBehavior
## For a creature that warmth makes faint. It runs from warm places and from quick steps,
## and lies flat when all the air around it is warm. To a player who stands still in the
## cold it comes by itself, and after a while beside them it is in WAIT.

## Whoever is farther from it than this is not in its room.
const ROOM := 1000.0
const STARTLE_DISTANCE := 270.0
const FLEE_SPEED := 230.0
const COME_SPEED := 70.0
## It looks at a player who has stopped for so long before it comes.
const LOOK_SECONDS := 1.2
const BESIDE := 66.0
## Somebody this near to the player is in its way on that side.
const ELBOW_ROOM := 90.0
## It feels warmth this far ahead.
const EDGE := 18.0
## So long it lies there still, after the air has turned cold again.
const RISE_SECONDS := 1.2

## Its bed, and the other places where it goes to be away from somebody.
var refuges: Array[Vector2]
## Seconds beside the player that it needs.
var needed: float
## Set from outside: whether this place is warm. func(place: Vector2) -> bool
var is_warm := func(_place: Vector2) -> bool: return false
## Set from outside: no corner is cold any more.
var is_all_warm := false
## Set from outside: somebody else beside the player, or INF.
var neighbor := Vector2.INF
## The place in front of its nose while it comes.
var ahead: Vector2
var _refuge: Vector2
var _cold_for := RISE_SECONDS


func _init(home_area: Rect2, random_seed: int, cold_places: Array[Vector2], seconds_needed: float) -> void:
	refuges = cold_places
	needed = seconds_needed
	super(home_area, random_seed)


## Nobody gets hold of it. It comes, or it does not.
func can_be_met() -> bool:
	return false


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	if player.place.distance_to(place) > ROOM:
		if state != State.WANDER:
			reset()
		return Vector2.ZERO
	_cold_for = 0.0 if is_all_warm else _cold_for + delta
	if _cold_for < RISE_SECONDS:
		return _lie_down(delta, place)
	var is_startled := player.still_seconds == 0.0 and player.place.distance_to(place) < STARTLE_DISTANCE
	if state != State.FLEE and (is_startled or is_warm.call(place)):
		_enter(State.FLEE)
		_refuge = _coldest(player.place)
	if state == State.FLEE:
		if place.distance_to(_refuge) > 1.0:
			return _toward(delta, place, _refuge, FLEE_SPEED)
		_enter(State.WATCH)
	return _come(delta, place, player)


func _lie_down(delta: float, place: Vector2) -> Vector2:
	if place.distance_to(refuges[0]) > 1.0:
		_show(State.FLEE)
		_refuge = refuges[0]
		return _toward(delta, place, _refuge, FLEE_SPEED)
	_show(State.REST)
	return Vector2.ZERO


func _come(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var is_moving := player.still_seconds < LOOK_SECONDS
	if is_moving or state not in [State.WATCH, State.APPROACH, State.SETTLED, State.WAIT]:
		_show(State.WATCH)
	if is_moving or (state == State.WATCH and seconds < LOOK_SECONDS):
		return Vector2.ZERO
	var goal := _beside(place, player.place)
	if place.distance_to(goal) > 1.0:
		ahead = place + place.direction_to(goal) * EDGE
		if is_warm.call(ahead):
			_show(State.WATCH)
			return Vector2.ZERO
		_show(State.APPROACH)
		return _toward(delta, place, goal, COME_SPEED)
	if state != State.WAIT:
		_show(State.SETTLED)
		if seconds >= needed:
			_enter(State.WAIT)
	return Vector2.ZERO


## On its own side of the player, or on the other one if somebody is there.
func _beside(place: Vector2, player_place: Vector2) -> Vector2:
	var side := -1.0 if place.x < player_place.x else 1.0
	if neighbor.distance_to(player_place) < ELBOW_ROOM:
		side = -1.0 if neighbor.x > player_place.x else 1.0
	return (player_place + Vector2(side * BESIDE, 0)).clamp(home.position, home.end)


## The cold place farthest from the player, or its bed.
func _coldest(player_place: Vector2) -> Vector2:
	var best := refuges[0]
	var farthest := -1.0
	for refuge in refuges:
		var away := refuge.distance_to(player_place)
		if away > farthest and not is_warm.call(refuge):
			best = refuge
			farthest = away
	return best


func _show(next: State) -> void:
	if state != next:
		_enter(next)
