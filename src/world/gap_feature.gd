class_name GapFeature
extends WorldFeature
## A gap with a surveyors' rod on both sides. The familiar glides over it with a line, once
## it has learned to, and the player follows on foot: one strand for the boots, one for the
## hands.
##
## It carries a line and not the player, because it reaches no higher than their knee. The
## line is laid double around the far rod, so that it can be pulled in from there and comes
## along. Nothing stays behind that a save would have to know. Where the gap is, whether the
## air carries and what is over there is up to the feature.

## The familiar has jumped and the wind has it or not, and somebody has begun to walk on
## the line.
signal jumped(is_carried: bool)
signal stepped_on

enum Stage { READY, GOING, FLYING, TYING, CROSSING, PULLING_IN, TURNING_BACK, DROPPING }

## Whoever is in here is asked needs_view().
const GROUP := &"gaps"
const REACH := 66.0
const PIXEL := ExplorationWorld.PIXEL
## The eyes of a rod, over its foot, and how high its picture is, in source pixels.
const FOR_BOOTS := 5
const FOR_HANDS := 18
const ROD_HEIGHT := 29
## Beside a rod that has to be seen from the other side, in units of the world.
const ROD_ROOM := 24.0
## Over whoever lies on the ground and whatever stands, and still in the Hollow's shade.
const LINE_Z := 1
const WALKER_Z := 2
const FLIGHT_SPEED := 235.0
const GO_SPEED := 200.0
const LINE_SPEED := 155.0
const PULL_SECONDS := 0.5
const TURN_SECONDS := 1.7
const DROP_SECONDS := 0.5
## On the last steps to the rod the feet come up to the line, and down again.
const STEP_UP := 36.0
## Around the far rod, once low and once high.
const AROUND: Array[Vector2] = [Vector2(24, 6), Vector2(0, -12), Vector2(-24, 6), Vector2(0, 15), Vector2(24, 6)]
const LINE_LIGHT := Color("#e2d3ad")
const LINE_DARK := Color("#9a7448")

## A world fact: the player has been over there.
var fact: StringName
## On both sides: the rod, where the player steps on, where the familiar jumps or lands, and
## where it waits. The feature sets them in _init().
var rods: Array[Vector2] = []
var stands: Array[Vector2] = []
var edges: Array[Vector2] = []
var waits: Array[Vector2] = []
## How high it flies, in source pixels.
var height := 18.0
## Up here one can jump down over the lower edge, and nobody can climb up. Without an area
## there is no such place.
var ledge := Rect2()
var drop_to := 0.0

## What the rod says without the skill, and what is over there the first time.
var rod_lines: PackedStringArray = []
var arrival_lines: PackedStringArray = []

var _stage := Stage.READY
var _familiar: WorldFeature
var _words := WorldWords.new()
var _strands: Array[Node2D] = []
var _from := 0
var _way := 0.0
var _turn := 0
## The ends of the line now, and how far it has been pulled in.
var _pulled := 0.0
var _start := Vector2.ZERO


## Call this at the end of setup().
func begin() -> void:
	add_to_group(GROUP)
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_familiar = world.get_node("Familiar")
	for rod in rods:
		WorldArt.stand(self, WorldArt.generated("survey_rod"), rod)
	# The strand for the boots runs behind the player, the one for the hands before them.
	for z: int in [LINE_Z, WALKER_Z]:
		var strand := Node2D.new()
		strand.z_index = z
		strand.position.y = maxf(rods[0].y, rods[1].y) + 60.0
		strand.draw.connect(_draw_strand.bind(strand, FOR_BOOTS if z == LINE_Z else FOR_HANDS))
		add_child(strand)
		_strands.append(strand)
	add_child(_words)
	# Whoever closes the game in the middle goes on where they stepped on.
	session.saving.connect(func() -> void:
		if _stage != Stage.READY and _stage != Stage.DROPPING:
			session.player_position = stands[_from]
		elif _stage == Stage.DROPPING:
			session.player_position = Vector2(world.player.position.x, drop_to)
	)


## Whether the air carries from this side now. If not, say_no() tells what one can see.
func carries(_side: int) -> bool:
	return true


func why_not() -> String:
	return ""


## Whoever is up there and has never been over the line comes from a game in which there was
## no ledge yet. They go on below it.
func wakes_at(place: Vector2) -> Vector2:
	# Its right end is where the farms end, and one can stand on that line.
	var is_up_there := ledge.grow(1.0).has_point(place)
	return _below_the_ledge(place) if is_up_there and not session.world_state.get_fact(fact) else place


