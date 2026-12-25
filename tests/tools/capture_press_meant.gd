extends SceneTree
## Pictures of what a press does: the last line of a talk and the press after it, with keys,
## a gamepad and touch; the mossling beside Corin; the stump from the south bank of the pool;
## a name box and the first choice after a battle while the player presses on.
##
##     godot --path . --script res://tests/tools/capture_press_meant.gd -- <folder> <prefix>
##
## It uses nothing that the game had not before, so the same script makes the pictures of
## an older version too.

const CORIN := Vector2(1014, 501)
const POOL := Vector2(1518, 537)

var _folder: String
var _prefix: String
var _main: Main
var _save_folder: DirAccess


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_prefix = OS.get_cmdline_user_args()[1]
	root.size = Vector2i(1280, 720)
	_save_folder = DirAccess.create_temp("nokomon_capture_press_meant")
	for way: String in ["keys", "gamepad", "touch"]:
		await _start()
		await _talk_with_corin(way)
		_main.free()
	await _start()
	await _mossling_beside_corin()
	_main.free()
	await _start(2)
	await _stump_from_the_south()
	_main.free()
	await _start()
	await _name_while_pressing_on()
	_main.free()
	await _start()
	await _choice_while_pressing_on()
	_main.free()
	quit()


func _start(snags := 0) -> void:
	DirAccess.remove_absolute(_save_folder.get_current_dir().path_join("save.json"))
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	if snags > 0:
		_main.session.world_state.set_fact(&"pool_snags_cleared", snags)
	_main.save_store = SaveStore.new(_save_folder.get_current_dir().path_join("save.json"))
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_main.world._wild._safe_seconds = INF
	await _wait(0.3)
	_main.world._wild.set_physics_process(false)


## Talk to the end, keep a picture of the last line, and press once more.
func _talk_with_corin(way: String) -> void:
	_main.world.place_player(CORIN + Vector2(40, 0))
	_main.world.player.face("left")
	await _wait(0.3)
	if way == "touch":
		# The first touch shows the controls, and the hand asks.
		_tap(Vector2(640, 200))
		await _wait(0.3)
		var hand: Control = (_main.get_node("TouchControls") as TouchControls)._buttons[&"interact"]
		_tap(hand.get_global_rect().get_center())
		await _wait(0.05)
	else:
		await _press(way)
	var last: Image = null
	for line in 12:
		if not _main.dialogue.visible:
			break
		await _wait(0.3)
		last = await _picture()
		await _press(way)
	if last != null:
		last.save_png(_path("last-line-" + way))
	if way == "keys":
		await _press(way)
		await _wait(0.5)
		await _save("press-after-the-last-line")


func _mossling_beside_corin() -> void:
	_main.world.place_player(CORIN + Vector2(60, 0))
	_main.world.player.face("left")
	var moss := _main.world.creature_named("Mossling")
	(moss.behavior_rules as CuriousBehavior).is_left_be = true
	moss.is_in_sight = true
	moss.position = _main.world.player.position + Vector2(21, 27) - Vector2(0, VisibleCreature.GROUND)
	moss.self_modulate.a = 1.0
	await _wait(0.4)
	await _save("mossling-beside-corin")


func _stump_from_the_south() -> void:
	_main.world.place_player(POOL + Vector2(225, 282))
	_main.world.player.face("up")
	await _wait(0.4)
	await _save("stump-from-the-south-bank")


func _name_while_pressing_on() -> void:
	_main.dialogue.ask("Mossling wants to come along. What will you call it?", "Mossling")
	await _wait(0.1)
	for press in 4:
		await _press("keys", "f")
		await _wait(0.25)
	await _save("name-after-pressing-on-keys")
	_key(KEY_ENTER)
	await _wait(0.6)
	_key(KEY_ENTER)
	await _wait(0.3)
	_main.dialogue.ask("Mossling wants to come along. What will you call it?", "Mossling")
	await _wait(0.1)
	var space: Button = _main.dialogue._board._rows[3][1]
	for press in 4:
		_tap(space.get_global_rect().get_center())
		await _wait(0.25)
	await _save("name-after-pressing-on-touch")


## A Mossling at level 7, 470 EXP short of level 8, wins and may change.
func _choice_while_pressing_on() -> void:
	var button := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 7)
	button.experience = 1450
	button.nickname = "Button"
	_main.session.party.push_front(button)
	_main.world.start_encounter(_main.world.creature_named("Mossling"))
	_main.battle.state.active(1).current_hp = 1
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0:
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame
	await _wait(0.3)
	for press in 6:
		await _press("keys")
		await _wait(0.25)
	await _save("first-choice-after-pressing-on")


func _press(way: String, letter := "") -> void:
	match way:
		"keys":
			for pressed in [true, false]:
				var event := InputEventKey.new()
				event.physical_keycode = KEY_F
				event.keycode = KEY_F
				event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
				event.pressed = pressed
				Input.parse_input_event(event)
		"gamepad":
			for pressed in [true, false]:
				var event := InputEventJoypadButton.new()
				event.button_index = JOY_BUTTON_A
				event.pressed = pressed
				Input.parse_input_event(event)
		"touch":
			_tap(Vector2(640, 200))
	await _wait(0.05)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)


func _tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = pressed
		Input.parse_input_event(event)


func _picture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _save(moment: String) -> void:
	(await _picture()).save_png(_path(moment))


func _path(moment: String) -> String:
	return _folder.path_join("%s-%s.png" % [_prefix, moment])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout
