class_name ClinicInside
extends Node2D
## The clinic's one room and the fenced sanctuary behind it: what they look like,
## where the player can walk and who is there. It lies far below the world, so
## that nothing of the world shows or reaches in here.
##
## All places are in source pixels, counted from the room's upper left corner.
## The sanctuary lies above it, so its rows and heights are negative. Tile columns
## and rows are explained in art/pxl/world/clinic.pxl.

enum Area { OUTSIDE, ROOM, SANCTUARY }

const PIXEL := ExplorationWorld.PIXEL
const ORIGIN := Vector2(0, 2400)
const TILES: Texture2D = preload("res://assets/gen/clinic_tiles.png")
const TILE := 32
const COLUMNS := 12
const LAST := COLUMNS - 1
const FIRST_ROW := -3
## Row of the upper half of the back wall.
const WALL := 4
const FLOOR_ROW := WALL + 2
const END_ROW := FLOOR_ROW + 4
const WINDOW := 5
const FRONT_DOOR := 5
const BACK_DOOR := 9
const NIGHT := Color("#172422")

const FLOOR := Vector2i(0, 0)
const FLOOR_WORN := Vector2i(1, 0)
const FLOOR_SHADE := Vector2i(2, 0)
const FLOOR_SUN := Vector2i(3, 0)
const FLOOR_MAT := Vector2i(5, 0)
const BACK_WALL := Vector2i(0, 1)
const SIDE_WALL := Vector2i(4, 1)
const FRONT_WALL := Vector2i(6, 1)
const FRONT_OPENING := Vector2i(7, 1)
const FRONT_CORNER := Vector2i(4, 2)
const GRASS := Vector2i(0, 3)
const TRODDEN := Vector2i(3, 3)
const TRODDEN_TOP := Vector2i(4, 3)
const FENCE := Vector2i(0, 4)
const FENCE_SIDE := Vector2i(1, 4)
const FENCE_CORNER := Vector2i(3, 4)
const FENCE_GATE := Vector2i(7, 4)

## Name and upper left corner of what hangs on the wall or lies on the floor.
const FLAT := [
	["clinic_window", Vector2(WINDOW * TILE, WALL * TILE + 22)], ["clinic_herbs", Vector2(4 * TILE, WALL * TILE + 22)],
	["clinic_door_back", Vector2(BACK_DOOR * TILE, 144)], ["clinic_rug", Vector2(132, 236)],
	["clinic_nest", Vector2(42, 278)], ["clinic_nest", Vector2(106, 283)],
]
## Name and middle of the lower edge of what stands.
const STANDING := [
	["clinic_cabinet", Vector2(242, 196)], ["clinic_plant_fern", Vector2(126, 204)],
	["clinic_bed", Vector2(50, 228)], ["clinic_bed_open", Vector2(90, 228)],
	["clinic_desk", Vector2(272, 268)], ["clinic_plant_aloe", Vector2(334, 314)],
	["sanctuary_shelter", Vector2(70, 10)], ["sanctuary_trough", Vector2(150, -28)],
	["sanctuary_straw", Vector2(196, 58)], ["sanctuary_straw", Vector2(120, 104)], ["sanctuary_tree", Vector2(290, 24)],
]
const STOVE := Vector2(336, 208)
const STOVE_SECONDS := 0.35
const DOCTOR := Vector2(236, 262)
const NEST_PLACES: Array[Vector2] = [Vector2(66, 301), Vector2(130, 306)]

