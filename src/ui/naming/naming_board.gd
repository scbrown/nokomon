class_name NamingBoard
extends VBoxContainer
## Letters to write a name with a gamepad, a mouse or a finger. DialogueBox.ask()
## shows it below the line where a keyboard writes; both change the same line.
##
## The buttons never take the focus, so the keyboard keeps writing. The gamepad
## has its own cursor, which starts on DONE: one press accepts the suggestion.

signal done

const LETTER_ROWS: PackedStringArray = ["ABCDEFGHIJ", "KLMNOPQRST", "UVWXYZ-'.&"]
const CONTROLS: PackedStringArray = ["ABC / abc", "SPACE", "DELETE", "DONE"]
const DONE_PLACE := Vector2i(3, 3)
const KEY_HEIGHT := 52
const TEXT_SIZE := 24
const STICK_THRESHOLD := 0.5
## Seconds until a held direction repeats, and between repeats.
const FIRST_REPEAT := 0.4
const NEXT_REPEAT := 0.12

## The line that is written.
var entry: LineEdit:
	set(value):
		entry = value
		entry.text_changed.connect(_begin_word.unbind(1))
var _rows: Array[Array] = []
## Column and row.
var _cursor := DONE_PLACE
var _upper := true
var _stick := Vector2i.ZERO
var _held := Vector2i.ZERO
var _wait := 0.0
var _plain: StyleBox
var _marked: StyleBox


func _init(plain: StyleBox, marked: StyleBox, color: Color) -> void:
	_plain = plain
	_marked = marked
	add_theme_constant_override("separation", 6)
	for letters in LETTER_ROWS:
		_add_row(letters.split(""), color)
	_add_row(CONTROLS, color)


func open() -> void:
	_cursor = DONE_PLACE
	_stick = _stick_direction()
	_held = Vector2i.ZERO
	_set_upper(true)
	_show_cursor()
	show()


## Takes everything a gamepad sends. Returns false for all other input.
func handle(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		_push_stick()
		return true
	if not event is InputEventJoypadButton:
		return false
	var direction := Vector2i.ZERO
	match event.button_index:
		JOY_BUTTON_DPAD_LEFT:
			direction = Vector2i.LEFT
		JOY_BUTTON_DPAD_RIGHT:
			direction = Vector2i.RIGHT
		JOY_BUTTON_DPAD_UP:
			direction = Vector2i.UP
		JOY_BUTTON_DPAD_DOWN:
			direction = Vector2i.DOWN
	if direction != Vector2i.ZERO:
		_hold(direction if event.pressed else Vector2i.ZERO)
	elif event.pressed:
		match event.button_index:
			JOY_BUTTON_A:
				_press(_cursor)
			JOY_BUTTON_B:
				_delete()
			JOY_BUTTON_X:
				_set_upper(not _upper)
			JOY_BUTTON_START:
				done.emit()
	return true


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _held == Vector2i.ZERO:
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = NEXT_REPEAT
		_move(_held)


func _push_stick() -> void:
	var direction := _stick_direction()
	if direction != _stick:
		_stick = direction
		_hold(direction)


## The stick's stronger axis, or zero near the middle.
func _stick_direction() -> Vector2i:
	var push := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if maxf(absf(push.x), absf(push.y)) < STICK_THRESHOLD:
		return Vector2i.ZERO
	if absf(push.x) > absf(push.y):
		return Vector2i(int(signf(push.x)), 0)
	return Vector2i(0, int(signf(push.y)))


func _hold(direction: Vector2i) -> void:
	_held = direction
	_wait = FIRST_REPEAT
	if direction != Vector2i.ZERO:
		_move(direction)


func _move(direction: Vector2i) -> void:
	var row := wrapi(_cursor.y + direction.y, 0, _rows.size())
	var column := _cursor.x
	if direction.y != 0:
		# The last row has fewer, wider keys: go to the one straight above or below.
		column = floori((column + 0.5) * _rows[row].size() / _rows[_cursor.y].size())
	_cursor = Vector2i(wrapi(column + direction.x, 0, _rows[row].size()), row)
	_show_cursor()


func _press(place: Vector2i) -> void:
	_cursor = place
	_show_cursor()
	if place.y < LETTER_ROWS.size():
		_write((_rows[place.y][place.x] as Button).text)
		return
	match place.x:
		0:
			_set_upper(not _upper)
		1:
			_write(" ")
		2:
			_delete()
		3:
			done.emit()


func _write(letter: String) -> void:
	_delete_selection()
	entry.insert_text_at_caret(letter)
	_begin_word()


func _delete() -> void:
	if not _delete_selection():
		entry.delete_char_at_caret()
	_begin_word()


## Every word begins with a capital unless the player chooses otherwise.
func _begin_word() -> void:
	_set_upper(entry.text.is_empty() or entry.text.ends_with(" "))


func _delete_selection() -> bool:
	if not entry.has_selection():
		return false
	entry.delete_text(entry.get_selection_from_column(), entry.get_selection_to_column())
	entry.deselect()
	return true


func _set_upper(upper: bool) -> void:
	_upper = upper
	for row in LETTER_ROWS.size():
		for button: Button in _rows[row]:
			button.text = button.text.to_upper() if upper else button.text.to_lower()


func _show_cursor() -> void:
	for y in _rows.size():
		for x in _rows[y].size():
			(_rows[y][x] as Button).add_theme_stylebox_override("normal", _marked if Vector2i(x, y) == _cursor else _plain)


func _add_row(texts: PackedStringArray, color: Color) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	add_child(line)
	var buttons := []
	for text in texts:
		var button := Button.new()
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, KEY_HEIGHT)
		button.clip_text = true
		button.add_theme_font_size_override("font_size", TEXT_SIZE)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color"]:
			button.add_theme_color_override(state, color)
		for state: String in ["hover", "pressed"]:
			button.add_theme_stylebox_override(state, _marked)
		button.pressed.connect(_press.bind(Vector2i(buttons.size(), _rows.size())))
		buttons.append(button)
		line.add_child(button)
	_rows.append(buttons)
