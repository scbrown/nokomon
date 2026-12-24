extends SceneTree
## Moving what lies in the way, with keys and a temporary save: the rules alone, the lesson
## at the boulder with a restart after each of its parts, the glade behind it, and the three
## other things, before and after the lesson. Nothing that is moved shuts anybody in.

const Burrow := preload("res://src/world/features/burrow.gd")
const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const Boulder := preload("res://src/world/features/boulder.gd")
const DeadTree := preload("res://src/world/features/dead_tree.gd")
const DitchStone := preload("res://src/world/features/ditch_stone.gd")
const NurseLog := preload("res://src/world/features/nurse_log.gd")
const FarmFolk := preload("res://src/world/features/farm_folk.gd")
const NAMED := {&"familiar_name": "Wick"}
const GLOWS := {&"familiar_name": "Wick", &"adaptation_glow": true}
const MOVES := {&"familiar_name": "Wick", &"adaptation_glow": true, &"adaptation_move": true, &"boulder_rolled": 3}
const BY_BOULDER := Vector2(1125, 292)
const GRID := 12
const SIDES: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.LEFT, Vector2i.DOWN, Vector2i.UP]
const WALKS: Array[String] = ["move_left", "move_right", "move_up", "move_down"]

var failures := 0
var _ears: Ears
var _folder: DirAccess
var _path: String
var _main: Main
var _familiar: WorldFeature
var _boulder: WorldFeature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	_test_rules()
	_folder = DirAccess.create_temp("nokomon_moving_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _too_heavy()
	await _wakes_up_beside()
	await _lesson()
	await _glade()
	await _tree()
	await _ditch()
	await _log_is_left()
	await _log_is_pushed()
	_main.free()
	_folder = null
	print("moving: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- The rules ----------------------------------------------------------------


func _test_rules() -> void:
	var stone := HeavyThing.new(Vector2(100, 100), Vector2(0, -10), Vector2(30, 10), Vector2.LEFT)
	_expect(stone.blocks(Vector2(100, 90)) and not stone.blocks(Vector2(131, 90)), "it is solid, and only where it lies")
	_expect(stone.is_touched_from(Vector2(135, 90)), "whoever stands beside it touches it")
	_expect(not stone.is_touched_from(Vector2(65, 90)), "but not from the side to which it goes")
	_expect(not stone.is_touched_from(Vector2(160, 90)), "nor from far away")
	_expect(stone.is_pushed(Vector2(135, 90), Vector2(-150, 0)), "walking against it is pushing")
	_expect(not stone.is_pushed(Vector2(135, 90), Vector2(150, 0)), "walking away is not")
	_expect(not stone.is_pushed(Vector2(135, 90), Vector2.ZERO), "nor is standing there")
	for aside: float in [-8.0, 0.0, 8.0]:
		_expect(stone.is_touched_from(stone.beside(aside)), "there is a place to lean %s off its middle" % aside)
	for step in 600:
		_expect(not stone.lean(0.1, false), "nobody moves it alone")
	var steps := 0
	while not stone.lean(0.1, true) and steps < 100:
		steps += 1
	_expect(absf(steps * 0.1 - HeavyThing.SECONDS) < 0.2, "together it takes %s seconds" % (steps * 0.1))
	for step in 10:
		stone.lean(0.1, true)
	stone.lean(0.4, false)
	_expect(stone.leaned > 0.5 and stone.leaned < 1.0, "letting go loses a part of it: %s" % stone.leaned)
	for way: Vector2 in PlayerController.WAYS.values():
		var thing := HeavyThing.new(Vector2.ZERO, Vector2.ZERO, Vector2(30, 10), way)
		_expect(Familiar.frames_of("").has_animation(thing.pose()), "there is a pose for %s" % thing.pose())


# --- Before -------------------------------------------------------------------


## All four are there from the first minutes, and all four are too heavy.
func _too_heavy() -> void:
	await _start(NAMED)
	_at_time(1, 100)
	_expect(not _boulder.is_barrow_here(), "nobody leans on the boulder yet")
	_expect(_main.world._is_blocked(Vector2(1056, 216)), "nobody gets into the glade")
	_expect(_boulder.mark_over(BY_BOULDER) != WorldFeature.NOBODY, "the boulder can be looked at")
	_ears.forget()
	await _push_for(BY_BOULDER, "move_left", 4.0)
	_expect(_boulder.rolled() == 0 and _boulder.thing.place == Boulder.PLACE, "the boulder is too heavy")
	_expect(_ears.sounds.count("world/push_holds") == 1 and not _ears.heard("world/push_moves"), "one push that moves nothing is heard once: %s" % [_ears.sounds])
	await _press(KEY_F)
	_expect(_text() == Boulder.TOO_HEAVY[0], "and is described: %s" % _text())
	await _finish_talk()
	await _stay({"DitchStone": [FarmsLayout.at(Vector2(690, 717)), "move_right"], "NurseLog": [Vector2(1185, 690), "move_up"]})
	_nobody_shut_in("before anything has moved")
	# This one stands in the dark, for whoever has a light already.
	await _start(GLOWS)
	await _stay({"DeadTree": [Vector2(2145, 918), "move_right"]})


## Nobody moves these, from where the player stands and with the key that is held there.
func _stay(things: Dictionary) -> void:
	for heavy: String in things:
		var feature: HeavyFeature = _main.world.get_node(heavy)
		_ears.forget()
		await _push_for(things[heavy][0], things[heavy][1], 4.0)
		_expect(_ears.heard("world/push_holds"), "%s is felt not to move: %s" % [heavy, _ears.sounds])
		_expect(not feature.is_moved() and not feature._is_sent, "%s stays, and the familiar stays with the player" % heavy)
		_expect(feature.mark_over(_player().position) != WorldFeature.NOBODY, "%s can be looked at from %s" % [heavy, _player().position])
		await _press(KEY_F)
		_expect(_main.dialogue.visible, "%s is described" % heavy)
		await _finish_talk()
		_expect(not feature.is_moved(), "looking does not move %s" % heavy)


# --- The lesson ---------------------------------------------------------------


func _lesson() -> void:
	await _start(GLOWS)
	_at_time(1, 100)
	var friends := _main.session.party.size()
	_expect(_boulder.is_barrow_here() and _boulder._barrow.visible, "somebody leans on the boulder now")
	_stand(BY_BOULDER)
	await _until(func() -> bool: return _boulder._was_near)
	await _too_early()
	_expect(_main.session.journal.has_seen(Boulder.SPECIES), "whoever sees it has it in the journal")

	await _lean_until_it_rolls()
	_expect(_saved(Boulder.ROLLED) == 1, "it is saved before anything is said")
	_expect(not _boulder.is_open(), "once is not enough")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _finish_talk()

	await _start()
	_expect(_boulder.rolled() == 1 and _boulder.thing.place.x == Boulder.PLACE.x + Boulder.GONE[1], "it lies there after a restart")
	_stand(BY_BOULDER + Vector2(Boulder.GONE[1], 0))
	await _lean_in_time(func() -> bool: return _main.dialogue.visible)
	_expect(_text() == _named(Boulder.WRONG[0]), "the familiar helps from the wrong side: %s" % _text())
	_expect(_boulder.rolled() == 1, "and nothing moves")
	await _finish_talk()
	await _lean_until_it_rolls()
	_expect(_saved(Boulder.ROLLED) == 2 and _familiar.companion.position.x > _boulder.thing.place.x, "from the right side it helps")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _finish_talk()

	await _start()
	_stand(BY_BOULDER + Vector2(Boulder.GONE[2], 0))
	await _lean_until_it_rolls()
	_expect(_saved(Familiar.MOVE_FACT) == true, "then the familiar has learned it, and it is saved")
	await _until(func() -> bool: return _main.dialogue.visible)
	_expect(_text() == Boulder.LEARNED[0], "and it is explained: %s" % _text())
	await _finish_talk()
	_expect(_main.session.familiar._look().contains("_move"), "one can see it on the familiar: %s" % _main.session.familiar._look())
	_expect(_main.session.party.size() == friends and not _main.session.in_battle, "nobody has battled, and nobody has joined")
	_expect(_main.session.journal.has_met(Boulder.SPECIES), "but they have met")


## Whoever pushes while it rests wakes the birds, and then nothing goes on until they let go.
func _too_early() -> void:
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.REST and _boulder._beat_left > 2.0)
	_ears.forget()
	Input.action_press("move_left")
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.STARTLED)
	_expect(_ears.heard("world/push_holds"), "it is heard that nothing moves, before the birds are up: %s" % [_ears.sounds])
	await _physics(400)
	_expect(_boulder._beat == Boulder.Beat.STARTLED, "the birds stay up as long as somebody pushes")
	_expect(_boulder.rolled() == 0, "and pushing alone moves nothing")
	Input.action_release("move_left")
	await _until(func() -> bool: return _boulder._beat == Boulder.Beat.LEAN)
	_expect(_boulder._beat == Boulder.Beat.LEAN, "after that they go on")