## Where feet can be, in the room and in the sanctuary.
const ROOM_FLOOR := Rect2(39, 197, 306, 121)
const PADDOCK := Rect2(28, -60, 328, 198)
## Where they cannot be: beds, fern, cabinet, stove, desk, doctor, aloe, nests; then
## shelter, trough, straw, straw and tree.
const SOLID: Array[Rect2] = [
	Rect2(32, 190, 76, 42), Rect2(110, 190, 32, 17), Rect2(222, 190, 40, 11), Rect2(316, 190, 32, 22),
	Rect2(244, 246, 56, 24), Rect2(227, 256, 18, 9), Rect2(318, 304, 30, 14),
	Rect2(40, 286, 52, 23), Rect2(104, 291, 52, 23),
	Rect2(36, -62, 68, 74), Rect2(130, -40, 40, 13), Rect2(178, 46, 36, 13), Rect2(102, 92, 36, 13), Rect2(272, 12, 36, 14),
]
## A guest's body reaches this far over its feet, and things are not drawn over it.
const GUEST_DEPTH := 9.0
## Guests stay out from behind the tree, where nobody would see them.
const BEHIND_TREE := Rect2(256, -62, 68, 74)

## In front of the doors, and where someone who comes through them stands.
const FRONT_MAT := Rect2(158, 302, 36, 18)
const BY_FRONT_DOOR := Vector2(176, 304)
const BACK_DOORWAY := Rect2(288, 190, 28, 16)
const BY_BACK_DOOR := Vector2(302, 202)
const BACK_STEP := Rect2(286, 128, 34, 14)
const BY_BACK_STEP := Vector2(303, 130)
## Beside the bed that looks slept in.
const BEDSIDE := Vector2(118, 224)

## The doctor can be reached over the desk, too.
const DOCTOR_REACH := Rect2(208, 232, 112, 66)
## Beside the bed whose blanket is turned back.
const BED_REACH := Rect2(106, 206, 34, 40)
const SHELTER_REACH := Rect2(30, 0, 80, 34)
## Beside the two heaps of straw.
const STRAW_REACH: Array[Rect2] = [Rect2(168, 36, 56, 42), Rect2(92, 82, 56, 42)]
## Where the mark hangs over them, and over the turned-back bed and the doors seen from
## inside.
const BED_MARK := Vector2(90, 186)
const FRONT_DOOR_MARK := Vector2(176, 290)
const BACK_DOOR_MARK := Vector2(302, 176)
const BACK_STEP_MARK := Vector2(303, 116)
const SHELTER_MARK := Vector2(70, -34)
const STRAW_MARKS: Array[Vector2] = [Vector2(196, 34), Vector2(120, 80)]
## The room that each one takes who lies down in the sanctuary, and the rows and
## columns where they look for it.
const LYING_ROOM := Vector2(50, 27)
const LYING_GRID := Vector2(10, 9)
## Farther below the player the lines at the bottom of the screen would hide them.
const LYING_BELOW := 36.0
const GUEST_REACH := 84.0
## Night lies around the rooms. Nothing else can be seen here.
const DARK := Rect2(-400, -400, 1200, 1200)
## What the camera shows of each area. Lines at the bottom of the screen would
## cover the end of the sanctuary, so the view may go further down there.
const VIEWS: Dictionary[Area, Rect2] = {
	Area.ROOM: Rect2(-21, 118, 427, 240), Area.SANCTUARY: Rect2(-21, -96, 427, 320),
}

## Where the light of the hour falls: the sanctuary down to the wall of the house, the
## ground beside that wall. The room has its own light.
const OPEN_TO_THE_SKY: Array[Rect2] = [
	Rect2(0, FIRST_ROW * TILE, COLUMNS * TILE, (WALL - FIRST_ROW + 0.5) * TILE),
	Rect2(0, (WALL + 0.5) * TILE, 24, TILE / 2.0), Rect2(COLUMNS * TILE - 24, (WALL + 0.5) * TILE, 24, TILE / 2.0),
]
## The glass of the window. The light of the hour falls on it, too.
const WINDOW_GLASS := Rect2(WINDOW * TILE + 5, WALL * TILE + 25, 54, 21)

## The sun shines through the window onto the floor.
var has_sun := true:
	set(value):
		if value != has_sun:
			has_sun = value
			_ground.queue_redraw()
