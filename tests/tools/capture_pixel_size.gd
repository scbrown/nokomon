extends SceneTree
## Town and forest at real size: godot --script tests/tools/capture_pixel_size.gd -- FOLDER


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var folder: String = OS.get_cmdline_user_args()[0]
	for shot: Array in [["town", Vector2(640, 860)], ["forest", Vector2(1290, 470)]]:
		world.place_player(shot[1])
		for frame in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(folder.path_join(shot[0] + ".png"))
	quit()
