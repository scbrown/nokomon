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
## The sound settings take the place of the options, or give it back.
signal sound_shown(is_shown: bool)

## These options are done here: each changes something and its own words.
const FULL_SCREEN := &"full_screen"
const SHAKING := &"shaking"
## And this one: it shows how loud everything is, and leads back.
const SOUND := &"sound"
const SOUND_OFF := &"sound_off"
const SOUND_BACK := &"sound_back"
const ROW_HEIGHT := 63
const STICK_THRESHOLD := 0.5

var _buttons: Dictionary[StringName, Button] = {}
## What the list showed before the sound settings; empty while they are not shown.
var _before_sound: Dictionary[StringName, String] = {}
## Which way the stick was last pushed: -1, 0 or 1.
var _stick := 0


func _ready() -> void:
	add_theme_constant_override("separation", 9)
	get_window().size_changed.connect(_name_full_screen)


## ID -> words, from the top. The first option has the focus, unless `focused` is one of them.
func show_options(options: Dictionary[StringName, String], focused := &"") -> void:
	for button: Button in _buttons.values():
		remove_child(button)
		button.queue_free()
	_buttons.clear()
	for id in options:
		if id == FULL_SCREEN and not PixelView.has_full_screen():
			continue
		var button := Button.new()
		button.text = options[id]
		button.custom_minimum_size.y = ROW_HEIGHT
		button.theme_type_variation = &"LargeButton"
		button.pressed.connect(_pick.bind(id))
		add_child(button)
		_buttons[id] = button
	_name_full_screen()
	_name_sound()
	_name_shaking()
	_stick = _stick_direction(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	(_buttons.get(focused, _buttons.values()[0]) as Button).grab_focus()


## The option that has the focus.
func selected_option() -> StringName:
	return _buttons.keys()[_selected()]


## Move to this option, if there is one.
func focus(id: StringName) -> void:
	if has_option(id):
		_buttons[id].grab_focus()


func has_option(id: StringName) -> bool:
	return _buttons.has(id)


func option_text(id: StringName) -> String:
	return _buttons[id].text


func _pick(id: StringName) -> void:
	Sound.play(&"menu/confirm")
	if id == SOUND:
		_open_sound()
	elif id == SOUND_BACK:
		_close_sound()
	elif id == SOUND_OFF or SoundSettings.KINDS.has(id):
		_turn_sound(id)
	elif id == FULL_SCREEN:
		PixelView.show_full_screen(get_window(), not _is_full_screen())
		_name_full_screen()
	elif id == SHAKING:
		Settings.set_shaking_and_flashes(not Settings.shaking_and_flashes)
		_name_shaking()
	else:
		picked.emit(id)


func _open_sound() -> void:
	var before: Dictionary[StringName, String] = {}
	for id in _buttons:
		before[id] = option_text(id)
	var options: Dictionary[StringName, String] = {}
	for kind in SoundSettings.KINDS:
		if kind != SoundSettings.VOICE or Sound.has_voice():
			options[kind] = ""
	options[SOUND_OFF] = ""
	options[SOUND_BACK] = "Back"
	show_options(options)
	_before_sound = before
	sound_shown.emit(true)


func _close_sound() -> void:
	show_options(_before_sound)
	_before_sound = {}
	_buttons[SOUND].grab_focus()
	sound_shown.emit(false)


func _turn_sound(id: StringName) -> void:
	var settings := Sound.current_settings()
	if id == SOUND_OFF:
		settings.is_off = not settings.is_off
	else:
		settings.turn(id)
	Sound.apply_settings()
	_name_sound()


## How loud each kind is, in words the player can read.
func _name_sound() -> void:
	if has_option(SOUND):
		_buttons[SOUND].text = "Sound"
	if not has_option(SOUND_OFF):
		return
	var settings := Sound.current_settings()
	for kind in SoundSettings.KINDS:
		if not has_option(kind):
			continue
		var step := settings.step(kind)
		_buttons[kind].text = "%s   %d of %d" % [SoundSettings.KINDS[kind], step, SoundSettings.LOUDEST]
	_buttons[SOUND_OFF].text = "All Sound   %s" % ("Off" if settings.is_off else "On")


func _is_full_screen() -> bool:
	return get_window().mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]


## The player can also leave the full screen without this menu.
func _name_full_screen() -> void:
	if has_option(FULL_SCREEN):
		_buttons[FULL_SCREEN].text = "Leave Full Screen" if _is_full_screen() else "Full Screen"


func _name_shaking() -> void:
	if has_option(SHAKING):
		_buttons[SHAKING].text = "Shaking and Flashes: %s" % ("On" if Settings.shaking_and_flashes else "Off")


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
			_pick(selected_option())
		elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			if _before_sound.is_empty():
				cancelled.emit()
			else:
				_close_sound()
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
