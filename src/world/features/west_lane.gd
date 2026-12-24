extends WorldFeature
## The lane west of Brassleaf: a strip of pasture, plough and hedge below the railway
## embankment, where the creatures of the farmland can be met until there is a way to
## the farms themselves. Like the clinic's rooms it is drawn far below the world, so
## nothing of the town shows or reaches in here. Whoever walks out of the town along
## the path or the rails comes in at the other end.

const CORNER := ExplorationWorld.LANE_CORNER
const AREA := Rect2(CORNER, ExplorationWorld.LANE_SIZE)
const TILE := WorldScenery.TILE
## One letter for every place where four tiles meet, as in SceneryLayout.
const GROUND: Array[String] = [
	"FFFFFFFFFFFFFFF",
	"PPPPPPPPPPPPPPP",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFEEEEEEF",
	"FFFFFFFFEEEEEEF",
	"FFFFFFFFEEEEEEF",
	"FFFFFFFFFFFFFFF",
	"PPPPPPPPPPPPPPP",
	"FFFFFFFFFFFFFFF",
	"FFFFFFFFFFFFFFF",
]
const FURROWS: Texture2D = preload("res://assets/gen/lane_furrows.png")
## The ploughed strip, counted from the corner like everything below.
const PLOUGH := Rect2(816, 312, 480, 144 + 48)
const RAIL_FEET := 168
const RAIL_STEP := 48
## Picture, and where its lower middle stands: the hedge with two gaps, the pasture's
## fence, and the trees that close the lane.
const THINGS: Array[Array] = [
	["shrub_berry", 60, 285], ["shrub_fern", 156, 279], ["shrub_berry", 252, 288], ["shrub_fern", 342, 282],
	["shrub_berry", 552, 285], ["shrub_fern", 648, 282], ["shrub_berry", 744, 288], ["shrub_fern", 834, 279],
	["shrub_berry", 1056, 285], ["shrub_fern", 1152, 282], ["shrub_berry", 1248, 288],
	["fence", 48, 600], ["fence", 144, 600], ["fence", 240, 600], ["fence", 528, 600], ["fence", 624, 600],
	["crate", 1272, 285],
	["tree_birch", 90, 888], ["shrub_fern", 210, 858], ["tree_oak", 360, 900], ["shrub_berry", 510, 861],
	["tree_birch", 660, 891], ["shrub_fern", 780, 858], ["tree_fir", 900, 903], ["shrub_berry", 1020, 861],
	["tree_oak", 1155, 897], ["shrub_fern", 1290, 858],
	["grass", 96, 360], ["flowers_pale", 201, 450], ["grass", 330, 372], ["flowers_gold", 432, 516], ["grass", 522, 402],
	["stones", 690, 540], ["grass", 726, 390], ["flowers_pale", 621, 471], ["grass", 111, 543], ["stone_mossy", 465, 330],
	["grass", 420, 798], ["flowers_gold", 1200, 795], ["grass", 816, 801],
]
## Where the middle of the player can be.
const WALKABLE := Rect2(27, 90, 1305, 726)

## The end of the town, on the path and on the rails.
const TOWN_END := Rect2(0, 390, 15, 210)
const BACK_IN_TOWN := Vector2(30, 456)
const LANE_END := Rect2(1323, 90, 30, 726)
const AT_THE_END := Vector2(1305, 684)
## In the town, clear of barrels and rails.
const SIGNPOST := Vector2(120, 408)
const GATE_SIGNPOST := CORNER + Vector2(57, 762)
const READ_REACH := 72.0
const TOWN_SIGN := ["West: the lane to the fields.", "East: Fernwood."]
const LANE_SIGN := ["West: the farms.", "Somebody has tied the gate shut with a wet rope. The knot is a year old."]
const FADE_SECONDS := 0.18

var _solid: Array[Rect2] = []
var _is_here := false
var _is_fading := false
var _shade: ColorRect


func setup() -> void:
	y_sort_enabled = true
	_lay_ground()
	for x in range(RAIL_STEP / 2, int(AREA.size.x), RAIL_STEP):
		_place("rail", CORNER + Vector2(x, RAIL_FEET))
	for thing in THINGS:
		_place(thing[0], CORNER + Vector2(thing[1], thing[2]))
	_place("signpost", SIGNPOST)
	_place("signpost", GATE_SIGNPOST)
	var layer := CanvasLayer.new()
	add_child(layer)
	_shade = ColorRect.new()
	_shade.color = Color(ExplorationWorld.HOLLOW_GROUND, 0.0)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_shade)
	# A saved game continues in the town, so that no save depends on this place.
	session.saving.connect(func() -> void:
		if AREA.has_point(world.player.position):
			session.player_position = BACK_IN_TOWN
	)


