class_name ListeningBox
extends Control
## What the familiar hears from the very old ones, as it sees it: pictures, one after the
## other, and then one plain word. Sometimes the player shows a picture in return.
##
##     await box.show_pictures(portrait, [&"water_pool", &"crown"], "After?")
##     var index: int = await box.choose(portrait, [&"silence", &"person"], "After?")
##
## While it is open nothing else gets a key; the caller keeps the player from walking.

signal _answered(index: int)

const PICTURE := "old_%s"
const STICK_THRESHOLD := 0.5
const MARGIN := 120
const MARGIN_UPRIGHT := 24
const GAP := 12
const FROM_EDGE := 24
## Below the line with the hint.
const FROM_TOP := 108
## Around a picture that can be chosen.
const FRAME := Vector2(18, 18)
const STEPS: Dictionary[StringName, int] = {
	&"move_left": -1, &"ui_left": -1, &"move_up": -1, &"ui_up": -1,
	&"move_right": 1, &"ui_right": 1, &"move_down": 1, &"ui_down": 1,
}

## Set it before opening, where the talk would hide those whom it is about.
var is_at_top := false

var _panel: PanelContainer
## The portrait beside the pictures, or above them in an upright window.
var _row: BoxContainer
var _portrait: TextureRect
var _pictures: HBoxContainer
var _word: Label
var _hint: PromptLabel
## How many of the pictures are to be seen by now.
var _shown := 0
var _is_choosing := false
## Which way the stick was last pushed: -1, 0 or 1.
var _stick := 0
## Seconds until it takes a confirming key, see HeldKeys.
var _settling := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_interface()
	Upright.follow(self, _arrange)
	hide()


## One picture for each press of the key, and the word with the last of them.
func show_pictures(portrait: Texture2D, pictures: Array[StringName], word: String) -> void:
	_open(portrait, word)
	for id in pictures:
		var picture := _picture_of(id)
		# All of them have their place from the beginning, so nothing jumps.
		picture.modulate.a = 0.0
		_pictures.add_child(picture)
	_hint.show_prompt("{interact}  LOOK ON", "", "TAP  LOOK ON")
	_shown = 0
	_show_next()
	while await _answered == -1 and _shown < pictures.size():
		_show_next()
	_close()


## Returns which picture the player has shown in return.
func choose(portrait: Texture2D, pictures: Array[StringName], word: String) -> int:
	_open(portrait, word)
	_is_choosing = true
	_settling = HeldKeys.SETTLE_SECONDS
	for index in pictures.size():
		var picture := _picture_of(pictures[index])
		var button := Button.new()
		button.theme_type_variation = &"CardButton"
		button.custom_minimum_size = picture.custom_minimum_size + FRAME
		button.pressed.connect(_answered.emit.bind(index))
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(FRAME.x / 2.0))
		button.add_child(picture)
		_pictures.add_child(button)
	_word.modulate.a = 1.0
	_hint.show_prompt(
		"{move_left} / {move_right}  SELECT    {interact}  SHOW IT", "{move}  SELECT    {interact}  SHOW IT", "TAP  SHOW IT"
	)
	(_pictures.get_child(0) as Button).grab_focus()
	var picked: int = await _answered
	Sound.play(&"menu/confirm")
	_is_choosing = false
	_close()
	return picked


func _open(portrait: Texture2D, word: String) -> void:
	assert(not visible)
	InventoryScreen.set_picture(_portrait, portrait)
	_word.text = word
	_word.modulate.a = 0.0
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_X))
	_settling = 0.0
	HeldKeys.let_go_first()
	_panel.set_anchors_preset(Control.PRESET_TOP_WIDE if is_at_top else Control.PRESET_BOTTOM_WIDE)
	_panel.grow_vertical = Control.GROW_DIRECTION_END if is_at_top else Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = FROM_TOP if is_at_top else -FROM_EDGE
	_panel.offset_bottom = _panel.offset_top
	_arrange(_row.vertical)
	show()


func _close() -> void:
	for child in _pictures.get_children():
		_pictures.remove_child(child)
		child.queue_free()
	hide()


func _show_next() -> void:
	(_pictures.get_child(_shown) as Control).modulate.a = 1.0
	_shown += 1
	if _shown == _pictures.get_child_count():
		_word.modulate.a = 1.0
	Sound.play(&"menu/talk")


func _process(delta: float) -> void:
	_settling = maxf(0.0, _settling - delta)


## Handled before anything else in the game sees it, so that no key opens the satchel.
func _input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	get_viewport().set_input_as_handled()
	if event is InputEventJoypadMotion:
		if event.axis != JOY_AXIS_LEFT_X:
			return
		var direction := _stick_direction(event.axis_value)
		if direction != _stick:
			_select(direction)
		_stick = direction
	elif HeldKeys.is_confirming(event):
		if _settling > 0.0:
			HeldKeys.let_go_first()
		else:
			_answered.emit(_selected())
	else:
		for action in STEPS:
			if event.is_action_pressed(action, true):
				_select(STEPS[action])
				return


## A click or tap anywhere looks on. Pictures to choose from are buttons.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not _is_choosing:
			_answered.emit(-1)


func _select(step: int) -> void:
	if _is_choosing and step != 0:
		(_pictures.get_child(wrapi(_selected() + step, 0, _pictures.get_child_count())) as Button).grab_focus()


## The picture with the focus, or -1 while there is nothing to choose.
func _selected() -> int:
	if not _is_choosing:
		return -1
	for button: Button in _pictures.get_children():
		if button.has_focus():
			return button.get_index()
	return 0


func _stick_direction(value: float) -> int:
	return int(signf(value)) if absf(value) > STICK_THRESHOLD else 0


static func _picture_of(id: StringName) -> TextureRect:
	return InventoryScreen.make_picture(WorldArt.generated(PICTURE % id))


func _build_interface() -> void:
	_panel = PanelContainer.new()
	_panel.add_to_group(NoticeLine.BOXES)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.theme_type_variation = &"MenuFrame"
	add_child(_panel)
	_row = BoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 21)
	_panel.add_child(_row)
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"WindowFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_row.add_child(frame)
	_portrait = InventoryScreen.make_picture(null)
	frame.add_child(_portrait)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 10)
	_row.add_child(column)
	_pictures = HBoxContainer.new()
	_pictures.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pictures.add_theme_constant_override("separation", GAP)
	column.add_child(_pictures)
	_word = InventoryScreen.make_label(&"LargeBrassLabel")
	column.add_child(_word)
	_hint = PromptLabel.new()
	_hint.theme_type_variation = &"BrassLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_hint)


func _arrange(upright: bool) -> void:
	_row.vertical = upright
	_panel.offset_left = MARGIN_UPRIGHT if upright else MARGIN
	_panel.offset_right = -_panel.offset_left
