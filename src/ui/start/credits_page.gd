class_name CreditsPage
extends Control
## Who made what is in the game, and the licences of the work of others: NOTICES.txt, then
## the licence texts that the engine carries for itself and its parts. It covers the start
## menu while it is open. Up and down, the stick and the wheel scroll; Escape, B, Enter and
## the button at the foot close it.

signal closed

const NOTICES := "res://NOTICES.txt"
const LETTERS := "res://assets/fonts/OFL.txt"
const MARGIN := 48
## How far a key moves the text, and the stick in a second.
const STEP := 60
const STICK_SPEED := 900.0
const STICK_THRESHOLD := 0.3

var _scroll := ScrollContainer.new()
var _words := InventoryScreen.make_label(&"Label")
var _back := Button.new()


## Everything the page shows. scripts/licences.gd writes the same beside the public page.
static func text() -> String:
	var parts: PackedStringArray = [
		FileAccess.get_file_as_string(NOTICES).strip_edges(),
		_heading("Godot Engine"), Engine.get_license_text().strip_edges(),
		_heading("Galmuri, changed: only the letters that the game needs, as pictures"),
		FileAccess.get_file_as_string(LETTERS).strip_edges(),
		_heading("Parts of Godot Engine by others"),
	]
	for component in Engine.get_copyright_info():
		var lines: PackedStringArray = [component.name]
		for part: Dictionary in component.parts:
			for owner: String in part.copyright:
				lines.append("  (c) " + owner)
			lines.append("  Licence: " + part.license)
		parts.append("\n".join(lines))
	var licences := Engine.get_license_info()
	for licence: String in licences:
		parts.append_array([_heading("Licence: " + licence), licences[licence].strip_edges()])
	return "\n\n".join(parts) + "\n"


static func _heading(words: String) -> String:
	return "%s\n%s" % [words, "=".repeat(words.length())]


func _init() -> void:
	name = "Credits"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"MenuFrame"
	add_child(plate)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	plate.add_child(column)
	var title := InventoryScreen.make_label(&"LargeLabel")
	title.text = "Credits"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_words)
	_back.text = "Back"
	_back.theme_type_variation = &"LargeButton"
	_back.custom_minimum_size.y = MenuList.ROW_HEIGHT
	_back.pressed.connect(close)
	column.add_child(_back)
	hide()


func open() -> void:
	if _words.text.is_empty():
		_words.text = text()
	_scroll.scroll_vertical = 0
	show()
	_back.grab_focus()


func close() -> void:
	if not visible:
		return
	Sound.play(&"menu/confirm")
	hide()
	closed.emit()


func is_open() -> bool:
	return visible


## The words that are shown, for tests.
func shown_text() -> String:
	return _words.text


func _process(delta: float) -> void:
	if not visible:
		return
	var stick := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(stick) > STICK_THRESHOLD:
		_scroll.scroll_vertical += roundi(stick * STICK_SPEED * delta)


## Before the menu's list, which would take every key.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if (
			event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
			or event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")
		):
			close()
		elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
			_scroll.scroll_vertical -= STEP
		elif event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
			_scroll.scroll_vertical += STEP
