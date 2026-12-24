extends SceneTree
## The familiar's looks share poses and animation names. Only the glow is lit,
## only digging leaves earth on its paws, only tracks turn its snout green and only deep water
## its tail blue, only leaning on stones its back pale, only those who were here before its
## eyes, only the air its ears violet and only the very old its face silver; none hides another.

const DIRECTIONS := ["down", "up", "left", "right"]
const BEATS := {"idle": 1, "walk": 4, "rest": 1, "dig": 2, "push": 2, "glide": 2}
## The color of earth on its paws.
const EARTH := Color("#926741")
## And of deep water on its tail.
const DEEP := Color("#1d4459")
## And of the dust of stones on its back.
const DUST := Color("#cbbd98")
## And of those who were here before, in its eyes.
const PALE := Color("#8fdcec")
## And of a wing on its ears, in the light.
const SHEEN := Color("#b5a3cf")
## And of great age on its face.
const SILVER := Color("#b9b0a4")

var failures := 0


func _initialize() -> void:
	var plain := Familiar.PLAIN
	var glow := Familiar.frames_of("_glow")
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
		Familiar.PLAIN_PORTRAIT.get_image(),
		Familiar.portrait_of("_glow").get_image(),
		Vector2i(48, 48), 60, "portrait")
	_check_digging(plain, glow)
	_check_tracking()
	_check_swimming()
	_check_marks()
	_check_moving()
	_check_revealing()
	_check_gliding()
	_check_listening()
	if failures == 0:
		print("Familiar sprite tests passed.")
	quit(failures)


func _check_digging(plain: SpriteFrames, glow: SpriteFrames) -> void:
	_expect(plain.has_animation(&"peek_down"), "it looks out of a hole")
	for look: Array in [[plain, "_burrow"], [glow, "_glow_burrow"]]:
		var before: SpriteFrames = look[0]
		var after: SpriteFrames = Familiar.frames_of(look[1])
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
		var clean: Image = Familiar.portrait_of(glows).get_image()
		var earthy: Image = Familiar.portrait_of(glows + "_burrow").get_image()
		_expect(clean.get_data() != earthy.get_data() and _same_shape(clean, earthy), "earth on the nose of the portrait" + glows)
		_expect(_lit(clean) == _lit(earthy), "and the same light" + glows)


## A green snout beside everything it has learned before, and its nose on the ground.
func _check_tracking() -> void:
	for look: String in ["", "_glow", "_burrow", "_glow_burrow"]:
		var before: SpriteFrames = Familiar.frames_of(look)
		var after: SpriteFrames = Familiar.frames_of(look + "_track")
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
		var clean: Image = Familiar.portrait_of(look).get_image()
		var mossy: Image = Familiar.portrait_of(look + "_track").get_image()
		_expect(clean.get_data() != mossy.get_data() and _same_shape(clean, mossy), "moss on the snout of the portrait" + look)


## A blue tail beside everything it has learned before, and only its head above the water.
func _check_swimming() -> void:
	for look in Familiar.looks():
		if "_swim" in look or "_move" in look or "_reveal" in look or "_glide" in look or "_listen" in look:
			continue
		var before := Familiar.frames_of(look)
		var after := Familiar.frames_of(look + "_swim")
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
		var dry: Image = Familiar.portrait_of(look).get_image()
		var wet: Image = Familiar.portrait_of(look + "_swim").get_image()
		_expect(_count(wet, DEEP) > 0 and _count(dry, DEEP) == 0 and _same_shape(dry, wet), "a blue tail in the portrait" + look)


## Each mark is laid over the plain pictures, and no two of them change the same pixel, so it
## does not matter how many it has.
func _check_marks() -> void:
	for pictures: Array in [[Familiar.PLAIN_SHEET, Familiar.MARK_PATH], [Familiar.PLAIN_PORTRAIT, Familiar.PORTRAIT_MARK_PATH]]:
		var plain: Image = pictures[0].get_image()
		var changed_by: Dictionary[Vector2i, String] = {}
		for mark in Familiar.MARKS:
			var laid_over: Image = (load(pictures[1] % mark) as Texture2D).get_image()
			_expect(laid_over.get_size() == plain.get_size(), "%s fits the plain picture" % mark)
			var changes := 0
			for y in plain.get_height():
				for x in plain.get_width():
					var alpha := laid_over.get_pixel(x, y).a
					if alpha == 0.0:
						continue
					changes += 1
					var at := Vector2i(x, y)
					_expect(alpha == 1.0, "%s has whole pixels only" % mark)
					_expect(not changed_by.has(at), "%s and %s do not both change %s" % [changed_by.get(at, ""), mark, at])
					changed_by[at] = mark
			_expect(changes > 0, "%s changes something" % mark)
	_expect(Familiar.looks().size() == 256, "eight marks make 256 looks")
	_expect(Familiar.frames_of("_glow") == Familiar.frames_of("_glow"), "a look is put together once")
	_expect(Familiar.frames_of("") == Familiar.PLAIN and Familiar.portrait_of("") == Familiar.PLAIN_PORTRAIT, "and the plain one not at all")


