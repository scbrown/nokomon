extends SceneTree
## The moving pictures of the README and the book: single frames of the running game, with a
## temporary save, fifteen for each second.
##
##     godot --path . --resolution 640x360 --fixed-fps 60 --script res://tests/tools/record_moments.gd -- <folder> <moment>
##
## The moments are day, forest and battle. scripts/shown.py makes them all and puts the
## frames together.

const FRAME_EVERY := 4
const TOWN := Vector2(560, 560)
const FOREST := Vector2(1010, 600)
## So long the whole day takes in the picture.
const DAY_SECONDS := 9.0

var _folder: String
var _main: Main
var _temporary: DirAccess
var _records := false
var _frame := 0
var _taken := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.min_size = Vector2i.ZERO
	root.size = Vector2i(640, 360)
	# Only what is kept is drawn, so that it is quick without a graphics card.
	RenderingServer.render_loop_enabled = false
	process_frame.connect(_record)
	match OS.get_cmdline_user_args()[1]:
		"day":
			await _day()
		"forest":
			await _walk(FOREST, 330, "move_right", 6.0)
		"battle":
			await _battle()
	_records = false
	_main.free()
	_temporary = null
	quit()


func _day() -> void:
	await _start(2, 0, TOWN)
	_main.world._wild.set_physics_process(false)
	var clock := _main.session.clock
	_records = true
	var steps := int(DAY_SECONDS * 60.0)
	for step in steps:
		clock.seconds = WorldClock.DAY_SECONDS * float(step) / steps
		clock.turned.emit()
		await process_frame


func _walk(from: Vector2, seconds: float, way: String, how_long: float) -> void:
	await _start(2, seconds, from)
	_records = true
	await create_timer(0.4).timeout
	Input.action_press(way)
	await create_timer(how_long).timeout
	Input.action_release(way)
	await create_timer(0.8).timeout


## Puddle against two of Corin's, as in capture_switching.gd.
func _battle() -> void:
	await _start(2, 200, TOWN)
	var screen := _main.battle
	var newt := CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 8, "Puddle")
	newt.equip([&"undertow", &"pond_slap", &"still_pool"])
	var friends: Array[CreatureInstance] = [newt, CreatureInstance.new(ContentCatalog.creature(&"mossling"), 8, "Button")]
	var rivals: Array[CreatureInstance] = [
		CreatureInstance.new(ContentCatalog.creature(&"cindervole"), 9, "Clinker"),
		CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 7, "Lantern"),
	]
	screen.fight(friends, rivals, BattleState.Kind.RIVAL, _main.session.inventory)
	await _until_asked(screen)
	_records = true
	await create_timer(0.8).timeout
	for move: StringName in [&"pond_slap", &"undertow"]:
		screen._chosen.emit(BattleAction.use_move(move))
		await process_frame
		await _until_asked(screen)
	await create_timer(0.6).timeout


func _until_asked(screen: BattleScreen) -> void:
	while screen.menu.get_child_count() == 0 or screen._settling > 0.0:
		await process_frame


func _start(day: int, seconds: float, place: Vector2) -> void:
	_temporary = DirAccess.create_temp("nokomon_moments")
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_temporary.get_current_dir().path_join("save.json"))
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_main.world.place_player(place)
	_main.world._wild._safe_seconds = 100.0
	# What the town says when somebody arrives is over.
	for frame in 420:
		await process_frame


func _record() -> void:
	if not _records:
		return
	_frame += 1
	if _frame % FRAME_EVERY:
		return
	RenderingServer.force_draw(false)
	var picture := root.get_texture().get_image()
	picture.convert(Image.FORMAT_RGB8)
	if picture.save_png(_folder.path_join("%04d.png" % _taken)) != OK:
		push_error("Cannot save a frame in " + _folder)
	_taken += 1
