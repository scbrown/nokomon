extends Node2D
## The picture behind the start menu: the edge of Brassleaf in the evening, with
## the cold locomotive. All places are in source pixels.

const GROUND: TileSet = preload("res://assets/world/scenery_ground_tileset.tres")
const PIXEL := ExplorationWorld.PIXEL
const VIEW := Vector2i(427, 240)
## The ground goes on for a tile on every side of the view, for windows that have
## room for more at the next whole number of screen pixels.
const MARGIN := 32
## Everything but the lights is seen through this.
const DUSK := Color("#8c7ca4")
const FIREFLY := Color("#ffd16a")
const FIREFLIES := 26
## Somebody is at home in the cab.
const EYES: Array[Vector2] = [Vector2(367, 178), Vector2(371, 178)]
const LETTERS := "EFP"
## A moment with many fireflies, for players who want less movement.
const CALM_TIME := 1.0
## One letter for every place where four ground tiles meet: E earth, F forest
## floor, P path. The menu lies over the forest on the left.
const CORNERS: Array[String] = [
	"FFFFFFFEEEEEEEE",
	"FFFFFFFEEEEEEEE",
	"FFFFFFEEEEEEEEE",
	"FFFFFFEEEEEEEEE",
	"FFFFFFEEEEEEEEE",
	"FFFFFPPPPPPPPPP",
	"FFFFFFEEEEEEEEE",
	"FFFFFFEEEEEEEEE",
	"FFFFFFFFEEEFFFF",
]
## Name, and where its lower middle stands.
const THINGS: Array[Array] = [
	["scenery_tree_fir", 18, 70], ["scenery_tree_oak", 66, 78], ["scenery_tree_birch", 122, 82], ["scenery_tree_fir", 168, 76],
	["scenery_tree_oak", 12, 142], ["scenery_shrub_berry", 58, 128], ["scenery_shrub_fern", 188, 118],
	["scenery_tree_birch", 14, 226], ["scenery_shrub_fern", 60, 236], ["scenery_tree_fir", 186, 238],
	["scenery_ferns", 196, 206],
	["scenery_house_red_lit", 258, 118], ["scenery_house_ochre_lit", 372, 118],
	["scenery_lamp_post", 316, 132], ["scenery_lamp_post", 208, 134],
	["scenery_barrel", 302, 128], ["scenery_crate", 419, 126], ["scenery_bench", 342, 131],
	["scenery_signpost", 226, 158], ["cold_locomotive", 352, 206],
	["scenery_flowers_gold", 230, 232], ["scenery_shrub_berry", 262, 238], ["scenery_grass", 300, 230], ["scenery_shrub_fern", 408, 236],
]
const RAIL_TOP := 180
const RAIL_LEFT := 200
## Parts of the pictures that shine by themselves, from the upper left corner.
const LIGHTS := {
	"scenery_house_red_lit": [Rect2(13, 41, 20, 22), Rect2(63, 41, 20, 22)],
	"scenery_house_ochre_lit": [Rect2(13, 41, 20, 22), Rect2(63, 41, 20, 22)],
	"scenery_lamp_post": [Rect2(4, 5, 8, 11)],
}

## The fireflies are slow, so they take only so many steps in a second. Everything
## else stands still.
const STEPS := 10.0

var _time := 0.0
## The window that the picture was last fitted to.
var _window := Vector2.ZERO
var _drawn := Vector2.ZERO


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var ground := _add_layer(DUSK)
	_lay_ground(ground)
	for x in range(RAIL_LEFT, VIEW.x + MARGIN, 16):
		_put(ground, "scenery_rail", Vector2(x, RAIL_TOP))
	var glow := _add_layer(Color.WHITE)
	var standing := _add_layer(DUSK)
	standing.y_sort_enabled = true
	var lights := _add_layer(Color.WHITE)
	for thing in THINGS:
		var texture := WorldArt.generated(thing[0])
		var corner := Vector2(thing[1] - texture.get_width() / 2, thing[2] - texture.get_height())
		var sprite := _put(standing, thing[0], corner + Vector2(0, texture.get_height()))
		sprite.offset.y = -texture.get_height()
		for part: Rect2 in LIGHTS.get(thing[0], []):
			var light := _put(lights, thing[0], corner + part.position)
			light.region_enabled = true
			light.region_rect = part
		if thing[0] == "scenery_lamp_post":
			_put(glow, "lamp_light", Vector2(thing[1] - 24, thing[2] - 16))
	var traveler := AnimatedSprite2D.new()
	traveler.sprite_frames = PlayerController.FRAMES
	traveler.offset.y = PlayerController.FEET
	traveler.position = Vector2(278, 170)
	standing.add_child(traveler)
	WorldArt.cast_shadow(traveler, PlayerController.GROUND)
	WorldArt.play(traveler, "idle_right")
	_fit()


