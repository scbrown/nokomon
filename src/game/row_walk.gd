class_name RowWalk
extends RefCounted
## The old row, once more: whoever has understood Drovewyrm's pictures goes ahead from its
## bed along the lower path in Fernwood, early in the morning, and some of those who live
## around here come along behind, with Drovewyrm last. Only rules: no nodes, no input, no
## timers. The herd comes at dusk (DroveWalk), so the two never meet.
##
## Who comes is what the player has made of the place: how it is in Fernwood now, where the
## water went, and what became of the old path at the farms.

enum Phase { WALKS, PASSES, DONE, LOST }

const WALKED := &"old_row_walked"
## The sun is low, and behind somebody who goes west.
const UNTIL := 150.0
const HOME := DroveWalk.HOME
## They walk here, a little south of the bed.
const WAY_Y := 912.0
## Here the tracks end, by the stone.
const END := Rect2(912, 816, 216, 150)
const SPEED := 92.0
## Between the player and the first one, and from each to the next.
const GAP := 96.0
const APART := 69.0
## So far behind is the last one before somebody had better wait, and before it gives up.
const FAR := 520.0
const LOST_FROM := 860.0
## Where they turn south at the end, and so far they are seen on that way.
const TURN_X := 936.0
const SEEN_SOUTH := 130.0
## So far from the player they go past, and there the last one stops.
const BESIDE := 57.0
const LAST_STOPS := 84.0
const PAST := 40.0
## So far from the bed they begin to be seen, and there they are seen whole.
const OUT_FROM := 40.0

const YOUNG := &"young"
## Somebody is missing, and they keep the place free.
const NOBODY := &""
## Beaten in Fernwood lately, from which on fewer come, and none of those who live there.
const FEWER_FROM := 5
const NONE_FROM := Habitats.WARY_FROM
const NONE_IN_PICTURE := 0
const FEW_IN_PICTURE := 2

var phase := Phase.WALKS
var row: Array[StringName] = []
var _lead := HOME.x
var _passed := 0.0
var _y := WAY_Y
var _stop_x := END.get_center().x
## The last one has seen somebody far ahead of it.
var is_far := false


func _init(who: Array[StringName]) -> void:
	row = who


static func is_time(clock: WorldClock) -> bool:
	return clock.seconds < UNTIL


## Who comes, the first one first. The last is always Drovewyrm.
static func who_comes(session: GameSession) -> Array[StringName]:
	var result: Array[StringName] = []
	var beaten := Habitats.beaten_in(session, Habitats.FERNWOOD)
	if beaten < NONE_FROM:
		result.append(&"mossling")
	match PathDecision.made(session.world_state):
		PathDecision.THROUGH, PathDecision.LANE:
			result.append(YOUNG)
		PathDecision.AROUND:
			result.append(NOBODY)
	if Habitats.water(session) in [Habitats.Water.OPENED, Habitats.Water.FREE, Habitats.Water.FULL]:
		result.append(&"brackenewt")
	if beaten < FEWER_FROM:
		result.append(&"cindervole")
	result.append(OldTalk.DROVEWYRM)
	return result


## The picture of it that Drovewyrm shows.
static func picture(session: GameSession) -> StringName:
	var others := who_comes(session).filter(func(who: StringName) -> bool: return who != NOBODY).size() - 1
	if others <= NONE_IN_PICTURE:
		return &"row_none"
	return &"row_few" if others <= FEW_IN_PICTURE else &"row_many"


func advance(delta: float, player: Vector2, is_still: bool) -> void:
	if phase == Phase.PASSES:
		if is_still:
			_passed += SPEED * delta
			# The last one is there, and the one before it has gone past, too.
			if place_of(row.size() - 1).x <= _stop_x and (row.size() == 1 or place_of(row.size() - 2).x <= player.x - PAST):
				phase = Phase.DONE
		# Otherwise they wait where they are.
		return
	if phase != Phase.WALKS:
		return
	# They never turn round, and nobody pushes past who walks ahead.
	_lead = minf(_lead, maxf(player.x + GAP, _lead - SPEED * delta))
	var behind := place_of(row.size() - 1).distance_to(player)
	is_far = behind > FAR
	if behind > LOST_FROM:
		phase = Phase.LOST
	elif END.has_point(player) and is_still and _lead <= player.x + GAP + 1.0:
		phase = Phase.PASSES
		_y = player.y + BESIDE if player.y <= 900.0 else maxf(player.y - BESIDE, END.position.y + 51.0)
		_stop_x = minf(player.x + LAST_STOPS, _lead + (row.size() - 1) * APART)


## Where the feet of this one are.
func place_of(index: int) -> Vector2:
	var x := _lead + index * APART
	if phase == Phase.WALKS or phase == Phase.LOST:
		return Vector2(minf(x, HOME.x), WAY_Y)
	# Nobody was to be seen beyond the bed before, and nobody is now.
	x -= _passed
	var y := move_toward(WAY_Y, _y, _passed)
	if index == row.size() - 1:
		return Vector2(maxf(x, _stop_x), y)
	return Vector2(x, y) if x >= TURN_X else Vector2(TURN_X, y + TURN_X - x)


## From 0 to 1: they come out of the ferns by the bed, and go into the trees in the south.
func opacity_of(index: int) -> float:
	var x := _lead + index * APART
	if phase == Phase.WALKS or phase == Phase.LOST:
		return 1.0 if index == row.size() - 1 else clampf((HOME.x - x - OUT_FROM) / (APART - OUT_FROM), 0.0, 1.0)
	return 1.0 if index == row.size() - 1 else clampf(1.0 - (TURN_X - x + _passed) / SEEN_SOUTH, 0.0, 1.0)