# --- Behind the boulder -------------------------------------------------------


func _glade() -> void:
	await _until(func() -> bool: return _boulder._is_home())
	_expect(_boulder._is_home(), "the Mossbarrow walks into the glade")
	_nobody_shut_in("with the boulder away")
	for place: Vector2 in [Vector2(1050, 310), Vector2(1050, 246), Vector2(1080, 234)]:
		await _walk_to(place)
	_expect(Boulder.GLADE.has_point(_player().position), "and so does the player: %s" % _player().position)
	await _until(func() -> bool: return _main.dialogue.visible)
	_expect(_text() == Boulder.BIRD_LINES[0].replace("{name}", "Wick"), "a bird sits down on whoever stands still: %s" % _text())
	_expect(_saved(Boulder.BIRD_SAT) == true, "and that is saved")
	await _finish_talk()
	await _start()
	_expect(_boulder.is_open() and _boulder._is_home(), "all of it is so after a restart")
	_expect(_main.session.familiar.moves_things(), "the familiar has not forgotten it")
	_at_time(2, 100)
	_stand(Vector2(1056, 234))
	await _physics(400)
	_expect(not _main.dialogue.visible, "and nobody hears it twice")
	_stand(BY_BOULDER)
	await _physics(120)
	_expect(_main.world.get_node("Boulder")._familiar._sender == null, "nobody needs the familiar there any more")


