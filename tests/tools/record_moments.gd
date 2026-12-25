extends SceneTree
## The moving pictures of the README and the book: single frames of the running game, with a
## temporary save, fifteen for each second.
##
##     godot --path . --resolution 640x360 --fixed-fps 60 --script res://tests/tools/record_moments.gd -- <folder> <moment>
##
## The moments are day, friend and battle. scripts/shown.py makes them all and puts the
## frames together.

const FRAME_EVERY := 4
const TOWN := Vector2(560, 560)
const CLEARING := Vector2(1180, 470)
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
		"friend":
			await _friend()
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


## A Mossling comes over, takes a treat from the hand and gets a name. Then Corin introduces himself.
func _friend() -> void:
	await _start(2, 40, CLEARING)
	var moss := _main.world.creature_named("Mossling")
	_main.world.place_player(moss.position + Vector2(-70, 0))
	_records = true
	while not (moss.waits_for_player() and moss.is_in_reach()):
		await process_frame
	await _wait(0.8)
	await _key(KEY_F)
	await _wait(1.4)
	await _key(KEY_F)
	while not _main.dialogue.visible:
		await process_frame
	# What it says about this is cut, and the numbers after it as well.
	_records = false
	await _wait(1.0)
	await _key(KEY_F)
	await _wait(1.6)
	await _key(KEY_F)
	await _wait(0.6)
	_records = true
	await _wait(0.4)
	for letter in "Fern":
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter.unicode_at(0))
		await _wait(0.15)
	await _wait(0.6)
	await _key(KEY_ENTER)
	_records = false
	await _wait(1.0)
	while _main.progress.visible:
		await _key(KEY_F)
		await _wait(0.8)
	await _wait(1.0)
	_records = true
	await _wait(1.6)
	await _key(KEY_F)
	_records = false
	while _main.dialogue.visible:
		await _wait(1.0)
		await _key(KEY_F)
	var corin: Vector2 = _main.world.get_node("Rival")._corin.position
	_main.world.place_player(corin + Vector2(110, 6))
	await _wait(0.5)
	_records = true
	Input.action_press("move_left")
	while _main.world.player.position.x > corin.x + 42.0:
		await process_frame
	Input.action_release("move_left")
	await _wait(0.3)
	await _key(KEY_F)
	await _wait(3.0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _key(code: Key, letter := 0) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter if pressed else 0
		event.pressed = pressed
		Input.parse_input_event(event)
		await process_frame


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
