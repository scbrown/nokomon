extends SceneTree
## Walks from the start to every place in the map table of docs/book/src/making/map.md
## with the movement keys, and looks for places where the player would be shut in.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const START := Vector2(430, 500)
## Place, and how near the player must come: features stand in some of them.
const PLACES := {
	"clinic door": [Vector2(634, 800), 12],
	"mill": [Vector2(735, 336), 12],
	"garden": [Vector2(768, 393), 12],
	"elder": [Vector2(309, 420), 12],
	"child": [Vector2(576, 420), 12],
	"porter": [Vector2(840, 555), 12],
	"milliner": [Vector2(369, 921), 12],
	"bottles at the end of the rails": [Vector2(426, 588), 12],
	"marigolds by the pool": [Vector2(1467, 736), 12],
	"cocoons by the grove": [Vector2(1860, 288), 12],
	"antlers in the Hollow": [Vector2(2100, 648), 12],
	"burrow": [Vector2(954, 780), 12],
	"old stump": [Vector2(1335, 312), 12],
	"path out of town": [Vector2(1090, 500), 12],
	"glade behind the boulder": [Vector2(1056, 240), 12],
	"Mossling clearing": [Vector2(1180, 430), 12],
	"Srmimilghel clearing": [Vector2(1376, 512), 12],
	"Cindervole clearing": [Vector2(1360, 740), 12],
	"second Mossling": [Vector2(1130, 770), 12],
	"Gloamoth grove": [Vector2(1670, 330), 12],
	"path to the old graves": [Vector2(1725, 72), 12],
	"ferns to watch from": [Vector2(1656, 486), 12],
	"reeds at the pool": [Vector2(1578, 557), 12],
	"south shore of the pool": [Vector2(1662, 840), 12],
	"tracks at the pool": [Vector2(1872, 696), 12],
	"boater on the fence": [Vector2(912, 459), 12],
	"collar under the trees": [Vector2(1250, 1010), 12],
	"Hollow entrance": [Vector2(1914, 510), 12],
	"seedlings in the Hollow": [Vector2(2364, 816), 24],
	"guardian": [Vector2(2450, 512), 120],
	"roots": [Vector2(2592, 505), 12],
	"sluice": [Vector2(2721, 570), 12],
}
## Every place on this grid is looked at.
const GRID := 12
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const KEYS := {Vector2i.RIGHT: "move_right", Vector2i.LEFT: "move_left", Vector2i.DOWN: "move_down", Vector2i.UP: "move_up"}

var failures := 0
var world: ExplorationWorld
var free: Dictionary[Vector2i, bool] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	world = ExplorationWorld.new()
	root.add_child(world)
	var dialogue := DialogueBox.new()
	root.add_child(dialogue)
	var session := GameSession.new()
	# Every way that opens in the course of the game is open.
	for fact: StringName in [&"adaptation_glow", &"adaptation_burrow", &"tunnel_open", &"den_found", &"guardian_calmed", &"rival_beaten", &"adaptation_move", &"farms_ditch_open"]:
		session.world_state.set_fact(fact, true)
	session.world_state.set_fact(&"hollow_tree_fell", 1)
	session.world_state.set_fact(&"familiar_name", "Wick")
	world.add_features(session, dialogue)
	# Nobody comes in the way; creatures have tests of their own.
	world._wild.set_physics_process(false)
	_expect(world.player.position == START, "the player starts at %s" % START)

	for y in range(GRID, ExplorationWorld.WORLD_SIZE.y, GRID):
		for x in range(GRID, ExplorationWorld.WORLD_SIZE.x, GRID):
			var place := Vector2(x, y)
			if world._inside_world(place) == place and not world._is_blocked(place):
				free[Vector2i(x, y) / GRID] = true
	var reached := _ways_from(Vector2i(START / GRID))
	_check_nobody_is_shut_in(reached)

	# One long walk past all of them.
	for place: String in PLACES:
		await _walk_to(PLACES[place][0], PLACES[place][1], place)
	await _walk_to(START, 12, "start, all the way back")
	world.free()
	dialogue.free()
	print("world walks: %d failure(s)" % failures)
	quit(1 if failures else 0)


## From cell to the cell before it, for every cell that can be reached.
func _ways_from(start: Vector2i) -> Dictionary[Vector2i, Vector2i]:
	var before: Dictionary[Vector2i, Vector2i] = {start: start}
	var next: Array[Vector2i] = [start]
	var index := 0
	while index < next.size():
		var at := next[index]
		index += 1
		for side in SIDES:
			var cell := at + side
			if free.has(cell) and not before.has(cell) and not world._is_blocked(Vector2(at + cell) * GRID / 2):
				before[cell] = at
				next.append(cell)
	return before


func _check_nobody_is_shut_in(reached: Dictionary) -> void:
	var shut_in: Array[Vector2] = []
	var ledge: Rect2 = world.get_node("CleftGap").ledge.grow(1)
	for cell in free:
		# Only a line leads up to the ledge behind the cleft, and test_gliding.gd goes there.
		if not reached.has(cell) and not ledge.has_point(Vector2(cell * GRID)):
			shut_in.append(Vector2(cell * GRID))
	_expect(shut_in.is_empty(), "%d places have no way to the start: %s" % [shut_in.size(), shut_in.slice(0, 8)])


func _walk_to(goal: Vector2, near: float, label: String) -> void:
	var player := world.player
	var ways := _ways_from(Vector2i((player.position / GRID).round()))
	var end := Vector2i(-1, -1)
	for cell in ways:
		if (Vector2(cell * GRID) - goal).length() < (Vector2(end * GRID) - goal).length():
			end = cell
	_expect((Vector2(end * GRID) - goal).length() <= near, "there is a way to: " + label)
	var corners: Array[Vector2i] = []
	var at := end
	while ways[at] != at:
		corners.append(at)
		at = ways[at]
	corners.reverse()
	for index in corners.size():
		var side := corners[index] - (corners[index - 1] if index > 0 else at)
		if index + 1 < corners.size() and corners[index + 1] - corners[index] == side:
			continue
		if not await _hold(side, Vector2(corners[index] * GRID)):
			_expect(false, "the player gets stuck at %s on the way to: %s" % [player.position, label])
			return
	_expect(player.position.distance_to(goal) <= near + GRID, "the player walks to: %s, %s" % [label, player.position])


## Walk to one side until the player is there, or gets no further.
func _hold(side: Vector2i, target: Vector2) -> bool:
	var player := world.player
	var way := Vector2(side)
	Input.action_press(KEYS[side])
	var last := INF
	while (target - player.position).dot(way) > 2.0:
		await physics_frame
		var left := (target - player.position).dot(way)
		if left == last and player.velocity != Vector2.ZERO:
			break
		last = left
	Input.action_release(KEYS[side])
	await physics_frame
	return (target - player.position).dot(way) <= 2.0


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