func _below_the_ledge(place: Vector2) -> Vector2:
	return Vector2(clampf(place.x, ledge.position.x + 9.0, ledge.end.x - 9.0), drop_to)


func is_ready() -> bool:
	return _stage == Stage.READY


## Whether the player is at a rod or on the way over. The other side is then far up on an
## upright screen, where the notice stands.
func needs_view() -> bool:
	return _stage != Stage.READY or _side_at(world.player.position) >= 0


func mark_over(player_position: Vector2) -> Vector2:
	var side := _side_at(player_position)
	return WorldArt.over_height(rods[side], ROD_HEIGHT) if side >= 0 else NOBODY


func interact(player_position: Vector2) -> bool:
	var side := _side_at(player_position)
	if side < 0:
		return false
	if not session.familiar.glides():
		tell(rod_lines)
	else:
		_set_out(side)
	return true


func tell(lines: PackedStringArray) -> void:
	dialogue.say("", Array(lines).map(func(line: String) -> String:
		return line.replace("{name}", session.familiar.called())
	))


## The side whose rod is within reach, or -1.
func _side_at(place: Vector2) -> int:
	if _stage != Stage.READY:
		return -1
	for side in 2:
		if place.distance_to(rods[side]) <= REACH:
			return side
	return -1


func _set_out(side: int) -> void:
	_from = side
	if not _familiar.send_to(self, edges[side], "idle_" + _facing(side)):
		_words.say("%s is busy with something else." % session.familiar.called(), world.player.position)
		return
	_words.be_quiet()
	world.set_player_input_enabled(false)
	_start = world.player.position
	_begin(Stage.GOING)


func _begin(stage: Stage) -> void:
	_stage = stage
	_way = 0.0
	_turn = 0


func _physics_process(delta: float) -> void:
	var near := _from if _stage in [Stage.GOING, Stage.FLYING, Stage.TYING] else _side_at(world.player.position)
	if near >= 0 and session.familiar.glides():
		world._camera.show_too(Rect2(rods[1 - near], Vector2.ZERO).grow_individual(ROD_ROOM, ROD_HEIGHT * PIXEL, ROD_ROOM, 0))
	match _stage:
		Stage.READY:
			if world.player.input_enabled:
				_words.pass_time(delta)
				if _side_at(world.player.position) < 0:
					_words.end_soon()
				_look_for_a_jump()
		Stage.GOING:
			_go_to_the_rod(delta)
		Stage.FLYING:
			_fly(delta)
		Stage.TYING:
			_tie()
		Stage.CROSSING:
			_cross(delta)
		Stage.PULLING_IN:
			_pull_in(delta)
		Stage.TURNING_BACK:
			_turn_back(delta)
		Stage.DROPPING:
			_drop(delta)
	if _stage != Stage.READY:
		for strand in _strands:
			strand.queue_redraw()


func _go_to_the_rod(delta: float) -> void:
	if _lead(stands[_from], GO_SPEED * delta):
		world.player.led = Vector2.ZERO
		world.player.face(_facing(_from))
		if _familiar.is_there(self):
			_begin(Stage.FLYING if carries(_from) else Stage.TURNING_BACK)
			jumped.emit(_stage == Stage.FLYING)


func _fly(delta: float) -> void:
	var to := 1 - _from
	_way = minf(1.0, _way + delta * FLIGHT_SPEED / edges[0].distance_to(edges[1]))
	# Up quickly, and down slowly: it hangs from its ears.
	var up := height * sin(PI * pow(_way, 0.8))
	_familiar.fly(self, edges[_from].lerp(edges[to], _way), up, "glide_" + _facing(_from))
	if _way == 1.0:
		_begin(Stage.TYING)


func _tie() -> void:
	var to := 1 - _from
	var goal := waits[to] if _turn == AROUND.size() else rods[to] + AROUND[_turn]
	_familiar.send_to(self, goal, "idle_" + _facing(to))
	if not _familiar.is_there(self):
		return
	_turn += 1
	if _turn > AROUND.size():
		stepped_on.emit()
		world.player.z_index = WALKER_Z
		_start = stands[_from]
		_begin(Stage.CROSSING)


