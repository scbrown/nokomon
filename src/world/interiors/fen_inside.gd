class_name FenInside
extends Node2D
## The old graves in the north of Fernwood, and the fen behind them: what it looks like and
## where the player can walk. It lies far below the world and the ice pond, so that nothing
## of them shows or reaches in here.
##
## Six low stones stand in a row on the near bank, from the tallest to the smallest, and at
## its end there is room for a seventh. The fen goes from one side of the view to the other.
## Nothing on it bears a foot, except where somebody walks who knew the way, see FenWalk.
##
## All places are in source pixels, counted from the fen's upper left corner.

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(0, 17400)
const SIZE := Vector2(448, 480)
## Where the path to the graves leaves Fernwood, in the world.
const DOOR := Vector2(1725, 51)
const SHADE := Color("#173f39")
const VIEW := Rect2(0, 0, 448, 480)
## The forest lies around it.
const AROUND := Rect2(-120, -120, 688, 720)

## The fen with its two banks. The pool's picture, when it is choked, has a bank above, mud
## and dark water that repeats, and a bank below.
const WATER := Rect2(0, 112, 448, 224)
const WATER_PICTURE: Texture2D = preload("res://assets/gen/pool_low.png")
const TILE := 32
const MURK := Color("#22494f")
const SCUM := Color("#6f9d55")

## Whoever walks down here goes out, and whoever comes in stands above it.
const MAT := Rect2(334, 464, 36, 16)
const BY_WAY_IN := Vector2(352, 446)

## Where feet can be: the bank with the graves, the way out, and the far bank.
const NEAR_BANK := Rect2(36, 344, 366, 92)
const WAY_IN := Rect2(334, 430, 36, 48)
const FAR_BANK := Rect2(72, 46, 304, 60)

## Picture, and where its lower middle stands.
const GRAVES: Array[Array] = [
	["grave_hoof", 62, 398], ["grave_paw", 95, 404], ["grave_boot", 126, 408],
	["grave_wing", 155, 409], ["grave_fish", 182, 408], ["grave_tail", 206, 405],
]
## The end of the row, and a flat stone at the edge of the fen that would fit there.
const SEVENTH := Vector2(231, 400)
const LOOSE_STONE := Vector2(252, 352)
## The stone on the far bank, and where the first in the row lies down, and the young one.
const STONE := Vector2(306, 66)
const HOLLOW := Vector2(126, 82)
const SMALL_HOLLOW := Vector2(172, 90)

## The ground at every place where four tiles meet, as in SceneryLayout.
const GROUND: Array[String] = [
	"FFFFFFFPFFFFFFF",
	"FFFFFFFPFFFFFFF",
	"FFFFFFFPPFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFPFFFF",
	"FFFFFFFFFFPPFFF",
	"FFFFFFFFFFFPFFF",
	"FFFFFFFFFFFPFFF",
	"FFFFFFFFFFFPFFF",
]
## Without a slash it is one of the scenery, and with one its picture has that name.
const THINGS: Array[Array] = [
	# The far bank.
	["tree_fir", 30, 58], ["tree_oak", 84, 36], ["tree_birch", 146, 26], ["tree_fir", 190, 30], ["tree_oak", 300, 22], ["tree_birch", 362, 34],
	["tree_fir", 412, 52], ["shrub_fern", 52, 96], ["shrub_berry", 398, 100], ["shrub_fern", 344, 50], ["/farm/waystone_spiral", 206, 60],
	["grass", 226, 84], ["flowers_pale", 150, 62], ["grass", 96, 104], ["ferns", 346, 98],
	# Out on the fen.
	["/spirits/fen_birch", 66, 214], ["/spirits/fen_birch", 372, 244], ["/spirits/fen_birch", 214, 158],
	["/spirits/fen_cotton", 34, 176], ["/spirits/fen_cotton", 110, 300], ["/spirits/fen_cotton", 128, 308], ["/spirits/fen_cotton", 236, 234], ["/spirits/fen_cotton", 390, 180],
	["/spirits/fen_cotton", 404, 188], ["/spirits/fen_cotton", 350, 296], ["/spirits/fen_cotton", 100, 156], ["/spirits/fen_cotton", 222, 240],
	["/reeds_green", 16, 262], ["/reeds_green", 430, 290], ["/reeds_green", 432, 222], ["/reeds_green", 14, 132], ["/reeds_green", 422, 132],
	["/reeds_green", 28, 338], ["/reeds_green", 416, 340],
	# The bank with the graves.
	["tree_oak", 14, 396], ["tree_birch", 18, 474], ["shrub_fern", 78, 454], ["tree_fir", 112, 494], ["shrub_berry", 156, 456], ["tree_oak", 200, 508],
	["shrub_fern", 246, 460], ["tree_birch", 290, 482], ["shrub_fern", 316, 452], ["tree_fir", 398, 478], ["tree_oak", 436, 424], ["shrub_berry", 400, 368],
	["/farm/waystone_tracks", 386, 420],
	["flowers_pale", 112, 424], ["grass", 176, 428], ["grass", 40, 372], ["ferns", 276, 432], ["flowers_pale", 214, 424], ["stones", 334, 372], ["grass", 142, 372],
]
const FLAT_THINGS: Array[Array] = [
	["/pond_hollow_wide", 98, 66], ["/pond_hollow_tiny", 166, 84], ["/farm/prints", 238, 44], ["/farm/prints_b", 306, 356], ["/farm/prints", 334, 420],
	["/spirits/fen_cushion", 50, 236], ["/spirits/fen_cushion", 330, 214], ["/spirits/fen_cushion", 86, 140], ["/spirits/fen_cushion", 352, 140],
	["/spirits/fen_cushion", 238, 304], ["/spirits/fen_cushion", 20, 306], ["/spirits/fen_cushion", 398, 262], ["/spirits/fen_cushion", 176, 140],
]
## Half the room that the foot of a stone and of a tree on the banks takes.
const STONE_FOOT := Vector2(8, 5)
const SOLID: Array[Rect2] = [Rect2(284, 56, 44, 11), Rect2(198, 54, 16, 7), Rect2(378, 413, 16, 8), Rect2(10, 386, 28, 12)]

