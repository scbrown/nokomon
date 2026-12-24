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
## InputGuard, in the running game, keeps `device` and `gamepad_used` up to date.

enum Device { KEYS, GAMEPAD, TOUCH }
## Gamepads differ in what is printed on the same button.
enum Gamepad { LETTERS, PLAYSTATION, NINTENDO, HANDHELD }

const GROUP := &"prompts"
## Stands for the four actions the player walks with.
const MOVE := &"move"
const MOVES: Array[StringName] = [&"move_up", &"move_left", &"move_down", &"move_right"]
## What the controls on the screen look like. Everything else is just tapped.
const TOUCH_NAMES: Dictionary[StringName, String] = {
	MOVE: "RING", &"interact": "HAND", &"open_inventory": "BAG", &"open_party": "PAW",
}
## Godot names a button by its place: JOY_BUTTON_A is the lowest of the four, whatever
## is printed there. These letters are on most gamepads, and stand for any unknown one.
const BUTTON_NAMES: Dictionary[JoyButton, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START",
	JOY_BUTTON_DPAD_UP: "UP", JOY_BUTTON_DPAD_DOWN: "DOWN",
	JOY_BUTTON_DPAD_LEFT: "LEFT", JOY_BUTTON_DPAD_RIGHT: "RIGHT",
}
## Where something else is printed.
const PRINTED: Dictionary[Gamepad, Dictionary] = {
	Gamepad.LETTERS: {},
	Gamepad.PLAYSTATION: {
		JOY_BUTTON_A: "CROSS", JOY_BUTTON_B: "CIRCLE", JOY_BUTTON_X: "SQUARE", JOY_BUTTON_Y: "TRIANGLE",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_BACK: "SHARE", JOY_BUTTON_START: "OPTIONS",
	},
	Gamepad.NINTENDO: {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		JOY_BUTTON_BACK: "-", JOY_BUTTON_START: "+",
	},
	Gamepad.HANDHELD: {
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_BACK: "VIEW", JOY_BUTTON_START: "MENU",
	},
}
## Who makes a gamepad, by the USB number of the maker.
const MAKERS: Dictionary[int, Gamepad] = {0x054c: Gamepad.PLAYSTATION, 0x057e: Gamepad.NINTENDO}
## The controls built into a handheld with a screen of 1280 x 800: maker and product.
const HANDHELD_MAKER := 0x28de
const HANDHELD_PRODUCT := 0x1205
## Parts of a name, for a gamepad that comes without numbers or through another program.
const NAME_PARTS: Dictionary[String, Gamepad] = {
	"playstation": Gamepad.PLAYSTATION, "dualshock": Gamepad.PLAYSTATION, "dualsense": Gamepad.PLAYSTATION,
	"ps3": Gamepad.PLAYSTATION, "ps4": Gamepad.PLAYSTATION, "ps5": Gamepad.PLAYSTATION,
	"nintendo": Gamepad.NINTENDO, "joy-con": Gamepad.NINTENDO,
}
## Browsers have no numbers but write them into the name, each in its own way:
## "Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 0ce6)", "054c-0ce6-Wireless Controller".
const NUMBERS_IN_NAME := "(?i)(?:vendor: ([0-9a-f]{4}) product: ([0-9a-f]{4})|^([0-9a-f]{4})-([0-9a-f]{4})-)"
## Only these can tell what is printed on a key.
const KNOWS_KEYBOARD: Array[String] = ["Windows", "macOS", "X11", "Wayland"]

static var device := Device.KEYS
## What is printed on the gamepad used last.
static var gamepad_used := Gamepad.LETTERS
## Godot's number of it.
static var _joypad := 0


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


## `joypad` is Godot's number of the gamepad that is used.
static func use_device(used: Device, tree: SceneTree, joypad := 0) -> void:
	if used == device and (used != Device.GAMEPAD or joypad == _joypad):
		return
	device = used
	if used == Device.GAMEPAD:
		_joypad = joypad
		gamepad_used = gamepad_kind(Input.get_joy_name(joypad), Input.get_joy_info(joypad))
	tree.call_group(GROUP, &"refresh_prompts")


## What is printed on a gamepad, from all that Godot knows about it.
static func gamepad_kind(name: String, info: Dictionary) -> Gamepad:
	var maker := int(info.get("vendor_id", 0))
	var product := int(info.get("product_id", 0))
	if maker == 0:
		var numbers := RegEx.create_from_string(NUMBERS_IN_NAME).search(name)
		if numbers != null:
			maker = (numbers.get_string(1) + numbers.get_string(3)).hex_to_int()
			product = (numbers.get_string(2) + numbers.get_string(4)).hex_to_int()
	if maker == HANDHELD_MAKER and product == HANDHELD_PRODUCT:
		return Gamepad.HANDHELD
	if MAKERS.has(maker):
		return MAKERS[maker]
	for part in NAME_PARTS:
		if name.containsn(part):
			return NAME_PARTS[part]
	return Gamepad.LETTERS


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
			return PRINTED[gamepad_used].get(event.button_index, BUTTON_NAMES.get(event.button_index, ""))
	return ""
