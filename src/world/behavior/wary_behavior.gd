class_name WaryBehavior
extends CreatureBehavior
## Watches the player and runs from quick steps. Whoever stands still for a
## moment is trusted and may then come close. An uneasy one runs sooner and trusts later.

const NOTICE_DISTANCE := 300.0
const LOSE_DISTANCE := 380.0
const FLEE_DISTANCE := 160.0
const SPEED := 290.0
const FLEE_SECONDS := 1.3
## The end of the run, in which it slips out of sight.
const FADE_SECONDS := 0.4
const STILL_SECONDS := 1.0
const LOOK_AHEAD := 60.0


func can_be_met() -> bool:
	return state != State.FLEE


func opacity() -> float:
	if state != State.FLEE:
		return 1.0
	return clampf((FLEE_SECONDS - seconds) / FADE_SECONDS, 0.0, 1.0)


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := place.distance_to(player.place)
	# It must have seen the player stand still, so both times count.
	var is_calm := minf(seconds, player.still_seconds) >= STILL_SECONDS * nerve
	match state:
		State.WANDER:
			if distance > NOTICE_DISTANCE:
				return _wander(delta, place)
			_enter(State.WATCH)
		State.WATCH:
			if distance > LOSE_DISTANCE:
				reset()
			elif is_calm:
				_enter(State.SETTLED)
			elif distance < FLEE_DISTANCE * nerve and player.still_seconds == 0.0:
				_enter(State.FLEE)
		State.FLEE:
			if is_calm:
				_enter(State.SETTLED)
			elif seconds >= FLEE_SECONDS:
				event = Event.LEFT
			else:
				return _way_out(place, player.place) * SPEED
		State.SETTLED:
			if distance > LOSE_DISTANCE:
				reset()
	return Vector2.ZERO


## Away from the player, or along the edge of its home when that is in the way.
func _way_out(place: Vector2, from: Vector2) -> Vector2:
	var best := from.direction_to(place)
	var farthest := _distance_after(place, best, from)
	for index in 8:
		var direction := Vector2.from_angle(TAU * index / 8.0)
		var distance := _distance_after(place, direction, from)
		if distance > farthest + 1.0:
			best = direction
			farthest = distance
	return best


func _distance_after(place: Vector2, direction: Vector2, from: Vector2) -> float:
	return (place + direction * LOOK_AHEAD).clamp(home.position, home.end).distance_to(from)
