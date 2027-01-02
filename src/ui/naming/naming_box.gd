class_name NamingBox
extends Control
## Asks for a name: the familiar's, and any creature's.
##
##     var given: String = await naming.ask("What will you call it?", "Wick", portrait)
##
## Names can be typed, or put together from the letters on the screen with the
## arrow keys, a gamepad, the mouse or touch. The suggestion is replaced by the
## first picked letter or cleared with Backspace before typing.
## While the box is open the caller keeps the player from walking.

signal _answered(given: String)

const MAX_LENGTH := 12
const COLUMNS := 9
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ'"
const KEY_SIZE := Vector2(80, 60)
const KEY_SIZE_UPRIGHT := Vector2(64, 72)
const STICK_THRESHOLD := 0.5

var _suggestion := ""
var _erase: Button
var _name := ""
## The suggestion still stands and the next letter replaces it.
var _untouched := false
var _panel: PanelContainer
var _column: VBoxContainer
var _grid: GridContainer
var _controls: HBoxContainer
var _question: Label
var _portrait: TextureRect
var _portrait_frame: PanelContainer
var _field: Label
var _hint: PromptLabel
var _warning := ""
var _letters: Array[Button] = []
var _done: Button
## Which way the stick was last pushed.
var _stick := Vector2i.ZERO
## Seconds until it takes a confirming key, and since it opened, see HeldKeys.
var _settling := 0.0
var _open_for := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	get_viewport().size_changed.connect(_arrange)
	_arrange()
	hide()


## Returns the name, never empty and never longer than MAX_LENGTH.
func ask(question: String, suggestion := "", portrait: Texture2D = null) -> String:
	assert(not visible)
	_question.text = question
	_portrait.texture = portrait
	_arrange()
	_portrait_frame.visible = portrait != null
	_suggestion = suggestion.left(MAX_LENGTH)
	_name = _suggestion
	_untouched = not _name.is_empty()
	_stick = _stick_direction()
	_settling = HeldKeys.SETTLE_SECONDS
	_open_for = 0.0
	HeldKeys.let_go_first()
	_show_name()
	show()
	_done.grab_focus()
	var given: String = await _answered
	hide()
	return given


func _process(delta: float) -> void:
	_settling = maxf(0.0, _settling - delta)
	_open_for += delta


func _type(text: String) -> void:
	if _untouched:
		_name = ""
	_untouched = false
	if _name.length() >= MAX_LENGTH:
		_show_name("%d letters is as long as a name can be." % MAX_LENGTH)
		return
	# A name neither starts with a space nor has two in a row.
	if text != " " or not (_name.is_empty() or _name.ends_with(" ")):
		_name += text
	_show_name()


func _delete() -> void:
	if _name.is_empty() and not _suggestion.is_empty():
		_name = _suggestion
		_untouched = true
		_done.grab_focus()
	else:
		_name = "" if _untouched else _name.left(-1)
		_untouched = false
		_settling = 0.0
	_show_name()


func _finish() -> void:
	var given := _name.strip_edges()
	if given.is_empty():
		_show_name("It needs a name of at least one letter.")
		return
	_answered.emit(given)


func _show_name(warning := "") -> void:
	_field.text = _name if _untouched or _name.length() >= MAX_LENGTH else _name + "_"
	var restore := _name.is_empty() and not _suggestion.is_empty()
	_erase.text = "Restore" if restore else "Delete"
	_warning = warning
	_update_hint()
	# Capitals only where a word starts, as names are written.
	var capital := _untouched or _name.is_empty() or _name[-1] in " -"
	for index in _letters.size():
		_letters[index].text = LETTERS[index] if capital else LETTERS[index].to_lower()


func _update_hint() -> void:
	_hint.theme_type_variation = &"BrassLabel" if _warning.is_empty() else &"Label"
	if scale.y > 1.0:
		_hint.theme_type_variation = &"SmallLabel"
	if not _warning.is_empty():
		_hint.show_text(_warning)
		return
	var pick := ""
	if _erase.has_focus():
		pick = _erase.text.to_upper()
	elif not _done.has_focus():
		pick = "PICK"
	NamingBoard.show_name_hint(_hint, _untouched, _name.is_empty() and not _suggestion.is_empty(), pick)


## Handled before anything else in the game sees it, so that F types a letter
## and Backspace does not open the satchel.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if HeldKeys.is_too_early(event, _settling, _open_for):
		# Only a press after a pause is meant for what is shown now: pressing on waits longer.
		_settling = HeldKeys.SETTLE_SECONDS
		HeldKeys.let_go_first()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed:
			_on_key(event)
	elif event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if event.pressed:
			_on_pad_button(event.button_index)
	elif event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		var direction := _stick_direction(event)
		if direction != _stick and direction != Vector2i.ZERO:
			_move_focus(direction)
		_stick = direction


func _on_key(event: InputEventKey) -> void:
	match event.keycode if event.keycode != KEY_NONE else event.physical_keycode:
		KEY_LEFT:
			_move_focus(Vector2i.LEFT)
		KEY_RIGHT:
			_move_focus(Vector2i.RIGHT)
		KEY_UP:
			_move_focus(Vector2i.UP)
		KEY_DOWN:
			_move_focus(Vector2i.DOWN)
		KEY_BACKSPACE, KEY_DELETE:
			if not event.echo or (not _untouched and not _name.is_empty()):
				_delete()
		KEY_ENTER, KEY_KP_ENTER:
			# The key that closed a talk may still be held down.
			if not event.echo:
				_press_focused()
		_:
			var shortcut := event.meta_pressed or (event.ctrl_pressed and not event.alt_pressed)
			if event.unicode > 32 and event.unicode != 127 or event.unicode == KEY_SPACE:
				if not _untouched and not event.echo and not shortcut:
					_type(String.chr(event.unicode))
					# Enter then finishes, also after a walk through the letters.
					_done.grab_focus()


