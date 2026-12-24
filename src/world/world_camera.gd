class_name WorldCamera
extends Camera2D
## Shows the world with whole screen pixels for each source pixel, and never
## anything beyond its limits. It moves by whole screen pixels only, so nothing
## that stands still shimmers while the player walks.


func _init() -> void:
	limit_left = 0
	limit_top = 0
	limit_right = ExplorationWorld.WORLD_SIZE.x
	limit_bottom = ExplorationWorld.WORLD_SIZE.y


## Camera2D has moved the view just before this.
func _process(_delta: float) -> void:
	if not is_current():
		return
	fit()
	var viewport := get_viewport()
	viewport.canvas_transform.origin = PixelView.on_screen_pixels(viewport.canvas_transform.origin, viewport)


## The part of the world that this window shows, in world units.
func fit() -> Vector2:
	var viewport := get_viewport()
	var shown := Vector2(limit_right - limit_left, limit_bottom - limit_top) / PixelView.PIXEL
	var pixel := PixelView.world_pixel(PixelView.window_size(viewport), PixelView.stretched(viewport), shown)
	var fitting := Vector2.ONE * pixel / PixelView.PIXEL / PixelView.drawn_scale(viewport)
	if not zoom.is_equal_approx(fitting):
		zoom = fitting
		reset_smoothing()
	return viewport.get_visible_rect().size / zoom
