class_name ReportForm
extends Control
## The window of a bug report: one line on what goes along, a field for the player's words
## and Send or Save. It lies over everything else and takes every press while it is open.

signal send_requested(words: String)
signal save_requested(words: String)
signal closed

const TITLE := "Something is wrong"
const GOES_ALONG := "Goes along: the state of the game, the last minutes of presses, a picture."
const WITHOUT_PICTURE := "Goes along: the state of the game and the last minutes of presses."
const PLACEHOLDER := "What happened? (you may leave this empty)"
const SHADE := Color(0.04, 0.09, 0.08, 0.78)
## The ink of the theme's fields, lighter, so that it reads as a hint on their paper.
const HINT_INK := Color(0.16862746, 0.12941177, 0.105882354, 0.6)
const WIDTH := 760
const UPRIGHT_WIDTH := 640

var field: LineEdit
var send_button: Button
var save_button: Button
var back_button: Button
var status: Label
var _panel: PanelContainer
var _along: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	_build()
	hide()


## `can_send` shows Send beside Save; `has_picture` says whether a picture goes along.
func open(can_send: bool, has_picture: bool) -> void:
	field.text = ""
	status.text = ""
	_along.text = GOES_ALONG if has_picture else WITHOUT_PICTURE
	# A finger needs more room than a mouse, and Prompts knows which is used.
	for control: Control in [field, send_button, save_button, back_button]:
		control.custom_minimum_size.y = FingerSize.least(self, 56)
	send_button.visible = can_send
	send_button.disabled = false
	save_button.disabled = false
	show()
	# A keyboard writes at once; a gamepad or a finger goes to the buttons first, and a
	# finger that touches the field brings the keyboard of the phone.
	if Prompts.device == Prompts.Device.KEYS:
		field.grab_focus()
	else:
		(send_button if can_send else save_button).grab_focus()


func tell(words: String) -> void:
	status.text = words


func close() -> void:
	field.release_focus()
	hide()
	closed.emit()


## Back closes the window. Everything else stays here.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
	elif event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
		get_viewport().set_input_as_handled()
		close()


func _build() -> void:
	var shade := ColorRect.new()
	shade.color = SHADE
	shade.mouse_filter = MOUSE_FILTER_STOP
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_panel = PanelContainer.new()
	_panel.theme_type_variation = &"MenuFrame"
	center.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	_panel.add_child(column)
	var title := InventoryScreen.make_label(&"TitleBrassLabel")
	title.text = TITLE
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_along = InventoryScreen.make_label(&"Label")
	_along.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_along.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_along)
	field = LineEdit.new()
	field.name = "Words"
	field.max_length = ReportFormat.MOST_WORDS
	field.placeholder_text = PLACEHOLDER
	field.add_theme_color_override("font_placeholder_color", HINT_INK)
	field.virtual_keyboard_enabled = true
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	field.custom_minimum_size.y = FingerSize.least(self, 56)
	field.text_submitted.connect(func(_text: String) -> void:
		(send_button if send_button.visible else save_button).grab_focus()
	)
	column.add_child(field)
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	send_button = _add_button(row, "Send", "Send")
	send_button.pressed.connect(func() -> void: send_requested.emit(field.text))
	save_button = _add_button(row, "Save", "Save as a File")
	save_button.pressed.connect(func() -> void: save_requested.emit(field.text))
	back_button = _add_button(row, "Back", "Back to the Game")
	back_button.pressed.connect(close)
	status = InventoryScreen.make_label(&"BrassLabel")
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	Upright.follow(self, _arrange)


func _arrange(upright: bool) -> void:
	_panel.custom_minimum_size.x = UPRIGHT_WIDTH if upright else WIDTH
	var row := send_button.get_parent() as BoxContainer
	row.vertical = upright


func _add_button(parent: Control, id: String, text: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = text
	button.theme_type_variation = &"ChoiceButton"
	button.custom_minimum_size.y = FingerSize.least(self, 56)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
