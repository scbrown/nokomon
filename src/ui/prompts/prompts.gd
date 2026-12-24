class_name Prompts
extends RefCounted
## Says what to press for an action, on the device the player used last.
##
##     Prompts.text(&"interact")               # F, A or HAND
##     Prompts.fill("{interact}  CONTINUE")    # F  CONTINUE
##
## The names come from the input map, so they follow it. A text that stays on
## the screen while the player may pick up another device belongs in a
## PromptLabel. Anything else joins GROUP and has a `refresh_prompts()`.
## InputGuard, in the running game, keeps `device` up to date.

enum Device { KEYS, GAMEPAD, TOUCH }

const GROUP := &"prompts"
## Stands for the four actions the player walks with.
const MOVE := &"move"
const MOVES: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]
## What the controls on the screen look like. Everything else is just tapped.
const TOUCH_NAMES: Dictionary[StringName, String] = {
	MOVE: "RING", &"interact": "HAND", &"open_inventory": "BAG", &"open_party": "PAW",
}
const BUTTON_NAMES: Dictionary[JoyButton, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START",
	JOY_BUTTON_DPAD_UP: "UP", JOY_BUTTON_DPAD_DOWN: "DOWN",
	JOY_BUTTON_DPAD_LEFT: "LEFT", JOY_BUTTON_DPAD_RIGHT: "RIGHT",
}
## Only these can tell what is printed on a key.
const KNOWS_KEYBOARD: Array[String] = ["Windows", "macOS", "X11", "Wayland"]

static var device := Device.KEYS


## The key, button or picture for an action, or for MOVE.
static func text(action: StringName) -> String:
	match device:
		Device.TOUCH:
			return TOUCH_NAMES.get(action, "TAP")
		Device.GAMEPAD:
			return _gamepad_name(MOVES[0] if action == MOVE else action)
	if action == MOVE:
		return "".join(MOVES.map(_key_name))
	return _key_name(action)


## Puts the names into a text: "{interact}  CONTINUE". Where another device needs
## other words, give them too.
static func fill(keys: String, gamepad := "", touch := "") -> String:
	var template := keys
	if device == Device.GAMEPAD and not gamepad.is_empty():
		template = gamepad
	elif device == Device.TOUCH and not touch.is_empty():
		template = touch
	var parts := template.split("{")
	var filled := parts[0]
	for part in parts.slice(1):
		filled += text(part.get_slice("}", 0)) + part.get_slice("}", 1)
	return filled


static func use_device(used: Device, tree: SceneTree) -> void:
	if used == device:
		return
	device = used
	tree.call_group(GROUP, &"refresh_prompts")


static func _key_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var code: Key = event.keycode
			if code == KEY_NONE:
				code = event.physical_keycode
				# The place is what counts, and another letter may be printed there.
				if DisplayServer.get_name() in KNOWS_KEYBOARD:
					code = DisplayServer.keyboard_get_label_from_physical(code)
			return "ESC" if code == KEY_ESCAPE else OS.get_keycode_string(code).to_upper()
	return ""


static func _gamepad_name(action: StringName) -> String:
	for event in InputMap.action_get_events(action):
		if event is InputEventJoypadMotion:
			return "LEFT STICK"
		if event is InputEventJoypadButton:
			return BUTTON_NAMES.get(event.button_index, "")
	return ""
