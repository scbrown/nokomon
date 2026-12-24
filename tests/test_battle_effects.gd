extends SceneTree
## Every affinity, status and battle event has its effect: four frames that move,
## stay readable over light and dark creatures, and differ without color.

const FOLDER := "res://assets/gen/effects/"
const EVENTS: Array[String] = ["heal", "guard", "stat_up", "stat_down", "faint", "befriended"]
const FRAME := Vector2i(32, 32)
const FRAMES := 4
## How well a hit works, how a creature lands and the tag that calls it. These have
## frames of their own size.
const WEIGHT: Dictionary[String, Vector2i] = {
	"hit_strong": Vector2i(48, 48), "hit_weak": Vector2i(32, 32),
	"landing": Vector2i(48, 16), "name_tag": Vector2i(12, 12),
}
## Of 4096 pixels, how many must differ in lightness between two effects.
const MIN_DIFFERENCE := 600
## Between one frame and the next, of 1024.
const MIN_MOVEMENT := 60

var failures := 0
var steps: Dictionary[String, PackedInt32Array] = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var allowed := {}
	var swatches := (load("res://assets/gen/battle_ui_swatches.png") as Texture2D).get_image()
	for x in swatches.get_width():
		allowed[swatches.get_pixel(x, 0).to_html()] = true
	for id in _expected():
		_check(id, allowed)
	var ids := steps.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var difference := _difference(steps[ids[i]], steps[ids[j]])
			_expect(difference >= MIN_DIFFERENCE, "%s and %s differ without color (%d)" % [ids[i], ids[j], difference])
	for id in WEIGHT:
		_check_weight(id, WEIGHT[id], allowed)
	if failures == 0:
		print("Battle effect tests passed.")
	quit(failures)


## Read from the content, so a new affinity or status without an effect fails here.
func _expected() -> Array[String]:
	var result := EVENTS.duplicate()
	for file in ResourceLoader.list_directory("res://src/data/affinities"):
		result.append("affinity_" + file.get_basename().to_lower())
	for file in ResourceLoader.list_directory("res://src/data/statuses"):
		result.append("status_" + file.get_basename())
	_expect(result.size() == 26, "14 affinities, 6 statuses and 6 events (%d)" % result.size())
	return result


func _check(id: String, allowed: Dictionary) -> void:
	var path := FOLDER + id + ".png"
	if not ResourceLoader.exists(path):
		_expect(false, "%s exists" % path)
		return
	var strip := (load(path) as Texture2D).get_image()
	_expect(strip.get_size() == Vector2i(FRAME.x * FRAMES, FRAME.y), "%s has four frames" % id)
	var before := PackedInt32Array()
	for i in FRAMES:
		var frame := strip.get_region(Rect2i(Vector2i(i * FRAME.x, 0), FRAME))
		var name := "%s frame %d" % [id, i]
		_check_readable(frame, name, allowed)
		var now := _lightness_steps(frame)
		if i > 0:
			_expect(_difference(before, now) >= MIN_MOVEMENT, "%s moves" % name)
		before = now
	steps[id] = _lightness_steps(strip)


func _check_weight(id: String, size: Vector2i, allowed: Dictionary) -> void:
	var strip := (load(FOLDER + id + ".png") as Texture2D).get_image()
	_expect(strip.get_size() == Vector2i(size.x * FRAMES, size.y), "%s has four frames" % id)
	var frames: Array[PackedInt32Array] = []
	for i in FRAMES:
		var frame := strip.get_region(Rect2i(Vector2i(i * size.x, 0), size))
		_check_palette(frame, "%s frame %d" % [id, i], allowed)
		frames.append(_lightness_steps(frame))
		_expect(i == 0 or _difference(frames[i - 1], frames[i]) >= 12, "%s frame %d moves" % [id, i])


## Only colors of the battle interface, with a dark outline all around.
func _check_palette(frame: Image, name: String, allowed: Dictionary) -> void:
	var strays := 0
	var bare := 0
	var whole := Rect2i(Vector2i.ZERO, frame.get_size())
	for y in frame.get_height():
		for x in frame.get_width():
			var color := frame.get_pixel(x, y)
			if color.a == 0.0:
				continue
			strays += int(color.a < 1.0 or not allowed.has(color.to_html()))
			if color.get_luminance() < 0.2:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := Vector2i(x, y) + step
				bare += int(not whole.has_point(next) or frame.get_pixelv(next).a == 0.0)
	_expect(strays == 0, "%s uses only the battle palette (%d stray pixels)" % [name, strays])
	_expect(bare == 0, "%s has a dark outline all around (%d open edges)" % [name, bare])


## A light body shows over dark creatures and its dark outline over light ones.
func _check_readable(frame: Image, name: String, allowed: Dictionary) -> void:
	var light := 0
	var dark := 0
	var strays := 0
	var bare := 0
	for y in FRAME.y:
		for x in FRAME.x:
			var color := frame.get_pixel(x, y)
			if color.a == 0.0:
				continue
			strays += int(color.a < 1.0 or not allowed.has(color.to_html()))
			if color.get_luminance() < 0.2:
				dark += 1
				continue
			light += int(color.get_luminance() > 0.55)
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := Vector2i(x, y) + step
				if not Rect2i(Vector2i.ZERO, FRAME).has_point(next) or frame.get_pixelv(next).a == 0.0:
					bare += 1
	_expect(strays == 0, "%s uses only the battle palette (%d stray pixels)" % [name, strays])
	_expect(light >= 16 and dark >= 16, "%s has light and dark parts (%d, %d)" % [name, light, dark])
	_expect(bare == 0, "%s has a dark outline all around (%d open edges)" % [name, bare])


## 0 is clear; 1 to 4 run from dark to light.
func _lightness_steps(image: Image) -> PackedInt32Array:
	var result := PackedInt32Array()
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			result.append(0 if color.a == 0.0 else 1 + mini(3, int(color.get_luminance() * 4.0)))
	return result


func _difference(a: PackedInt32Array, b: PackedInt32Array) -> int:
	var count := 0
	for i in a.size():
		count += int(a[i] != b[i])
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
