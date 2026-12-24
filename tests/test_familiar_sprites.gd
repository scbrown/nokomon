extends SceneTree
## The familiar's two looks share poses and animation names, and only the glow is warm.

const PLAIN := "res://assets/gen/familiar/familiar_frames.tres"
const GLOW := "res://assets/gen/familiar/familiar_glow_frames.tres"
const DIRECTIONS := ["down", "up", "left", "right"]
const BEATS := {"idle": 1, "walk": 4, "rest": 1}

var failures := 0


func _initialize() -> void:
	var plain := load(PLAIN) as SpriteFrames
	var glow := load(GLOW) as SpriteFrames
	_expect(plain != null and glow != null, "both SpriteFrames load")
	if plain == null or glow == null:
		quit(1)
		return
	_expect(plain.get_animation_names() == glow.get_animation_names(), "the looks share animation names")
	var stands: Array[PackedByteArray] = []
	for direction: String in DIRECTIONS:
		for state: String in BEATS:
			var name := StringName(state + "_" + direction)
			_expect(plain.has_animation(name), "has " + name)
			_expect(plain.get_frame_count(name) == BEATS[state], "%s has %d beats" % [name, BEATS[state]])
			_expect(plain.get_animation_loop(name), "%s loops" % name)
			for index in plain.get_frame_count(name):
				_compare(_pose(plain, name, index), _pose(glow, name, index), Vector2i(24, 24), 8, "%s %d" % [name, index])
		var stand := _pose(plain, "idle_" + direction, 0).get_data()
		var first := _pose(plain, "walk_" + direction, 1).get_data()
		var second := _pose(plain, "walk_" + direction, 3).get_data()
		_expect(stand != first and stand != second and first != second, "two different steps " + direction)
		_expect(stand != _pose(plain, "rest_" + direction, 0).get_data(), "rest differs from standing " + direction)
		_expect(not stands.has(stand), "facing %s is its own drawing" % direction)
		stands.append(stand)
	_compare(
		(load("res://assets/gen/familiar_portrait.png") as Texture2D).get_image(),
		(load("res://assets/gen/familiar_portrait_glow.png") as Texture2D).get_image(),
		Vector2i(48, 48), 60, "portrait")
	if failures == 0:
		print("Familiar sprite tests passed.")
	quit(failures)


func _pose(frames: SpriteFrames, animation: StringName, index: int) -> Image:
	return frames.get_frame_texture(animation, index).get_image()


func _compare(plain: Image, glow: Image, size: Vector2i, least_lit: int, label: String) -> void:
	_expect(plain.get_size() == size and glow.get_size() == size, "%s is %s" % [label, size])
	_expect(_lit(plain) == 0, "%s is not lit before the lesson" % label)
	_expect(_lit(glow) >= least_lit, "%s is clearly lit after it" % label)
	var same_body := true
	for y in size.y:
		for x in size.x:
			if plain.get_pixel(x, y).a > 0.0 and glow.get_pixel(x, y).a == 0.0:
				same_body = false
	_expect(same_body, "%s keeps its body when it glows" % label)


## Pixels of bright, saturated yellow.
func _lit(image: Image) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if color.a > 0.0 and color.v > 0.9 and color.s > 0.5:
				count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
