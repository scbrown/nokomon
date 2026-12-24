class_name DialogueBox
extends Control
## The one box for talking and choosing.
##
##     await dialogue.say("Doctor", ["First line.", "Second line."])
##     var index: int = await dialogue.choose("Which way?", ["Town", "Pool"])
##     var name: String = await dialogue.ask("What is its name?", "Wick")
##
## A call made while the box is open waits for its turn.

signal opened
signal closed
## The player moved on from a line (-1) or picked an option.
signal _answered(index: int)

const IRON := Color("#172422")
const FOREST := Color("#1d5948")
const SHADOW := Color(0.05, 0.08, 0.07)
const TEXT := Color(0.94, 0.86, 0.65)
const BRASS := Color(0.94, 0.79, 0.43)
## The canvas is 1280 x 720, so a 640 x 360 window shows these at half size.
const TEXT_SIZE := 28
const HINT_SIZE := 22
const STICK_THRESHOLD := 0.5
const NAME_LENGTH := 12

var _speaker: Label
var _message: Label
var _options: VBoxContainer
var _entry: LineEdit
var _board: NamingBoard
var _hint: PromptLabel
## Which way the stick was last pushed: -1, 0 or 1.
var _stick := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	hide()


func say(speaker: String, lines: PackedStringArray) -> void:
	await _open()
	_speaker.text = speaker
	_speaker.show()
	_hint.show_prompt("{interact}  CONTINUE", "", "TAP  CONTINUE")
	for line in lines:
		_message.text = line
		await _answered
	_close()


## Returns the index of the option the player picked. There is no way to cancel,
## so offer one as an option where the player may change their mind.
func choose(question: String, options: PackedStringArray) -> int:
	assert(not options.is_empty())
	await _open()
	_speaker.hide()
	_message.text = question
	_hint.show_prompt(
		"{move_up} / {move_down}  SELECT    {interact}  CHOOSE", "{move}  SELECT    {interact}  CHOOSE", "TAP  CHOOSE"
	)
	for index in options.size():
		_add_option(options[index], index)
	(_options.get_child(0) as Button).grab_focus()
	var picked: int = await _answered
	for button in _options.get_children():
		_options.remove_child(button)
		button.queue_free()
	_close()
	return picked


## Returns the name the player wrote with the keyboard or the letters below, or `suggestion` when they left it empty.
func ask(question: String, suggestion: String) -> String:
	await _open()
	_speaker.hide()
	_message.text = question
	_hint.show_prompt(
		"TYPE, OR PICK LETTERS    {ui_accept}  DONE",
		"{move}  MOVE    {ui_accept}  PICK    {ui_cancel}  DELETE    START  DONE",
		"TAP THE LETTERS, THEN DONE"
	)
	_entry.text = suggestion
	_entry.show()
	_board.open()
	_entry.grab_focus()
	_entry.edit()
	_entry.select_all()
	await _answered
	var answer := _entry.text.strip_edges()
	_entry.hide()
	_board.hide()
	_close()
	return answer if not answer.is_empty() else suggestion


func _open() -> void:
	while visible:
		await closed
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	show()
	opened.emit()


func _close() -> void:
	hide()
	closed.emit()


## Keys and gamepad. Handled before the focused button sees them, so that every
## key works the same way for lines and for options.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if _entry.visible:
		_input_while_typing(event)
		return
	var step := 0
	if event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_Y:
			return
		var direction := _stick_direction(event.axis_value)
		if direction != _stick:
			step = direction
		_stick = direction
	elif event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_answered.emit(_selected_option())
		return
	elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
		step = -1
	elif event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
		step = 1
	else:
		return
	get_viewport().set_input_as_handled()
	if step != 0 and _options.get_child_count() > 0:
		var index := wrapi(_selected_option() + step, 0, _options.get_child_count())
		(_options.get_child(index) as Button).grab_focus()


## Every key writes, apart from these. A gamepad moves on the board of letters.
func _input_while_typing(event: InputEvent) -> void:
	if _board.handle(event):
		get_viewport().set_input_as_handled()
		return
	var is_done := event.is_action_pressed("ui_text_submit")
	if is_done:
		_answered.emit(-1)
	if is_done or event.is_action("ui_cancel") or event.is_action("ui_focus_next") or event.is_action("ui_focus_prev"):
		get_viewport().set_input_as_handled()


## A click or tap anywhere moves on from a line. Options are buttons.
func _gui_input(event: InputEvent) -> void:
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if clicked and _options.get_child_count() == 0 and not _entry.visible:
		accept_event()
		_answered.emit(-1)


## The option with the focus, or -1 while a line is shown.
func _selected_option() -> int:
	for button: Button in _options.get_children():
		if button.has_focus():
			return button.get_index()
	return mini(_options.get_child_count(), 1) - 1


func _stick_direction(value: float) -> int:
	return int(signf(value)) if absf(value) > STICK_THRESHOLD else 0


func _build_interface() -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_bottom = -24
	panel.offset_top = -24
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(IRON, BRASS, 3, 20))
	add_child(panel)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	_speaker = _add_label(column, BRASS, HINT_SIZE)
	_message = _add_label(column, TEXT, TEXT_SIZE)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.custom_minimum_size.y = 84
	_options = VBoxContainer.new()
	_options.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_options.add_theme_constant_override("separation", 8)
	column.add_child(_options)
	_entry = LineEdit.new()
	_entry.max_length = NAME_LENGTH
	_entry.context_menu_enabled = false
	# On a touch screen the letters below are enough.
	_entry.virtual_keyboard_enabled = false
	_entry.custom_minimum_size.y = 56
	_entry.add_theme_font_size_override("font_size", TEXT_SIZE)
	_entry.add_theme_color_override("font_color", TEXT)
	_entry.add_theme_stylebox_override("normal", _style(FOREST, BRASS, 4, 10))
	_entry.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_entry.hide()
	column.add_child(_entry)
	_board = NamingBoard.new(_style(IRON, FOREST, 2, 6), _style(FOREST, BRASS, 4, 6), TEXT)
	_board.entry = _entry
	_board.done.connect(_answered.emit.bind(-1))
	_board.hide()
	column.add_child(_board)
	_hint = _add_label(column, BRASS, HINT_SIZE)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT


func _add_label(parent: Control, color: Color, font_size: int) -> PromptLabel:
	var label := PromptLabel.new()
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", SHADOW)
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func _add_option(text: String, index: int) -> void:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 56
	button.add_theme_font_size_override("font_size", TEXT_SIZE)
	button.add_theme_color_override("font_color", TEXT)
	button.add_theme_stylebox_override("normal", _style(IRON, FOREST, 2, 10))
	button.add_theme_stylebox_override("hover", _style(FOREST, FOREST, 2, 10))
	button.add_theme_stylebox_override("pressed", _style(FOREST, BRASS, 4, 10))
	button.add_theme_stylebox_override("focus", _style(FOREST, BRASS, 4, 10))
	button.pressed.connect(_answered.emit.bind(index))
	_options.add_child(button)


func _style(color: Color, border: Color, width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(margin)
	return style
