class_name Upright
extends RefCounted
## Screens of the interface have two arrangements: side by side, and one above the other
## for a window that is higher than wide, such as a phone.


## Calls `arrange` with whether `screen` is upright, now and whenever that changes. The
## screen fills the window.
static func follow(screen: Control, arrange: Callable) -> void:
	var shown := [is_upright(screen.size)]
	screen.resized.connect(func() -> void:
		if shown[0] != is_upright(screen.size):
			shown[0] = not shown[0]
			arrange.call(shown[0])
	)
	arrange.call(shown[0])


static func is_upright(size: Vector2) -> bool:
	return size.y > size.x
