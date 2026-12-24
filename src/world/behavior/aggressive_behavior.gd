class_name AggressiveBehavior
extends CreatureBehavior
## Follows whoever enters its home, half hidden behind their back. Then it stops
## and warns, and charges. Leaving its home ends the hunt at any time.

const STALK_DISTANCE := 210.0
const STALK_SPEED := 200.0
const STALK_SECONDS := 2.5
const STALK_OPACITY := 0.35
## Farther away than this it keeps following instead of warning.
const CHARGE_DISTANCE := 280.0
## A player who comes this close is warned at once.
const CORNERED_DISTANCE := 110.0
const WARN_SECONDS := 1.2
const CHARGE_SPEED := 360.0
const CHARGE_SECONDS := 1.3
## Radians per second. Too slow to follow a player who steps aside.
const CHARGE_TURN := 1.0
const REACH := 44.0
const REST_SECONDS := 3.0

var _heading := Vector2.ZERO


func opacity() -> float:
	return STALK_OPACITY if state == State.STALK else 1.0


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var has_prey := player.may_be_attacked and home.has_point(player.place)
	if not has_prey and state in [State.STALK, State.WARN, State.CHARGE]:
		reset()
	var distance := place.distance_to(player.place)
	match state:
		State.WANDER:
			if not has_prey:
				return _wander(delta, place)
			_enter(State.STALK)
		State.STALK:
			var is_ready := seconds >= STALK_SECONDS and distance <= CHARGE_DISTANCE
			if not is_ready and distance > CORNERED_DISTANCE:
				return _follow(delta, place, player)
			_enter(State.WARN)
		State.WARN:
			if seconds >= WARN_SECONDS:
				_heading = place.direction_to(player.place)
				_enter(State.CHARGE)
		State.CHARGE:
			if distance <= REACH:
				event = Event.ATTACKED
				_enter(State.REST)
			elif seconds >= CHARGE_SECONDS:
				_enter(State.REST)
			else:
				var wanted := place.angle_to_point(player.place)
				_heading = Vector2.from_angle(rotate_toward(_heading.angle(), wanted, CHARGE_TURN * delta))
				return _heading * CHARGE_SPEED
		State.REST:
			if seconds >= REST_SECONDS:
				reset()
	return Vector2.ZERO


## Around the player to the place behind their back, never through them.
func _follow(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := maxf(place.distance_to(player.place), 1.0)
	var stride := STALK_SPEED * delta
	var angle := rotate_toward(player.place.angle_to_point(place), (-player.facing).angle(), stride / distance)
	var goal := player.place + Vector2.from_angle(angle) * move_toward(distance, STALK_DISTANCE, stride)
	return _toward(delta, place, goal, STALK_SPEED)
