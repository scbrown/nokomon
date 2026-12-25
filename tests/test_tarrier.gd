extends SceneTree
## The Tarrier from a new game, with keys alone: three evenings, the way through the town,
## and going back for it. Then the other ending, in which it stays in Brassleaf, and what
## happens to whoever goes about it in another way. With a temporary save.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Ears := preload("res://tests/fixtures/ears.gd")
const Tarry := preload("res://src/world/features/tarry.gd")
const TownWater := preload("res://src/world/features/town_water.gd")
const Hands := preload("res://tests/play/hands.gd")
const State := CreatureBehavior.State
## On the street, beyond the end of the town.
const OUTSIDE := Vector2(1130, 560)
const STREET := Vector2(660, 560)


## Keeps what the player reports. Without a display there are no pictures.
class QuietPlayer:
	extends "res://tests/play/player.gd"

	func report(_what: Dictionary) -> void:
		pass

	func see() -> Image:
		await hands.frame()
		return Image.create(8, 8, false, Image.FORMAT_RGB8)


var failures := 0
var _ears: Ears
var main: Main
var hands: Hands
var tarry: WorldFeature
var _folder: DirAccess
var _path: String
## Of the creature in _test_rules().
var _at: Vector2


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_ears = Ears.new()
	_folder = DirAccess.create_temp("nokomon_tarrier")
	_path = _folder.get_current_dir().path_join("save.json")
	_test_rules()
	_test_data()
	await _test_from_a_new_game()
	await _test_after_loading()
	await _test_staying()
	await _test_other_ways()
	print("Tarrier: %d failure(s)" % failures)
	quit(1 if failures else 0)


# --- Rules ---


## Without a world.
func _test_rules() -> void:
	var post := Vector2(100, 100)
	var stops: Array[Vector2] = [Vector2(200, 100), post]
	var rules := TarryBehavior.new(Rect2(0, 0, 900, 900), 1, post, stops, Rect2(0, 0, 800, 900))
	var view := CreatureBehavior.PlayerView.new()
	_at = post
	var go := func(seconds: float) -> void:
		for tick in roundi(seconds / 0.1):
			_at += rules.step(0.1, _at, view) * 0.1
	view.place = Vector2(700, 700)
	go.call(3.0)
	_expect(_at == stops[0], "by day it goes to work: %s" % _at)
	_expect(not rules.can_be_met(), "nobody battles it by walking up to it")
	go.call(20.0)
	_expect(_at == post or _at.x < 200, "and on to the next thing")
	rules.is_waiting = true
	rules.shelter = Vector2(300, 300)
	go.call(5.0)
	_expect(_at == post and rules.state == State.WANDER, "in the evening it waits, in the rain as well")
	rules.is_waiting = false
	go.call(5.0)
	_expect(_at == rules.shelter and rules.state == State.SHELTER, "by day it keeps dry")
	rules.is_sleepy = true
	go.call(5.0)
	_expect(_at == post and rules.state == State.SLEEP, "at night it sleeps where it waits")

	rules.is_sleepy = false
	rules.shelter = Vector2.INF
	rules.is_along = true
	view.place = Vector2(100, 200)
	_walk(rules, view, Vector2(100, 600))
	_walk(rules, view, Vector2(700, 600))
	go.call(1.0)
	_expect(_at.distance_to(view.place) <= rules.START_GAP, "it goes along: %s" % _at)
	_expect(absf(_at.y - 600) <= 1.0, "on the player's own way: %s" % _at)
	_walk(rules, view, Vector2(860, 600))
	go.call(3.0)
	_expect(rules.has_sat_down and _at.x <= 800.0, "it sits down where the town ends: %s" % _at)
	_walk(rules, view, Vector2(780, 600))
	go.call(0.2)
	_expect(not rules.has_sat_down, "a look over the edge does not count")
	_walk(rules, view, Vector2(860, 600))
	go.call(3.0)
	_walk(rules, view, Vector2(1010, 600))
	_expect(rules.is_left_behind() and not rules.has_gone_on(), "somebody has left it behind")
	_walk(rules, view, _at + Vector2(90, 0))
	_expect(rules.state == State.WAIT, "and has come back for it")
	_walk(rules, view, Vector2(1300, 600))
	_expect(rules.has_gone_on(), "or has gone on")
	view.place = Vector2(9000, 600)
	go.call(0.1)
	_expect(not rules.has_gone_on(), "whoever is in another place altogether may still come back")


