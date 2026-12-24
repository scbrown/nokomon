extends "hands.gd"
## The same hands with fingers alone: every key they would press becomes a tap on what
## is on the screen, and walking a push of the ring. In a browser the touches are
## events of the page on the canvas, as a phone makes them; elsewhere they are
## InputEventScreenTouch and InputEventScreenDrag. No key, button or mouse is ever used.

## A second finger may tap while the first one walks.
const WALKING := 0
const TAPPING := 1
const BUTTONS: Dictionary[Key, StringName] = {
	KEY_F: &"interact", KEY_TAB: &"open_inventory", KEY_P: &"open_party", KEY_ESCAPE: &"pause",
}
## So far a finger pulls a list at once, in units of the interface, and in so many steps.
const PULL := 120.0
const PULL_STEPS := 6
const TOUCH_IN_PAGE := """
(() => {
  const canvas = document.querySelector('canvas');
  const touch = new Touch({identifier: %d, target: canvas, clientX: %f, clientY: %f});
  canvas.dispatchEvent(new TouchEvent('%s', {
    changedTouches: [touch], touches: [touch], targetTouches: [touch], bubbles: true, cancelable: true,
  }));
})()
"""

var _push := Vector2.ZERO
var _ring_at := Vector2.ZERO


func press(key: Key, _letter := 0) -> void:
	match screen():
		&"world":
			await _tap_control(main.touch_controls._buttons[BUTTONS[key]])
		&"party":
			await _tap_control(main.touch_controls._back)
		&"satchel":
			await _press_in_satchel(key)
		&"journal":
			if key == KEY_E:
				await _tap_control(main.journal._tabs[(main.journal._page + 1) % main.journal.page_count()])
			else:
				await _tap_control(main.journal._back)
		&"asking":
			await _tap_control(_on_board("DONE"))
		&"naming":
			await _tap_control(naming_box()._done)
		&"menu":
			await _tap_control(focus())
		&"busy":
			for index in HOLD + PAUSE:
				await frame()
		_:
			# Anywhere will do for a line, a page of progress and the text of a battle.
			await _tap(tree.root.get_visible_rect().size * Vector2(0.5, 0.4))


func _press_in_satchel(key: Key) -> void:
	var satchel := main.inventory
	match key:
		KEY_S:
			await _tap_control(satchel._sort_button)
		KEY_E:
			var next := (InventoryScreen.CATEGORIES.find(satchel._current_category) + 1) % InventoryScreen.CATEGORIES.size()
			await _tap_control(satchel._category_buttons[next])
		_:
			await _tap_control(satchel._back_button)


func type(text: String) -> void:
	for letter in text:
		if screen() == &"asking":
			if _on_board(letter) == null:
				await _tap_control(_on_board("ABC / abc"))
			await _tap_control(_on_board(letter))
		else:
			for button: Button in naming_box()._letters:
				if button.text == letter:
					await _tap_control(button)
					break


func _on_board(text: String) -> Button:
	for row: Array in main.dialogue._board._rows:
		for button: Button in row:
			if button.text == text:
				return button
	return null


func pick(index: int) -> void:
	await _tap_control(main.dialogue._options.get_child(index))


## A finger needs no focus: it goes straight to the button.
func push(button: Control) -> bool:
	if is_late() or not is_instance_valid(button) or not button.is_visible_in_tree():
		return false
	await _bring_into_view(button)
	await _tap_control(button)
	return true


func focus_on(button: Control) -> bool:
	return await push(button)


## Pull the list that it is in until its middle shows.
func _bring_into_view(button: Control) -> void:
	var list := button.get_parent()
	while list != null and not list is ScrollContainer:
		list = list.get_parent()
	if list == null:
		return
	for attempt in 20:
		var shown: Rect2 = (list as Control).get_global_rect()
		var middle := button.get_global_rect().get_center()
		if shown.has_point(middle):
			return
		var pull := Vector2(0, PULL if middle.y < shown.position.y else -PULL)
		var from := shown.get_center() - pull / 2.0
		_send_touch(TAPPING, from, "touchstart")
		for step in PULL_STEPS:
			await frame()
			_send_touch(TAPPING, from + pull * (step + 1) / PULL_STEPS, "touchmove")
		# Without a rest the list would roll on.
		for index in HOLD * 3:
			await frame()
		_send_touch(TAPPING, from + pull, "touchend")
		for index in PAUSE:
			await frame()


func _tap_control(control: Control) -> void:
	if control == null or not control.is_visible_in_tree():
		return
	await _tap((control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)).get_center())


func _tap(at: Vector2) -> void:
	_send_touch(TAPPING, at, "touchstart")
	for index in HOLD:
		await frame()
	_send_touch(TAPPING, at, "touchend")
	for index in PAUSE:
		await frame()


## The thumb stays on the ring and slides, as long as the ring is there.
func _hold(direction: Vector2) -> void:
	var wanted := direction.normalized()
	if wanted == _push:
		return
	var ring: Control = main.touch_controls._ring
	if wanted == Vector2.ZERO:
		_send_touch(WALKING, _ring_at + _push * TouchControls.REACH, "touchend")
	elif not ring.is_visible_in_tree():
		return
	else:
		if _push == Vector2.ZERO:
			_ring_at = ring.get_global_rect().get_center()
			_send_touch(WALKING, _ring_at, "touchstart")
		_send_touch(WALKING, _ring_at + wanted * TouchControls.REACH, "touchmove")
	_push = wanted


## `at` is in units of the interface.
func _send_touch(finger: int, at: Vector2, kind: String) -> void:
	if are_tied:
		return
	var place := tree.root.get_final_transform() * at
	if OS.has_feature("web"):
		var ratio: float = JavaScriptBridge.eval("window.devicePixelRatio")
		JavaScriptBridge.eval(TOUCH_IN_PAGE % [finger, place.x / ratio, place.y / ratio, kind])
		return
	if kind == "touchmove":
		var drag := InputEventScreenDrag.new()
		drag.index = finger
		drag.position = place
		Input.parse_input_event(drag)
		return
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = place
	event.pressed = kind == "touchstart"
	Input.parse_input_event(event)
