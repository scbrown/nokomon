extends SceneTree
## Plays the rival and the guardian in the main scene with a temporary save and
## nothing but keys: turned away, lost and won, with a restart after each.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Rival := preload("res://src/world/features/rival.gd")
const PATH := Vector2(964, 501)
## As far away as a player who has walked up to it in a hurry.
const HOLLOW := Vector2(2340, 513)
const SLUICE := Vector2(2721, 570)
const MOST_PRESSES := 600

var failures := 0
var _path: String
var _main: Main
## Every line and question that was shown since _press_on() began.
var _heard := ""
var _battled := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_encounter_test")
	_path = folder.get_current_dir().path_join("save.json")
	_test_data()
	await _test_rival()
	DirAccess.remove_absolute(_path)
	await _test_guardian()
	DirAccess.remove_absolute(_path)
	await _test_water_decided_first()
	DirAccess.remove_absolute(_path)
	await _test_full_match()
	await _test_again_in_every_order()
	await _test_again_missed_before()
	folder = null
	print("encounters: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_data() -> void:
	var rival := ContentCatalog.encounter(&"corin_vale")
	_expect(rival.kind == BattleState.Kind.RIVAL and rival.create_party().size() == 3, "the rival has three creatures")
	_expect(rival.create_party()[0] != rival.create_party()[0], "new ones for every battle")
	_expect(rival.create_party(5).size() == 3 and rival.create_party(6).size() == 4, "one more against a full party")
	var guardian := ContentCatalog.encounter(&"hollow_guardian")
	_expect(guardian.kind == BattleState.Kind.GUARDIAN and guardian.create_party().size() == 1, "the guardian is alone")
	var antlermoth := guardian.create_party()[0]
	_expect(antlermoth.definition.recruitment == null, "it cannot be recruited")

	# The change of manner: nothing but strikes above half HP, and at half it
	# waits, which the intent shows before it happens.
	var friend := CreatureInstance.new(ContentCatalog.creature(&"srmimilghel"), 30)
	var battle := BattleState.create([friend], [antlermoth], guardian.kind)
	antlermoth.current_hp = antlermoth.max_hp() / 2 + 1
	_expect(battle.enemy_intent() == OpponentChoice.STRIKE, "above half its HP it strikes")
	antlermoth.current_hp = antlermoth.max_hp() / 2
	_expect(battle.enemy_intent() == OpponentChoice.GUARD, "at half its HP it is seen to wait")
	var blow := _damage_in(battle.submit(BattleAction.use_move(&"settle_in")))
	_expect(blow == 0, "it deals nothing while it waits")
	var calm_blow := _damage_in(battle.submit(BattleAction.use_move(&"loam_shove")))
	friend.current_hp = friend.max_hp()
	battle = BattleState.create([friend], [antlermoth], guardian.kind)
	antlermoth.current_hp = antlermoth.max_hp() / 2
	battle.submit(BattleAction.use_move(&"loam_shove"))
	antlermoth.current_hp = antlermoth.max_hp() / 2
	var struck_blow := _damage_in(battle.submit(BattleAction.use_move(&"loam_shove")))
	_expect(struck_blow >= calm_blow * 2, "struck while it waits it hits much harder: %d, not %d" % [struck_blow, calm_blow])
	_expect(not battle.available_actions(0).any(func(action: BattleAction) -> bool:
		return action.kind == BattleAction.Kind.OFFER or action.kind == BattleAction.Kind.WITHDRAW
	), "no food and no leaving")


func _damage_in(events: Array[BattleEvent]) -> int:
	var total := 0
	for event in events:
		if event.kind == &"damage" and event.side == BattleState.PLAYER:
			total += event.data.amount
	return total


func _test_rival() -> void:
	await _start()
	var corin: Node2D = _feature("Rival")._corin
	# One creature: he only talks.
	await _meet(PATH)
	_expect(_heard.begins_with("Corin Vale, surveyor") and _heard.contains("Four or five") and not _battled, "he says who he is, and turns one creature away: " + _heard)
	await _meet(PATH)
	_expect(not _heard.contains("surveyor") and _heard.contains("Four or five"), "he says his name once: " + _heard)
	_expect((await _walk_right(PATH)) < corin.position.x, "he cannot be walked through")
	_expect((await _walk_right(PATH + Vector2(0, 60))) > corin.position.x + 40, "but around")
	# Two, one of them fainted.
	var friend := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5)
	_main.session.add_friend(friend)
	friend.current_hp = 0
	await _meet(PATH)
	_expect(_heard.contains("The doctor in town") and not _battled, "a fainted one does not count: " + _heard)

	# Fit but weak: he is honest at once, and "Not yet" is an answer.
	friend.current_hp = friend.max_hp()
	await _meet(PATH, false)
	_expect(not _heard.contains("mother") and _heard.contains("Take your time"), "his story can wait until it matters: " + _heard)
	_expect(_heard.contains("In your place I would wait") and _heard.contains("your choice"), "he would wait, but asks: " + _heard)
	_expect(_heard.contains("as strong as these") or _heard.contains("grow stronger"), "how many or how strong: " + _heard)
	_expect(not _battled, "no battle unless the player wants it")

	await _meet(PATH, false)
	_expect(_heard.contains("Back already") and not _heard.contains("back on their feet"), "no word of a battle that never was: " + _heard)

	# Lost: the clinic, nothing decided, and he can be challenged again.
	_make_weak()
	await _meet(PATH)
	_expect(_battled and _heard.contains("mother carries water"), "before the battle he says why: " + _heard)
	_expect_lost(&"rival_beaten")
	await _meet(PATH, false)
	_expect(_heard.contains("back on their feet"), "after a lost battle he asks how everyone is: " + _heard)
	_expect(not _heard.contains("mother"), "he does not tell his story twice")
	_main.free()
	await _start()
	_expect_lost(&"rival_beaten")
	_expect(_main.session.world_state.get_fact(&"corin_vale_lost_with", null) != null, "the defeat is remembered")
	# Six, strong but tired: one more comes along, and he sends them to the doctor.
	while _main.session.party.size() < GameSession.MAX_PARTY_SIZE:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"brackenewt"), 10))
	for creature in _main.session.party:
		creature.current_hp = 1
	await _meet(PATH, false)
	_expect(_heard.contains("Plumb comes along") and _heard.contains("his four creatures"), "one more against six: " + _heard)
	_expect(_heard.contains("see the doctor") and not _heard.contains("I would wait"), "tired is not weak: " + _heard)
	_main.session.party.resize(2)
	_main.session.heal_party()
	_expect(_feature("Rival")._corin.position == corin_place(false), "he still waits on the path")

	# Won.
	_make_strong()
	await _meet(PATH)
	_expect(_battled and _heard.contains("Lantern, Clinker, Datum"), "won, and he talks: " + _heard)
	_expect(not _heard.contains("In your place"), "he holds up nobody who is strong enough: " + _heard)
	_expect_won(&"rival_beaten")
	_expect(_main.session.party[0].experience > 0, "EXP for the battle")
	_expect((await _walk_right(PATH)) > 1100, "he has stepped off the path")
	_main.free()
	await _start()
	_expect_won(&"rival_beaten")
	_expect(_feature("Rival")._corin.position == corin_place(true), "he stands beside the path after a restart")
	await _meet(corin_place(true) + Vector2(0, 45))
	_expect(not _battled and _heard.contains("guardian"), "and only talks: " + _heard)
	_main.session.world_state.set_fact(&"guardian_calmed", true)
	await _meet(corin_place(true) + Vector2(0, 45))
	_expect(not _battled and _heard.contains("quiet in there"), "he has heard of the guardian: " + _heard)
	_main.free()


