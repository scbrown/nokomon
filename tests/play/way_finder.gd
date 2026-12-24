extends RefCounted
## Finds a way over the ground for the story player: round everything the game does
## not let the player into, and in a wide bend round creatures. It asks the game
## where a step would end and knows no places itself, so a rebuilt town needs no
## change. It looks at the area that the camera may show, so it works in a room too.

const CELL := 12.0
## No real place: the farms lie west of zero, so any small number could be one.
const NO_CELL := Vector2i.MAX
## How much longer a way may be to stay clear of a creature.
const NEAR_CREATURE := 6.0
const CREATURE_ROOM := 96.0
## The same for the whole home of one that hunts.
const HUNTED_GROUND := 4.0

var _world: Node2D
var _grid := AStarGrid2D.new()
var _is_known := false


func _init(world: Node2D) -> void:
	_world = world
	_grid.cell_size = Vector2.ONE * CELL
	_grid.offset = _grid.cell_size / 2
	# Never between two solid cells that touch at a corner.
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES


## What is solid may have changed, so look at it again the next time. Asking about
## every cell is slow, so this is for when a way is missing or does not work.
func forget() -> void:
	_is_known = false


## Look at the world as it is now. `goal` is a creature to go to, not to avoid.
func look(goal: Node2D = null) -> void:
	var camera: Camera2D = _world._camera
	var from := Vector2i((Vector2(camera.limit_left, camera.limit_top) / CELL).floor())
	var to := Vector2i((Vector2(camera.limit_right, camera.limit_bottom) / CELL).ceil())
	var region := Rect2i(from, to - from)
	if not _is_known or region != _grid.region:
		_grid.region = region
		_grid.update()
		var bodies := _has_bodies()
		for y in range(from.y, to.y):
			for x in range(from.x, to.x):
				var cell := Vector2i(x, y)
				_grid.set_point_solid(cell, is_solid(_grid.get_point_position(cell), bodies))
		_is_known = true
	_grid.fill_weight_scale_region(_grid.region, 1.0)
	for creature: Node2D in _world._creatures:
		if creature == goal or creature.is_away or not creature.visible or creature.behavior_rules == null:
			continue
		if creature.behavior == "aggressive":
			_weigh(creature.spawn.home, HUNTED_GROUND)
		_weigh(Rect2(creature.feet(), Vector2.ZERO).grow(CREATURE_ROOM), NEAR_CREATURE)


func is_solid(place: Vector2, ask_bodies := true) -> bool:
	var player: PlayerController = _world.player
	if player.limit_step(player.position, place) != place:
		return true
	return ask_bodies and player.test_move(Transform2D(0.0, place), Vector2.ZERO)


## The way from one place to another as places to pass, without the first. When
## the goal itself is solid it ends as near as possible. Empty if there is none
## that ends within `reach`.
func way(from: Vector2, to: Vector2, reach: float) -> PackedVector2Array:
	var start := _free_cell(from, 60.0)
	var end := _free_cell(to, reach)
	if start == NO_CELL or end == NO_CELL:
		return []
	var path := _grid.get_point_path(start, end)
	if path.is_empty():
		return []
	# The last step leads to the very place, unless that is solid.
	if not is_solid(to):
		path.append(to)
	return path.slice(1) if path.size() > 1 else path


## The free cell nearest to a place, or NO_CELL if none is within `reach`.
func _free_cell(place: Vector2, reach: float) -> Vector2i:
	var middle := Vector2i((place / CELL).floor())
	var best := NO_CELL
	var best_distance := maxf(reach, CELL)
	var rings := ceili(best_distance / CELL)
	for y in range(middle.y - rings, middle.y + rings + 1):
		for x in range(middle.x - rings, middle.x + rings + 1):
			var cell := Vector2i(x, y)
			if not _grid.is_in_boundsv(cell) or _grid.is_point_solid(cell):
				continue
			var distance := _grid.get_point_position(cell).distance_to(place)
			if distance < best_distance:
				best = cell
				best_distance = distance
	return best


func _weigh(area: Rect2, weight: float) -> void:
	var from := Vector2i((area.position / CELL).floor())
	var to := Vector2i((area.end / CELL).ceil())
	_grid.fill_weight_scale_region(Rect2i(from, to - from).intersection(_grid.region), weight)


## Asking the physics about every cell is slow, and so far nothing in the world
## is a body.
func _has_bodies() -> bool:
	return not _world.find_children("*", "StaticBody2D", true, false).is_empty()
