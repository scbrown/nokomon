class_name SmallLife
extends RefCounted
## How one of the small animals of a habitat acts: a bird, a frog, the moorhen on the
## pond. Only rules: no nodes, no input, no timers. They belong to nobody, cannot be
## battled and have no page in the Field Journal. They sit, peck and hop, and are off as
## soon as somebody comes too fast or too near.

enum State { SIT, PECK, HOP, LEAVE, AWAY, RETURN }
enum Kind { BIRD, FROG, SWIMMER }

const PAUSE := Vector2(0.8, 3.2)
const PECK_SECONDS := 0.9
## A hop goes this far at most, and never farther than this from the place it likes.
const HOP_LENGTH := 30.0
const HOP_SPEED := 78.0
const ROAM := 42.0
## Whoever walks frightens them from here on, and whoever stands still only from there.
const SHY := 165.0
const SHY_OF_STANDING := 54.0
const LEAVE_SPEEDS: Dictionary[Kind, float] = {Kind.BIRD: 330.0, Kind.FROG: 210.0, Kind.SWIMMER: 84.0}
## A bird is gone after so long, and a frog has dived.
const LEAVE_SECONDS: Dictionary[Kind, float] = {Kind.BIRD: 1.5, Kind.FROG: 0.45, Kind.SWIMMER: 2.0}
## They come back no sooner than this, and only to a place where nobody walks about.
const AWAY_SECONDS := 9.0
const FADE_SECONDS := 0.4
## How high a bird is when it is gone.
const RISE := 210.0

var kind: Kind
## Where it likes to be.
var spot: Vector2
## Where a frog leaps to. Birds go away from the player.
var refuge := Vector2.INF
var place: Vector2
## Over the ground, while it flies.
var height := 0.0
var faces_right := false
var state := State.SIT
var seconds := 0.0
## How soon it is off, as Habitats.nerve_in().
var nerve := 1.0
## It has just taken off.
var has_left := false
var _random := RandomNumberGenerator.new()
var _pause := 1.0
var _goal: Vector2
var _way := Vector2.ZERO


func _init(its_kind: Kind, its_spot: Vector2, random_seed: int) -> void:
	kind = its_kind
	spot = its_spot
	place = its_spot
	_random.seed = random_seed
	faces_right = _random.randf() < 0.5
	_sit()


func is_away() -> bool:
	return state == State.AWAY


## 1 is in plain view.
func opacity() -> float:
	match state:
		State.AWAY:
			return 0.0
		State.LEAVE:
			return clampf((LEAVE_SECONDS[kind] - seconds) / FADE_SECONDS, 0.0, 1.0)
		State.RETURN:
			return clampf(seconds / FADE_SECONDS, 0.0, 1.0)
	return 1.0


func step(delta: float, player: Vector2, player_walks: bool) -> void:
	seconds += delta
	has_left = false
	var near := place.distance_to(player)
	if state in [State.SIT, State.PECK, State.HOP] and near < (SHY if player_walks else SHY_OF_STANDING) * nerve:
		_leave(player)
		return
	match state:
		State.SIT:
			if seconds >= _pause:
				_do_something()
		State.PECK:
			if seconds >= PECK_SECONDS:
				_sit()
		State.HOP:
			place = place.move_toward(_goal, HOP_SPEED * (0.4 if kind == Kind.SWIMMER else 1.0) * delta)
			if place == _goal:
				_sit()
		State.LEAVE:
			place += _way * LEAVE_SPEEDS[kind] * delta
			if kind == Kind.BIRD:
				height = RISE * seconds / LEAVE_SECONDS[kind]
			if seconds >= LEAVE_SECONDS[kind]:
				_enter(State.AWAY)
				height = 0.0
		State.AWAY:
			var is_quiet := spot.distance_to(player) > SHY * nerve or not player_walks and spot.distance_to(player) > SHY_OF_STANDING * nerve
			if seconds >= AWAY_SECONDS * nerve and is_quiet:
				place = spot
				_enter(State.RETURN)
		State.RETURN:
			# A bird comes down from above, and the others are simply there again.
			height = RISE * 0.3 * (1.0 - opacity()) if kind == Kind.BIRD else 0.0
			if seconds >= FADE_SECONDS:
				height = 0.0
				_sit()


func _do_something() -> void:
	if kind != Kind.SWIMMER and _random.randf() < 0.5:
		_enter(State.PECK)
		return
	var side := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.4, 1.0) * HOP_LENGTH
	if kind == Kind.SWIMMER:
		side *= Vector2(3.0, 0.6)
	_goal = spot + (place + side - spot).limit_length(ROAM * (2.0 if kind == Kind.SWIMMER else 1.0))
	faces_right = _goal.x > place.x
	_enter(State.HOP)


func _sit() -> void:
	_pause = _random.randf_range(PAUSE.x, PAUSE.y)
	_enter(State.SIT)


func _leave(player: Vector2) -> void:
	_way = player.direction_to(place) if refuge == Vector2.INF else place.direction_to(refuge)
	if _way == Vector2.ZERO:
		_way = Vector2.LEFT
	if kind == Kind.BIRD:
		# Never straight up or down the picture, where a wing is hard to see.
		_way = Vector2(signf(_way.x) if _way.x != 0.0 else 1.0, clampf(_way.y, -0.5, 0.2)).normalized()
	faces_right = _way.x > 0.0
	has_left = true
	_enter(State.LEAVE)


func _enter(next: State) -> void:
	state = next
	seconds = 0.0
