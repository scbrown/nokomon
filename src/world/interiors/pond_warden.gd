class_name PondWarden
extends Node2D
## The old Mirewarden of the ice pond. Of somebody who lies in deep water only what is above
## it can be seen: the reeds on its head, then its eyes, then a head wide enough to stand on.

const PIXEL := ExplorationWorld.PIXEL
const SPECIES := &"mirewarden"
## So many rows of its picture are over the water.
const HIDDEN := 0.0
const REEDS := 13.0
const EYES := 21.0
const HEAD := 27.0
## The middle of its head in the picture, and the row on which somebody stands there.
const MIDDLE := 16
const TOP := 14.0
const RISE_SPEED := 14.0
const RIPPLE_SECONDS := 0.5
const RIPPLE := Color("#5f9fb0")
const RIPPLE_LIGHT := Color("#cfe6dc")
const WET := Color("#1d4459")

## Where the water touches it, in source pixels from the pond's corner.
var place := Vector2.ZERO
## How much of it shows, and how much of it is about to.
var out := REEDS
var goal := REEDS
var faces_right := false
## Whoever stands on its head, or null.
var rider: Texture2D:
	set(value):
		rider = value
		_rider_feet = 0 if value == null else value.get_image().get_used_rect().end.y
var _rider_feet := 0
var _picture: Texture2D
var _seconds := 0.0
var _shown := []


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2.ONE * PIXEL
	_picture = ContentCatalog.creature(SPECIES).battle_texture


## Rises or sinks a little.
func pass_time(delta: float) -> void:
	out = move_toward(out, goal, RISE_SPEED * delta)
	_seconds += delta
	# The world sorts it by the place where somebody could stand, so they are in front of it.
	position = PondInside.at(Vector2(place.x, place.y - roundf(out) + TOP - 4.0)).round()
	var looks := [roundf(out), faces_right, rider, int(_seconds / RIPPLE_SECONDS) % 2]
	if looks != _shown:
		_shown = looks
		queue_redraw()


## Where the feet of a rider are, in the world.
func top() -> Vector2:
	return PondInside.at(Vector2(place.x, place.y - roundf(out) + TOP))


func _draw() -> void:
	var rows := roundi(out)
	if rows <= 0:
		return
	var upper := 4.0 - TOP
	var line := upper + rows
	var half := 11 if rows <= REEDS else 17
	draw_rect(Rect2(-half, line - 1, half * 2, 3), WET)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1 if faces_right else 1, 1))
	draw_texture_rect_region(_picture, Rect2(-MIDDLE, upper, _picture.get_width(), rows), Rect2(0, 0, _picture.get_width(), rows))
	draw_set_transform(Vector2.ZERO)
	var wide := half + 2 * int(_shown[3])
	draw_rect(Rect2(-wide, line, wide * 2, 1), RIPPLE)
	draw_rect(Rect2(-wide + 2, line, 4, 1), RIPPLE_LIGHT)
	draw_rect(Rect2(wide - 7, line, 3, 1), RIPPLE_LIGHT)
	draw_rect(Rect2(2 - wide / 2, line + 2, wide / 2, 1), RIPPLE)
	if rider != null:
		draw_texture(rider, Vector2(-rider.get_width() / 2, 4 - _rider_feet))
