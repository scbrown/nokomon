extends WorldFeature
## Lets the time pass while the player walks, and colors Brassleaf, Fernwood and the
## farms in the west by it.
##
## One shade over the town and the forest multiplies everything below it by the light of the hour.
## Around lamps and windows, and around a familiar that glows, it holds back. Where they
## shine is painted once into a small picture with one pixel for each source pixel.
## A computer without a graphics card works out every pixel of the shade. So the shade
## lies in squares, and only those that some light reaches look into that picture; all
## others are one plain color. The windows of the farmhouse have a small picture of their
## own. The sanctuary behind the clinic has no lamps, but the same squares. By day there is
## no shade at all. The Hollow has a dark of its own, see hollow_dark.gd.

const TownWater := preload("res://src/world/features/town_water.gd")
const HollowDark := preload("res://src/world/features/hollow_dark.gd")
const PIXEL := ExplorationWorld.PIXEL
## Over everybody, and under the signs over their heads.
const SHADE_Z := 1
## The side of a square of the shade.
const SQUARE := 96
## The light changes in steps this small, so that it is not set in every frame.
const STEP := 1.5 / 255.0
## Lamps begin to show on the ground when the light is less than this, and shine fully at that.
const LAMPS_FROM := 0.84
const LAMPS_FULL := 0.64

## Lamplight falls in three rings, each with a broken rim: how far each reaches, and how
## strong the light is there.
const RINGS: Array[Vector2] = [Vector2(0.5, 1.0), Vector2(0.78, 0.6), Vector2(1.0, 0.28)]
## Half the size of the light on the ground, in source pixels.
const LAMP_POOL := Vector2(44, 28)
const DOOR_POOL := Vector2(34, 18)
const WINDOW_POOL := Vector2(18, 10)
## Parts of the pictures that shine by themselves, in source pixels: the glass of a
## lamp, the windows of a house, and the two lanterns at the door of the clinic.
const LAMP_GLASS := Rect2(3, 4, 10, 13)
const WINDOWS: Array[Rect2] = [Rect2(15, 42, 17, 18), Rect2(65, 42, 17, 18)]
const LANTERNS: Array[Rect2] = [Rect2(34, 52, 4, 10), Rect2(58, 52, 4, 10)]
const LAMP_SIZE := Vector2(16, 46)
const HOUSE_SIZE := Vector2(96, 88)
const FARMHOUSE_SIZE := Vector2(128, 104)
const FARMHOUSE_WINDOWS: Array[Rect2] = [Rect2(21, 55, 17, 18), Rect2(92, 55, 17, 18)]
## Around the farmhouse, in source pixels from the corner of the farms.
const FARMHOUSE_FEET := Vector2(830, 206)
const AT_FARMHOUSE := Rect2i(752, 96, 160, 128)
## The open cab of the locomotive while the porter sits in it.
const CAB_POOL := Vector2(26, 12)

const SHADE_CODE := "
shader_type canvas_item;
render_mode blend_mul;
uniform sampler2D lamps : filter_nearest;
uniform sampler2D farm_lamps : filter_nearest;
uniform vec2 farm_corner;
uniform vec3 light = vec3(1.0);
uniform vec3 lamplight = vec3(1.0, 0.9, 0.7);
uniform vec2 carried;
uniform float radius = 0.0;
uniform float lamp_strength = 0.0;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 cell = floor(at / 3.0);
	// The farms lie left of zero, and the sanctuary below the picture of the lamps.
	bool is_farm = cell.x < 0.0;
	ivec2 dot = ivec2(is_farm ? cell - farm_corner : cell);
	bool has_lamps = dot.x >= 0 && dot.y >= 0 && all(lessThan(dot, is_farm ? textureSize(farm_lamps, 0) : textureSize(lamps, 0)));
	float lamp = has_lamps ? (is_farm ? texelFetch(farm_lamps, dot, 0).r : texelFetch(lamps, dot, 0).r) * lamp_strength : 0.0;
	float away = distance(cell * 3.0 + 1.5, carried);
	float rim = mod(cell.x + cell.y, 2.0) < 0.5 ? 0.0 : 18.0;
	vec3 color = mix(light, max(light, lamplight), lamp);
	COLOR = vec4(away + rim < radius ? max(color, vec3(0.94)) : color, 1.0);
}
"

