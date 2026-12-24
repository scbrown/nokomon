extends SceneTree
## Plays the scene at Brackenewt's pool and saves a picture of each stage.
##
##     godot --path . --script res://tests/tools/capture_pool.gd -- <folder>

const Pool := preload("res://src/world/features/pool.gd")

var _folder: String
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1280, 720)
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false

	_stand_at(Vector2(72, 12), "right")
	await _wait(0.3)
	await _save("0-choked")
	await _press(KEY_F)
	await _talk()
	Input.action_press("move_left")
	await _wait(0.2)
	Input.action_release("move_left")
	await _wait(0.2)
	await _save("0-hiding")

	await _clear(Vector2(186, 288), "1-brush-cleared")
	await _clear(Vector2(66, 288), "2-log-cleared")
	await _clear(Vector2(294, 150), "3-stump-cleared")
	while _main.dialogue._options.get_child_count() == 0:
		await _press(KEY_F)
	await _save("4-naming")
	await _press(KEY_W)
	await _press(KEY_F)
	# A box for a name takes no confirming key at first.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _save("4-own-name")
	await _press(KEY_ENTER)
	await _wait(1.5)
	await _save("5-experience")
	while _main.progress.visible:
		await _press(KEY_F)
	await _save("6-joined")
	quit()


func _clear(place: Vector2, picture: String) -> void:
	_stand_at(place, "up")
	await _press(KEY_F)
	await _wait(Pool.WORK_SECONDS * 0.7)
	if picture.begins_with("1"):
		await _save("1-brush-working")
	await _wait(Pool.WORK_SECONDS * 0.3 + 1.2)
	if picture.begins_with("3"):
		await _save(picture)
		return
	await _talk()
	await _save(picture)


func _stand_at(place: Vector2, facing: String) -> void:
	_main.world.place_player(Pool.ORIGIN + place)
	_main.world.player._facing = facing


func _talk() -> void:
	while _main.dialogue.visible:
		await _press(KEY_F)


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
