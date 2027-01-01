extends SceneTree
## Plays the main scene with a temporary save and a scripted player: Mossling
## comes over, Cindervole runs or stays, Gloamoth stalks and charges. Then what
## becomes of them after an encounter, and where they never go.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const State := CreatureBehavior.State

var failures := 0
var main: Main
var wild: WildCreatures
## Set to false where a test moves creatures out of their homes.
var _homes_count := true
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_wild_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _start()
	_test_places()
	await _test_flee()
	await _test_stand_still()
	await _test_charge()
	await _test_watching_from_the_ferns()
	await _test_safe_ground()
	main.free()
	await _start()
	await _test_approach_and_befriend()
	main.free()
	await _start()
	await _test_levels_and_successors()
	main.free()
	await _start()
	_test_after_restart()
	main.free()
	_path = _folder.get_current_dir().path_join("guide.json")
	await _start()
	await _test_next_friend()
	main.free()
	_folder = null
	print("wild creatures: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Homes lie outside the settlement, its buildings, the Hollow and the pool.
func _test_places() -> void:
	for thing in SceneryLayout.TOWN:
		if thing[0].begins_with("house_") or thing[0] == "clinic":
			var right := WorldScenery.base_of(thing[0], Vector2(thing[1], thing[2])).end.x
			_expect(right <= ExplorationWorld.SETTLEMENT_RIGHT, "the %s is on settlement ground" % thing[0])
	for creature in wild.creatures:
		var home := creature.spawn.home
		if not creature.spawn.roams:
			# The icehouse, the slag heap and the rails give their creatures rules of their own.
			var rules := creature.behavior_rules
			_expect(rules == null or rules is ColdBehavior or rules is SlowDrinkerBehavior or rules is TarryBehavior, "%s is left to its feature" % creature.name)
			continue
		_expect(home.has_point(creature.feet()), "%s starts at home" % creature.name)
		for x in range(int(home.position.x), int(home.end.x) + 1, 10):
			for y in range(int(home.position.y), int(home.end.y) + 1, 10):
				var point := Vector2(x, y)
				if main.world._is_closed_to_creatures(point) or x >= ExplorationWorld.HOLLOW_X:
					_expect(false, "%s may not live at %s" % [creature.name, point])
					return


func _test_flee() -> void:
	var vole := _creature("Cindervole")
	main.world.place_player(vole.feet() - Vector2(290, 0))
	await _physics(2)
	_expect(vole.behavior_rules.state == State.WATCH, "Cindervole watches: %d" % vole.behavior_rules.state)
	_expect(vole._sign._state == State.WATCH, "and shows it")
	var start := vole.feet()
	Input.action_press("move_right")
	await _until(func() -> bool: return vole.behavior_rules.state == State.FLEE, 2.0, "it runs")
	await _physics(20)
	_expect(vole.feet().distance_to(start) > 60, "quickly: %s" % vole.feet())
	await _until(func() -> bool: return vole.is_away, 2.0, "out of sight")
	Input.action_release("move_right")
	_expect(not vole.visible, "it is hidden")
	main.world.place_player(vole.feet())
	await _press(KEY_F)
	_expect(not main.battle.visible, "nobody meets a hidden creature")

	# It returns, but not while the player waits at its place.
	main.world.place_player(vole.spawn.position)
	await _seconds(WildCreatures.HIDE_SECONDS + 0.5)
	_expect(vole.is_away, "not while the player is there")
	main.world.place_player(vole.spawn.position - Vector2(330, 0))
	await _physics(2)
	_expect(not vole.is_away and vole.visible, "it returns later")


func _test_stand_still() -> void:
	var vole := _creature("Cindervole")
	main.world.place_player(vole.feet() - Vector2(290, 0))
	await _physics(2)
	Input.action_press("move_right")
	await _until(func() -> bool: return _distance(vole) < 220, 2.0, "the player comes nearer")
	Input.action_release("move_right")
	await _until(func() -> bool: return vole.behavior_rules.state == State.SETTLED, 1.5, "it stays for a player who stands still")
	var place := vole.feet()
	Input.action_press("move_right")
	await _until(func() -> bool: return _distance(vole) < 70, 2.0, "the player walks up to it")
	Input.action_release("move_right")
	await _physics(2)
	_expect(vole.feet() == place, "and it does not run")
	await _press(KEY_F)
	_expect(main.battle.visible and main.battle.state.active(1).definition.id == &"cindervole", "they meet")
	await _withdraw()
	_expect(vole.is_away and vole.away_seconds <= WildCreatures.HIDE_SECONDS, "a creature that was left goes out of sight for a moment")
	vole.away_seconds = 0.5
	main.world.place_player(Vector2(1000, 500))
	await _seconds(1.0)
	_expect(not vole.is_away and vole.visible and vole.self_modulate.a == 1.0, "and is seen again")
	_expect(vole.is_tired() and vole.behavior_rules.state == State.REST and vole._sign._state == State.REST, "but it rests")
	_expect(vole.behavior_rules.tired_seconds > 30, "for a while: %d" % vole.behavior_rules.tired_seconds)
	main.world.place_player(vole.feet() - Vector2(50, 0))
	await _seconds(1.5)
	_expect(vole.behavior_rules.state == State.REST, "also when somebody comes")
	await _press(KEY_F)
	_expect(main.dialogue.visible and not main.battle.visible, "nobody battles it now")
	await _press(KEY_F)
	vole.behavior_rules.tired_seconds = 0.1
	await _seconds(0.3)
	_expect(vole.can_battle() and vole.behavior_rules.state != State.REST, "then it is as before")
	main.world.place_player(Vector2(1000, 500))


func _test_charge() -> void:
	var moth := _creature("Gloamoth")
	main.world.place_player(moth.feet() + Vector2(-160, 60))
	wild._safe_seconds = 0.0
	await _physics(2)
	_expect(moth.behavior_rules.state == State.STALK, "Gloamoth stalks")
	await _seconds(0.5)
	_expect(moth.self_modulate.a < 0.5, "hard to see: %f" % moth.self_modulate.a)

	# Nothing moves behind a menu or a dialogue.
	await _press(KEY_TAB)
	await _expect_rest("the satchel is open")
	await _press(KEY_TAB)
	main.dialogue.say("Doctor", ["Mind the moth."])
	await _expect_rest("someone talks")
	await _press(KEY_F)

	await _until(func() -> bool: return moth.behavior_rules.state == State.WARN, 4.0, "it warns")
	_expect(moth._sign._state == State.WARN, "with a sign")
	var warned := 0
	while moth.behavior_rules.state == State.WARN and warned < 600:
		await physics_frame
		warned += 1
	_expect(warned >= 60, "for %d steps, sixty are a second" % warned)
	_expect(moth.behavior_rules.state == State.CHARGE, "it charges")
	_expect(not main.battle.visible, "the player still has a chance")
	await _until(func() -> bool: return main.battle.visible, 2.0, "reaching the player starts the encounter")
	_expect(main.battle.state.active(1).definition.id == &"gloamoth", "with Gloamoth")
	await _withdraw()

	# Back at once, it leaves the player in peace for a while.
	_expect(moth.is_away, "it is gone")
	moth._tired_seconds = 0.0
	moth.come_back()
	await _seconds(WildCreatures.SAFE_SECONDS - 1.0)
	_expect(moth.behavior_rules.state == State.WANDER, "safe after an encounter")
	await _seconds(1.5)
	_expect(moth.behavior_rules.state != State.WANDER, "but not forever")

	# A creature of a world feature counts, too.
	main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mirewarden"), 4)], BattleState.Kind.WILD)
	await _withdraw()
	_expect(wild._safe_seconds > WildCreatures.SAFE_SECONDS - 1.0, "safe after any encounter")
	_expect(not moth.is_away, "only the creature that was met leaves")
	main.world.place_player(Vector2(1000, 500))


## Gloamoth is watched from the ferns for a while, so it must not hunt there.
func _test_watching_from_the_ferns() -> void:
	var moth := _creature("Gloamoth")
	var familiar = main.world.get_children().filter(func(node: Node) -> bool: return node.get("FERNS") != null)[0]
	var ferns: Rect2 = familiar.FERNS
	_expect(not moth.spawn.home.intersects(ferns.grow_individual(familiar.STEP, familiar.STEP, familiar.STEP, 0.0)), "Gloamoth does not live in the ferns, nor a step from them")
	moth.behavior_rules.reset()
	wild._safe_seconds = 0.0
	main.world.place_player(Vector2(ferns.get_center().x, ferns.position.y + 9))
	await _seconds(6.0)
	_expect(moth.behavior_rules.state == State.WANDER, "no hunt in the ferns")
	_expect(not main.battle.visible, "and no battle")
	_expect(main.session.world_state.get_fact(&"adaptation_glow") == true, "so the lesson can be finished")


## Even a Gloamoth whose home is everywhere keeps off the safe ground.
func _test_safe_ground() -> void:
	var moth := _creature("Gloamoth")
	_homes_count = false
	moth.behavior_rules.home = Rect2(Vector2.ZERO, ExplorationWorld.WORLD_SIZE)
	# In town; and beside it, but near the clinic.
	for place: Vector2 in [Vector2(840, 300), Vector2(950, 800)]:
		moth.position = place + Vector2(150, 0)
		moth.behavior_rules.reset()
		main.world.place_player(place)
		await _seconds(3.0)
		_expect(moth.behavior_rules.state == State.WANDER, "no hunt at %s" % place)
	var from := Vector2(900, 300)
	_expect(main.world.limit_creature_step(from, Vector2(800, 300), moth.behavior_rules.home) == from, "no step into town")
	from = Vector2(1040, 800)
	_expect(main.world.limit_creature_step(from, Vector2(1000, 800), moth.behavior_rules.home) == from, "no step towards the clinic")
	_homes_count = true


func _test_approach_and_befriend() -> void:
	var mossling := _creature("Mossling")
	var late := _creature("MosslingLate")
	_expect(late.is_away and not late.visible, "the second Mossling is not here yet")
	main.world.place_player(Vector2(1090, 600))
	await _physics(2)
	_expect(mossling.behavior_rules.state == State.NOTICE, "Mossling notices the player")
	await _until(func() -> bool: return mossling.behavior_rules.state == State.APPROACH, 1.0, "it comes over")
	await _physics(10)
	_expect(not mossling._faces_right, "looking where it goes")
	await _until(func() -> bool: return mossling.behavior_rules.state == State.WAIT, 4.0, "it waits near the player")
	_expect(_distance(mossling) < 70, "within reach: %d" % _distance(mossling))
	await _press(KEY_F)
	# It could be fed right here, see tests/test_hand_feeding.gd.
	_expect(main.dialogue.visible and not main.battle.visible, "they meet")
	await _seconds(HeldKeys.SETTLE_SECONDS)
	await _press(KEY_S)
	await _press(KEY_F)
	_expect(main.battle.visible, "and battle, because the player wants it")
	await _choose("Offer Food")
	await main.battle.hidden
	await _settle()
	_expect(main.session.party.size() == 2, "Mossling joins")
	_expect(main.progress.visible, "the battle is summed up")
	_expect(SaveStore.new(_path).load_save().world.get_fact(&"befriended_mossling") == true, "its leaving is saved with the new friend")
	await _finish_join()
	_expect(mossling.is_away, "and Mossling has left its place")
	main.world.place_player(Vector2(1500, 480))
	mossling.away_seconds = 0.1
	await _seconds(0.5)
	_expect(mossling.is_away, "it does not come back")
	_expect(late.is_away, "nor does another one at once")
	late.away_seconds = 0.1
	await _seconds(0.5)
	_expect(not late.is_away and late.visible, "later another Mossling moves in")


func _test_after_restart() -> void:
	_expect(_creature("Mossling").is_away, "after a restart the friend is still gone")
	_expect(not _creature("MosslingLate").is_away, "and the other one is here")
	_expect(not _creature("Gloamoth").is_away, "as is everyone else")


## Each place has its levels. The next one is stronger only after a victory, and
## up to a limit.
func _test_levels_and_successors() -> void:
	var vole := _creature("Cindervole")
	_same_level(vole, vole.spawn.lowest_level, "the first one")
	main.world.start_encounter(vole)
	_expect(main.battle.state.active(1).level == vole.spawn.lowest_level, "it battles at this level")
	await _withdraw()
	_same_level(vole, vole.spawn.lowest_level, "after withdrawing")
	for victory in 4:
		main.world.start_encounter(vole)
		main.battle.state.active(1).current_hp = 1
		main.battle.state.active(0).current_hp = main.battle.state.active(0).max_hp()
		while main.battle.visible:
			if main.battle.menu.get_child_count() > 0:
				main.battle._chosen.emit(main.battle.state.available_actions(0)[0])
			await process_frame
		while main.progress.visible or main.dialogue.visible:
			# A choice after a battle takes a key only after a pause, see HeldKeys.
			if main.dialogue._options.get_child_count() > 0:
				await _seconds(HeldKeys.SETTLE_SECONDS + 0.05)
			await _press(KEY_F)
		await _settle()
		_same_level(vole, mini(vole.spawn.lowest_level + victory + 1, vole.spawn.highest_level), "after victory %d" % victory)

	# The later one of a place never stays the last.
	main.session.world_state.set_fact(vole.spawn.fact(), true)
	var late := _creature("CindervoleLate")
	main.session.world_state.set_fact(late.spawn.fact(), true)
	main.session.saving.disconnect(wild._note_friendship)
	wild.use_session(main.session)
	_expect(vole.is_away and not late.is_away, "another one moves in though both were befriended")
	_expect(late.level > vole.spawn.lowest_level, "a stronger one")


func _same_level(creature: VisibleCreature, level: int, moment: String) -> void:
	_expect(creature.level == level, "%s has level %d, not %d, %s" % [creature.name, level, creature.level, moment])


## A loss to the visitor in the rain must not put the clearing's friend on hold.
func _test_next_friend() -> void:
	seed(39)
	var session := main.session
	session.party.clear()
	for species: StringName in [&"mossling", &"cindervole", &"brackenewt", &"gloamoth"]:
		session.party.append(CreatureInstance.new(ContentCatalog.creature(species), 3))
		if species != &"brackenewt":
			session.world_state.set_fact(ContentCatalog.spawn(species).fact(), true)
	session.world_state.set_fact(&"brackenewt_joined", true)
	session.world_state.set_fact(&"adaptation_glow", true)
	# At dusk and in rain the farm creatures leave home for bed or shelter.
	_homes_count = false
	session.clock.day = 1
	session.clock.seconds = 450
	session.clock.turned.emit()
	wild.set_physics_process(false)
	wild._physics_process(1.0)
	var visitor := _creature("MossbarrowRain")
	var friend := _creature("Srmimilghel")
	_expect(visitor.can_battle() and friend.can_battle(), "both are here in the rain")
	_expect(StoryGuide.next_friend(session.world_state) == friend.spawn, "the clearing is next")
	session.world_state.set_fact(&"befriended_cindervole", false)
	main.pause.open()
	_expect(main.pause._hint.text.contains("Cindervole west of the pool"), "the name follows the selected spawn")
	main.pause._resume()
	session.world_state.set_fact(&"befriended_cindervole", true)
	_expect_hint(false, "before either battle")
	friend.leave(WildCreatures.HIDE_SECONDS)
	_expect_hint(false, "out of sight, but not tired")
	friend.leave(WildCreatures.HIDE_SECONDS, 1.0)
	_expect_hint(true, "out of sight after a battle")
	friend.come_back()
	_expect_hint(true, "back, but tired")
	friend.behavior_rules.tired_seconds = 0.0
	_expect_hint(false, "no longer tired")
	visitor.level = 9
	var biscuits := session.inventory.find_entry(&"moss_biscuit")
	biscuits.quantity = 6
	for creature in [visitor, friend]:
		main.world.place_player(creature.feet())
		# Leave just enough fighters to lose after two refusals or one attack.
		for index in session.party.size():
			session.party[index].current_hp = 1 if index == 0 or (creature == visitor and index == 1) else 0
		creature.start_encounter()
		if creature == visitor:
			main.battle.state.active(1).current_hp = 34
			for left in [5, 4]:
				await _until(func() -> bool: return main.battle.menu.get_child_count() > 0, 15, "another turn")
				if main.battle.state.needs_replacement():
					main.battle._chosen.emit(BattleAction.switch_to(1))
				await _choose("Offer Food")
				await _until(func() -> bool: return main.battle._sign.text.contains("GO ON"), 5, "refusal")
				_expect(biscuits.quantity == left, "a refusal leaves %d biscuits" % left)
				await _press(KEY_F)
		while main.battle.visible:
			if main.battle.menu.get_child_count() > 0:
				main.battle._chosen.emit(main.battle.state.available_actions(0)[0])
			await process_frame
		while main.dialogue.visible:
			await _press(KEY_F)
		_expect(not session.needs_care() and main.world.is_safe_ground(main.world.player.position), "healed at the clinic")
		_expect(creature.is_tired(), "the loser wakes far enough away for the wild creature to return")
		_expect_hint(creature == friend, "clinic after meeting " + creature.name)
		main.world.place_player(creature.feet())
		_expect_hint(creature == friend, "return to " + creature.name)
		main.pause.open()
		wild._physics_process(60.0)
		main.pause._resume()
		_expect(creature.behavior_rules.tired_seconds == 54.0, "Pause freezes rest")
		# Small, exactly representable steps to reach the two sides of the boundary.
		for tick in 53 * 64:
			wild._physics_process(1.0 / 64)
		_expect(not creature.can_battle(), "still resting at 53 seconds")
		_expect_hint(creature == friend, "53 seconds after " + creature.name)
		for tick in 64:
			wild._physics_process(1.0 / 64)
		_expect(creature.can_battle(), "ready at 54 seconds")
		_expect_hint(false, "54 seconds after " + creature.name)
	main.world.meet(friend)
	main.battle.state.active(1).current_hp = 1
	await _choose("Offer Food")
	await main.battle.hidden
	await _settle()
	_expect(session.party.size() == 5 and session.party.back().definition.id == friend.spawn.creature, "the fifth friend joins")
	_expect(main.progress.visible and biscuits.quantity == 3, "one biscuit wins a friend and the party earns EXP")
	await _finish_join()
	_expect(session.world_state.get_fact(friend.spawn.fact()), "back with five friends")
	main.pause.open()
	_expect(main.pause._hint.text == StoryGuide.LINES[StoryGuide.PRACTICE], "now practice")
	main.pause._resume()
	_homes_count = true


func _finish_join() -> void:
	for press in 20:
		if main.world.player.input_enabled:
			break
		# F goes on, ENTER accepts the name of the new friend or a choice, after a pause.
		if main.dialogue.visible:
			await _seconds(HeldKeys.SETTLE_SECONDS + 0.05)
		await _press(KEY_ENTER if main.dialogue.visible else KEY_F)
	_expect(main.world.player.input_enabled, "the player may walk again")


## All who are asked for the goal say the same: the pause menu, the line at the top, the
## satchel and the journal.
func _expect_hint(resting: bool, where: String) -> void:
	main.pause.open()
	var hint := main.pause._hint.text
	main.pause._resume()
	_expect(hint.contains("Srmimilghel") and not hint.contains("Mossbarrow"), "%s names the right friend: %s" % [where, hint])
	if resting:
		_expect(hint.contains("Practice") and hint.contains("rests") and not hint.contains("treat"), "%s suggests practice: %s" % [where, hint])
	else:
		_expect(hint.contains("Tire") and hint.contains("in the clearing") and hint.contains("offer it a treat"), "%s explains how to make a friend: %s" % [where, hint])
	var notice := main.notice
	notice.text = ""
	notice._hint = ""
	notice._process(0.0)
	_expect(notice.text == hint, "%s, the line at the top says '%s', not '%s'" % [where, hint, notice.text])
	main._open_inventory()
	var status := main.inventory._status_label.text
	main._close_inventory()
	_expect(status == hint, "%s, the satchel says '%s', not '%s'" % [where, hint, status])
	var asking := Asking.new(main.journal.session)
	asking.standing_at = main.world.player.position
	var answer := asking.answer("Where do I go next?").hint
	_expect(answer == hint, "%s, the journal says '%s', not '%s'" % [where, hint, answer])


func _expect_rest(reason: String) -> void:
	var moth := _creature("Gloamoth")
	var places := wild.creatures.map(func(creature: VisibleCreature) -> Vector2: return creature.feet())
	var seconds := moth.behavior_rules.seconds
	await _seconds(4.0)
	_expect(places == wild.creatures.map(func(creature: VisibleCreature) -> Vector2: return creature.feet()), "nobody moves while %s" % reason)
	_expect(moth.behavior_rules.seconds - seconds < 0.1, "nor plans to while %s" % reason)


## Press a command of the battle as soon as it is there.
func _choose(command: String) -> void:
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node(command) as Button).pressed.emit()


func _withdraw() -> void:
	await _choose("Withdraw")
	await main.battle.hidden
	await _settle()


func _start() -> void:
	main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# No opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	await _settle()
	wild = main.world._wild


func _creature(node_name: String) -> VisibleCreature:
	return wild.get_node(node_name)


func _distance(creature: VisibleCreature) -> float:
	return creature.feet().distance_to(main.world.player.position)


func _until(done: Callable, seconds: float, label: String) -> void:
	for tick in ceili(seconds * 60):
		if done.call():
			return
		await _physics(1)
	_expect(done.call(), label)


func _seconds(seconds: float) -> void:
	await _physics(ceili(seconds * 60))


## Wherever the player goes, nobody leaves home.
func _physics(ticks: int) -> void:
	for tick in ticks:
		await physics_frame
		for creature in wild.creatures:
			var rules := creature.behavior_rules
			if _homes_count and rules != null and not creature.is_away and not rules.home.grow(0.01).has_point(creature.feet()):
				_expect(false, "%s left its home for %s" % [creature.name, creature.feet()])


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
