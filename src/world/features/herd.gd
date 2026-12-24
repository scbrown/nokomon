extends WorldFeature
## The herd of the old path, seen from far away at dusk and at night. HerdWalk says where
## each of them is; this draws them. Nobody battles or befriends them: whoever comes too
## near sees them run, and they are back the next time round.

const GROWN: Texture2D = preload("res://assets/gen/herd/grown_sheet.png")
const YOUNG: Texture2D = preload("res://assets/gen/herd/young_sheet.png")
const ROWS: Dictionary[String, int] = {"down": 0, "up": 1, "right": 2, "left": 2}
## Pictures of a sheet: standing, two steps, and for a grown one the head in the grass.
const WALK: Array[int] = [1, 0, 2, 0]
const GRAZING := 3
const PICTURES_PER_SECOND := 5.0
const MOST := 5
## In world units.
const SHY := 150.0
const RUN_SPEED := 190.0
const RUN_SECONDS := 1.4
## The amber in the antlers shines over the dark: middle of each light, for each row.
const LIGHTS: Array[Array] = [
	[Vector2(8, 1), Vector2(16, 1), Vector2(7, 6), Vector2(38, 1), Vector2(30, 1), Vector2(39, 6)],
	[Vector2(8, 2), Vector2(16, 2), Vector2(7, 7), Vector2(38, 2), Vector2(30, 2), Vector2(39, 7)],
	[Vector2(24, 1), Vector2(31, 1), Vector2(45, 1), Vector2(37, 1)],
]
const GRAZING_LIGHTS: Array[Vector2] = [Vector2(37, 23), Vector2(44, 25)]
const AMBER := Color("#ffd16a")
## Over the shade of the night, see daylight.gd.
const LIGHTS_Z := 2
## Here the bank or the mill is in front of them, and hides the lights too.
const HIDDEN: Array[Rect2] = [Rect2(400, 372, 160, 76), Rect2(-60, 0, 260, 240)]

## Whoever has watched them for so long has seen it.
const WATCH_SECONDS := 2.0
const NEAR_SIGHT := 30.0
const SEEN: Dictionary[String, Array] = {
	PathDecision.UNDECIDED: [
		"Antlers come down the old path, one pair behind the other. Something glows in them, like lamps carried low.",
		"The first one lays its forehead against the bank and stands there. Then it turns, and all of them go back.",
	],
	PathDecision.THROUGH: [
		"They stopped in front of the arch, all of them. Then a small one walked through, and the others came after it.",
		"In the stubble they put their heads down and eat, as if they had done so every autumn.",
	],
	PathDecision.AROUND: [
		"They come down the path as far as the first cloth. The one in front looks past it for a long time.",
		"Then they turn west, toward the hill road. You count them, and there are fewer. The young one is not there.",
	],
	PathDecision.LANE: [
		"They come out of the arch one behind the other and go down the lane, close together. Nobody stops to eat.",
		"The last one looks across to the orchard, where the old trees were. Then it runs to catch up.",
	],
}

var _animals: Array[Animal] = []
## The time round in which they ran away, as day and round, or none.
var _ran := Vector2i(-1, -1)
var _run_seconds := 0.0
var _watched := 0.0


func setup() -> void:
	y_sort_enabled = true
	for index in MOST:
		var animal := Animal.new()
		animal.name = "Animal%d" % index
		add_child(animal)
		_animals.append(animal)
	_show_all(0.0)


func _physics_process(delta: float) -> void:
	var is_here := ExplorationWorld.is_at_farms(world.player.position)
	visible = is_here and HerdWalk.is_time(session.clock)
	if not visible:
		_run_seconds = 0.0
		return
	_show_all(delta if world.player.input_enabled else 0.0)
	if world.player.input_enabled:
		_watch(delta)


func has_run() -> bool:
	return _ran == _now()


func _now() -> Vector2i:
	return Vector2i(session.clock.day, HerdWalk.round_of(session.clock))


func _show_all(delta: float) -> void:
	var goes := PathDecision.made(session.world_state)
	var who: Array = HerdWalk.WHO[goes]
	if has_run():
		_run(delta)
		return
	for index in _animals.size():
		var step := HerdWalk.step_of(index, goes, session.clock) if index < who.size() else HerdWalk.Step.new()
		_animals[index].show_step(step, index < who.size() and who[index], session.clock)
	var player := world.player.position
	if ExplorationWorld.is_at_farms(player) and _animals.any(func(animal: Animal) -> bool:
		return animal.visible and animal.position.distance_to(player) < SHY
	):
		_ran = _now()
		_run_seconds = 0.0


