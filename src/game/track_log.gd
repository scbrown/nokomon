class_name TrackLog
extends RefCounted
## Who walked where, and how fresh it still is. Only rules: no nodes, no input, no
## timers. How worn a track is follows from when it was made, from now, and from the rain
## between the two, so a night that the player sleeps through wears it as much as one
## that they walk through.
##
## A creature leaves the track that its CreatureDefinition names. All times are seconds
## since the first morning, see time_of().


class Track extends RefCounted:
	## The spawn that it belongs to, or another name for whoever walked.
	var maker: StringName
	## A key of KINDS.
	var kind: StringName
	var place: Vector2
	## Quarters of a turn, clockwise from walking up the picture.
	var quarter := 0
	var is_left := false
	var made := 0.0


## `stride`: from one track to the next. `life`: seconds until the last scent is gone.
## `apart`: from the middle of the way to each foot. The rain washes everything away but
## what is `deep`; that dries up only when the rain is over.
const KINDS: Dictionary[StringName, Dictionary] = {
	&"soot": {"stride": 30.0, "life": 150.0, "apart": 6.0},
	&"moss": {"stride": 33.0, "life": 150.0, "apart": 0.0},
	&"press": {"stride": 48.0, "life": 260.0, "apart": 0.0},
	&"ash": {"stride": 45.0, "life": 330.0, "apart": 12.0},
	&"wet": {"stride": 54.0, "life": 110.0, "apart": 15.0, "deep": true},
	&"boot": {"stride": 24.0, "life": 150.0, "apart": 9.0},
}
## Rain takes so long to wash a track away.
const WASH_SECONDS := 20.0
## The nose goes from one track to the newest one within this distance, so it takes no
## detour that the creature took.
const HOP := 75.0

## Oldest first. Some may be still to come, see lay().
var tracks: Array[Track] = []
## By maker.
var _last_place: Dictionary[StringName, Vector2] = {}
var _last_left: Dictionary[StringName, bool] = {}


static func time_of(clock: WorldClock) -> float:
	return (clock.day - 1) * WorldClock.DAY_SECONDS + clock.seconds


## Seconds of rain between two times.
static func rained(from: float, to: float) -> float:
	var sum := 0.0
	for day in range(floori(from / WorldClock.DAY_SECONDS), floori(to / WorldClock.DAY_SECONDS) + 1):
		var shower := WorldClock.SHOWERS[posmod(day, WorldClock.SHOWERS.size())]
		var start := day * WorldClock.DAY_SECONDS
		sum += maxf(0.0, minf(to, start + shower.y) - maxf(from, start + shower.x))
	return sum


## 1 for a track made just now, 0 for one that is gone or not made yet.
static func freshness(track: Track, now: float) -> float:
	if track.made > now:
		return 0.0
	var kind := KINDS[track.kind]
	var rain := rained(track.made, now)
	var worn: float = (now - track.made) / kind.life + rain / WASH_SECONDS
	if kind.get("deep", false):
		worn = (now - track.made - rain) / kind.life
	return clampf(1.0 - worn, 0.0, 1.0)


## Somebody stands here now. This makes a track whenever they have come a stride
## further, and returns it, or null.
func walk(maker: StringName, kind: StringName, place: Vector2, now: float) -> Track:
	var stride: float = KINDS[kind].stride
	var from: Vector2 = _last_place.get(maker, Vector2.INF)
	var way := from.distance_to(place)
	if way < stride:
		return null
	_last_place[maker] = place
	# Whoever comes back after a while was put there and did not walk.
	return _add(maker, kind, from, place, now) if way < 3 * stride else null


## All the tracks of a whole way at once, from a start time and with a speed.
func lay(maker: StringName, kind: StringName, route: PackedVector2Array, start: float, speed: float) -> void:
	var stride: float = KINDS[kind].stride
	var from := route[0]
	for index in range(1, floori(length_of(route) / stride) + 1):
		var place := along(route, index * stride)
		_add(maker, kind, from, place, start + index * stride / speed)
		from = place


static func length_of(route: PackedVector2Array) -> float:
	var sum := 0.0
	for index in range(1, route.size()):
		sum += route[index - 1].distance_to(route[index])
	return sum


## The place so far along the way.
static func along(route: PackedVector2Array, distance: float) -> Vector2:
	for index in range(1, route.size()):
		var leg := route[index - 1].distance_to(route[index])
		if distance <= leg:
			return route[index - 1].move_toward(route[index], distance)
		distance -= leg
	return route[-1]


func forget_worn(now: float) -> void:
	tracks = tracks.filter(func(track: Track) -> bool: return track.made > now or freshness(track, now) > 0.0)


func forget(maker: StringName) -> void:
	tracks = tracks.filter(func(track: Track) -> bool: return track.maker != maker)
	_last_place.erase(maker)


## The freshest track within reach, or null. Not of the makers in `without`.
func freshest(place: Vector2, reach: float, now: float, without: Array[StringName] = []) -> Track:
	var best: Track
	for track in tracks:
		if track.place.distance_to(place) > reach or without.has(track.maker) or freshness(track, now) == 0.0:
			continue
		if best == null or track.made > best.made:
			best = track
	return best


## Where the same creature went from there, or null where its way ends.
func after(track: Track, now: float) -> Track:
	var next: Track
	var newest: Track
	for other in tracks:
		if other.maker != track.maker or other.made <= track.made or freshness(other, now) == 0.0:
			continue
		if next == null or other.made < next.made:
			next = other
		if other.place.distance_to(track.place) <= HOP and (newest == null or other.made > newest.made):
			newest = other
	return newest if newest != null else next


func _add(maker: StringName, kind: StringName, from: Vector2, place: Vector2, made: float) -> Track:
	var track := Track.new()
	track.maker = maker
	track.kind = kind
	track.made = made
	track.quarter = posmod(roundi(from.direction_to(place).angle() / (TAU / 4)) + 1, 4)
	track.is_left = not _last_left.get(maker, false)
	_last_left[maker] = track.is_left
	var side := Vector2.LEFT if track.is_left else Vector2.RIGHT
	track.place = place + side.rotated(track.quarter * TAU / 4) * KINDS[kind].apart
	var index := tracks.size()
	while index > 0 and tracks[index - 1].made > made:
		index -= 1
	tracks.insert(index, track)
	return track