func _cross(delta: float) -> void:
	var player := world.player
	var goal := stands[1 - _from]
	var is_over := _lead(goal, LINE_SPEED * delta)
	_way = _start.distance_to(player.position) / _start.distance_to(goal)
	var near := minf(_start.distance_to(player.position), player.position.distance_to(goal))
	player.lift = roundf(clampf(near / STEP_UP, 0.0, 1.0) * FOR_BOOTS - _sag(_way))
	if is_over:
		player.led = Vector2.ZERO
		player.lift = 0.0
		player.z_index = 0
		_begin(Stage.PULLING_IN)


func _pull_in(delta: float) -> void:
	_way = minf(1.0, _way + delta / PULL_SECONDS)
	if _way < 1.0:
		return
	_stop()
	if session.world_state.get_fact(fact):
		session.save()
		return
	session.world_state.set_fact(fact, true)
	session.save()
	tell(arrival_lines)


## Nothing carries: it leaves the edge, feels it, and turns round in the air.
func _turn_back(delta: float) -> void:
	_way = minf(1.0, _way + delta / TURN_SECONDS)
	var out := sin(PI * _way)
	var facing := _facing(_from if _way < 0.5 else 1 - _from)
	_familiar.fly(self, edges[_from].lerp(edges[1 - _from], 0.3 * out), 9.0 * out, "glide_" + facing)
	if _way == 1.0:
		_stop()
		_words.say(why_not().replace("{name}", session.familiar.called()), world.player.position, 6.0)


func _stop() -> void:
	_stage = Stage.READY
	_familiar.call_back(self)
	world.set_player_input_enabled(true)
	for strand in _strands:
		strand.queue_redraw()


# --- Down from a ledge ------------------------------------------------------------


func _look_for_a_jump() -> void:
	var player := world.player
	if not ledge.has_point(player.position) or player.velocity.y <= 0.0 or player.position.y < ledge.end.y - 9.0:
		return
	world.set_player_input_enabled(false)
	player.z_index = LINE_Z
	_start = player.position
	_begin(Stage.DROPPING)


func _drop(delta: float) -> void:
	var player := world.player
	_way = minf(1.0, _way + delta / DROP_SECONDS)
	player.position.y = lerpf(_start.y, drop_to, _way * _way)
	player.lift = roundf(6.0 * sin(PI * _way))
	if _way == 1.0:
		player.lift = 0.0
		player.z_index = 0
		_stage = Stage.READY
		world.set_player_input_enabled(true)


# --- Helpers ----------------------------------------------------------------------


## The player walks there by themselves. True once they have come.
func _lead(goal: Vector2, step: float) -> bool:
	var player := world.player
	player.led = goal - player.position
	player.position = player.position.move_toward(goal, step)
	return player.position == goal


## The way from this side to the other: left, right, up or down.
func _facing(side: int) -> String:
	var way := rods[1 - side] - rods[side]
	if absf(way.x) >= absf(way.y) * 0.5:
		return "right" if way.x > 0.0 else "left"
	return "down" if way.y > 0.0 else "up"


## So many source pixels the line gives under somebody who has come so far.
func _sag(way: float) -> float:
	return 2.0 * sin(PI * way)


func _draw_strand(strand: Node2D, over_foot: int) -> void:
	if _stage < Stage.FLYING or _stage > Stage.TURNING_BACK:
		return
	var eye := Vector2(0, -over_foot * PIXEL)
	var points: Array[Vector2] = [rods[_from] + eye]
	match _stage:
		Stage.FLYING, Stage.TYING, Stage.TURNING_BACK:
			points.append(_familiar.teeth())
		Stage.CROSSING:
			points.append(world.player.position + eye + Vector2(0, _sag(_way) * PIXEL))
			points.append(rods[1 - _from] + eye)
		Stage.PULLING_IN:
			points = [(rods[_from] + eye).lerp(rods[1 - _from] + eye, _way), rods[1 - _from] + eye]
	for index in points.size() - 1:
		_draw_line(strand, points[index] - strand.position, points[index + 1] - strand.position)


## A pixel wide, twisted from two colors, and hanging a little where nobody stands on it.
func _draw_line(strand: Node2D, from: Vector2, to: Vector2) -> void:
	var way := to - from
	var steps := int(maxf(absf(way.x), absf(way.y)) / PIXEL)
	var hang := 0.0 if _stage == Stage.CROSSING else 4.0 * PIXEL
	for index in steps + 1:
		var part := index / float(maxi(steps, 1))
		var place := from + way * part + Vector2(0, hang * 4.0 * part * (1.0 - part))
		strand.draw_rect(Rect2(place.snappedf(PIXEL), Vector2.ONE * PIXEL), LINE_LIGHT if index % 3 != 0 else LINE_DARK)