# --- The others ---------------------------------------------------------------


func _tree() -> void:
	await _start(MOVES)
	_at_time(2, 100)
	var tree: HeavyFeature = _main.world.get_node("DeadTree")
	var dark := _main.world.get_node("HollowDark")
	_expect(dark.gap_radius == 0.0, "it is dark in the Hollow")
	await _push_until(tree, Vector2(2145, 918), "move_right")
	_expect(_saved(DeadTree.FELL) == 2, "the tree falls, and its day is saved at once")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _finish_talk()
	await _physics(200)
	_expect(dark.gap_radius == DeadTree.RADII[WorldClock.Part.MORNING], "there is light: %s" % dark.gap_radius)
	_expect(tree.blocks(DeadTree.LIES_AT - Vector2(0, 12)), "the trunk is solid")
	_expect(tree.growth() == 0, "nothing grows on the same day")
	_nobody_shut_in("with the tree on the ground")
	await _start()
	dark = _main.world.get_node("HollowDark")
	tree = _main.world.get_node("DeadTree")
	_expect(tree.is_moved() and tree._lying.visible and not tree._standing.visible, "it lies there after a restart")
	_expect(dark.gap_radius > 0.0, "and the light is there from the start")
	for days: int in [DeadTree.UP_AFTER, DeadTree.TALL_AFTER]:
		_at_time(2 + days, 100)
		_main.session.clock.turned.emit()
		_expect(tree.growth() == (1 if days == DeadTree.UP_AFTER else 2) and tree._seedlings[0].visible, "after %d days it grows: %d" % [days, tree.growth()])
	_expect(tree._moths[0].visible, "moths rest there by day")
	_at_time(5, 640)
	_main.session.clock.turned.emit()
	_expect(not tree._moths[0].visible, "and are gone at night")
	await _physics(120)
	_expect(dark.gap_radius == DeadTree.RADII[WorldClock.Part.NIGHT], "when there is only the moon: %s" % dark.gap_radius)


