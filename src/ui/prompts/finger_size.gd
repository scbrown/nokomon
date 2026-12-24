class_name FingerSize
extends RefCounted
## How large something has to be so that a finger finds it: 44 points of the phone, however
## fine its screen is and however large the interface is drawn there. It counts only for
## whoever plays by touch, so nothing changes for a mouse, keys or a gamepad.

const POINTS := 44.0


## The height in units of the interface that this needs now, and no less than `usual`.
static func least(control: CanvasItem, usual := 0.0) -> float:
	if Prompts.device != Prompts.Device.TOUCH or not control.is_inside_tree():
		return usual
	var pixels_for_a_point := maxf(1.0, DisplayServer.screen_get_scale())
	return maxf(usual, ceilf(POINTS * pixels_for_a_point / PixelView.drawn_scale(control.get_viewport()).y))


## Where a finger finds a button that is drawn lower than that, in its own places: as far
## above as below, but inside the window.
static func area_of(button: Control) -> Rect2:
	var area := Rect2(Vector2.ZERO, button.size)
	var missing := least(button) - button.size.y
	if missing <= 0.0:
		return area
	var below := missing / 2.0
	if button.is_inside_tree():
		below = clampf(button.get_viewport_rect().end.y - button.get_global_rect().end.y, 0.0, below)
	return area.grow_individual(0.0, missing - below, 0.0, below)
