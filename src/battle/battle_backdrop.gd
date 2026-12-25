class_name BattleBackdrop
extends TextureRect
## The picture behind a battle, in the light and the rain of the world outside. Time
## stands still in a battle, so the light is set once when it begins. Everything here
## lies behind the creatures and the cards, and no rule of a battle knows of it.
##
## Around the two who battle the ground stays as bright as by day and only takes the
## color of the hour, so that everybody stands out as well as by day. What is bright by
## itself, such as the sky, stays as dark as the hour makes it.

const Daylight := preload("res://src/world/features/daylight.gd")
const Weather := preload("res://src/world/features/weather.gd")
const VIEW := Vector2i(640, 360)
## The Hollow has no sky. Its light comes from the familiar, at every hour.
const UNDER_THE_SKY: Array[StringName] = [&"town", &"forest", &"farms"]

## What shines by itself in each picture, and the light that it throws: the middle and
## half the size of each.
const GLASS: Dictionary[StringName, Array] = {
	&"town": [
		Rect2(281, 61, 13, 21),
		Rect2(33, 103, 20, 20), Rect2(97, 103, 20, 20), Rect2(167, 111, 20, 20), Rect2(231, 111, 20, 20),
	],
}
const POOLS: Dictionary[StringName, Array] = {
	&"town": [
		[Vector2(287, 71), Vector2(42, 38)], [Vector2(287, 156), Vector2(58, 14)],
		[Vector2(43, 149), Vector2(24, 7)], [Vector2(107, 149), Vector2(24, 7)],
		[Vector2(177, 156), Vector2(24, 7)], [Vector2(241, 156), Vector2(24, 7)],
	],
}
## Where fireflies have a place, each on a round of its own.
const FIREFLY_AREAS: Dictionary[StringName, Array] = {
	&"forest": [Rect2(20, 120, 230, 40), Rect2(330, 110, 220, 45), Rect2(250, 200, 130, 60), Rect2(520, 190, 100, 70)],
	&"town": [Rect2(360, 100, 250, 45), Rect2(400, 200, 210, 60)],
	&"farms": [Rect2(20, 150, 180, 40), Rect2(330, 170, 90, 60), Rect2(560, 140, 70, 60)],
}
const FIREFLIES: Dictionary[StringName, int] = {&"forest": 18, &"town": 7, &"farms": 9}
const FIREFLY := Color("#f0d178")
const FIREFLY_STEPS := 8.0
## A moment with many of them, for players who want less movement.
const CALM_MOMENT := 9

## The ground around each of the two: how far above the feet its middle is, and half its
## size. It reaches around the largest creature, and fades in two broken rings.
const CLEARING_ABOVE := 42.0
const CLEARING := Vector2(80, 76)
const CLEARING_RINGS: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(1.17, 0.6), Vector2(1.36, 0.28)]

const DROPS := 80
const RINGS := 16
const DROP_SIZE := Vector2(1, 6)
## Drops are thin here, so they are a little stronger than in the world.
const DROP_STRENGTH := 0.75
## Rings show on the ground only, below the horizon of both pictures.
const GROUND := Rect2(20, 172, 600, 110)
## In pixels of the view for each step.
const FALL := Vector2(-1, 9)

## What is brighter than this takes less of the clearing, and from there on none.
const BRIGHT_FROM := 0.64
const BRIGHT_TO := 0.78

const LIGHT_CODE := "
shader_type canvas_item;
// Red: lamplight. Green: the clearing around the two who battle.
uniform sampler2D lights : filter_nearest;
uniform vec3 light = vec3(1.0);
uniform vec3 clearing = vec3(1.0);
uniform vec3 lamplight = vec3(1.0, 0.9, 0.7);
uniform float lamp_strength = 0.0;

void fragment() {
	// Around the view the picture goes on in its mirror image.
	vec2 at = abs(mod(UV + 1.0, 2.0) - 1.0);
	vec2 here = texture(lights, at).rg;
	vec3 drawn = texture(TEXTURE, UV).rgb;
	// Nobody battles in the mirror image.
	bool is_inside = UV.x >= 0.0 && UV.x <= 1.0 && UV.y >= 0.0 && UV.y <= 1.0;
	float cleared = is_inside ? here.g : 0.0;
	cleared *= 1.0 - smoothstep(BRIGHT_FROM, BRIGHT_TO, dot(drawn, vec3(0.2126, 0.7152, 0.0722)));
	vec3 color = mix(light, clearing, cleared);
	color = mix(color, max(color, lamplight), here.r * lamp_strength);
	COLOR = vec4(drawn * color, 1.0);
}
"

