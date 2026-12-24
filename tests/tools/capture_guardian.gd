extends SceneTree
## Lay a patch of the Hollow in the running world, dark on the left and lit on
## the right, with the guardian's four frames beside the other creatures and the
## player. One source pixel is three world units for all of them:
## godot --path . --script tests/tools/capture_guardian.gd -- /tmp/guardian.png

const TILES := {
	"dark": preload("res://assets/gen/godot/hollow_dark_tileset.tres"),
	"lit": preload("res://assets/world/hollow_lit_tileset.tres"),
}
const VIEW := Vector2i(1920, 1080)
## The world's settled size: one source pixel is 3 x 3 world units for everything.
const PIXEL := 3
const TILE := 32 * PIXEL

var _atlas: Dictionary


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	_atlas = JSON.parse_string(FileAccess.get_file_as_string("res://assets/gen/hollow_dark.json"))["frames"]
	root.size = VIEW
	root.content_scale_size = VIEW
	var world := ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	var camera: Camera2D = root.get_camera_2d()
	camera.position_smoothing_enabled = false
	camera.top_level = true
	camera.position = Vector2(VIEW) * 0.5

	_hollow(world, "dark", Vector2.ZERO)
	_hollow(world, "lit", Vector2(960, 0))

	_guardian(world, "idle_0", Vector2(318, 699))
	_guardian(world, "idle_1", Vector2(642, 699))
	_guardian(world, "roused", Vector2(1278, 699))
	_guardian(world, "calmed", Vector2(1602, 699))
	# VisibleCreature still draws 32 source pixels in 75 units; bring it to 96.
	var spots := {
		"Mossling": Vector2(318, 870), "Gloamoth": Vector2(642, 870),
		"Cindervole": Vector2(1278, 870), "Brackenewt": Vector2(1602, 870),
	}
	for creature_name: String in spots:
		var creature := world.creature_named(creature_name)
		creature.scale = Vector2.ONE * TILE / creature.texture_rect().size.y
		creature.position = spots[creature_name] + Vector2(0, 0.12)
		creature.z_index = 5
	world.player.position = Vector2(960, 744)
	world.player.scale = Vector2.ONE * PIXEL
	world.player.z_index = 5

	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]))


func _hollow(world: Node2D, version: String, origin: Vector2) -> void:
	var ground := _layer(world, version, origin, 3)
	var scenery := _layer(world, version, origin, 4)
	for y in 12:
		for x in 10:
			_put(ground, Vector2i(x, y), "litter" if (x * 5 + y * 3) % 11 < 4 else "ground")
	_trunk(scenery, Vector2i(0, 0), 4)
	_trunk(scenery, Vector2i(4, 0), 1)
	_trunk(scenery, Vector2i(8, 0), 3)
	_put(scenery, Vector2i(3, 10), "roots_end", TileSetAtlasSource.TRANSFORM_FLIP_H)
	_put(scenery, Vector2i(4, 10), "roots")
	_put(scenery, Vector2i(5, 10), "roots")
	_put(scenery, Vector2i(6, 10), "roots_end")
	for cell: Vector2i in [Vector2i(2, 3), Vector2i(7, 2), Vector2i(1, 8), Vector2i(8, 9)]:
		_put(scenery, cell, "mushrooms")


func _layer(world: Node2D, version: String, origin: Vector2, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = TILES[version]
	layer.position = origin
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = z
	world.add_child(layer)
	return layer


func _put(layer: TileMapLayer, cell: Vector2i, tile: String, flip := 0) -> void:
	var frame: Dictionary = _atlas["hollow_" + tile]
	layer.set_cell(cell, 0, Vector2i(int(frame["x"]), int(frame["y"])) / 32, flip)


func _trunk(layer: TileMapLayer, cell: Vector2i, middles: int) -> void:
	var rows := ["top"]
	for _i in middles:
		rows.append("middle")
	rows.append("foot")
	for y in rows.size():
		_put(layer, cell + Vector2i(0, y), "trunk_%s_left" % rows[y])
		_put(layer, cell + Vector2i(1, y), "trunk_%s_right" % rows[y])


func _guardian(world: Node2D, frame: String, feet: Vector2) -> void:
	var shadow := Polygon2D.new()
	var outline := PackedVector2Array()
	for index in 24:
		outline.append(Vector2.from_angle(TAU * index / 24.0) * Vector2(75, 18))
	shadow.polygon = outline
	shadow.color = Color(0.02, 0.05, 0.04, 0.48)
	shadow.position = feet - Vector2(0, 6)
	shadow.z_index = 4
	world.add_child(shadow)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/gen/antlermoth_guardian_%s.png" % frame)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * PIXEL
	sprite.position = feet - Vector2(0, TILE)
	sprite.z_index = 5
	world.add_child(sprite)
