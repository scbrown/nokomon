class_name ReportForm
extends Control
## The window of a bug report: one line on what goes along, a field for the player's words
## and Send or Save. It lies over everything else and takes every press while it is open.
##
## It shows the page's answer too, when the page did not keep the report: its reply in full,
## with Send without the Words, or Save as a File for a report the page never takes.

signal send_requested(words: String)
signal save_requested(words: String)
signal send_without_words_requested
signal closed

const TITLE := "Something is wrong"
const GOES_ALONG := "Goes along: the state of the game, the last minutes of presses, a picture."
const WITHOUT_PICTURE := "Goes along: the state of the game and the last minutes of presses."
## Short enough for the field of an upright phone; the hint above says the rest, wrapped.
const PLACEHOLDER := "What happened?"
const HINT := "Write what happened, or leave it empty."
const WITHOUT_WORDS := "Send without the Words"
## The reply takes at most this part of the window's height, and scrolls beyond it.
const REPLY_SHARE := 0.4
const SHADE := Color(0.04, 0.09, 0.08, 0.78)
## The ink of the theme's fields, lighter, so that it reads as a hint on their paper.
const HINT_INK := Color(0.16862746, 0.12941177, 0.105882354, 0.6)
const WIDTH := 760
const UPRIGHT_WIDTH := 640

var field: LineEdit
var hint: Label
## The page's reply to a blocked report, as plain text: a Label shows no markup.
var reply: Label
var without_words_button: Button
var send_button: Button
var save_button: Button
var back_button: Button
var status: Label
var _panel: PanelContainer
var _along: Label
var _reply_box: ScrollContainer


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
	for control: Control in [field, send_button, save_button, back_button, without_words_button]:
		control.custom_minimum_size.y = FingerSize.least(self, 56)
	for control: Control in [field, hint, save_button, _along]:
		control.show()
	_reply_box.hide()
	without_words_button.hide()
	send_button.visible = can_send
	send_button.disabled = false
	save_button.disabled = false
	without_words_button.disabled = false
	show()
	# A keyboard writes at once; a gamepad or a finger goes to the buttons first, and a
	# finger that touches the field brings the keyboard of the phone.
	if Prompts.device == Prompts.Device.KEYS:
		field.grab_focus()
	else:
		(send_button if can_send else save_button).grab_focus()


func tell(words: String) -> void:
	status.text = words


## The window as it opens for a report that waited and was answered at this start.
func open_answer(outcome: ReportSending.Outcome, words: String) -> void:
	open(false, false)
	show_answer(outcome, words)


## The page kept nothing: BLOCKED shows its reply and offers to send without the words,
## REFUSED, UNKNOWN and UNSENT offer the file.
func show_answer(outcome: ReportSending.Outcome, words: String) -> void:
	for control: Control in [field, hint, send_button, _along]:
		control.hide()
	if outcome == ReportSending.Outcome.BLOCKED:
		save_button.hide()
		reply.text = words
		_reply_box.show()
		without_words_button.show()
		without_words_button.disabled = false
		tell(ReportSending.BLOCKED_TELL)
		without_words_button.grab_focus()
		_fit_reply.call_deferred()
	else:
		_reply_box.hide()
		without_words_button.hide()
		save_button.show()
		save_button.disabled = false
		match outcome:
			ReportSending.Outcome.UNSENT:
				tell(ReportSending.NO_SPACE)
			ReportSending.Outcome.UNKNOWN:
				tell(ReportSending.UNCERTAIN)
			_:
				tell(ReportSending.REFUSED_TELL)
		save_button.grab_focus()


## The page kept it: nothing is sent twice.
func show_kept() -> void:
	send_button.disabled = true
	without_words_button.hide()
	tell(ReportSending.SENT)
	(save_button if save_button.visible else back_button).grab_focus()


## As high as the reply, but at most REPLY_SHARE of the window; beyond that it scrolls.
func _fit_reply() -> void:
	_reply_box.custom_minimum_size.y = 0
	await get_tree().process_frame
	var most := get_viewport_rect().size.y * REPLY_SHARE
	_reply_box.custom_minimum_size.y = minf(reply.get_combined_minimum_size().y, most)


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
	hint = InventoryScreen.make_label(&"Label")
	hint.name = "Hint"
	hint.text = HINT
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)
	column.add_child(field)
	_reply_box = ScrollContainer.new()
	_reply_box.name = "Reply"
	_reply_box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reply_box.hide()
	column.add_child(_reply_box)
	reply = InventoryScreen.make_label(&"Label")
	reply.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reply_box.add_child(reply)
	var row := BoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	send_button = _add_button(row, "Send", "Send")
	send_button.pressed.connect(func() -> void: send_requested.emit(field.text))
	without_words_button = _add_button(row, "SendWithoutWords", WITHOUT_WORDS)
	without_words_button.pressed.connect(func() -> void: send_without_words_requested.emit())
	without_words_button.hide()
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