func _walk(rules: TarryBehavior, view: CreatureBehavior.PlayerView, goal: Vector2) -> void:
	while view.place != goal:
		view.place = view.place.move_toward(goal, 22.0)
		_at += rules.step(0.1, _at, view) * 0.1


func _test_data() -> void:
	var species := ContentCatalog.creature(&"tarrier")
	_expect(species.affinity == &"Beast", "the first of the Beast affinity")
	var moves := species.moves_by(20).map(func(id: StringName) -> MoveDefinition: return ContentCatalog.move(id))
	_expect(moves.any(func(move: MoveDefinition) -> bool: return move.is_instinct), "it has an Instinct")
	_expect(moves.any(func(move: MoveDefinition) -> bool: return move.affinity == &"Beast" and move.power > 0), "and a Beast technique")
	_expect(not species.recruitment.accepts_treat(CreatureInstance.new(species, 5)), "food does not win it over")
	# Nobody is sent to it, whatever they have done.
	var facts := WorldState.new()
	facts.set_fact(&"familiar_name", "Wick")
	facts.set_fact(Tarry.EVENINGS, 2)
	for spawn in ContentCatalog.spawns():
		if spawn.id != Tarry.SPAWN:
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
	hands.deadline = hands.frames + roundi(2400 / Hands.FRAME)

	_expect(tarry._coat.visible and not tarry._dog.is_away, "a coat and a dog, from the first day")
	_expect(await _find_it_at_work(), "by day it has no time")
	_expect(not main.session.journal.has_befriended(Tarry.SPAWN), "and is nobody's friend")

	_expect(await _sleep_until("In the evening"), "nobody has to wait for the evening")
	await _sit_with_it()
	_expect(tarry._evenings() == 1, "the first evening")
	_expect(hands.visible_words().contains(Tarry.COMPANY_WORDS[0][2]), "it has looked, once")
	await hands.wait(14.0)
	_expect(tarry._evenings() == 1, "a longer evening is still one evening")
	_expect(main.session.journal.has_seen_hour(Tarry.SPAWN, "waits"), "the journal knows where it is in the evening")

	_expect(await _hear_porter("by the rails with the dog"), "the porter has something to say about the dog: " + hands.visible_words())
	await hands.finish_talking()
	_expect(tarry._count(Tarry.TOLD) == 1 and tarry._news() == 0, "and says it once")

	_expect(await _sleep_until("In the morning"), "another day")
	_expect(await _sleep_until("In the evening"), "another evening")
	await _sit_with_it()
	_expect(tarry._evenings() == 2, "the second evening")
	_expect(hands.visible_words().contains(Tarry.COMPANY_WORDS[1][2]), "it leans on you")
	_expect(not tarry._rules.is_along, "and still waits for somebody else")

	await _sleep_until("In the morning")
	await _sleep_until("In the evening")
	await hands.walk_to(Tarry.RAILS + Vector2(260, 60), 12.0)
	_ears.forget()
	_expect(await hands.until(func() -> bool: return tarry._rules.is_along, 20.0), "on the third evening it gets up")
	_expect(_ears.sounds.count("world/dog_bark") == 1, "with one bark: %s" % [_ears.sounds])
	_expect(hands.visible_words().contains(Tarry.NOT_THE_LINE), "it was looking out for the player")
	await hands.walk_to(STREET, 12.0)
	await hands.wait(1.0)
	_expect(_distance() <= TarryBehavior.START_GAP + 5.0, "it goes along through the town: %d" % _distance())
	await hands.walk_to(OUTSIDE, 12.0)
	await hands.wait(0.5)
	_expect(tarry._rules.has_sat_down and tarry._dog.feet().x < ExplorationWorld.SETTLEMENT_RIGHT, "it sits down where the town ends")
	_expect(tarry._rules.is_left_behind(), "and is left behind: %d" % _distance())
	_expect(hands.visible_words().contains(Tarry.LOOKS_AFTER), "the player is told that both ways are open")
	_expect(tarry._dog.creature_texture == WorldArt.generated("tarrier_sits"), "it sits")
	await hands.wait(3.0)
	_expect(not main.dialogue.visible and not _fact(&"befriended_tarrier"), "nothing happens by itself")

	hands.names = ["Biscuit"]
	hands.answers = ["Another name"]
	await hands.walk_to(tarry._dog.feet(), 80.0, tarry._dog)
	_expect(await hands.until(func() -> bool: return _fact(&"befriended_tarrier"), 40.0) or main.dialogue.visible, "it comes to whoever comes back")
	await hands.finish_talking()
	_expect(await hands.until(func() -> bool: return not tarry._busy, 10.0), "all is said")
	var friend: CreatureInstance = main.session.party[-1]
	_expect(friend.definition.id == Tarry.SPAWN and friend.nickname == "Biscuit", "Biscuit travels along: %s" % friend.nickname)
	_expect(_fact(&"befriended_tarrier") and not tarry.is_friend_here(), "a lasting fact")
	_expect(tarry._dog.is_away and tarry._coat.texture == WorldArt.generated("tarry_folded") and not tarry._bowl.visible, "nobody waits at the rails")
	_expect(main.session.journal.how(Tarry.SPAWN) == FieldJournal.WAYS["came_back"], "the journal knows how: " + main.session.journal.how(Tarry.SPAWN))
	_expect(await _hear_porter("came back for it"), "the porter has heard: " + hands.visible_words())
	await hands.finish_talking()
	player.free()
	current_scene.free()


