extends SceneTree
## The grown forms: art size, idle frames, planted feet and attachment points.

## Grown form -> the creature it evolves from.
const GROWN := {
	"mossbarrow": "mossling",
	"kilnvole": "cindervole",
	"mirewarden": "brackenewt",
	"levinback": "sparchin",
	"ringram": "lambcap",
}
const SIZE := Vector2i(48, 48)

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for id: String in GROWN:
		var first := _image(id, 0)
		var second := _image(id, 1)
		if first == null or second == null:
			continue
		_expect(first.get_size() == SIZE and second.get_size() == SIZE, "%s is 48 x 48" % id)
		_expect(first.get_data() != second.get_data(), "%s idle frames differ" % id)
		_expect(_bottom(first) == _bottom(second), "%s keeps its feet planted" % id)
		var base := _image(GROWN[id], 0)
		_expect(_opaque(first) > 1.5 * _opaque(base), "%s is heavier than %s" % [id, GROWN[id]])
		for frame in 2:
			var image := first if frame == 0 else second
			_expect(not _has_empty_row(image), "%s frame %d has no gap across it" % [id, frame])
			for point_name: StringName in [&"head", &"neck"]:
				var at = AttachmentPoints.point(StringName(id), &"idle", frame, point_name)
				_expect(
					at != null and Rect2i(Vector2i.ZERO, SIZE).has_point(at)
					and image.get_pixelv(at).a > 0.0,
					"%s frame %d %s sits on the creature" % [id, frame, point_name]
				)
		_expect(
			AttachmentPoints.point(StringName(id), &"idle", 2, &"head") == null, "%s has two frames" % id
		)
	if failures == 0:
		print("Evolved creature tests passed.")
	quit(1 if failures else 0)


func _image(id: String, frame: int) -> Image:
	var path := "res://assets/gen/%s_idle_%d.png" % [id, frame]
	var image: Image = null
	if FileAccess.file_exists(path):
		image = Image.load_from_file(ProjectSettings.globalize_path(path))
	_expect(image != null, "%s exists" % path)
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
	return image


func _opaque(image: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			count += int(image.get_pixel(x, y).a > 0.0)
	return count


func _bottom(image: Image) -> int:
	return image.get_used_rect().end.y


func _has_empty_row(image: Image) -> bool:
	var used := image.get_used_rect()
	for y in range(used.position.y, used.end.y):
		if image.get_region(Rect2i(0, y, image.get_width(), 1)).is_invisible():
			return true
	return false


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
