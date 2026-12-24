class_name CuriousBehavior
extends CreatureBehavior
## Notices the player, comes over and waits near them.

const NOTICE_DISTANCE := 300.0
const LOSE_DISTANCE := 380.0
const NOTICE_SECONDS := 0.6
const SPEED := 130.0
## Near enough for the player to reach out.
const WAIT_DISTANCE := 66.0
const FOLLOW_DISTANCE := 100.0

## The player has been asked about it and wants nothing of it, until it comes over anew.
var is_left_be := false


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := place.distance_to(player.place)
	if state != State.WANDER and distance > LOSE_DISTANCE:
		reset()
	match state:
		State.WANDER:
			if distance > NOTICE_DISTANCE:
				return _wander(delta, place)
			is_left_be = false
			_enter(State.NOTICE)
		State.NOTICE:
			if seconds >= NOTICE_SECONDS:
				_enter(State.APPROACH)
		State.APPROACH:
			if distance > WAIT_DISTANCE:
				return _toward(delta, place, player.place, SPEED)
			_enter(State.WAIT)
		State.WAIT:
			if distance > FOLLOW_DISTANCE:
				_enter(State.APPROACH)
	return Vector2.ZERO
