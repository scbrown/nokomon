extends SceneTree
## What the answer at the farms does on the old lower path in Fernwood: the rules of
## DroveWalk alone, then the main scene with a temporary save. The herd passes, Drovewyrm
## goes last or comes too late or lies there under the moss, and whatever was answered,
## its trust can still be won.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Drove := preload("res://src/world/features/drove.gd")
const Last := DroveWalk.Last
const STEP := 0.05
## North of the path, and far enough from it that nobody minds.
const NORTH := -125.0

var failures := 0
var main: Main
var drove: WorldFeature
var herd: WorldFeature
var _folder: DirAccess
var _path: String


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	root.size = Vector2i(1280, 720)
	_test_rounds()
	_test_last()
	_test_moss_rules()
	_folder = DirAccess.create_temp("nokomon_drove_herd")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_undecided()
	await _test_walk_with_them()
	await _test_only_watched()
	await _test_too_near()
	await _test_lane()
	await _test_around()
	await _test_friend()
	await _test_signs_still_work()
	_folder = null
	print("drove herd: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


func _test_rounds() -> void:
	var clock := WorldClock.new()
	for goes: String in ["", PathDecision.AROUND]:
		for second in range(0, 780, 5):
			clock.seconds = second
			_expect_once(DroveWalk.round_of(goes, clock) < 0 and DroveWalk.last_step(goes, clock).does == Last.RESTS, "nobody passes after '%s'" % goes)
	for goes: String in [PathDecision.THROUGH, PathDecision.LANE]:
		var before: Array[HerdWalk.Step] = []
		var came := 0
		clock.seconds = 0.0
		while clock.seconds < 779.0:
			clock.seconds += STEP
			var now: Array[HerdWalk.Step] = []
			for index in HerdWalk.WHO[goes].size():
				var step := DroveWalk.step_of(index, goes, clock)
				now.append(step)
				var was := before[index] if not before.is_empty() else HerdWalk.Step.new()
				if step.is_there and was.is_there:
					_expect_once(step.place.distance_to(was.place) <= DroveWalk.SPEED[goes] * STEP + 0.1, "'%s': nobody jumps" % goes)
				elif step.is_there != was.is_there:
					came += 1
					var edge := step.place if step.is_there else was.place
					_expect_once(edge.y > ExplorationWorld.WORLD_SIZE.y + 100.0, "'%s': they come and go beyond the edge, not at %s" % [goes, edge])
				_expect_once(not step.is_there or clock.part() == WorldClock.Part.EVENING, "'%s': only in the evening" % goes)
			before = now
		_expect(came == 2 * DroveWalk.ROUNDS * HerdWalk.WHO[goes].size(), "'%s': all of them come in each round, and are gone: %d" % [goes, came])


func _test_last() -> void:
	for goes: String in [PathDecision.THROUGH, PathDecision.LANE]:
		var clock := WorldClock.new()
		var before := DroveWalk.LastStep.new()
		var did: Array[Last] = []
		clock.seconds = DroveWalk.FIRST_ROUND
		while clock.seconds < DroveWalk.FIRST_ROUND + DroveWalk.ROUND - STEP:
			var step := DroveWalk.last_step(goes, clock)
			_expect_once(step.place.distance_to(before.place) <= DroveWalk.RETURN_SPEED * STEP + 0.1, "'%s': it does not jump" % goes)
			if did.is_empty() or did[-1] != step.does:
				did.append(step.does)
			before = step
			clock.seconds += STEP
		var wanted: Array[Last] = [Last.RESTS, Last.LOOKS, Last.RESTS]
		if goes == PathDecision.THROUGH:
			wanted = [Last.RESTS, Last.RISES, Last.GOES, Last.LOOKS, Last.RETURNS, Last.RESTS]
		_expect(did == wanted, "'%s': what it does in a round: %s" % [goes, did])
		_expect(before.place == DroveWalk.HOME, "'%s': and at the end it lies where it lay" % goes)
	# The last animal is ahead of it all the way.
	var late := WorldClock.new()
	late.seconds = DroveWalk.FIRST_ROUND
	while late.seconds < DroveWalk.FIRST_ROUND + DroveWalk.ROUND - STEP:
		late.seconds += STEP
		var step := DroveWalk.last_step(PathDecision.THROUGH, late)
		var ahead := DroveWalk.step_of(HerdWalk.WHO[PathDecision.THROUGH].size() - 1, PathDecision.THROUGH, late)
		if step.does == Last.GOES and ahead.is_there and ahead.facing == "left":
			_expect_once(step.place.x - ahead.place.x >= DroveWalk.ROOM_AHEAD - 5.0, "it goes last, with room")


func _test_moss_rules() -> void:
	var clock := WorldClock.new()
	var facts := WorldState.new()
	facts.set_fact(DroveWalk.ALONE_SINCE, 4)
	var grown: Array[int] = []
	for day in [4, 6, 7, 11, 12, 40]:
		clock.day = day
		grown.append(DroveWalk.moss(PathDecision.AROUND, facts, clock))
		_expect(DroveWalk.moss(PathDecision.THROUGH, facts, clock) == 0, "no moss where they pass")
	_expect(grown == [0, 0, 1, 1, 2, 2], "the moss grows with the days: %s" % [grown])


# --- In Fernwood ---


func _test_undecided() -> void:
	await _start("", 380.0)
	main.world.place_player(DroveWalk.HOME + Vector2(-250, NORTH))
	await _seconds(8.0)
	_expect(herd.first() == null and drove._row.visible and not drove._is_shown, "undecided, nothing is any different")
	_expect(not Drove.PRINTS_LINES.values().any(func(line: String) -> bool: return line in drove.row_lines()), "and no prints are there")
	main.free()


## From the four stones to the end, a little to the north of them.
func _test_walk_with_them() -> void:
	await _start(PathDecision.THROUGH, DroveWalk.FIRST_ROUND + 1.0)
	main.world.place_player(DroveWalk.HOME + Vector2(-200, NORTH))
	await _until(func() -> bool: return herd.first() != null and drove._words.visible, 12.0, "the herd comes")
	_expect(_words() == Drove.HERD_COMES[PathDecision.THROUGH], "and is told of: %s" % _words())
	await _until(func() -> bool: return drove._is_with_herd, 20.0, "it gets up by itself, without any sign having been read")
	await _seconds(0.1)
	_expect(main.session.world_state.get_fact(Drove.SEEN), "whoever sees that knows the four stones")
	_expect(not drove._row.visible and drove._wyrm.visible and not drove._wyrm.behavior_rules.can_be_met(), "nobody can stop it")
	var before: Vector2 = drove._wyrm.feet()
	var fastest := 0.0
	for tick in 60 * 40:
		if not main.world.player.input_enabled:
			break
		main.world.player.position = drove._wyrm.feet() + Vector2(-60, NORTH)
		await physics_frame
		fastest = maxf(fastest, drove._wyrm.feet().distance_to(before))
		before = drove._wyrm.feet()
	_expect(fastest < 8.0, "it walks and does not jump: %.1f" % fastest)
	_expect(before.distance_to(DroveWalk.END) < 30.0, "it has gone to the end: %s" % before)
	# The key does nothing while it bows, though the burrow is within reach.
	_expect(drove._busy and not main.dialogue.visible, "it bows")
	await _read_to_the_end()
	_expect(drove._is_friend(), "and whoever went with them has its trust")
	_expect(main.session.journal._fact(FieldJournal.MET, Drove.SPAWN, "") == "herd", "the journal knows how")
	_expect(SaveStore.new(_path).load_save().world.get_fact(&"befriended_drovewyrm"), "it is saved")
	main.free()


## Whoever only looks on wins nothing and loses nothing.
func _test_only_watched() -> void:
	await _start(PathDecision.THROUGH, DroveWalk.FIRST_ROUND + 14.0)
	main.world.place_player(DroveWalk.HOME + Vector2(-100, NORTH - 60.0))
	await _until(func() -> bool: return drove._is_with_herd, 16.0, "it gets up")
	await _until(func() -> bool: return not drove._is_with_herd, 40.0, "and comes back")
	_expect(not drove._is_friend() and main.world.player.input_enabled, "without its trust")
	_expect(drove._row.visible and drove._row.position == DroveWalk.HOME, "it lies where it lay")
	_expect(DroveWalk.round_of(PathDecision.THROUGH, main.session.clock) in [0, 1], "all in one round")
	await _until(func() -> bool: return drove._is_with_herd, 40.0, "and goes again the next time")
	main.free()


func _test_too_near() -> void:
	await _start(PathDecision.THROUGH, DroveWalk.FIRST_ROUND + 14.0)
	main.world.place_player(DroveWalk.HOME + Vector2(-100, NORTH - 60.0))
	await _until(func() -> bool: return drove._is_with_herd and drove._wyrm.behavior_rules.state == CreatureBehavior.State.APPROACH, 20.0, "it goes")
	await _seconds(2.0)
	main.world.player.position = drove._wyrm.feet() + Vector2(-60, -40)
	await _seconds(0.2)
	_expect(_words() == Drove.TOO_NEAR, "in its way it turns round: %s" % _words())
	main.world.player.position = DroveWalk.HOME + Vector2(-300, NORTH - 60.0)
	await _until(func() -> bool: return not drove._is_with_herd, 20.0, "and lies down again")
	_expect(drove._row.position == DroveWalk.HOME, "at home")
	# And the animals themselves run.
	_set_time(DroveWalk.FIRST_ROUND + DroveWalk.ROUND + 12.0)
	await _seconds(0.2)
	_expect(herd.first() != null, "the next time they are there again")
	main.world.player.position = herd.first().position + Vector2(-70, -20)
	await _seconds(0.2)
	_expect(herd.has_run(), "but not for somebody so near")
	await _seconds(HerdAnimal.RUN_SECONDS + 0.3)
	_expect(herd.first() == null and not drove._is_with_herd, "then it does not get up for them")
	main.free()


func _test_lane() -> void:
	await _start(PathDecision.LANE, DroveWalk.FIRST_ROUND + 1.0)
	main.world.place_player(DroveWalk.HOME + Vector2(-200, NORTH))
	var came := false
	for tick in 60 * 30:
		came = came or herd.first() != null
		if drove._is_with_herd:
			break
		await physics_frame
	_expect(came and drove._is_with_herd, "they hurry by, and it gets up behind them")
	_expect(herd.first() == null or herd.first().position.x < DroveWalk.HOME.x - 200.0, "too late")
	await _seconds(0.1)
	_expect(_words() == Drove.TOO_LATE, "which the player is told: %s" % _words())
	await _until(func() -> bool: return not drove._is_with_herd, 12.0, "it lies down")
	_expect(drove._row.position == DroveWalk.HOME and not drove._is_friend(), "where it was")
	main.free()


func _test_around() -> void:
	await _start(PathDecision.AROUND, 380.0)
	var facts := main.session.world_state
	_expect(facts.get_fact(DroveWalk.ALONE_SINCE) == 1, "it is alone from this day on")
	_expect(drove._moss == 0, "with no more moss than before")
	var pictures := {drove._row.texture: true}
	for stage in [1, 2]:
		main.world.place_player(DroveWalk.HOME + Vector2(-250, NORTH))
		await _seconds(0.1)
		main.session.clock.day = 1 + DroveWalk.GROWN_AFTER[stage - 1]
		await _seconds(0.1)
		_expect(drove._moss == stage - 1, "nobody sees it grow")
		main.world.place_player(Vector2(300, 480))
		await _seconds(0.1)
		_expect(drove._moss == stage and Drove.MOSS_LINES[stage] in drove.row_lines(), "but it has: %d" % stage)
		pictures[drove._row.texture] = true
	_expect(pictures.size() == 3, "which looks different each time")
	main.world.place_player(DroveWalk.HOME + Vector2(-250, NORTH))
	await _seconds(5.0)
	_expect(herd.first() == null and not drove._is_with_herd, "and nobody passes")
	_expect(main.session.save(), "saved")
	main.free()
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _seconds(0.1)
	_expect(main.world.get_node("Drove")._moss == 2, "after a restart the moss is still there")
	main.free()


func _test_friend() -> void:
	for goes: String in [PathDecision.THROUGH, PathDecision.LANE]:
		await _start(goes, 100.0)
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(Drove.SPAWN), 6))
		main.session.world_state.set_fact(&"befriended_drovewyrm", true)
		drove._lie_down()
		main.world.place_player(DroveWalk.HOME + Vector2(-200, NORTH))
		await _seconds(0.1)
		_set_time(DroveWalk.FIRST_ROUND + 2.0)
		await _seconds(0.2)
		_expect(not drove._is_shown, "'%s': nobody appears in sight" % goes)
		main.world.place_player(Vector2(300, 480))
		await _seconds(0.2)
		_expect(drove._is_shown and drove._wyrm.visible, "'%s': a friend has gone ahead to its old bed" % goes)
		main.world.place_player(DroveWalk.HOME + Vector2(-200, NORTH))
		_set_time(DroveWalk.FIRST_ROUND + 1.0)
		var told := {}
		for tick in 60 * 45:
			await physics_frame
			told[_words()] = true
		_expect(told.has(Drove.HERD_COMES[goes]), "'%s': the herd comes" % goes)
		_expect(told.keys().any(func(line: String) -> bool: return line.ends_with("looks after them until the last one is gone.")), "'%s': and it looks after them: %s" % [goes, told.keys()])
		_expect(drove._wyrm.feet().distance_to(DroveWalk.HOME) < 4.0, "'%s': from where it lies" % goes)
		main.world.place_player(DroveWalk.HOME + Vector2(-50, 0))
		_expect(main.world.mark_place() != WorldFeature.NOBODY, "'%s': it answers" % goes)
		main.world.try_interact()
		_expect(main.dialogue.visible and main.dialogue._message.text.contains("gone ahead"), "'%s': as a friend: %s" % [goes, main.dialogue._message.text])
		await _read_to_the_end()
		main.world.place_player(Vector2(300, 480))
		_set_time(600.0)
		await _seconds(0.2)
		_expect(not drove._is_shown and drove._bed.visible, "'%s': at night only the bed is there" % goes)
		main.free()


