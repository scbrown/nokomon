extends SceneTree
## The battle interface art is complete and usable: every icon exists and can be
## told apart without color, and every frame stretches cleanly.

const FOLDER := "res://assets/gen/battle/"
const AFFINITIES: Array[String] = [
	"fire", "water", "earth", "air", "plant", "ice", "ghost",
	"mystic", "poison", "bug", "beast", "electric", "fungus", "dragon",
]
const STATUSES: Array[String] = ["scorched", "poisoned", "soaked", "rooted", "dazed", "drowsy"]
const INTENTS: Array[String] = ["strike", "guard", "hinder", "recover", "switch"]
const COMMANDS: Array[String] = ["techniques", "instinct", "switch", "withdraw"]
## Nine-patch margins: left, top, right, bottom.
const BUTTON_MARGINS := [10, 10, 26, 28]
const FRAMES := {
	"card_opponent": [10, 10, 26, 28],
	"card_player": [10, 10, 30, 36],
	"status_tag": [6, 6, 6, 6],
	"hp_trough": [4, 4, 4, 4],
}
## Of 256 pixels, how many must differ in lightness between any two icons.
const MIN_ICON_DIFFERENCE := 48

var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_icons()
	_test_frames()
	for place: String in ["forest", "hollow", "town", "farms"]:
		_test_backdrop("backdrop_" + place)
	_test_colors()
	if failures == 0:
		print("Battle interface art tests passed.")
	quit(failures)


func _test_icons() -> void:
	var icons := {}
	for id in AFFINITIES:
		icons["affinity_" + id] = null
	for id in STATUSES:
		icons["status_" + id] = null
	for id in INTENTS:
		icons["intent_" + id] = null
	for id: String in icons:
		var image := _image(id)
		_expect(image.get_size() == Vector2i(16, 16), "%s is 16 x 16" % id)
		_expect(_is_outlined(image), "%s has a dark outline all around" % id)
		icons[id] = _lightness_steps(image)
	var ids := icons.keys()
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			var difference := _difference(icons[ids[i]], icons[ids[j]])
			_expect(
				difference >= MIN_ICON_DIFFERENCE,
				"%s and %s differ without color (%d pixels)" % [ids[i], ids[j], difference]
			)


func _test_frames() -> void:
	for id: String in FRAMES:
		_expect_stretches(id, FRAMES[id])
	for command in COMMANDS:
		_expect(_image("command_" + command).get_size() == Vector2i(24, 24), "%s emblem" % command)
		var states: Array[PackedInt32Array] = []
		for suffix: String in ["", "_focus", "_disabled"]:
			var id := "button_" + command + suffix
			_expect_stretches(id, BUTTON_MARGINS)
			states.append(_lightness_steps(_image(id)))
		_expect(_difference(states[0], states[1]) > 48, "%s focus shows without color" % command)
		_expect(_difference(states[1], states[2]) > 48, "%s disabled shows without color" % command)


func _test_backdrop(id: String) -> void:
	var image := _image(id)
	_expect(image.get_size() == Vector2i(640, 360), "%s fills a 640 x 360 view" % id)
	_expect(image.detect_alpha() == Image.ALPHA_NONE, "%s has no holes" % id)


func _test_colors() -> void:
	var allowed := {}
	var swatches := (load("res://assets/gen/battle_ui_swatches.png") as Texture2D).get_image()
	for x in swatches.get_width():
		allowed[swatches.get_pixel(x, 0).to_html()] = true
	for file in ResourceLoader.list_directory(FOLDER):
		var image := _image(file.get_basename())
		var strays := 0
		for y in image.get_height():
			for x in image.get_width():
				var color := image.get_pixel(x, y)
				if color.a > 0.0 and not allowed.has(color.to_html()):
					strays += 1
		_expect(strays == 0, "%s uses only the battle palette (%d stray pixels)" % [file, strays])


## Every column and every row between the margins must be the same, or the frame
## smears when it is stretched.
func _expect_stretches(id: String, margins: Array) -> void:
	var image := _image(id)
	var size := image.get_size()
	var middle_x := range(margins[0], size.x - margins[2])
	var middle_y := range(margins[1], size.y - margins[3])
	_expect(not middle_x.is_empty() and not middle_y.is_empty(), "%s has a middle" % id)
	var clean := true
	for x: int in middle_x:
		for y in size.y:
			clean = clean and image.get_pixel(x, y) == image.get_pixel(margins[0], y)
	for y: int in middle_y:
		for x in size.x:
			clean = clean and image.get_pixel(x, y) == image.get_pixel(x, margins[1])
	_expect(clean, "%s stretches without smearing" % id)


func _image(id: String) -> Image:
	var path := FOLDER + id + ".png"
	if not ResourceLoader.exists(path):
		_expect(false, "%s exists" % path)
		return Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
	return (load(path) as Texture2D).get_image()


## 0 is clear; 1 to 4 run from dark to light.
func _lightness_steps(image: Image) -> PackedInt32Array:
	var steps := PackedInt32Array()
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			steps.append(0 if color.a == 0.0 else 1 + mini(3, int(color.get_luminance() * 4.0)))
	return steps


func _difference(a: PackedInt32Array, b: PackedInt32Array) -> int:
	if a.size() != b.size():
		return 0
	var count := 0
	for i in a.size():
		if a[i] != b[i]:
			count += 1
	return count


func _is_outlined(image: Image) -> bool:
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a == 0.0 or color.get_luminance() < 0.2:
				continue
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next := Vector2i(x, y) + step
				if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(next):
					return false
				if image.get_pixelv(next).a == 0.0:
					return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
