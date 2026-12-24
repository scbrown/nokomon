class_name CuriousBehavior
extends CreatureBehavior
## Notices the player, comes over and waits near them. An uneasy one lets them come nearer
## first, and thinks about it for longer.

const NOTICE_DISTANCE := 300.0
const LOSE_DISTANCE := 380.0
const NOTICE_SECONDS := 0.6
const SPEED := 130.0
## Near enough for the player to reach out.
const WAIT_DISTANCE := 66.0
const FOLLOW_DISTANCE := 100.0


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := place.distance_to(player.place)
	if state != State.WANDER and distance > LOSE_DISTANCE:
		reset()
	match state:
		State.WANDER:
			if distance > NOTICE_DISTANCE / maxf(1.0, nerve):
				return _wander(delta, place)
			_enter(State.NOTICE)
		State.NOTICE:
			if seconds >= NOTICE_SECONDS * nerve:
				_enter(State.APPROACH)
		State.APPROACH:
			if distance > WAIT_DISTANCE:
				return _toward(delta, place, player.place, SPEED)
			_enter(State.WAIT)
		State.WAIT:
			if distance > FOLLOW_DISTANCE:
				_enter(State.APPROACH)
	return Vector2.ZERO
