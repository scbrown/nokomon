extends SceneTree
## Walks through town, Fernwood and the farms at three hours, always the same way, and writes
## down what can be seen in each frame: the mark, every creature, and every tall thing that is
## see-through. With a display it also takes a picture every second or so. For showing that a
## change to the world's scripts changes nothing that the player sees:
##
##     godot --headless --path . --fixed-fps 60 --script res://tests/tools/compare_walks.gd -- <folder> [<walks>]
##     xvfb-run -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --fixed-fps 60 \
##         --script res://tests/tools/compare_walks.gd -- <folder> [<walks>]
##
## Do it once with each of the two states, into a folder of its own, and then `diff -r` them:
## no line and no picture may differ. A walk is a place and an hour, like "farms-night";
## "@7" behind it takes another way, "town-day@7". A creature that wants a battle gets
## none, and goes away.

const AREAS: Dictionary[String, Rect2] = {
	"town": Rect2(60, 200, 820, 800),
	"fernwood": Rect2(900, 200, 1000, 840),
	"farms": Rect2(-4700, -300, 3100, 2000),
}
const HOURS: Dictionary[String, float] = {"day": 200.0, "evening": 450.0, "night": 640.0}
const FRAMES := 3600
const PICTURE_EVERY := 90
## The player goes for so long to one place, and then somewhere else, or stands for a while.
const LONGEST_WAY := 240
const STANDS := 100
const MOVES: Dictionary[StringName, Vector2] = {
	&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT, &"move_up": Vector2.UP, &"move_down": Vector2.DOWN,
}

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var words := OS.get_cmdline_user_args()
	_folder = words[0]
	var walks := words.slice(1)
	if walks.is_empty():
		for area in AREAS:
			for hour in HOURS:
				walks.append("%s-%s" % [area, hour])
	for walk in walks:
		await _walk(walk)
	quit()


func _walk(walk: String) -> void:
	var scene := walk.get_slice("@", 0)
	var area := AREAS[scene.get_slice("-", 0)]
	var random := RandomNumberGenerator.new()
	random.seed = walk.get_slice("@", 1).to_int() if walk.contains("@") else 1
	seed(random.seed)
	var temporary := DirAccess.create_temp("nokomon_compare_walks")
	_start(temporary.get_current_dir().path_join("save.json"), HOURS[scene.get_slice("-", 1)])
	var world := _main.world
	world.place_player(area.get_center())
	var has_display := DisplayServer.get_name() != "headless"
	RenderingServer.render_loop_enabled = false
	var log_file := FileAccess.open(_folder.path_join(walk + ".txt"), FileAccess.WRITE)
	var goal := area.get_center()
	var left := 0
	for frame in FRAMES:
		if left <= 0 or world.player.position.distance_to(goal) < 8.0:
			goal = area.position + Vector2(random.randf(), random.randf()) * area.size
			left = LONGEST_WAY
			if random.randf() < 0.3:
				goal = world.player.position + Vector2.LEFT * 8.0
				left = STANDS
		left -= 1
		_steer(goal - world.player.position if left < LONGEST_WAY and goal.distance_to(world.player.position) > 8.0 else Vector2.ZERO)
		if _main.dialogue.visible:
			_main.dialogue._answered.emit(-1)
		await process_frame
		# Everything of this frame is over when the next step begins.
		await physics_frame
		log_file.store_line("%d %s" % [frame, _what_is_seen()])
		if has_display and frame % PICTURE_EVERY == 0:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_folder.path_join("%s-%04d.png" % [walk, frame]))
			RenderingServer.render_loop_enabled = false
	_steer(Vector2.ZERO)
	RenderingServer.render_loop_enabled = true
	_main.free()


func _start(save: String, seconds: float) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(save)
	var facts := _main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(&"adaptation_glow", true)
	facts.set_fact(FarmsLayout.FOUND, true)
	root.add_child(_main)
	_main.session.clock.seconds = seconds
	_main.session.clock.turned.emit()
	_main.world.battle_runner = _no_battle


func _no_battle(_opponents: Array[CreatureInstance], _kind: BattleState.Kind) -> StringName:
	_main.world.set_player_input_enabled(false)
	for frame in 20:
		await process_frame
	_main.world.set_player_input_enabled(true)
	return &"withdrawn"


func _steer(way: Vector2) -> void:
	for action in MOVES:
		if way.normalized().dot(MOVES[action]) > 0.38:
			Input.action_press(action)
		else:
			Input.action_release(action)


func _what_is_seen() -> String:
	var world := _main.world
	var mark: InteractMark = world.get_node("InteractMark")
	var words := PackedStringArray(["player", _exact(world.player.position), "mark", mark.visible, _exact(mark.position)])
	for creature: VisibleCreature in get_nodes_in_group(SeeThrough.SEEN).filter(func(who: Node) -> bool: return who is VisibleCreature):
		words.append_array(["|", creature.name, _exact(creature.feet()), _exact(creature.position), creature.is_visible_in_tree(), creature.is_in_sight, "%.5f" % creature.self_modulate.a])
		words.append_array([creature._sign._state, creature._sign._flashes, _exact(creature._sign.position), creature._faces_right, creature._shift, creature._lean, creature.creature_texture.resource_path])
		if creature.behavior_rules != null:
			words.append_array([creature.behavior_rules.state, "%.5f" % creature.behavior_rules.seconds])
	for thing: Node2D in get_nodes_in_group(SeeThrough.TALL):
		if thing.modulate.a != 1.0:
			words.append_array(["|", _exact(thing.global_position), "%.5f" % thing.modulate.a])
	return " ".join(words)


static func _exact(place: Vector2) -> String:
	return "(%.4f,%.4f)" % [place.x, place.y]