## It is somewhere on its round.
func _find_it_at_work() -> bool:
	for attempt in 6:
		await hands.walk_to(tarry._dog.feet(), 50.0)
		await hands.press(KEY_F)
		if hands.visible_words().contains(Tarry.AT_WORK[0]):
			return await hands.finish_talking()
		await hands.finish_talking()
	return false


func _sit_with_it() -> void:
	await hands.walk_to(Tarry.RAILS + Vector2(90, 60), 12.0)
	await hands.until(func() -> bool: return tarry._is_done_today(), 30.0)
	await hands.wait(0.2)


## Wherever the porter is at this hour. They may set out for home while the player is on
## the way, and then something else answers there, so go after them. Behind the door they
## say something else first.
func _hear_porter(words: String) -> bool:
	for attempt in 4:
		await hands.until(func() -> bool: return not PeopleDay.step_of(&"porter", main.session.clock).is_walking(), 30.0)
		if not await hands.use(tarry.porter_place(), Tarry.REACH):
			continue
		# A line needs a key to be there at once and another to go on.
		for pressed in 16:
			if hands.visible_words().contains(words):
				return true
			if not main.dialogue.visible:
				break
			await hands.press(KEY_F)
			await hands.wait(0.2)
		await hands.finish_talking()
	return false


## In the bed of the clinic.
func _sleep_until(answer: String) -> bool:
	hands.answers = [answer]
	var is_heard := await hands.use(ClinicInside.at(ClinicInside.BED_REACH.get_center()), 24.0)
	await hands.finish_talking()
	hands.answers = []
	return is_heard


func _distance() -> float:
	return tarry._dog.feet().distance_to(main.world.player.position)


# --- Afterwards ---


func _test_after_loading() -> void:
	await _start()
	_expect(main.session.party[-1].definition.id == Tarry.SPAWN, "it is in the save")
	_expect(tarry._dog.is_away and not tarry._bowl.visible, "and does not sit at the rails as well")
	main.free()


