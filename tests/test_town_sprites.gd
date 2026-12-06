extends SceneTree

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var counts := {"town_house": 0, "town_clinic": 0, "town_rail": 0, "town_fence": 0}
	for child in world.get_children():
		if not child is Sprite2D:
			continue
		var sprite := child as Sprite2D
		var asset := sprite.texture.resource_path.get_file().get_basename()
		if not counts.has(asset):
			continue
		counts[asset] += 1
		_expect(not sprite.centered, "source corner anchors placement")
		_expect(sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "crisp pixels")
		_expect(sprite.position == sprite.position.round(), "integer placement")
		_expect(sprite.texture.get_image().get_pixel(0, 0).a < 1.0 or asset == "town_rail", "transparent margins")
		_expect(sprite.get_rect().size == sprite.texture.get_size(), "whole sprite displayed")
	_expect(counts == {"town_house": 3, "town_clinic": 1, "town_rail": 16, "town_fence": 4}, "town props are sprite nodes")
	world.queue_free()
	await process_frame
	if failures == 0:
		print("Town sprite tests passed.")
	quit(failures)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
