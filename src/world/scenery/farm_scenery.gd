class_name FarmScenery
extends Node2D
## Draws a place of the farms and knows what is solid there. FarmPlace says where
## everything is. The later choice shows in two states: the field across the old path
## is sown or left as a passage, and the embankment is closed or has an underpass.

const PIXEL := ExplorationWorld.PIXEL
const TILE := FarmGround.TILE
const PICTURE := "farm/%s"
const WINDMILL := "windmill"
const HOUSE := "house"
const HOUSE_DARK := "house_dark"
const WINDMILL_FRAMES := 6
## A quarter of a turn, after which all sails look the same, takes this long.
const QUARTER_SECONDS := 1.8
## These lie on the ground, so whoever stands on them is in front.
const FLAT: Array[String] = ["prints", "prints_b", "trampled", "underpass_floor", "ditch_boards", "basket", "rail", "planks", "mushroom_ring", "slag_ground", "sand_pit"]
const WALL_END := Rect2(-10, -11, 20, 12)
const STONE := Rect2(-12, -9, 24, 10)
const BANK := Rect2(-16, -80, 32, 81)
## The solid base of each thing in source pixels, from the middle of its lower edge,
## with room for the player's shoulders. A thing that is in neither this list nor
## WorldScenery.BASES is soft.
const BASES: Dictionary[String, Array] = {
	"hedge": [Rect2(-16, -14, 32, 15)], "hedge_down": [Rect2(-13, -32, 26, 33)], "hedge_bush": [Rect2(-13, -14, 26, 15)],
	"wall": [Rect2(-16, -11, 32, 12)], "wall_down": [Rect2(-10, -32, 20, 33)], "wall_end": [WALL_END],
	"gate": [Rect2(-24, -8, 48, 9)],
	"tree_apple": [Rect2(-12, -12, 24, 13)], "tree_plum": [Rect2(-12, -12, 24, 13)], "birch": [Rect2(-12, -10, 18, 11)],
	"split_oak": [Rect2(-24, -12, 44, 13)],
	"haystack": [Rect2(-22, -16, 44, 17)], "cart": [Rect2(-29, -13, 54, 14)], "sheaves": [Rect2(-10, -8, 20, 9)], "scarecrow": [Rect2(-6, -5, 12, 6)],
	"house": [Rect2(-60, -88, 120, 89)], "barn": [Rect2(-60, -96, 120, 97)], "windmill": [Rect2(-30, -92, 62, 93)],
	"waystone_spiral": [STONE], "waystone_tracks": [STONE], "waystone_antlers": [STONE], "waystone_fallen": [Rect2(-19, -9, 38, 10)],
	# Its walls in the west, the north and around the shelf, and the turf on both sides of the track.
	"sand_pit": [
		Rect2(-74, -140, 14, 128), Rect2(-74, -140, 79, 32), Rect2(-6, -140, 12, 68), Rect2(-6, -80, 84, 34),
		Rect2(-74, -20, 24, 12), Rect2(-20, -20, 98, 12),
	],
	"slag_heap": [Rect2(-27, -20, 54, 21)], "slag_board": [Rect2(-15, -6, 30, 7)],
	"embankment": [BANK], "embankment_stony": [BANK], "embankment_worn": [BANK],
	# On both sides of the way through.
	"embankment_underpass": [Rect2(-48, -80, 24, 81), Rect2(24, -80, 24, 81)],
	"embankment_end": [Rect2(-64, -80, 32, 80), Rect2(-32, -72, 32, 69), Rect2(0, -64, 32, 58), Rect2(32, -56, 32, 47)],
}
## The pieces of a ditch in the order of their picture, by the sides that they join.
const DITCHES: Array[String] = ["ew", "ns", "ne", "es", "sw", "nw", "n", "e", "s", "w"]
const DITCH_SIDES := {"n": Vector2i.UP, "e": Vector2i.RIGHT, "s": Vector2i.DOWN, "w": Vector2i.LEFT}

const PLANT_STEP := 36
## In every eight places, so many are taken.
const PLANTS_ON := {"M": 2, "T": 1, "F": 4, "E": 1}
const PLANTS := {
	"M": [
		"tall_grass", "poppies", "tall_grass", "cornflowers", "tall_grass", "poppies", "tall_grass", "cornflowers",
		"tall_grass", "tall_grass", "stone_mossy",
	],
	"T": ["poppies", "tall_grass"],
	"F": ["grass", "ferns", "flowers_pale", "ferns", "stone_mossy"],
	"E": ["grass", "stones"],
}

var ground: FarmGround
## Its windows are lit while somebody is in. Not every place has one.
var _house: Sprite2D
var _solid: Array[Rect2] = []
## Ways over or through something solid.
var _open: Array[Rect2] = []
var _taken: Array[Rect2] = []


func _init(place: FarmPlace, sown: bool, underpass: bool) -> void:
	name = "FarmScenery"
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
	ground = FarmGround.new(place.corners(sown))
	add_child(ground)
	_dig(place.ditches)
	for thing in place.things(sown, underpass):
		_place(thing[0], Vector2(thing[1], thing[2]) * PIXEL)
	_grow_plants(place)


