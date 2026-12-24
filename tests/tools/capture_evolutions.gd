extends SceneTree
## Capture the evolved creatures in Fernwood beside the creatures they grow from,
## both idle frames, with every source pixel the same size as in the game:
## godot --path . --script tests/tools/capture_evolutions.gd -- /tmp/evolutions.png

## Grown form -> the resting place of each idle frame, next to its first form.
const PLACES := {
	"Mossbarrow": [Vector2(1103, 425), Vector2(1266, 425)],
	"Kilnvole": [Vector2(1345, 708), Vector2(1215, 708)],
	"Mirewarden": [Vector2(1740, 638), Vector2(1856, 638)],
}
## First forms are 32 pixels tall and grown forms 48, so they stand 1.5x as tall.
const GROWN_SCALE := 48.0 / 32.0


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	for species: String in PLACES:
		for frame in 2:
			var creature := VisibleCreature.new()
			creature.creature_name = species
			creature.creature_texture = load(
				"res://assets/gen/%s_idle_%d.png" % [species.to_lower(), frame]
			)
			creature.position = PLACES[species][frame]
			creature.scale = Vector2.ONE * GROWN_SCALE
			world.add_child(creature)
	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	world.player.position = Vector2(1280, 560)
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	world.free()
	quit(result)
