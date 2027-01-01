extends RefCounted
## One or two fingers on the glass, as raw touch events, and what they leave of the picture.
## No key, button or mouse is ever used. Everything is measured in the points of a phone: a
## window of 390 x 844 has as many points as pixels, however fine its real screen is.

## The least height of something to be touched, in points, and its least width: ten letters
## have to stand side by side.
const TARGET := 44.0
const NARROWEST := 30.0
const WALKING := 0
const TAPPING := 1
const HOLD := 3
const PAUSE := 3
## A thing may be covered by so much of its area, but never in its middle.
const MOST_COVERED := 0.25
## A capital of the smallest letters, in points.
const LOWEST_CAPITAL := 6.0

var tree: SceneTree
var main: Main
var _is_down := false


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree


# --- What the fingers do --------------------------------------------------------


func tap(at: Vector2) -> void:
	_touch(TAPPING, at, true)
	await frames(HOLD)
	_touch(TAPPING, at, false)
	await frames(PAUSE)


## False when it cannot be seen, so nobody could touch it.
func tap_on(control: Control) -> bool:
	if control == null or not is_instance_valid(control) or not control.is_visible_in_tree():
		return false
	await bring_into_view(control)
	await tap(place_of(control).get_center())
	return true


func press_hand() -> bool:
	return await tap_on(main.touch_controls._buttons[&"interact"])


## In the middle of the words, where somebody taps who has read them.
func tap_on_words() -> void:
	await tap(tree.root.get_visible_rect().size * Vector2(0.5, 0.45))


## The thumb pushes the ring this way, or lets go of it.
func push(way: Vector2) -> void:
	var middle := place_of(main.touch_controls._ring).get_center()
	if way == Vector2.ZERO:
		if _is_down:
			_touch(WALKING, middle, false)
		_is_down = false
	elif _is_down or main.touch_controls._ring.is_visible_in_tree():
		if not _is_down:
			_touch(WALKING, middle, true)
		_is_down = true
		var drag := InputEventScreenDrag.new()
		drag.index = WALKING
		drag.position = tree.root.get_final_transform() * (middle + way.limit_length() * TouchControls.REACH)
		Input.parse_input_event(drag)
	# At once: the ring turns a touch into an action, which is an event of its own.
	Input.flush_buffered_events()
	Input.flush_buffered_events()


## A thumb is on the ring, or where it was.
func is_walking() -> bool:
	return _is_down


## Straight on, as long as the ring is there. Returns whether the player has come there.
func walk_to(place: Vector2, near := 6.0, most := 1500) -> bool:
	var player := main.world.player
	for step in most:
		var way := place - player.position
		if way.length() <= near or not main.touch_controls._ring.is_visible_in_tree():
			break
		# Slowly at the end, but never so weakly that the ring takes no notice.
		push(way.normalized() * clampf(way.length() / 24.0, 0.5, 1.0))
		await tree.physics_frame
	push(Vector2.ZERO)
	await frames(2)
	return place.distance_to(player.position) <= near + 4.0


## Pull a list until this shows.
func bring_into_view(control: Control) -> void:
	var list := control.get_parent()
	while list != null and not list is ScrollContainer:
		list = list.get_parent()
	if list == null:
		return
	for attempt in 12:
		var shown := place_of(list)
		var middle := place_of(control).get_center()
		if shown.has_point(middle):
			return
		await swipe(shown.get_center(), Vector2(0, 100.0 if middle.y < shown.position.y else -100.0))


func swipe(from: Vector2, way: Vector2) -> void:
	_touch(TAPPING, from, true)
	for step in 6:
		await frames(1)
		var drag := InputEventScreenDrag.new()
		drag.index = TAPPING
		drag.position = tree.root.get_final_transform() * (from + way * (step + 1) / 6.0)
		drag.relative = tree.root.get_final_transform().basis_xform(way / 6.0)
		Input.parse_input_event(drag)
	# Without a rest a list would roll on.
	await frames(9)
	_touch(TAPPING, from + way, false)
	await frames(PAUSE)


func frames(count: int) -> void:
	for frame in count:
		await tree.process_frame


