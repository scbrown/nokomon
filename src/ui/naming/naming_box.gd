class_name NamingBox
extends Control
## Asks for a name: the familiar's, and any creature's.
##
##     var given: String = await naming.ask("What will you call it?", "Wick", portrait)
##
## Names can be typed, or put together from the letters on the screen with the
## arrow keys, a gamepad, the mouse or touch. The suggestion is replaced by the
## first letter. While the box is open nothing else gets a key; the caller keeps
## the player from walking.

signal _answered(given: String)

const MAX_LENGTH := 12
const COLUMNS := 9
const LETTERS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ'"
const IRON := Color("#172422")
const FOREST := Color("#1d5948")
const TEXT := Color(0.94, 0.86, 0.65)
const BRASS := Color(0.94, 0.79, 0.43)
const WARNING := Color("#edbd60")
## The canvas is 1280 x 720, so a 640 x 360 window shows these at half size.
const TEXT_SIZE := 28
const HINT_SIZE := 22
const KEY_SIZE := Vector2(80, 60)
const PORTRAIT_SCALE := 3
const STICK_THRESHOLD := 0.5
const HINTS: Array[String] = [
	"TYPE, OR PICK LETTERS WITH THE ARROWS AND {ui_accept}",
	"{move}  MOVE    {ui_accept}  PICK    {ui_cancel}  DELETE    START  DONE",
	"TAP THE LETTERS, THEN DONE",
]

var _name := ""
## The suggestion still stands and the next letter replaces it.
var _untouched := false
var _question: Label
var _portrait: TextureRect
var _field: Label
var _hint: PromptLabel
var _letters: Array[Button] = []
var _done: Button
## Which way the stick was last pushed.
var _stick := Vector2i.ZERO


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	hide()


## Returns the name, never empty and never longer than MAX_LENGTH.
func ask(question: String, suggestion := "", portrait: Texture2D = null) -> String:
	assert(not visible)
	_question.text = question
	_portrait.texture = portrait
	_portrait.visible = portrait != null
	if portrait != null:
		_portrait.custom_minimum_size = portrait.get_size() * PORTRAIT_SCALE
	_name = suggestion.left(MAX_LENGTH)
	_untouched = not _name.is_empty()
	_stick = _stick_direction()
	_show_name()
	show()
	_done.grab_focus()
	var given: String = await _answered
	hide()
	return given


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
	_name = "" if _untouched else _name.left(-1)
	_untouched = false
	_show_name()


func _finish() -> void:
	var given := _name.strip_edges()
	if given.is_empty():
		_show_name("It needs a name of at least one letter.")
		return
	_answered.emit(given)


func _show_name(warning := "") -> void:
	_field.text = _name if _untouched or _name.length() >= MAX_LENGTH else _name + "_"
	_field.add_theme_color_override("font_color", BRASS if _untouched else TEXT)
	if warning.is_empty():
		_hint.show_prompt(HINTS[0], HINTS[1], HINTS[2])
	else:
		_hint.show_text(warning)
	_hint.add_theme_color_override("font_color", BRASS if warning.is_empty() else WARNING)
	# Capitals only where a word starts, as names are written.
	var capital := _untouched or _name.is_empty() or _name[-1] in " -"
	for index in _letters.size():
		_letters[index].text = LETTERS[index] if capital else LETTERS[index].to_lower()


## Handled before anything else in the game sees it, so that F types a letter
## and Backspace does not open the satchel.
func _input(event: InputEvent) -> void:
	if not visible:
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
			_delete()
		KEY_ENTER, KEY_KP_ENTER:
			# The key that closed a talk may still be held down.
			if not event.echo:
				_press_focused()
		_:
			var shortcut := event.meta_pressed or (event.ctrl_pressed and not event.alt_pressed)
			if event.unicode > 32 and event.unicode != 127 or event.unicode == KEY_SPACE:
				if not event.echo and not shortcut:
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
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style(IRON, BRASS, 3, 20))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	column.add_child(top)
	_portrait = TextureRect.new()
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait.stretch_mode = TextureRect.STRETCH_SCALE
	top.add_child(_portrait)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_theme_constant_override("separation", 10)
	top.add_child(words)
	_question = _add_label(words, BRASS, HINT_SIZE)
	_field = _add_label(words, TEXT, 40)
	_field.add_theme_stylebox_override("normal", _style(FOREST, BRASS, 2, 8))

	var letters := GridContainer.new()
	letters.columns = COLUMNS
	letters.add_theme_constant_override("h_separation", 8)
	letters.add_theme_constant_override("v_separation", 8)
	column.add_child(letters)
	for letter in LETTERS:
		var button := _add_button(letters, letter)
		button.pressed.connect(func() -> void: _type(button.text))
		_letters.append(button)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	_add_button(row, "Space").pressed.connect(_type.bind(" "))
	_add_button(row, "Delete").pressed.connect(_delete)
	_done = _add_button(row, "Done")
	_done.pressed.connect(_finish)
	for button: Button in row.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint = _add_label(column, BRASS, HINT_SIZE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _add_label(parent: Control, color: Color, font_size: int) -> PromptLabel:
	var label := PromptLabel.new()
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _add_button(parent: Control, text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = KEY_SIZE
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_stylebox_override("normal", _style(IRON, FOREST, 2, 6))
	button.add_theme_stylebox_override("hover", _style(FOREST, FOREST, 2, 6))
	button.add_theme_stylebox_override("pressed", _style(FOREST, BRASS, 4, 6))
	button.add_theme_stylebox_override("focus", _style(FOREST, BRASS, 4, 6))
	parent.add_child(button)
	return button


func _style(color: Color, border: Color, width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(margin)
	return style
