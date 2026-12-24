extends Control
## One statistic from level 1 to 20: this creature as a bright line, all others as thin
## ones behind it. Pointing at a level shows it, here and in the table below.

signal level_pointed_at(level: int)

const LAST_LEVEL := 20
const OWN := Color("#f0c86d")
const OTHERS := Color("#6f7f74")
const GRID := Color("#33423c")
const SURFACE := Color("#172422")
## Room for the numbers at the left and right and the levels below.
const LEFT := 36.0
const RIGHT := 36.0
const TOP := 8.0
const BOTTOM := 24.0

var level := 1:
	set(value):
		level = value
		queue_redraw()

## The values from level 1 on, for each creature.
var _own: Array[int] = []
var _others: Array = []
var _least := 0
var _most := 1


func _init(own: Array[int], others: Array) -> void:
	_own = own
	_others = others
	custom_minimum_size.y = 150
	size_flags_horizontal = SIZE_EXPAND_FILL
	var all := own.duplicate()
	for values: Array in others:
		all.append_array(values)
	_least = floori(all.min() / 10.0) * 10
	_most = ceili(all.max() / 10.0) * 10


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var part: float = (event.position.x - LEFT) / (size.x - LEFT - RIGHT)
		level_pointed_at.emit(clampi(roundi(part * (LAST_LEVEL - 1)) + 1, 1, LAST_LEVEL))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SURFACE)
	var font := get_theme_font("font", "SmallLabel")
	var letters := get_theme_font_size("font_size", "SmallLabel")
	var pale := get_theme_color("font_color", "Label")
	for value: int in [_least, (_least + _most) / 2, _most]:
		var y := _at(1, value).y
		draw_rect(Rect2(LEFT, y, size.x - LEFT - RIGHT, 1), GRID)
		draw_string(font, Vector2(4, y + 6), str(value), HORIZONTAL_ALIGNMENT_LEFT, -1, letters, pale)
	for shown: int in [1, 10, LAST_LEVEL]:
		draw_string(font, Vector2(_at(shown, _least).x - 8, size.y - 4), str(shown), HORIZONTAL_ALIGNMENT_LEFT, -1, letters, pale)
	for values: Array in _others:
		_draw_line(values, OTHERS, 2.0)
	_draw_line(_own, SURFACE, 6.0)
	_draw_line(_own, OWN, 3.0)
	var pointed := _at(level, _own[level - 1])
	draw_rect(Rect2(pointed.x, TOP, 1, size.y - TOP - BOTTOM), pale)
	draw_rect(Rect2(pointed - Vector2(6, 6), Vector2(12, 12)), SURFACE)
	draw_rect(Rect2(pointed - Vector2(4, 4), Vector2(8, 8)), OWN)
	draw_string(font, _at(LAST_LEVEL, _own[-1]) + Vector2(8, 6), str(_own[-1]), HORIZONTAL_ALIGNMENT_LEFT, -1, letters, pale)


func _draw_line(values: Array, color: Color, width: float) -> void:
	var line: PackedVector2Array = []
	for index in values.size():
		line.append(_at(index + 1, values[index]))
	draw_polyline(line, color, width)


func _at(at_level: int, value: int) -> Vector2:
	return Vector2(
		LEFT + (size.x - LEFT - RIGHT) * (at_level - 1) / (LAST_LEVEL - 1),
		size.y - BOTTOM - (size.y - TOP - BOTTOM) * (value - _least) / (_most - _least)
	).round()