## Whoever goes on has a friend who stays.
func _test_staying() -> void:
	_path = _folder.get_current_dir().path_join("stays.json")
	await _start({&"familiar_name": "Wick", Tarry.EVENINGS: 2, Tarry.LAST_DAY: 2})
	_evening_of(3)
	main.world.place_player(Tarry.RAILS + Vector2(150, 40))
	await _until(func() -> bool: return tarry._rules.is_along, 8.0)
	_expect(tarry._rules.is_along, "it goes along")
	# At once in another place: it waits where it is.
	await _lead(Vector2(700, 560))
	await _lead(Vector2(1000, 560))
	await _physics(5)
	_expect(tarry._rules.has_sat_down, "as far as the end of the town: %s" % tarry._dog.feet())
	main.world.place_player(FarmsLayout.at(FarmsLayout.BY_ROAD_END))
	await _physics(5)
	_expect(not tarry.is_friend_here() and tarry._rules.has_sat_down, "it waits for somebody who is at the farms")
	main.world.place_player(Vector2(1000, 560))
	await _physics(5)
	var party := main.session.party.size()
	await _lead(Vector2(1340, 560))
	await _physics(5)
	_expect(tarry._count(Tarry.STAYS) == 1 and tarry._words.text == Tarry.GOES_HOME, "it goes home by itself")
	_expect(tarry._coat.position.distance_to(Tarry.HOME) < 100, "and the coat is there already")
	_expect(not main.session.journal.has_befriended(Tarry.SPAWN), "the player does not know yet")
	var before := main.session.party[0].experience if party > 0 else 0

	await _lead(Vector2(700, 560))
	await _until(func() -> bool: return main.dialogue.visible, 10.0)
	_expect(main.dialogue._message.text == Tarry.GREETING[0], "it comes running")
	await _talk()
	_expect(tarry._count(Tarry.STAYS) == 2 and not _fact(&"befriended_tarrier"), "a friend who stays")
	_expect(main.session.journal.has_befriended(Tarry.SPAWN), "is a friend in the journal")
	_expect(main.session.party.size() == party and main.session.sanctuary.is_empty(), "and does not travel along")
	if party > 0:
		_expect(main.session.party[0].experience > before or main.session.party[0].level > 1, "it brings as much as any friend")
	# Late in the evening the porter has gone home, and the news is there as well.
	var clock := main.session.clock
	var hour := clock.seconds
	clock.seconds = PeopleDay.PEOPLE[&"porter"].evening + 25.0
	_expect(PeopleDay.step_of(&"porter", clock).is_inside(), "the porter is at home")
	main.world.place_player(tarry.porter_place() + Vector2(0, 33))
	await _physics(3)
	_expect(main.world.mark_place() == WorldArt.over_person(tarry.porter_place()), "the porter has news")
	await _press()
	_expect(main.dialogue._message.text in TownWater.AT_THE_DOOR.porter, "a word at the door: " + main.dialogue._message.text)
	await _press()
	_expect(main.dialogue._message.text == Tarry.PORTER_STORY[0], "all of it: " + main.dialogue._message.text)
	await _talk()
	_expect(tarry._news() == 0, "once")
	clock.seconds = hour

	# It is at the player's heels, and there for them.
	await _at_heel()
	_expect(main.world.mark_place() == tarry._dog.mark_place(), "it has the mark")
	await _press()
	_expect(main.dialogue._message.text == Tarry.QUESTION, "it leans on the player")
	await create_timer(0.6).timeout
	main.dialogue._answered.emit(0)
	await _physics(5)
	_expect(main.dialogue._message.text == Tarry.SCRATCHED[0], "the first answer is a kind one")
	await _talk()
	if party > 0:
		tarry._ask()
		await _physics(5)
		main.dialogue._answered.emit(1)
		await _physics(10)
		_expect(main.battle.visible and main.battle.state.active(1).definition.id == Tarry.SPAWN, "the second is a romp")
		_expect(main.battle.state.active(1).nickname == Tarry.PUNCH, "under its old name, once that is known")
		main.battle.state._finish(&"withdrawn")
		main.battle._chosen.emit(BattleAction.withdraw())
		await _until(func() -> bool: return main.world.player.input_enabled, 10.0)
		_expect(not tarry._dog.is_away and tarry.is_friend_here(), "afterwards it is still there")
		await _at_heel()
		tarry._ask()
		await _physics(5)
		main.dialogue._answered.emit(1)
		await _physics(5)
		_expect(not main.battle.visible and main.dialogue._message.text == Tarry.ROMPED_OUT[0], "one romp is enough for a day")
		await _talk()
	await _lead(Vector2(1000, 560))
	await _lead(Vector2(1300, 560))
	_expect(not tarry._rules.is_along and tarry._count(Tarry.STAYS) == 2, "it takes its friend to the end of the town, and goes home")
	main.session.save()
	main.free()
	await _start()
	_expect(tarry.is_friend_here() and tarry._dog.feet() == Tarry.HOME, "and is there after loading")
	main.free()


