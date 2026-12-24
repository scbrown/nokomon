class_name SoaringBirds
extends Node2D
## An old Galewit and two of its young, which nobody battles and nobody befriends. They sit,
## look around, and let the wind lift them. Whoever has them says when.

const PIXEL := ExplorationWorld.PIXEL
## Over whatever stands on the ground below them.
const AIR_Z := 2
const FLAP_SECONDS := 0.28
const LOOK_SECONDS := 1.7
const OLD := 0
## How far out over the slope they come and how high, in source pixels.
const OUT: Array[Vector2] = [Vector2(-58, -12), Vector2(-34, -8), Vector2(-42, -4)]
const HIGH: Array[float] = [34.0, 15.0, 20.0]
## One after the other, as a part of the whole flight.
const LATER := 0.08
const LEAVE_SPEED := 250.0
const LEAVE_HIGH := 60.0

## Where each of them sits, the old one first, in the world.
var homes: Array[Vector2] = []
## They sit on something that is drawn in front of the ground.
var is_raised := false
var _birds: Array[Sprite2D] = []
var _shadows: Array[Node2D] = []
var _seconds := 0.0
var _left := -1.0


func _init(places: Array[Vector2]) -> void:
	homes = places
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	for index in homes.size():
		var shadow := Node2D.new()
		shadow.add_to_group(WorldArt.SHADOWS)
		var radii := Vector2i(8, 3) if index == OLD else Vector2i(5, 2)
		shadow.draw.connect(func() -> void:
			for row in VisibleCreature.shadow_rows(Vector2(0, -1), radii):
				shadow.draw_rect(row, VisibleCreature.SHADOW)
		)
		add_child(shadow)
		_shadows.append(shadow)
		_birds.append(WorldArt.stand(self, _picture(index, false, 0), homes[index]))
	sit(0.0)


## They sit and look around.
func sit(delta: float) -> void:
	_seconds += delta
	for index in _birds.size():
		var looks := int(_seconds / LOOK_SECONDS + index * 0.6) % 2
		_show(index, homes[index], 0.0, _picture(index, false, looks), false)


## All of them on one gust; `way` goes from 0 to 1.
func soar(way: float, delta: float) -> void:
	_seconds += delta
	for index in _birds.size():
		var own := clampf((way - index * LATER) / (1.0 - 2 * LATER), 0.0, 1.0)
		if own <= 0.0 or own >= 1.0:
			_show(index, homes[index], 0.0, _picture(index, false, 0), false)
			continue
		var place := homes[index] + OUT[index] * PIXEL * sin(PI * own)
		_show(index, place, HIGH[index] * sin(PI * pow(own, 0.7)), _picture(index, true, _flap()), own > 0.5)


## Away to the right, out of sight. True once they are gone.
func leave(delta: float) -> bool:
	_seconds += delta
	_left = maxf(_left, 0.0) + delta
	for index in _birds.size():
		var out := maxf(0.0, _left - index * 0.35)
		var up := minf(LEAVE_HIGH, out * 38.0)
		_show(index, homes[index] + Vector2(LEAVE_SPEED * out * minf(1.0, out), 0), up, _picture(index, out > 0.0, _flap()), true)
	return _left > 4.5


func _flap() -> int:
	return int(_seconds / FLAP_SECONDS) % 2


func _show(index: int, place: Vector2, high: float, picture: Texture2D, faces_right: bool) -> void:
	var bird := _birds[index]
	var is_up := high > 0.0
	bird.texture = picture
	bird.flip_h = faces_right
	bird.position = place.round()
	bird.offset = Vector2(-picture.get_width() / 2, -picture.get_height() + (3 if not is_up and index == OLD else 0) - roundf(high))
	bird.z_index = AIR_Z if is_up or is_raised else 0
	_shadows[index].position = bird.position - Vector2(0, 1)
	_shadows[index].z_index = 1 if is_raised or is_up else 0


static func _picture(index: int, is_up: bool, frame: int) -> Texture2D:
	if index == OLD:
		return WorldArt.generated(("galewit_soar_%d" if is_up else "galewit_idle_%d") % frame)
	return WorldArt.generated("galewit_chick_soar" if is_up else "galewit_chick_%d" % frame)
