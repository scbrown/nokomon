class_name DrawnBehavior
extends CreatureBehavior
## Comes closer by itself while the player stays still, a little way at a time, and
## runs home from a quick step. It takes the place of the creature's own behavior while
## the player watches it, and ends in WAIT beside them or in REST at home.

## Whoever moves faster than this frightens it. Slower steps only make it wait.
const QUICK := 120.0
const SPEED := 110.0
const FLEE_SPEED := 290.0
## It sets out as many times, with a long look before each.
const LEGS := 3
## The part of the time for each leg that it only looks.
const LOOK := 0.4
## Something solid may lie in the way, so it need not get all the way there or back.
const NEAR := 60.0
const FLEE_SECONDS_AT_MOST := 3.0

## Seconds of stillness that it needs.
var needed: float
## Where it stops, from the player's place.
var beside: Vector2
var calm := 0.0
var _start: Vector2
var _last_player := Vector2.INF


## `around` is where it may go meanwhile, more than its own home.
func _init(around: Rect2, start: Vector2, seconds_needed: float, stop_beside: Vector2) -> void:
	super(around, 0)
	_start = start
	needed = seconds_needed
	beside = stop_beside
	_enter(State.WATCH)


## Not while it is running away, and not once it has made up its mind.
func can_be_met() -> bool:
	return state in [State.WATCH, State.APPROACH]


func frighten() -> void:
	if can_be_met():
		_enter(State.FLEE)


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	var speed := 0.0 if _last_player == Vector2.INF else _last_player.distance_to(player.place) / delta
	_last_player = player.place
	if speed > QUICK:
		frighten()
	match state:
		State.FLEE:
			if place.distance_to(_start) <= 1.0 or seconds > FLEE_SECONDS_AT_MOST:
				_enter(State.REST)
				return Vector2.ZERO
			return _toward(delta, place, _start, FLEE_SPEED)
		State.WATCH, State.APPROACH:
			if speed > 0.0:
				_show(State.WATCH)
				return Vector2.ZERO
			calm += delta
			var goal := _start.lerp(player.place + beside, _way(calm / needed))
			if calm >= needed and place.distance_to(goal) <= NEAR:
				_enter(State.WAIT)
			elif place.distance_to(goal) > 1.0:
				_show(State.APPROACH)
				return _toward(delta, place, goal, SPEED)
			else:
				_show(State.WATCH)
	return Vector2.ZERO


## How much of the way it has come after this part of the time.
static func _way(part: float) -> float:
	var leg := minf(part, 1.0) * LEGS
	return minf((floorf(leg) + float(leg - floorf(leg) >= LOOK)) / LEGS, 1.0)


func _show(next: State) -> void:
	if state != next:
		_enter(next)
