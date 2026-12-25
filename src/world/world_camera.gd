class_name WorldCamera
extends Camera2D
## Shows the world with whole screen pixels for each source pixel, and never
## anything beyond its limits. It moves by whole screen pixels only, so nothing
## that stands still shimmers while the player walks.
##
## Camera2D sets the view in every frame, which draws the whole window anew. So it
## rests as soon as the view has arrived, until something moves it again.

## By touch the window is small, and the controls lie over a part of it.
const FROM_EDGE := 36.0
const FROM_CONTROL := 9.0
## The player themselves stays so far from the edges, in units of the world.
const FROM_PLAYER := 60.0
## Below the lower edge of town, forest and Hollow the forest goes on so far, so the view may
## go there to show the player above what lies over the lower edge of the window.
const BEYOND := WorldScenery.BEYOND_DEPTH
## Whoever wants something to be seen asks for it in every step.
const ASKED_FOR := 0.2
const ASIDE_SPEED := 7.0

## What else has to be seen now, in the world, and how much longer.
var _also_seen := Rect2()
var _asked := 0.0
## How far the view is aside for it. Others may move `offset`, too.
var _aside := Vector2.ZERO
## What the view depends on, and where it was in the frame before.
var _cause := []
var _center := Vector2.INF


func _init() -> void:
	limit_left = 0
	limit_top = 0
	limit_right = ExplorationWorld.WORLD_SIZE.x
	limit_bottom = ExplorationWorld.WORLD_SIZE.y


## Camera2D has moved the view just before this, unless it rests.
func _process(delta: float) -> void:
	if not is_current():
		# Another camera has the view, so this one has to set it anew afterwards.
		_cause = []
		set_process_internal(true)
		return
	_go_aside(delta)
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


## On a phone, let this part of the world be seen as well as the player: the far side of a gap,
## or somebody to go after. The view goes aside as far as it has to, so that it lies in the
## window and under no control. Everywhere else the window is large enough.
func show_too(part: Rect2) -> void:
	_also_seen = part
	_asked = ASKED_FOR


## Whether somebody asks for a part of the world to be seen now, and which one.
func is_asked() -> bool:
	return _asked > 0.0


func asked_part() -> Rect2:
	return _also_seen


func _go_aside(delta: float) -> void:
	_asked = maxf(0.0, _asked - delta)
	var goal := _way_aside() if _asked > 0.0 and Prompts.device == Prompts.Device.TOUCH else Vector2.ZERO
	var below := _below_covers()
	if below > 0.0:
		goal.y = maxf(goal.y, below)
	if goal == _aside:
		return
	var next := _aside.lerp(goal, 1.0 - exp(-ASIDE_SPEED * delta))
	if next.distance_to(goal) < 1.0:
		next = goal
	offset += next - _aside
	_aside = next


## In the world, from where the view is without it.
func _way_aside() -> Vector2:
	var shown := get_viewport_rect().size / zoom
	var first := Vector2(limit_left, limit_top)
	var last := (Vector2(limit_right, limit_bottom) - shown).max(first)
	var plain := (global_position - shown / 2.0).clamp(first, last)
	var edge := FROM_EDGE / zoom.x
	var place := _also_seen
	var way := Vector2.ZERO
	for axis in 2:
		var over := place.end[axis] - (plain[axis] + shown[axis] - edge)
		var under := place.position[axis] - (plain[axis] + edge)
		way[axis] = over if over > 0.0 else minf(under, 0.0)
	# Out from under the controls, to the middle of the window. There may be another beside it.
	# The lines with words, such as the goal at the top, lie across the window: from under
	# them the view goes up or down.
	for time in 2:
		for control: Control in get_tree().get_nodes_in_group(WorldWords.COVERS):
			if not control.is_visible_in_tree():
				continue
			var seen := Rect2((place.position - plain - way) * zoom, place.size * zoom)
			var cover := control.get_global_rect().grow(FROM_CONTROL)
			if not cover.intersects(seen):
				continue
			if control is TextureRect:
				var is_left := cover.get_center().x < shown.x * zoom.x / 2.0
				way.x += (seen.position.x - cover.end.x if is_left else seen.end.x - cover.position.x) / zoom.x
			else:
				var is_above := cover.get_center().y < shown.y * zoom.y / 2.0
				way.y += (seen.position.y - cover.end.y if is_above else seen.end.y - cover.position.y) / zoom.y
	var here := global_position - plain
	way = way.clamp(here - shown + Vector2.ONE * FROM_PLAYER, here - Vector2.ONE * FROM_PLAYER)
	return way.clamp(first - plain, last - plain)


## In the world, how far down the view has to go so that the player stands above whatever
## lies over the lower part of the window: the line with the keys and the controls for
## fingers. It goes beyond the lower edge only where the forest goes on, and nowhere else
## beyond the limits: there whatever lies over the player lets them show through.
func _below_covers() -> float:
	var player := get_parent() as PlayerController
	if player == null:
		return 0.0
	var shown := get_viewport_rect().size / zoom
	var first := Vector2(limit_left, limit_top)
	var last := (Vector2(limit_right, limit_bottom) - shown).max(first)
	var plain := (global_position - shown / 2.0).clamp(first, last)
	var body := TouchControls.BODY
	var seen := Rect2((player.global_position + body.position - plain) * zoom, body.size * zoom)
	var down := 0.0
	for control: Control in get_tree().get_nodes_in_group(WorldWords.COVERS):
		var cover := control.get_global_rect().grow(FROM_CONTROL)
		if control.is_visible_in_tree() and cover.get_center().y > shown.y * zoom.y / 2.0 and cover.intersects(seen):
			down = maxf(down, (seen.end.y - cover.position.y) / zoom.y)
	var is_whole_world := Rect2(first, Vector2(limit_right, limit_bottom) - first) == Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)
	var room := limit_bottom + (BEYOND if is_whole_world else 0) - (plain.y + shown.y)
	# Never so far that the player would leave the upper part of the window.
	room = minf(room, player.global_position.y - plain.y - FROM_PLAYER)
	return clampf(down, 0.0, maxf(room, 0.0))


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
