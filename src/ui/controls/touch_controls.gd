class_name TouchControls
extends CanvasLayer
## A ring to walk with and buttons for interact, the satchel, the party and the
## pause menu, for playing by touch. They send the normal input actions, so nothing else knows of
## them.
##
## They show after a touch, until a key or a button is pressed, and only while
## the player may walk. Whatever covers the world, such as a talk, the satchel or
## a battle, stops the player, so the controls never lie over it. A BACK button
## shows over a screen that has none of its own.

const RING: Texture2D = preload("res://assets/gen/controls_ring.png")
const KNOB: Texture2D = preload("res://assets/gen/controls_knob.png")
const BUTTON: Texture2D = preload("res://assets/gen/controls_button.png")
const BUTTON_DOWN: Texture2D = preload("res://assets/gen/controls_button_down.png")
const HAND: Texture2D = preload("res://assets/gen/controls_hand.png")
const SATCHEL: Texture2D = preload("res://assets/gen/satchel_badge.png")
const BARS: Texture2D = preload("res://assets/gen/controls_pause.png")
const PAW: Texture2D = preload("res://assets/gen/controls_paw.png")
## What a screen reader says for each button: the words of KeyLine.
const SPOKEN: Dictionary[StringName, String] = {
	&"interact": "Interact", &"open_inventory": "Satchel", &"open_party": "Party", &"pause": "Pause",
}
## Screen pixels to one source pixel, as in the rest of the interface.
const PIXEL := 3
## From the edges, and between the buttons.
const MARGIN := 30.0
const GAP := 18.0
## How far the thumb pushes the knob before the player runs.
const REACH := 72.0
## In the strap at the top of a screen, halfway between its title and its count.
const BACK_AREA := Rect2(342, 33, 150, 54)
## In an upright window that strap is so much higher.
const UPRIGHT_RISE := 12.0
## A thumb that comes down this far beside the ring still finds it.
const SLACK := 36.0
const NO_FINGER := -1
## A control under which the player stands lets them show through, and so much of it stays.
const FADED := 0.35
const FADES_PER_SECOND := 4.0
## The round buttons at the right lie over the world, and let it show through until a finger
## is on them.
const RESTING := 0.5
## The player from the hat to the boots, around their place in the world.
const BODY := Rect2(-18, -54, 36, 60)
const DIRECTIONS: Dictionary[StringName, Vector2] = {
	&"move_left": Vector2.LEFT, &"move_right": Vector2.RIGHT,
	&"move_up": Vector2.UP, &"move_down": Vector2.DOWN,
}

## The group of the controls, which a bug report asks to let go of every finger.
const GROUP := &"touch_controls"

## Set this to whoever walks with the ring.
var player: PlayerController
## Returns whether a screen is open that cannot be left by touch.
var needs_back := func() -> bool: return false
var _ring: TextureRect
var _knob: TextureRect
## The buttons, by the action each one sends.
var _buttons: Dictionary[StringName, TextureRect] = {}
var _back: Button
var _walking_finger := NO_FINGER
var _pressing_fingers: Dictionary[int, StringName] = {}
## How strongly each action is held down by these controls.
var _held: Dictionary[StringName, float] = {}


func _ready() -> void:
	add_to_group(GROUP)
	add_child(InputGuard.new())
	_ring = _add_picture(self, RING)
	_knob = _add_picture(_ring, KNOB)
	_add_button(&"interact", HAND, 1)
	_add_button(&"open_inventory", SATCHEL, PIXEL)
	_add_button(&"open_party", PAW, 1)
	_add_button(&"pause", BARS, 1)
	for action in SPOKEN:
		_buttons[action].accessibility_name = SPOKEN[action]
	_add_back()
	for control: Control in [_ring, _buttons[&"interact"], _buttons[&"open_inventory"], _buttons[&"open_party"], _buttons[&"pause"]]:
		control.add_to_group(WorldWords.COVERS)
	get_viewport().size_changed.connect(_place)
	_place()
	hide()


