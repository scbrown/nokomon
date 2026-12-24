class_name SpiritShape
extends Node2D
## Draws somebody who once was, with their feet at its position: a little see-through, over
## the shade of the night, and with light around their feet instead of a shadow. They come
## and go slowly, and nobody can bump into them.

## They begin to be seen, and they go away again.
signal came
signal went

const PIXEL := ExplorationWorld.PIXEL
## Over the shade of the night, see daylight.gd.
const LIGHT_Z := 2
## How clearly they can be seen by day and at night, and how fast they come and go.
const CLEAREST := 0.84
const FADE_SPEED := 0.9
const GLOW := Color("#dce7bd")
const RIPPLE := Color("#a4d6ad")

var is_wanted := false:
	set(value):
		if value == is_wanted:
			return
		is_wanted = value
		if value:
			came.emit()
		elif clearness > 0.0:
			went.emit()
## From nobody at all to as clear as they get.
var clearness := 0.0
var _sheet: Texture2D
var _cell := Vector2i.ZERO
var _picture := Vector2i.ZERO
var _is_turned := false
## So many rows of the picture are under water.
var _sunk := 0
var _glow := Vector2i(12, 4)


## `cell` is the size of one picture of the sheet. All of them look to the right.
func _init(sheet: Texture2D, cell: Vector2i, glow: Vector2i) -> void:
	_sheet = sheet
	_cell = cell
	_glow = glow
	z_index = LIGHT_Z
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()


func pass_time(delta: float) -> void:
	show_as_clear(move_toward(clearness, 1.0 if is_wanted else 0.0, FADE_SPEED * delta))


func show_as_clear(value: float) -> void:
	clearness = value
	modulate.a = snappedf(clearness, 0.05) * CLEAREST
	visible = modulate.a > 0.0


func show_picture(column: int, row := 0, is_turned := false, sunk := 0) -> void:
	if [Vector2i(column, row), is_turned, sunk] == [_picture, _is_turned, _sunk]:
		return
	_picture = Vector2i(column, row)
	_is_turned = is_turned
	_sunk = sunk
	queue_redraw()


func _draw() -> void:
	if _sunk == 0:
		for row in VisibleCreature.shadow_rows(Vector2(0, -PIXEL), _glow):
			draw_rect(row, Color(GLOW, 0.16))
		for row in VisibleCreature.shadow_rows(Vector2(0, -PIXEL), _glow - Vector2i(4, 1)):
			draw_rect(row, Color(GLOW, 0.14))
	var size := Vector2i(_cell.x, _cell.y - _sunk)
	if _is_turned:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	# Their feet are one pixel above the lower edge of the picture.
	var corner := Vector2(-_cell.x / 2.0, (0 if _sunk > 0 else 1) - size.y) * PIXEL
	draw_texture_rect_region(_sheet, Rect2(corner, size * PIXEL), Rect2(_picture * _cell, size))
	draw_set_transform(Vector2.ZERO)
	if _sunk > 0:
		draw_rect(Rect2(-9 * PIXEL, 0, 18 * PIXEL, PIXEL), RIPPLE)
		draw_rect(Rect2(-5 * PIXEL, 2 * PIXEL, 8 * PIXEL, PIXEL), RIPPLE)
