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
const STICK_THRESHOLD := 0.5
## Seconds until a held direction repeats, and between repeats.
const FIRST_REPEAT := 0.4
const NEXT_REPEAT := 0.12

## The line that is written.
var entry: LineEdit:
	set(value):
		entry = value
		entry.text_changed.connect(_begin_word.unbind(1))
var compact := false
var _erase: Button
var _suggestion := ""
var _hint: PromptLabel
var _rows: Array[Array] = []
## Column and row.
var _cursor := DONE_PLACE
var _upper := true
var _stick := Vector2i.ZERO
var _held := Vector2i.ZERO
var _wait := 0.0


func _init() -> void:
	add_theme_constant_override("separation", 6)
	for letters in LETTER_ROWS:
		_add_row(letters.split(""))
	_add_row(CONTROLS)


static func show_name_hint(hint: PromptLabel, suggested: bool, restore: bool, pick := "") -> void:
	var keys := "TYPE OR PICK LETTERS"
	var accept := "DONE"
	var pad := "{move}  MOVE    {ui_accept}  PICK    {ui_cancel}  DELETE    {pause}  DONE"
	if suggested:
		keys = "BACKSPACE  EDIT"
		accept = "KEEP NAME"
	elif restore:
		keys = "TYPE    BACKSPACE  RESTORE NAME"
		pad = "{move}  MOVE    {ui_accept}  PICK    {ui_cancel}  RESTORE    {pause}  DONE"
	if not pick.is_empty():
		accept = pick
	hint.show_prompt(keys + "    {ui_accept}  " + accept, pad, "TAP THE LETTERS, THEN DONE")


## A suggested name stays read-only until Backspace or a deliberate board pick.
## The journal also uses this board, with its own editable line and prompts.
func suggest(name_hint: PromptLabel) -> void:
	_hint = name_hint
	_suggestion = entry.text
	entry.editable = _suggestion.is_empty()
	entry.grab_focus()
	if entry.editable:
		entry.edit()
	_update_hint()


func _update_hint() -> void:
	if _hint == null:
		return
	var restore := entry.text.is_empty() and not _suggestion.is_empty()
	_erase.text = "RESTORE" if restore else "DELETE"
	show_name_hint(_hint, not entry.editable, restore)


func _start_typing() -> void:
	entry.editable = true
	entry.text = ""
	entry.grab_focus()
	entry.edit()


func open() -> void:
	_cursor = DONE_PLACE
	_stick = _stick_direction()
	_held = Vector2i.ZERO
	_set_upper(true)
	_show_cursor()
	fit_keys()
	show()


## As narrow as ten in a row have to be on a phone, but high enough for a finger.
func fit_keys() -> void:
	add_theme_constant_override("separation", 3 if compact else 6)
	for row in _rows:
		for key: Button in row:
			if compact:
				key.theme_type_variation = &"CompactKey"
				key.custom_minimum_size.y = FingerSize.POINTS
			else:
				key.theme_type_variation = &"KeyButton" if key.text.length() == 1 else &"ChoiceButton"
				key.custom_minimum_size.y = FingerSize.least(self, KEY_HEIGHT)


## Handles the gamepad and protects a suggested name until editing starts.
func handle(event: InputEvent) -> bool:
	if event is InputEventKey and _hint != null:
		var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
		if key in [KEY_BACKSPACE, KEY_DELETE] and (not entry.editable or entry.text.is_empty()):
			if event.pressed and not event.echo:
				_delete()
			return true
		return not entry.editable and not event.is_action_pressed("ui_text_submit")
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
	if not entry.editable:
		_start_typing()
	_delete_selection()
	entry.insert_text_at_caret(letter)
	_begin_word()


func _delete() -> void:
	if not entry.editable:
		_start_typing()
	elif entry.text.is_empty() and not _suggestion.is_empty():
		entry.text = _suggestion
		entry.editable = false
		open()
		_update_hint()
		return
	elif not _delete_selection():
		entry.delete_char_at_caret()
	_begin_word()


## Every word begins with a capital unless the player chooses otherwise.
func _begin_word() -> void:
	_update_hint()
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
			InventoryScreen.mark(_rows[y][x], Vector2i(x, y) == _cursor)


## Whether every key is wide enough for its letters. In a narrow window they are clipped otherwise.
func shows_all_letters() -> bool:
	for row in _rows:
		for key: Button in row:
			var letters := key.get_theme_font("font").get_string_size(key.text, HORIZONTAL_ALIGNMENT_LEFT, -1, key.get_theme_font_size("font_size"))
			var style := key.get_theme_stylebox("normal")
			if letters.x > key.size.x - style.content_margin_left - style.content_margin_right:
				return false
	return true


func _add_row(texts: PackedStringArray) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	add_child(line)
	var buttons := []
	for text in texts:
		var button := Button.new()
		button.text = text
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if text == "DELETE":
			_erase = button
		if text == CONTROLS[0]:
			button.size_flags_stretch_ratio = 1.35  # The longest words.
		button.custom_minimum_size = Vector2(0, KEY_HEIGHT)
		button.clip_text = true
		button.theme_type_variation = &"KeyButton" if text.length() == 1 else &"ChoiceButton"
		button.pressed.connect(_press.bind(Vector2i(buttons.size(), _rows.size())))
		buttons.append(button)
		line.add_child(button)
	_rows.append(buttons)