## Where the button for this action lies on the screen, or an empty Rect2 while it is not shown.
func button_rect(action: StringName) -> Rect2:
	return _buttons[action].get_global_rect() if _buttons[action].is_visible_in_tree() else Rect2()


## Whether a finger at this point walks with the ring or presses a button.
func is_on_control(at: Vector2) -> bool:
	if not visible or not _ring.visible:
		return false
	if _ring.get_global_rect().grow(SLACK).has_point(at):
		return true
	return _buttons.values().any(func(button: TextureRect) -> bool: return button.get_global_rect().has_point(at))


## Every finger counts as lifted, and nothing stays held: for a window that takes every press.
func let_go() -> void:
	_let_go()


## Only here do they appear, so the tap that ends a talk cannot also press them.
func _process(delta: float) -> void:
	var by_touch := Prompts.device == Prompts.Device.TOUCH
	var walking := by_touch and player != null and player.input_enabled
	if walking and not _ring.visible:
		_place()
	elif _ring.visible and not walking:
		_let_go()
	_ring.visible = walking
	for button: TextureRect in _buttons.values():
		button.visible = walking
		_fade(button, delta)
	_fade(_ring, delta)
	_back.visible = by_touch and needs_back.call()
	visible = walking or _back.visible


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_let_go()


func _input(event: InputEvent) -> void:
	if not visible or not _ring.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_touch(event.index, event.position)
		else:
			_lift(event.index)
	elif event is InputEventScreenDrag and event.index == _walking_finger:
		_push(event.position)


func _touch(finger: int, at: Vector2) -> void:
	if _walking_finger == NO_FINGER and _ring.get_global_rect().grow(SLACK).has_point(at):
		_walking_finger = finger
		_push(at)
		get_viewport().set_input_as_handled()
		return
	for action in _buttons:
		if _buttons[action].get_global_rect().has_point(at):
			_pressing_fingers[finger] = action
			_buttons[action].texture = BUTTON_DOWN
			_hold(action, 1.0)
			get_viewport().set_input_as_handled()


func _lift(finger: int) -> void:
	if finger == _walking_finger:
		_walking_finger = NO_FINGER
		_walk(Vector2.ZERO)
	elif _pressing_fingers.has(finger):
		var action := _pressing_fingers[finger]
		_pressing_fingers.erase(finger)
		if not action in _pressing_fingers.values():
			_buttons[action].texture = BUTTON
			_hold(action, 0.0)


## The upper edge of the ring and the buttons at the bottom that reach between these two
## sides, or of nothing.
func top_between(left: float, right: float) -> float:
	var top := INF
	for control: Control in [_ring, _buttons[&"interact"], _buttons[&"open_inventory"], _buttons[&"open_party"]]:
		var area := control.get_global_rect().grow(GAP)
		if control.visible and area.position.x < right and area.end.x > left:
			top = minf(top, control.global_position.y)
	return top


func _let_go() -> void:
	for finger: int in [_walking_finger] + _pressing_fingers.keys():
		_lift(finger)
		if finger != NO_FINGER:
			_give_mouse_free(finger)


## The engine makes a mouse of the first finger alone, and everything else in the game is
## touched as with a mouse. When a talk begins while a thumb is still on the ring, the other
## thumb has to be able to tap. So the first one counts as lifted.
func _give_mouse_free(finger: int) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = get_viewport().get_final_transform() * _ring.get_global_rect().get_center()
	event.pressed = false
	event.canceled = true
	Input.parse_input_event(event)