## By day, with all three signs read, it gets up for the player after every answer.
func _test_signs_still_work() -> void:
	for goes: String in ["", PathDecision.THROUGH, PathDecision.AROUND, PathDecision.LANE]:
		await _start(goes, 100.0)
		for sign_read in Drove.SIGNS:
			main.session.world_state.set_fact(sign_read, true)
		main.world.place_player(DroveWalk.HOME + Vector2(-(Drove.SEES_FROM + 20.0), 0))
		main.world.player.face("right")
		await _seconds(0.3)
		_expect(drove._is_shown and drove._wyrm.behavior_rules == drove._rules, "'%s': it gets up for the player" % goes)
		main.free()


# --- Helpers ---


func _start(goes: String, seconds: float) -> void:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	var facts := main.session.world_state
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	if not goes.is_empty():
		facts.set_fact(PathDecision.FACT, goes)
	main.session.clock.seconds = seconds
	root.add_child(main)
	drove = main.world.get_node("Drove")
	herd = main.world.get_node("DroveHerd")
	# Nobody else comes between.
	for creature in main.world._creatures:
		if creature != drove._wyrm:
			creature.leave(100000.0)
	await _seconds(0.05)


func _set_time(seconds: float) -> void:
	main.session.clock.seconds = seconds
	main.session.clock.turned.emit()


func _words() -> String:
	return drove._words.text if drove._words.visible else ""


func _read_to_the_end() -> void:
	for line in 40:
		if main.world.player.input_enabled:
			return
		if main.dialogue.visible:
			main.dialogue._answered.emit(0)
		else:
			# The summary of a new friend.
			for pressed in [true, false]:
				var event := InputEventKey.new()
				event.physical_keycode = KEY_F
				event.keycode = KEY_F
				event.pressed = pressed
				Input.parse_input_event(event)
		await _seconds(0.3)
	_expect(false, "the words come to an end: %s" % main.dialogue._message.text)


func _until(check: Callable, seconds: float, label: String) -> void:
	for tick in roundi(seconds * 60):
		if check.call():
			return
		await physics_frame
	_expect(false, label)


func _seconds(seconds: float) -> void:
	for tick in roundi(seconds * 60):
		await physics_frame


var _told := {}


func _expect_once(condition: bool, message: String) -> void:
	if not condition and not _told.has(message):
		_told[message] = true
		_expect(false, message)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1