## A pale back beside everything else, and its head low when it leans on something.
func _check_moving() -> void:
	for look: String in ["", "_glow_burrow_track_swim"]:
		var before := Familiar.frames_of(look)
		var after := Familiar.frames_of(look + "_move")
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_move has every animation" % look)
		for name in before.get_animation_names():
			_expect(is_equal_approx(before.get_animation_speed(name), after.get_animation_speed(name)), "%s is as quick" % name)
			for index in before.get_frame_count(name):
				var clean := _pose(before, name, index)
				var dusty := _pose(after, name, index)
				var label := "%s_move %s %d" % [look, name, index]
				_expect(_lit(clean) == _lit(dusty) and _count(clean, EARTH) == _count(dusty, EARTH) and _count(clean, DEEP) == _count(dusty, DEEP), label + " keeps what it had")
				_expect(_same_shape(clean, dusty), label + " keeps its shape")
		for direction: String in DIRECTIONS:
			_expect(_count(_pose(before, "idle_" + direction, 0), DUST) == 0 and _count(_pose(after, "idle_" + direction, 0), DUST) > 3, "the dust shows on '%s', facing %s" % [look, direction])
		_expect(_count(Familiar.portrait_of(look + "_move").get_image(), DUST) > 60, "and in the portrait" + look)
	for direction: String in DIRECTIONS:
		var name := StringName("push_" + direction)
		_expect(_pose(Familiar.PLAIN, name, 0).get_data() != _pose(Familiar.PLAIN, name, 1).get_data(), "it moves, pushing " + direction)


## Pale eyes beside everything else, wherever its eyes are open and seen.
func _check_revealing() -> void:
	for look: String in ["", "_glow_burrow_track_swim_move"]:
		var before := Familiar.frames_of(look)
		var after := Familiar.frames_of(look + "_reveal")
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_reveal has every animation" % look)
		for name in before.get_animation_names():
			for index in before.get_frame_count(name):
				var dark := _pose(before, name, index)
				var pale := _pose(after, name, index)
				var label := "%s_reveal %s %d" % [look, name, index]
				_expect(_lit(dark) == _lit(pale) and _count(dark, EARTH) == _count(pale, EARTH) and _count(dark, DEEP) == _count(pale, DEEP) and _count(dark, DUST) == _count(pale, DUST), label + " keeps what it had")
				_expect(_same_shape(dark, pale), label + " keeps its shape")
		for direction: String in ["down", "left", "right"]:
			_expect(_count(_pose(before, "idle_" + direction, 0), PALE) == 0 and _count(_pose(after, "idle_" + direction, 0), PALE) > 0, "the pale eyes show on '%s', facing %s" % [look, direction])
		_expect(_count(Familiar.portrait_of(look + "_reveal").get_image(), PALE) > 4, "and in the portrait" + look)


## Violet ears beside everything else, and they are wide when it is in the air.
func _check_gliding() -> void:
	for look: String in ["", "_glow_burrow_track_swim_move_reveal"]:
		var before := Familiar.frames_of(look)
		var after := Familiar.frames_of(look + "_glide")
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_glide has every animation" % look)
		for name in before.get_animation_names():
			_expect(is_equal_approx(before.get_animation_speed(name), after.get_animation_speed(name)), "%s is as quick" % name)
			for index in before.get_frame_count(name):
				var clean := _pose(before, name, index)
				var violet := _pose(after, name, index)
				var label := "%s_glide %s %d" % [look, name, index]
				_expect(_lit(clean) == _lit(violet) and _count(clean, EARTH) == _count(violet, EARTH) and _count(clean, DEEP) == _count(violet, DEEP) and _count(clean, DUST) == _count(violet, DUST) and _count(clean, PALE) == _count(violet, PALE), label + " keeps what it had")
				_expect(_same_shape(clean, violet), label + " keeps its shape")
		for direction: String in DIRECTIONS:
			_expect(_count(_pose(before, "idle_" + direction, 0), SHEEN) == 0 and _count(_pose(after, "idle_" + direction, 0), SHEEN) > 0, "the sheen shows on '%s', facing %s" % [look, direction])
		_expect(_count(Familiar.portrait_of(look + "_glide").get_image(), SHEEN) >= 12, "and in the portrait" + look)
	for direction: String in DIRECTIONS:
		var name := StringName("glide_" + direction)
		_expect(_pose(Familiar.PLAIN, name, 0).get_data() != _pose(Familiar.PLAIN, name, 1).get_data(), "it moves, gliding " + direction)
		var stands := _pose(Familiar.PLAIN, "idle_" + direction, 0).get_used_rect().size
		_expect(_pose(Familiar.PLAIN, name, 0).get_used_rect().size.x > stands.x, "it is wider in the air, facing " + direction)


## A silver face beside everything else it has learned.
func _check_listening() -> void:
	for look: String in ["", "_glow_burrow_track_swim"]:
		var before := Familiar.frames_of(look)
		var after := Familiar.frames_of(look + "_listen")
		_expect(before.get_animation_names() == after.get_animation_names(), "%s_listen has every animation" % look)
		for name in before.get_animation_names():
			for index in before.get_frame_count(name):
				var young := _pose(before, name, index)
				var silver := _pose(after, name, index)
				var label := "%s_listen %s %d" % [look, name, index]
				_expect(_lit(young) == _lit(silver) and _count(young, EARTH) == _count(silver, EARTH) and _count(young, DEEP) == _count(silver, DEEP), label + " keeps what it had")
				_expect(_same_shape(young, silver), label + " keeps its shape")
				# With its nose on the ground or its shoulder to a stone, and seen from behind,
				# its head is behind its back.
				if name not in [&"sniff_up", &"push_up"]:
					_expect(_count(silver, SILVER) >= _count(young, SILVER) + 6, label + " shows it")
		_expect(_count(Familiar.portrait_of(look + "_listen").get_image(), SILVER) >= 100, "and in the portrait" + look)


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
