class_name WorldScenery
extends Node2D
## The ground of town and forest and everything that stands on it, as
## SceneryLayout says. Small plants grow by themselves where nothing else is.
## Houses, trees, fences and the like are solid at their base, so the player can
## go behind them.

const PIXEL := ExplorationWorld.PIXEL
const TILE := 32 * PIXEL
const GROUND: TileSet = preload("res://assets/world/scenery_ground_tileset.tres")
## The grounds of the tile set, in its order.
const LETTERS := "EFP"
const FLOOR: Texture2D = preload("res://assets/world/fernwood_floor.png")
## Without the empty margins of the picture.
const FLOOR_REGION := Rect2(161, 61, 346, 495)
const PICTURE := "scenery_%s"
const HOLLOW_EDGE := "scenery_hollow_edge"

const GROUND_Z := -3
const FLOOR_Z := -2
const FLAT_Z := -1
## These lie on the ground, so whoever stands on them is in front.
const FLAT: Array[String] = ["rail", "planks"]

## The solid base of each thing in source pixels, from the middle of its lower
## edge, with room for the player's shoulders. What is not named here is soft.
const HOUSE_BASE := Rect2(-44, -72, 91, 73)
const BASES: Dictionary[String, Rect2] = {
	"house_red_lit": HOUSE_BASE, "house_red_dark": HOUSE_BASE,
	"house_ochre_lit": HOUSE_BASE, "house_ochre_dark": HOUSE_BASE, "clinic": HOUSE_BASE,
	"tree_oak": Rect2(-18, -11, 36, 12), "tree_fir": Rect2(-11, -10, 22, 11), "tree_birch": Rect2(-12, -10, 18, 11),
	"fence": Rect2(-16, -8, 32, 9), "bench": Rect2(-18, -10, 36, 11), "signpost": Rect2(-6, -6, 12, 7),
	"crate": Rect2(-13, -12, 26, 13), "barrel": Rect2(-11, -11, 22, 12), "lamp_post": Rect2(-7, -6, 14, 7),
}

## Small plants stand on a loose grid, this far apart, where the ground is one
## kind all around. In every eight places, so many are taken.
const PLANT_STEP := 45
const PLANTS_ON := {"F": 4, "E": 1}
const PLANTS := {
	"F": ["grass", "ferns", "grass", "flowers_pale", "ferns", "grass", "stone_mossy", "flowers_gold", "ferns", "grass", "stones"],
	"E": ["grass", "stones", "grass"],
}
## Along the border of the floor picture they stand close together.
const BORDER_STEP := 24
const BORDER_PLANTS: Array[String] = ["ferns", "grass", "ferns", "flowers_pale", "grass", "ferns", "flowers_gold"]

const LIT := "_lit"
const DARK := "_dark"
## Beyond the lower edge of the world the forest goes on, for a view that reaches there:
## so deep, and beside it the Hollow as dark as at night.
const BEYOND_DEPTH := 480
const BEYOND_NIGHT := Color("#172422")
const BEYOND_STEP := Vector2i(108, 78)
const BEYOND_FIRST_ROW := 1260
const BEYOND: Array[String] = [
	"tree_fir", "shrub_fern", "tree_oak", "tree_fir", "shrub_berry", "tree_birch", "tree_oak", "shrub_fern",
]

var _solid: Array[Rect2] = SceneryLayout.THICKETS.duplicate()
## By their names in SceneryLayout: the houses whose windows go on and off.
var _houses: Dictionary[String, Sprite2D] = {}


func _init() -> void:
	name = "Scenery"
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
	_lay_ground()
	_lay_floor()
	_lay_hollow_edge(self, 0, ExplorationWorld.WORLD_SIZE.y)
	for thing in SceneryLayout.things():
		_place(thing[0], Vector2(thing[1], thing[2]))
	_grow_plants()
	_grow_border()
	var beyond := forest_beyond(BEYOND_DEPTH)
	beyond.add_to_group(SeeThrough.ROOTED)
	add_child(beyond)


## True inside the base of something solid, and in a thicket.
func blocks(place: Vector2) -> bool:
	for base in _solid:
		if base.has_point(place):
			return true
	return false


