extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var terrain := world.get_node("Terrain") as TileMapLayer
	var shrubs := world.get_node("FernwoodShrubs") as TileMapLayer
	assert(terrain.tile_set.tile_size == Vector2i(32, 32))
	assert(terrain.get_used_cells().size() == 60 * 34)
	assert(terrain.get_cell_atlas_coords(Vector2i(25, 14)) == Vector2i(3, 0))
	assert(terrain.get_cell_atlas_coords(Vector2i(10, 10)) == Vector2i(2, 0))
	assert(shrubs.get_used_cells().size() == 9)
	for layer: TileMapLayer in [terrain, shrubs]:
		assert(layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
		for cell in layer.get_used_cells():
			assert(layer.get_cell_tile_data(cell) != null)
	assert(terrain.z_index < shrubs.z_index)
	world.queue_free()
	await process_frame
	print("Fernwood tile tests passed.")
	quit()
