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
## Whoever has got no nearer for so long, because somebody is in the way, waits there.
const HELD_UP_SECONDS := 0.5

## The player has been asked about it and wants nothing of it, until it comes over anew.
var is_left_be := false
var _held_up := 0.0
var _place_before := Vector2.INF


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := place.distance_to(player.place)
	if state != State.WANDER and distance > LOSE_DISTANCE:
		reset()
	match state:
		State.WANDER:
			if distance > NOTICE_DISTANCE / maxf(1.0, nerve):
				return _wander(delta, place)
			is_left_be = false
			_enter(State.NOTICE)
		State.NOTICE:
			if seconds >= NOTICE_SECONDS * nerve:
				_enter(State.APPROACH)
		State.APPROACH:
			_held_up = _held_up + delta if place.distance_to(_place_before) < SPEED * delta / 2 else 0.0
			_place_before = place
			var is_held_up := _held_up >= HELD_UP_SECONDS and distance < FOLLOW_DISTANCE
			if distance > WAIT_DISTANCE and not is_held_up:
				return _toward(delta, place, player.place, SPEED)
			_held_up = 0.0
			_enter(State.WAIT)
		State.WAIT:
			if distance > FOLLOW_DISTANCE:
				_enter(State.APPROACH)
	return Vector2.ZERO