## Somebody is at home in this house, or nobody.
func light_windows(house: String, is_lit: bool) -> void:
	_houses[house].texture = picture(house if is_lit else house.replace(LIT, DARK))


## The solid base of a thing that stands with its lower middle at `feet`.
static func base_of(thing: String, feet: Vector2) -> Rect2:
	var base := BASES[thing]
	return Rect2(feet + base.position * PIXEL, base.size * PIXEL)


static func picture(thing: String) -> Texture2D:
	return WorldArt.generated(PICTURE % thing)


## The kinds of ground at the four corners of the tile here, like "EEPP": top
## left, top right, bottom left, bottom right.
static func ground_around(place: Vector2) -> String:
	return _corners(Vector2i(place / TILE))


static func _corners(cell: Vector2i) -> String:
	return SceneryLayout.GROUND[cell.y].substr(cell.x, 2) + SceneryLayout.GROUND[cell.y + 1].substr(cell.x, 2)


func _lay_ground() -> void:
	var layer := TileMapLayer.new()
	layer.name = "Terrain"
	layer.tile_set = GROUND
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = GROUND_Z
	add_child(layer)
	var tiles := tiles_by_corners()
	for y in SceneryLayout.GROUND.size() - 1:
		for x in SceneryLayout.GROUND[y].length() - 1:
			var cell := Vector2i(x, y)
			var choices: Array = tiles[_corners(cell)]
			# The second variant now and then.
			layer.set_cell(cell, 0, choices[1 if choices.size() > 1 and _chance(cell, 4) == 0 else 0])


## Which tiles have these grounds at their corners, in the order of _corners().
static func tiles_by_corners() -> Dictionary:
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


## The authored picture is drawn unchanged at its own size: like the two authored
## creatures it has a grain of its own, here of three to four world units.
func _lay_floor() -> void:
	var sprite := WorldArt.lay(self, FLOOR, SceneryLayout.FLOOR)
	sprite.name = "FernwoodFloor"
	sprite.scale = Vector2.ONE
	sprite.region_enabled = true
	sprite.region_rect = FLOOR_REGION
	sprite.z_index = FLOOR_Z


## The forest floor and the path get dark in front of the Hollow.
static func _lay_hollow_edge(on: Node2D, from: int, to: int) -> void:
	var texture := WorldArt.generated(HOLLOW_EDGE)
	var step := texture.get_height() * PIXEL
	for index in range(ceili(float(from) / step), ceili(float(to) / step)):
		var corner := Vector2(ExplorationWorld.HOLLOW_X - texture.get_width() * PIXEL, index * step)
		WorldArt.lay(on, texture, corner).z_index = FLOOR_Z


func _place(thing: String, feet: Vector2) -> void:
	var sprite := WorldArt.stand(self, picture(thing), feet)
	if thing.ends_with(LIT):
		_houses[thing] = sprite
	if thing in FLAT:
		sprite.z_index = FLAT_Z
	if BASES.has(thing):
		_solid.append(base_of(thing, feet))


func _grow_plants() -> void:
	var taken := _taken_places()
	for y in range(PLANT_STEP, ExplorationWorld.WORLD_SIZE.y, PLANT_STEP):
		for x in range(PLANT_STEP / 2, ExplorationWorld.HOLLOW_X - TILE / 2, PLANT_STEP):
			var spot := Vector2i(x, y)
			var ground := ground_around(spot)
			var kind := ground[0]
			if not PLANTS_ON.has(kind) or ground.count(kind) < 4 or _chance(spot, 8) >= PLANTS_ON[kind]:
				continue
			var shift := Vector2i(_chance(spot + Vector2i(1, 0), 11) - 5, _chance(spot + Vector2i(0, 1), 11) - 5) * PIXEL
			var feet := Vector2(spot + shift).snappedf(PIXEL)
			if taken.any(func(area: Rect2) -> bool: return area.has_point(feet)):
				continue
			var plants: Array = PLANTS[kind]
			_place(plants[_chance(spot + Vector2i(2, 3), plants.size())], feet)


