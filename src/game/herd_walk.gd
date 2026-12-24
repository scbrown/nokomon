class_name HerdWalk
extends RefCounted
## Where the herd is at the farms, from the clock and the answer alone: no nodes, no
## input, no timers of its own. The clock stands still while the player talks or battles,
## and so does the herd.
##
## They come from dusk until the morning, again and again, so nobody waits long for them.
## Places are in source pixels from the corner of the farms.

## One time that all of them come and go. The evening and the night hold six of them.
const ROUND := 70.0
const SPEED := 18.0
## The next one follows so many seconds after the one before.
const APART := 2.3
const NORTH := Vector2(482, -40)

## The way of each: places, and how many seconds they stand there. A young one follows
## the first. How many come is a part of the answer.
const WAYS: Dictionary[String, Array] = {
	# Up to the bank and back again.
	PathDecision.UNDECIDED: [[NORTH, 0], [Vector2(482, 356), 11], [NORTH, 0]],
	PathDecision.THROUGH: [[NORTH, 0], [Vector2(480, 380), 1], [Vector2(480, 500), 0], [Vector2(486, 640), 14], [Vector2(488, 850), 0]],
	# West along the stakes, past the mill and up to the hill road.
	PathDecision.AROUND: [[NORTH, 0], [Vector2(480, 242), 5], [Vector2(214, 244), 0], [Vector2(160, 236), 0], [Vector2(158, 130), 0], [Vector2(-40, 104), 0]],
	PathDecision.LANE: [[NORTH, 0], [Vector2(480, 380), 1], [Vector2(480, 500), 0], [Vector2(486, 850), 0]],
}
## True for a young one, in the order in which they walk.
const WHO: Dictionary[String, Array] = {
	PathDecision.UNDECIDED: [false, true, false, false],
	PathDecision.THROUGH: [false, true, false, true, false],
	PathDecision.AROUND: [false, false, false],
	PathDecision.LANE: [false, true, false, false],
}
## Where they stand they do not all stand in one place.
const BESIDE: Array[Vector2] = [Vector2(0, 0), Vector2(20, 8), Vector2(-26, -14), Vector2(30, -22), Vector2(-14, -40)]
## In the field there is room, and they lie and graze far apart.
const IN_THE_FIELD: Array[Vector2] = [Vector2(-26, 24), Vector2(6, 44), Vector2(62, -14), Vector2(22, 62), Vector2(0, -48)]

## The best moment to look at them, by the place of the first one: they stand at the
## bank, lie down in the field, look at the first cloth, or come out of the arch.
const SIGHT: Dictionary[String, Vector2] = {
	PathDecision.UNDECIDED: Vector2(482, 356),
	PathDecision.THROUGH: Vector2(460, 664),
	PathDecision.AROUND: Vector2(480, 242),
	PathDecision.LANE: Vector2(481, 560),
}


class Step:
	var is_there := false
	var place := Vector2.ZERO
	## down, up, left or right.
	var facing := "down"
	var is_walking := false
	## Head down in the grass.
	var is_grazing := false


## From dusk until the morning.
static func is_time(clock: WorldClock) -> bool:
	return clock.part() != WorldClock.Part.MORNING


## Which time of this evening and night it is, from 0.
static func round_of(clock: WorldClock) -> int:
	return int((clock.seconds - WorldClock.start_of(WorldClock.Part.EVENING)) / ROUND)


static func step_of(index: int, goes: String, clock: WorldClock) -> Step:
	var step := Step.new()
	if not is_time(clock):
		return step
	var seconds := fposmod(clock.seconds - WorldClock.start_of(WorldClock.Part.EVENING), ROUND) - index * APART
	if seconds < 0.0:
		return step
	var way := way_of(index, goes)
	for leg in range(1, way.size()):
		var from: Vector2 = way[leg - 1][0]
		var to: Vector2 = way[leg][0]
		var needed := from.distance_to(to) / speed_of(goes)
		if seconds < needed:
			step.is_there = true
			step.is_walking = true
			step.place = from.lerp(to, seconds / needed)
			step.facing = facing_along(to - from)
			return step
		seconds -= needed
		if seconds < way[leg][1]:
			step.is_there = true
			step.place = to
			step.facing = facing_along(to - from)
			if is_field(goes, leg):
				step.is_grazing = true
				step.facing = "right" if index % 2 == 0 else "left"
			return step
		seconds -= way[leg][1]
	return step


## Its own way: beside the others where all of them stand.
static func way_of(index: int, goes: String) -> Array:
	var result := []
	for leg: Array in WAYS[goes]:
		var beside := Vector2.ZERO
		if leg[1] > 1:
			beside = IN_THE_FIELD[index] if is_field(goes, result.size()) else BESIDE[index]
		# Those behind leave a little earlier, so that the last one is not left alone.
		result.append([leg[0] + beside, maxf(0.0, leg[1] - (index * APART * 0.5 if leg[1] > 1 else 0.0))])
	return result


static func is_field(goes: String, leg: int) -> bool:
	return goes == PathDecision.THROUGH and leg == 3


## Their way is longer or shorter, and each round has room for all of it.
static func speed_of(goes: String) -> float:
	return SPEED if goes == PathDecision.UNDECIDED or goes == PathDecision.LANE else SPEED * 1.2


static func facing_along(way: Vector2) -> String:
	if absf(way.x) > absf(way.y):
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"


## Seconds of a round until the first one can be watched there.
static func seconds_to_sight(goes: String) -> float:
	var seconds := 0.0
	var way := way_of(0, goes)
	for leg in range(1, way.size()):
		var from: Vector2 = way[leg - 1][0]
		var to: Vector2 = way[leg][0]
		var on_the_way := Geometry2D.get_closest_point_to_segment(SIGHT[goes], from, to)
		if on_the_way.distance_to(SIGHT[goes]) < 1.0:
			return seconds + from.distance_to(on_the_way) / speed_of(goes)
		seconds += from.distance_to(to) / speed_of(goes) + way[leg][1]
	return seconds
