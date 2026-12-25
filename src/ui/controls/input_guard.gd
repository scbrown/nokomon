class_name InputGuard
extends Node
## Notes which device the player uses, for the prompts, and lets go of what is
## held down when the game can no longer see it being released: the window lost
## the focus, the browser shows another tab, or the gamepad was unplugged. Without
## the focus the game also stands still, wherever it is, until the player is back.
## The pause menu opens by itself as well, see PauseMenu.
##
## It stands last in the tree, so it is the first to get every event, see HeldKeys.

## A stick at rest is never quite still.
const STICK_THRESHOLD := 0.5


func _ready() -> void:
	# It has to see the player come back.
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


func _exit_tree() -> void:
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	# A bug report stands the game still, and takes every press itself.
	if BugReporter.is_open():
		return
	if get_tree().paused:
		# A gamepad is heard without the focus, too; everything else only with it, so
		# the player is back even if the system has not said so.
		if event is InputEventJoypadButton or event is InputEventJoypadMotion or not event.is_pressed():
			return
		get_tree().paused = false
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
		Prompts.use_device(Prompts.Device.GAMEPAD, get_tree(), event.device)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		if not BugReporter.is_open():
			get_tree().paused = false
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		get_tree().paused = true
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
