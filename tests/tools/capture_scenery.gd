extends SceneTree
## The scenery set in the running world at real size, beside the player, Corin and
## the creatures. Writes town.png, forest.png and parts.png:
## godot --path . --script tests/tools/capture_scenery.gd -- FOLDER
##
## A scene is laid out in source pixels. Its ground is one letter for every place
## where four tiles meet: E earth, F forest floor, P path.

const GROUND: TileSet = preload("res://assets/world/scenery_ground_tileset.tres")
const PIXEL := ExplorationWorld.PIXEL
const GROUND_Z := 3
const SCENERY_Z := 4
const LETTERS := "EFP"
## Things that lie on the ground, so that whoever stands on them is in front.
const FLAT: Array[String] = ["rail", "planks"]

const TOWN_GROUND: Array[String] = [
	"EEEEEEEEEEEFFFF",
	"EEEEEEEEEEEFFFF",
	"EEEEEEEEEEEFFFF",
	"EEEEEEEEEEEFFFF",
	"EEEEEPEEEEEFFFF",
	"PPPPPPPPPPPPPPP",
	"PPPPPPPPPPPPPPP",
	"EEEEEEEEEFFFFFF",
	"FFEEEEEEFFFFFFF",
]
## Name, and where its lower middle stands.
const TOWN: Array[Array] = [
	["house_red_lit", 52, 129], ["clinic", 160, 129], ["house_ochre_dark", 268, 129],
	["planks", 160, 146], ["lamp_post", 106, 142], ["lamp_post", 214, 142],
	["crate", 22, 141], ["barrel", 86, 140], ["barrel", 94, 145], ["bench", 296, 142], ["signpost", 330, 146],
	["fence", 48, 226], ["fence", 80, 226], ["fence", 112, 226], ["fence", 144, 226],
	["tree_birch", 362, 126], ["tree_oak", 398, 140], ["tree_fir", 392, 92], ["shrub_berry", 330, 82],
	["shrub_fern", 304, 230], ["shrub_berry", 398, 232], ["flowers_gold", 340, 222], ["grass", 276, 222],
	["ferns", 366, 148], ["stones", 234, 218], ["flowers_pale", 366, 226],
	["grass", 6, 140], ["grass", 236, 141], ["flowers_gold", 246, 140],
]
const FOREST_GROUND: Array[String] = [
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"EFFFFFFFFFFFFFF",
	"EEFFFFFFFFFPPFF",
	"PPPPPPFFFPPPPFF",
	"PPPPPPPPPPPFFFF",
	"EEFFFPPPPFFFFFF",
	"EFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
]
const FOREST: Array[Array] = [
	["tree_fir", 40, 72], ["tree_oak", 96, 92], ["tree_birch", 152, 98], ["tree_fir", 200, 86], ["tree_oak", 262, 96],
	["tree_birch", 316, 88], ["tree_fir", 404, 98], ["signpost", 28, 118], ["fence", 0, 120],
	["shrub_berry", 128, 116], ["shrub_fern", 230, 112], ["shrub_berry", 348, 88], ["ferns", 184, 112], ["stone_mossy", 286, 112],
	["flowers_gold", 168, 118], ["flowers_pale", 74, 108], ["grass", 210, 104],
	["tree_fir", 398, 226], ["tree_birch", 352, 234], ["tree_oak", 74, 246], ["shrub_fern", 126, 220], ["shrub_berry", 316, 206],
	["ferns", 150, 230], ["flowers_gold", 290, 220], ["stones", 178, 222], ["grass", 304, 230], ["flowers_pale", 240, 226],
	["stone_mossy", 32, 208], ["grass", 200, 232], ["ferns", 366, 160], ["flowers_gold", 420, 150],
]
const PARTS_GROUND: Array[String] = [
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
]
const PARTS: Array[Array] = [
	["house_red_lit", 54, 94], ["house_red_dark", 160, 94], ["house_ochre_lit", 266, 94], ["house_ochre_dark", 372, 94],
	["planks", 26, 162], ["planks", 58, 162], ["fence", 92, 162], ["fence", 124, 162], ["lamp_post", 154, 162], ["barrel", 176, 162],
	["crate", 200, 162], ["bench", 234, 162], ["signpost", 272, 162], ["clinic", 376, 192],
	["tree_oak", 42, 278], ["tree_fir", 110, 278], ["tree_birch", 170, 278], ["shrub_berry", 222, 278], ["shrub_fern", 264, 278],
	["ferns", 214, 240], ["grass", 236, 240], ["stone_mossy", 258, 240], ["stones", 280, 240], ["flowers_gold", 302, 240], ["flowers_pale", 324, 240],
]

