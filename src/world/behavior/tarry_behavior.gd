class_name TarryBehavior
extends CreatureBehavior
## For an animal that keeps to one place. By day it goes its round and gives way to whoever
## walks into it, in the evening it waits at its post, and at night it sleeps there. Once
## `is_along` is set it goes where the player goes, on the player's own way round things,
## and sits down where the town ends. Whoever goes on and then comes back for it finds it
## in WAIT.

const STROLL := 95.0
const HURRY := 170.0
## At each stop of its round it has something to do for so long.
const STOP_SHORT := 5.0
const STOP_LONG := 9.0
## Whoever walks up nearer than this while it works sees it go on to its next stop.
const ELBOW_ROOM := 100.0
## Behind the player, and behind the familiar as well.
const REST_GAP := 100.0
const START_GAP := 135.0
const SLOWEST := 80.0
const FASTEST := 320.0
## The way the player went is kept in steps of this length.
const CRUMB := 12.0
## So far away somebody has left it behind, and comes back if they come back.
const LEFT_BEHIND := 220.0
const BESIDE := 100.0
## So far away they have gone on without it. Whoever is farther than the second did not walk
## there: they are at the farms, and may still come back.
const GONE_ON := 420.0
const VANISHED := 1400.0

## Where it belongs.
var post: Vector2
## The stops of its round by day.
var stops: Array[Vector2]
## It goes along inside this, and never leaves it.
var town: Rect2
## Set from outside: it waits at its post now.
var is_waiting := false
## Set from outside: at its post it looks at the player who is this near, and not elsewhere.
var notices := 0.0
## Set from outside: the player is behind a door.
var is_player_inside := false
## Whether it goes along with the player.
var is_along := false:
	set(value):
		if value != is_along:
			is_along = value
			has_sat_down = false
			_farthest = 0.0
			_trail.clear()
			reset()
## It has come to a stop of its round, and has its nose in something.
var is_searching := false
## It sits where the town ends, and will not go farther.
var has_sat_down := false
## How far away the player has been since.
var _farthest := 0.0
## To the player, at the last step.
var distance := 0.0
var _is_outside := false
var _trail: Array[Vector2] = []
var _stop := 0
var _busy_for := STOP_SHORT


func _init(home_area: Rect2, random_seed: int, own_post: Vector2, round_stops: Array[Vector2], town_area: Rect2) -> void:
	post = own_post
	stops = round_stops
	town = town_area
	super(home_area, random_seed)


## It is no opponent for anybody who walks up to it.
func can_be_met() -> bool:
	return false


## The hour and the rain come after what it has promised itself, see _act().
func step(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	seconds += delta
	event = Event.NONE
	is_searching = false
	return _act(delta, place, player)


func is_at_post(place: Vector2) -> bool:
	return place.distance_to(post) <= 1.0


func is_left_behind() -> bool:
	return has_sat_down and _farthest >= LEFT_BEHIND


func has_gone_on() -> bool:
	return has_sat_down and _is_outside and distance >= GONE_ON and distance < VANISHED


func _act(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	distance = place.distance_to(player.place)
	if is_along:
		return _go_along(delta, place, player)
	if is_sleepy:
		return _keep_to(delta, place, post, State.SLEEP)
	if is_waiting:
		return _keep_to(delta, place, post, State.WATCH if distance <= notices else State.WANDER)
	if shelter != Vector2.INF:
		return _keep_to(delta, place, shelter, State.SHELTER)
	return _work(delta, place, player)


func _keep_to(delta: float, place: Vector2, goal: Vector2, there: State) -> Vector2:
	if place.distance_to(goal) > 1.0:
		_show(State.WANDER)
		return _toward(delta, place, goal, STROLL)
	_show(there)
	return Vector2.ZERO


func _work(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	_show(State.WANDER)
	if place.distance_to(stops[_stop]) > 1.0:
		var is_pressed := player.still_seconds == 0.0 and distance < ELBOW_ROOM
		return _toward(delta, place, stops[_stop], HURRY if is_pressed else STROLL)
	is_searching = true
	_busy_for -= delta
	if _busy_for <= 0.0 or (player.still_seconds == 0.0 and distance < ELBOW_ROOM):
		_stop = (_stop + 1) % stops.size()
		_busy_for = _random.randf_range(STOP_SHORT, STOP_LONG)
	return Vector2.ZERO


func _go_along(delta: float, place: Vector2, player: PlayerView) -> Vector2:
	if is_player_inside:
		_trail.clear()
		_show(State.SETTLED)
		return Vector2.ZERO
	_is_outside = not town.has_point(player.place)
	if has_sat_down:
		return _stay()
	var last := _trail[-1] if not _trail.is_empty() else place
	if not _is_outside and last.distance_to(player.place) >= CRUMB:
		_trail.append(player.place)
	if _is_outside and _trail.is_empty():
		has_sat_down = true
		_farthest = distance
		return _stay()
	var gap := place.distance_to(player.place)
	var is_late := _is_outside or gap > (REST_GAP if state == State.APPROACH else START_GAP)
	if not is_late or _trail.is_empty():
		if gap <= REST_GAP:
			_trail.clear()
		_show(State.SETTLED)
		return Vector2.ZERO
	_show(State.APPROACH)
	while _trail.size() > 1 and place.distance_to(_trail[0]) < CRUMB:
		_trail.remove_at(0)
	if place.distance_to(_trail[0]) <= 1.0:
		_trail.remove_at(0)
		return Vector2.ZERO
	return _toward(delta, place, _trail[0], clampf((gap - REST_GAP) * 4.0, SLOWEST, FASTEST))


func _stay() -> Vector2:
	_farthest = maxf(_farthest, distance)
	if is_left_behind():
		_show(State.WAIT if distance <= BESIDE else State.WATCH)
	elif _is_outside:
		_show(State.WATCH)
	else:
		# They have only looked over the edge.
		has_sat_down = false
	return Vector2.ZERO


func _show(next: State) -> void:
	if state != next:
		_enter(next)
