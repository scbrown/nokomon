extends SceneTree
## Drovewyrm from a new game, with keys alone: the three signs, how it gets up, goes along
## and stays; and what it does for whoever goes about it in another way. With a temporary
## save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Drove := preload("res://src/world/features/drove.gd")
const Tunnel := preload("res://src/world/features/tunnel.gd")
const Burrow := preload("res://src/world/features/burrow.gd")
const Hands := preload("res://tests/play/hands.gd")
const State := CreatureBehavior.State
const Event := CreatureBehavior.Event


## Keeps what the player reports. Without a display there are no pictures.
class QuietPlayer:
	extends "res://tests/play/player.gd"

	func report(_what: Dictionary) -> void:
		pass

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)


var failures := 0
var main: Main
var hands: Hands
var drove: WorldFeature
var _folder: DirAccess
var _path: String
## Of the creature in _test_rules().
var _at: Vector2


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_drovewyrm")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_rules()
	_test_data()
	await _test_from_a_new_game()
	await _test_after_loading()
	await _test_other_ways()
	print("Drovewyrm: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


## Without a world.
func _test_rules() -> void:
	var home := Rect2(0, 0, 1000, 60)
	var end := Rect2(0, -50, 200, 200)
	var rules := LastInLineBehavior.new(home, 1, end, 3.0)
	var view := CreatureBehavior.PlayerView.new()
	_at = Vector2(900, 30)
	var go := func(seconds: float) -> void:
		for tick in roundi(seconds / 0.1):
			_at += rules.step(0.1, _at, view) * 0.1
			if rules.event != Event.NONE:
				return
	view.place = Vector2(560, 30)
	go.call(2.0)
	_expect(rules.state == State.WATCH and _at == Vector2(900, 30), "it gets up and looks, and does not come")
	_expect(not rules.can_be_met(), "nobody walks up to it")
	view.place = Vector2(500, 30)
	go.call(10.0)
	_expect(rules.state == State.SETTLED and absf(_at.x - 500 - rules.BEHIND) <= 8.0, "it goes behind whoever walks ahead: %s" % _at)
	view.place = _at - Vector2(100, 0)
	go.call(1.0)
	_expect(rules.event == Event.LEFT and rules.was_crowded, "it lies down for whoever walks up to it")

	rules.reset()
	view.place = _at - Vector2(300, 0)
	go.call(0.1)
	view.place = _at - Vector2(600, 0)
	go.call(0.1)
	_expect(rules.event == Event.LEFT and not rules.was_crowded, "and when nobody walks ahead any more")

	rules.reset()
	view.place = Vector2(100, 30)
	_at = Vector2(400, 30)
	view.still_seconds = 0.0
	go.call(0.1)
	_expect(rules.state == State.WATCH, "somebody walks about at the end of the way")
	view.still_seconds = 1.0
	go.call(4.0)
	_expect(is_equal_approx(_at.x, 100 + rules.BESIDE) and rules.state == State.SETTLED, "it comes right up to one who stands still there: %s" % _at)
	go.call(4.0)
	_expect(rules.state == State.WAIT, "and stays")

	var took: Array[float] = []
	for wet: bool in [false, true]:
		rules.reset()
		rules.is_wet = wet
		view.still_seconds = 0.0
		view.place = Vector2(560, 30)
		_at = Vector2(900, 30)
		go.call(0.1)
		view.place = Vector2(400, 30)
		go.call(1.0)
		took.append(900 - _at.x)
	_expect(took[1] > took[0] + 20, "it is faster on wet ground: %s" % [took])

	rules.reset()
	rules.is_sleepy = true
	go.call(0.2)
	_expect(rules.state == State.SLEEP, "at night it sleeps")


func _test_data() -> void:
	var species := ContentCatalog.creature(&"drovewyrm")
	_expect(species.affinity == &"Dragon", "the first of the Dragon affinity")
	_expect(species.base_exp == 800, "nobody grows more slowly")
	var moves := species.moves_by(20).map(func(id: StringName) -> MoveDefinition: return ContentCatalog.move(id))
	_expect(moves.any(func(move: MoveDefinition) -> bool: return move.is_instinct), "it has an Instinct")
	_expect(moves.any(func(move: MoveDefinition) -> bool: return move.affinity == &"Dragon" and move.power > 0), "and a Dragon technique")
	for other in ContentCatalog.creatures():
		_expect(other.speed >= species.speed, "%s is not slower than the last in the row" % other.id)
	_expect(not species.recruitment.accepts_treat(CreatureInstance.new(species, 5)), "food does not win it over")
	# Nobody is sent to it, whatever they have done.
	var facts := WorldState.new()
	facts.set_fact(&"familiar_name", "Wick")
	for sign_read in Drove.SIGNS:
		facts.set_fact(sign_read, true)
	for spawn in ContentCatalog.spawns():
		if spawn.id != Drove.SPAWN:
			facts.set_fact(spawn.fact(), true)
	_expect(StoryGuide.next_friend(facts) == null, "no hint names it")
	_expect(Drove.SIGNS.has(Tunnel.MURAL_READ), "the wall in the den is one of the signs")


# --- By playing ---


func _test_from_a_new_game() -> void:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(_path)
	change_scene_to_node(menu)
	await scene_changed
	var player := QuietPlayer.new()
	player.order = {"part": "story", "until": "familiar"}
	player.save_path = _path
	root.add_child(player)
	await player.play_steps()
	hands = player.hands
	_meet_main(hands.main)
	hands.deadline = hands.frames + roundi(2400 / Hands.FRAME)

	_expect(drove._row.visible and drove._wyrm.is_away, "four stones lie at the path from the first day")
	_expect(await hands.use(drove._place, Drove.REACH), "they can be looked at")
	_expect(hands.visible_words().contains("Four stones in a row"), "and are stones")
	await hands.finish_talking()
	_expect(not main.session.journal.has_seen(Drove.SPAWN), "the journal does not give it away")

	_expect(await hands.use(Drove.STONE, Drove.REACH), "the stone at the end of the path")
	await hands.finish_talking()
	_expect(_knows(0), "is the first sign")
	_expect(await _learn_to_dig(), "the familiar learns to dig")
	_expect(await _see_the_wall(), "and opens the way to the wall in the den")
	_expect(_knows(1), "which is the second sign")
	_expect(not drove._skin.visible, "no skin before the rain")
	_expect(await _sleep_until("In the evening"), "nobody has to wait for the evening")
	await hands.walk_to(Drove.SKIN + Vector2(0, 12), 8.0)
	_expect(await hands.until(func() -> bool: return drove._skin.visible, 800.0), "after the rain a skin lies there")
	_expect(main.session.clock.wetness() > 0.5, "while the ground is still wet")
	_expect(await hands.use(Drove.SKIN, Drove.REACH), "it can be looked at")
	await hands.finish_talking()
	_expect(_knows(2), "and is the third sign")

	_expect(await _sleep_until("In the morning"), "nor for the day")
	await hands.walk_to(Vector2(1300, 906))
	await hands.walk_to(Vector2(1440, 906))
	# The last step may have been one to the side.
	await hands.walk_to(main.world.player.position + Vector2(24, 0))
	_expect(await hands.until(func() -> bool: return drove._is_shown, 5.0), "in the morning it gets up")
	var distance: float = drove._place.distance_to(main.world.player.position)
	_expect(distance > 240 and distance < 420, "far away, but in sight in a window of the usual size: %d" % distance)
	await hands.wait(1.0)
	_expect(hands.visible_words().contains(Drove.RISING[0]), "and the player is told")
	_expect(not drove._row.visible, "where the stones were")
	await hands.until(func() -> bool: return _fact(Drove.SEEN), 15.0)

	# It decides: whoever goes to fetch it finds stones.
	await hands.walk_to(drove._place - Vector2(60, 0))
	_expect(await hands.until(func() -> bool: return not drove._is_shown, 3.0), "it lies down again")
	_expect(hands.visible_words().contains(Drove.CROWDED), "and does not want to be fetched")
	var asleep: Vector2 = drove._place

	# Whoever walks ahead has it behind them.
	await hands.walk_to(asleep - Vector2(300, 0))
	_expect(await hands.until(func() -> bool: return drove._is_shown, 6.0), "it gets up behind whoever goes on")
	await hands.walk_to(asleep - Vector2(400, 0))
	_expect(await hands.until(func() -> bool: return drove._rules.state == State.SETTLED, 10.0), "it has come along")
	_expect(drove._place.x < asleep.x - 100, "for a good way: %s" % drove._place)
	await _wait_ahead(Vector2(1020, 906))
	_expect(drove._rules.state == State.SETTLED or drove._busy, "it has come to the end stone")
	hands.names = ["Mile"]
	hands.answers = ["Another name"]
	_expect(await hands.until(func() -> bool: return drove._busy, 10.0), "it stays with one who stands still")
	_expect(drove._wyrm.creature_texture == ContentCatalog.creature(Drove.SPAWN).battle_poses[&"spent"], "with its chin on the ground")
	await hands.until(func() -> bool: return main.dialogue.visible, 10.0)
	await hands.finish_talking()
	_expect(await hands.until(func() -> bool: return not drove._busy, 10.0), "all is said")
	var friend: CreatureInstance = main.session.party[-1]
	_expect(friend.definition.id == Drove.SPAWN and friend.nickname == "Mile" and friend.level == 5, "Mile travels along: %s" % friend.nickname)
	_expect(_fact(&"befriended_drovewyrm"), "a lasting fact")
	_expect(not drove._row.visible and drove._bed.visible and drove._wyrm.is_away, "only pressed moss is left")
	_expect(main.session.journal.how(Drove.SPAWN) == FieldJournal.WAYS["followed"], "the journal knows how: " + main.session.journal.how(Drove.SPAWN))
	_expect(await hands.use(drove._place, Drove.REACH) and hands.visible_words().contains("three summers"), "the moss tells of it")
	await hands.finish_talking()
	player.free()
	current_scene.free()


func _learn_to_dig() -> bool:
	await hands.walk_to(Burrow.PLACE + Vector2(0, 78), 8.0)
	var burrow := main.world.get_node("Burrow")
	for stone in 2:
		if not await hands.until(func() -> bool: return burrow._stuck, 60.0):
			return false
		await hands.wait(0.2)
		await hands.press(KEY_F)
		await hands.until(func() -> bool: return burrow._cleared() > stone, 30.0)
		await hands.wait(0.6)
		await hands.finish_talking()
	return await hands.until(func() -> bool: return main.session.familiar.digs() or burrow._dug > 1.2, 60.0) and await _dig_along()


## In the bed of the clinic.
func _sleep_until(answer: String) -> bool:
	hands.answers = [answer]
	var is_heard := await hands.use(ClinicInside.at(ClinicInside.BED_REACH.get_center()), 24.0)
	await hands.finish_talking()
	hands.answers = []
	return is_heard


func _dig_along() -> bool:
	await hands.until(func() -> bool: return main.session.familiar.digs(), 30.0)
	await hands.finish_talking()
	return main.session.familiar.digs()


func _see_the_wall() -> bool:
	await hands.walk_to(Tunnel.DOOR + Vector2(0, 30), 8.0)
	if not await hands.until(func() -> bool: return _fact(Tunnel.OPEN), 60.0):
		return false
	await hands.finish_talking()
	# Whoever has just talked answers the same player again only a moment later.
	await hands.wait(ExplorationWorld.TALKED_SECONDS + 0.1)
	await hands.press(KEY_F)
	await hands.until(func() -> bool: return _fact(Tunnel.FOUND), 10.0)
	await hands.wait(0.5)
	await hands.finish_talking()
	hands.finder.forget()
	await hands.walk_to(DenInside.at(DenInside.MURAL_REACH.get_center()), 8.0)
	await hands.press(KEY_F)
	await hands.wait(0.3)
	if not hands.visible_words().contains("Creatures walk along the wall"):
		return false
	await hands.finish_talking()
	await hands.walk_to(DenInside.at(DenInside.BY_WAY_IN), 8.0)
	hands._hold(Vector2.DOWN)
	var is_out := await hands.until(func() -> bool: return not DenInside.has_place(main.world.player.position), 5.0)
	hands.let_go()
	await hands.wait(0.5)
	hands.finder.forget()
	return is_out


## Goes ahead in stages and waits at each, as one does for the last.
func _wait_ahead(goal: Vector2) -> void:
	var stage := main.world.player.position.x
	while stage > goal.x:
		stage = maxf(goal.x, stage - 180.0)
		await hands.walk_to(Vector2(stage, goal.y), 12.0)
		await hands.until(func() -> bool: return drove._rules.state != State.APPROACH, 10.0)
	await hands.until(func() -> bool: return drove._rules.calm > 0.0 or drove._busy, 15.0)


# --- Afterwards ---


func _test_after_loading() -> void:
	await _start()
	_expect(main.session.party[-1].definition.id == Drove.SPAWN, "it is in the save")
	_expect(drove._wyrm.is_away and drove._bed.visible and not drove._row.visible, "and does not lie at the path as well")
	main.free()


## A battle is possible, but it is asked about, and does not make a friend.
func _test_other_ways() -> void:
	_path = _folder.get_current_dir().path_join("other.json")
	await _start([&"familiar_name", Drove.SEEN] + Drove.SIGNS)
	main.session.clock.seconds = 60.0
	_expect(await _is_up_after(Vector2(-330, 0)), "it gets up by day for whoever is in sight")
	main.world.place_player(Vector2(300, 500))
	await _physics(5)
	_expect(not drove._is_shown, "and lies down when they are gone")
	drove._pause = 0.0
	main.world.place_player(drove._place - Vector2(50, 0))
	await _press()
	_expect(main.dialogue.visible and main.dialogue._message.text == Drove.QUESTION, "it asks first")
	await create_timer(0.6).timeout
	main.dialogue._answered.emit(0)
	await _physics(5)
	_expect(not main.battle.visible and drove._wyrm.is_away, "the first answer leaves it in peace")
	drove._ask()
	await _physics(5)
	main.dialogue._answered.emit(1)
	await _physics(10)
	_expect(main.battle.visible and main.battle.state.active(1).definition.id == Drove.SPAWN, "the second one is a battle")
	_expect(main.battle.state.active(1).level == 5, "at its level")
	_expect(not main.battle.state.active(1).definition.recruitment.accepts_treat(main.battle.state.active(1)), "in which it takes no food")
	main.battle.state._finish(&"withdrawn")
	main.battle._chosen.emit(BattleAction.withdraw())
	await _until(func() -> bool: return main.world.player.input_enabled, 10.0)
	await _physics(5)
	_expect(drove._row.visible and drove._wyrm.is_away and drove._pause > 200, "afterwards it lies there and rests")
	await _press()
	_expect(main.dialogue.visible and main.dialogue._message.text == Drove.RESTS, "and says no")
	await _press()

	# At night nobody gets up for the first time.
	drove._pause = 0.0
	main.session.world_state.set_fact(Drove.SEEN, false)
	main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT) + 10.0
	_expect(not await _is_up_after(Vector2(-330, 0)), "nobody gets up at night")
	main.session.world_state.set_fact(Drove.SEEN, true)

	# At night, whoever has seen it knows what sleeps there.
	drove._pause = 0.0
	main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT) + 10.0
	main.world.place_player(drove._place - Vector2(200, 0))
	await _physics(10)
	_expect(drove._rules.state == State.SLEEP and drove._wyrm.visible, "at night it sleeps")
	_expect(main.session.journal.has_seen_hour(Drove.SPAWN, "asleep"), "and the journal says so")
	main.session.clock.seconds = 5.0
	main.world.place_player(Vector2(300, 500))
	await _physics(10)
	_expect(not drove._is_shown and drove._row.visible, "in the morning, with nobody there, it is a row of stones")
	main.free()


func _is_up_after(away: Vector2) -> bool:
	main.world.place_player(drove._place + away)
	await _physics(10)
	return drove._is_shown


func _start(facts: Array = []) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, "Wick" if fact == &"familiar_name" else true)
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _physics(5)
	_meet_main(main)


func _meet_main(scene: Main) -> void:
	main = scene
	drove = main.world.get_node("Drove")


func _knows(index: int) -> bool:
	return _fact(Drove.SIGNS[index])


func _fact(key: StringName) -> bool:
	return main.session.world_state.get_fact(key)


func _press() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_F
		event.keycode = KEY_F
		event.pressed = pressed
		Input.parse_input_event(event)
		await _physics(3)


func _physics(steps: int) -> void:
	for step in steps:
		await physics_frame


func _until(check: Callable, seconds: float) -> void:
	for step in roundi(seconds * 60):
		if check.call():
			return
		await physics_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
