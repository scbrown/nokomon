class_name HerdAnimal
extends Node2D
## One of the herd of the old path, with its feet at its position. HerdWalk and DroveWalk
## say where it is.

const GROWN: Texture2D = preload("res://assets/gen/herd/grown_sheet.png")
const YOUNG: Texture2D = preload("res://assets/gen/herd/young_sheet.png")
const ROWS: Dictionary[String, int] = {"down": 0, "up": 1, "right": 2, "left": 2}
## Pictures of a sheet: standing, two steps, and for a grown one the head in the grass.
const WALK: Array[int] = [1, 0, 2, 0]
const GRAZING := 3
const PICTURES_PER_SECOND := 5.0
const RUN_SPEED := 190.0
const RUN_SECONDS := 1.4
## The amber in the antlers shines over the dark: middle of each light, for each row.
const LIGHTS: Array[Array] = [
	[Vector2(8, 1), Vector2(16, 1), Vector2(7, 6), Vector2(38, 1), Vector2(30, 1), Vector2(39, 6)],
	[Vector2(8, 2), Vector2(16, 2), Vector2(7, 7), Vector2(38, 2), Vector2(30, 2), Vector2(39, 7)],
	[Vector2(24, 1), Vector2(31, 1), Vector2(45, 1), Vector2(37, 1)],
]
const GRAZING_LIGHTS: Array[Vector2] = [Vector2(37, 23), Vector2(44, 25)]
const AMBER := Color("#ffd16a")
## Over the shade of the night, see daylight.gd.
const LIGHTS_Z := 2
const PIXEL := ExplorationWorld.PIXEL

## Here something is in front of them, and hides the lights too.
var hides_lights: Array = []
var _is_young := false
var _row := 0
var _picture := 0
var _is_turned := false
var _lights := Node2D.new()


func _init() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_lights.z_index = LIGHTS_Z
	_lights.draw.connect(_draw_lights)
	add_child(_lights)


## `place` is where that is in the world.
func show_step(step: HerdWalk.Step, place: Vector2, is_young: bool, clock: WorldClock) -> void:
	visible = step.is_there
	if not visible:
		return
	position = place.snappedf(PIXEL)
	modulate.a = 1.0
	var picture := 0
	if step.is_walking:
		picture = WALK[int(clock.seconds * PICTURES_PER_SECOND + get_index()) % WALK.size()]
	elif step.is_grazing and not is_young and int(clock.seconds / 3.0 + get_index()) % 4 != 0:
		picture = GRAZING
	_show(is_young, step.facing, picture)


## They run and are out of sight after a moment.
func run(direction: Vector2, delta: float, seconds: float) -> void:
	position += direction * RUN_SPEED * delta
	modulate.a = 1.0 - seconds / RUN_SECONDS
	visible = seconds < RUN_SECONDS
	_show(_is_young, HerdWalk.facing_along(direction), WALK[int(seconds * 2.0 * PICTURES_PER_SECOND) % WALK.size()])


func _show(is_young: bool, facing: String, picture: int) -> void:
	var is_turned := facing == "left"
	var row := ROWS[facing]
	if [is_young, row, picture, is_turned] == [_is_young, _row, _picture, _is_turned]:
		return
	_is_young = is_young
	_row = row
	_picture = picture
	_is_turned = is_turned
	queue_redraw()
	_lights.queue_redraw()


func _side() -> int:
	return 32 if _is_young else 48


func _draw() -> void:
	var side := _side()
	var radii := Vector2i(7, 3) if _is_young else Vector2i(14 if _row == 2 else 11, 4)
	for row in VisibleCreature.shadow_rows(Vector2(0, -PIXEL), radii):
		draw_rect(row, VisibleCreature.SHADOW)
	# Their feet are one pixel above the lower edge of the picture.
	var place := Rect2(Vector2(-side / 2.0, 1 - side) * PIXEL, Vector2.ONE * side * PIXEL)
	if _is_turned:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(YOUNG if _is_young else GROWN, place, Rect2(_picture * side, _row * side, side, side))
	draw_set_transform(Vector2.ZERO)


func _draw_lights() -> void:
	if _is_young or hides_lights.any(func(area: Rect2) -> bool: return area.has_point(position)):
		return
	var bob := 1 if _picture in [1, 2] else 0
	for light: Vector2 in GRAZING_LIGHTS if _picture == GRAZING else LIGHTS[_row]:
		var at := (light + Vector2(-24, 1 - 48 + bob)) * PIXEL
		if _is_turned:
			at.x = -at.x - 2 * PIXEL
		_lights.draw_rect(Rect2(at - Vector2.ONE * PIXEL, Vector2.ONE * 4 * PIXEL), Color(AMBER, 0.22))
		_lights.draw_rect(Rect2(at, Vector2.ONE * 2 * PIXEL), AMBER)