func _touch(finger: int, at: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = tree.root.get_final_transform() * at
	event.pressed = pressed
	Input.parse_input_event(event)


# --- What is left to see --------------------------------------------------------


## Points for one unit of the interface.
func points() -> float:
	return tree.root.get_final_transform().get_scale().y


static func place_of(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## Where a part of the world lies on the glass.
func in_world(area: Rect2) -> Rect2:
	return main.world.get_canvas_transform() * area


func around(place: Vector2, half := Vector2(30, 30)) -> Rect2:
	return in_world(Rect2(place - half, half * 2.0))


func of_sprite(sprite: Node2D) -> Rect2:
	var picture := Rect2()
	if sprite is Sprite2D:
		picture = sprite.get_rect()
	elif sprite is AnimatedSprite2D:
		var size: Vector2 = sprite.sprite_frames.get_frame_texture(sprite.animation, 0).get_size()
		picture = Rect2(sprite.offset - size / 2.0, size)
	return sprite.get_global_transform_with_canvas() * picture


## Everything that lies over the world now, by its name.
func covers() -> Dictionary[String, Rect2]:
	var result: Dictionary[String, Rect2] = {}
	var controls := main.touch_controls
	var parts: Dictionary[String, Control] = {
		"the ring": controls._ring, "the hand": controls._buttons[&"interact"], "the bag": controls._buttons[&"open_inventory"],
		"the paw": controls._buttons[&"open_party"], "the bars": controls._buttons[&"pause"],
		"the line with the keys": main.prompt, "the notice": main.notice, "the talk": main.dialogue._panel,
		"the pictures": main.world.get_node("Listening")._box._panel,
	}
	for part in parts:
		# A control that has faded lets everything show through. Of the notice only the plate fades.
		var strength := main.notice.plate_strength() if parts[part] == main.notice else parts[part].modulate.a
		if parts[part].is_visible_in_tree() and strength > 0.5:
			result[part] = place_of(parts[part])
	for words in _words_in_the_world():
		result["'%s'" % words.text] = place_of(words)
	return result


## What is wrong with these places on the glass: not in the window, or under something.
func hidden(seen: Dictionary[String, Rect2]) -> PackedStringArray:
	var faults: PackedStringArray = []
	var window := tree.root.get_visible_rect()
	var over := covers()
	for thing in seen:
		var place := seen[thing]
		if not window.has_point(place.get_center()) or place.intersection(window).get_area() < place.get_area() * (1.0 - MOST_COVERED):
			faults.append("%s is not in the window: %s of %s" % [thing, place, window.size])
			continue
		for cover in over:
			var share := over[cover].intersection(place).get_area() / maxf(place.get_area(), 1.0)
			if share > MOST_COVERED or over[cover].has_point(place.get_center()):
				faults.append("%s covers %s: %d of 100 parts" % [cover, thing, roundi(share * 100.0)])
	return faults


## Whatever can be touched and is too small for a finger.
func too_small() -> PackedStringArray:
	var faults: PackedStringArray = []
	var sizes: Dictionary[Vector2i, PackedStringArray] = {}
	for button: BaseButton in tree.root.find_children("*", "BaseButton", true, false):
		if button.is_visible_in_tree() and not button.disabled and button.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			# Some are drawn larger than the rest of the interface (LargeLetters).
			var size := Vector2(button.size.x, _height_for_finger(button)) * points() * button.get_global_transform().get_scale().y
			if size.x < NARROWEST or size.y < TARGET - 0.5:
				sizes.get_or_add(Vector2i(size.round()), PackedStringArray()).append(str(button.get(&"text")))
	for size in sizes:
		faults.append("%d to touch of %d x %d points: %s" % [sizes[size].size(), size.x, size.y, " ".join(sizes[size]).strip_edges()])
	for button: Control in main.touch_controls._buttons.values():
		if button.is_visible_in_tree() and button.size.x * points() < TARGET:
			faults.append("a button on the glass is %d points" % (button.size.x * points()))
	return faults


## What they are about may be out of sight, and then they leave the window with it.
func _is_in_sight(words: WorldWords, window: Rect2) -> bool:
	var edge := WorldWords.MARGIN * words.get_global_transform_with_canvas().get_scale().y
	return window.grow(-edge).has_point(Vector2(window.get_center().x, place_of(words).position.y))


## A button may take a finger a little above and below itself. Only what is in the window counts.
func _height_for_finger(button: BaseButton) -> float:
	if not button.has_method(&"_has_point"):
		return button.size.y
	var window := tree.root.get_visible_rect()
	var middle := button.size / 2.0
	var height := 0.0
	for step in range(-100, 100):
		var at := middle + Vector2(0, step + 0.5)
		if window.has_point(place_of(button).position + at) and button.call(&"_has_point", at):
			height += 1.0
	return height


## Words that are cut, too small, outside or under something else.
func lost_words() -> PackedStringArray:
	var faults: PackedStringArray = []
	var window := tree.root.get_visible_rect().grow(0.5)
	var over := covers()
	for label: Label in tree.root.find_children("*", "Label", true, false):
		if not label.is_visible_in_tree() or label.text.is_empty() or label.modulate.a == 0.0 or _is_in_list(label):
			continue
		# Words in the world wait while somebody talks, and go on afterwards.
		if label is WorldWords and (main.dialogue.visible or not _is_in_sight(label, window)):
			continue
		var place := place_of(label)
		var called := "'%s'" % label.text.left(40)
		if not window.encloses(place):
			faults.append("%s is not in the window: %s" % [called, place])
		if label.get_visible_line_count() < label.get_line_count():
			faults.append("%s has %d lines and shows %d" % [called, label.get_line_count(), label.get_visible_line_count()])
		var font: Font = label.get_theme_font("font")
		var letters := label.get_theme_font_size("font_size")
		if label.label_settings != null:
			font = label.label_settings.font
			letters = label.label_settings.font_size
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var needed := font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
			if needed > label.size.x + 1.0:
				faults.append("%s needs %d and has %d" % [called, needed, label.size.x])
		var capital := font.get_ascent(letters) * 0.6 * points() * (label.get_global_transform().get_scale().y if label is not WorldWords else 1.0)
		if capital < LOWEST_CAPITAL - 1.0:
			faults.append("%s has capitals of %.1f points" % [called, capital])
		if label is WorldWords or label in [main.prompt, main.notice]:
			for cover in over:
				if cover.begins_with("the ") and over[cover] != place and over[cover].grow(-1.0).intersects(place):
					faults.append("%s covers %s" % [cover, called])
	return faults


func _words_in_the_world() -> Array[WorldWords]:
	var result: Array[WorldWords] = []
	for label: Label in tree.root.find_children("*", "Label", true, false):
		if label is WorldWords and label.is_visible_in_tree() and tree.root.get_visible_rect().intersects(place_of(label)):
			result.append(label)
	return result


func _is_in_list(control: Control) -> bool:
	var parent := control.get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	return parent != null
