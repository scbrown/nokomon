class_name InputGuard
extends Node
## Notes which device the player uses, for the prompts, and lets go of what is
## held down when the game can no longer see it being released: the window lost
## the focus, the browser shows another tab, or the gamepad was unplugged. It stands
## last in the tree, so it is the first to get every event, see HeldKeys.

## A stick at rest is never quite still.
const STICK_THRESHOLD := 0.5


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _input(event: InputEvent) -> void:
	if HeldKeys.note(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		Prompts.use_device(Prompts.Device.TOUCH, get_tree())
	elif event.device == InputEvent.DEVICE_ID_EMULATION:
		return  # The mouse click that Godot makes of a touch.
	elif event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			Prompts.use_device(Prompts.Device.KEYS, get_tree())
	elif event is InputEventJoypadButton and event.is_pressed() \
			or event is InputEventJoypadMotion and absf(event.axis_value) > STICK_THRESHOLD:
		Prompts.use_device(Prompts.Device.GAMEPAD, get_tree())


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		for action in InputMap.get_actions():
			if Input.is_action_pressed(action):
				Input.action_release(action)


## Godot forgets the gamepad but not the actions it held down. A new one starts
## at rest, too.
func _on_joy_connection_changed(gamepad: int, connected: bool) -> void:
	for action in InputMap.get_actions():
		for bound in InputMap.action_get_events(action):
			if bound is InputEventJoypadButton or bound is InputEventJoypadMotion:
				var at_rest: InputEvent = bound.duplicate()
				at_rest.device = gamepad
				if at_rest is InputEventJoypadMotion:
					at_rest.axis_value = 0.0
				Input.parse_input_event(at_rest)
	if not connected and Prompts.device == Prompts.Device.GAMEPAD:
		Prompts.use_device(Prompts.Device.KEYS, get_tree())
