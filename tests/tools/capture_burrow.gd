extends SceneTree
## Plays the lesson at the burrow and what comes of it, with a temporary save, and
## saves a picture of each stage.
##
##     godot --path . --script res://tests/tools/capture_burrow.gd -- <folder>

const Burrow := preload("res://src/world/features/burrow.gd")
const Buried := preload("res://src/world/features/buried.gd")

var _folder: String
var _saves: DirAccess
var _main: Main
var _familiar: WorldFeature


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	_saves = DirAccess.create_temp("nokomon_capture_burrow")
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_saves.get_current_dir().path_join("save.json"))
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	_familiar = _main.world.get_node("Familiar")
	var burrow := _main.world.get_node("Burrow")
	var buried := _main.world.get_node("Buried")
	var tunnel := _main.world.get_node("Tunnel")

	_stand_at(Buried.FINDS[0].place + Vector2(6, 42), "up")
	await _press(KEY_F)
	await _save("0-turned-earth")
	await _talk()
	_stand_at(Burrow.PLACE + Vector2(0, 78), "up")
	await _until(func() -> bool: return _familiar.is_there(burrow))
	await _save("1-curious")
	for stone in 2:
		await _until(func() -> bool: return burrow._watched > 1.6)
		await _save("2-watching" if stone == 0 else "4-trying")
		await _until(func() -> bool: return burrow._stuck)
		await _wait(0.2)
		await _press(KEY_F)
		await _wait(1.4)
		if stone == 0:
			await _save("3-lifting")
		await _until(func() -> bool: return burrow._cleared() > stone)
		await _wait(0.6)
		await _talk()
	await _until(func() -> bool: return burrow._dug > 1.2)
	await _save("5-digging-along")
	await _until(func() -> bool: return _main.session.familiar.digs())
	await _press(KEY_F)
	await _save("6-learned")
	await _talk()

	_stand_at(Buried.FINDS[0].place + Vector2(24, 40), "up")
	await _until(func() -> bool: return buried._dug > 0.8)
	await _save("7-digging-by-itself")
	await _until(func() -> bool: return buried._uncovered.has(0))
	await _wait(0.8)
	await _save("8-found")

	# Its neighbors would stand in the picture.
	_main.world._wild.set_physics_process(false)
	_stand_at(DenInside.STUMP + Vector2(-66, 54), "up")
	await _until(func() -> bool: return tunnel._dug > 1.4)
	await _save("9-opening-the-stump")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _talk()
	await _until(func() -> bool: return _familiar.is_there(tunnel))
	await _save("10-way-down")
	Input.action_press("move_left")
	await _wait(0.1)
	Input.action_release("move_left")
	tunnel.interact(DenInside.STUMP)
	await _until(func() -> bool: return _main.dialogue.visible)
	await _talk()
	_main.world.player.position = DenInside.at(Vector2(160, 146))
	await _wait(0.8)
	await _save("11-den")
	_main.session.world_state.set_fact(Familiar.GLOW_FACT, true)
	_familiar._show_look()
	_main.world.player.position = DenInside.at(Vector2(180, 100))
	_main.world.player.face("up")
	await _wait(0.5)
	await _press(KEY_F)
	await _save("12-wall")
	await _talk()
	_main.party_screen.open_party()
	await _wait(0.2)
	_main.party_screen._familiar_card.grab_focus()
	await _save("13-party-screen")
	_saves = null
	quit()


func _stand_at(place: Vector2, facing: String) -> void:
	_main.world.place_player(place)
	_main.world.player.face(facing)


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)


func _until(reached: Callable) -> void:
	var end := Time.get_ticks_msec() + 20000
	while not reached.call():
		if Time.get_ticks_msec() > end:
			push_error("this never came: %s" % reached)
			quit(1)
			return
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
