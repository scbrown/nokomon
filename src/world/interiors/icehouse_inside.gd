class_name IcehouseInside
extends Node2D
## The one room of the icehouse: what it looks like, where the player can walk, and how
## far warm air comes in at the door. It lies far below the world, under the old den.
##
## All places are in source pixels, counted from the picture's upper left corner.

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(900, 9900)
const SIZE := Vector2(320, 208)
## In front of the door, in the world.
const DOOR := Vector2(690, 1020)
const NIGHT := Color("#172422")
## With the door shut, only the cracks around it give light.
const DIM := Color("#172422", 0.34)

## The middle of the lower edge of what stands.
const ICE := Vector2(160, 118)
const HEAP := Vector2(258, 136)
## Somebody small in the heap stands just behind its middle.
const IN_HEAP := Vector2(258, 134)
const DOOR_LEAF := Vector2(191, 202)
const DOOR_SHUT := Vector2(160, 203)
## Where the stoat lies, with its feet, and the rime around it.
const BED := Vector2(68, 128)
const RIME := Vector2(34, 112)
const PUDDLE := Vector2(134, 118)
## Where it goes when somebody is too near to its bed.
const CORNERS: Array[Vector2] = [Vector2(206, 126), Vector2(108, 126), Vector2(222, 158), Vector2(98, 162)]

## Where feet can be: a round floor, and the way in at its lower edge.
const FLOOR_MIDDLE := Vector2(160, 133)
const FLOOR_RADII := Vector2(122, 43)
const WAY_IN := Rect2(144, 160, 32, 42)
const SOLID: Array[Rect2] = [Rect2(92, 88, 136, 33), Rect2(234, 122, 48, 16), Rect2(183, 164, 16, 40)]

const MAT := Rect2(138, 192, 44, 16)
## Whoever pushes against the shut door stands here.
const DOORSTEP := Rect2(138, 184, 44, 24)
const BY_WAY_IN := Vector2(160, 184)
const DOOR_REACH := Rect2(134, 164, 60, 44)
const ICE_REACH := Rect2(88, 110, 142, 24)
const HEAP_REACH := Rect2(218, 118, 80, 38)
## What the camera shows.
const VIEW := Rect2(-54, -16, 427, 240)
## Night lies around it.
const DARK := Rect2(-280, -200, 880, 610)

## The warm air that comes in lies in half an ellipse around the door.
const WARM_MIDDLE := Vector2(160, 196)
const WARM_RADII := Vector2(112, 74)
## Rain cools it.
const WARM_RADII_IN_RAIN := Vector2(56, 37)
const WARM_CORNER := Vector2(40, 110)

var _leaf: Sprite2D
var _heap: Sprite2D
var _shut: Sprite2D
var _ice: Sprite2D
var _rime: Sprite2D
var _puddle: Sprite2D
var _day: Sprite2D
var _dim: ColorRect


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## True for a place in the icehouse.
static func has_place(world_place: Vector2) -> bool:
	return Rect2(ORIGIN, SIZE * PIXEL).has_point(world_place)


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


## Whether the warm air from the open door reaches this place.
static func is_in_draught(world_place: Vector2, is_raining: bool) -> bool:
	var radii := WARM_RADII_IN_RAIN if is_raining else WARM_RADII
	return (((world_place - ORIGIN) / PIXEL - WARM_MIDDLE) / radii).length() < 1.0


func _ready() -> void:
	y_sort_enabled = true
	var ground := Node2D.new()
	ground.z_index = -1
	ground.draw.connect(func() -> void:
		ground.draw_rect(Rect2(at(DARK.position), DARK.size * PIXEL), NIGHT)
	)
	add_child(ground)
	WorldArt.lay(ground, WorldArt.generated("icehouse_room"), at(Vector2.ZERO))
	_day = WorldArt.lay(ground, WorldArt.generated("icehouse_day"), at(WARM_CORNER))
	_rime = WorldArt.lay(ground, WorldArt.generated("icehouse_rime"), at(RIME))
	_puddle = WorldArt.lay(ground, WorldArt.generated("icehouse_puddle"), at(PUDDLE))
	_ice = WorldArt.stand(self, WorldArt.generated("icehouse_ice"), at(ICE))
	_heap = WorldArt.stand(self, WorldArt.generated("icehouse_heap"), at(HEAP))
	_leaf = WorldArt.stand(self, WorldArt.generated("icehouse_door_open"), at(DOOR_LEAF))
	_shut = WorldArt.stand(self, WorldArt.generated("icehouse_door_shut"), at(DOOR_SHUT))
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.position = at(DARK.position)
	_dim.size = DARK.size * PIXEL
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.z_index = 1
	add_child(_dim)


## Which of its things somebody at this place can reach: door, heap, ice, or nothing.
static func thing_at(world_place: Vector2) -> StringName:
	for thing: Array in [[&"door", DOOR_REACH], [&"heap", HEAP_REACH], [&"ice", ICE_REACH]]:
		if is_in(world_place, thing[1]):
			return thing[0]
	return &""


func mark_over(thing: StringName) -> Vector2:
	match thing:
		&"door":
			return WorldArt.over(_shut if _shut.visible else _leaf)
		&"heap":
			return WorldArt.over(_heap)
	return WorldArt.over(_ice)


func show_door(is_shut: bool) -> void:
	_leaf.visible = not is_shut
	_shut.visible = is_shut


## The day on the floor. None comes in at night or through a shut door.
func show_day(is_there: bool, is_raining: bool) -> void:
	_day.visible = is_there
	_dim.visible = not is_there
	_day.texture = WorldArt.generated("icehouse_day_rain" if is_raining else "icehouse_day")


## With nobody there who keeps the cold in, the ice grows less.
func show_ice(is_kept: bool) -> void:
	_ice.texture = WorldArt.generated("icehouse_ice" if is_kept else "icehouse_ice_low")
	_rime.visible = is_kept
	_puddle.visible = not is_kept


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
