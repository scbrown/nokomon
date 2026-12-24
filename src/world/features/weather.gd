extends WorldFeature
## Rain over Brassleaf, Fernwood, the farms in the west, the ice pond, the old graves and the sanctuary: falling drops,
## rings where they land, and puddles that fill and dry again. WorldClock says when it rains. The leaves
## over the Hollow keep it out.
##
## Everything moves in steps, as if drawn frame by frame, and a drop has its place in the
## world, so it does not slide along with the view. A player who wants less movement sees
## no falling drops, only puddles and a few slow rings.

const Pool := preload("res://src/world/features/pool.gd")
const PIXEL := ExplorationWorld.PIXEL
const OUTSIDE := Rect2(0, 0, ExplorationWorld.HOLLOW_X, ExplorationWorld.WORLD_SIZE.y)

const STEPS_PER_SECOND := 15.0
const CALM_STEPS_PER_SECOND := 2.0
## For a view of 1280 x 720 units in the hardest rain.
const DROPS := 120
## Light rain has this share of them.
const LIGHT_RAIN := 0.6
const RINGS := 26
const VIEW_AREA := 1280.0 * 720.0
const POOL_RINGS := 9
## In source pixels for each step.
const FALL := Vector2(-2, 11)
const DROP_COLOR := Color("#cfe6dc8c")
const DROP_Z := 1
const FLAT_Z := -1

const RING_PICTURES: Array[Texture2D] = [
	preload("res://assets/gen/rain_ring_0.png"), preload("res://assets/gen/rain_ring_1.png"),
	preload("res://assets/gen/rain_ring_2.png"),
]
## A ring is seen for as many steps as there are pictures, then its drop is over.
const RING_STEPS := 5

## Name and upper left corner. All lie where nobody has to stand to talk or to act.
const PUDDLES: Array[Array] = [
	["puddle_wide", Vector2(327, 450)], ["puddle_small", Vector2(501, 486)], ["puddle_round", Vector2(687, 468)],
	["puddle_wide", Vector2(903, 510)], ["puddle_small", Vector2(66, 498)], ["puddle_round", Vector2(1098, 462)],
	["puddle_round", Vector2(462, 645)], ["puddle_small", Vector2(504, 744)],
	["puddle_wide", Vector2(147, 873)], ["puddle_round", Vector2(411, 888)], ["puddle_wide", Vector2(849, 879)],
	["puddle_small", Vector2(549, 885)], ["puddle_round", Vector2(1032, 855)], ["puddle_wide", Vector2(1173, 870)],
	["puddle_round", Vector2(1440, 876)], ["puddle_wide", Vector2(1668, 858)], ["puddle_small", Vector2(1386, 855)],
	["puddle_round", Vector2(1845, 495)], ["puddle_small", Vector2(1455, 360)], ["puddle_wide", Vector2(1713, 207)],
]

var _puddles: Array[Sprite2D] = []
var _ground_rings: Node2D
var _pool_rings: Node2D
var _drops: Node2D
## Places on the open water, in world units.
var _water: Array[Vector2] = []
var _seconds := 0.0
var _step := 0
var _shown_wetness := -1.0


func setup() -> void:
	y_sort_enabled = true
	for puddle in PUDDLES:
		var sprite := WorldArt.lay(self, WorldArt.generated(puddle[0]), puddle[1])
		sprite.z_index = FLAT_Z
		_puddles.append(sprite)
	_ground_rings = _add_layer(_draw_ground_rings, FLAT_Z)
	# Just in front of the water, behind the reeds and everybody at the shore.
	_pool_rings = _add_layer(_draw_pool_rings, 0)
	_pool_rings.position.y = Pool.ORIGIN.y + 1
	_drops = _add_layer(_draw_drops, DROP_Z)
	session.world_state.changed.connect(func(key: StringName) -> void:
		if key in [WaterDecision.FACT, Pool.SNAGS_CLEARED]:
			_water.clear()
	)
	_show()


func _process(delta: float) -> void:
	_show()
	if session.clock.rain() == 0.0:
		return
	_seconds += delta
	var length := 1.0 / (STEPS_PER_SECOND if Settings.shaking_and_flashes else CALM_STEPS_PER_SECOND)
	if _seconds < length:
		return
	_seconds = fmod(_seconds, length)
	_step += 1
	for layer: Node2D in [_ground_rings, _pool_rings, _drops]:
		layer.queue_redraw()


func _show() -> void:
	var is_falling := session.clock.rain() > 0.0
	_ground_rings.visible = is_falling
	_pool_rings.visible = is_falling
	_drops.visible = is_falling and Settings.shaking_and_flashes
	# In a few steps, not in every frame.
	var wetness := snappedf(session.clock.wetness(), 0.1)
	if wetness != _shown_wetness:
		_shown_wetness = wetness
		for sprite in _puddles:
			sprite.visible = wetness > 0.0
			sprite.modulate.a = wetness


