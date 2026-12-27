extends SceneTree
## Names things with the keyboard, a gamepad, the mouse and touch, in the
## smallest window.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _box: NamingBox
var _given := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(640, 360)
	_box = NamingBox.new()
	root.add_child(_box)
	_expect(not _box.visible, "the box starts closed")

	# Keyboard. Backspace starts editing; F and Space are letters.
	await _ask("Mossling")
	await _key(KEY_ENTER)
	_expect(_given == "Mossling", "the suggestion can be kept: %s" % _given)
	await _ask("Mossling")
	await _write("dfx")
	_expect(_box._name == "Mossling", "typing alone leaves the suggestion intact")
	await _key(KEY_BACKSPACE)
	await _write("D")
	_expect(_box._name == "D", "D can start a name")
	await _key(KEY_BACKSPACE)
	await _key(KEY_BACKSPACE)
	_expect(_box._name == "Mossling", "Backspace on empty restores the suggestion")
	await _key(KEY_BACKSPACE)
	await _write("Fern F")
	await _key(KEY_ENTER)
	_expect(_given == "Fern F", "typed: %s" % _given)
	await _ask("")
	await _write("Zoë")
	await _key(KEY_BACKSPACE)
	await _write("  e ")
	await _key(KEY_ENTER)
	_expect(_given == "Zo e", "spaces are tidied: '%s'" % _given)

	# Length and emptiness.
	await _ask("Wick")
	await _key(KEY_BACKSPACE)
	await _write("Abcdefghijklmnop")
	_expect(_box._name == "Abcdefghijkl", "twelve letters at most: %s" % _box._name)
	_expect(_box._hint.text.contains("12"), "and the box says so")
	await _key(KEY_UP)
	_expect(_box._hint.text.contains("12"), "moving focus preserves the length warning")
	await _key(KEY_DOWN)
	for count in 12:
		await _key(KEY_BACKSPACE)
	for way: Array in [["nothing", ""], ["a space", " "]]:
		await _write(way[1])
		await _key(KEY_ENTER)
		_expect(_box.visible and _given.is_empty(), "%s is not a name" % way[0])
		_expect(_box._hint.text.contains("at least one letter"), "and the box says so")
	await _write("A")
	await _key(KEY_ENTER)
	_expect(_given == "A", "one letter is enough")
	await _ask("A suggestion that is far too long")
	await _key(KEY_ENTER)
	_expect(_given.length() <= 12, "a long suggestion is cut: %s" % _given)

	# A key still held from before does nothing until it is pressed again.
	await _ask("Wick")
	for code: Key in [KEY_F, KEY_ENTER]:
		_send_key(code, "f" if code == KEY_F else "", true, true)
		await _settle()
	_expect(_box.visible and _box._name == "Wick", "held keys are ignored")
	await _key(KEY_ENTER)

	# Whoever presses on with F or a tap after a talk writes no letter until they stop for a
	# moment, and the suggestion stays.
	for way in ["F", "click", "touch"]:
		_given = ""
		_wait_for_name("Wick")
		await _settle()
		for again in 4:
			var letter := _box._letters[5].get_global_rect().get_center()
			match way:
				"F":
					_send_key(KEY_F, "f", true)
					_send_key(KEY_F, "f", false)
				"click":
					_click(letter)
				"touch":
					_touch(letter)
			await create_timer(HeldKeys.SETTLE_SECONDS * 0.6).timeout
		_expect(_box.visible and _box._name == "Wick", "%s on: the suggestion stays: %s" % [way, _box._name])
		await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
		await _key(KEY_ENTER)
		_expect(_given == "Wick", "%s on: then it is kept: %s" % [way, _given])

	# A press every 0.2 seconds, as by a gamepad that presses by itself, writes nothing for
	# about three seconds, and is not kept out for good: then the next new press counts.
	_given = ""
	_wait_for_name("Wick")
	await _settle()
	var opened := Engine.get_process_frames()
	var through := -1.0
	var pressed_for := 0.0
	while through < 0.0 and pressed_for < 6.0:
		pressed_for = (Engine.get_process_frames() - opened) / 60.0
		_send_key(KEY_ENTER, "", true)
		_send_key(KEY_ENTER, "", false)
		await _settle()
		if not _box.visible:
			through = pressed_for
		await create_timer(0.2).timeout
	_expect(through >= HeldKeys.PRESSING_ON_SECONDS - 0.25, "pressing on does not finish before about three seconds: %s" % through)
	_expect(through > 0.0 and through <= HeldKeys.PRESSING_ON_SECONDS + 0.5, "and then a new press gets through: %s" % through)
	_expect(_given == "Wick", "pressing on keeps the suggestion")

	# Moving off Done changes what Enter will do, even before editing Wick.
	await _ask("Wick")
	await _key(KEY_UP)
	_expect(root.gui_get_focus_owner() in _box._letters, "Up selects a letter")
	_expect(_box._hint.text.contains("PICK") and not _box._hint.text.contains("KEEP NAME"), "Enter picks")
	await _key(KEY_DOWN)
	await _key(KEY_LEFT)
	_expect(_box._erase.has_focus() and _box._hint.text.contains("DELETE"), "Enter deletes")
	await _key(KEY_RIGHT)
	_expect(_box._done.has_focus() and _box._hint.text.contains("KEEP NAME"), "Enter keeps Wick")
	await _key(KEY_ENTER)
	_expect(_given == "Wick", "moving through the board leaves Wick intact")

	# Letters picked with the arrow keys: from Done up to the last row.
	await _ask("")
	await _key(KEY_UP)
	var picked := (root.gui_get_focus_owner() as Button).text
	await _key(KEY_ENTER)
	_expect(_box.visible and _box._name == picked and picked.length() == 1, "Enter picks the letter: %s" % picked)
	await _write("x")
	await _key(KEY_ENTER)
	_expect(_given == picked + "x", "after typing, Enter finishes: %s" % _given)

	# Gamepad: cross and stick move, A picks, B deletes, Start finishes.
	await _ask("Wick")
	await _pad(JOY_BUTTON_B)
	await _pad(JOY_BUTTON_B)
	_expect(_box._name == "Wick", "B on empty restores Wick")
	Prompts.device = Prompts.Device.GAMEPAD
	_box._hint.refresh_prompts()
	await _pad(JOY_BUTTON_DPAD_UP)
	_expect(_box._hint.text.contains("PICK"), "A picks the focused letter")
	Prompts.device = Prompts.Device.KEYS
	_box._hint.refresh_prompts()
	_expect(_box._hint.text.contains("PICK"), "Enter follows gamepad focus")
	await _pad(JOY_BUTTON_A)
	picked = _box._name
	_expect(picked.length() == 1, "A picks a letter: %s" % picked)
	await _pad(JOY_BUTTON_A)
	_expect(_box._name == picked + picked.to_lower(), "small letters follow: %s" % _box._name)
	await _pad(JOY_BUTTON_B)
	_expect(_box._name == picked, "B deletes")
	var letter_before := root.gui_get_focus_owner()
	await _stick()
	var letter_after := root.gui_get_focus_owner()
	_expect(letter_after.get_index() == letter_before.get_index() - 1, "one push moves one letter")
	await _pad(JOY_BUTTON_START)
	_expect(_given == picked, "Start finishes: %s" % _given)

	# Every letter can be reached from Done.
	await _ask("")
	var reached := {}
	for start_column in NamingBox.COLUMNS:
		_box._letters[start_column].grab_focus()
		for row in 4:
			reached[root.gui_get_focus_owner()] = true
			_box._move_focus(Vector2i.DOWN)
	_expect(reached.size() >= _box._letters.size() + 3, "all letters and the row below: %d" % reached.size())

	# Mouse and touch.
	for press: Callable in [_click, _touch]:
		if not _box.visible:
			await _ask("Wick")
		for button: Button in [_box._letters[1], _box._letters[14], _box._letters[1]]:
			press.call(button.get_global_rect().get_center())
			await _settle()
		press.call(Vector2(20, 20))
		await _settle()
		_expect(_box.visible and _box._name == "Bob", "%s: %s" % [press.get_method(), _box._name])
		press.call(_box._done.get_global_rect().get_center())
		await _settle()
		_expect(_given == "Bob" and not _box.visible, "%s finishes: %s" % [press.get_method(), _given])

	# It fits in the smallest window with a portrait, and keys can be touched.
	_box.ask("What will you call it?", "Wick", load("res://assets/gen/familiar_portrait.png"))
	await _settle()
	var panel: Control = _box.get_child(0).get_child(0)
	_expect(root.get_visible_rect().encloses(panel.get_global_rect()), "fits: %s" % panel.get_global_rect())
	for button: Button in _box._letters:
		_expect(button.size.x >= 48 and button.size.y >= 48, "a letter is large enough to touch")
	_box.free()
	print("naming box: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _ask(suggestion: String) -> void:
	_given = ""
	_wait_for_name(suggestion)
	# It takes no confirming key at first, see tests/test_reader_pace.gd.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
	await _settle()
	_expect(_box.visible, "the box opens")


func _wait_for_name(suggestion: String) -> void:
	_given = await _box.ask("Which name?", suggestion)


func _settle() -> void:
	await process_frame
	await process_frame


func _write(text: String) -> void:
	for letter in text:
		await _key(OS.find_keycode_from_string(letter.to_upper()), letter)


func _key(code: Key, letter := "") -> void:
	_send_key(code, letter, true)
	_send_key(code, letter, false)
	await _settle()


func _send_key(code: Key, letter: String, pressed: bool, echo := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.unicode = letter.unicode_at(0) if not letter.is_empty() else 0
	event.pressed = pressed
	event.echo = echo
	Input.parse_input_event(event)


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


## A real stick sends many events for one push.
func _stick() -> void:
	for value: float in [-0.3, -0.7, -0.9, -1.0, -0.95, -0.2, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_X
		event.axis_value = value
		Input.parse_input_event(event)
	await _settle()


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
