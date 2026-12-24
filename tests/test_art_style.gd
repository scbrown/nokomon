extends SceneTree
## One hand drew it all: whoever lives in the world has the same dark outline
## without a gap.

## The outline color of everything that lives or grows.
const INK := Color("#172422")
const GEN := "res://assets/gen/%s.png"
const PEOPLE: Array[String] = ["corin", "doctor", "mill_keeper", "elder", "porter", "child"]
## The least part of the edge that is ink. Lights and glowing cracks may touch it.
const INKED := 0.9

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_frames("player", load("res://assets/gen/player/player_frames.tres"))
	for id in PEOPLE:
		_check_frames(id, load("res://assets/people/%s_frames.tres" % id))
	if failures == 0:
		print("Art style tests passed.")
	quit(failures)


func _check_frames(id: String, frames: SpriteFrames) -> void:
	for animation in frames.get_animation_names():
		for index in frames.get_frame_count(animation):
			_check_outline(frames.get_frame_texture(animation, index).get_image(), "%s %s %d" % [id, animation, index])


func _check_outline(image: Image, label: String) -> void:
	var edge := 0
	var inked := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).a > 0.0 and _is_edge(image, x, y):
				edge += 1
				inked += int(image.get_pixel(x, y).is_equal_approx(INK))
	_expect(edge > 0 and inked >= INKED * edge, "%s: %d of %d edge pixels are ink" % [label, inked, edge])


static func _is_edge(image: Image, x: int, y: int) -> bool:
	for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside := Vector2i(x, y) + step
		if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(beside) or image.get_pixelv(beside).a == 0.0:
			return true
	return false


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
