extends "hands.gd"
## The same hands on a gamepad: every key they would press becomes a button or a push
## of the stick, sent as InputEventJoypadButton and InputEventJoypadMotion. Names are
## written with the letters on the screen. No key, mouse or touch is ever used.

const BUTTONS: Dictionary[Key, JoyButton] = {
	KEY_F: JOY_BUTTON_A, KEY_ENTER: JOY_BUTTON_A, KEY_ESCAPE: JOY_BUTTON_B,
	KEY_TAB: JOY_BUTTON_Y, KEY_P: JOY_BUTTON_X,
	KEY_Q: JOY_BUTTON_LEFT_SHOULDER, KEY_E: JOY_BUTTON_RIGHT_SHOULDER, KEY_S: JOY_BUTTON_START,
	KEY_LEFT: JOY_BUTTON_DPAD_LEFT, KEY_RIGHT: JOY_BUTTON_DPAD_RIGHT,
	KEY_UP: JOY_BUTTON_DPAD_UP, KEY_DOWN: JOY_BUTTON_DPAD_DOWN,
}

var _stick := Vector2.ZERO


func press(key: Key, _letter := 0) -> void:
	var button := BUTTONS[key]
	var where := screen()
	# These two have a button of their own.
	if key == KEY_ESCAPE and where == &"world" or key == KEY_ENTER and where in [&"asking", &"naming"]:
		button = JOY_BUTTON_START
	await _tap(button)


func type(text: String) -> void:
	for letter in text:
		if screen() == &"asking":
			await _write_on_board(letter)
		else:
			await _write_in_box(letter)


## The board has a cursor of its own.
func _write_on_board(letter: String) -> void:
	var board: NamingBoard = main.dialogue._board
	if (letter == letter.to_upper()) != board._upper:
		await _tap(JOY_BUTTON_X)
	var row := 0
	while not letter.to_upper() in NamingBoard.LETTER_ROWS[row]:
		row += 1
	while board._cursor.y != row and not is_late():
		await _tap(JOY_BUTTON_DPAD_UP)
	while board._cursor.x != NamingBoard.LETTER_ROWS[row].find(letter.to_upper()) and not is_late():
		await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_A)


func _write_in_box(letter: String) -> void:
	for button: Button in naming_box()._letters:
		if button.text == letter and await focus_on(button):
			await _tap(JOY_BUTTON_A)
			return


func _tap(button: JoyButton) -> void:
	_send_button(button, true)
	for index in HOLD:
		await frame()
	_send_button(button, false)
	for index in PAUSE:
		await frame()


func _hold(direction: Vector2) -> void:
	var push := direction.normalized()
	if push == _stick:
		return
	_stick = push
	_send_stick(JOY_AXIS_LEFT_X, push.x)
	_send_stick(JOY_AXIS_LEFT_Y, push.y)


func _send_button(button: JoyButton, is_down: bool) -> void:
	if are_tied:
		return
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = is_down
	Input.parse_input_event(event)


func _send_stick(axis: JoyAxis, value: float) -> void:
	if are_tied:
		return
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
