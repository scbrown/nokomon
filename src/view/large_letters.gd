class_name LargeLetters
extends RefCounted
## In a small window, such as that of a phone, the interface is drawn at half its size, and a
## pixel of a letter gets a single pixel of the screen: too small for a child to read. There
## the words that are read while playing are drawn twice as large: the goal at the top, the
## talks with their names, choices and the letters for a name, and the words of a battle.
## Their pixels stay whole, two of the screen for one of a letter, and so do those of a portrait.

const LARGER := 2.0


## How much larger than the rest of the interface these words are drawn in this viewport.
static func factor(viewport: Viewport) -> float:
	return LARGER if PixelView.drawn_scale(viewport).y < PixelView.NEARLY_HALF else 1.0


## A control that fills the window is laid out in a window as many times smaller as it is
## drawn larger, but no more than `at_most`. Call it again whenever the window changes.
static func fill_window(control: Control, at_most := LARGER) -> void:
	var viewport := control.get_viewport()
	var larger := minf(factor(viewport), at_most)
	control.set_anchors_preset(Control.PRESET_TOP_LEFT)
	control.position = Vector2.ZERO
	control.scale = Vector2.ONE * larger
	control.size = viewport.get_visible_rect().size / larger
