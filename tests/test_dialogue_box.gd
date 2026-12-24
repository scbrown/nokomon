extends SceneTree
## Talks and chooses with the keyboard, a gamepad, the mouse and touch, in the
## smallest window.

var failures := 0
var _box: DialogueBox
var _finished := 0
var _picked := -1
var _name := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.size = Vector2i(640, 360)
	_box = DialogueBox.new()
	root.add_child(_box)
	var counts := {"opened": 0, "closed": 0}
	_box.opened.connect(func() -> void: counts["opened"] += 1)
	_box.closed.connect(func() -> void: counts["closed"] += 1)
	_expect(not _box.visible, "the box starts closed")

	# Each way to move on from a line, and to pick the second of three options.
	for way: Array in [
		["F and S", _key.bind(KEY_F), _key.bind(KEY_S)],
		["Enter and Down", _key.bind(KEY_ENTER), _key.bind(KEY_DOWN)],
		["gamepad stick", _pad.bind(JOY_BUTTON_A), _stick],
		["gamepad cross", _pad.bind(JOY_BUTTON_A), _pad.bind(JOY_BUTTON_DPAD_DOWN)],
	]:
		_say()
		await _settle()
		_expect(_box.visible and _box._message.text == "One", "%s: first line" % way[0])
		way[1].call()
		await _settle()
		_expect(_box._message.text == "Two" and _finished == 0, "%s: second line" % way[0])
		way[1].call()
		await _settle()
		_expect(not _box.visible and _finished == 1, "%s: closed after the last line" % way[0])
		_choose()
		await _settle()
		way[2].call()
		await _settle()
		_expect(_box.visible and _picked == -1, "%s: moving does not pick" % way[0])
		way[1].call()
		await _settle()
		_expect(not _box.visible and _picked == 1, "%s: picked %d" % [way[0], _picked])

	for press: Callable in [_click, _touch]:
		var way_name := press.get_method()
		_say()
		await _settle()
		press.call(Vector2(200, 100))
		await _settle()
		_expect(_box._message.text == "Two", "%s: anywhere moves on" % way_name)
		press.call(_box._message.get_global_rect().get_center())
		await _settle()
		_expect(not _box.visible, "%s: the text moves on too" % way_name)
		_choose()
		await _settle()
		press.call(Vector2(200, 100))
		await _settle()
		_expect(_box.visible and _picked == -1, "%s: beside the options does nothing" % way_name)
		press.call((_box._options.get_child(2) as Button).get_global_rect().get_center())
		await _settle()
		_expect(not _box.visible and _picked == 2, "%s: picked %d" % [way_name, _picked])

	# A second speaker waits for the first.
	_box.say("", ["Mine"])
	_say()
	await _settle()
	_expect(_box._message.text == "Mine", "the first speaker keeps the box")
	_key(KEY_F)
	await _settle()
	_expect(_box.visible and _box._message.text == "One", "then the second speaks")
	_key(KEY_F)
	await _settle()
	_key(KEY_F)
	await _settle()
	_expect(counts["opened"] == counts["closed"] and counts["opened"] == 14, "opened and closed in pairs: %s" % counts)

	# Asking for a name: the letters are for the naming box, and nothing is said.
	_ask()
	await _settle()
	_expect(_box.visible and _box._naming.visible and not _box._panel.visible, "the naming box takes over")
	_key(KEY_F, "F")
	_key(KEY_S, "s")
	await _settle()
	_click(Vector2(20, 20))
	await _settle()
	_expect(_box.visible and _name.is_empty() and _box._naming._name == "Fs", "letters write: '%s'" % _box._naming._name)
	_key(KEY_ENTER)
	await _settle()
	_expect(not _box.visible and _name == "Fs", "Enter accepts: '%s'" % _name)
	_ask()
	await _settle()
	_touch(_box._naming._letters[1].get_global_rect().get_center())
	await _settle()
	_touch(_box._naming._done.get_global_rect().get_center())
	await _settle()
	_expect(not _box.visible and _name == "B", "touch alone gives a name: '%s'" % _name)
	_say()
	await _settle()
	_expect(_box._panel.visible and not _box._naming.visible, "then it talks again")
	_key(KEY_F)
	await _settle()
	_key(KEY_F)
	await _settle()

	# At 640 x 360 the canvas is shown at half size: 13 pixels is still readable.
	_box.choose("A question that is long enough to need a second line when it is shown at this size, as some will be.", ["One", "Two", "Three", "Four"])
	await _settle()
	_expect(root.get_visible_rect().encloses(_box._message.get_parent().get_parent().get_global_rect()), "a long question with four options fits")
	_expect(_box._message.get_theme_font_size("font_size") >= 26, "text size")
	for button: Button in _box._options.get_children():
		_expect(button.size.y >= 48, "an option is large enough to touch")

	_box.free()
	print("dialogue box: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _say() -> void:
	_finished = 0
	await _box.say("Doctor", ["One", "Two"])
	_finished += 1


func _choose() -> void:
	_picked = -1
	_picked = await _box.choose("Which?", ["A", "B", "C"])


func _ask() -> void:
	_name = ""
	_name = await _box.ask("What is its name?", "Wick")


func _settle() -> void:
	await process_frame
	await process_frame


func _key(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)


## A real stick sends many events for one push.
func _stick() -> void:
	for value: float in [0.3, 0.7, 0.9, 1.0, 0.95, 0.2, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_Y
		event.axis_value = value
		Input.parse_input_event(event)


func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)


func _touch(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = root.get_final_transform() * at
		event.pressed = pressed
		Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
