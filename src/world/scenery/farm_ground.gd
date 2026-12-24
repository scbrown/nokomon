class_name FarmGround
extends Node2D
## The ground of the farms: the tiles of town and forest, and over them meadow and
## fields, which are clear at their soft edges. So each of them meets every other
## ground without a tile for the pair. It knows no place; whoever makes one gives it
## its corners.

const PIXEL := ExplorationWorld.PIXEL
const TILE := 32 * PIXEL
const FIELDS: TileSet = preload("res://assets/world/farm_ground_tileset.tres")
## Fields and meadow in the order of the rows of the tile set: meadow, ploughed soil,
## stubble, barley.
const ROWS := "MSTB"
## All grounds, each growing over the ones before it. The first three are the ground
## of WorldScenery: earth, path, forest floor.
const ORDER := "EPFSTMB"
const SOWN := "B"

var _corners: Array[String]


## One letter for every place where four tiles meet, as in SceneryLayout.GROUND.
func _init(corners: Array[String]) -> void:
	name = "Ground"
	_corners = corners
	z_index = WorldScenery.GROUND_Z
	var base := _layer(WorldScenery.GROUND)
	var fields: Dictionary[String, TileMapLayer] = {}
	for letter in ORDER:
		if letter in ROWS:
			fields[letter] = _layer(FIELDS)
	var tiles := WorldScenery.tiles_by_corners()
	for y in corners.size() - 1:
		for x in corners[y].length() - 1:
			var cell := Vector2i(x, y)
			var second := posmod(hash(cell), 4) == 0
			var here := corners[y].substr(x, 2) + corners[y + 1].substr(x, 2)
			for letter: String in _fields_in(here):
				var mask := mask_of(here, letter)
				fields[letter].set_cell(cell, 0, Vector2i(0 if mask == 15 and second else mask, ROWS.find(letter)))
				here = uncovered(here, letter)
			if here[0] in ROWS:
				continue
			var choices: Array = tiles[here]
			base.set_cell(cell, 0, choices[1 if second and choices.size() > 1 else 0])


## The kind of ground here.
func letter_at(place: Vector2) -> String:
	var corner := Vector2i((place / TILE).round())
	var y := clampi(corner.y, 0, _corners.size() - 1)
	return _corners[y][clampi(corner.x, 0, _corners[y].length() - 1)]


## True where ground of one kind lies all around.
func is_plain(place: Vector2) -> bool:
	var cell := Vector2i(place / TILE)
	var letter := _corners[cell.y][cell.x]
	return _corners[cell.y].substr(cell.x, 2) == letter + letter and _corners[cell.y + 1].substr(cell.x, 2) == letter + letter


## Which of the four corners have this ground: 1, 2, 4 and 8 for top left, top
## right, bottom left and bottom right. It is the column of the tile set.
static func mask_of(corners: String, letter: String) -> int:
	var mask := 0
	for index in 4:
		if corners[index] == letter:
			mask |= 1 << index
	return mask


## What lies below this ground: at each of its corners the ground of the corner
## beside it, above or below it, or else across.
static func uncovered(corners: String, letter: String) -> String:
	var below := ""
	for index in 4:
		var found := corners[index]
		for other: int in [index ^ 1, index ^ 2, index ^ 3]:
			if found == letter:
				found = corners[other]
		below += found
	return below


## The fields among these corners, the uppermost first.
static func _fields_in(corners: String) -> Array[String]:
	var found: Array[String] = []
	for index in range(ORDER.length() - 1, -1, -1):
		var letter := ORDER[index]
		if letter in ROWS and letter in corners:
			found.append(letter)
	return found


func _layer(tiles: TileSet) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.tile_set = tiles
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(layer)
	return layer
