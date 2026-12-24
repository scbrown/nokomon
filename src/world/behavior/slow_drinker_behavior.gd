class_name SlowDrinkerBehavior
extends CreatureBehavior
## Sits at a water and drinks it clean. When its way is open it creeps along it to the next
## one, very slowly, and drinks there. Quick steps beside it make it draw in its horns until
## it is quiet again; it loses nothing by that. Sun and dry ground keep it shut, and rain
## wakes it.

const SPEED := 26.0
## It glides on wet ground.
const WET_SPEED := 40.0
## Somebody who walks this near is too much for it.
const SHY_DISTANCE := 96.0
const SHY_SECONDS := 1.0
## It feels the air at the gap for so long before it sets out.
const NOTICE_SECONDS := 2.0
const DRINK_SECONDS := 7.0

## From one water to the other.
var way: Array[Vector2]
## Set from outside.
var is_open := false
var is_wet := false
## How often it has drunk its fill at the end of its way, and how often it needs to.
var drunk := 0
var enough: int
var _next := 1
var _drinking := 0.0


func _init(home_area: Rect2, random_seed: int, places: Array[Vector2], needed: int) -> void:
	way = places
	enough = needed
	super(home_area, random_seed)


## Nobody battles it here. The world feature answers for it.
func can_be_met() -> bool:
	return false


## For a saved game in which it was over there already.
func begin_at_end(already_drunk: int) -> void:
	_next = way.size()
	drunk = already_drunk


func has_arrived() -> bool:
	return _next >= way.size()


func is_drinking() -> bool:
	return state == State.WANDER


func _mind_time_and_weather(place: Vector2) -> void:
	is_sleepy = is_sleepy and not is_wet
	super(place)


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	if player.still_seconds == 0.0 and player.place.distance_to(place) < SHY_DISTANCE:
		_enter(State.FLEE)
		return Vector2.ZERO
	if state == State.FLEE and seconds < SHY_SECONDS:
		return Vector2.ZERO
	while is_open and not has_arrived() and place.distance_to(way[_next]) < 1.0:
		_next += 1
	if not is_open or has_arrived():
		_show(State.WANDER)
		_drink(delta)
		return Vector2.ZERO
	if state == State.WANDER:
		_enter(State.NOTICE)
	if state == State.NOTICE and seconds < NOTICE_SECONDS:
		return Vector2.ZERO
	_show(State.APPROACH)
	return _toward(delta, place, way[_next], WET_SPEED if is_wet else SPEED)


func _drink(delta: float) -> void:
	if not has_arrived() or drunk >= enough:
		return
	_drinking += delta
	if _drinking >= DRINK_SECONDS:
		_drinking = 0.0
		drunk += 1


func _show(next: State) -> void:
	if state != next:
		_enter(next)
