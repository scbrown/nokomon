class_name CosmeticLayer
extends Control
## Draws worn cosmetics over a CreaturePortrait, following its idle frames, or
## over a picture of the familiar.

var creature_id: StringName
var animation := &"idle"
var cosmetics: Dictionary = {}
var frame := 0
var texture_size := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The rectangle the portrait draws its texture into (keep aspect, centered).
func texture_rect() -> Rect2:
	if texture_size.x <= 0 or texture_size.y <= 0:
		return Rect2()
	var scale := minf(size.x / texture_size.x, size.y / texture_size.y)
	var drawn := texture_size * scale
	return Rect2((size - drawn) * 0.5, drawn)


func rects() -> Array:
	return AttachmentPoints.cosmetic_rects(
		texture_rect(), texture_size, creature_id, animation, frame, cosmetics
	)


func _draw() -> void:
	AttachmentPoints.draw_cosmetics(
		self, texture_rect(), texture_size, creature_id, animation, frame, cosmetics
	)
