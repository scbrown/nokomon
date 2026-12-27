class_name BattleHpBar
extends Control
## A bar of HP. It can show a value between two whole ones while it moves.

const HEIGHT := 10

var hp := 0.0:
	set(value):
		hp = value
		_show_fill()
var max_hp := 1:
	set(value):
		max_hp = value
		_show_fill()

var _fill: NinePatchRect
var _trough: NinePatchRect


func _init(rect: Rect2) -> void:
	position = rect.position
	size = rect.size
	mouse_filter = MOUSE_FILTER_IGNORE
	_trough = BattleArt.frame(self, "hp_trough", Rect2(Vector2.ZERO, size))
	_fill = BattleArt.frame(self, "hp_fill_high", Rect2(2, 2, 4, HEIGHT - 4), "hp_fill")
	_fill.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	_show_fill()


## Another place for the bar, as wide as `rect`.
func place(rect: Rect2) -> void:
	position = rect.position
	size = rect.size
	_trough.size = size
	_show_fill()


func _show_fill() -> void:
	var share := clampf(hp / max_hp, 0.0, 1.0)
	_fill.visible = share > 0.0
	_fill.texture = BattleArt.texture("hp_fill_" + ("high" if share > 0.5 else ("half" if share > 0.25 else "low")))
	# Whoever still stands has at least the narrowest piece left.
	_fill.size.x = maxf(4.0, roundf((size.x - 4.0) * share))
