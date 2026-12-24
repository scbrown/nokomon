extends SceneTree
## The scenery set: sizes, palette, doors that people fit through, windows that go
## dark, pieces that join, and ground tiles that meet without a hard line.

const GEN := "res://assets/gen/%s.png"
const TILE_SET := "res://assets/world/scenery_ground_tileset.tres"
const PERSON := 24
const HOUSES: Array[String] = ["house_red", "house_ochre"]
const HOUSE_SIZE := Vector2i(96, 88)
## Where the two windows are; window_shuttered of the water set fits there too.
const WINDOWS: Array[Vector2i] = [Vector2i(13, 41), Vector2i(63, 41)]
const WINDOW_SIZE := Vector2i(20, 22)
const DOOR_MIDDLE := Vector2i(47, 53)
const LAMPLIGHT: Array[Color] = [Color("#edbd60"), Color("#ffd16a")]
const SIZES: Dictionary[String, Vector2i] = {
	"rail": Vector2i(16, 34), "fence": Vector2i(32, 24), "planks": Vector2i(32, 18),
	"lamp_post": Vector2i(16, 46), "barrel": Vector2i(18, 22), "crate": Vector2i(22, 22),
	"bench": Vector2i(34, 20), "signpost": Vector2i(30, 32),
	"tree_oak": Vector2i(72, 84), "tree_fir": Vector2i(52, 92), "tree_birch": Vector2i(52, 86),
	"shrub_berry": Vector2i(38, 28), "shrub_fern": Vector2i(36, 26),
	"ferns": Vector2i(16, 16), "grass": Vector2i(16, 16), "stone_mossy": Vector2i(16, 16),
	"stones": Vector2i(16, 16), "flowers_gold": Vector2i(16, 16), "flowers_pale": Vector2i(16, 16),
}
const JOINING: Array[String] = ["rail", "fence", "planks"]
const TILE := 32
const GROUNDS := 3
const FOREST := 1
const GREENS: Array[Color] = [Color("#396858"), Color("#285f52"), Color("#6f9d55")]
const CORNERS: Array[TileSet.CellNeighbor] = [
	TileSet.CELL_NEIGHBOR_TOP_LEFT_CORNER, TileSet.CELL_NEIGHBOR_TOP_RIGHT_CORNER,
	TileSet.CELL_NEIGHBOR_BOTTOM_LEFT_CORNER, TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER,
]

var failures := 0
var _palette: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var swatches := _image("earthy_swatches")
	for x in swatches.get_width():
		_palette[swatches.get_pixel(x, 0).to_html()] = true
	_check_houses()
	_check_things()
	_check_ground()
	if failures == 0:
		print("Scenery art tests passed.")
	quit(1 if failures else 0)


func _check_houses() -> void:
	var first := _image("scenery_house_red_lit")
	for house in HOUSES:
		var lit := _image("scenery_%s_lit" % house)
		var dark := _image("scenery_%s_dark" % house)
		_check_building(lit, first, house + " lit")
		_check_building(dark, first, house + " dark")
		_expect(_count(dark, LAMPLIGHT) == 0, "%s has no light in its dark windows" % house)
		for window in WINDOWS:
			var place := Rect2i(window, WINDOW_SIZE)
			_expect(_count(lit.get_region(place), LAMPLIGHT) > 50, "%s has lit windows" % house)
			lit.fill_rect(place, Color.BLACK)
			dark.fill_rect(place, Color.BLACK)
		_expect(lit.get_data() == dark.get_data(), "%s changes only in its windows" % house)
	_expect(
		_image("scenery_house_red_lit").get_data() != _image("scenery_house_ochre_lit").get_data(),
		"the houses have two colors"
	)
	var clinic := _image("scenery_clinic")
	_check_building(clinic, first, "clinic")
	_expect(_count(clinic, [Color("#396858")]) > 100, "the clinic has its green board")
	_expect(_count(clinic, [Color("#e7d59e")]) > 50, "the clinic has its cross")

	var shutters := _image("window_shuttered")
	_expect(shutters.get_size() == WINDOW_SIZE, "shutters are as large as a window")
	for window in WINDOWS:
		first.blend_rect(shutters, Rect2i(Vector2i.ZERO, WINDOW_SIZE), window)
	_expect(_count(first, LAMPLIGHT) == 0, "shutters cover the lit windows")


func _check_building(image: Image, like: Image, label: String) -> void:
	_expect(image.get_size() == HOUSE_SIZE, "%s is 96 x 88" % label)
	_expect(_only_palette(image), "%s uses the earthy palette" % label)
	# The middle of the door leaf is one color from its top to the step.
	var leaf := image.get_pixelv(DOOR_MIDDLE)
	var height := 0
	while image.get_pixelv(DOOR_MIDDLE + Vector2i(0, height)) == leaf:
		height += 1
	_expect(height >= PERSON, "a person fits through the door of the %s" % label)
	for y in HOUSE_SIZE.y:
		for x in HOUSE_SIZE.x:
			if (image.get_pixel(x, y).a > 0.0) != (like.get_pixel(x, y).a > 0.0):
				_expect(false, "%s has the outline of every house" % label)
				return


