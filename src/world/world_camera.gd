class_name WorldCamera
extends Camera2D
## Shows the world with whole screen pixels for each source pixel, and never
## anything beyond its limits. It moves by whole screen pixels only, so nothing
## that stands still shimmers while the player walks.
##
## Camera2D sets the view in every frame, which draws the whole window anew. So it
## rests as soon as the view has arrived, until something moves it again.

## What the view depends on, and where it was in the frame before.
var _cause := []
var _center := Vector2.INF


func _init() -> void:
	limit_left = 0
	limit_top = 0
	limit_right = ExplorationWorld.WORLD_SIZE.x
	limit_bottom = ExplorationWorld.WORLD_SIZE.y


## Camera2D has moved the view just before this, unless it rests.
func _process(_delta: float) -> void:
	if not is_current():
		# Another camera has the view, so this one has to set it anew afterwards.
		_cause = []
		set_process_internal(true)
		return
	var viewport := get_viewport()
	var window := PixelView.window_size(viewport)
	var drawn := PixelView.drawn_scale(viewport)
	var cause := [global_position, offset, limit_left, limit_top, limit_right, limit_bottom, window, drawn]
	if not is_processing_internal():
		if cause == _cause:
			return
		set_process_internal(true)
		force_update_scroll()
	fit()
	viewport.canvas_transform.origin = PixelView.on_screen_pixels(viewport.canvas_transform.origin, viewport)
	var center := get_screen_center_position()
	if center == _center and cause == _cause:
		set_process_internal(false)
	_center = center
	_cause = cause


## Returns the part of the world that this window shows, in world units.
func fit() -> Vector2:
	var viewport := get_viewport()
	var shown := Vector2(limit_right - limit_left, limit_bottom - limit_top) / PixelView.PIXEL
	var pixel := PixelView.world_pixel(PixelView.window_size(viewport), PixelView.stretched(viewport), shown)
	var fitting := Vector2.ONE * pixel / PixelView.PIXEL / PixelView.drawn_scale(viewport)
	if not zoom.is_equal_approx(fitting):
		zoom = fitting
		reset_smoothing()
	return viewport.get_visible_rect().size / zoom