## The part of the world in the window that lies under the open sky. Empty in a room.
func _wet_view() -> Rect2:
	var viewport := get_viewport()
	var view := viewport.get_canvas_transform().affine_inverse() * viewport.get_visible_rect()
	for place: Rect2 in [OUTSIDE, FarmsLayout.AREA, Rect2(PondInside.ORIGIN, PondInside.SIZE * PIXEL), Rect2(FenInside.ORIGIN, FenInside.SIZE * PIXEL)]:
		if view.intersects(place):
			return view.intersection(place)
	var sanctuary := ClinicInside.OPEN_TO_THE_SKY[0]
	return view.intersection(Rect2(ClinicInside.at(sanctuary.position), sanctuary.size * PIXEL))


func _draw_drops() -> void:
	var view := _wet_view()
	if not view.has_area():
		return
	var color := DROP_COLOR * session.clock.light()
	color.a = DROP_COLOR.a
	var strength := session.clock.rain() * lerpf(LIGHT_RAIN, 1.0, session.clock.downpour())
	for index in int(DROPS * strength * view.get_area() / VIEW_AREA):
		var start := Vector2(_chance(index, 1), _chance(index, 2)) * 4096.0
		var at := _into(view, start + FALL * PIXEL * _step)
		_drops.draw_rect(Rect2(at, Vector2(1, 4) * PIXEL), color)
		_drops.draw_rect(Rect2(at + Vector2(1, -4) * PIXEL, Vector2(1, 4) * PIXEL), color)


func _draw_ground_rings() -> void:
	var view := _wet_view()
	if not view.has_area():
		return
	for index in int(RINGS * session.clock.rain() * view.get_area() / VIEW_AREA):
		var life := _step + index
		var drop := life / RING_STEPS
		_draw_ring(_ground_rings, _into(view, Vector2(_chance(index, drop), _chance(index + 500, drop)) * 4096.0), life)
	if not view.intersects(OUTSIDE):
		return
	for index in PUDDLES.size():
		var size := _puddles[index].texture.get_size() * PIXEL
		var life := _step + index * 2
		var place := Vector2(_chance(index + 900, life / RING_STEPS), _chance(index + 950, life / RING_STEPS))
		if view.has_point(PUDDLES[index][1]):
			_draw_ring(_ground_rings, PUDDLES[index][1] + size * (Vector2(0.2, 0.3) + place * Vector2(0.6, 0.4)), life)


func _draw_pool_rings() -> void:
	if _water.is_empty():
		_water = _open_water()
	if _water.is_empty() or not _wet_view().intersects(Rect2(Pool.ORIGIN, Vector2.ONE * Pool.SIZE)):
		return
	for index in POOL_RINGS:
		var life := _step + index
		var place := _water[int(_chance(index + 700, life / RING_STEPS) * _water.size())]
		_draw_ring(_pool_rings, place - _pool_rings.position, life)


## `middle` is where the drop lands.
func _draw_ring(layer: Node2D, middle: Vector2, life: int) -> void:
	var picture := ring_picture(life)
	var size := picture.get_size() * PIXEL
	layer.draw_texture_rect(picture, Rect2((middle - size / 2).snappedf(PIXEL), size), false)


## How a ring looks after so many steps.
static func ring_picture(life: int) -> Texture2D:
	return RING_PICTURES[mini(life % RING_STEPS * RING_PICTURES.size() / RING_STEPS, RING_PICTURES.size() - 1)]


## Where the pool that is drawn now has water. A dry one has none.
func _open_water() -> Array[Vector2]:
	var result: Array[Vector2] = []
	var pool: Node2D = world.get_node_or_null("Pool")
	if pool == null or not pool.visible:
		return result
	var picture: Image = pool._surface.get_image()
	for y in range(8, Pool.SHEET - 8, 5):
		for x in range(10, Pool.SHEET - 10, 5):
			var color := picture.get_pixel(x, y)
			# Only water is more blue than green.
			if color.a > 0.0 and color.b > color.g:
				result.append(Pool.ORIGIN + Vector2(x, y) * PIXEL)
	return result


## The same place in the world for the same drop, as long as it is in view.
static func _into(view: Rect2, place: Vector2) -> Vector2:
	return (view.position + (place - view.position).posmodv(view.size)).snappedf(PIXEL)


## Looks like chance, but is the same for the same drop: from 0 up to 1.
static func _chance(index: int, drop: int) -> float:
	var mixed := (index * 73856093) ^ (drop * 19349663)
	mixed = (mixed ^ (mixed >> 13)) * 1274126177 & 0x7fffffff
	return float(mixed >> 7 & 0xffff) / 65536.0


func _add_layer(draw_it: Callable, z: int) -> Node2D:
	var layer := Node2D.new()
	layer.z_index = z
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.draw.connect(draw_it)
	add_child(layer)
	return layer
