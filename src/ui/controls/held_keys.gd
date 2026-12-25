class_name HeldKeys
extends RefCounted
## Keys that were already down when something opened do nothing there until they were
## let go: whoever walks into a battle does not move along its commands, and the key
## that ended a talk writes no letter.
##
## Whatever opens calls let_go_first(). InputGuard tells of every key and keeps the
## repeats of a held one from everybody else. Walking is not touched, because it asks
## Input which keys are down now.

const MOUSE := &"mouse"

## Whoever closes a page may press the key once too often. A box for a name, and a choice
## that must not be made in passing, take no confirming key and no tap for so long after
## they have opened, and for so long again after each press that came too early.
const SETTLE_SECONDS := 0.4
## Nobody is kept out for good, not by a gamepad that presses by itself nor by very fast taps:
## once a box has been open for so long, the next new press counts, pause or not.
const PRESSING_ON_SECONDS := 3.0

## Physical keys pressed since something opened last.
static var _fresh: Dictionary[int, bool] = {}
## Actions, and MOUSE, that were down then and have been ever since.
static var _stale: Dictionary[StringName, bool] = {}


static func let_go_first() -> void:
	_fresh.clear()
	for action in InputMap.get_actions():
		if Input.is_action_pressed(action):
			_stale[action] = true
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_stale[MOUSE] = true


## Whether this action is held down by a press that was meant for what is open now.
static func is_held(action: StringName) -> bool:
	return _is_meant(action, Input.is_action_pressed(action))


## Whether this is a new press of a key that confirms or goes on.
static func is_confirming(event: InputEvent) -> bool:
	return event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")


## Whether this is a new press of the mouse or a finger.
static func is_tap(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	return event is InputEventScreenTouch and event.pressed


## Whether a box that still settles for `settling` seconds, and has been open for `open_for`,
## lets this press go by: a confirming key or a tap that came too early. Then the box waits
## SETTLE_SECONDS again.
static func is_too_early(event: InputEvent, settling: float, open_for: float) -> bool:
	return settling > 0.0 and open_for < PRESSING_ON_SECONDS and (is_confirming(event) or is_tap(event))


static func is_mouse_held() -> bool:
	return _is_meant(MOUSE, Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))


static func _is_meant(what: StringName, is_down: bool) -> bool:
	if not is_down:
		_stale.erase(what)
	return is_down and not _stale.has(what)


## Every event comes here first. True for the repeat of a key that has to be let go.
static func note(event: InputEvent) -> bool:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_stale.erase(MOUSE)
	elif event is InputEventKey and event.is_echo():
		return not _fresh.has(_code(event))
	elif event is InputEventKey:
		if event.pressed:
			_fresh[_code(event)] = true
		else:
			_fresh.erase(_code(event))
	for action: StringName in _stale.keys():
		if action != MOUSE and event.is_action(action) and not event.is_echo():
			_stale.erase(action)
	return false


static func _code(event: InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