func corin_place(beaten: bool) -> Vector2:
	var script: Script = load("res://src/world/features/rival.gd")
	return script.ASIDE if beaten else script.ON_THE_PATH


func _test_guardian() -> void:
	var script: Script = load("res://src/world/features/guardian.gd")
	await _start()
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
	_expect((await _walk_right(HOLLOW)) < script.ON_WATCH.x, "it stands in the way")
	await _meet(HOLLOW, false)
	_expect(not _battled and _heard.contains("people once cut") and _heard.contains("three times as hard"), "its reason and its warning: " + _heard)
	_expect(_heard.contains("leans against your leg"), "the familiar would wait: " + _heard)

	_make_weak()
	await _meet(HOLLOW)
	_expect(_battled, "it battles")
	_expect_lost(&"guardian_calmed")
	_main.free()
	await _start()
	_expect_lost(&"guardian_calmed")
	_expect(_feature("Guardian")._antlermoth.position == script.ON_WATCH, "it still stands there")
	_expect((await _walk_right(Vector2(2500, 580))) < 2544, "the roots are closed")

	_make_strong()
	await _meet(HOLLOW)
	_expect(_battled and _heard.contains("steps aside"), "it is calm: " + _heard)
	_expect(not _heard.contains("leans against your leg"), "the familiar trusts a strong party: " + _heard)
	_expect_won(&"guardian_calmed")
	_expect_calm(script)
	_expect(_main.session.party.size() == 2 and _main.session.sanctuary.is_empty(), "it has not been recruited")
	_expect((await _walk_right(HOLLOW)) > 2640, "the way to the sluice is open")
	_main.free()
	await _start()
	_expect_won(&"guardian_calmed")
	_expect_calm(script)
	await _meet(script.ASIDE + Vector2(0, 60))
	_expect(not _battled and _heard.contains("lets you pass"), "it only watches: " + _heard)

	# The rival appears at the sluice, too far from his other place to be seen twice.
	var corin: Node2D = _feature("Rival")._corin
	_expect(SLUICE.x - corin.position.x > 1280, "nobody sees two of him")
	for goes_to: String in ["town", "pool"]:
		_main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
		await _watch_closing()
		await _meet(script.ASIDE + Vector2(0, 60))
		_expect(_heard.contains("listens to the water") and _heard.contains(goes_to), "it hears the water: " + _heard)
	_main.free()