func _ditch() -> void:
	await _start(MOVES)
	_at_time(2, 100)
	var ditch: HeavyFeature = _main.world.get_node("DitchStone")
	_expect(ditch._dry[0].visible and not ditch._frogs[0].visible, "there is mud below the stone, and no frog")
	_expect(not _main.world.get_node("FarmFolk").lines_of("farmer").has(FarmFolk.DITCH_RUNS), "the farmer does not speak of it")
	var in_bed := FarmsLayout.at(Vector2(720, 760))
	_expect(_main.world._is_blocked(in_bed), "nobody walks in the ditch")
	await _push_until(ditch, FarmsLayout.at(Vector2(690, 717)), "move_right")
	_expect(_saved(DitchStone.OPEN) == true, "the stone goes, and that is saved at once")
	await _until(func() -> bool: return _main.dialogue.visible)
	await _finish_talk()
	_expect(not ditch._dry.any(func(piece: Sprite2D) -> bool: return piece.visible), "the water runs")
	_expect(ditch._frogs[0].visible, "and the frogs are there")
	_expect(_main.world._is_blocked(in_bed), "it is a ditch all the same")
	_expect(_main.world.get_node("FarmFolk").lines_of("farmer").has(FarmFolk.DITCH_RUNS), "the farmer has seen it")
	_nobody_shut_in("with the stone on the bank")
	await _start()
	ditch = _main.world.get_node("DitchStone")
	_expect(ditch.is_moved() and ditch.thing.place == FarmsLayout.at(DitchStone.ON_BANK) and ditch._frogs[0].visible, "and so after a restart")


## The familiar does not come by itself, and the first answer leaves the log alone.
func _log_is_left() -> void:
	await _start(MOVES)
	_at_time(2, 100)
	var fallen: HeavyFeature = _main.world.get_node("NurseLog")
	await _push_for(Vector2(1185, 690), "move_up", 5.0)
	_expect(not fallen._is_sent and not fallen.is_moved(), "nobody pushes the log by accident")
	await _press(KEY_F)
	_expect(_text() == NurseLog.LOOKED_AT[0], "it says who sits there: %s" % _text())
	await _until_choice()
	_expect(_main.dialogue._selected_option() == 0, "walking around it is the first answer")
	await _press(KEY_F)
	await _finish_talk()
	_expect(_saved(NurseLog.FACT) == NurseLog.LEFT, "that is kept")
	_expect(_main.session.journal.decisions().size() == 1, "and is a decision in the journal")
	_expect(not fallen.has_grown(), "nothing grows at once")
	_nobody_shut_in("with the log where it is")
	await _start()
	fallen = _main.world.get_node("NurseLog")
	_at_time(2 + NurseLog.GROWN_AFTER, 100)
	_main.session.clock.turned.emit()
	_expect(fallen.has_grown() and fallen._log.texture == WorldArt.generated("nurse_log_grown"), "but later they have grown")


func _log_is_pushed() -> void:
	await _start(MOVES)
	_at_time(2, 100)
	var fallen: HeavyFeature = _main.world.get_node("NurseLog")
	_stand(Vector2(1185, 690))
	await _press(KEY_F)
	await _until_choice()
	await _press(KEY_DOWN)
	await _press(KEY_F)
	await _finish_talk()
	_expect(not _saved(NurseLog.FACT), "saying it is not doing it")
	_stand(Vector2(1185, 960))
	await _physics(10)
	_stand(Vector2(1185, 690))
	await _push_for(Vector2(1185, 690), "move_up", 4.0)
	_expect(not fallen.is_moved(), "whoever goes away has thought better of it")
	await _press(KEY_F)
	await _until_choice()
	await _press(KEY_DOWN)
	await _press(KEY_F)
	await _finish_talk()
	# The lesson at the burrow close by may have the familiar already.
	var burrow: WorldFeature = _main.world.get_node("Burrow")
	_familiar.call_back(fallen)
	_familiar.send_to(burrow, Burrow.PLACE + Burrow.FAMILIAR_PLACE, "idle_right")
	await _physics(2)
	_expect(_familiar._sender == burrow, "the familiar is busy at the burrow")
	await _push_until(fallen, Vector2(1185, 690), "move_up")
	_expect(_saved(NurseLog.FACT) == NurseLog.BROKEN, "it breaks, and that is saved")
	await _finish_talk()
	_expect(not _main.world._is_blocked(NurseLog.PLACE + NurseLog.BASE_MIDDLE), "the path is straight")
	_nobody_shut_in("with the log in pieces")
	await _start()
	fallen = _main.world.get_node("NurseLog")
	_at_time(9, 100)
	_main.session.clock.turned.emit()
	_expect(fallen.is_moved() and not fallen.has_grown(), "and nobody comes back, ever")
	_stand(NurseLog.PLACE + Vector2(0, 20))
	await _press(KEY_F)
	_expect(_text() == NurseLog.PIECES[0].replace("{name}", "Wick"), "there are only pieces: %s" % _text())
	await _finish_talk()


## A game from before may have been closed where something heavy lies now, or in the glade.
func _wakes_up_beside() -> void:
	var stone := FarmsLayout.at(DitchStone.IN_DITCH + Vector2(0, -9))
	for inside: Vector2 in [Boulder.PLACE + Boulder.BASE_MIDDLE, Vector2(1100, 150), Boulder.NEST_TREE - Vector2(0, 15), DeadTree.PLACE + DeadTree.BASE_MIDDLE, stone, NurseLog.PLACE + NurseLog.BASE_MIDDLE]:
		_expect(_main.world._is_blocked(inside), "%s is taken now" % inside)
		_main.world.place_player(inside)
		_main.session.save()
		_expect(SaveStore.new(_path).load_save().player_position == inside, "it is saved there: %s" % inside)
		await _start()
		var place := _main.world.player.position
		_expect(not _main.world._is_blocked(place) and place.distance_to(inside) < 200.0, "nobody wakes up in %s, but at %s" % [inside, place])
		_expect(place.y > Boulder.GLADE.end.y, "nor behind the boulder")
	_stand(BY_BOULDER)
	_main.session.save()
	await _start()
	_expect(_main.world.player.position == BY_BOULDER, "everybody else goes on where they were")


# --- Helpers ------------------------------------------------------------------


## Around each of the four, every free place has a way out of the picture.
func _nobody_shut_in(label: String) -> void:
	for middle: Vector2 in [Vector2(1080, 200), DeadTree.LIES_AT, FarmsLayout.at(DitchStone.IN_DITCH), NurseLog.PLACE]:
		var around := Rect2i(Vector2i(middle / GRID) - Vector2i(25, 20), Vector2i(50, 40))
		var free: Dictionary[Vector2i, bool] = {}
		for y in range(around.position.y, around.end.y):
			for x in range(around.position.x, around.end.x):
				var place := Vector2(x, y) * GRID
				if _main.world._inside_world(place) == place and not _main.world._is_blocked(place):
					free[Vector2i(x, y)] = true
		# The largest part that hangs together is the world.
		var parts: Array[int] = []
		while not free.is_empty():
			var next: Array[Vector2i] = [free.keys()[0]]
			free.erase(next[0])
			var index := 0
			while index < next.size():
				for side in SIDES:
					var cell := next[index] + side
					var between := Vector2(next[index] + cell) * GRID / 2
					if free.has(cell) and (not _main.world._is_blocked(between) or cell == next[index]):
						free.erase(cell)
						next.append(cell)
				index += 1
			var touches_edge := next.any(func(cell: Vector2i) -> bool: return not around.grow(-1).has_point(cell))
			if not touches_edge:
				parts.append(next.size())
				_expect(false, "%s, %d places around %s have no way out" % [label, next.size(), Vector2(next[0] * GRID)])


