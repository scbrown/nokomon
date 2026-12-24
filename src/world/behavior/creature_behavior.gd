class_name CreatureBehavior
extends RefCounted
## How a wild creature acts by itself. Only rules: no nodes, no input, no timers.
## WildCreatures calls step() with what the creature sees, moves it, and does what
## `event` says. All places are where the feet are.

enum State { WANDER, NOTICE, APPROACH, WAIT, WATCH, FLEE, SETTLED, STALK, WARN, CHARGE, REST, SLEEP, SHELTER }
## What came of the last step.
enum Event { NONE, LEFT, ATTACKED }


## What a creature can tell about the player.
class PlayerView extends RefCounted:
	var place := Vector2.ZERO
	var facing := Vector2.DOWN
	var still_seconds := 0.0
	## False on safe ground and for a while after an encounter.
	var may_be_attacked := true


const STROLL_SPEED := 45.0
const STROLL_LENGTH := 120.0
const STROLL_SECONDS := 4.0
const PAUSE_SHORT := 1.0
const PAUSE_LONG := 3.5
const SHELTER_SPEED := 90.0

var home: Rect2
var state := State.WANDER
## Time spent in this state.
var seconds := 0.0
var event := Event.NONE
## Set from outside, by the time and the weather.
var is_sleepy := false
## An aggressive one only comes to look now.
var is_gentle := false
## Where it sits out the rain now, or INF.
var shelter := Vector2.INF
## How uneasy the player makes it: more than 1 where its neighbours were beaten again and
## again today, and less where a friend of the player comes to visit. See Habitats.
var nerve := 1.0
## Time left to rest after a battle. It lies where it lives, and cares for nobody.
var tired_seconds := 0.0
var _random := RandomNumberGenerator.new()
var _goal: Vector2
## Time left to stand, and then to walk to `_goal`, while wandering.
var _pause := 0.0
var _walk := 0.0


## The same seed gives the same walks.
func _init(home_area: Rect2, random_seed: int) -> void:
	home = home_area
	_random.seed = random_seed
	reset()


func reset() -> void:
	_enter(State.WANDER)
	event = Event.NONE
	_walk = 0.0
	_pause = _random.randf_range(PAUSE_SHORT, PAUSE_LONG)


## Returns the velocity the creature wants now.
func step(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	seconds += delta
	event = Event.NONE
	var was_tired := tired_seconds > 0.0
	tired_seconds = maxf(0.0, tired_seconds - delta)
	_mind_time_and_weather()
	match state:
		State.SLEEP:
			return Vector2.ZERO
		State.SHELTER:
			return _toward(delta, place, shelter, SHELTER_SPEED)
	if tired_seconds > 0.0:
		if state != State.REST:
			_enter(State.REST)
		return Vector2.ZERO
	if was_tired:
		reset()
	return _act(delta, place, player)


## Whether the player can start an encounter by hand now.
func can_be_met() -> bool:
	return true


## 1 is in plain view.
func opacity() -> float:
	return 1.0


## Whoever is busy with the player goes to sleep only afterwards.
func _mind_time_and_weather() -> void:
	var is_free := state in [State.WANDER, State.REST, State.SLEEP, State.SHELTER]
	var wanted := State.WANDER
	if is_sleepy:
		wanted = State.SLEEP
	elif shelter != Vector2.INF:
		wanted = State.SHELTER
	# From the rain it goes at once, unless it is running already.
	is_free = is_free or (wanted == State.SHELTER and state != State.FLEE)
	if not is_free or state == wanted:
		return
	if wanted != State.WANDER:
		_enter(wanted)
	elif state != State.REST:
		reset()


func _act(delta: float, place: Vector2, _player: PlayerView) -> Vector2:
	return _wander(delta, place)


func _enter(next: State) -> void:
	state = next
	seconds = 0.0


## Short walks with pauses between them.
func _wander(delta: float, place: Vector2) -> Vector2:
	if _walk > 0.0 and place.distance_to(_goal) > 1.0:
		_walk -= delta
		return _toward(delta, place, _goal, STROLL_SPEED)
	if _walk > 0.0 or _pause <= 0.0:
		_walk = 0.0
		_pause = _random.randf_range(PAUSE_SHORT, PAUSE_LONG)
	_pause -= delta
	if _pause <= 0.0:
		_walk = STROLL_SECONDS
		var anywhere := home.position + Vector2(_random.randf(), _random.randf()) * home.size
		_goal = place.move_toward(anywhere, STROLL_LENGTH)
	return Vector2.ZERO


## Straight to `goal`, without running past it.
func _toward(delta: float, place: Vector2, goal: Vector2, speed: float) -> Vector2:
	return ((goal - place) / delta).limit_length(speed)
