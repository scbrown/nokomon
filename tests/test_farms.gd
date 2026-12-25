extends SceneTree
## The farms in the running game, with a temporary save: the way there and back, that
## nobody is shut in, what one can find, read, hear from people and sleep on, both states
## of the old path, and that a saved game goes on there.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Farms := preload("res://src/world/features/farms.gd")
const Folk := preload("res://src/world/features/farm_folk.gd")
const OldPath := preload("res://src/world/features/old_path.gd")
const Slag := preload("res://src/world/features/slag.gd")
const Landmarks := preload("res://src/world/features/landmarks.gd")
const IN_TOWN := Vector2(60, 456)
## Every place on this grid is looked at.
const GRID := 12
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
## A grown creature is 48 source pixels wide.
const HALF_GROWN := 23
const TOWARDS_OLD_PATH := Vector2(484, 340)
const BEHIND_THE_LINE := Vector2(484, 484)

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_farms_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	await _test_way_in_and_out()
	_test_nothing_covers_them()
	_test_everything_can_be_reached()
	await _test_signposts_and_gate()
	await _test_people()
	await _test_landmarks()
	await _test_rest()
	_test_compass()
	await _test_states()
	await _test_saves()
	main.free()
	_folder = null
	print("farms: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_way_in_and_out() -> void:
	var facts := main.session.world_state
	_expect(not facts.get_fact(FarmsLayout.FOUND), "nobody has been there yet")
	main.world.place_player(IN_TOWN)
	await _walk_until("move_left", _is_here, "the path out of town leads to the farms")
	await _seconds(0.5)
	_expect(facts.get_fact(FarmsLayout.FOUND) and SaveStore.new(_path).load_save().world.get_fact(FarmsLayout.FOUND) == true, "the first visit is saved")
	_expect(main.dialogue.visible and main.dialogue._message.text == Farms.ARRIVED[0], "and told once")
	await _finish_talking()
	var world := main.world
	var camera := world._camera
	_expect(world.battle_place() == &"farms", "battles have open fields around them")
	_expect(world.is_safe_ground(world.player.position), "the road from town is safe")
	_expect(not world.is_safe_ground(FarmsLayout.at(Vector2(1080, 580))), "the pasture is not")
	_expect(_view(camera) == FarmsLayout.AREA, "the view stays at the farms")
	var familiar := world.get_node("Familiar")
	_expect(ExplorationWorld.is_at_farms(familiar.companion.position), "the familiar comes too")
	var lines := {}
	for place: Vector2 in [Vector2(1000, 300), Vector2(488, 60), Vector2(200, 700), Vector2(120, 290), Vector2(1000, 700)]:
		lines[familiar.line_at(FarmsLayout.at(place))] = true
	_expect(lines.size() == 5, "and has something to say in five places")
	await _walk_until("move_right", func() -> bool: return not _is_here(), "the road leads back")
	await _seconds(0.5)
	_expect(world.player.position.distance_to(Farms.BACK_IN_TOWN) < 120, "into the town: %s" % world.player.position)
	_expect(_view(camera) == Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE), "with the view of the town")
	_expect(not world.player.indoor_limits.is_valid(), "and its limits")
	await _enter(FarmsLayout.BY_ROAD_END)
	_expect(not main.dialogue.visible, "nothing is told the second time")


func _test_nothing_covers_them() -> void:
	for night: Rect2 in [
		Rect2(ClinicInside.at(ClinicInside.DARK.position), ClinicInside.DARK.size * ClinicInside.PIXEL),
		Rect2(DenInside.at(DenInside.DARK.position), DenInside.DARK.size * DenInside.PIXEL),
	]:
		_expect(not night.intersects(FarmsLayout.AREA), "the farms are clear of the night at %s" % night)
	_expect(not FarmsLayout.AREA.intersects(Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)), "and of the town")


