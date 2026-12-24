class_name PictureRoom
extends Control
## Pictures one on the other in the middle of the free room, as large as the first of
## them can be there. All have the same whole pixels, and never less than the
## interface around them.

## Units for a source pixel come in steps of this when they are more, because on a phone
## two units are one screen pixel.
const STEP := 2


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(fit)


## Units of the interface for one source pixel of a picture in this room.
static func grain_in(room: Vector2, drawn: Vector2) -> int:
	return maxi(floori(minf(room.x / drawn.x, room.y / drawn.y) / STEP) * STEP, InventoryScreen.PIXEL)


## After a picture has changed.
func fit() -> void:
	var grain := grain_in(size, (get_child(0) as TextureRect).texture.get_size())
	for picture: TextureRect in get_children():
		if picture.texture == null:
			continue
		picture.size = picture.texture.get_size() * grain
		picture.position = ((size - picture.size) / 2.0 / STEP).floor() * STEP