## True inside the base of something solid, in a ditch, and in standing barley.
func blocks(place: Vector2) -> bool:
	var inside := func(area: Rect2) -> bool: return area.has_point(place)
	if ground.letter_at(place) == FarmGround.SOWN:
		return true
	return _solid.any(inside) and not _open.any(inside)


func light_windows(is_lit: bool) -> void:
	if _house != null:
		_house.texture = picture(HOUSE if is_lit else HOUSE_DARK)


static func picture(thing: String) -> Texture2D:
	if ResourceLoader.exists(WorldArt.GENERATED % (PICTURE % thing)):
		return WorldArt.generated(PICTURE % thing)
	return WorldScenery.picture(thing)


## The solid bases of a thing that stands with its lower middle at `feet`.
static func bases_of(thing: String, feet: Vector2) -> Array[Rect2]:
	var bases: Array[Rect2] = []
	if BASES.has(thing):
		for base: Rect2 in BASES[thing]:
			bases.append(Rect2(feet + base.position * PIXEL, base.size * PIXEL))
	elif WorldScenery.BASES.has(thing):
		bases.append(WorldScenery.base_of(thing, feet))
	return bases


static func windmill_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", WINDMILL_FRAMES / QUARTER_SECONDS)
	for index in WINDMILL_FRAMES:
		frames.add_frame(&"default", WorldArt.generated(PICTURE % ("%s_%d" % [WINDMILL, index])))
	return frames


func _place(thing: String, feet: Vector2) -> void:
	_solid.append_array(bases_of(thing, feet))
	if thing == WINDMILL:
		_build_windmill(feet)
		return
	var texture := picture(thing)
	var sprite := WorldArt.stand(self, texture, feet)
	if thing == HOUSE:
		_house = sprite
	if thing in FLAT:
		sprite.z_index = WorldScenery.FLAT_Z
	var size := texture.get_size() * PIXEL
	_taken.append(Rect2(feet - Vector2(size.x / 2, size.y), size + Vector2(0, 15)))
	if thing == "ditch_boards":
		_open.append(_taken[-1])


func _build_windmill(feet: Vector2) -> void:
	var mill := AnimatedSprite2D.new()
	mill.name = "Windmill"
	mill.sprite_frames = windmill_frames()
	mill.centered = false
	var size := mill.sprite_frames.get_frame_texture(&"default", 0).get_size()
	mill.offset = Vector2(-size.x / 2, -size.y)
	mill.position = feet
	mill.scale = Vector2.ONE * PIXEL
	mill.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mill.add_to_group(SeeThrough.TALL)
	add_child(mill)
	mill.play()
	_taken.append(bases_of(WINDMILL, feet)[0].grow(12))


## A ditch in each of these tiles. Every piece joins the ditches beside it.
func _dig(cells: Array[Vector2i]) -> void:
	var sheet := picture("ditches")
	for cell in cells:
		var sides := ""
		var corner := Vector2(cell * TILE)
		var middle := Rect2(corner + Vector2.ONE * 9 * PIXEL, Vector2.ONE * 14 * PIXEL)
		var bed := middle
		for side: String in DITCH_SIDES:
			if cell + DITCH_SIDES[side] in cells:
				sides += side
				bed = Rect2(middle.position + Vector2(DITCH_SIDES[side]) * 9 * PIXEL, middle.size)
				_solid.append(bed.merge(middle))
		var piece := AtlasTexture.new()
		piece.atlas = sheet
		piece.region = Rect2(_ditch_piece(sides) * 32, 0, 32, 32)
		WorldArt.lay(self, piece, corner).z_index = WorldScenery.FLAT_Z
		_solid.append(middle)
		_taken.append(Rect2(corner, Vector2.ONE * TILE))


static func _ditch_piece(sides: String) -> int:
	for index in DITCHES.size():
		if sides.length() == DITCHES[index].length() and Array(sides.split("")).all(func(side: String) -> bool: return side in DITCHES[index]):
			return index
	push_error("No piece of ditch joins the sides '%s'" % sides)
	return 0


## Small plants on a loose grid, where nothing else is.
func _grow_plants(place: FarmPlace) -> void:
	for y in range(PLANT_STEP, place.size().y - PLANT_STEP, PLANT_STEP):
		for x in range(PLANT_STEP, place.size().x - PLANT_STEP, PLANT_STEP):
			var chance := hash(Vector2i(x, y))
			var feet := Vector2(x, y) + Vector2(posmod(chance, 9) - 4, posmod(chance / 9, 9) - 4) * PIXEL
			var letter := ground.letter_at(feet)
			if not PLANTS.has(letter) or not ground.is_plain(feet) or posmod(chance / 81, 8) >= PLANTS_ON[letter]:
				continue
			if _taken.any(func(area: Rect2) -> bool: return area.has_point(feet)):
				continue
			var plants: Array = PLANTS[letter]
			WorldArt.stand(self, picture(plants[posmod(chance / 648, plants.size())]), feet)