## In both states of the field and of the line, and after every answer.
func _test_everything_can_be_reached() -> void:
	var facts := main.session.world_state
	for state: Array in [
		[false, false, ""], [true, false, ""], [false, true, ""], [true, true, PathDecision.THROUGH],
		[false, false, PathDecision.AROUND], [false, true, PathDecision.LANE],
	]:
		facts.set_fact(FarmsLayout.FIELD_LEFT, state[0])
		facts.set_fact(FarmsLayout.UNDERPASS_BUILT, state[1])
		facts.set_fact(PathDecision.FACT, state[2])
		var label := "field left %s, underpass %s, answer '%s': " % state
		var free := _free_cells()
		var reached := _reached(free, FarmsLayout.BY_ROAD_END)
		# Only a line leads up to the shelf over the sand pit, and test_gliding.gd goes there.
		var shelf := Rect2(FarmsLayout.SHELF.position * 3, FarmsLayout.SHELF.size * 3).grow(1)
		var shut_in := free.keys().filter(func(cell: Vector2i) -> bool: return not reached.has(cell) and not shelf.has_point(Vector2(cell * GRID)))
		_expect(shut_in.is_empty(), label + "%d places have no way to the road: %s" % [shut_in.size(), shut_in.slice(0, 6).map(func(cell: Vector2i) -> Vector2: return Vector2(cell * GRID) / 3)])
		var goals := {"hay": [Farms.HAY, Farms.REACH], "signpost": [Farms.SIGNPOST, Farms.REACH], "gate": [OldPath.GATE, OldPath.REACH]}
		for id in Folk.PEOPLE:
			for place: Vector2 in PeopleDay.PEOPLE[StringName(id)].way:
				goals["%s at %s" % [id, place]] = [(place - FarmsLayout.CORNER) / 3, Folk.REACH]
		for place in Landmarks.PLACES:
			goals[place.name] = [place.place, place.reach]
		for stone in Landmarks.STONES:
			goals["stone %s" % stone] = [stone, Landmarks.REACH]
		goals.merge({"the slag board": [Slag.BOARD, Slag.BOARD_REACH], "the gap in the lime": [Slag.GAP, Slag.GAP_REACH], "the puddle": [Slag.PUDDLE, Slag.WATER_REACH], "the pond": [Slag.POND, Slag.WATER_REACH]})
		for part in OldPath.LOADS:
			goals[part] = [OldPath.LOADS[part].place, OldPath.REACH]
		for goal: String in goals:
			var at: Vector2 = goals[goal][0] * 3
			_expect(reached.keys().any(func(cell: Vector2i) -> bool: return Vector2(cell * GRID).distance_to(at) < goals[goal][1] - GRID), label + "there is a way to: " + goal)
		for spawn in _spawns():
			var home := Rect2(spawn.home.position - FarmsLayout.CORNER, spawn.home.size)
			var open := free.keys().filter(func(cell: Vector2i) -> bool: return home.has_point(Vector2(cell * GRID)))
			_expect(open.size() > 100, label + "%s has room at home: %d" % [spawn.id, open.size()])
	facts.set_fact(FarmsLayout.FIELD_LEFT, false)
	facts.set_fact(FarmsLayout.UNDERPASS_BUILT, false)
	facts.set_fact(PathDecision.FACT, PathDecision.UNDECIDED)
	_expect(_spawns().size() == 6, "all six creatures live here")


func _test_signposts_and_gate() -> void:
	main.world.place_player(Farms.TOWN_SIGNPOST + Vector2(0, 40))
	await _press(KEY_F)
	_expect(_text() == Farms.TOWN_SIGN[0], "the sign in the town names the farms")
	await _finish_talking()
	await _enter(Farms.SIGNPOST + Vector2(0, 14))
	await _press(KEY_F)
	_expect(_text() == Farms.FARM_SIGN[0], "the sign at the farms names the town")
	await _finish_talking()
	await _enter(OldPath.GATE - Vector2(0, 14))
	await _press(KEY_F)
	_expect(_text() == OldPath.GATE_LINES[0], "the gate is tied shut")
	await _finish_talking()


func _test_people() -> void:
	var folk := main.world.get_node("FarmFolk")
	for id in Folk.PEOPLE:
		await _enter((folk.place_of(id) - FarmsLayout.CORNER) / 3 + Vector2(0, 16))
		await _press(KEY_F)
		_expect(_text() == folk.lines_of(id)[0], "%s speaks" % id)
		await _physics(1)
		_expect(folk._folk._people[StringName(id)].animation == &"idle_down", "and looks at the player")
		await _finish_talking()
	var facts := main.session.world_state
	var told := {}
	# Unnoticed by the rest of the game, which would show its last scene.
	facts.set_block_signals(true)
	for goes_to: String in ["", "town", "pool"]:
		facts.set_fact(WaterDecision.FACT, goes_to)
		told[folk.lines_of("farmer")[-1]] = true
	_expect(told.size() == 3, "the farmer knows where the water went")
	facts.set_fact(WaterDecision.FACT, "")
	facts.set_block_signals(false)
	var before: String = folk.lines_of("farmhand")[0]
	facts.set_fact(&"befriended_galewit", true)
	_expect(folk.lines_of("farmhand")[0] != before, "the farmhand misses the bird")
	facts.set_fact(&"befriended_galewit", false)


