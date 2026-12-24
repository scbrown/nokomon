extends SceneTree
## Lay a patch of the Hollow in the running world, dark on the left and lit on
## the right, with the guardian's four frames beside the other creatures and the
## player, all at the size the game draws them:
## godot --path . --script tests/tools/capture_guardian.gd -- /tmp/guardian.png

const TILES := {
	"dark": preload("res://assets/gen/godot/hollow_dark_tileset.tres"),
	"lit": preload("res://assets/gen/godot/hollow_lit_tileset.tres"),
}
const VIEW := Vector2i(1280, 720)
## Top left of the view, in world pixels and on the tile grid.
const ORIGIN := Vector2(640, 352)
## Creatures are 32 source pixels in 75 world pixels; the guardian keeps that density.
const CREATURE_SCALE := 75.0 / 32.0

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
	camera.position = ORIGIN + Vector2(VIEW) * 0.5

	_hollow(world, "dark", ORIGIN)
	_hollow(world, "lit", ORIGIN + Vector2(640, 0))

	_guardian(world, "idle_0", Vector2(190, 440))
	_guardian(world, "idle_1", Vector2(450, 440))
	_guardian(world, "roused", Vector2(830, 440))
	_guardian(world, "calmed", Vector2(1090, 440))
	var spots := {
		"Mossling": Vector2(90, 560), "Gloamoth": Vector2(320, 560),
		"Cindervole": Vector2(730, 560), "Brackenewt": Vector2(960, 560),
	}
	for creature_name: String in spots:
		var creature := world.creature_named(creature_name)
		creature.position = ORIGIN + spots[creature_name]
		creature.z_index = 5
	world.player.position = ORIGIN + Vector2(640, 520)
	world.player.z_index = 5

	for _i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	quit(root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]))


## Twenty tiles by twenty, leaving three rows of Fernwood in view above.
func _hollow(world: Node2D, version: String, origin: Vector2) -> void:
	var ground := _layer(world, version, origin, 3)
	var scenery := _layer(world, version, origin, 4)
	for y in range(3, 23):
		for x in 20:
			_put(ground, Vector2i(x, y), "litter" if (x * 5 + y * 3) % 11 < 4 else "ground")
	_trunk(scenery, Vector2i(0, 3), 5)
	_trunk(scenery, Vector2i(9, 3), 1)
	_trunk(scenery, Vector2i(18, 3), 7)
	_put(scenery, Vector2i(6, 20), "roots_end", TileSetAtlasSource.TRANSFORM_FLIP_H)
	for x in range(7, 11):
		_put(scenery, Vector2i(x, 20), "roots")
	_put(scenery, Vector2i(11, 20), "roots_end")
	for cell: Vector2i in [Vector2i(5, 7), Vector2i(12, 8), Vector2i(1, 15), Vector2i(15, 20), Vector2i(17, 14)]:
		_put(scenery, cell, "mushrooms")


func _layer(world: Node2D, version: String, origin: Vector2, z: int) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = TILES[version]
	layer.position = origin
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
		outline.append(Vector2.from_angle(TAU * index / 24.0) * Vector2(58, 14))
	shadow.polygon = outline
	shadow.color = Color(0.02, 0.05, 0.04, 0.48)
	shadow.position = ORIGIN + feet - Vector2(0, 4)
	shadow.z_index = 4
	world.add_child(shadow)
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/gen/antlermoth_guardian_%s.png" % frame)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * CREATURE_SCALE
	sprite.position = ORIGIN + feet - Vector2(0, 32 * CREATURE_SCALE)
	sprite.z_index = 5
	world.add_child(sprite)