## The player's friends who live here now.
var guests: Array[ClinicGuest] = []
var _patients: Array[ClinicGuest] = []
## A wild one that somebody has brought in. It keeps the last nest until it is well.
var _kept: ClinicGuest
## The party while it rests in the sanctuary.
var _resting: Array[ClinicGuest] = []
var _ground: Node2D
var _doctor: AnimatedSprite2D
var _stove: Sprite2D
var _stove_seconds := 0.0


static func at(place: Vector2) -> Vector2:
	return ORIGIN + place * PIXEL


## Which part of the clinic a place in the world belongs to.
static func area_at(world_place: Vector2) -> Area:
	var place := (world_place - ORIGIN) / PIXEL
	if not Rect2(0, FIRST_ROW * TILE, COLUMNS * TILE, (END_ROW + 1 - FIRST_ROW) * TILE).has_point(place):
		return Area.OUTSIDE
	return Area.ROOM if place.y > WALL * TILE + TILE / 2.0 else Area.SANCTUARY


static func is_in(world_place: Vector2, area: Rect2) -> bool:
	return area.has_point((world_place - ORIGIN) / PIXEL)


func _ready() -> void:
	y_sort_enabled = true
	add_to_group(SeeThrough.ROOTED)
	var ground := Node2D.new()
	_ground = ground
	ground.z_index = -1
	ground.draw.connect(_draw_ground.bind(ground))
	add_child(ground)
	for thing: Array in FLAT:
		WorldArt.lay(ground, WorldArt.generated(thing[0]), at(thing[1]))
	for thing: Array in STANDING:
		WorldArt.stand(self, WorldArt.generated(thing[0]), at(thing[1]))
	_stove = WorldArt.stand(self, WorldArt.generated("clinic_stove_0"), at(STOVE))
	_doctor = WorldArt.person(self, "doctor", at(DOCTOR))


func _process(delta: float) -> void:
	_stove_seconds += delta
	if WorldArt.is_near_view(self, _stove.global_position, 200.0):
		_stove.texture = WorldArt.generated("clinic_stove_%d" % (int(_stove_seconds / STOVE_SECONDS) % 2))


## Where a step of the player ends. Someone in a wall or a chair may walk out, and
## someone who was just put out into the world stays there.
func limit_step(from: Vector2, to: Vector2) -> Vector2:
	if area_at(from) == Area.OUTSIDE:
		return to
	return _limit(from, to, _is_solid)


func turn_doctor(player_place: Vector2) -> void:
	var towards := player_place - at(DOCTOR)
	if absf(towards.x) > absf(towards.y):
		WorldArt.play(_doctor, &"idle_right" if towards.x > 0.0 else &"idle_left")
	else:
		WorldArt.play(_doctor, &"idle_down" if towards.y > 0.0 else &"idle_up")


## For the party there are so many now.
func free_nests() -> int:
	return NEST_PLACES.size() - int(_kept != null)


## The wild creature that lies in the last nest, or nothing for none.
func keep_wild(species: StringName) -> void:
	if _kept != null and _kept.creature_id() == species:
		return
	if _kept != null:
		_kept.queue_free()
		_kept = null
	if species.is_empty():
		return
	_kept = ClinicGuest.new(CreatureInstance.new(ContentCatalog.creature(species), 1))
	_kept.stand_at(at(NEST_PLACES[-1]))
	add_child(_kept)


## One creature in each free nest, at most; an empty list clears them.
func lay_in_nests(creatures: Array[CreatureInstance]) -> void:
	for patient in _patients:
		patient.queue_free()
	_patients.clear()
	for index in mini(creatures.size(), free_nests()):
		var patient := ClinicGuest.new(creatures[index])
		patient.stand_at(at(NEST_PLACES[index]))
		add_child(patient)
		_patients.append(patient)