## Away from the player, along the way that they came or go.
func _run(delta: float) -> void:
	_run_seconds += delta
	for animal in _animals:
		if not animal.visible:
			continue
		var way := animal.position - world.player.position
		var is_on_path := FarmsLayout.is_in(animal.position, FarmsLayout.OLD_PATH)
		var direction := Vector2(0, 1.0 if way.y > 0.0 else -1.0) if is_on_path else Vector2(-1, 0)
		animal.run(direction, delta, _run_seconds)


func _watch(delta: float) -> void:
	var goes := PathDecision.made(session.world_state)
	var fact := PathDecision.HERD_SEEN if goes == PathDecision.UNDECIDED else PathDecision.HERD_SEEN_AGAIN
	if session.world_state.get_fact(fact) or has_run():
		return
	var first := _animals[0]
	var sight := FarmsLayout.at(HerdWalk.SIGHT[goes])
	var is_near_sight := first.visible and first.position.distance_to(sight) < NEAR_SIGHT * ExplorationWorld.PIXEL
	if not is_near_sight or not WorldArt.is_near_view(self, first.position, 0.0):
		return
	_watched += delta
	if _watched < WATCH_SECONDS:
		return
	_watched = 0.0
	# Before the words, so that closing the game in the middle loses nothing.
	session.world_state.set_fact(fact, true)
	session.save()
	dialogue.say("", SEEN[goes])


## One of them, with its feet at its position.
class Animal:
	extends Node2D

	const PIXEL := ExplorationWorld.PIXEL
	var _is_young := false
	var _row := 0
	var _picture := 0
	var _is_turned := false
	var _lights := Node2D.new()

	func _init() -> void:
		texture_filter = TEXTURE_FILTER_NEAREST
		_lights.z_index = LIGHTS_Z
		_lights.draw.connect(_draw_lights)
		add_child(_lights)

	func show_step(step: HerdWalk.Step, is_young: bool, clock: WorldClock) -> void:
		visible = step.is_there
		if not visible:
			return
		position = FarmsLayout.at(step.place).snappedf(PIXEL)
		modulate.a = 1.0
		var picture := 0
		if step.is_walking:
			picture = WALK[int(clock.seconds * PICTURES_PER_SECOND + get_index()) % WALK.size()]
		elif step.is_grazing and not is_young and int(clock.seconds / 3.0 + get_index()) % 4 != 0:
			picture = GRAZING
		_show(is_young, step.facing, picture)

	## They run and are out of sight after a moment.
	func run(direction: Vector2, delta: float, seconds: float) -> void:
		position += direction * RUN_SPEED * delta
		modulate.a = 1.0 - seconds / RUN_SECONDS
		visible = seconds < RUN_SECONDS
		_show(_is_young, HerdWalk.facing_along(direction), WALK[int(seconds * 2.0 * PICTURES_PER_SECOND) % WALK.size()])

	func _show(is_young: bool, facing: String, picture: int) -> void:
		var is_turned := facing == "left"
		var row := ROWS[facing]
		if [is_young, row, picture, is_turned] == [_is_young, _row, _picture, _is_turned]:
			return
		_is_young = is_young
		_row = row
		_picture = picture
		_is_turned = is_turned
		queue_redraw()
		_lights.queue_redraw()

	func _side() -> int:
		return 32 if _is_young else 48

	func _draw() -> void:
		var side := _side()
		var radii := Vector2i(7, 3) if _is_young else Vector2i(14 if _row == 2 else 11, 4)
		for row in VisibleCreature.shadow_rows(Vector2(0, -PIXEL), radii):
			draw_rect(row, VisibleCreature.SHADOW)
		# Their feet are one pixel above the lower edge of the picture.
		var place := Rect2(Vector2(-side / 2.0, 1 - side) * PIXEL, Vector2.ONE * side * PIXEL)
		if _is_turned:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
		draw_texture_rect_region(YOUNG if _is_young else GROWN, place, Rect2(_picture * side, _row * side, side, side))
		draw_set_transform(Vector2.ZERO)

	func _draw_lights() -> void:
		var inside := (position - FarmsLayout.CORNER) / PIXEL
		if _is_young or HIDDEN.any(func(area: Rect2) -> bool: return area.has_point(inside)):
			return
		var bob := 1 if _picture in [1, 2] else 0
		for light: Vector2 in GRAZING_LIGHTS if _picture == GRAZING else LIGHTS[_row]:
			var at := (light + Vector2(-24, 1 - 48 + bob)) * PIXEL
			if _is_turned:
				at.x = -at.x - 2 * PIXEL
			_lights.draw_rect(Rect2(at - Vector2.ONE * PIXEL, Vector2.ONE * 4 * PIXEL), Color(AMBER, 0.22))
			_lights.draw_rect(Rect2(at, Vector2.ONE * 2 * PIXEL), AMBER)