## The lights of each picture, painted once for every place where the two can stand.
static var _painted: Dictionary[Array, ImageTexture] = {}

var _place := &"forest"
var _light := Color.WHITE
var _rain := 0.0
var _fireflies := 0.0
## Where both stand.
var _feet: Array[Vector2] = []
var _shade := ShaderMaterial.new()
## Drops, rings and fireflies.
var _air: Control
var _seconds := 0.0
var _step := 0


func _init(feet: Array[Vector2]) -> void:
	_feet = feet
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	draw.connect(_draw_surroundings)
	_shade.shader = Shader.new()
	_shade.shader.code = LIGHT_CODE.replace("BRIGHT_FROM", str(BRIGHT_FROM)).replace("BRIGHT_TO", str(BRIGHT_TO))
	_air = Control.new()
	_air.mouse_filter = MOUSE_FILTER_IGNORE
	_air.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_air.draw.connect(_draw_air)
	add_child(_air)
	show_place(&"forest", null)


## Where the two who battle have their feet. In an upright window that is elsewhere.
func stand(feet: Array[Vector2]) -> void:
	_feet = feet
	if material != null:
		_shade.set_shader_parameter("lights", _lights_of(_place))


## `clock` tells the hour and the rain; null is a dry day.
func show_place(place: StringName, clock: WorldClock) -> void:
	_place = place
	texture = BattleArt.texture("backdrop_" + place)
	var is_outside := clock != null and place in UNDER_THE_SKY
	_light = clock.light() if is_outside else Color.WHITE
	_rain = clock.rain() if is_outside else 0.0
	_fireflies = clock.night() if is_outside and not clock.is_raining() else 0.0
	material = _shade if _light != Color.WHITE else null
	if material != null:
		_shade.set_shader_parameter("lights", _lights_of(place))
		_shade.set_shader_parameter("light", _as_vector(_light))
		_shade.set_shader_parameter("clearing", _as_vector(clearing_light(_light)))
		_shade.set_shader_parameter("lamp_strength", Daylight.lamp_strength(_light))
	_step = CALM_MOMENT
	_air.visible = _rain > 0.0 or _fireflies > 0.0
	_air.queue_redraw()


## What the shader makes of one pixel of the picture, for whoever wants to measure it.
## `lights` is the painted picture of lights there.
static func lit(drawn: Color, lights: Color, light: Color) -> Color:
	var cleared := lights.g * (1.0 - smoothstep(BRIGHT_FROM, BRIGHT_TO, drawn.get_luminance()))
	var color := light.lerp(clearing_light(light), cleared)
	var lamp := Color(maxf(color.r, 1.0), maxf(color.g, 0.9), maxf(color.b, 0.7))
	return (drawn * color.lerp(lamp, lights.r * Daylight.lamp_strength(light))).clamp()


## The color of the hour, as bright as the day.
static func clearing_light(light: Color) -> Color:
	var bright := light / light.get_luminance()
	return Color(bright.r, bright.g, bright.b)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _air.visible:
		return
	var is_calm := not Settings.shaking_and_flashes
	var steps := FIREFLY_STEPS
	if _rain > 0.0:
		steps = Weather.CALM_STEPS_PER_SECOND if is_calm else Weather.STEPS_PER_SECOND
	elif is_calm:
		# The fireflies rest.
		if _step != CALM_MOMENT:
			_step = CALM_MOMENT
			_air.queue_redraw()
		return
	_seconds += delta
	if _seconds < 1.0 / steps:
		return
	_seconds = fmod(_seconds, 1.0 / steps)
	_step += 1
	_air.queue_redraw()


## The picture goes on in its mirror image, but only as far as the view shakes. The
## picture itself is there already, and to light all of it twice would be dear.
func _draw_surroundings() -> void:
	for side in edges():
		draw_texture_rect_region(texture, side, side)


## What `_whole_area()` has beside the picture.
static func edges() -> Array[Rect2]:
	var whole := _whole_area()
	return [
		Rect2(whole.position, Vector2(-whole.position.x, whole.size.y)),
		Rect2(Vector2(VIEW.x, whole.position.y), Vector2(whole.end.x - VIEW.x, whole.size.y)),
	]


