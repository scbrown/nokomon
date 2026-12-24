class_name CosmeticLayer
extends Control
## Draws worn cosmetics over a CreaturePortrait, following its idle frames and poses, or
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
## The pose of a creature whose picture is moved, or null.
var moved_picture: MovedPicture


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


## As AttachmentPoints.cosmetic_rects().
func rects() -> Array:
	if moved_picture != null:
		return _moved_rects()
	return AttachmentPoints.cosmetic_rects(
		texture_rect(), texture_size, creature_id, animation, frame, cosmetics, pixel
	)


## What it wears on the picture as it was drawn, taken along by the pose.
func _moved_rects() -> Array:
	var whole := texture_rect()
	var grain := whole.size.x / texture_size.x
	var picture := Rect2(whole.position + Vector2.ONE * moved_picture.margin * grain, moved_picture.size * grain)
	var placed := AttachmentPoints.cosmetic_rects(
		picture, moved_picture.size, creature_id, &"idle", 0, cosmetics, pixel
	)
	for entry: Array in placed:
		var place: Rect2 = entry[1]
		var middle := (place.get_center() - picture.position) / grain
		place.position += (moved_picture.moved(middle) - middle).round() * grain
		entry[1] = place
	return placed


func _draw() -> void:
	for placed: Array in rects():
		draw_texture_rect_region(AttachmentPoints.accessory_texture(placed[0]), placed[1], placed[2])