## The party lies down in the sanctuary, clear of the player and of those who live there.
## An empty list lets it get up.
func lay_on_straw(creatures: Array[CreatureInstance], player_place: Vector2) -> void:
	for friend in _resting:
		friend.queue_free()
	_resting.clear()
	var taken: Array[Vector2] = [player_place]
	for guest in guests:
		taken.append(guest.feet())
	for creature in creatures:
		var friend := ClinicGuest.new(creature)
		friend.stand_at(_place_to_lie(player_place, taken))
		taken.append(friend.feet())
		add_child(friend)
		_resting.append(friend)


## The free place nearest to the player. In a full sanctuary the one with the most room.
func _place_to_lie(player_place: Vector2, taken: Array[Vector2]) -> Vector2:
	var best := at(PADDOCK.get_center())
	var best_room := 0.0
	var best_distance := INF
	for x in range(int(LYING_ROOM.x / 2), int(PADDOCK.size.x - LYING_ROOM.x / 2), int(LYING_GRID.x)):
		for y in range(int(LYING_ROOM.y), int(PADDOCK.size.y), int(LYING_GRID.y)):
			var place := at(PADDOCK.position + Vector2(x, y))
			if _is_solid_for_guest(place) or place.y > player_place.y + LYING_BELOW * PIXEL:
				continue
			var room := 1.0
			for other in taken:
				room = minf(room, ((other - place) / PIXEL / LYING_ROOM).length())
			var distance := place.distance_to(player_place)
			if room > best_room or (room == best_room and distance < best_distance):
				best = place
				best_room = room
				best_distance = distance
	return best


## Bring the sanctuary up to date with who lives there and what they wear.
func show_guests(friends: Array[CreatureInstance]) -> void:
	for guest: ClinicGuest in guests.duplicate():
		if not friends.has(guest.friend):
			guests.erase(guest)
			guest.queue_free()
	for index in friends.size():
		var known := guests.filter(func(guest: ClinicGuest) -> bool: return guest.friend == friends[index])
		if known.is_empty():
			_add_guest(friends[index], index)
		elif known[0].cosmetics != friends[index].cosmetics:
			known[0].set_cosmetics(friends[index].cosmetics)


func move_guests(delta: float, player: CreatureBehavior.PlayerView) -> void:
	for guest in guests:
		var from := guest.feet()
		var wanted := guest.behavior_rules.step(delta, from, player)
		guest.move_feet(_limit(from, from + wanted * delta, _is_solid_for_guest), player.place, delta)


## The nearest one that the player can touch, or null.
func guest_near(player_place: Vector2) -> ClinicGuest:
	var nearest: ClinicGuest = null
	var distance := GUEST_REACH
	for guest in guests:
		if guest.feet().distance_to(player_place) < distance:
			nearest = guest
			distance = guest.feet().distance_to(player_place)
	return nearest


func _add_guest(friend: CreatureInstance, index: int) -> void:
	var guest := ClinicGuest.new(friend)
	var random := RandomNumberGenerator.new()
	random.seed = index
	var place := PADDOCK.get_center()
	for attempt in 40:
		place = PADDOCK.position + Vector2(random.randf(), random.randf()) * PADDOCK.size
		var is_free := func(other: ClinicGuest) -> bool: return other.feet().distance_to(at(place)) > GUEST_REACH
		if not _is_solid_for_guest(at(place)) and not BACK_STEP.grow(16).has_point(place) and guests.all(is_free):
			break
	guest.behavior_rules = ClinicGuest.Rules.new(Rect2(at(PADDOCK.position), PADDOCK.size * PIXEL), index)
	guest.stand_at(at(place))
	add_child(guest)
	guests.append(guest)


## Like ExplorationWorld.limit_step: inside the area, and sliding along things.
func _limit(from: Vector2, to: Vector2, is_closed: Callable) -> Vector2:
	var area := PADDOCK if area_at(from) == Area.SANCTUARY else ROOM_FLOOR
	to = to.clamp(at(area.position), at(area.end))
	if not is_closed.call(to) or is_closed.call(from):
		return to
	for slide: Vector2 in [Vector2(to.x, from.y), Vector2(from.x, to.y)]:
		if not is_closed.call(slide):
			return slide
	return from