static func _whole_area() -> Rect2:
	return Rect2(Vector2.ZERO, VIEW).grow_individual(BattleScreen.SHAKE, 0, BattleScreen.SHAKE, 0)


func _draw_air() -> void:
	if _rain > 0.0:
		_draw_rings()
		if Settings.shaking_and_flashes:
			_draw_drops()
	elif _fireflies > 0.0:
		_draw_fireflies()


## As in the world, only fewer.
func _draw_drops() -> void:
	var window := get_global_transform_with_canvas().affine_inverse() * get_viewport_rect()
	var area := window.intersection(_whole_area())
	var color := Weather.DROP_COLOR * _light
	color.a = DROP_STRENGTH
	for index in int(DROPS * _rain * area.get_area() / Rect2(Vector2.ZERO, VIEW).get_area()):
		var start := Vector2(Weather._chance(index, 1), Weather._chance(index, 2)) * 4096.0
		var at := (area.position + (start + FALL * _step).posmodv(area.size)).floor()
		_air.draw_rect(Rect2(at, DROP_SIZE), color)
		_air.draw_rect(Rect2(at + Vector2(1, -DROP_SIZE.y), DROP_SIZE), color)


func _draw_rings() -> void:
	for index in int(RINGS * _rain):
		var life := _step + index
		var drop := life / Weather.RING_STEPS
		var middle := GROUND.position + Vector2(Weather._chance(index, drop), Weather._chance(index + 500, drop)) * GROUND.size
		var picture := Weather.ring_picture(life)
		_air.draw_texture(picture, (middle - picture.get_size() / 2).floor(), Color(_light, 1.0))


## They glow and go out slowly, and not all at once.
func _draw_fireflies() -> void:
	var areas: Array = FIREFLY_AREAS[_place]
	for index in int(FIREFLIES[_place] * _fireflies):
		var time := _step / FIREFLY_STEPS
		var glow := sin(time * 1.1 + index * 2.1)
		if glow <= 0.0:
			continue
		var area: Rect2 = areas[index % areas.size()]
		var home := area.position + Vector2(Weather._chance(index, 7), Weather._chance(index, 8)) * area.size
		var turn := time * (0.3 + 0.05 * (index % 5)) + index
		var at := (home + Vector2(sin(turn) * 14.0, sin(turn * 1.7) * 7.0)).floor()
		_air.draw_rect(Rect2(at - Vector2.ONE, Vector2(4, 4)), Color(FIREFLY, 0.22 * glow))
		_air.draw_rect(Rect2(at, Vector2(2, 2)), Color(FIREFLY, 0.35 + 0.65 * glow))


func _lights_of(place: StringName) -> ImageTexture:
	var key := [place, _feet]
	if not _painted.has(key):
		_painted[key] = ImageTexture.create_from_image(_paint_lights(place))
	return _painted[key]


func _paint_lights(place: StringName) -> Image:
	var picture := Image.create_empty(VIEW.x, VIEW.y, false, Image.FORMAT_RG8)
	for pool: Array in POOLS.get(place, []):
		_paint_rings(picture, pool[0], pool[1], Daylight.RINGS, false)
	for glass: Rect2 in GLASS.get(place, []):
		picture.fill_rect(Rect2i(glass), Color.RED)
	for feet in _feet:
		_paint_rings(picture, feet - Vector2(0, CLEARING_ABOVE), CLEARING, CLEARING_RINGS, true)
	return picture


## Light in rings with broken rims, like that of a lamp in the world. Where two of them
## meet, the stronger one counts.
static func _paint_rings(picture: Image, middle: Vector2, radii: Vector2, rings: Array[Vector2], is_clearing: bool) -> void:
	var reach := radii * rings[-1].x
	var area := Rect2i(Rect2(middle - reach, reach * 2)).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var away := ((Vector2(x, y) - middle) / radii).length() + (0.05 if (x + y) % 2 == 0 else 0.0)
			for ring in rings:
				if away < ring.x:
					var before := picture.get_pixel(x, y)
					if is_clearing:
						before.g = maxf(before.g, ring.y)
					else:
						before.r = maxf(before.r, ring.y)
					picture.set_pixel(x, y, before)
					break


static func _as_vector(color: Color) -> Vector3:
	return Vector3(color.r, color.g, color.b)


## The pictures are others now, so paint all of these anew.
static func forget() -> void:
	_painted.clear()