func _test_landmarks() -> void:
	var facts := main.session.world_state
	_expect(Landmarks.PLACES.map(func(place: Dictionary) -> StringName: return place.fact) == Array(FarmsLayout.LANDMARKS), "the guide knows every landmark")
	# Whoever lives there has tests of its own.
	for creature in main.world._creatures:
		creature.leave(1000.0)
	var spots := {
		&"landmark_mill": Vector2(110, 284), &"landmark_old_path": Vector2(518, 358),
		&"landmark_split_oak": Vector2(822, 652), &"landmark_ring": Vector2(1100, 672),
	}
	for place in Landmarks.PLACES:
		var had: int = _count(place.get("item", &""))
		await _enter(spots[place.fact])
		await _press(KEY_F)
		_expect(_text() == place.lines[0], "%s is told: %s" % [place.name, _text()])
		_expect(SaveStore.new(_path).load_save().world.get_fact(place.fact) == true, "and saved at once")
		_expect(_count(place.get("item", &"")) == had + place.get("count", 0), "with what lies there")
		await _finish_talking()
		await _moment()
		await _press(KEY_F)
		_expect(_text() == place.again and _count(place.get("item", &"")) == had + place.get("count", 0), "%s gives nothing twice" % place.name)
		await _finish_talking()
	# A full satchel leaves it for another time.
	var oak: Dictionary = Landmarks.PLACES[2]
	facts.set_fact(oak.fact, false)
	main.session.inventory.add_item(ContentCatalog.item(oak.item), 1000)
	await _enter(spots[oak.fact])
	await _press(KEY_F)
	_expect(not facts.get_fact(oak.fact), "with a full satchel the seeds stay where they are")
	await _finish_talking()
	facts.set_fact(oak.fact, true)


func _test_rest() -> void:
	await _enter(Farms.HAY + Vector2(0, 14))
	main.session.heal_party()
	main.session.clock.sleep_until(WorldClock.Part.EVENING)
	await _press(KEY_F)
	_expect(_text() == Farms.HAY_DRY and main.dialogue._options.get_child_count() == 0, "nobody is tired, and it is dusk already")
	await _finish_talking()
	var tired := main.session.party[0]
	tired.current_hp = 1
	await _moment()
	await _press(KEY_F)
	await _press(KEY_F)
	await _seconds(0.3)
	_expect(tired.current_hp == 1 and not main.dialogue.visible, "the first answer changes nothing")
	await _moment()
	var hour := main.session.clock.seconds
	await _press(KEY_F)
	await _press(KEY_S)
	await _press(KEY_F)
	await _seconds(2.0)
	_expect(tired.current_hp == tired.max_hp(), "the hay heals")
	_expect(_text() == Farms.HAY_SLEPT, "and says so")
	_expect(main.session.clock.seconds >= hour + Farms.Clinic.NAP_SECONDS, "as long as a nap on the straw")
	_expect(SaveStore.new(_path).load_save().party[0].current_hp == tired.max_hp(), "and the rest is saved")
	await _finish_talking()
	_expect(main.world.player.input_enabled, "the player walks on")


func _test_compass() -> void:
	var points := func(place: Vector2) -> String: return ItemUse._point_to_spring(FarmsLayout.at(place))
	_expect(points.call(Vector2(1000, 300)).contains("east"), "the compass points to the spring, which is east: " + points.call(Vector2(1000, 300)))
	_expect(points.call(TOWARDS_OLD_PATH).contains("north and south"), "but on the old path it swings along it")