## Only this much of the fen bears a foot now. FenWalk knows it.
var walk := FenWalk.new()
## The seventh stone lies where it belongs.
var is_stone_laid := false:
	set(value):
		is_stone_laid = value
		_seventh.position = at(SEVENTH if value else LOOSE_STONE)

var _seventh: Sprite2D


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## True for a place at the graves, on the fen or on its far bank.
static func has_place(world_place: Vector2) -> bool:
	return Rect2(ORIGIN, SIZE * PIXEL).has_point(world_place)


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


static func inside(world_place: Vector2) -> Vector2:
	return (world_place - ORIGIN) / PIXEL


## The bank on which somebody stands, as FenWalk wants it, or -1 out on the fen.
static func bank_at(world_place: Vector2) -> int:
	if is_in(world_place, NEAR_BANK) or is_in(world_place, WAY_IN):
		return FenWalk.Bank.NEAR
	return FenWalk.Bank.FAR if is_in(world_place, FAR_BANK) else -1


func _ready() -> void:
	y_sort_enabled = true
	var ground := Node2D.new()
	ground.z_index = WorldScenery.GROUND_Z
	ground.draw.connect(func() -> void: ground.draw_rect(Rect2(at(AROUND.position), AROUND.size * PIXEL), SHADE))
	add_child(ground)
	_lay_ground()
	var water := Node2D.new()
	water.z_index = WorldScenery.FLAT_Z
	water.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water.draw.connect(_draw_water.bind(water))
	add_child(water)
	for thing in FLAT_THINGS:
		WorldArt.lay(self, _picture(thing[0]), at(Vector2(thing[1], thing[2]))).z_index = WorldScenery.FLAT_Z
	for thing in THINGS:
		WorldArt.stand(self, _picture(thing[0]), at(Vector2(thing[1], thing[2])))
	for grave in GRAVES:
		WorldArt.stand(self, _picture("/spirits/" + grave[0]), at(Vector2(grave[1], grave[2])))
	WorldArt.stand(self, _picture("/spirits/fen_stone"), at(STONE))
	_seventh = WorldArt.stand(self, _picture("/spirits/grave_seventh"), at(LOOSE_STONE))


## Where a step of the player ends: on a bank, sliding along things, or on the moss that
## bears them now. From there a step into the water leads along its edge.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	if not _is_closed(to) or _is_closed(from):
		return to
	if bank_at(from) == -1:
		var firm := walk.firm_place(inside(to))
		if firm != Vector2.INF:
			return at(firm)
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not _is_closed(slide):
			return slide
	return from


func _is_closed(world_place: Vector2) -> bool:
	var place := inside(world_place)
	if SOLID.any(func(thing: Rect2) -> bool: return thing.has_point(place)):
		return true
	if bank_at(world_place) == -1:
		return not walk.bears(place)
	return _feet_of_graves().any(func(foot: Rect2) -> bool: return foot.has_point(place))


func _feet_of_graves() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for grave in GRAVES:
		var half := minf(STONE_FOOT.x, _picture("/spirits/" + grave[0]).get_width() / 2.0 - 1.0)
		result.append(Rect2(grave[1] - half, grave[2] - STONE_FOOT.y, half * 2.0, STONE_FOOT.y))
	return result


static func _picture(thing: String) -> Texture2D:
	return WorldArt.generated(thing.substr(1)) if thing.begins_with("/") else WorldScenery.picture(thing)


func _lay_ground() -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = WorldScenery.GROUND
	layer.position = ORIGIN
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = WorldScenery.GROUND_Z
	add_child(layer)
	var tiles := WorldScenery.tiles_by_corners()
	for y in GROUND.size() - 1:
		for x in GROUND[y].length() - 1:
			var choices: Array = tiles[GROUND[y].substr(x, 2) + GROUND[y + 1].substr(x, 2)]
			layer.set_cell(Vector2i(x, y), 0, choices[1 if choices.size() > 1 and (x * 5 + y * 3) % 4 == 0 else 0])


func _draw_water(water: Node2D) -> void:
	var rows := int(WATER.size.y) / TILE
	for y in rows:
		var row := 0 if y == 0 else (2 if y == rows - 1 else 1)
		for x in int(WATER.size.x) / TILE:
			var place := Rect2(at(WATER.position + Vector2(x, y) * TILE), Vector2.ONE * TILE * PIXEL)
			if row == 1:
				# The specks of the picture would stand in rows, so there are some of its own.
				water.draw_rect(place, MURK)
				var number := hash(Vector2i(x, y))
				for speck in number % 3:
					var corner := Vector2(number / (7 + speck) % 26, number / (31 + speck * 6) % 30)
					water.draw_rect(Rect2(place.position + corner * PIXEL, Vector2(3 + speck * 2, 1) * PIXEL), SCUM)
			else:
				water.draw_texture_rect_region(WATER_PICTURE, place, Rect2(TILE, row * TILE, TILE, TILE))
