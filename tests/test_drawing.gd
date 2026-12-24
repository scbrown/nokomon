extends SceneTree
## The game draws only what has changed: while the player stands still, nothing in the
## world asks to be drawn anew in every step, and the view rests. When something moves
## again, the view follows exactly as it would without its rest.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const PLACES := {"town": Vector2(430, 500), "Fernwood": Vector2(1250, 620), "the Hollow": Vector2(2100, 520)}
const SECONDS := 4
## An animation has a few pictures in a second, but a second has sixty steps.
const MOST_IN_A_SECOND := 12

var failures := 0
var _main: Main
## How often each node was drawn since _count_drawing().
var _drawn: Dictionary[Node, int] = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	for place: String in PLACES:
		# Also with the lesson of the ferns still to come, which has signs of its own.
		_main.session.world_state.set_fact(&"adaptation_glow", place == "the Hollow")
		await _test_standing_still(place)
	await _test_signs_that_wait()
	await _test_view()
	await _test_view_elsewhere()
	_main.free()
	await _test_far_creatures()
	await _test_mill()
	await _test_start_menu()
	print("drawing: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_standing_still(place: String) -> void:
	_main.world.place_player(PLACES[place])
	# The line at the top goes away, the familiar lies down and the view arrives.
	await _seconds(NoticeLine.SECONDS + 3)
	_count_drawing(_main)
	var rests := true
	for step in SECONDS * 60:
		await physics_frame
		rests = rests and not _main.world._camera.is_processing_internal()
	_expect(rests, "the view rests in %s" % place)
	_expect_little("in " + place)


## The words at the burrow stay until the player helps, and are drawn once.
func _test_signs_that_wait() -> void:
	var burrow := _main.world.get_node("Burrow")
	_main.world.place_player(burrow.PLACE + Vector2(0, 75))
	for step in 1200:
		if burrow._stuck:
			break
		await physics_frame
	_expect(burrow._stuck, "the vole needs help")
	await _seconds(2)
	_count_drawing(burrow)
	await _seconds(SECONDS)
	_expect(burrow._stuck and not burrow._words().is_empty(), "it still waits")
	_expect_little("at the burrow")


## The same walk twice, once with a view that never rests.
func _test_view() -> void:
	var views := []
	for may_rest: bool in [true, false]:
		_main.world.place_player(PLACES.town)
		await _seconds(4)
		var seen := []
		for action: String in ["", "move_right", "", "move_down", ""]:
			if not action.is_empty():
				Input.action_press(action)
			for step in 150:
				if not may_rest:
					_main.world._camera.set_process_internal(true)
				await process_frame
				seen.append(root.canvas_transform)
			if not action.is_empty():
				Input.action_release(action)
		# Something else than the player moves it.
		for offset: Vector2 in [Vector2(0, 150), Vector2.ZERO]:
			_main.world._camera.offset = offset
			for step in 150:
				if not may_rest:
					_main.world._camera.set_process_internal(true)
				await process_frame
				seen.append(root.canvas_transform)
		views.append(seen)
	_expect(views[0][0] != views[0][400], "the view has moved")
	_expect(views[0] == views[1], "the view moves the same with and without a rest")

	# Another camera takes the view for a while.
	var before := root.canvas_transform
	var other := WorldCamera.new()
	other.position = PLACES.Fernwood
	root.add_child(other)
	other.make_current()
	await _seconds(1)
	_expect(root.canvas_transform != before, "another camera has the view")
	_main.world._camera.make_current()
	await _seconds(1)
	_expect(root.canvas_transform == before, "and gives it back")
	other.free()


## Whoever nobody can see goes on without being moved on the canvas, and is at the same
## place at the same time as if it were seen: also when the player comes at once.
func _test_far_creatures() -> void:
	var ends := []
	for hides: bool in [true, false]:
		var main: Main = load("res://src/main/main.tscn").instantiate()
		main.session.world_state.set_fact(&"familiar_name", "Wick")
		root.add_child(main)
		await physics_frame
		var moth := main.world.creature_named("Gloamoth")
		var moved := {}
		var start := moth.feet()
		for step in 1000:
			if not hides:
				main.world._wild.show_all()
			await physics_frame
			moved[moth.position] = true
		_expect(moth.feet().distance_to(start) > 20.0, "it walks about")
		_expect(moved.size() <= 2 if hides else moved.size() > 200, "it is moved %d times, %s" % [moved.size(), hides])
		main.world.set_player_input_enabled(false)
		main.world.place_player(PLACES.Fernwood)
		ends.append(main.world._wild.creatures.map(func(creature: VisibleCreature) -> Vector2: return creature.position))
		main.free()
	# In sight the feet are counted from the picture, which rounds them a little differently.
	var is_same := range(ends[0].size()).all(func(index: int) -> bool: return ends[0][index].distance_to(ends[1][index]) < 0.01)
	_expect(is_same, "everybody is where they should be: %s, %s" % ends)


## The talks after the water decision look at places far from the player.
func _test_view_elsewhere() -> void:
	var moth := _main.world.creature_named("Gloamoth")
	_main.world.place_player(PLACES.town)
	await _seconds(1)
	_expect(not moth.is_in_sight, "nobody sees it from the town")
	_main.world.set_player_input_enabled(false)
	var camera := WorldCamera.new()
	camera.position = moth.feet()
	root.add_child(camera)
	camera.make_current()
	await _seconds(0.1)
	_expect(moth.is_in_sight and moth.position == moth.feet() - Vector2(0, VisibleCreature.GROUND), "it is there for another camera")
	camera.free()
	_main.world._camera.make_current()
	_main.world.set_player_input_enabled(true)


## The mill turns after one of the water decisions, but not for the Hollow.
func _test_mill() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	root.add_child(_main)
	await _test_standing_still("the Hollow")
	var wheel: AnimatedSprite2D = _main.world.get_node("TownWater")._turning_mill
	_expect(not wheel.is_playing(), "nobody sees the wheel from the Hollow")
	_main.world.place_player(Vector2(735, 400))
	await _seconds(0.1)
	_expect(wheel.is_playing(), "the wheel turns before the player")
	_main.free()


func _test_start_menu() -> void:
	var folder := DirAccess.create_temp("nokomon_drawing_test")
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(folder.get_current_dir().path_join("save.json"))
	root.add_child(menu)
	await _seconds(1)
	_count_drawing(menu)
	await _seconds(SECONDS)
	var town := menu.get_node("EveningTown")
	_expect(_drawn.get(town, 0) >= 8 * SECONDS and _drawn[town] <= 11 * SECONDS, "the fireflies move: %d" % _drawn.get(town, 0))
	_drawn.erase(town)
	_expect_little("in the start menu")
	menu.free()


func _count_drawing(parent: Node) -> void:
	_drawn.clear()
	for node: Node in parent.find_children("*", "CanvasItem", true, false):
		var count := func() -> void: _drawn[node] = _drawn.get(node, 0) + 1
		if not node.has_meta(&"counted"):
			node.set_meta(&"counted", true)
			(node as CanvasItem).draw.connect(count)


func _expect_little(where: String) -> void:
	for node in _drawn:
		var is_seen := not node is Node2D or WorldArt.is_near_view(node, (node as Node2D).global_position, 400.0)
		_expect(_drawn[node] <= (MOST_IN_A_SECOND * SECONDS if is_seen else 0), "%s is drawn %d times in %d s %s" % [node.get_path(), _drawn[node], SECONDS, where])


func _seconds(seconds: float) -> void:
	for step in roundi(seconds * 60.0):
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
