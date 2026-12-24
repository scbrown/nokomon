extends SceneTree
## Hodmadross from a new game, with keys alone: the two waters, the line of lime, how it
## creeps over and drinks, and how it comes along; and what becomes of the waters when it
## stays, when it goes and when it comes back. With a temporary save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Farms := preload("res://src/world/features/farms.gd")
const Slag := preload("res://src/world/features/slag.gd")
const Hands := preload("res://tests/play/hands.gd")
const State := CreatureBehavior.State
const Kind := SlagWater.Kind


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
var slag: WorldFeature
var _folder: DirAccess
var _path: String
## Of the creature in _test_rules().
var _at: Vector2


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_hodmadross")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_rules()
	_test_waters()
	_test_data()
	await _test_from_a_new_game()
	await _test_after_loading()
	await _test_other_ways()
	print("Hodmadross: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


## Without a world.
func _test_rules() -> void:
	var way: Array[Vector2] = [Vector2(0, 0), Vector2(60, 0), Vector2(120, 30)]
	var rules := SlowDrinkerBehavior.new(Rect2(-10, -10, 200, 100), 1, way, 2)
	var view := CreatureBehavior.PlayerView.new()
	view.place = Vector2(60, 80)
	view.still_seconds = 1.0
	_at = way[0]
	var go := func(seconds: float, whose := rules) -> void:
		for tick in roundi(seconds / 0.1):
			_at += whose.step(0.1, _at, view) * 0.1
	go.call(30.0)
	_expect(_at == way[0] and rules.is_drinking() and rules.drunk == 0, "as long as the way is closed it stays")
	rules.is_open = true
	go.call(1.0)
	_expect(rules.state == State.NOTICE and _at == way[0], "it notices the gap")
	go.call(3.0)
	_expect(rules.state == State.APPROACH and _at.x > 20 and _at.x < 60, "and sets out, slowly: %s" % _at)

	var before := _at
	view.still_seconds = 0.0
	go.call(5.0)
	_expect(rules.state == State.FLEE and _at == before, "quick steps beside it make it draw in its horns")
	view.still_seconds = 1.0
	go.call(2.0)
	_expect(rules.state == State.APPROACH and _at.x > before.x, "and then it goes on from there")
	view.still_seconds = 0.0
	view.place = Vector2(60, 300)
	go.call(1.0)
	_expect(rules.state == State.APPROACH, "far away anybody may run")
	rules.is_sleepy = true
	go.call(0.5)
	_expect(rules.state == State.APPROACH, "it does not fall asleep on its way")
	rules.is_sleepy = false
	go.call(10.0)
	_expect(rules.has_arrived() and _at.is_equal_approx(way[-1]), "it gets there: %s" % _at)
	go.call(3 * rules.DRINK_SECONDS)
	_expect(rules.drunk == 2, "drinks its fill, and no more: %d" % rules.drunk)

	rules.is_sleepy = true
	go.call(0.2)
	_expect(rules.state == State.SLEEP, "by day it is shut")
	rules.is_sleepy = true
	rules.is_wet = true
	go.call(0.2)
	_expect(rules.state != State.SLEEP, "but not in the rain")
	_expect(not rules.can_be_met(), "nobody battles it here")

	var took: Array[float] = []
	for wet: bool in [false, true]:
		rules = SlowDrinkerBehavior.new(Rect2(-10, -10, 200, 100), 1, way, 2)
		rules.is_open = true
		rules.is_wet = wet
		_at = way[0]
		go.call(4.0, rules)
		took.append(_at.x)
	_expect(took[1] > took[0] + 10, "it is faster on wet ground: %s" % [took])


## The facts and the day say how the waters are, whatever happened in between.
func _test_waters() -> void:
	var facts := WorldState.new()
	_expect(_waters(facts, 1) == [Kind.CLEAR, Kind.FOUL], "it sits at the puddle, and the pond is foul")
	_expect(_waters(facts, 40) == [Kind.CLEAR, Kind.FOUL], "for as long as nobody does anything")
	facts.set_fact(SlagWater.DRUNK, 1)
	_expect(_waters(facts, 1) == [Kind.CLEAR, Kind.CLEARING], "then it drinks there")
	facts.set_fact(SlagWater.DRUNK, 2)
	_expect(_waters(facts, 40) == [Kind.CLEAR, Kind.CLEAR], "where it stays, both are clear for good")
	facts.set_fact(SlagWater.BEFRIENDED, true)
	facts.set_fact(SlagWater.LAST_DRINK, 3)
	_expect(_waters(facts, 3) == [Kind.CLEAR, Kind.CLEAR], "on the day on which it leaves nobody sees anything")
	_expect(_waters(facts, 4) == [Kind.CLEARING, Kind.CLEARING], "a day later both turn")
	_expect(_waters(facts, 5) == [Kind.FOUL, Kind.FOUL] and _waters(facts, 50) == [Kind.FOUL, Kind.FOUL], "and then they are foul")


static func _waters(facts: WorldState, day: int) -> Array:
	return [SlagWater.puddle(facts, day), SlagWater.pond(facts, day)]


func _test_data() -> void:
	var species := ContentCatalog.creature(Slag.SPAWN)
	_expect(species.affinity == &"Poison", "the first of the Poison affinity")
	_expect(ContentCatalog.creature_trait(species.trait_id).status == &"poisoned", "what it keeps does not hurt it")
	_expect(not species.recruitment.accepts_treat(CreatureInstance.new(species, 5)), "food does not win it over")
	_expect(species.recruitment.fact == SlagWater.DRUNK and species.recruitment.fact_count == Kind.CLEAR, "help does")
	var poisons := species.moves_by(20).filter(func(id: StringName) -> bool:
		return ContentCatalog.move(id).effects.any(func(effect: MoveEffect) -> bool: return effect.status == &"poisoned")
	)
	_expect(poisons.size() == 1 and species.learnset[poisons[0]] > 6, "one move only gives poison away, and it is learned late: %s" % [poisons])
	_expect(ContentCatalog.move(poisons[0]).effects.any(func(effect: MoveEffect) -> bool: return effect.on_self and effect.amount < 0.0), "and that costs it something")
	# Nobody is sent to it, whatever they have done.
	var facts := WorldState.new()
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(FarmsLayout.FOUND, true)
	for spawn in ContentCatalog.spawns():
		if spawn.id != Slag.SPAWN:
			facts.set_fact(spawn.fact(), true)
	_expect(StoryGuide.next_friend(facts) == null, "no hint names it")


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
	hands.deadline = hands.frames + roundi(1800 / Hands.FRAME)

	_expect(await _use(Slag.BOARD, Slag.BOARD_REACH), "the board on the lane can be read")
	_expect(hands.visible_words().contains("GOOSE POND"), "it is about the pond")
	await hands.finish_talking()
	_expect(await _use(Slag.PUDDLE + Vector2(0, 14), 72.0), "the puddle can be looked at")
	_expect(hands.visible_words().contains("count the stones"), "and is clear")
	await hands.finish_talking()
	_expect(slag._rules.state == State.SLEEP and slag._snail.visible, "by day the snail beside it is shut")
	_expect(await _use(Slag.POND + Vector2(0, 14), 72.0), "so can the pond")
	_expect(hands.visible_words().contains("skin of colors"), "which is not")
	await hands.finish_talking()

	hands.answers = ["Scuff a gap"]
	_expect(await _use(Slag.GAP, Slag.GAP_REACH), "somebody has strewn lime")
	await hands.finish_talking()
	hands.answers = []
	_expect(_fact(SlagWater.LIME_OPEN), "and a boot can open it")
	await hands.wait(3.0)
	_expect(not slag._rules.has_arrived() and slag._rules.state == State.SLEEP, "in the sun nobody comes")
	hands.answers = [Farms.HAY_WAIT]
	_expect(await hands.use(FarmsLayout.at(Farms.HAY), Farms.REACH), "nobody has to wait for the evening")
	await hands.finish_talking()
	hands.answers = []

	await hands.walk_to(FarmsLayout.at(Vector2(722, 600)) + Vector2(0, 0), 30.0)
	_expect(await hands.until(func() -> bool: return slag._rules.state in [State.NOTICE, State.APPROACH, State.FLEE], 20.0), "in the evening it notices the gap")
	await hands.walk_to(FarmsLayout.at(Vector2(766, 648)), 12.0)
	await hands.until(func() -> bool: return slag._rules.state == State.APPROACH, 20.0)
	slag._rules._enter(State.FLEE)
	await hands.wait(0.2)
	_expect(slag._words.visible and slag._words.text == Slag.DRAWS_IN, "a fright is told of")
	_expect(await hands.until(func() -> bool: return slag._rules.state == State.APPROACH, 3.0), "and is soon over")
	await hands.wait(1.2)
	_expect(not slag._words.visible, "nothing says any more that it draws in its horns while it creeps on")
	_expect(await hands.until(func() -> bool: return slag._rules.has_arrived(), 40.0), "it creeps over to the pond")
	_expect(slag._trail.size() > 10, "and leaves a trail")
	_expect(await hands.until(func() -> bool: return slag._shown[Slag.POND] == Kind.CLEARING, 15.0), "the pond gets clearer while one looks at it")
	_expect(await hands.until(func() -> bool: return slag._shown[Slag.POND] == Kind.CLEAR, 15.0), "and is clear in the end")
	_expect(hands.visible_words().contains(Slag.LAST_SIP), "which the player is told")
	_expect(await _use(Slag.BOARD, Slag.BOARD_REACH) and hands.visible_words().contains("struck through"), "somebody has written on the board")
	await hands.finish_talking()

	_expect(await _use(Slag.WAY[-1], Slag.SNAIL_REACH), "now it can be asked")
	_expect(hands.options() == Slag.ANSWERS, "and there are two answers")
	await hands.finish_talking()
	_expect(not _fact(SlagWater.BEFRIENDED) and slag._snail.visible, "the first one leaves it to its work")
	hands.names = ["Drossel"]
	hands.answers = [Slag.ANSWERS[1], "Another name"]
	_expect(await _use(Slag.WAY[-1], Slag.SNAIL_REACH), "it can be asked again")
	await hands.finish_talking()
	_expect(await hands.until(func() -> bool: return not slag._busy, 10.0), "all is said")
	var friend: CreatureInstance = main.session.party[-1]
	_expect(friend.definition.id == Slag.SPAWN and friend.nickname == "Drossel" and friend.level == 4, "Drossel travels along: %s" % friend.nickname)
	_expect(_fact(SlagWater.BEFRIENDED) and slag._snail.is_away, "and is not at the pond any more")
	_expect(main.session.journal.how(Slag.SPAWN) == FieldJournal.WAYS["helped"], "the journal knows how")
	_expect(main.session.journal.has_seen_hour(Slag.SPAWN, "asleep"), "and when it sleeps")
	_expect(slag._shown[Slag.POND] == Kind.CLEAR, "the pond is still clear")
	_expect(not slag._words.visible, "nothing is left standing on the screen")
	player.free()
	current_scene.free()


## `inside` is a place of the farms.
func _use(inside: Vector2, reach: float) -> bool:
	hands.finder.forget()
	return await hands.use(FarmsLayout.at(inside), reach)


# --- Afterwards ---


## The waters turn without it, and are clear again when it comes to drink.
func _test_after_loading() -> void:
	await _start()
	_expect(main.session.party[-1].definition.id == Slag.SPAWN and slag._snail.is_away, "it is in the save, and not at the pond as well")
	var left: int = main.session.clock.day
	main.session.clock.day = left + 2
	await _physics(2)
	_expect(slag._shown[Slag.POND] == Kind.FOUL and slag._shown[Slag.PUDDLE] == Kind.FOUL, "two days later both waters are foul")
	_expect(slag._board_lines() == Slag.BOARD_TURNS, "and somebody has understood it")
	main.world.place_player(FarmsLayout.at(Slag.POND + Vector2(0, 20)))
	main.world.player.face("up")
	await _press()
	_expect(main.dialogue.visible and main.dialogue._message.text == Slag.DRINK_QUESTION % "Drossel", "Drossel is thirsty")
	await create_timer(0.6).timeout
	main.dialogue._answered.emit(0)
	await _physics(5)
	_expect(slag._shown[Slag.POND] == Kind.FOUL, "the first answer changes nothing")
	slag._look_into("The pond", Slag.POND)
	await _physics(5)
	main.dialogue._answered.emit(1)
	await _physics(5)
	_expect(slag._shown[Slag.POND] == Kind.CLEAR and slag._shown[Slag.PUDDLE] == Kind.CLEAR, "the second one makes both clear")
	_expect(slag._board_lines() == Slag.BOARD_TENDED, "and that is on the board too")
	main.free()


## Whoever leaves it where it is, and whoever comes at another hour.
func _test_other_ways() -> void:
	_path = _folder.get_current_dir().path_join("other.json")
	await _start([&"familiar_name", FarmsLayout.FOUND])
	main.session.clock.seconds = 60.0
	main.world.place_player(FarmsLayout.at(Vector2(690, 594)))
	main.world.player.face("down")
	await _press()
	_expect(main.dialogue.visible and main.dialogue._message.text == Slag.SHUT, "shut in the sun")
	while main.dialogue.visible:
		await _press()
	_expect(main.world.limit_step(FarmsLayout.at(Slag.POND + Vector2(0, 16)), FarmsLayout.at(Slag.POND)) != FarmsLayout.at(Slag.POND), "nobody walks into the pond")
	main.session.clock.day = 2
	main.session.clock.seconds = 180.0
	await _physics(5)
	_expect(slag._rules.state != State.SLEEP, "rain wakes it by day")
	_expect(main.session.journal.has_seen_hour(Slag.SPAWN, "roused"), "and the journal says so")
	main.free()

	# A game that was saved while it drank goes on there.
	await _start([&"familiar_name", FarmsLayout.FOUND, SlagWater.LIME_OPEN, SlagWater.DRUNK])
	main.session.clock.seconds = 400.0
	await _physics(5)
	_expect(slag._rules.has_arrived() and slag._snail.feet().distance_to(FarmsLayout.at(Slag.WAY[-1])) < 2.0, "it sits at the pond after loading")
	_expect(slag._shown[Slag.POND] == Kind.CLEARING and slag._shown[Slag.PUDDLE] == Kind.CLEAR, "which is half clear")
	main.free()


func _start(facts: Array = []) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, {&"familiar_name": "Wick", SlagWater.DRUNK: 1}.get(fact, true))
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _physics(5)
	_meet_main(main)


func _meet_main(scene: Main) -> void:
	main = scene
	slag = main.world.get_node("Slag")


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


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