func _on_pad_button(button: JoyButton) -> void:
	match button:
		JOY_BUTTON_DPAD_LEFT:
			_move_focus(Vector2i.LEFT)
		JOY_BUTTON_DPAD_RIGHT:
			_move_focus(Vector2i.RIGHT)
		JOY_BUTTON_DPAD_UP:
			_move_focus(Vector2i.UP)
		JOY_BUTTON_DPAD_DOWN:
			_move_focus(Vector2i.DOWN)
		JOY_BUTTON_A:
			_press_focused()
		JOY_BUTTON_B:
			_delete()
		JOY_BUTTON_START:
			_finish()


func _press_focused() -> void:
	var button := get_viewport().gui_get_focus_owner() as Button
	if button != null and is_ancestor_of(button):
		button.pressed.emit()
	else:
		_done.grab_focus()


func _move_focus(direction: Vector2i) -> void:
	var from := get_viewport().gui_get_focus_owner()
	if from == null or not is_ancestor_of(from):
		_done.grab_focus()
		return
	var side := SIDE_LEFT
	if direction == Vector2i.RIGHT:
		side = SIDE_RIGHT
	elif direction == Vector2i.UP:
		side = SIDE_TOP
	elif direction == Vector2i.DOWN:
		side = SIDE_BOTTOM
	var next := from.find_valid_focus_neighbor(side)
	if next != null and is_ancestor_of(next):
		next.grab_focus()


## The stick as one of four directions, or zero near the middle.
func _stick_direction(event: InputEventJoypadMotion = null) -> Vector2i:
	var push := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if event != null and event.axis == JOY_AXIS_LEFT_X:
		push.x = event.axis_value
	elif event != null and event.axis == JOY_AXIS_LEFT_Y:
		push.y = event.axis_value
	if maxf(absf(push.x), absf(push.y)) <= STICK_THRESHOLD:
		return Vector2i.ZERO
	if absf(push.x) > absf(push.y):
		return Vector2i(int(signf(push.x)), 0)
	return Vector2i(0, int(signf(push.y)))


func _build_interface() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	_panel = PanelContainer.new()
	center.add_child(_panel)
	_column = VBoxContainer.new()
	_panel.add_child(_column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	_column.add_child(top)
	_portrait_frame = PanelContainer.new()
	_portrait_frame.theme_type_variation = &"WindowFrame"
	top.add_child(_portrait_frame)
	_portrait = InventoryScreen.make_picture(null)
	_portrait_frame.add_child(_portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 10)
	top.add_child(words)
	_question = _add_label(words, &"LargeBrassLabel")
	var line := PanelContainer.new()
	line.theme_type_variation = &"NoteFrame"
	words.add_child(line)
	_field = _add_label(line, &"HugeInkLabel")

	_grid = GridContainer.new()
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_column.add_child(_grid)
	for letter in LETTERS:
		var button := _add_button(_grid, letter)
		button.pressed.connect(func() -> void: _type(button.text))
		# In the compact layout Done can be closer than the letter to the left.
		if _letters.size() % COLUMNS != 0:
			var previous := _letters.back() as Button
			button.focus_neighbor_left = button.get_path_to(previous)
			previous.focus_neighbor_right = previous.get_path_to(button)
		_letters.append(button)

	_controls = HBoxContainer.new()
	_controls.add_theme_constant_override("separation", 8)
	_column.add_child(_controls)
	_add_button(_controls, "Space").pressed.connect(_type.bind(" "))
	_erase = _add_button(_controls, "Delete")
	_erase.pressed.connect(_delete)
	_done = _add_button(_controls, "Done")
	_done.pressed.connect(_finish)
	for button: Button in _controls.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint = _add_label(_column, &"BrassLabel")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _arrange() -> void:
	var upright := Upright.is_upright(get_viewport_rect().size)
	LargeLetters.fill_window(self, 1.0 if upright else LargeLetters.LARGER)
	var compact := scale.y > 1.0
	_update_hint()
	_panel.theme_type_variation = &"LeatherFrame" if compact else &"MenuFrame"
	_column.add_theme_constant_override("separation", 3 if compact else 14)
	_grid.add_theme_constant_override("v_separation", 4 if compact else 8)
	_field.theme_type_variation = &"InkLabel" if compact else &"HugeInkLabel"
	_question.theme_type_variation = &"SmallLabel" if compact else &"LargeBrassLabel"
	InventoryScreen.set_picture(_portrait, _portrait.texture)
	if compact and _portrait.texture != null:
		_portrait.custom_minimum_size = _portrait.texture.get_size()
	for button: Button in _letters + _controls.get_children():
		button.theme_type_variation = &"CompactKey" if compact else &"ChoiceButton"
		button.custom_minimum_size = Vector2(56, 48) if compact else KEY_SIZE
		if upright and button in _letters:
			button.custom_minimum_size = KEY_SIZE_UPRIGHT


func _add_label(parent: Control, look: StringName) -> PromptLabel:
	var label := PromptLabel.new()
	label.theme_type_variation = look
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.focus_entered.connect(_update_hint)
	button.text = text
	button.custom_minimum_size = KEY_SIZE
	button.theme_type_variation = &"ChoiceButton"
	parent.add_child(button)
	return button
