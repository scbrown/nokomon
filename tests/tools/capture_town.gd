extends SceneTree

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	root.size = Vector2i(1280, 1088)
	root.content_scale_size = Vector2i(1280, 1088)
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	world.player.position = Vector2(640, 544)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var destination := OS.get_cmdline_user_args()[0]
	var result := root.get_texture().get_image().save_png(destination)
	quit(result)
