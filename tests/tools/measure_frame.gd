extends SceneTree
## How long the scripts of the world take in one frame, each part by itself, without a
## display and without drawing. For comparing two states of the game on one computer:
##
##     godot --headless --path . --fixed-fps 60 --script res://tests/tools/measure_frame.gd [-- <scenes>]
##
## A scene is a place and an hour, like "town-day". Without names it measures all of them,
## in about a minute. In each one the player first stands still and then walks to and fro.
##
## The game really runs meanwhile, but this script calls _physics_process() and _process() of
## every part itself, once for each frame, and looks at the clock before and after. Each
## figure is in microseconds for one frame: the mean of a round of 60 frames, and of several
## such rounds the best, because other work on the computer only ever makes it slower.
##
## Run both states in turn, several times and on the same cores, and compare the best.

const PLACES: Dictionary[String, Vector2] = {
	"town": Vector2(430, 500),
	"fernwood": Vector2(1420, 640),
	"farms": Vector2(-3040, 440),
}
## Seconds of the first day. It rains in its evening.
const HOURS: Dictionary[String, float] = {"day": 200.0, "evening": 450.0, "night": 640.0}
## The three that took most of a frame when this was written, and then all the others.
const PARTS: Array[String] = ["see_through", "wild_creatures", "interact_mark"]
const SETTLE_FRAMES := 60
const ROUNDS := 5
const ROUND_FRAMES := 60
const DELTA := 1.0 / 60.0

var _main: Main
var _physics: Array[Node] = []
var _frame: Array[Node] = []
## Script -> microseconds in this round.
var _spent: Dictionary[String, int] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var wanted := OS.get_cmdline_user_args()
	print("%-26s %s %8s %8s   %s" % ["microseconds in a frame", " ".join(PARTS.map(func(part: String) -> String: return "%14s" % part)), "three", "all", "next"])
	for place in PLACES:
		for hour in HOURS:
			var scene := "%s-%s" % [place, hour]
			if wanted.is_empty() or scene in wanted:
				await _measure(scene, PLACES[place], HOURS[hour])
	quit()


func _measure(scene: String, place: Vector2, seconds: float) -> void:
	var temporary := DirAccess.create_temp("nokomon_measure_frame")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	var facts := _main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(&"adaptation_glow", true)
	facts.set_fact(FarmsLayout.FOUND, true)
	root.add_child(_main)
	_main.session.clock.seconds = seconds
	_main.session.clock.turned.emit()
	# Nobody attacks meanwhile: a battle would stop everything else.
	_main.world._wild._safe_seconds = INF
	for walks: bool in [false, true]:
		_main.world.place_player(place)
		for frame in SETTLE_FRAMES:
			await process_frame
		_take_over()
		var best: Dictionary[String, float] = {}
		for round_index in ROUNDS:
			_spent.clear()
			for frame in ROUND_FRAMES:
				if walks:
					Input.action_press(&"move_right" if frame < ROUND_FRAMES / 2 else &"move_left")
					Input.action_release(&"move_left" if frame < ROUND_FRAMES / 2 else &"move_right")
				await process_frame
			for part in _spent:
				best[part] = minf(best.get(part, INF), float(_spent[part]) / ROUND_FRAMES)
		for action: StringName in [&"move_left", &"move_right"]:
			Input.action_release(action)
		_give_back()
		if not _main.world.player.input_enabled:
			push_error("%s: something else began here, so this says nothing" % scene)
		_report(scene + (", walking" if walks else ""), best)
	_main.free()


func _report(scene: String, best: Dictionary[String, float]) -> void:
	var line := "%-26s" % scene
	var three := 0.0
	for part in PARTS:
		three += best[part]
		line += " %14.1f" % best[part]
	var all := 0.0
	for part in best:
		all += best[part]
	var others := best.keys().filter(func(part: String) -> bool: return part not in PARTS)
	others.sort_custom(func(one: String, other: String) -> bool: return best[one] > best[other])
	var next := ", ".join(others.slice(0, 4).map(func(part: String) -> String: return "%s %.1f" % [part, best[part]]))
	print("%s %8.1f %8.1f   %s" % [line, three, all, next])


## From now on this script calls them, and not the engine.
func _take_over() -> void:
	_physics.clear()
	_frame.clear()
	for node: Node in _main.find_children("*", "", true, false):
		if node.get_script() == null or not node.can_process():
			continue
		if node.is_physics_processing() and node.has_method(&"_physics_process"):
			_physics.append(node)
			node.set_physics_process(false)
		if node.is_processing() and node.has_method(&"_process"):
			_frame.append(node)
			node.set_process(false)
	physics_frame.connect(_call_physics)
	process_frame.connect(_call_frame)


func _give_back() -> void:
	physics_frame.disconnect(_call_physics)
	process_frame.disconnect(_call_frame)
	for node in _physics:
		node.set_physics_process(true)
	for node in _frame:
		node.set_process(true)


func _call_physics() -> void:
	for node in _physics:
		var before := Time.get_ticks_usec()
		node._physics_process(DELTA)
		_note(node, before)


func _call_frame() -> void:
	for node in _frame:
		var before := Time.get_ticks_usec()
		node._process(DELTA)
		_note(node, before)


func _note(node: Node, before: int) -> void:
	var spent := Time.get_ticks_usec() - before
	var part: String = (node.get_script() as Script).resource_path.get_file().get_basename()
	_spent[part] = _spent.get(part, 0) + spent
