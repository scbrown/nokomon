extends SceneTree
## The familiar's looks share poses and animation names. Only the glow is lit,
## only digging leaves earth on its paws, only tracks turn its snout green and only deep water
## its tail blue; none hides another.

const PLAIN := "res://assets/gen/familiar/familiar_frames.tres"
const GLOW := "res://assets/gen/familiar/familiar_glow_frames.tres"
const DIRECTIONS := ["down", "up", "left", "right"]
const BEATS := {"idle": 1, "walk": 4, "rest": 1, "dig": 2}
## The color of earth on its paws.
const EARTH := Color("#926741")
## And of deep water on its tail.
const DEEP := Color("#1d4459")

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
	_check_digging(plain, glow)
	_check_tracking()
	_check_swimming()
	if failures == 0:
		print("Familiar sprite tests passed.")
	quit(failures)


func _check_digging(plain: SpriteFrames, glow: SpriteFrames) -> void:
	_expect(plain.has_animation(&"peek_down"), "it looks out of a hole")
	for look: Array in [[plain, "_burrow"], [glow, "_glow_burrow"]]:
		var before: SpriteFrames = look[0]
		var after: SpriteFrames = load("res://assets/gen/familiar/familiar%s_frames.tres" % look[1])
		_expect(before.get_animation_names() == after.get_animation_names(), "%s has every animation" % look[1])
		for name in before.get_animation_names():
			for index in before.get_frame_count(name):
				var clean := _pose(before, name, index)
				var earthy := _pose(after, name, index)
				var label := "%s %s %d" % [look[1], name, index]
				# Curled up with its back to the player, it hides its paws, and so does the water.
				var has_paws := name != &"rest_up" and not name.begins_with("swim_")
				_expect(_count(clean, EARTH) == 0 and (_count(earthy, EARTH) > 0) == has_paws, label + " has earth on its paws")
				_expect(_lit(clean) == _lit(earthy), label + " keeps its light")
				_expect(_same_shape(clean, earthy), label + " keeps its shape")
	for direction: String in DIRECTIONS:
		var name := StringName("dig_" + direction)
		_expect(_pose(plain, name, 0).get_data() != _pose(plain, name, 1).get_data(), "its paws move, digging " + direction)
	for glows: String in ["", "_glow"]:
		var clean: Image = load("res://assets/gen/familiar_portrait%s.png" % glows).get_image()
		var earthy: Image = load("res://assets/gen/familiar_portrait%s_burrow.png" % glows).get_image()
		_expect(clean.get_data() != earthy.get_data() and _same_shape(clean, earthy), "earth on the nose of the portrait" + glows)
		_expect(_lit(clean) == _lit(earthy), "and the same light" + glows)


## A green snout beside everything it has learned before, and its nose on the ground.
func _check_tracking() -> void:
	for look: String in ["", "_glow", "_burrow", "_glow_burrow"]:
		var before: SpriteFrames = load("res://assets/gen/familiar/familiar%s_frames.tres" % look)
		var after: SpriteFrames = load("res://assets/gen/familiar/familiar%s_track_frames.tres" % look)
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_track has every animation" % look)
		for name in before.get_animation_names():
			for index in before.get_frame_count(name):
				var clean := _pose(before, name, index)
				var mossy := _pose(after, name, index)
				var label := "%s_track %s %d" % [look, name, index]
				_expect(_lit(clean) == _lit(mossy) and _count(clean, EARTH) == _count(mossy, EARTH), label + " keeps its light and its paws")
				_expect(_same_shape(clean, mossy), label + " keeps its shape")
		_expect(_pose(before, &"idle_down", 0).get_data() != _pose(after, &"idle_down", 0).get_data(), "the moss shows on " + look)
		for direction: String in DIRECTIONS:
			var name := StringName("sniff_" + direction)
			var pose := _pose(after, name, 0)
			_expect(pose.get_data() != _pose(after, name, 1).get_data(), "it moves, sniffing " + direction)
			_expect(pose.get_used_rect().position.y > _pose(after, "idle_" + direction, 0).get_used_rect().position.y, "it is lower, sniffing " + direction)
		var clean: Image = load("res://assets/gen/familiar_portrait%s.png" % look).get_image()
		var mossy: Image = load("res://assets/gen/familiar_portrait%s_track.png" % look).get_image()
		_expect(clean.get_data() != mossy.get_data() and _same_shape(clean, mossy), "moss on the snout of the portrait" + look)


## A blue tail beside everything it has learned before, and only its head above the water.
func _check_swimming() -> void:
	for look in Familiar.looks():
		_expect(ResourceLoader.exists(Familiar.FRAMES_PATH % look) and ResourceLoader.exists(Familiar.PORTRAIT_PATH % look), "there is a picture for '%s'" % look)
		if look.ends_with("_swim"):
			continue
		var before := Familiar.FRAMES[look]
		var after := Familiar.FRAMES[look + "_swim"]
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_swim has every animation" % look)
		for name in before.get_animation_names():
			for index in before.get_frame_count(name):
				var dry := _pose(before, name, index)
				var wet := _pose(after, name, index)
				var label := "%s_swim %s %d" % [look, name, index]
				_expect(_lit(dry) == _lit(wet) and _count(dry, EARTH) == _count(wet, EARTH), label + " keeps its light and its paws")
				_expect(_same_shape(dry, wet), label + " keeps its shape")
		for direction: String in DIRECTIONS:
			var stand := _pose(after, "idle_" + direction, 0)
			_expect(_count(_pose(before, "idle_" + direction, 0), DEEP) == 0 and _count(stand, DEEP) > 0, "the blue tail shows on '%s', facing %s" % [look, direction])
			var swimming := _pose(before, "swim_" + direction, 0)
			_expect(swimming.get_data() != _pose(before, "swim_" + direction, 1).get_data(), "it moves, swimming " + direction)
			_expect(swimming.get_used_rect().size.y < stand.get_used_rect().size.y, "a part of it is under water, swimming " + direction)
		var dry: Image = Familiar.PORTRAITS[look].get_image()
		var wet: Image = Familiar.PORTRAITS[look + "_swim"].get_image()
		_expect(_count(wet, DEEP) > 0 and _count(dry, DEEP) == 0 and _same_shape(dry, wet), "a blue tail in the portrait" + look)


func _same_shape(one: Image, other: Image) -> bool:
	for y in one.get_height():
		for x in one.get_width():
			if (one.get_pixel(x, y).a > 0.0) != (other.get_pixel(x, y).a > 0.0):
				return false
	return true


func _count(image: Image, color: Color) -> int:
	var count := 0
	for y in image.get_height():
		for x in image.get_width():
			count += int(image.get_pixel(x, y).is_equal_approx(color))
	return count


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