## Someone who never met the rival can still decide about the water.
func _test_water_decided_first() -> void:
	await _start()
	_main.session.world_state.set_fact(WaterDecision.FACT, "town")
	_expect(_feature("Rival")._corin.position == corin_place(true), "he leaves the path at once")
	_main.session.save()
	_main.free()
	await _start()
	_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
	await _meet(corin_place(true) + Vector2(0, 45))
	_expect(not _battled and _heard.contains(WaterDecision.rival_lines("town")[0]), "nothing left to battle about: " + _heard)
	_main.free()


## After the three decisions: he asks for all against all, a loss costs the walk to the
## clinic, and a win is said in a line about the valley and a gift. He asks again on another
## day after "Not today" and after a loss, and at once when the game was closed before that.
func _test_full_match() -> void:
	await _start()
	var facts := _main.session.world_state
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	facts.set_fact(PathDecision.FACT, PathDecision.LANE)
	facts.set_fact(HollowDecision.FACT, HollowDecision.SLEEP)
	facts.set_fact(Rival.BEATEN_AGAIN, true)
	_main.session.save()
	_main.free()
	await _start()
	facts = _main.session.world_state
	var aside := corin_place(true) + Vector2(0, 45)
	# Fewer than his fewest: he still asks, and says how many against how many.
	for species: StringName in [&"mossling", &"brackenewt"]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 3))
	await _meet(aside, false)
	_expect(_heard.contains(FullMatch.BACK) and _heard.contains("A full match, Corin's four against your three?"), "four against three, said before the yes: " + _heard)
	_expect(_heard.contains(FullMatch.NOT_TODAY[0]) and not _battled, "not today is an answer: " + _heard)
	await _meet(aside, false)
	_expect(_heard.contains(FullMatch.TODAY[0]) and not _heard.contains("A full match") and not _battled, "and he does not ask again on that day: " + _heard)
	_main.session.clock.day += 1
	for species: StringName in [&"cindervole", &"gloamoth"]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 3))
	_main.session.save()
	# Closed while the question is open, even with a save in that moment: asked again at once.
	await _meet(aside, false, func() -> bool: return _main.dialogue._message.text.begins_with("A full match"))
	_expect(_heard.contains("Lantern, Datum, Offset, Clinker and Plumb") and _heard.contains("Corin's five against your five"), "on another day, five against five: " + _heard)
	_main.session.save()
	_main.free()
	await _start()
	await _meet(aside, false)
	_expect(_heard.contains("A full match") and not _heard.contains(FullMatch.TODAY[0]), "closed at the question, he asks again at once: " + _heard)
	_main.session.clock.day += 1
	_main.session.save()
	# Closed in the middle of the match: asked again at once.
	await _meet(aside, true, func() -> bool: return _main.battle.visible and _main.battle.state != null)
	_expect(_battled, "the match begins: " + _heard)
	_main.session.save()
	_main.free()
	await _start()
	await _meet(aside)
	_expect(_battled and not _heard.contains(FullMatch.TODAY[0]), "closed in the match, he asks again at once, and battles: " + _heard)
	_expect_lost(FullMatch.WON)
	_expect(_main.session.inventory.find_entry(FullMatch.GIFT) == null, "no gift for a loss")
	await _meet(aside, false)
	_expect(not _battled and _heard.contains(FullMatch.TODAY[0]), "after a loss, not again on that day: " + _heard)
	# The loss and the day are in the same save.
	_main.free()
	await _start()
	await _meet(aside, false)
	_expect(not _battled and _heard.contains(FullMatch.TODAY[0]), "nor after a restart on that day: " + _heard)
	_main.session.clock.day += 1
	while _main.session.party.size() < GameSession.MAX_PARTY_SIZE:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"frazel"), 3))
	# He comes at the level of the party on the whole, so one very strong friend wins it.
	_main.session.party[0] = CreatureInstance.new(ContentCatalog.creature(&"antlermoth"), 100)
	await _meet(aside)
	_expect(_battled and _heard.contains("Corin's six against your six"), "on the next day, six against six: " + _heard)
	_expect(_heard.contains(FullMatch.valley_line(facts)) and _heard.contains(FullMatch.GIVES), "he says what both did to the valley, and gives something: " + _heard)
	_expect_won(FullMatch.WON)
	_expect(_main.session.inventory.find_entry(FullMatch.GIFT) != null, "the spectacles are in the satchel")
	_main.free()
	await _start()
	_expect_won(FullMatch.WON)
	_main.session.clock.day += 1
	await _meet(aside, false)
	_expect(not _battled and _heard.contains(FullMatch.WON_LINES[0]), "once won, he only talks: " + _heard)
	_main.free()
	await _test_day_noted_before()


