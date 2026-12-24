class_name GoesWithHerdBehavior
extends CreatureBehavior
## Drovewyrm while the herd passes: DroveWalk says where it is, so it does not decide
## anything itself. Nobody can walk up to it meanwhile.

const HURRY := 300.0

var goal := Vector2.ZERO


func can_be_met() -> bool:
	return false


func show(does: DroveWalk.Last) -> void:
	# On the way back it minds nobody, so it looks where it goes.
	var next := State.WANDER if does == DroveWalk.Last.RETURNS else State.WATCH
	if does == DroveWalk.Last.GOES:
		next = State.APPROACH
	if state != next:
		_enter(next)


func step(delta: float, place: Vector2, _player: PlayerView) -> Vector2:
	seconds += delta
	event = Event.NONE
	return _toward(delta, place, goal, HURRY)
