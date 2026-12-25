extends SceneTree
## The start menu, the pause menu, the guide's line and the closing scene, each
## as the player sees it. Uses a temporary save only.
##
##     godot --path . --script res://tests/tools/capture_menus.gd -- <folder>

const DrawSeldom := preload("res://tests/tools/draw_seldom.gd")

var _folder: String
var _store: SaveStore


func _initialize() -> void:
	DrawSeldom.start(self)
	call_deferred("_run")


func _run() -> void:
	_folder = DrawSeldom.words()[0]
	var temporary := DirAccess.create_temp("nokomon_capture_menus")
	_store = SaveStore.new(temporary.get_current_dir().path_join("save.json"))
	var menu := _open_menu()
	await _save("1-start-first-time")
	await _press(KEY_S)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("10-sound-in-start-menu")
	menu.free()

	# A game some way in.
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	main.save_store = _store
	root.add_child(main)
	main.world._camera.position_smoothing_enabled = false
	await create_timer(0.4).timeout
	await _save("5-guide-line")
	for friend: Array in [[&"mossling", 4, "Moss"], [&"brackenewt", 6, "Puddle"], [&"cindervole", 7, "Ember"], [&"mirewarden", 9, "Grandmother"], [&"gloamoth", 5, "Mothwickling"]]:
		main.session.add_friend(CreatureInstance.new(ContentCatalog.creature(friend[0]), friend[1], friend[2]))
	for fact: StringName in [&"brackenewt_joined", &"adaptation_glow", &"rival_beaten"]:
		main.session.world_state.set_fact(fact, true)
	main.world.place_player(Vector2(1400, 600))
	await _press(KEY_TAB)
	await _save("6-guide-in-satchel")
	await _press(KEY_TAB)
	await _press(KEY_ESCAPE)
	await _save("4-pause")
	await _press(KEY_S)
	await _press(KEY_F)
	await _press(KEY_F)
	await _save("11-sound-in-pause-menu")
	await _press(KEY_ESCAPE)
	await _press(KEY_W)
	await _press(KEY_F)
	main.session.save()

	# The decision, for the town and for the pool.
	main.session.world_state.set_fact(&"guardian_calmed", true)
	for goes_to: String in ["town", "pool"]:
		main.world.place_player(Vector2(2721, 570))
		main.session.world_state.set_fact(WaterDecision.FACT, goes_to)
		await _wait_for_talk(main)
		await _save("7-closing-%s-brassleaf" % goes_to)
		await _press(KEY_F)
		await _wait_for_talk(main)
		await _save("8-closing-%s-pool" % goes_to)
		await _press(KEY_F)
		await _wait_for_talk(main)
		await _save("9-closing-party")
		await _press(KEY_F)
		await _press(KEY_F)
		await create_timer(0.8).timeout
	main.free()

	menu = _open_menu()
	await _save("2-start-continue")
	await _press(KEY_S)
	await _press(KEY_F)
	await _save("3-start-over")
	menu.free()
	quit()


func _open_menu() -> StartMenu:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = _store
	root.add_child(menu)
	return menu


func _wait_for_talk(main: Main) -> void:
	while not main.dialogue.visible:
		await process_frame


func _save(picture: String) -> void:
	await create_timer(0.3).timeout
	await DrawSeldom.save(self, _folder.path_join(picture + ".png"))


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame
