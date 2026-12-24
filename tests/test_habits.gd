extends SceneTree
## What the familiar does by itself since each decision, in the running game with a
## temporary save: it goes there while the player rests near, comes along when they walk on,
## is in nobody's way, and leaves at once for whoever needs it.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
## Day and seconds, both without rain.
const NOON := Vector2(2, 300)
const DUSK := Vector2(2, 400)
## Which decision, its answer, where the player rests, and whether it is only from dusk on.
const CASES: Array[Array] = [
	["water", WaterDecision.TOWN, Vector2(840, 402), false],
	["water", WaterDecision.POOL, Vector2(1860, 800), false],
	["path", PathDecision.THROUGH, FarmsLayout.CORNER + Vector2(550, 484) * 3, true],
	["path", PathDecision.AROUND, FarmsLayout.CORNER + Vector2(476, 290) * 3, true],
	["path", PathDecision.LANE, FarmsLayout.CORNER + Vector2(484, 610) * 3, false],
]

var failures := 0
var main: Main
var _familiar: WorldFeature
var _habits: WorldFeature
var _folder: DirAccess


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_habits_test")
	_test_rules()
	await _test_undecided()
	for case in CASES:
		await _test_habit(case)
	await _test_somebody_who_was_here()
	_folder = null
	print("habits: %d failure(s)" % failures)
	quit(1 if failures else 0)


## One for each answer, all different, and none before.
func _test_rules() -> void:
	_expect(FamiliarHabits.of_water(WaterDecision.UNDECIDED) == null and FamiliarHabits.of_path(PathDecision.UNDECIDED) == null, "no habit before a decision")
	var ids := {}
	for case in CASES:
		var habit := _habit_of(case)
		ids[habit.id] = habit.line
		_expect(habit.is_near(case[2]), "%s is near where the player rests" % habit.id)
		_expect(habit.line.contains("{name}"), "%s has words with its name" % habit.id)
	_expect(ids.size() == CASES.size() and ids.values().size() == CASES.size(), "five answers, five habits: %s" % [ids.keys()])


func _test_undecided() -> void:
	await _start([], DUSK)
	for case in CASES:
		main.world.place_player(case[2])
		await _physics(210)
		_expect(_habits._habit == null, "nothing before the decision at %s" % case[2])
	main.free()


func _test_habit(case: Array) -> void:
	var habit := _habit_of(case)
	await _start(case, DUSK)
	var player := main.world.player
	for place in habit.places:
		_expect(not main.world.is_solid(place), "%s: nobody has to stand in something solid" % habit.id)
	_expect(not main.world.is_solid(case[2]), "%s: nor does the player" % habit.id)
	if case[3]:
		_set_time(NOON)
		main.world.place_player(case[2])
		await _physics(400)
		_expect(_habits._habit == null, "%s: not by day" % habit.id)
		_set_time(DUSK)
	main.world.place_player(case[2])
	await _physics(60)
	_expect(_familiar._sender == null, "%s: not at once" % habit.id)
	await _until(_is_at.bind(habit, 0), 500, "%s: it goes there" % habit.id)
	await _physics(2)
	_expect(String(_familiar.companion.animation) == habit.pose, "%s: %s" % [habit.id, _familiar.companion.animation])
	# Whoever greets it there hears what it does.
	player.position = habit.places[0] + Vector2(54, 0)
	player._facing = "left"
	_expect(_familiar.mark_over(player.position) != WorldFeature.NOBODY, "%s: it can be greeted" % habit.id)
	_familiar.interact(player.position)
	_expect(main.dialogue._message.text == habit.line.replace("{name}", "Wick"), "%s: %s" % [habit.id, main.dialogue._message.text])
	await _press(KEY_F)
	_expect(not main.dialogue.visible, "%s: one line" % habit.id)

	main.world.place_player(case[2])
	await _physics(3)
	await _until(_is_at.bind(habit, 0), 900, "%s: again, for good" % habit.id)
	if habit.places.size() > 1:
		await _until(_is_at.bind(habit, 1), 500, "%s: from one end to the other" % habit.id)
		await _until(_is_at.bind(habit, 0), 500, "%s: and back" % habit.id)

	# Somebody who needs it has it at once, and keeps it.
	var other := WorldFeature.new()
	main.world.add_child(other)
	var needed_at := player.position + Vector2(30, 0)
	_expect(_familiar.send_to(other, needed_at, "idle_down") and _familiar._sender == other, "%s: whoever needs it has it" % habit.id)
	await _physics(400)
	_expect(_familiar.is_there(other) and _habits._habit == null, "%s: and it stays there" % habit.id)
	_familiar.call_back(other)
	await _until(_is_at.bind(habit, 0), 900, "%s: afterwards it goes back" % habit.id)
	_familiar.hurry_to(other)
	_expect(_familiar._sender == null and _familiar.send_to(other, needed_at, "idle_down"), "%s: also in a hurry" % habit.id)
	_familiar.call_back(other)
	await _until(_is_at.bind(habit, 0), 900, "%s: once more" % habit.id)

	# The player walks on, through it as well, and it comes along.
	var direction := "move_up" if habit.id == &"stream" else "move_left"
	Input.action_press(direction)
	await _physics(50)
	Input.action_release(direction)
	_expect(_familiar._sender == null, "%s: it comes along" % habit.id)
	main.world.place_player(Vector2(430, 500))
	await _physics(200)
	_expect(_familiar.companion.position.distance_to(player.position) < 90.0, "%s: and is beside the player" % habit.id)
	main.free()


## The old wader comes to the new stream at dusk. The familiar has to show it then.
func _test_somebody_who_was_here() -> void:
	await _start(CASES[0], NOON)
	main.session.world_state.set_fact(Familiar.REVEAL_FACT, true)
	main.world.place_player(CASES[0][2])
	await _until(func() -> bool: return _habits._habit != null, 400, "it drinks by day")
	_set_time(DUSK)
	var spirits := main.world.get_node("Spirits")
	main.world.player.position = SpiritSights.AT_MILL + Vector2(20, 80)
	await _until(func() -> bool: return _familiar._sender == spirits, 200, "at dusk it shows who was here before")
	await _physics(300)
	_expect(_familiar._sender == spirits and _habits._habit == null, "and stays with them")
	main.free()


# --- Helpers ---


func _habit_of(case: Array) -> FamiliarHabits.Habit:
	return FamiliarHabits.of_water(case[1]) if case[0] == "water" else FamiliarHabits.of_path(case[1])


func _is_at(habit: FamiliarHabits.Habit, index: int) -> bool:
	return _familiar._sender == _habits and _familiar.companion.position == habit.places[index]


func _start(case: Array, moment: Vector2) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	# Each of them a new game.
	for file in _folder.get_files():
		_folder.remove(file)
	main.save_store = SaveStore.new(_folder.get_current_dir().path_join("save.json"))
	var facts := main.session.world_state
	# No opening scene.
	facts.set_fact(&"familiar_name", "Wick")
	if not case.is_empty() and case[0] == "water":
		facts.set_fact(WaterDecision.FACT, case[1])
	elif not case.is_empty():
		PathDecision.make(facts, case[1])
		# So that nobody begins to tell of the herd.
		facts.set_fact(PathDecision.HERD_SEEN_AGAIN, true)
	facts.set_fact(FarmsLayout.FOUND, true)
	main.session.clock.day = int(moment.x)
	main.session.clock.seconds = moment.y
	root.add_child(main)
	await process_frame
	await process_frame
	_familiar = main.world.get_node("Familiar")
	_habits = main.world.get_node("Habits")


func _set_time(moment: Vector2) -> void:
	main.session.clock.day = int(moment.x)
	main.session.clock.seconds = moment.y
	main.session.clock.turned.emit()


func _until(done: Callable, ticks: int, label: String) -> void:
	for tick in ticks:
		if done.call():
			return
		await physics_frame
	_expect(done.call(), label)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