func _check_things() -> void:
	for asset in SIZES:
		var image := _image("scenery_" + asset)
		_expect(image.get_size() == SIZES[asset], "%s has its size" % asset)
		_expect(_only_palette(image), "%s uses the earthy palette" % asset)
		if asset.begins_with("tree_"):
			_expect(image.get_used_rect().size.y >= PERSON * 3, "%s stands above people" % asset)
	for asset in JOINING:
		var image := _image("scenery_" + asset)
		var last := image.get_width() - 1
		var gaps := 0
		for y in image.get_height():
			gaps += int((image.get_pixel(0, y).a > 0.0) != (image.get_pixel(last, y).a > 0.0))
		_expect(gaps == 0, "%s joins itself" % asset)


func _check_ground() -> void:
	var sheet := _image("scenery_ground")
	_expect(sheet.get_size() == Vector2i(8, 7) * TILE, "the ground sheet is 8 x 7 tiles")
	_expect(_only_palette(sheet), "the ground uses the earthy palette")
	_expect(_count(sheet, [Color.TRANSPARENT]) == 0, "the ground has no holes")
	var tile_set: TileSet = load(TILE_SET)
	_expect(tile_set.tile_size == Vector2i(TILE, TILE), "ground tiles are 32 x 32")
	var source := tile_set.get_source(0) as TileSetAtlasSource
	_expect(source.get_tiles_count() == 56, "every tile is in the tile set")

	var found: Dictionary[String, int] = {}
	# What a side looks like, for each pair of grounds at its two ends.
	var sides: Dictionary[String, PackedByteArray] = {}
	for index in source.get_tiles_count():
		var cell := source.get_tile_id(index)
		var data := source.get_tile_data(cell, 0)
		var grounds: Array[int] = []
		for corner in CORNERS:
			grounds.append(data.get_terrain_peering_bit(corner))
		var key := str(grounds)
		found[key] = found.get(key, 0) + 1
		var tile := sheet.get_region(Rect2i(cell * TILE, Vector2i(TILE, TILE)))
		for i in 4:
			var at := Vector2i(i % 2, i / 2) * (TILE - 1)
			_expect((tile.get_pixelv(at) in GREENS) == (grounds[i] == FOREST), "%s: corner %d is right" % [cell, i])
		for side: Array in [
			["|", 0, 2, Vector2i.ZERO, Vector2i.DOWN], ["|", 1, 3, Vector2i(TILE - 1, 0), Vector2i.DOWN],
			["-", 0, 1, Vector2i.ZERO, Vector2i.RIGHT], ["-", 2, 3, Vector2i(0, TILE - 1), Vector2i.RIGHT],
		]:
			var pair := "%s%d%d" % [side[0], grounds[side[1]], grounds[side[2]]]
			var line := PackedByteArray()
			for step in TILE:
				line.append(int(tile.get_pixelv(side[3] + side[4] * step) in GREENS))
			if sides.has(pair):
				_expect(_differences(sides[pair], line) <= 1, "%s joins its neighbors along %s" % [cell, pair])
			else:
				sides[pair] = line

	for ground in GROUNDS:
		_expect(found.get(str([ground, ground, ground, ground]), 0) == 2, "ground %d has two variants" % ground)
	# Any mix of two grounds at the four corners has a tile.
	for pair: Array in [[0, 1], [0, 2], [2, 1]]:
		for mask in range(1, 15):
			var grounds: Array[int] = []
			for i in 4:
				grounds.append(pair[(mask >> i) & 1])
			_expect(found.get(str(grounds), 0) == 1, "a tile for corners %s" % [grounds])


func _differences(a: PackedByteArray, b: PackedByteArray) -> int:
	var total := 0
	for i in a.size():
		total += int(a[i] != b[i])
	return total


func _image(asset: String) -> Image:
	var path := GEN % asset
	if not ResourceLoader.exists(path):
		_expect(false, "%s is exported" % asset)
		return Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	var image := (load(path) as Texture2D).get_image()
	image.convert(Image.FORMAT_RGBA8)
	return image


## Every pixel is clear or a full color of the earthy palette.
func _only_palette(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			if pixel.a > 0.0 and not _palette.has(pixel.to_html()):
				return false
	return true


func _count(image: Image, colors: Array[Color]) -> int:
	var total := 0
	for y in image.get_height():
		for x in image.get_width():
			var pixel := image.get_pixel(x, y)
			for color in colors:
				total += int(pixel.is_equal_approx(color) or (color.a == 0.0 and pixel.a == 0.0))
	return total


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
