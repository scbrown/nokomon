extends SceneTree
## Plays the main scene with a temporary save: Gloamoth comes to a player who stays
## still in the ferns, but not before the familiar has learned to glow there.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State
const IN_FERNS := Vector2(1650, 480)

var failures := 0
var main: Main
var _folder: DirAccess
var _path: String
var _watch: WorldFeature
var _moth: VisibleCreature


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_moth_test")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_rules()
	await _start()
	await _test_lesson_first()
	_test_edges()
	await _test_quick_steps()
	await _test_battle()
	await _test_it_joins()
	main.free()
	await _start()
	await _test_after_restart()
	main.free()
	_folder = null
	print("moth watch: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The behavior alone, at sixty steps in a second.
func _test_rules() -> void:
	const STEP := 1.0 / 60.0
	var start := Vector2(300, 100)
	var player := CreatureBehavior.PlayerView.new()
	player.place = Vector2(300, 500)
	var rules := DrawnBehavior.new(Rect2(0, 0, 600, 600), start, 9.0, Vector2(66, 0))
	# In a list, because a function keeps the values it was made with.
	var place := [start, rules]
	var run := func(seconds: float, walk := Vector2.ZERO) -> void:
		for step in roundi(seconds / STEP):
			player.place += walk * STEP
			place[0] += (place[1] as DrawnBehavior).step(STEP, place[0], player) * STEP
	run.call(3.0)
	var nearer: float = place[0].distance_to(player.place)
	_expect(nearer < 400 and nearer > 200, "it comes part of the way: %s" % nearer)
	run.call(2.0, Vector2(0, 60))
	_expect(rules.state == State.WATCH and is_equal_approx(rules.calm, 3.0), "slow steps only hold it")
	run.call(0.1, Vector2(0, 200))
	_expect(rules.state == State.FLEE and not rules.can_be_met(), "quick steps send it off")
	run.call(3.0)
	_expect(rules.state == State.REST and place[0].distance_to(start) < 2, "back to where it was: %s" % place[0])

	rules = DrawnBehavior.new(Rect2(0, 0, 600, 600), start, 9.0, Vector2(66, 0))
	place[0] = start
	place[1] = rules
	run.call(8.5)
	_expect(rules.state != State.WAIT, "it takes its time")
	run.call(2.0)
	_expect(rules.state == State.WAIT and place[0].distance_to(player.place) < 130, "then it sits beside them: %s" % place[0])


## The same ferns, but one thing after the other.
func _test_lesson_first() -> void:
	main.world.place_player(IN_FERNS + Vector2(-60, 0))
	await _walk("move_right", 0.2)
	await _seconds(3.0)
	_expect(_watch._own_rules == null, "during the lesson the moth stays where it is")
	await _until(func() -> bool: return main.session.familiar.glows(), 4.0, "the familiar learns to glow")
	await _close_dialogue()
	await _seconds(4.0)
	_expect(_watch._own_rules == null, "whoever just stays on after the lesson is not watching the moth")
	var hint: String = main.world.get_node("Familiar").line_at(IN_FERNS)
	_expect(hint == ContentCatalog.creature(&"gloamoth").observation.hint, "the familiar gives the hint")


func _test_edges() -> void:
	for edge: float in [1428.0, 1883.0]:
		_check_edge(edge, 0)
		_check_edge(edge, 72)


func _check_edge(edge: float, steps: int) -> void:
	var direction := signf(edge - IN_FERNS.x)
	var x := edge - direction * steps
	var player := CreatureBehavior.PlayerView.new()
	player.place = Vector2(x, 480)
	main.world.player.position = player.place
	main.world.get_node("Familiar").companion.position = IN_FERNS
	_watch._begin()
	var rules := _moth.behavior_rules as DrawnBehavior
	var place := _moth.feet()
	const STEP := 1.0 / 60.0
	if steps > 0:
		_expect(rules.beside.x * direction > 0, "the first landing fits toward the edge")
		place += rules.step(STEP, place, player) * STEP
		var calm := rules.calm
		for frame in steps:
			player.place.x += direction
			main.world.player.position = player.place
			_watch._go_on()
			place += rules.step(STEP, place, player) * STEP
		_expect(rules.state == State.WATCH and rules.calm == calm, "slow steps pause the watch")
	for frame in 900:
		_watch._go_on()
		var velocity := rules.step(STEP, place, player)
		place = main.world.limit_creature_step(place, place + velocity * STEP, rules.bounds())
		if rules.state == State.WAIT:
			break
	_expect(rules.state == State.WAIT, "the moth settles at the edge %s, from %s" % [player.place, place])
	_watch._stop()


func _test_quick_steps() -> void:
	await _begin()
	_expect(_watch._words.visible and _watch._words.text.contains("Wick"), "the game says what is happening: %s" % _watch._words.text)
	_expect(main.world.get_node("Familiar")._watched == 0.0, "and it is not the lesson")
	var far := _gap()
	await _seconds(5.0)
	_expect(_gap() < far - 40, "it comes closer by itself: %s, then %s" % [far, _gap()])
	await _press(KEY_TAB)
	var held: float = _moth.behavior_rules.calm
	await _seconds(2.0)
	_expect(_moth.behavior_rules.calm == held, "it waits for the satchel")
	await _press(KEY_TAB)
	await _walk("move_left", 0.15)
	_expect(_moth.behavior_rules.state == State.FLEE, "a quick step sends it home")
	await _until(func() -> bool: return _watch._own_rules == null, 4.0, "there it is a wild one again")
	_expect(_moth.spawn.home.has_point(_moth.feet()) and not _moth.is_away, "at home, and not gone: %s" % _moth.feet())
	_expect(main.session.party.size() == 1, "nobody has joined")


func _test_battle() -> void:
	await _begin()
	await _seconds(3.0)
	main.world.start_encounter(main.world.creature_named("Mossling"))
	await _seconds(0.2)
	_expect(_watch._own_rules == null, "a battle ends the attempt")
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	await main.battle.hidden
	await _seconds(0.1)
	_expect(not _moth.is_away and _moth.spawn.home.has_point(_moth.feet()), "but not for good")


func _test_it_joins() -> void:
	await _begin()
	var leader := main.session.party[0]
	var experience := leader.experience
	await _until(func() -> bool: return main.dialogue.visible, 16.0, "it arrives")
	_expect(_gap() < 130, "beside the player: %s" % _gap())
	for press in 12:
		if main.session.party.size() > 1:
			break
		if main.dialogue._entry.visible:
			# A name is taken only after a pause, see HeldKeys.
			await _seconds(HeldKeys.SETTLE_SECONDS + 0.05)
		await _press(KEY_ENTER)
		await _seconds(0.1)
	_expect(main.session.party.size() == 2, "it joins")
	if main.session.party.size() < 2:
		return
	var friend := main.session.party[1]
	_expect(friend.definition.id == &"gloamoth" and friend.level == _moth.level, "at its level")
	_expect(_moth.is_away and main.session.world_state.get_fact(_moth.spawn.fact()), "its place is empty now")
	for press in 12:
		if main.world.player.input_enabled:
			break
		await _press(KEY_F)
		await _seconds(0.5)
	_expect(main.world.player.input_enabled, "then the player may walk")
	_expect(leader.experience > experience or leader.level > 5, "it gives EXP like the friend at the pool")
	var saved := SaveStore.new(_path).load_save()
	_expect(saved.party.size() == 2 and saved.world.get_fact(_moth.spawn.fact()), "it is saved")


func _test_after_restart() -> void:
	_expect(_moth.is_away and main.session.party.size() == 2, "it travels with the player")
	main.world.place_player(IN_FERNS)
	await _walk("move_left", 0.2)
	await _seconds(6.0)
	_expect(_watch._own_rules == null and main.session.party.size() == 2, "no second one comes")
	var line: String = main.world.get_node("Familiar").line_at(IN_FERNS)
	_expect(line != ContentCatalog.creature(&"gloamoth").observation.hint, "and the hint is gone")


## Walk among the ferns and stand still until the moth takes notice.
func _begin() -> void:
	main.world.place_player(IN_FERNS)
	await _walk("move_right", 0.1)
	await _until(func() -> bool: return _watch._own_rules != null, 12.0, "the moth takes notice")


func _gap() -> float:
	return _moth.feet().distance_to(main.world.player.position)


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")  # No opening scene.
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _settle()
	_watch = main.world.get_node("MothWatch")
	_moth = main.world.creature_named("Gloamoth")


func _close_dialogue() -> void:
	while main.dialogue.visible:
		await _press(KEY_F)


func _walk(action: String, seconds: float) -> void:
	Input.action_press(action)
	await _seconds(seconds)
	Input.action_release(action)
	await _seconds(0.05)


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


## Of the game, not of the clock.
func _seconds(seconds: float) -> void:
	for frame in roundi(seconds * 60.0):
		await physics_frame


func _until(condition: Callable, seconds: float, label: String) -> void:
	for frame in roundi(seconds * 60.0):
		if condition.call():
			return
		await physics_frame
	_expect(false, label)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