const PLAIN_CODE := "
shader_type canvas_item;
render_mode blend_mul;
uniform vec3 light = vec3(1.0);

void fragment() {
	COLOR = vec4(light, 1.0);
}
"

var _shade: Node2D
var _shade_material := ShaderMaterial.new()
var _plain_material := ShaderMaterial.new()
## The squares that a lamp or a window reaches.
var _near_lamps: Dictionary[Vector2i, bool] = {}
## The squares that the familiar's light reaches now.
var _near_familiar := Rect2i()
## Whose windows were painted last.
var _lit_homes: Array[StringName] = []
## The glass of the clinic's window, seen from the room. The familiar's light stays inside.
var _window: ColorRect
var _shown_light := Color.BLACK
var _shown_place := Vector2.INF
var _shown_radius := -1.0


func setup() -> void:
	_shade = Node2D.new()
	_shade.z_index = SHADE_Z
	add_child(_shade)
	_add_squares(_shade_material, SHADE_CODE, true)
	_add_squares(_plain_material, PLAIN_CODE, false)
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_shade_material.set_shader_parameter("farm_corner", _corner_of_farmhouse())
	_window = _add_shade(_in_the_clinic(ClinicInside.WINDOW_GLASS), multiply)
	session.clock.turned.connect(_paint_lamps)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key == WaterDecision.FACT:
			_paint_lamps()
	)
	_paint_lamps()
	_show_light()


func _physics_process(delta: float) -> void:
	if world.player.input_enabled:
		session.clock.advance(delta)


func _process(_delta: float) -> void:
	if PeopleDay.lit_homes(session.clock, session.world_state) != _lit_homes:
		_paint_lamps()
	_show_light()


## What lies under the shade: town and forest, the farms, the clearing in the thicket, the
## ice pond, the old graves, and the sanctuary.
static func shaded_places() -> Array[Rect2]:
	var places: Array[Rect2] = [Rect2(Vector2.ZERO, lamp_picture_size() * PIXEL), FarmsLayout.AREA]
	places.append(Rect2(GladeInside.at(GladeInside.AROUND.position), GladeInside.AROUND.size * PIXEL))
	places.append(Rect2(PondInside.at(PondInside.AROUND.position), PondInside.AROUND.size * PIXEL))
	places.append(Rect2(FenInside.at(FenInside.AROUND.position), FenInside.AROUND.size * PIXEL))
	for area in ClinicInside.OPEN_TO_THE_SKY:
		places.append(_in_the_clinic(area))
	return places


static func _in_the_clinic(area: Rect2) -> Rect2:
	return Rect2(ClinicInside.at(area.position), area.size * PIXEL)


## One pixel for each source pixel of town and forest.
static func lamp_picture_size() -> Vector2i:
	return Vector2i(ExplorationWorld.HOLLOW_X / PIXEL, ceili(float(ExplorationWorld.WORLD_SIZE.y) / PIXEL))


func _show_light() -> void:
	var light := session.clock.light()
	if _differs(light, _shown_light):
		_shown_light = light
		for material_value: ShaderMaterial in [_shade_material, _plain_material]:
			material_value.set_shader_parameter("light", Vector3(light.r, light.g, light.b))
		_shade_material.set_shader_parameter("lamp_strength", lamp_strength(light))
		var is_plain_day := not _differs(light, Color.WHITE)
		_shade.visible = not is_plain_day
		_window.visible = not is_plain_day
		_window.color = light
	if _shade.visible:
		_show_carried_light()


