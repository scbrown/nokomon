class_name DroveWalk
extends RefCounted
## The herd on the old lower path in Fernwood, after the answer at the farms, and what
## Drovewyrm does when it passes. All of it comes from the clock and the answer alone: no
## nodes, no input, no timers. Places are in world units, where the feet are.
##
## They come out of the thicket in the southeast, go west past the four stones to the
## carved stone and on to the south. Only in the evening: at night Drovewyrm is cold.

## What Drovewyrm does in a round. While nobody decided anything it only ever RESTS here.
enum Last { RESTS, RISES, GOES, LOOKS, RETURNS }

const FIRST_ROUND := 362.0
const ROUND := 58.0
const ROUNDS := 3
## Where nobody is in their way they are calm, and in a hurry where they find no rest.
const SPEED := {PathDecision.THROUGH: 54.0, PathDecision.LANE: 96.0}
const APART := {PathDecision.THROUGH: 2.3, PathDecision.LANE: 1.1}
## Beyond the south edge of the world, where nobody sees them come and go.
const WAY: Array[Vector2] = [Vector2(1860, 1236), Vector2(1860, 927), Vector2(960, 927), Vector2(948, 1236)]

## Drovewyrm lies here, and goes as far as that.
const HOME := Vector2(1752, 897)
const END := Vector2(1092, 897)
const RETURN_SPEED := 72.0
## It gets up as the last one passes, and sets out when that one is so far ahead.
const ROOM_AHEAD := 150.0
## It looks after them for so long at the end, or where it lies if it was too late.
const LOOKS_SECONDS := 6.0
## In the lane nobody walks slowly. When it is up, the last one is as far away as this.
const TOO_FAR := 420.0


class LastStep:
	var does := Last.RESTS
	var place := HOME


static func passes(goes: String) -> bool:
	return SPEED.has(goes)


## Which time of this evening it is, from 0, or -1 while none of them is about.
static func round_of(goes: String, clock: WorldClock) -> int:
	if not passes(goes) or clock.seconds < FIRST_ROUND:
		return -1
	var index := int((clock.seconds - FIRST_ROUND) / ROUND)
	return index if index < ROUNDS else -1


static func step_of(index: int, goes: String, clock: WorldClock) -> HerdWalk.Step:
	var step := HerdWalk.Step.new()
	if round_of(goes, clock) < 0 or index >= HerdWalk.WHO[goes].size():
		return step
	var gone: float = (_seconds(clock) - index * APART[goes]) * SPEED[goes]
	for leg in range(1, WAY.size()):
		var length := WAY[leg - 1].distance_to(WAY[leg])
		if gone >= 0.0 and gone < length:
			step.is_there = true
			step.is_walking = true
			step.place = WAY[leg - 1].lerp(WAY[leg], gone / length)
			step.facing = HerdWalk.facing_along(WAY[leg] - WAY[leg - 1])
			return step
		gone -= length
	return step


static func last_step(goes: String, clock: WorldClock) -> LastStep:
	var step := LastStep.new()
	if round_of(goes, clock) < 0:
		return step
	var since := _seconds(clock) - seconds_until_last_is_at(HOME.x, goes)
	if goes == PathDecision.LANE:
		since -= TOO_FAR / SPEED[goes]
		if since >= 0.0 and since < LOOKS_SECONDS:
			step.does = Last.LOOKS
		return step
	var speed: float = SPEED[goes]
	var waits := ROOM_AHEAD / speed
	var way := HOME.distance_to(END)
	if since < 0.0:
		return step
	if since < waits:
		step.does = Last.RISES
		return step
	since -= waits
	if since < way / speed:
		step.does = Last.GOES
		step.place = HOME.move_toward(END, since * speed)
		return step
	since -= way / speed
	step.place = END
	if since < LOOKS_SECONDS:
		step.does = Last.LOOKS
		return step
	since -= LOOKS_SECONDS
	step.place = END.move_toward(HOME, since * RETURN_SPEED)
	step.does = Last.RETURNS if step.place != HOME else Last.RESTS
	return step


## Seconds of a round until the last of them walks past this place on the path.
static func seconds_until_last_is_at(x: float, goes: String) -> float:
	var length := WAY[0].distance_to(WAY[1]) + WAY[1].x - x
	return (HerdWalk.WHO[goes].size() - 1) * float(APART[goes]) + length / float(SPEED[goes])


static func _seconds(clock: WorldClock) -> float:
	return fmod(clock.seconds - FIRST_ROUND, ROUND)


# --- Whoever goes with them ---


## Somebody who goes along beside or behind them, from the four stones to the end.
class Company:
	## As far from Drovewyrm as this one is still with them.
	const NEAR := 360.0
	## Of its way, so much together is enough.
	const ENOUGH := 0.6
	var _together := 0.0
	var _all := 0.0

	func forget() -> void:
		_together = 0.0
		_all = 0.0

	func note(delta: float, step: LastStep, place: Vector2, player: Vector2) -> void:
		if step.does != Last.GOES:
			return
		_all += delta
		if place.distance_to(player) <= NEAR:
			_together += delta

	## It has come to the end, and they are still there.
	func is_enough(step: LastStep, player: Vector2) -> bool:
		return step.does == Last.LOOKS and _all > 0.0 and _together >= _all * ENOUGH and player.distance_to(END) <= NEAR

	func part() -> float:
		return _together / _all if _all > 0.0 else 0.0


# --- Where nobody goes any more ---


## The day on which the herd was led around. From then on the moss grows over the stones.
const ALONE_SINCE := &"drove_alone_since"
const GROWN_AFTER: Array[int] = [3, 8]


## 0, 1 or 2: how much of the row is under the moss.
static func moss(goes: String, facts: WorldState, clock: WorldClock) -> int:
	if goes != PathDecision.AROUND:
		return 0
	var days: int = clock.day - int(facts.get_fact(ALONE_SINCE, clock.day))
	return GROWN_AFTER.filter(func(needed: int) -> bool: return days >= needed).size()