func _is_solid(world_place: Vector2) -> bool:
	return SOLID.any(func(thing: Rect2) -> bool: return is_in(world_place, thing))


func _is_solid_for_guest(world_place: Vector2) -> bool:
	if is_in(world_place, BEHIND_TREE):
		return true
	return SOLID.any(func(thing: Rect2) -> bool: return is_in(world_place, thing.grow_individual(6, 0, 6, GUEST_DEPTH)))


func _draw_ground(ground: Node2D) -> void:
	ground.draw_rect(Rect2(at(DARK.position), DARK.size * PIXEL), NIGHT)
	_draw_sanctuary(ground)
	_draw_room(ground)


func _draw_sanctuary(ground: Node2D) -> void:
	for x in COLUMNS:
		for y in range(FIRST_ROW, WALL + 1):
			var kind := GRASS + Vector2i([0, 0, 0, 1, 0, 2][posmod(x * 5 + y * 7, 6)], 0)
			_tile(ground, TRODDEN if y == WALL else (TRODDEN_TOP if y == WALL - 1 else kind), x, y)
		var fence := FENCE
		if x == 0 or x == LAST:
			fence = FENCE_CORNER + Vector2i(mini(x, 1), 0)
		elif x == FRONT_DOOR:
			fence = FENCE_GATE
		_tile(ground, fence, x, FIRST_ROW)
	for y in range(FIRST_ROW + 1, WALL):
		_tile(ground, FENCE_SIDE, 0, y)
		_tile(ground, FENCE_SIDE + Vector2i(1, 0), LAST, y)


func _draw_room(ground: Node2D) -> void:
	for x in COLUMNS:
		# Left end, plain wall, a post, right end.
		var part := 0 if x == 0 else (3 if x == LAST else (2 if x == 3 or x == 8 else 1))
		_tile(ground, BACK_WALL + Vector2i(part, 0), x, WALL)
		_tile(ground, BACK_WALL + Vector2i(part, 1), x, WALL + 1)
	for y in range(FLOOR_ROW, END_ROW):
		for x in range(1, LAST):
			var kind := FLOOR_WORN if (x * 3 + y * 5) % 7 == 0 else FLOOR
			if y == FLOOR_ROW:
				var is_sunny := has_sun and (x == WINDOW or x == WINDOW + 1)
				kind = FLOOR_SUN + Vector2i(x - WINDOW, 0) if is_sunny else FLOOR_SHADE
			elif y == END_ROW - 1 and x == FRONT_DOOR:
				kind = FLOOR_MAT
			_tile(ground, kind, x, y)
		_tile(ground, SIDE_WALL, 0, y)
		_tile(ground, SIDE_WALL + Vector2i(1, 0), LAST, y)
	for x in range(1, LAST):
		_tile(ground, FRONT_OPENING if x == FRONT_DOOR else FRONT_WALL, x, END_ROW)
	_tile(ground, FRONT_CORNER, 0, END_ROW)
	_tile(ground, FRONT_CORNER + Vector2i(1, 0), LAST, END_ROW)
	# The back door as it looks from behind: a doorstep in the wall.
	var step := Vector2(TILE, 11)
	ground.draw_texture_rect_region(
		TILES, Rect2(at(Vector2(BACK_DOOR, WALL + 0.5) * TILE), step * PIXEL), Rect2(Vector2(FRONT_OPENING) * TILE, step)
	)


func _tile(ground: Node2D, kind: Vector2i, x: int, y: int) -> void:
	var size := Vector2.ONE * TILE
	ground.draw_texture_rect_region(TILES, Rect2(at(Vector2(x, y) * TILE), size * PIXEL), Rect2(Vector2(kind) * TILE, size))
