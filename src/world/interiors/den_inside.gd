class_name DenInside
extends Node2D
## The old den under the north thicket: what it looks like and where the player can
## walk. It lies far below the world, the clinic's rooms and the farms west of the town,
## so that nothing of them shows or reaches in here.
##
## All places are in source pixels, counted from the picture's upper left corner.

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(0, 7800)
const SIZE := Vector2(320, 208)
## In front of the stump, where the way comes up again, in the world.
const STUMP := Vector2(1335, 309)
const NIGHT := Color("#172422")

const MURAL := Vector2(112, 44)
## The middle of the lower edge of what stands.
const NEST := Vector2(232, 138)
const STORE := Vector2(96, 98)
const CAPS: Array[Vector2] = [Vector2(44, 124), Vector2(276, 158)]
## The feet of the Cindervole in its nest.
const SLEEPER := Vector2(232, 131)

## Where feet can be: a round floor, and the way in at its lower edge.
const FLOOR_MIDDLE := Vector2(160, 133)
const FLOOR_RADII := Vector2(126, 46)
const WAY_IN := Rect2(146, 160, 28, 42)
const SOLID: Array[Rect2] = [Rect2(196, 110, 72, 30), Rect2(74, 78, 44, 22)]

## Whoever walks down here goes out, and whoever comes in stands above it.
const MAT := Rect2(140, 192, 40, 16)
const BY_WAY_IN := Vector2(160, 184)
const MURAL_REACH := Rect2(110, 84, 100, 26)
const STORE_REACH := Rect2(62, 86, 68, 32)
const NEST_REACH := Rect2(180, 98, 104, 60)
## Where the mark hangs over each of them.
const MURAL_MARK := Vector2(160, 40)
const STORE_MARK := Vector2(96, 60)
const NEST_MARK := Vector2(232, 84)
## What the camera shows.
const VIEW := Rect2(-54, -16, 427, 240)
## Night lies around it.
const DARK := Rect2(-300, -200, 920, 610)


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## True for a place in the den.
static func has_place(world_place: Vector2) -> bool:
	return Rect2(ORIGIN, SIZE * PIXEL).has_point(world_place)


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


func _ready() -> void:
	y_sort_enabled = true
	var ground := Node2D.new()
	ground.z_index = -1
	ground.draw.connect(func() -> void:
		ground.draw_rect(Rect2(at(DARK.position), DARK.size * PIXEL), NIGHT)
	)
	add_child(ground)
	WorldArt.lay(ground, WorldArt.generated("den_room"), at(Vector2.ZERO))
	WorldArt.lay(ground, WorldArt.generated("den_mural"), at(MURAL))
	WorldArt.lay(ground, WorldArt.generated("den_nest"), at(NEST - Vector2(32, 32)))
	WorldArt.stand(self, WorldArt.generated("den_store"), at(STORE))
	for place in CAPS:
		WorldArt.stand(self, WorldArt.generated("den_caps"), at(place))


## Where a step of the player ends: on the floor, and sliding along things. Someone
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
