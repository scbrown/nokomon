extends SceneTree
## Capture a dressed companion in the world and in battle:
## godot --path . --script tests/tools/capture_cosmetics.gd -- /tmp/world.png /tmp/battle.png

func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await process_frame
	main.world.set_player_input_enabled(false)
	var vole := CreatureInstance.new(load("res://src/data/creatures/cindervole.tres"), 4)
	main.session.add_friend(vole)
	main._on_item_action_requested(&"copper_goggles")
	main._on_item_action_requested(&"green_neckerchief")
	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	main.world.player.position = main.world.creature_named("Cindervole").position + Vector2(-90, 40)
	var args := OS.get_cmdline_user_args()
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(args[0])
	main.world.start_encounter(main.world.creature_named("Cindervole"))
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	result = result if result != OK else root.get_texture().get_image().save_png(args[1])
	quit(result)