## A save in which the day was noted when he asked, before the player had answered: on that
## day he says tomorrow, on the next he asks.
func _test_day_noted_before() -> void:
	DirAccess.remove_absolute(_path)
	await _start()
	var facts := _main.session.world_state
	facts.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	facts.set_fact(PathDecision.FACT, PathDecision.THROUGH)
	facts.set_fact(HollowDecision.FACT, HollowDecision.LEFT)
	facts.set_fact(Rival.BEATEN_AGAIN, true)
	for species: StringName in [&"mossling", &"brackenewt", &"cindervole"]:
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(species), 3))
	facts.set_fact(FullMatch.ASKED_DAY, _main.session.clock.day)
	_main.session.save()
	_main.free()
	await _start()
	var aside := corin_place(true) + Vector2(0, 45)
	await _meet(aside, false)
	_expect(_heard.contains(FullMatch.TODAY[0]) and not _heard.contains("A full match"), "an old save with the day noted: tomorrow: " + _heard)
	_main.session.clock.day += 1
	await _meet(aside, false)
	_expect(_heard.contains("A full match, Corin's four against your four?"), "and on the next day he asks: " + _heard)
	_main.free()


## In whichever order the three are decided: once the old path is, he asks for one more
## battle, and after it, in another talk, for the full match.
func _test_again_in_every_order() -> void:
	var water := [WaterDecision.FACT, WaterDecision.TOWN]
	var path := [PathDecision.FACT, PathDecision.AROUND]
	var hollow := [HollowDecision.FACT, HollowDecision.LIGHT]
	for order: Array in [
		[water, path, hollow], [water, hollow, path], [path, water, hollow],
		[path, hollow, water], [hollow, water, path], [hollow, path, water],
	]:
		var way := ", ".join(order.map(func(decision: Array) -> String: return decision[0]))
		DirAccess.remove_absolute(_path)
		await _start()
		var facts := _main.session.world_state
		facts.set_fact(Rival.BEATEN, true)
		_main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5))
		_make_strong()
		var aside := corin_place(true) + Vector2(0, 45)
		for decision: Array in order:
			facts.set_fact(decision[0], decision[1])
			if decision == water:
				await _watch_closing()
			if decision != order[-1]:
				await _meet(aside, false)
				_expect(_heard.contains(Rival.QUESTION_AGAIN) == (PathDecision.made(facts) != PathDecision.UNDECIDED), "%s: once more as soon as the old path is decided: %s" % [way, _heard])
				_expect(not _heard.contains("A full match"), "%s: the full match waits for all three: %s" % [way, _heard])
		await _meet(aside)
		_expect(_battled and _heard.contains(Rival.QUESTION_AGAIN) and _heard.contains(Rival.WON_AGAIN[0]), "%s: all are decided, and he still asks once more: %s" % [way, _heard])
		_expect(not _heard.contains("A full match"), "%s: never both battles in one talk: %s" % [way, _heard])
		_expect_won(Rival.BEATEN_AGAIN)
		await _meet(aside, false)
		_expect(_heard.contains("A full match") and not _heard.contains(Rival.QUESTION_AGAIN), "%s: and after it for the full match: %s" % [way, _heard])
		_main.free()


