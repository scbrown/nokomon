extends SceneTree
## Plays the main scene with a temporary save, then starts it again.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _folder: DirAccess
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_continue_test")
	_path = _folder.get_current_dir().path_join("save.json")

	# Added by a script without a store, the scene must not use the player's save.
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(main)
	_expect(main.save_store == null, "a scene that is not the running game has no save file")
	main.free()

	main = await _start()
	_expect(main.notice.text == StoryGuide.LINES[StoryGuide.FIRST_FRIEND], "a missing save starts a new game")
	_expect(not FileAccess.file_exists(_path), "starting does not write a save")

	# S sorts the open satchel but also walks; walking alone does not save.
	var walk_down := InputEventKey.new()
	walk_down.physical_keycode = KEY_S
	walk_down.pressed = true
	root.push_input(walk_down)
	_expect(not FileAccess.file_exists(_path), "walking down does not sort or save")
	main._open_inventory()
	root.push_input(walk_down)
	_expect(FileAccess.file_exists(_path), "sorting the open satchel saves")
	# When that save fails, the player reads why and not only that it is sorted.
	main.save_store.path = _path.get_base_dir().path_join("missing/save.json")
	root.push_input(walk_down)
	_expect(main.inventory._status_label.text == main.save_store.notice, "the open satchel tells of a failed save")
	main.save_store.path = _path
	main._close_inventory()
	DirAccess.remove_absolute(_path)

	# Befriend a Mossling with a treat. The satchel changes during the battle,
	# but the save waits until it is over.
	main.world.player.position = Vector2(1130, 460)
	main.session.party[0].receive_damage(7)
	main.world.start_encounter(main.world.creature_named("Mossling"))
	await _choose(main, "Offer Food")
	_expect(main.inventory.item_quantity(&"moss_biscuit") == 7, "the treat was used")
	_expect(not FileAccess.file_exists(_path), "nothing is saved during a battle")
	await main.battle.hidden
	await process_frame
	_expect(FileAccess.file_exists(_path), "the resolved encounter is saved")

	# Read what the battle brought, name the friend, dress it, sort a pocket,
	# then start again.
	main.progress._advance()
	main.progress._advance()
	await process_frame
	_expect(main.dialogue.visible, "the new friend gets a name")
	main.dialogue._entry.text = "Button"
	main.dialogue._answered.emit(-1)
	await process_frame
	_expect(main.session.party[1].nickname == "Button", "named")
	# The first friend: how to look at the party and dress a friend.
	_expect(main.dialogue.visible and main.dialogue._message.text.contains("Press P to look"), "how to look at the party")
	main.dialogue._answered.emit(-1)
	await process_frame
	_expect(main.dialogue._message.text.contains("OUTFIT"), "how to dress a friend")
	main.dialogue._answered.emit(-1)
	await process_frame
	_expect(not main.dialogue.visible, "that is all")
	main.world.player.position = Vector2(1400.5, 610.25)
	main._open_inventory()
	main._on_item_action_requested(&"copper_goggles")
	main.party_screen._cards[1].pressed.emit()
	main._on_item_action_requested(&"green_neckerchief")
	main.party_screen._familiar_card.pressed.emit()
	main.inventory._on_category_pressed(InventoryItemDefinition.Category.MATERIALS)
	main.inventory._sort_current_category()
	var before := _state(main)
	main.free()

	main = await _start()
	_expect(_state(main) == before, "the same state after a restart:\n%s\n%s" % [before, _state(main)])
	_expect(main.session.party.size() == 2, "two companions")
	_expect(main.session.party[1].nickname == "Button", "given name")
	_expect(main.session.party[0].current_hp == main.session.party[0].max_hp() - 7, "HP is kept")
	_expect(main.inventory.item_quantity(&"moss_biscuit") == 7, "satchel is kept")
	_expect(main.world.player.position == Vector2(1400.5, 610.25), "position is kept")
	_expect(
		main.world._camera.get_screen_center_position().distance_to(Vector2(1400.5, 610.25)) < 2.0,
		"the camera starts at the player: %s" % main.world._camera.get_screen_center_position()
	)
	_expect(
		main.session.party[1].cosmetics == {&"head": &"copper_goggles"}, "the companion is still dressed"
	)
	_expect(main.world.creature_named("Mossling").cosmetics.is_empty(), "the wild one of its species is not")
	_expect(main.session.familiar.cosmetics == {&"neck": &"green_neckerchief"}, "the familiar is still dressed")

	# The next friend needs no explanation.
	main._welcome_friend(CreatureInstance.new(ContentCatalog.creature(&"gloamoth"), 4))
	main.dialogue._answered.emit(-1)
	await process_frame
	_expect(not main.dialogue.visible, "the party is explained once in a game")
	_expect(main.notice.text.begins_with("Welcome back"), "the notice says the game continued")
	main.free()

	# A damaged save: the game as it was last opened, with a notice.
	_damage_save()
	main = await _start()
	_expect(_state(main) == before, "a damaged save goes back to when the game was last opened")
	_expect(main.notice.text.contains("could not be read"), "the player is told that")
	main.free()

	# Without that copy: a new game with a notice, and the file kept.
	DirAccess.remove_absolute(_path.get_basename() + ".previous.json")
	DirAccess.remove_absolute(_path.get_basename() + ".aside-1.json")
	_damage_save()
	main = await _start()
	_expect(main.session.party.size() == 1, "a damaged save starts a new game")
	_expect(main.notice.text.contains("could not be read"), "the player is told")
	_expect(not FileAccess.file_exists(_path) and FileAccess.file_exists(_path.get_basename() + ".aside-1.json"), "the file is kept aside")

	# Withdrawing resolves an encounter too.
	main.world.start_encounter(main.world.creature_named("Gloamoth"))
	await _choose(main, "Withdraw")
	await main.battle.hidden
	await process_frame
	_expect(FileAccess.file_exists(_path), "withdrawing saves")
	main.free()

	_folder = null
	print("save and continue: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _damage_save() -> void:
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("{")
	file.close()


func _start() -> Main:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.save_store = SaveStore.new(_path)
	root.add_child(main)
	await process_frame
	await process_frame
	return main


## Press a command of the battle as soon as it is there.
func _choose(main: Main, command: String) -> void:
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	(main.battle.menu.get_node(command) as Button).pressed.emit()


func _state(main: Main) -> Dictionary:
	var save := SaveData.new()
	save.party = main.session.party
	save.inventory = main.inventory.contents()
	save.region = ExplorationWorld.REGION_ID
	save.player_position = main.world.player.position
	return save.encode()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