## How much of a lamp shows on the ground in this light. By day nobody sees where one
## shines, not even in the rain.
static func lamp_strength(light: Color) -> float:
	return clampf((LAMPS_FROM - light.get_luminance()) / (LAMPS_FROM - LAMPS_FULL), 0.0, 1.0)


static func _differs(one: Color, other: Color) -> bool:
	return maxf(absf(one.r - other.r), maxf(absf(one.g - other.g), absf(one.b - other.b))) > STEP


## The same circle that the familiar lights in the Hollow, so that nothing jumps where
## the two places meet.
func _show_carried_light() -> void:
	var place := world.player.position
	var familiar := get_tree().get_first_node_in_group(&"familiar") as Node2D
	if familiar != null:
		place = (place + familiar.position) * 0.5
	var shines := session.familiar.glows() and session.clock.is_lamp_time()
	# From the room it does not shine through the wall into the sanctuary.
	if ClinicInside.area_at(world.player.position) == ClinicInside.Area.ROOM:
		shines = false
	var radius := HollowDark.RADIUS if shines else 0.0
	if place != _shown_place and radius > 0.0:
		_shown_place = place
		_shade_material.set_shader_parameter("carried", place)
	if radius != _shown_radius:
		_shown_radius = radius
		_shade_material.set_shader_parameter("radius", radius)
	var reached := Rect2i()
	if radius > 0.0:
		var from := square_at(place - Vector2.ONE * radius)
		reached = Rect2i(from, square_at(place + Vector2.ONE * radius) + Vector2i.ONE - from)
	if reached != _near_familiar:
		_near_familiar = reached
		_redraw_squares()


func _add_squares(with: ShaderMaterial, code: String, is_lit: bool) -> void:
	with.shader = Shader.new()
	with.shader.code = code
	var layer := Node2D.new()
	layer.material = with
	layer.draw.connect(_draw_squares.bind(layer, is_lit))
	_shade.add_child(layer)


func _redraw_squares() -> void:
	for layer: Node2D in _shade.get_children():
		layer.queue_redraw()


## All squares that some light reaches, or all others. Neighbors in a row are one piece.
func _draw_squares(layer: Node2D, is_lit: bool) -> void:
	for place in shaded_places():
		# The squares are counted from zero, and a place may begin or end inside of one.
		var from := square_at(place.position)
		var end := Vector2i((place.end / SQUARE).ceil())
		for y in range(from.y, end.y):
			var start := from.x
			for x in range(from.x, end.x + 1):
				if x < end.x and _is_reached(Vector2i(x, y)) == is_lit:
					continue
				if x > start:
					var area := Rect2(start * SQUARE, y * SQUARE, (x - start) * SQUARE, SQUARE)
					layer.draw_rect(area.intersection(place), Color.WHITE)
				start = x + 1


## Places left of zero and above it have squares too.
static func square_at(place: Vector2) -> Vector2i:
	return Vector2i((place / SQUARE).floor())


func _is_reached(square: Vector2i) -> bool:
	return _near_lamps.has(square) or _near_familiar.has_point(square)


func _add_shade(area: Rect2, with: Material) -> ColorRect:
	var shade := ColorRect.new()
	shade.position = area.position
	shade.size = area.size
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.z_index = SHADE_Z
	shade.material = with
	add_child(shade)
	return shade