func _test_states() -> void:
	var facts := main.session.world_state
	var feature := main.world.get_node("Farms")
	_expect(not _goes_straight(TOWARDS_OLD_PATH, BEHIND_THE_LINE), "the line is closed")
	_expect(feature.blocks(FarmsLayout.at(Vector2(484, 640))), "and barley stands on the path")
	facts.set_fact(FarmsLayout.UNDERPASS_BUILT, true)
	_expect(_goes_straight(TOWARDS_OLD_PATH, BEHIND_THE_LINE), "an underpass opens it")
	for side: int in [-HALF_GROWN, HALF_GROWN]:
		_expect(_goes_straight(Vector2(480 + side, 340), Vector2(480 + side, 484)), "wide enough for a grown creature at %d" % side)
	facts.set_fact(FarmsLayout.FIELD_LEFT, true)
	_expect(_goes_straight(Vector2(484, 20), Vector2(484, 780)), "with the field left, the old path goes all the way through")
	# One can be on the spot when it closes again, and walks out.
	facts.set_fact(FarmsLayout.FIELD_LEFT, false)
	facts.set_fact(FarmsLayout.UNDERPASS_BUILT, false)
	await _enter(Vector2(484, 400))
	await _walk_until("move_up", func() -> bool: return main.world.player.position.y < FarmsLayout.at(Vector2(0, 360)).y, "nobody is caught in the bank")


func _test_saves() -> void:
	await _enter(Vector2(200, 690))
	main.session.save()
	main.free()
	await _start()
	_expect(main.world.player.position == FarmsLayout.at(Vector2(200, 690)), "a saved game goes on in the orchard: %s" % main.world.player.position)
	await _physics(3)
	_expect(_view(main.world._camera) == FarmsLayout.AREA, "with its view")
	main.world.place_player(ExplorationWorld.FORMER_LANE.get_center())
	_expect(main.world.player.position == FarmsLayout.at(FarmsLayout.BY_ROAD_END), "a game saved in the former lane goes on at the farms")
	_expect(main.world.is_safe_ground(main.world.player.position), "on safe ground")


# --- Helpers ---


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	# What the neighbors propose is heard already: test_proposals.gd has it.
	for who: StringName in Remembrance.NAMES:
		Proposals.note_said(who, main.session.world_state)
	root.add_child(main)
	await _settle()


func _is_here() -> bool:
	return ExplorationWorld.is_at_farms(main.world.player.position)


## Stand at this place of the farms, in source pixels.
func _enter(inside: Vector2) -> void:
	main.world.player.position = FarmsLayout.at(inside)
	await _physics(3)


func _spawns() -> Array[SpawnDefinition]:
	return ContentCatalog.spawns().filter(func(spawn: SpawnDefinition) -> bool: return ExplorationWorld.is_at_farms(spawn.position))


func _view(camera: Camera2D) -> Rect2:
	var corner := Vector2(camera.limit_left, camera.limit_top)
	return Rect2(corner, Vector2(camera.limit_right, camera.limit_bottom) - corner)


func _free_cells() -> Dictionary[Vector2i, bool]:
	var free: Dictionary[Vector2i, bool] = {}
	for y in range(GRID, int(FarmsLayout.SIZE.y), GRID):
		for x in range(GRID, int(FarmsLayout.SIZE.x), GRID):
			var place := FarmsLayout.CORNER + Vector2(x, y)
			if main.world._inside_world(place, place) == place and not main.world._is_blocked(place):
				free[Vector2i(x, y) / GRID] = true
	return free


func _reached(free: Dictionary[Vector2i, bool], from: Vector2) -> Dictionary[Vector2i, bool]:
	var start := Vector2i(from * 3 / GRID)
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var next: Array[Vector2i] = [start]
	var index := 0
	while index < next.size():
		var at := next[index]
		index += 1
		for side in SIDES:
			var cell := at + side
			if free.has(cell) and not reached.has(cell) and not main.world._is_blocked(FarmsLayout.CORNER + Vector2(at + cell) * GRID / 2):
				reached[cell] = true
				next.append(cell)
	return reached


func _goes_straight(from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to))
	for index in steps + 1:
		if main.world._is_blocked(FarmsLayout.at(from.lerp(to, float(index) / steps))):
			return false
	return true


func _count(item: StringName) -> int:
	var entry := main.session.inventory.find_entry(item)
	return entry.quantity if entry != null else 0


func _text() -> String:
	return main.dialogue._message.text if main.dialogue.visible else ""


func _walk_until(action: String, done: Callable, label: String) -> void:
	Input.action_press(action)
	for tick in 240:
		if done.call():
			break
		await _physics(1)
	Input.action_release(action)
	_expect(done.call(), label)


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _finish_talking() -> void:
	for press in 20:
		if not main.dialogue.visible:
			return
		await _press(KEY_F)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)

## Whoever has just talked answers the same player again only a moment later.
func _moment() -> void:
	for frame in ceili(ExplorationWorld.TALKED_SECONDS * 60) + 1:
		await process_frame
