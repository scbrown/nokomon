extends SceneTree
## Closes the game in the middle of things and starts it again with the same
## temporary save. What the player has done must still be there.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_closing_game_test")
	_path = folder.get_current_dir().path_join("save.json")
	await _test_after_the_last_blow(&"corin_vale", &"rival_beaten", "Rival")
	await _test_after_the_last_blow(&"hollow_guardian", &"guardian_calmed", "Guardian")
	await _test_in_a_battle()
	await _test_between_winning_a_friend_and_naming()
	await _test_in_the_closing_scene()
	await _test_on_a_walk()
	folder = null
	print("closing the game: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The EXP is saved as soon as the battle is won, and so is what was won.
func _test_after_the_last_blow(encounter_id: StringName, fact: StringName, feature: String) -> void:
	var main := await _start()
	var level := main.session.party[0].level
	var encounter := ContentCatalog.encounter(encounter_id)
	var opponents := encounter.create_party()
	for opponent in opponents:
		opponent.current_hp = 1
	main.world.battle(opponents, encounter.kind)
	while not main.progress.visible:
		await _press(KEY_F)
	_expect(main.battle.state.result() == &"won", "%s: the battle is won" % feature)
	main = await _start_again(main)
	_expect(main.session.party[0].level > level, "%s: the EXP is kept" % feature)
	_expect(main.session.world_state.get_fact(fact), "%s: so is the victory" % feature)
	main.free()
	_forget()


func _test_in_a_battle() -> void:
	var main := await _start()
	main.session.save()
	var before := main.session._make_save().encode()
	main.world.creature_named("Mossling").start_encounter()
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node("Offer Food") as Button).pressed.emit()
	await process_frame
	_expect(main.session._make_save().encode() != before, "the treat has left the satchel")
	main = await _start_again(main)
	_expect(main.session._make_save().encode() == before, "a battle that was not over has not happened")
	main.free()
	_forget()


func _test_between_winning_a_friend_and_naming() -> void:
	var main := await _start()
	main.world.creature_named("Mossling").start_encounter()
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node("Offer Food") as Button).pressed.emit()
	while not main.dialogue.visible:
		await _press(KEY_F)
	_expect(main.dialogue._entry.visible, "the new friend is about to get its name")
	main = await _start_again(main)
	_expect(main.session.party.size() == 2 and main.session.party[1].nickname == "Mossling", "the friend is here, not yet named")
	_expect(main.world.creature_named("Mossling").is_away, "and no longer in the wild")
	main.free()
	_forget()


func _test_in_the_closing_scene() -> void:
	var main := await _start()
	main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	main.session.save()
	while not main.has_node("Interface/Closing"):
		await process_frame
	main = await _start_again(main)
	_expect(WaterDecision.made(main.session.world_state) == WaterDecision.TOWN, "the decision stands")
	_expect(not main.has_node("Interface/Closing") and main.world.player.input_enabled, "and the world is open")
	main.free()
	_forget()


## Nothing happens on the way, so only the walk itself can be lost.
func _test_on_a_walk() -> void:
	var main := await _start()
	main.session.save()
	main.world.place_player(Vector2(700, 520))
	main.session.clock.advance(5.0)
	# Only time that was played counts as a walk.
	await process_frame
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	main = await _start_again(main)
	_expect(main.world.player.position == Vector2(700, 520), "closing the window keeps the place: %s" % main.world.player.position)
	_expect(main.session.clock.seconds >= 5.0, "and the time: %s" % main.session.clock.seconds)
	main.world.place_player(Vector2(760, 520))
	main._process(Main.WALK_SECONDS)
	# Nobody asks a browser tab whether it wants to be closed.
	main = await _start_again(main)
	_expect(main.world.player.position == Vector2(760, 520), "a walk is saved on the way: %s" % main.world.player.position)
	main.world.place_player(Vector2(790, 520))
	main._process(Main.STOP_SECONDS)
	main = await _start_again(main)
	_expect(main.world.player.position == Vector2(790, 520), "so is the place where the player stops: %s" % main.world.player.position)
	main.world.player.velocity = Vector2(200, 0)
	main.world.place_player(Vector2(800, 520))
	main._process(Main.STOP_SECONDS)
	_expect(main.session.player_position == Vector2(790, 520), "but not every step")
	main.world.player.velocity = Vector2.ZERO
	main.session.save_failed.emit("No room.")
	main.notice.text = ""
	main.world.place_player(Vector2(820, 520))
	main._process(Main.WALK_SECONDS)
	_expect(main.notice.text.is_empty(), "who has heard that saving fails does not hear it all the time")
	main.free()
	_forget()
	main = await _start()
	main.session.world_state.set_fact(&"familiar_name", "")
	main._process(Main.WALK_SECONDS)
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_expect(not FileAccess.file_exists(_path), "a game that has not begun leaves no save")
	main.free()


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await process_frame
	await process_frame
	return main


func _start_again(main: Main) -> Main:
	main.free()
	_expect(FileAccess.file_exists(_path), "there is a save")
	return await _start()


func _forget() -> void:
	DirAccess.remove_absolute(_path)


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	for frame in 3:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
