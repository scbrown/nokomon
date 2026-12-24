extends SceneTree

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var player := PlayerController.new()
	root.add_child(player)
	player.set_physics_process(false)
	var sprite := player.get_node("Sprite") as AnimatedSprite2D
	for direction in ["down", "up", "left", "right"]:
		var frames := sprite.sprite_frames
		_expect(frames.get_frame_count("walk_" + direction) == 4, "four walk beats")
		_expect(frames.get_frame_count("idle_" + direction) == 1, "one idle pose")
		for index in range(4):
			_expect(frames.get_frame_texture("walk_" + direction, index).get_size() == Vector2(24, 24), "24px pose")
	for entry in [["move_left", "left"], ["move_right", "right"], ["move_up", "up"], ["move_down", "down"]]:
		Input.action_press(entry[0])
		player._physics_process(1.0 / 60.0)
		_expect(sprite.animation == StringName("walk_" + entry[1]), "movement faces " + entry[1])
		var idle_image := sprite.sprite_frames.get_frame_texture("idle_" + entry[1], 0).get_image()
		var step_image := sprite.sprite_frames.get_frame_texture("walk_" + entry[1], 1).get_image()
		_expect(idle_image.get_data() != step_image.get_data(), "step artwork differs from idle")
		var start_frame := sprite.frame
		await create_timer(0.15).timeout
		_expect(sprite.frame != start_frame, "walk advances")
		Input.action_release(entry[0])
		player._physics_process(1.0 / 60.0)
		_expect(sprite.animation == StringName("idle_" + entry[1]), "stop retains facing")
	Input.action_press("move_up")
	player.input_enabled = false
	player._physics_process(1.0 / 60.0)
	_expect(player.velocity == Vector2.ZERO, "input lock stops movement")
	_expect(sprite.animation == &"idle_down", "input lock retains last facing")
	Input.action_release("move_up")
	player.queue_free()
	await process_frame
	if failures == 0:
		print("Player animation tests passed.")
	quit(failures)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