func _process(delta: float) -> void:
	var step := floorf(_time * STEPS)
	# The fireflies rest, and the eyes stay open.
	if Settings.shaking_and_flashes:
		_time += delta
	else:
		_time = CALM_TIME
	_fit()
	if floorf(_time * STEPS) != step:
		queue_redraw()


## Fill the window with whole screen pixels. If the picture has to go beyond it,
## that is on the left, where the menu covers it.
func _fit() -> void:
	var viewport := get_viewport()
	var window := PixelView.window_size(viewport)
	var drawn := PixelView.drawn_scale(viewport)
	if window == _window and drawn == _drawn:
		return
	_window = window
	_drawn = drawn
	var pixel := PixelView.world_pixel(window, PixelView.stretched(viewport), VIEW + Vector2i.ONE * 2 * MARGIN)
	var room := window - Vector2(VIEW * pixel)
	scale = Vector2.ONE * pixel / drawn
	position = PixelView.on_screen_pixels(Vector2(minf(room.x, room.x / 2), room.y / 2) / drawn, viewport)


## Fireflies between the trees, each on its own slow round, and the eyes, which
## close for a moment now and then.
func _draw() -> void:
	if fmod(_time, 4.0) > 0.25:
		for eye in EYES:
			draw_rect(Rect2(eye, Vector2(1, 2)), FIREFLY)
	for index in FIREFLIES:
		var home := Vector2(posmod(hash(index * 7), 215), 30 + posmod(hash(index * 13 + 5), 200))
		var turn := _time * (0.25 + 0.05 * (index % 5)) + index
		var glow := sin(_time * 1.3 + index * 2.1)
		if glow > 0.0:
			var at := (home + Vector2(sin(turn) * 14.0, sin(turn * 1.7) * 8.0)).floor()
			draw_rect(Rect2(at, Vector2.ONE), Color(FIREFLY, glow))


## Each layer lies over the ones before it and under what _draw() paints.
func _add_layer(tint: Color) -> Node2D:
	var layer := Node2D.new()
	layer.modulate = tint
	layer.show_behind_parent = true
	add_child(layer)
	return layer


func _put(parent: Node2D, asset: String, at: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = WorldArt.generated(asset)
	sprite.centered = false
	sprite.position = at
	parent.add_child(sprite)
	return sprite


func _lay_ground(parent: Node2D) -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = GROUND
	parent.add_child(layer)
	var tiles := {}
	var source := GROUND.get_source(0) as TileSetAtlasSource
	for index in source.get_tiles_count():
		var cell := source.get_tile_id(index)
		var key := ""
		for corner: TileSet.CellNeighbor in [
			TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
			TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
		]:
			key += LETTERS[source.get_tile_data(cell, 0).get_terrain_peering_bit(corner)]
		if not tiles.has(key):
			tiles[key] = cell
	for y in range(-1, CORNERS.size()):
		for x in range(-1, CORNERS[0].length()):
			var key := _corner(x, y) + _corner(x + 1, y) + _corner(x, y + 1) + _corner(x + 1, y + 1)
			layer.set_cell(Vector2i(x, y), 0, tiles[key])


## Around the view the ground goes on as it is at its edge.
func _corner(x: int, y: int) -> String:
	var row := CORNERS[clampi(y, 0, CORNERS.size() - 1)]
	return row[clampi(x, 0, row.length() - 1)]
