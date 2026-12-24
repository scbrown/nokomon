class_name MenuList
extends VBoxContainer
## The large buttons of the start menu and the pause menu, for keys, gamepad,
## mouse and touch.
##
##     list.show_options({&"resume": "Resume", MenuList.FULL_SCREEN: ""})
##     list.picked.connect(...)
##
## While the list is visible nothing else in the game gets a key.

signal picked(id: StringName)
## Escape, B or Start: back to where the player came from.
signal cancelled

## This option is done here: it changes the window and its own words.
const FULL_SCREEN := &"full_screen"
## So is this one: less flicker and movement.
const CALM_VIEW := &"calm_view"
const ROW_HEIGHT := 63
const STICK_THRESHOLD := 0.5

var _buttons: Dictionary[StringName, Button] = {}
## Which way the stick was last pushed: -1, 0 or 1.
var _stick := 0


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	get_window().size_changed.connect(_name_full_screen)


## ID -> words, from the top. The first option has the focus.
func show_options(options: Dictionary[StringName, String]) -> void:
	for button: Button in _buttons.values():
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	for id in options:
		var button := Button.new()
		button.text = options[id]
		button.custom_minimum_size.y = ROW_HEIGHT
		button.theme_type_variation = &"LargeButton"
		button.pressed.connect(_pick.bind(id))
		add_child(button)
		_buttons[id] = button
	_name_full_screen()
	_name_calm_view()
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	(_buttons.values()[0] as Button).grab_focus()


func has_option(id: StringName) -> bool:
	return _buttons.has(id)


func option_text(id: StringName) -> String:
	return _buttons[id].text


func _pick(id: StringName) -> void:
	if id == FULL_SCREEN:
		get_window().mode = Window.MODE_WINDOWED if _is_full_screen() else Window.MODE_FULLSCREEN
		_name_full_screen()
	elif id == CALM_VIEW:
		CalmView.turn()
		_name_calm_view()
	else:
		picked.emit(id)


func _is_full_screen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


## The player can also leave the full screen without this menu.
func _name_full_screen() -> void:
	if has_option(FULL_SCREEN):
		_buttons[FULL_SCREEN].text = "Leave Full Screen" if _is_full_screen() else "Full Screen"


func _name_calm_view() -> void:
	if has_option(CALM_VIEW):
		_buttons[CALM_VIEW].text = "Less Movement: %s" % ("On" if CalmView.is_on else "Off")


## Before the focused button sees them, so that every key works the same way.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadMotion:
		get_viewport().set_input_as_handled()
		if event.axis == JOY_AXIS_LEFT_Y:
			var direction := _stick_direction(event.axis_value)
			if direction != _stick:
				_move(direction)
			_stick = direction
	elif event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_accept"):
			_pick(_buttons.keys()[_selected()])
		elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			cancelled.emit()
		elif event.is_action_pressed("move_up", true) or event.is_action_pressed("ui_up", true):
			_move(-1)
		elif event.is_action_pressed("move_down", true) or event.is_action_pressed("ui_down", true):
			_move(1)


func _move(step: int) -> void:
	var buttons := _buttons.values()
	(buttons[wrapi(_selected() + step, 0, buttons.size())] as Button).grab_focus()


func _selected() -> int:
	return maxi(_buttons.values().find(get_viewport().gui_get_focus_owner()), 0)


func _stick_direction(value: float) -> int:
	return int(signf(value)) if absf(value) > STICK_THRESHOLD else 0
