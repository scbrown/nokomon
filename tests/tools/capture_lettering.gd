extends SceneTree
## Saves a picture of every screen that shows words, into an existing folder:
##
##     godot --path . --script res://tests/tools/capture_lettering.gd -- <folder> 640 360
##
## Uses a temporary save only.

var _folder: String
var _store: SaveStore
var _main: Main


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	root.size = Vector2i(int(args[1]), int(args[2]))
	var temporary := DirAccess.create_temp("nokomon_capture_lettering")
	_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	var menu := _open_menu()
	await _save("01-start")
	menu.free()

	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = _store
	root.add_child(_main)
	_main.world._camera.position_smoothing_enabled = false
	await _press(KEY_F)
	await _save("02-opening")
	await _press(KEY_F)
	await create_timer(0.8).timeout
	await _press(KEY_F)
	await _save("03-naming")
	# A box for a name takes no confirming key at first.
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _press(KEY_ENTER)
	await _press(KEY_F)
	_fill_game()
	await create_timer(0.8).timeout
	await _save("04-line-of-help")
	_main.notice.text = "Your party is full, so Grandmother goes ahead to the sanctuary beside the clinic, as others did."
	await _save("05-long-notice")

	await _talks()
	await _satchel_and_party()
	await _press(KEY_ESCAPE)
	await _save("30-pause")
	await _press(KEY_F)
	_main.session.save()
	await _battle()
	await _signs()
	await _closing()
	_main.free()

	menu = _open_menu()
	await _save("60-start-continue")
	await _press(KEY_S)
	await _press(KEY_F)
	await _save("61-start-over")
	menu.free()
	quit()


func _talks() -> void:
	var dialogue := _main.dialogue
	dialogue.say("Doctor", ["Into the nests with you, Pip, Button, Reed, Coal, Dusk and Old Hill. Warm water, clean moss and a little quiet."])
	await _save("10-doctor")
	await _press(KEY_F)
	dialogue.say("Mill keeper", load("res://src/world/features/town_water.gd").MILL_NEED)
	await _save("11-mill-keeper")
	while dialogue.visible:
		await _press(KEY_F)
	dialogue.say("Corin Vale", WaterDecision.rival_lines(WaterDecision.POOL))
	await _save("12-corin")
	while dialogue.visible:
		await _press(KEY_F)
	dialogue.say("Wick", ["Wick peers into the dark, then back towards the moth in the grove. One of them has light to spare."])
	await _save("13-familiar")
	await _press(KEY_F)
	dialogue.choose("Brackenewt wants to come along. What will you call it?", ["Puddle", "Bramble", "Fern", "Another name"])
	await _press(KEY_S)
	await _save("14-choice")
	await _press(KEY_F)
	dialogue.ask("Mossling is your friend now. What will you call it?", "Mossling")
	for letter in "Clove":
		await _press(OS.find_keycode_from_string(letter.to_upper()), letter)
	await _save("15-name")
	await _press(KEY_ENTER)


func _satchel_and_party() -> void:
	await _press(KEY_TAB)
	for category in InventoryScreen.CATEGORIES:
		_main.inventory._on_category_pressed(category)
		await _save("20-satchel-" + InventoryItemDefinition.category_name(category).to_lower().replace(" ", "-"))
	await _press(KEY_P)
	await _press(KEY_D)
	await _save("21-party")
	await _press(KEY_F)
	await _press(KEY_D)
	await _press(KEY_F)
	await _save("22-moves")
	await _press(KEY_ESCAPE)
	await _press(KEY_D)
	await _press(KEY_D)
	await _press(KEY_F)
	await _save("23-outfit")
	await _press(KEY_P)
	_main._open_sanctuary()
	await _press(KEY_D)
	await _save("24-sanctuary")
	await _press(KEY_P)


func _battle() -> void:
	var party := _main.session.party
	party[1].experience = 1100
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	await _save("40-battle")
	(_main.battle.menu.get_node("Techniques") as BattleButton).pressed.emit()
	await _save("41-battle-techniques")
	_main.battle.state.active(1).current_hp = 1
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0:
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame
	await _press(KEY_F)
	await _save("42-after-the-battle")
	# Whatever else the battle brought: the first option changes nothing.
	while _main.progress.visible:
		if _main.dialogue.visible:
			await _save("43-new-move")
		await _press(KEY_F)
		await create_timer(0.1).timeout


func _signs() -> void:
	_main.world.place_player(Vector2(1650, 480))
	await create_timer(3.0).timeout
	await _save("50-keep-still")
	_main.world.place_player(Vector2(1662, 850))
	_main.world.get_node("Pool")._show_hint("It dives. Too close, too fast.", 3.0)
	await _save("51-pool")
	_main.session.world_state.set_fact(&"adaptation_glow", true)
	_main.world.place_player(Vector2(2230, 300))
	await create_timer(0.5).timeout
	await _save("52-hollow")


func _closing() -> void:
	_main.session.world_state.set_fact(&"guardian_calmed", true)
	_main.world.place_player(Vector2(2721, 570))
	_main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	for part in 3:
		while not _main.dialogue.visible:
			await process_frame
		if part == 2:
			await _save("53-closing")
		await _press(KEY_F)
	await _press(KEY_F)
	await create_timer(0.8).timeout


func _fill_game() -> void:
	var session := _main.session
	session.party[0].nickname = "Pip"
	for friend: Array in [
		[&"mossling", 7, "Button"], [&"brackenewt", 5, "Reed"], [&"kilnvole", 10, "Coal"],
		[&"gloamoth", 6, "Mothwickling"], [&"mossbarrow", 9, "Old Hill"],
		[&"cindervole", 3, "Ember"], [&"mirewarden", 9, "Grandmother"], [&"srmimilghel", 4, "Srmimilghel"],
	]:
		session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), friend[1], friend[2]))
	for id: StringName in [&"bowler_hat", &"knitted_scarf"]:
		session.inventory.add_item(ContentCatalog.item(id))
	session.party[1].receive_damage(12)
	session.party[2].receive_damage(20)
	session.party[3].status = &"scorched"
	session.party[4].receive_damage(999)
	session.dress(session.party[1], &"bowler_hat")
	session.dress(session.party[3], &"copper_goggles")


func _open_menu() -> StartMenu:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = _store
	root.add_child(menu)
	return menu


func _press(code: Key, letter := "") -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


func _save(picture: String) -> void:
	for frame in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_folder.path_join(picture + ".png"))