## A save in which all three are decided and he was never beaten once more: he asks for that
## first. Whoever does not want it, or loses it, still gets to the full match.
func _test_again_missed_before() -> void:
	DirAccess.remove_absolute(_path)
	await _start()
	var facts := _main.session.world_state
	facts.set_fact(WaterDecision.FACT, WaterDecision.POOL)
	facts.set_fact(PathDecision.FACT, PathDecision.THROUGH)
	facts.set_fact(HollowDecision.FACT, HollowDecision.LEFT)
	_main.session.save()
	_main.free()
	await _start()
	facts = _main.session.world_state
	var aside := corin_place(true) + Vector2(0, 45)
	await _meet(aside)
	_expect(not _battled and _heard.contains("not against one alone") and not _heard.contains("hardly stand"), "a healthy one alone is not tired: " + _heard)
	var friend := CreatureInstance.new(ContentCatalog.creature(&"mossling"), 5)
	_main.session.add_friend(friend)
	friend.current_hp = 0
	await _meet(aside)
	_expect(not _battled and _heard.contains("The doctor in town"), "but one of two is: " + _heard)
	_main.session.heal_party()

	await _meet(aside, false)
	var again := _heard.find(Rival.QUESTION_AGAIN)
	_expect(again >= 0 and _heard.find("A full match") > again and not _battled, "first once more, then all against all: " + _heard)
	await _meet(aside, false)
	_expect(_heard.contains(Rival.QUESTION_AGAIN) and _heard.contains(FullMatch.TODAY[0]) and not _heard.contains("A full match"), "the full match once in a day, the other always: " + _heard)

	_main.session.clock.day += 1
	_make_weak()
	await _meet(aside)
	_expect(_battled and not _heard.contains("A full match"), "lost, and that is all for this talk: " + _heard)
	_expect_lost(Rival.BEATEN_AGAIN)
	await _meet(aside, false)
	_expect(_heard.contains(Rival.QUESTION_AGAIN) and _heard.contains("A full match"), "after a loss both can still be had: " + _heard)

	# Even the full match may have been won already.
	facts.set_fact(FullMatch.WON, true)
	_main.session.save()
	_main.free()
	await _start()
	_make_strong()
	await _meet(aside)
	_expect(_battled and _heard.contains(Rival.WON_AGAIN[0]), "a save in which it was missed gets it back: " + _heard)
	_expect_won(Rival.BEATEN_AGAIN)
	await _meet(aside)
	_expect(not _battled and _heard.contains(FullMatch.WON_LINES[0]), "with both won he only talks: " + _heard)
	_main.free()