## Where a small plant would grow through something, or stand in the water.
func _taken_places() -> Array[Rect2]:
	var taken: Array[Rect2] = [Rect2(SceneryLayout.FLOOR, FLOOR_REGION.size).grow(12)]
	taken.append_array(SceneryLayout.KEEP_CLEAR)
	for thing in SceneryLayout.things():
		var size := picture(thing[0]).get_size() * PIXEL
		var height := size.y if thing[0] in FLAT else minf(size.y, 60.0)
		taken.append(Rect2(thing[1] - size.x / 2, thing[2] - height, size.x, height + 15))
	return taken


## The forest below the world, so many units deep: ground, bushes and close trees.
## Nobody ever walks there.
static func forest_beyond(depth: int) -> Node2D:
	var forest := Node2D.new()
	forest.name = "ForestBeyond"
	forest.y_sort_enabled = true
	var layer := TileMapLayer.new()
	layer.tile_set = GROUND
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Under the world's own ground, which ends in the middle of a row.
	layer.z_index = GROUND_Z - 1
	forest.add_child(layer)
	var floors: Array = tiles_by_corners()["FFFF"]
	var end := ExplorationWorld.WORLD_SIZE.y + depth
	for y in range(ExplorationWorld.WORLD_SIZE.y / TILE, ceili(float(end) / TILE)):
		for x in ExplorationWorld.HOLLOW_X / TILE:
			layer.set_cell(Vector2i(x, y), 0, floors[1 if floors.size() > 1 and _chance(Vector2i(x, y), 4) == 0 else 0])
	_lay_hollow_edge(forest, ExplorationWorld.WORLD_SIZE.y, end)
	for y in range(BEYOND_FIRST_ROW, end + 2 * BEYOND_STEP.y, BEYOND_STEP.y):
		for x in range(0, ExplorationWorld.HOLLOW_X, BEYOND_STEP.x):
			var spot := Vector2i(x, y)
			var shift := Vector2(_chance(spot, 25) - 12, _chance(spot + Vector2i(1, 0), 15) - 7) * PIXEL
			WorldArt.stand(forest, picture(BEYOND[_chance(spot + Vector2i(2, 3), BEYOND.size())]), Vector2(spot) + shift)
	var hollow := Node2D.new()
	hollow.z_index = GROUND_Z - 1
	var size := Vector2(ExplorationWorld.WORLD_SIZE)
	hollow.draw.connect(func() -> void:
		hollow.draw_rect(Rect2(ExplorationWorld.HOLLOW_X, size.y, size.x - ExplorationWorld.HOLLOW_X, depth), BEYOND_NIGHT)
	)
	forest.add_child(hollow)
	return forest


## Two uneven rows of low plants hide the straight edge of the floor picture.
func _grow_border() -> void:
	var area := Rect2(SceneryLayout.FLOOR, FLOOR_REGION.size)
	var length := int(2 * (area.size.x + area.size.y))
	for along in range(0, length, BORDER_STEP):
		var on_edge := _point_on_edge(area, along)
		var pick := _chance(Vector2i(along, 7), 64)
		var across := (pick % 7 - 3) * PIXEL
		# A plant stands on its lower edge, so its middle is 24 units higher.
		var feet := on_edge + Vector2(across, 24 + pick / 7 % 5 * PIXEL - 6)
		var on_path := SceneryLayout.FLOOR_OPENINGS.any(func(gap: Rect2) -> bool: return gap.has_point(on_edge))
		if SceneryLayout.POOL.has_point(feet):
			continue
		_place("grass" if on_path else BORDER_PLANTS[pick % BORDER_PLANTS.size()], feet.snappedf(PIXEL))


## Clockwise from the upper left corner.
static func _point_on_edge(area: Rect2, along: float) -> Vector2:
	if along < area.size.x:
		return area.position + Vector2(along, 0)
	along -= area.size.x
	if along < area.size.y:
		return area.position + Vector2(area.size.x, along)
	along -= area.size.y
	if along < area.size.x:
		return area.end - Vector2(along, 0)
	return area.position + Vector2(0, area.size.y - (along - area.size.x))


## Looks like chance, but is the same in every game: a number below `sides`.
static func _chance(spot: Vector2i, sides: int) -> int:
	var mixed := (spot.x * 73856093) ^ (spot.y * 19349663)
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7fffffff
	return (mixed >> 9) % sides