func _push_for(from: Vector2, action: String, seconds: float) -> void:
	_stand(from)
	await _physics(5)
	Input.action_press(action)
	await _physics(int(seconds * 60))
	Input.action_release(action)
	await _physics(2)


func _push_until(feature: HeavyFeature, from: Vector2, action: String) -> void:
	_stand(from)
	await _physics(5)
	Input.action_press(action)
	_ears.forget()
	await _until(func() -> bool: return feature.is_moved())
	Input.action_release(action)
	_expect(feature.is_moved(), "together they move %s, from %s" % [feature.name, _player().position])
	var own: String = {"DeadTree": "world/tree_falls", "NurseLog": "world/log_breaks"}.get(String(feature.name), "world/push_moves")
	_expect(_ears.heard(own) and not _ears.heard("world/snag"), "%s has its own sound: %s" % [feature.name, _ears.sounds])


func _lean_until_it_rolls() -> void:
	var stage: int = _boulder.rolled()
	_ears.forget()
	await _lean_in_time(func() -> bool: return _boulder.rolled() > stage)
	_expect(_boulder.rolled() == stage + 1, "leaning in time rolls it on from %d: %s" % [stage, _player().position])
	_expect(_ears.heard("world/push_moves"), "and one hears it roll: %s" % [_ears.sounds])


## Push when it leans, and let go when it rests.
func _lean_in_time(reached: Callable) -> void:
	for step in 2400:
		if reached.call():
			break
		if _boulder._was_near and _boulder._beat == Boulder.Beat.LEAN:
			Input.action_press("move_left")
		else:
			Input.action_release("move_left")
		await physics_frame
	Input.action_release("move_left")
	await _physics(1)


func _walk_to(place: Vector2) -> void:
	for step in 400:
		var way := place - _player().position
		for action in WALKS:
			Input.action_release(action)
		if way.length() < 6.0:
			break
		if absf(way.x) > 4.0:
			Input.action_press("move_right" if way.x > 0.0 else "move_left")
		if absf(way.y) > 4.0:
			Input.action_press("move_down" if way.y > 0.0 else "move_up")
		await physics_frame
	for action in WALKS:
		Input.action_release(action)
	await _physics(2)


func _stand(place: Vector2) -> void:
	_expect(not _main.world._is_blocked(place), "%s is free ground" % place)
	_main.world.place_player(place)


func _player() -> PlayerController:
	return _main.world.player


func _text() -> String:
	return _main.dialogue._message.text if _main.dialogue.visible else ""


func _named(line: String) -> String:
	return line.replace("{name}", "Wick")


func _at_time(day: int, seconds: float) -> void:
	_main.session.clock.day = day
	_main.session.clock.seconds = seconds


## With facts a new game that has them, and without them the saved one.
func _start(facts := {}) -> void:
	if _main != null:
		_main.free()
	if not facts.is_empty():
		var session := GameSession.new()
		session.store = SaveStore.new(_path)
		session.party.append(CreatureInstance.new(ContentCatalog.creature(&"ampust"), 5))
		for fact: StringName in facts:
			session.world_state.set_fact(fact, facts[fact])
		session.world_state.set_fact(FarmsLayout.FOUND, true)
		session.save()
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	# Wild creatures have tests of their own.
	_main.world._wild.set_physics_process(false)
	await _settle()
	_familiar = _main.world.get_node("Familiar")
	_boulder = _main.world.get_node("Boulder")


func _saved(id: StringName) -> Variant:
	return SaveStore.new(_path).load_save().world.get_fact(id)


func _until_choice() -> void:
	for press in 10:
		if _main.dialogue._options.get_child_count() > 0:
			return
		await _press(KEY_F)
	_expect(false, "a question comes")


func _finish_talk() -> void:
	for press in 12:
		if not _main.dialogue.visible:
			await _settle()
			if not _main.dialogue.visible:
				return
		await _press(KEY_F)
	_expect(false, "the talk comes to an end")


func _until(reached: Callable, most := 1200) -> void:
	for frame in most:
		if reached.call():
			return
		await physics_frame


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


func _physics(frames: int) -> void:
	for frame in frames:
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