var world: ExplorationWorld
var _scenery: Array[Node] = []


func _initialize() -> void:
	call_deferred("capture")


func capture() -> void:
	world = ExplorationWorld.new()
	root.add_child(world)
	world.set_player_input_enabled(false)
	world.player.z_index = SCENERY_Z
	var camera := root.get_camera_2d()
	camera.position_smoothing_enabled = false
	camera.top_level = true
	var folder: String = OS.get_cmdline_user_args()[0]

	_lay(TOWN_GROUND, TOWN)
	for x in range(8, 440, 16):
		_place("rail", x, 38)
	_corin("idle_left", Vector2(252, 188))
	_creature("Mossling", Vector2(366, 190))
	var result := await _save(folder.path_join("town.png"), Vector2(196, 184), Vector2i(1280, 720))

	_lay(FOREST_GROUND, FOREST)
	_corin("idle_right", Vector2(66, 156))
	_creature("Mossling", Vector2(236, 176))
	_creature("Cindervole", Vector2(376, 132))
	result += await _save(folder.path_join("forest.png"), Vector2(146, 164), Vector2i(1280, 720))

	_lay(PARTS_GROUND, PARTS)
	for x in range(18, 290, 16):
		_place("rail", x, 208)
	_corin("idle_down", Vector2(322, 166))
	_creature("Mossling", Vector2(312, 278))
	_creature("Brackenewt", Vector2(360, 278))
	result += await _save(folder.path_join("parts.png"), Vector2(298, 166), Vector2i(1280, 860))
	quit(result)


func _lay(corners: Array[String], things: Array[Array]) -> void:
	for node in _scenery:
		node.free()
	_scenery.clear()
	var layer := TileMapLayer.new()
	layer.tile_set = GROUND
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = GROUND_Z
	_add(layer)
	var tiles := _tiles_by_corners()
	for y in corners.size() - 1:
		for x in corners[y].length() - 1:
			var wanted := corners[y].substr(x, 2) + corners[y + 1].substr(x, 2)
			var choices: Array = tiles[wanted]
			# The second variant now and then, without a pattern the eye can find.
			var second := choices.size() > 1 and posmod(hash(Vector2i(x, y)), 4) == 0
			layer.set_cell(Vector2i(x, y), 0, choices[1 if second else 0])
	for thing in things:
		_place(thing[0], thing[1], thing[2])


## Which tiles have these grounds at their top left, top right, bottom left and
## bottom right corner.
func _tiles_by_corners() -> Dictionary:
	var result := {}
	var source := GROUND.get_source(0) as TileSetAtlasSource
	for index in source.get_tiles_count():
		var cell := source.get_tile_id(index)
		var data := source.get_tile_data(cell, 0)
		var key := ""
		for corner: TileSet.CellNeighbor in [
			TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
			TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
		]:
			key += LETTERS[data.get_terrain_peering_bit(corner)]
		if not result.has(key):
			result[key] = []
		result[key].append(cell)
	return result


func _place(asset: String, x: int, y: int) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = load("res://assets/gen/scenery_%s.png" % asset)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * PIXEL
	sprite.centered = false
	sprite.offset = Vector2(-sprite.texture.get_width() / 2, -sprite.texture.get_height())
	sprite.position = Vector2(x, y) * PIXEL
	sprite.z_index = GROUND_Z if asset in FLAT else SCENERY_Z
	_add(sprite)


func _corin(animation: String, feet: Vector2) -> void:
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = load("res://assets/people/corin_frames.tres")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE * PIXEL
	sprite.offset = Vector2(0, -12)
	sprite.position = feet * PIXEL
	sprite.z_index = SCENERY_Z
	_add(sprite)
	sprite.play(animation)


func _creature(creature_name: String, feet: Vector2) -> void:
	var creature := world.creature_named(creature_name)
	creature.position = feet * PIXEL - Vector2(0, VisibleCreature.GROUND)
	creature.z_index = SCENERY_Z


func _add(node: Node) -> void:
	_scenery.append(node)
	world.add_child(node)


func _save(path: String, player_feet: Vector2, view: Vector2i) -> int:
	root.size = view
	root.content_scale_size = view
	world.player.position = player_feet * PIXEL
	root.get_camera_2d().global_position = Vector2(view) * 0.5
	for _i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image().save_png(path)