func _expect_lost(fact: StringName) -> void:
	_expect(not _main.session.world_state.get_fact(fact), "%s is not set after a loss" % fact)
	# Beside a bed, or in front of the door after a restart.
	var places: Array[Vector2] = [ClinicInside.at(ClinicInside.BEDSIDE), ExplorationWorld.CLINIC_DOOR]
	_expect(places.has(_main.world.player.position), "the player wakes at the clinic")
	_expect(not _main.session.needs_care(), "and everyone is healed")
	_expect(_main.world.player.input_enabled and _main.get_node("Interface/Hud").visible, "and may walk")


func _expect_won(fact: StringName) -> void:
	_expect(_main.session.world_state.get_fact(fact) == true, "%s is set" % fact)
	_expect(SaveStore.new(_path).load_save().world.get_fact(fact) == true, "%s is saved" % fact)
	_expect(_main.world.player.input_enabled and _main.get_node("Interface/Hud").visible, "the player may walk")


func _expect_calm(script: Script) -> void:
	var antlermoth: Sprite2D = _feature("Guardian")._antlermoth
	_expect(antlermoth.position == script.ASIDE and antlermoth.visible, "it has stepped aside and is still there")
	_expect(antlermoth.texture.resource_path.ends_with("calmed.png"), "with calm eyes")


func _make_weak() -> void:
	for creature in _main.session.party:
		creature.current_hp = 1


func _make_strong() -> void:
	for index in _main.session.party.size():
		var old := _main.session.party[index]
		_main.session.party[index] = CreatureInstance.new(old.definition, 40)


## Talk to whoever is near `place`, and go on until it is over. In the battle
## the first command is pressed each time.
## `until`: stop there, as somebody who closes the game, once it is true.
func _meet(place: Vector2, accept := true, until := Callable()) -> void:
	_main.world.place_player(place)
	await _physics(2)
	_heard = ""
	_battled = false
	await _press(KEY_F)
	_expect(_main.dialogue.visible, "somebody answers at %s" % place)
	for press in MOST_PRESSES:
		if not _is_occupied():
			return
		_battled = _battled or _main.battle.visible
		if _main.dialogue.visible:
			_heard += _main.dialogue._message.text + " "
		if until.is_valid() and until.call():
			return
		if _main.dialogue.visible:
			var asks_to_battle := _main.dialogue._message.text.begins_with("A full match") or _main.dialogue._message.text in [Rival.QUESTION_AGAIN, "Battle Corin and his three creatures?", "Battle Corin and his four creatures?", "It will not let you pass. What do you do?"]
			if asks_to_battle and accept:
				await _press(KEY_S)
		await _press(KEY_ENTER)
		await _physics(8)
	_expect(false, "the meeting at %s ends" % place)


## The closing scene has its own test.
func _watch_closing() -> void:
	await _physics(2)
	for press in MOST_PRESSES:
		if _main.world.player.input_enabled:
			return
		if _main.dialogue.visible:
			await _press(KEY_F)
		await _physics(8)
	_expect(false, "the closing scene ends")


func _is_occupied() -> bool:
	return (
		_main.dialogue.visible or _main.battle.visible or _main.progress.visible
		or _feature("Rival")._busy or _feature("Guardian")._busy
	)


## Where the player gets to within two seconds.
func _walk_right(from: Vector2) -> float:
	_main.world.place_player(from)
	Input.action_press("move_right")
	await _physics(120)
	Input.action_release("move_right")
	await _physics(2)
	return _main.world.player.position.x


func _feature(feature_name: String) -> Node:
	return _main.world.get_node(feature_name)


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_path)
	# No opening scene, and light enough to walk into the Hollow.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	root.add_child(_main)
	await _settle()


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
