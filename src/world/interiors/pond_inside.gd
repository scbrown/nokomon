class_name PondInside
extends Node2D
## The ice pond south of Brassleaf: what it looks like, where the player can walk, and how
## the raft goes along its line. It lies far below the world and the clearing in the south
## thicket, so that nothing of them shows or reaches in here.
##
## The water goes from one side of the view to the other, so nobody walks around it. The
## jetty is in the north, and the old route goes on in the south.
##
## All places are in source pixels, counted from the pond's upper left corner.

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(0, 14400)
const SIZE := Vector2(448, 400)
## Where the track of the ice cutters leaves the town, in the world.
const DOOR := Vector2(720, 1044)
const SHADE := Color("#173f39")
const VIEW := Rect2(0, 0, 448, 400)
## The forest lies around it.
const AROUND := Rect2(-120, -120, 688, 640)

## The water with its two banks, and where it is too deep to stand.
const WATER := Rect2(0, 88, 448, 192)
const DEEP := Rect2(0, 98, 448, 174)
## The pool's picture has a bank above, water that repeats, and a bank below.
const WATER_PICTURE: Texture2D = preload("res://assets/gen/pool_full.png")
const TILE := 32
const DEEP_COLOR := Color("#25566e")
const LIGHT_COLOR := Color("#5f9fb0")

## Whoever walks up here goes out, and whoever comes in stands below it.
const MAT := Rect2(206, 0, 36, 16)
const BY_WAY_IN := Vector2(224, 30)

## Where feet can be: the bank at the town, the way out, the jetty, and the far bank.
const NEAR_BANK := Rect2(52, 44, 344, 50)
const WAY_IN := Rect2(206, 4, 36, 42)
const JETTY := Rect2(209, 90, 31, 64)
const FAR_BANK := Rect2(74, 280, 306, 84)
## The step from the raft to the far bank.
const STEP_ACROSS := Rect2(209, 268, 31, 14)
## The raft at the jetty, where one can stand on it, and how far it can go from there. The
## deck is as wide as the jetty, so that nobody who walks straight on gets caught at a corner.
const RAFT := Vector2(198, 150)
const DECK := Rect2(209, 152, 31, 34)
const WAY_ACROSS := 86.0
## Pulling the raft is slower than walking.
const HAUL := 0.45
## Whoever pulls stands beside the line.
const AT_LINE := 236.0

## The line goes from the ring of one post to the ring of the other.
const NEAR_POST := Vector2(251, 156)
const FAR_POST := Vector2(251, 292)
const RING := Vector2(0, -20)
const COIL := Vector2(212, 132)

const STONE := Vector2(318, 282)
## From the widest to the smallest. The last two show only while rain stands in them.
const HOLLOWS: Array[Array] = [
	["wide", 78, 294], ["middle", 138, 299], ["small", 178, 303], ["tiny", 204, 306],
]
const OLD_HOLLOWS: Array[Array] = [["middle", 96, 326], ["small", 140, 330]]

const SOLID: Array[Rect2] = [
	Rect2(246, 286, 10, 8), Rect2(80, 66, 46, 12), Rect2(292, 272, 52, 12), Rect2(346, 62, 34, 14), Rect2(352, 332, 24, 12),
]

## The ground at every place where four tiles meet, as in SceneryLayout.
const GROUND: Array[String] = [
	"EEEEEEEPEEEEEEE",
	"EEEEEEEPEEEEEEE",
	"EEEEEEPPPEEEEEE",
	"EEEEEEPPPEEEEEE",
	"EEEEEEEEEEEEEEE",
	"EEEEEEEEEEEEEEE",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
	"FFFFFFPPPFFFFFF",
	"FFFFFFFPFFFFFFF",
	"FFFFFFFPFFFFFFF",
	"FFFFFFFPFFFFFFF",
	"FFFFFFFPFFFFFFF",
]
## Picture, and where its lower middle stands. Without a slash it is one of the scenery.
const THINGS: Array[Array] = [
	["tree_birch", 34, 44], ["tree_fir", 88, 30], ["tree_oak", 146, 24], ["tree_birch", 296, 26], ["tree_oak", 354, 34], ["tree_fir", 412, 46],
	["shrub_fern", 178, 40], ["shrub_berry", 268, 42], ["shrub_fern", 22, 84], ["shrub_berry", 424, 84],
	["fence", 60, 60], ["fence", 390, 60], ["crate", 366, 74], ["barrel", 350, 76], ["/icehouse_sledge", 103, 78],
	["/reeds_green", 20, 116], ["/reeds_green", 52, 110], ["/reeds_green", 398, 112], ["/reeds_green", 430, 118], ["/reeds_green", 330, 106],
	["/reeds_green", 10, 168], ["/reeds_green", 440, 176], ["/reeds_green", 14, 226], ["/reeds_green", 434, 232],
	["/reeds_green", 36, 272], ["/reeds_green", 70, 280], ["/reeds_green", 404, 274], ["/reeds_green", 366, 282],
	["tree_oak", 18, 330], ["tree_fir", 52, 366], ["shrub_fern", 60, 312], ["tree_oak", 78, 446], ["tree_birch", 160, 452],
	["shrub_berry", 196, 388], ["shrub_fern", 256, 388], ["tree_fir", 292, 396], ["tree_oak", 344, 400], ["tree_birch", 396, 370], ["shrub_fern", 394, 318],
	["tree_fir", 430, 344], ["/farm/waystone_spiral", 364, 344],
	["grass", 128, 88], ["flowers_gold", 306, 74], ["grass", 176, 78], ["stones", 276, 84],
	["ferns", 300, 352], ["grass", 274, 322], ["flowers_pale", 340, 316], ["ferns", 172, 356],
]
const FLAT_THINGS: Array[Array] = [["/farm/prints", 212, 300], ["/farm/prints_b", 214, 332], ["/farm/prints", 212, 364]]

