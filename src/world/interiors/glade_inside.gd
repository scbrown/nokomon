class_name GladeInside
extends Node2D
## A clearing in the south thicket, with the charcoal pit where Kilnvole sleeps by day:
## what it looks like and where the player can walk. It lies far below the world, the den and
## the icehouse, so that nothing of them shows or reaches in here.
##
## All places are in source pixels, counted from the clearing's upper left corner.

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(0, 12000)
const SIZE := Vector2(320, 208)
## In front of the bushes that hide it, where the way comes out again, in the world.
const DOOR := Vector2(1530, 936)
const SHADE := Color("#173f39")

## The middle of the lower edge of the pit, and the feet of whoever sleeps in it.
const PIT := Rect2(144, 104, 80, 44)
const SLEEPER := Vector2(184, 136)
## Where the small ones lean against it, and where each comes out of the trees.
const SMALL_PLACES: Array[Vector2] = [Vector2(155, 140), Vector2(212, 141)]
const SMALL_FROM: Array[Vector2] = [Vector2(52, 142), Vector2(268, 118)]

## Where feet can be: the open ground, and the way in at its upper edge.
const FLOOR_MIDDLE := Vector2(160, 118)
const FLOOR_RADII := Vector2(116, 58)
const WAY_IN := Rect2(138, 6, 44, 62)
const SOLID: Array[Rect2] = [Rect2(140, 116, 88, 30)]

## Whoever walks up here goes out, and whoever comes in stands below it.
const MAT := Rect2(140, 0, 40, 18)
const BY_WAY_IN := Vector2(160, 30)
## Where the mark hangs over the way out.
const MARK := Vector2(160, -6)
## What the camera shows.
const VIEW := Rect2(-54, -16, 427, 240)
## The forest lies around it.
const AROUND := Rect2(-300, -200, 920, 610)

## Picture, and where its lower middle stands.
const THINGS: Array[Array] = [
	["shrub_parted", 160, 16],
	["tree_oak", -34, 40], ["tree_fir", 14, 52], ["tree_birch", 66, 44], ["tree_oak", 104, 30],
	["tree_fir", 214, 32], ["tree_oak", 262, 48], ["tree_fir", 312, 58], ["tree_oak", 352, 48],
	["tree_fir", -24, 116], ["shrub_berry", 32, 84], ["shrub_fern", 24, 134], ["tree_oak", -20, 180],
	["tree_oak", 340, 122], ["shrub_fern", 290, 92], ["shrub_berry", 296, 150], ["tree_fir", 342, 186],
	["shrub_fern", 62, 178], ["shrub_berry", 112, 194], ["shrub_fern", 214, 194], ["shrub_berry", 262, 180],
	["tree_fir", 30, 236], ["tree_oak", 84, 268], ["tree_birch", 140, 276], ["tree_oak", 196, 278], ["tree_fir", 246, 262], ["tree_oak", 300, 246],
	["ferns", 76, 92], ["grass", 116, 84], ["flowers_pale", 238, 88], ["stones", 96, 150], ["grass", 246, 148], ["ferns", 128, 168], ["grass", 196, 170],
]


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## True for a place in the clearing.
static func has_place(world_place: Vector2) -> bool:
	return Rect2(ORIGIN, SIZE * PIXEL).has_point(world_place)


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
	var far := Node2D.new()
	far.z_index = WorldScenery.GROUND_Z
	far.draw.connect(func() -> void: far.draw_rect(Rect2(at(AROUND.position), AROUND.size * PIXEL), SHADE))
	add_child(far)
	_lay_ground()
	WorldArt.lay(self, WorldArt.generated("charcoal_pit"), at(PIT.position)).z_index = WorldScenery.FLAT_Z
	for thing in THINGS:
		var sprite := WorldArt.stand(self, WorldScenery.picture(thing[0]), at(Vector2(thing[1], thing[2])))
		if thing[0] == "shrub_parted":
			sprite.z_index = WorldScenery.FLAT_Z


func _lay_ground() -> void:
	var layer := TileMapLayer.new()
	layer.tile_set = WorldScenery.GROUND
	layer.position = ORIGIN
	layer.scale = Vector2.ONE * PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = WorldScenery.GROUND_Z
	add_child(layer)
	var forest: Array = WorldScenery.tiles_by_corners()["FFFF"]
	for y in range(-1, 8):
		for x in range(-3, 13):
			layer.set_cell(Vector2i(x, y), 0, forest[(x * 5 + y * 3) % 4 % forest.size() if x * 5 + y * 3 > 0 else 0])


## Where a step of the player ends: on the open ground, and sliding along things. Someone
## who already stands in a closed place may walk out.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	if not _is_closed(to) or _is_closed(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not _is_closed(slide):
			return slide
	return from


func _is_closed(world_place: Vector2) -> bool:
	var place := (world_place - ORIGIN) / PIXEL
	if SOLID.any(func(thing: Rect2) -> bool: return thing.has_point(place)):
		return true
	return ((place - FLOOR_MIDDLE) / FLOOR_RADII).length() > 1.0 and not WAY_IN.has_point(place)
