extends SceneTree
## Talks and chooses with the keyboard, a gamepad, the mouse and touch, in the
## smallest window.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _box: DialogueBox
var _finished := 0
var _picked := -1
var _name := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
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
		_expect(_box._hint.text.ends_with("CONTINUE"), "%s: a line goes on: %s" % [way[0], _box._hint.text])
		way[1].call()
		await _settle()
		_expect(_box._message.text == "Two" and _finished == 0, "%s: second line" % way[0])
		# The press after it is for the world again.
		_expect(_box._hint.text.ends_with("CLOSE"), "%s: the last line closes: %s" % [way[0], _box._hint.text])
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

	# Asking for a name: letters write, also the ones that move or accept elsewhere.
	_ask()
	await _open_entry()
	_key(KEY_BACKSPACE)
	_key(KEY_D, "D")
	await _settle()
	_expect(_box._entry.text == "D", "D can start a name")
	_key(KEY_BACKSPACE)
	await _settle()
	_expect(_box._hint.text.contains("RESTORE"), "the empty field explains restore")
	_key(KEY_BACKSPACE)
	_key(KEY_F, "f")
	await _settle()
	_expect(_box._entry.text == "Wick", "restoring protects the suggestion again")
	_key(KEY_BACKSPACE)
	_key(KEY_F, "f")
	_key(KEY_W, "w")
	_key(KEY_SPACE, " ")
	_key(KEY_S, "s")
	await _settle()
	_click(Vector2(200, 100))
	_key(KEY_ESCAPE)
	_key(KEY_TAB)
	await _settle()
	_expect(_box.visible and _name.is_empty() and _box._entry.text == "fw s", "letters write: '%s'" % _box._entry.text)
	_key(KEY_ENTER)
	await _settle()
	_expect(not _box.visible and _name == "fw s", "Enter accepts: '%s'" % _name)
	_ask()
	await _open_entry()
	_key(KEY_BACKSPACE)
	await _settle()
	_expect(_box._entry.text.is_empty(), "Backspace clears the suggestion")
	_pad(JOY_BUTTON_A)
	await _settle()
	_expect(not _box.visible and _name == "Wick", "an empty name becomes the suggestion: '%s'" % _name)
	await _test_naming_board()
	await _test_pressing_on_into_a_name()
	_say()
	await _settle()
	_expect(not _box._entry.visible and not _box._board.visible, "no entry beside a line")
	_key(KEY_F)
	await _settle()
	_key(KEY_F)
	await _settle()

	# At 640 x 360 the canvas is shown at half size. See tests/test_lettering.gd for the
	# size of the letters themselves.
	_box.choose("A question that is long enough to need a second line when it is shown at this size, as some will be.", ["One", "Two", "Three", "Four"])
	await _settle()
	_expect(root.get_visible_rect().encloses(_box._message.get_parent().get_parent().get_global_rect()), "a long question with four options fits")
	_expect(_box._message.get_theme_font_size("font_size") >= 24, "text size")
	for button: Button in _box._options.get_children():
		_expect(button.size.y >= 48, "an option is large enough to touch")

	_box.free()
	print("dialogue box: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The same name written with a gamepad only, with touch and with the mouse.
func _test_naming_board() -> void:
	_ask()
	await _open_entry()
	_expect(root.get_visible_rect().encloses(_box._message.get_parent().get_parent().get_global_rect()), "the letters fit the smallest window")
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_expect(_box._entry.text == "Wick", "B on empty restores the suggested name")
	# From DONE up to the Z, in the third row.
	_pad(JOY_BUTTON_DPAD_UP)
	_expect(_letter() == ".", "straight above DONE: %s" % _letter())
	for step in 3:
		_pad(JOY_BUTTON_DPAD_LEFT)
	_expect(_letter() == "Z", "three to the left: %s" % _letter())
	_pad(JOY_BUTTON_A)
	_expect(_box._entry.text == "Z", "the first letter replaces the suggestion: %s" % _box._entry.text)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	_expect(_letter() == "p", "the stick moves too, now in small letters: %s" % _letter())
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_X)
	_pad(JOY_BUTTON_A)
	_expect(_box._entry.text == "ZpP", "X changes the size of the letters: %s" % _box._entry.text)
	_pad(JOY_BUTTON_B)
	_expect(_box._entry.text == "Zp" and _box.visible, "B deletes the last one")
	for letter in 14:
		_pad(JOY_BUTTON_A)
	_expect(_box._entry.text.length() == 12, "never more than 12: %s" % _box._entry.text)
	var written := _box._entry.text
	_pad(JOY_BUTTON_START)
	await _settle()
	_expect(not _box.visible and _name == written, "START accepts: %s" % _name)

	# A held direction repeats.
	_ask()
	await _open_entry()
	_box._board._hold(Vector2i.UP)
	_box._board._process(0.5)
	_expect(_box._board._cursor.y == 1, "a held direction repeats")
	_box._board._hold(Vector2i.ZERO)
	for letter in 6:
		_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_START)
	await _settle()
	_expect(_name == "Wick", "nothing written keeps the suggestion: %s" % _name)

	for press: Callable in [_click, _touch]:
		_ask()
		await _open_entry()
		for twice in 2:
			press.call(_key_at(Vector2i(2, 3)))
			await _settle()
		_expect(_box._entry.text == "Wick", "Delete becomes Restore when empty")
		for place: Vector2i in [Vector2i(5, 0), Vector2i(8, 0), Vector2i(1, 3), Vector2i(0, 0), Vector2i(2, 3), Vector2i(4, 0)]:
			press.call(_key_at(place))
			await _settle()
		_expect(_box._entry.text == "Fi E", "%s writes: '%s'" % [press.get_method(), _box._entry.text])
		_key(KEY_N, "n")
		await _settle()
		press.call(_key_at(NamingBoard.DONE_PLACE))
		await _settle()
		_expect(not _box.visible and _name == "Fi En", "%s and keyboard together: '%s'" % [press.get_method(), _name])


## Whoever presses on with F or a tap after a talk writes no letter, until they stop for a
## moment. Then the suggestion still stands.
func _test_pressing_on_into_a_name() -> void:
	for way in ["F", "click", "touch"]:
		_ask()
		await _settle()
		for again in 4:
			# A tap lands on SPACE, which is where the last line of the talk was tapped.
			var space := _key_at(Vector2i(1, 3))
			match way:
				"F":
					_key(KEY_F, "f")
				"click":
					_click(space)
				"touch":
					_touch(space)
			await create_timer(HeldKeys.SETTLE_SECONDS * 0.6).timeout
		_expect(_box._entry.text == "Wick", "%s on: the suggestion stays: '%s'" % [way, _box._entry.text])
		await _open_entry()
		_key(KEY_ENTER)
		await _settle()
		_expect(not _box.visible and _name == "Wick", "%s on: then it is kept: '%s'" % [way, _name])


func _letter() -> String:
	var cursor := _box._board._cursor
	return _box._board._rows[cursor.y][cursor.x].text


func _key_at(place: Vector2i) -> Vector2:
	return (_box._board._rows[place.y][place.x] as Button).get_global_rect().get_center()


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


## The entry takes no confirming key at first, see tests/test_reader_pace.gd.
func _open_entry() -> void:
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
	await _settle()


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
	Input.flush_buffered_events()


## A real stick sends many events for one push.
func _stick(axis := JOY_AXIS_LEFT_Y, direction := 1.0) -> void:
	for value: float in [0.3, 0.7, 0.9, 1.0, 0.95, 0.2, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = axis
		event.axis_value = value * direction
		Input.parse_input_event(event)
	Input.flush_buffered_events()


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