func interact(player_position: Vector2) -> bool:
	if _is_fading:
		return true
	if player_position.distance_to(SIGNPOST) <= READ_REACH:
		dialogue.say("Signpost", TOWN_SIGN)
		return true
	if player_position.distance_to(GATE_SIGNPOST) <= READ_REACH:
		dialogue.say("Signpost", LANE_SIGN)
		return true
	return false


func blocks(place: Vector2) -> bool:
	return _solid.any(func(base: Rect2) -> bool: return base.has_point(place))


func _physics_process(_delta: float) -> void:
	var player := world.player
	# Another feature may move the player away, after a lost battle for example.
	if _is_here and not _is_fading and not AREA.has_point(player.position):
		_leave()
	if _is_fading or not player.input_enabled:
		return
	if not _is_here and TOWN_END.has_point(player.position) and player.velocity.x < 0.0:
		_go(CORNER + AT_THE_END, "left")
	elif _is_here and LANE_END.has_point(player.position - CORNER) and player.velocity.x > 0.0:
		_go(BACK_IN_TOWN, "right")


func _go(to: Vector2, facing: String) -> void:
	_is_fading = true
	world.player.indoor_limits = func(from: Vector2, _to: Vector2) -> Vector2: return from
	await _fade_to(1.0).finished
	world.player.position = to
	world.player.face(facing)
	if AREA.has_point(to):
		_is_here = true
		world.player.indoor_limits = _limit_step
		_show(AREA)
	else:
		_leave()
	_is_fading = false
	_fade_to(0.0)


## Back in the world. The clinic's rooms see to themselves.
func _leave() -> void:
	_is_here = false
	if ClinicInside.area_at(world.player.position) == ClinicInside.Area.OUTSIDE:
		world.player.indoor_limits = Callable()
		_show(Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE))


func _show(view: Rect2) -> void:
	var camera := world._camera
	camera.limit_left = int(view.position.x)
	camera.limit_top = int(view.position.y)
	camera.limit_right = int(view.end.x)
	camera.limit_bottom = int(view.end.y)
	camera.reset_smoothing()


func _limit_step(from: Vector2, to: Vector2) -> Vector2:
	return world._slide(from, to.clamp(CORNER + WALKABLE.position, CORNER + WALKABLE.end), blocks)


func _fade_to(alpha: float) -> Tween:
	var fade := create_tween()
	fade.tween_property(_shade, "color:a", alpha, FADE_SECONDS)
	return fade


func _lay_ground() -> void:
	var layer := TileMapLayer.new()
	layer.name = "Terrain"
	layer.tile_set = WorldScenery.GROUND
	layer.position = CORNER
	layer.scale = Vector2.ONE * ExplorationWorld.PIXEL
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.z_index = WorldScenery.GROUND_Z
	add_child(layer)
	var tiles := WorldScenery._tiles_by_corners()
	for y in GROUND.size() - 1:
		for x in GROUND[y].length() - 1:
			var choices: Array = tiles[GROUND[y].substr(x, 2) + GROUND[y + 1].substr(x, 2)]
			var is_other := choices.size() > 1 and WorldScenery._chance(Vector2i(x, y), 4) == 0
			layer.set_cell(Vector2i(x, y), 0, choices[1 if is_other else 0])
	var step := FURROWS.get_size() * ExplorationWorld.PIXEL
	for y in int(PLOUGH.size.y / step.y):
		for x in int(PLOUGH.size.x / step.x):
			var strip := WorldArt.lay(self, FURROWS, CORNER + PLOUGH.position + Vector2(x, y) * step)
			strip.z_index = WorldScenery.FLOOR_Z


func _place(thing: String, feet: Vector2) -> void:
	var sprite := WorldArt.stand(self, WorldScenery.picture(thing), feet)
	if thing in WorldScenery.FLAT:
		sprite.z_index = WorldScenery.FLAT_Z
	if WorldScenery.BASES.has(thing):
		_solid.append(WorldScenery.base_of(thing, feet))
