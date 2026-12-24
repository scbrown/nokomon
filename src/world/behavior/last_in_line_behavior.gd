class_name LastInLineBehavior
extends CreatureBehavior
## Goes behind whoever walks ahead, and only then. It gets up when it sees somebody, lies
## down again (LEFT) when they walk up to it or run away from it, and comes right up to
## one who stands still at the end of the way. After a while there it is in WAIT.

## Nobody comes nearer than this to it by themselves.
const ROOM := 130.0
const CROWDED_SECONDS := 0.4
## It keeps this far behind, and sets out when there is so much more between them.
const BEHIND := 170.0
const SLACK := 50.0
## Somebody who goes away from it by this much is walking ahead.
const SETS_OUT := 30.0
## Farther ahead than this nobody is leading it any more.
const LOSE_DISTANCE := 580.0
## So near does it come at the end of the way.
const BESIDE := 100.0
const SPEED := 80.0
## The belly glides on wet ground.
const WET_SPEED := 120.0

## Where the way ends.
var end: Rect2
## Seconds of stillness that it needs there.
var needed: float
var calm := 0.0
## Set from outside.
var is_wet := false
## It has gone along at least once since it got up.
var has_followed := false
## Whether it lay down because somebody came too near, and not because they were gone.
var was_crowded := false
var _crowded := 0.0
## How near they have been since it got up.
var _nearest := INF


func _init(home_area: Rect2, random_seed: int, end_area: Rect2, seconds_needed: float) -> void:
	end = end_area
	needed = seconds_needed
	super(home_area, random_seed)


func reset() -> void:
	super()
	calm = 0.0
	has_followed = false
	_crowded = 0.0
	_nearest = INF


## Nobody walks up to it. Whoever wants to meet it does so where it lies.
func can_be_met() -> bool:
	return false


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := place.distance_to(player.place)
	var is_at_end := end.has_point(player.place) and player.still_seconds > 0.0
	if distance > LOSE_DISTANCE:
		was_crowded = false
		event = Event.LEFT
		return Vector2.ZERO
	_crowded = _crowded + delta if distance < ROOM and not is_at_end else 0.0
	if _crowded > CROWDED_SECONDS:
		was_crowded = true
		event = Event.LEFT
		return Vector2.ZERO
	if state == State.WANDER:
		_enter(State.WATCH)
	_nearest = minf(_nearest, distance)
	if not has_followed and not is_at_end and distance < _nearest + SETS_OUT:
		return Vector2.ZERO
	var keeps := BESIDE if is_at_end else BEHIND
	# Once it goes, it goes on until it has caught up.
	if distance > keeps + (0.0 if state == State.APPROACH else SLACK):
		calm = 0.0
		has_followed = true
		_show(State.APPROACH)
		return _toward(delta, place, player.place, WET_SPEED if is_wet else SPEED)
	calm = calm + delta if is_at_end else 0.0
	_show(State.WAIT if calm >= needed else State.SETTLED)
	return Vector2.ZERO


func _show(next: State) -> void:
	if state != next:
		_enter(next)