## Missed evenings cost nothing, and nobody has to win anything from it.
func _test_other_ways() -> void:
	_path = _folder.get_current_dir().path_join("other.json")
	await _start({&"familiar_name": "Wick"})
	_evening_of(1)
	main.world.place_player(Tarry.RAILS + Vector2(300, 60))
	await _physics(60)
	_expect(tarry._company == 0.0, "from far away it is no company")
	main.world.place_player(Tarry.RAILS + Vector2(90, 60))
	await _physics(120)
	_expect(tarry._company > 1.0, "nearby it is")
	_expect(not main.battle.visible, "nobody battles it")
	main.world.place_player(Tarry.RAILS + Vector2(50, 0))
	await _physics(3)
	_expect(main.world.mark_place() == tarry._dog.mark_place(), "it has the mark")
	await _press()
	_expect(main.dialogue._message.text == Tarry.WAITING[0], "it waits, in the rain as well")
	await _talk()
	main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.NIGHT) + 5.0
	await _physics(10)
	_expect(tarry._rules.state == State.SLEEP and tarry._company == 0.0, "at night it sleeps on the coat")
	_expect(_ears.sounds.count("world/dog_sigh") == 1, "and is heard to lie down: %s" % [_ears.sounds])
	# Whoever has just talked answers again a moment later.
	await _physics(ceili(ExplorationWorld.TALKED_SECONDS * 60))
	await _press()
	_expect(main.dialogue._message.text == Tarry.ASLEEP[0], "with its nose to the west")
	await _talk()

	main.session.world_state.set_fact(Tarry.EVENINGS, 1)
	main.session.world_state.set_fact(Tarry.LAST_DAY, 1)
	_evening_of(6)
	main.world.place_player(Tarry.RAILS + Vector2(90, 60))
	await _physics(60)
	_expect(tarry._rules.state == State.WATCH and tarry._company > 0.0, "it knows the player after five days as well")

	_ears.forget()
	main.world.place_player(Tarry.RAILS + Vector2(50, 0))
	await _physics(3)
	await _press()
	_expect(main.dialogue._message.text == Tarry.KNOWS_YOU[0] and _ears.heard("world/dog_sniff"), "it smells at a hand, and one hears it: %s" % [_ears.sounds])
	await _talk()
	# On a dry day it has its nose under something at every stop of its round.
	main.session.clock.day = 1
	main.session.clock.seconds = 100.0
	main.world.place_player(Tarry.RAILS + Vector2(130, 0))
	await _physics(5)
	_ears.forget()
	var stops := 0
	var was_there: bool = tarry._rules.is_searching
	for step in 60 * 24:
		await physics_frame
		if tarry._rules.is_searching and not was_there:
			stops += 1
		was_there = tarry._rules.is_searching
	_expect(stops > 1 and _ears.sounds.count("world/dog_sniff") == stops, "once at each of %d stops: %s" % [stops, _ears.sounds])
	main.world.place_player(Vector2(900, 560))
	await _physics(5)
	_ears.forget()
	await _physics(60 * 12)
	_expect(not _ears.heard("world/dog_sniff"), "but not from the other end of the town: %s" % [_ears.sounds])
	_evening_of(6)
	main.world.place_player(Tarry.RAILS + Vector2(90, 60))
	await _physics(120)

	# On the third evening the player goes to bed without having led it anywhere.
	main.session.world_state.set_fact(Tarry.EVENINGS, 2)
	await _until(func() -> bool: return tarry._rules.is_along, 8.0)
	await _lead(Vector2(500, 560))
	_expect(_distance() < 200, "it is on its way")
	main.world.place_player(ClinicInside.at(ClinicInside.BED_REACH.get_center()))
	await _physics(5)
	main.session.rested.emit()
	await _physics(5)
	_expect(not tarry._rules.is_along and tarry._dog.feet() == Tarry.RAILS, "then it is back on its coat")
	_expect(tarry._evenings() == 2 and not tarry.is_friend_here(), "and nothing is lost")
	_evening_of(7)
	main.world.place_player(Tarry.RAILS + Vector2(200, 60))
	await _until(func() -> bool: return tarry._rules.is_along, 8.0)
	_expect(tarry._rules.is_along, "the next evening it gets up again")
	main.free()


func _evening_of(day: int) -> void:
	main.session.clock.day = day
	main.session.clock.seconds = WorldClock.start_of(WorldClock.Part.EVENING) + 5.0


## Walk there in a straight line, as fast as the player does.
func _lead(goal: Vector2) -> void:
	var player := main.world.player
	while player.position != goal and not main.dialogue.visible:
		player.position = player.position.move_toward(goal, player.movement_speed / 60.0)
		await physics_frame


## Until it stands beside the player, who looks at it.
func _at_heel() -> void:
	main.world.place_player(Vector2(640, 560))
	await _until(func() -> bool: return tarry._rules.is_along and _distance() < TarryBehavior.START_GAP, 12.0)
	await _physics(30)
	var way: Vector2 = tarry._dog.feet() - main.world.player.position
	main.world.player.face(("right" if way.x > 0 else "left") if absf(way.x) > absf(way.y) else ("down" if way.y > 0 else "up"))


func _talk() -> void:
	for press in 60:
		if main.world.player.input_enabled and not tarry._busy:
			return
		await _press()
		await _physics(3)


func _start(facts := {}) -> void:
	main = load("res://src/main/main.tscn").instantiate()
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, facts[fact])
	if not facts.is_empty():
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await _physics(5)
	_meet_main(main)


func _meet_main(scene: Main) -> void:
	main = scene
	tarry = main.world.get_node("Tarry")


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