## At the edge of the world the view cannot move on, and the player walks under a control.
func _fade(control: Control, delta: float) -> void:
	if not control.visible:
		return
	var body := player.get_canvas_transform() * Rect2(player.global_position + BODY.position, BODY.size)
	var is_over_player := control.get_global_rect().intersects(body)
	var wanted := FADED if is_over_player else 1.0
	var action: StringName = _buttons.find_key(control) if control != _ring else &""
	if not action.is_empty():
		wanted = 1.0 if action in _pressing_fingers.values() else minf(wanted, RESTING)
	# A finger sees at once what it has pressed.
	var step := 1.0 if wanted == 1.0 and not action.is_empty() else FADES_PER_SECOND * delta
	control.modulate.a = move_toward(control.modulate.a, wanted, step)


func _push(at: Vector2) -> void:
	_walk(((at - _ring.get_global_rect().get_center()) / REACH).limit_length())


func _walk(push: Vector2) -> void:
	_knob.position = ((_ring.size - _knob.size) / 2.0 + push * REACH).snapped(Vector2.ONE * PIXEL)
	for action in DIRECTIONS:
		_hold(action, maxf(push.dot(DIRECTIONS[action]), 0.0))


func _hold(action: StringName, strength: float) -> void:
	if is_equal_approx(_held.get(action, 0.0), strength):
		return
	_held[action] = strength
	var event := InputEventAction.new()
	event.action = action
	event.pressed = strength > 0.0
	event.strength = strength
	Input.parse_input_event(event)


func _place() -> void:
	var area := safe_area(
		get_viewport().get_visible_rect(), get_viewport().get_screen_transform(),
		get_window().position, _display_safe_area(),
	).grow(-MARGIN)
	_ring.position = Vector2(area.position.x, area.end.y - _ring.size.y)
	var interact := _buttons[&"interact"]
	interact.position = area.end - interact.size
	# Up and to the left, where the thumb swings.
	var satchel := _buttons[&"open_inventory"]
	satchel.position = interact.position - Vector2(satchel.size.x * 0.35, satchel.size.y + GAP)
	var party := _buttons[&"open_party"]
	party.position = Vector2(interact.position.x, satchel.position.y - party.size.y - GAP)
	# Out of the way of the thumb.
	var pause := _buttons[&"pause"]
	pause.position = Vector2(interact.position.x, area.position.y)
	var is_upright := Upright.is_upright(get_viewport().get_visible_rect().size)
	_back.position.y = BACK_AREA.position.y - (UPRIGHT_RISE if is_upright else 0.0)
	_walk(Vector2.ZERO)


## The part of the canvas that no notch or rounded corner covers. The display
## and the window are in screen pixels.
static func safe_area(canvas: Rect2, canvas_to_window: Transform2D, window_position: Vector2i, display: Rect2i) -> Rect2:
	var clear := canvas_to_window.affine_inverse() * Rect2(display.position - window_position, display.size)
	var area := canvas.intersection(clear)
	# A window on another screen, or a display that does not say.
	return area if area.size.x >= canvas.size.x / 2.0 and area.size.y >= canvas.size.y / 2.0 else canvas


## A browser keeps the page clear of the notch by itself.
func _display_safe_area() -> Rect2i:
	return Rect2i() if OS.has_feature("web") else DisplayServer.get_display_safe_area()


func _add_button(action: StringName, icon: Texture2D, icon_scale: int) -> void:
	var button := _add_picture(self, BUTTON)
	var picture := _add_picture(button, icon)
	picture.size *= icon_scale
	picture.position = ((button.size - picture.size) / 2.0).snapped(Vector2.ONE * PIXEL)
	_buttons[action] = button


func _add_back() -> void:
	_back = FingerButton.new()
	_back.text = "BACK"
	_back.focus_mode = Control.FOCUS_NONE
	_back.position = BACK_AREA.position
	_back.size = BACK_AREA.size
	_back.pressed.connect(func() -> void:
		_hold(&"ui_cancel", 1.0)
		_hold(&"ui_cancel", 0.0)
	)
	add_child(_back)


func _add_picture(parent: Node, texture: Texture2D) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = texture
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.size = texture.get_size()
	parent.add_child(picture)
	return picture
