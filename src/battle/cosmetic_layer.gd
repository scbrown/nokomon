class_name CosmeticLayer
extends Control
## Draws worn cosmetics over a CreaturePortrait, following its idle frames, or
## over a picture of the familiar.

var creature_id: StringName
var animation := &"idle"
var cosmetics: Dictionary = {}
var frame := 0
var texture_size := Vector2.ZERO
## The part of the creature's texture that the portrait shows; empty for all of it.
var shown := Rect2()
## The size of a cosmetic's pixel here, or 0 for that of the creature.
var pixel := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## The rectangle the portrait draws its texture into (keep aspect, centered). When only
## a part is shown, the whole texture would be larger than the portrait.
func texture_rect() -> Rect2:
	if texture_size.x <= 0 or texture_size.y <= 0:
		return Rect2()
	var part := shown if shown.has_area() else Rect2(Vector2.ZERO, texture_size)
	var scale := minf(size.x / part.size.x, size.y / part.size.y)
	return Rect2((size - part.size * scale) * 0.5 - part.position * scale, texture_size * scale)


func rects() -> Array:
	return AttachmentPoints.cosmetic_rects(
		texture_rect(), texture_size, creature_id, animation, frame, cosmetics, pixel
	)


func _draw() -> void:
	AttachmentPoints.draw_cosmetics(
		self, texture_rect(), texture_size, creature_id, animation, frame, cosmetics, Vector2.ZERO, 0.0, pixel
	)