## How far the raft is along its line, from 0 at the jetty to WAY_ACROSS.
var raft := 0.0:
	set(value):
		raft = clampf(value, 0.0, WAY_ACROSS)
		if _raft != null:
			_raft.position = at(RAFT + Vector2(0, raft))
## Without a line across nobody can pull it anywhere.
var is_line_fast := false:
	set(value):
		is_line_fast = value
		if _turns != null:
			_turns.visible = value
			_coil.visible = not value
## The hollows hold the rain for as long as the puddles last.
var is_wet := false:
	set(value):
		if value != is_wet:
			is_wet = value
			_show_hollows()

var _raft: Sprite2D
var _turns: Sprite2D
var _coil: Sprite2D
var _hollows: Array[Sprite2D] = []


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## True for a place at the pond.
static func has_place(world_place: Vector2) -> bool:
	return Rect2(ORIGIN, SIZE * PIXEL).has_point(world_place)


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


## Where the player can only stand on planks.
static func is_wood(world_place: Vector2) -> bool:
	return is_in(world_place, WATER)


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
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
		_lay(thing[0], Vector2(thing[1], thing[2]))
	for hollow in HOLLOWS + OLD_HOLLOWS:
		_hollows.append(_lay("/pond_hollow_" + hollow[0], Vector2(hollow[1], hollow[2])))
	_show_hollows()
	_lay("/pond_jetty", Vector2(204, 90))
	_raft = _lay("/pond_raft", RAFT)
	_coil = _lay("/pond_coil", COIL)
	for thing in THINGS:
		WorldArt.stand(self, _picture(thing[0]), at(Vector2(thing[1], thing[2])))
	WorldArt.stand(self, WorldArt.generated("pond_ferry_stone"), at(STONE))
	for post: Vector2 in [NEAR_POST, FAR_POST]:
		WorldArt.stand(self, WorldArt.generated("pond_post"), at(post))
	_turns = WorldArt.stand(self, WorldArt.generated("pond_turns"), at(FAR_POST) + Vector2(0, 1))
	_turns.offset.y -= 1.0 / PIXEL
	is_line_fast = is_line_fast


## Over the raft, in the middle of its deck.
func deck_middle() -> Vector2:
	return at(DECK.get_center() + Vector2(0, raft))


func is_on_raft(world_place: Vector2) -> bool:
	return is_in(world_place, Rect2(DECK.position + Vector2(0, raft), DECK.size))


## True where somebody without a boat has to swim.
func is_water(world_place: Vector2) -> bool:
	return is_in(world_place, DEEP) and not is_in(world_place, JETTY) and not is_on_raft(world_place)


## Where a step of the player ends: on the ground and on planks, sliding along things. On
## a raft that can still go that way nobody gets past the line's middle: from there on they
## pull, see pull().
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	if is_line_fast and is_on_raft(from):
		var middle := deck_middle().y
		if to.y > from.y and raft < WAY_ACROSS:
			to.y = minf(to.y, maxf(middle, from.y))
		elif to.y < from.y and raft > 0.0:
			to.y = maxf(to.y, minf(middle, from.y))
	if not _is_closed(to) or _is_closed(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not _is_closed(slide):
			return slide
	return from


## Somebody on the raft walks `step` along the line, in world units. Returns how far that
## takes them and the raft: nowhere before they stand in its middle, or without a line.
func pull(from: Vector2, step: float) -> Vector2:
	if step == 0.0 or not is_line_fast or not is_on_raft(from) or (from.y - deck_middle().y) * signf(step) < -0.5:
		return Vector2.ZERO
	var before := raft
	raft += step / PIXEL * HAUL
	var pulled := (raft - before) * PIXEL
	return Vector2(move_toward(from.x, at(Vector2(AT_LINE, 0)).x, absf(pulled)) - from.x, pulled)


func _is_closed(world_place: Vector2) -> bool:
	var place := (world_place - ORIGIN) / PIXEL
	if SOLID.any(func(thing: Rect2) -> bool: return thing.has_point(place)):
		return true
	var open: Array[Rect2] = [NEAR_BANK, WAY_IN, JETTY, FAR_BANK]
	if raft == WAY_ACROSS:
		open.append(STEP_ACROSS)
	return not is_on_raft(world_place) and not open.any(func(area: Rect2) -> bool: return area.has_point(place))


func _show_hollows() -> void:
	for index in _hollows.size():
		var kind: String = (HOLLOWS + OLD_HOLLOWS)[index][0]
		_hollows[index].texture = WorldArt.generated("pond_hollow_%s%s" % [kind, "_wet" if is_wet else ""])
		_hollows[index].visible = is_wet or index < HOLLOWS.size()


func _lay(thing: String, corner: Vector2) -> Sprite2D:
	var sprite := WorldArt.lay(self, _picture(thing), at(corner))
	sprite.z_index = WorldScenery.FLAT_Z
	return sprite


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
			# The light on the water would lie in rows without this.
			var part := Rect2(TILE, row * TILE, TILE, TILE)
			if row == 1 and (x * 3 + y * 5) % 4 != 0:
				water.draw_rect(place, DEEP_COLOR)
				if (x + y * 2) % 3 == 0:
					water.draw_rect(Rect2(place.position + Vector2(9, 11) * PIXEL, Vector2(6, 1) * PIXEL), LIGHT_COLOR)
			else:
				water.draw_texture_rect_region(WATER_PICTURE, place, part)
