extends SceneTree
## Plays the familiar's part of the game and saves a picture of each step.
##
##     godot --path . --script res://tests/tools/capture_familiar_story.gd -- <folder>

var _folder: String
var main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_cmdline_user_args()[0]
	main = load("res://src/main/main.tscn").instantiate()
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	var familiar := main.world.get_node("Familiar")

	await _press(KEY_F)
	await _save("1-opening")
	await _press(KEY_F)
	await create_timer(0.8).timeout
	await _press(KEY_F)
	await _save("2-naming")
	# A box for a name takes no confirming key at first.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _press(KEY_F, "F")
	await _press(KEY_I, "i")
	await _press(KEY_G, "g")
	await _press(KEY_ENTER)
	# One line about its name, three about the first friend.
	for line in 4:
		await _press(KEY_F)

	await _walk("move_right", 1.6, "3-following")
	await create_timer(0.8).timeout
	await _walk("move_left", 0.05)
	await create_timer(1.6).timeout
	await _press(KEY_F)
	await _save("4-greeting")
	await _press(KEY_F)

	main.world.place_player(Vector2(1890, 510))
	await _walk("move_right", 0.4)
	await _save("5-hollow-closed")
	await _press(KEY_F)
	await _press(KEY_F)

	main.world.place_player(Vector2(1650, 480))
	await create_timer(3.0).timeout
	await _save("6-lesson")
	await _walk("move_left", 0.05)
	await create_timer(0.1).timeout
	await _save("7-too-soon")
	await create_timer(familiar.WATCH_TIME + 0.2).timeout
	await _save("8-learned")
	await _press(KEY_F)
	await _press(KEY_F)

	main.world.place_player(Vector2(1860, 510))
	await _walk("move_right", 1.0)
	await create_timer(1.6).timeout
	await _save("9-hollow-open")
	await _walk("move_right", 1.7, "10-hollow-inside")
	quit()


## Walk for some seconds; the picture is taken on the way.
func _walk(action: String, seconds: float, picture := "") -> void:
	Input.action_press(action)
	await create_timer(seconds).timeout
	if not picture.is_empty():
		await _save(picture)
	Input.action_release(action)


func _save(picture: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