## Where the lamps and windows shine now, and how strongly.
func _paint_lamps() -> void:
	_near_lamps.clear()
	var size := lamp_picture_size()
	var picture := Image.create_empty(size.x, size.y, false, Image.FORMAT_R8)
	for feet in TownWater.burning_lamps(WaterDecision.made(session.world_state), session.clock.is_lamp_time()):
		var place := feet / PIXEL
		_paint_pool(picture, place - Vector2(0, 2), LAMP_POOL)
		_paint_part(picture, place, LAMP_SIZE, LAMP_GLASS)
	_lit_homes = PeopleDay.lit_homes(session.clock, session.world_state)
	var lit_houses := _lit_homes.map(func(home: StringName) -> String: return TownWater.HOUSES.get(home, ""))
	for thing in SceneryLayout.things():
		var place := Vector2(thing[1], thing[2]) / PIXEL
		if thing[0] == "clinic":
			_paint_pool(picture, place + Vector2(0, 6), DOOR_POOL)
			_paint_house(picture, place)
			for lantern in LANTERNS:
				_paint_part(picture, place, HOUSE_SIZE, lantern)
		elif thing[0] in lit_houses:
			_paint_house(picture, place)
	if PeopleDay.MILL_HOUSE in _lit_homes:
		_paint_house(picture, TownWater.HOUSE_FEET / PIXEL)
	if PeopleDay.CAB in _lit_homes:
		var wheels := TownWater.Familiar.LOCOMOTIVE_PLACE / PIXEL
		var cab := Rect2(TownWater.CAB_CORNER, TownWater.CAB_LIT.get_size())
		_paint_pool(picture, wheels + Vector2(cab.get_center().x, 4), CAB_POOL)
		_paint_part(picture, wheels, Vector2.ZERO, cab)
	_shade_material.set_shader_parameter("lamps", ImageTexture.create_from_image(picture))
	_paint_farmhouse()
	_redraw_squares()


func _paint_farmhouse() -> void:
	var picture := Image.create_empty(AT_FARMHOUSE.size.x, AT_FARMHOUSE.size.y, false, Image.FORMAT_R8)
	if PeopleDay.FARMHOUSE in _lit_homes:
		_paint_house(
			picture, FARMHOUSE_FEET - Vector2(AT_FARMHOUSE.position), FARMHOUSE_SIZE, FARMHOUSE_WINDOWS, _corner_of_farmhouse()
		)
	_shade_material.set_shader_parameter("farm_lamps", ImageTexture.create_from_image(picture))


## Of its small picture, in source pixels of the world.
static func _corner_of_farmhouse() -> Vector2i:
	return Vector2i(FarmsLayout.CORNER / PIXEL) + AT_FARMHOUSE.position


## `corner` is where the picture lies in the world, in source pixels.
func _paint_house(picture: Image, feet: Vector2, size := HOUSE_SIZE, windows := WINDOWS, corner := Vector2i.ZERO) -> void:
	for window in windows:
		var below := feet + Vector2(window.get_center().x - size.x / 2, 2)
		_paint_pool(picture, below, WINDOW_POOL, corner)
		_paint_part(picture, feet, size, window, corner)


## A part of a picture that stands with the middle of its lower edge at `feet`.
func _paint_part(picture: Image, feet: Vector2, size: Vector2, part: Rect2, from := Vector2i.ZERO) -> void:
	var corner := feet - Vector2(size.x / 2, size.y)
	var area := Rect2i(Rect2(corner + part.position, part.size))
	picture.fill_rect(area, Color.RED)
	_note_light(Rect2i(area.position + from, area.size))


## Light on the ground. Where two of them meet, the stronger one counts.
func _paint_pool(picture: Image, middle: Vector2, radii: Vector2, from := Vector2i.ZERO) -> void:
	var area := Rect2i(Rect2(middle - radii, radii * 2)).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
	_note_light(Rect2i(area.position + from, area.size))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var away := ((Vector2(x, y) - middle) / radii).length() + (0.05 if (x + y) % 2 == 0 else 0.0)
			for ring in RINGS:
				if away < ring.x:
					if picture.get_pixel(x, y).r < ring.y:
						picture.set_pixel(x, y, Color(ring.y, 0, 0))
					break


## Light falls into this part of the picture.
func _note_light(area: Rect2i) -> void:
	var from := square_at(area.position * PIXEL)
	var last := square_at(area.end * PIXEL - Vector2i.ONE)
	for y in range(from.y, last.y + 1):
		for x in range(from.x, last.x + 1):
			_near_lamps[Vector2i(x, y)] = true
