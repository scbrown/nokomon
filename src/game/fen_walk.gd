class_name FenWalk
extends RefCounted
## The way over the fen, as rules without nodes, input or timers. It is there only while the
## first in the row walks it: the moss bears whoever steps where she has just stepped, from
## the bank where she set out up to where she is now. She waits for somebody who falls
## behind, and turns round for somebody who has turned back.
##
## Wherever somebody stands on the way it stays firm until they are on a bank again, and
## she fetches everybody back at any hour, so the fen can shut nobody in.
##
## Places are in source pixels from the corner of FenInside.

enum Bank { NEAR, FAR }

## From the graves to the far bank.
const WAY: PackedVector2Array = [
	Vector2(300, 352), Vector2(312, 304), Vector2(268, 270), Vector2(200, 278), Vector2(142, 244),
	Vector2(166, 198), Vector2(246, 190), Vector2(302, 156), Vector2(262, 122), Vector2(250, 92),
]
## So far from its middle one can stand.
const WIDTH := 11.0
const SPEED := 44.0
## The moss bears nobody nearer to her than this: the small one walks there.
const HEEL := 38.0
## She stops when they are so far behind, and goes on when they are this near again.
const WAIT := 80.0
const GO_ON := 52.0
## Whoever comes so near to her on a bank is taken along. What there is to see on the far
## bank is farther off than that.
const MEET := 36.0
## Whoever has left the way for so long does not want to go over now.
const PATIENCE := 4.0

## How far along WAY she is.
var walked := 0.0
## Where she set out, and whether she is under way.
var from := Bank.NEAR
var is_under_way := false
var is_waiting := false
var _left_alone := 0.0
## Whoever has just come over has to go a little way off before she takes them back.
var _has_met := false


static func length() -> float:
	return TrackLog.length_of(WAY)


static func place_at(distance: float) -> Vector2:
	return TrackLog.along(WAY, clampf(distance, 0.0, length()))


func place() -> Vector2:
	return place_at(walked)


## How far along the way the nearest place to this one is, on the part between the two.
static func nearest(place_value: Vector2, first := 0.0, last := INF) -> float:
	var best := 0.0
	var best_distance := INF
	var before := 0.0
	for index in range(1, WAY.size()):
		var leg := WAY[index - 1].distance_to(WAY[index])
		var low := clampf(first - before, 0.0, leg)
		var high := clampf(last - before, 0.0, leg)
		if before <= last and before + leg >= first:
			var on_leg := clampf((place_value - WAY[index - 1]).dot((WAY[index] - WAY[index - 1]) / leg), low, high)
			var distance := place_value.distance_to(WAY[index - 1].move_toward(WAY[index], on_leg))
			if distance < best_distance:
				best_distance = distance
				best = before + on_leg
		before += leg
	return best


## The part of the way that is out of the water, as its two ends. Empty while nobody walks.
func risen() -> Vector2:
	if not is_under_way:
		return Vector2.ZERO
	return Vector2(0.0, walked) if from == Bank.NEAR else Vector2(walked, length())


## The part that bears somebody now: all of it once she is over.
func firm() -> Vector2:
	if not is_under_way or _is_over():
		return risen()
	if from == Bank.NEAR:
		return Vector2(0.0, maxf(walked - HEEL, 0.0))
	return Vector2(minf(walked + HEEL, length()), length())


func _is_over() -> bool:
	return walked == (length() if from == Bank.NEAR else 0.0)


## The nearest place to this one where the moss bears, or Vector2.INF without any.
func firm_place(place_value: Vector2) -> Vector2:
	var part := firm()
	if part.x == part.y:
		return Vector2.INF
	var middle := place_at(nearest(place_value, part.x, part.y))
	return middle + (place_value - middle).limit_length(WIDTH)


func bears(place_value: Vector2) -> bool:
	return firm_place(place_value).distance_to(place_value) < 0.01


func _is_near(who: Vector2, bank: int) -> bool:
	return bank == from and who.distance_to(place()) <= MEET


## Whether somebody has come to her to be taken over.
func is_asked(who: Vector2, bank: int) -> bool:
	return not is_under_way and not _has_met and _is_near(who, bank)


## `who` is where the player stands, and `bank` the one that they stand on, or -1 on the way.
func advance(delta: float, who: Vector2, bank: int) -> void:
	if not is_under_way:
		if is_asked(who, bank):
			is_under_way = true
			_left_alone = 0.0
		_has_met = _has_met and _is_near(who, bank)
		return
	if _is_over():
		if bank == -1:
			return
		# On a bank, whichever it is. She is ready there for the next time.
		begin_anew(bank as Bank)
		_has_met = true
		return
	var away := place().distance_to(who)
	is_waiting = away > (GO_ON if is_waiting else WAIT)
	if not is_waiting:
		_left_alone = 0.0
		walked = move_toward(walked, length() if from == Bank.NEAR else 0.0, SPEED * delta)
	elif bank == from:
		_left_alone += delta
		if _left_alone >= PATIENCE:
			begin_anew(from)


## She stands at this end of the way, and the moss bears nobody.
func begin_anew(bank: Bank) -> void:
	from = bank
	walked = 0.0 if bank == Bank.NEAR else length()
	is_under_way = false
	is_waiting = false
	_has_met = false
	_left_alone = 0.0
