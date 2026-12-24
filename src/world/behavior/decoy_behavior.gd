class_name DecoyBehavior
extends CreatureBehavior
## Leads whoever comes near away from its nest, always a few steps ahead. While the
## player stands still it walks back, and after a while there it trusts them: then it
## is in WAIT. A step in between and it begins again.

const NOTICE_DISTANCE := 330.0
const LOSE_DISTANCE := 430.0
## A little slower than the player, so that whoever wants to can catch up.
const LEAD_SPEED := 190.0
const RETURN_SPEED := 90.0
const AHEAD := 150.0
## It looks at a player who has stopped for so long before it turns back.
const LOOK_SECONDS := 1.0
## Nobody's boots may be this near to the nest.
const NEST_ROOM := 80.0

var nest: Vector2
## Seconds of stillness that it needs.
var needed: float
var calm := 0.0


func _init(home_area: Rect2, random_seed: int, nest_place: Vector2, seconds_needed: float) -> void:
	nest = nest_place
	needed = seconds_needed
	super(home_area, random_seed)


func reset() -> void:
	super()
	calm = 0.0


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var distance := nest.distance_to(player.place)
	if state == State.WANDER:
		if distance > NOTICE_DISTANCE:
			return _wander(delta, place)
		_enter(State.WATCH)
	if distance > LOSE_DISTANCE:
		reset()
		return Vector2.ZERO
	if player.still_seconds == 0.0:
		calm = 0.0
		_show(State.FLEE)
		return _toward(delta, place, _ahead_of(player.place), LEAD_SPEED)
	if distance < NEST_ROOM:
		calm = 0.0
		_show(State.WATCH)
		return Vector2.ZERO
	calm += delta
	if calm < LOOK_SECONDS:
		_show(State.WATCH)
	elif place.distance_to(nest) > 1.0:
		_show(State.APPROACH)
		return _toward(delta, place, nest, RETURN_SPEED)
	elif calm < needed:
		_show(State.SETTLED)
	else:
		_show(State.WAIT)
	return Vector2.ZERO


## On the far side of the player, away from the nest, as far as its home goes.
func _ahead_of(player_place: Vector2) -> Vector2:
	var away := nest.direction_to(player_place)
	if away == Vector2.ZERO:
		away = Vector2.LEFT
	return (player_place + away * AHEAD).clamp(home.position, home.end)


func _show(next: State) -> void:
	if state != next:
		_enter(next)
