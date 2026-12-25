extends SceneTree
## Plays through the start menu and the pause menu with a temporary save, with
## the keyboard, a gamepad, the mouse and touch.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const POSITION := Vector2(1400, 610)

var failures := 0
var _path: String


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_menus_test")
	_path = folder.get_current_dir().path_join("save.json")
	await _test_first_game()
	await _test_pause()
	await _test_where_pause_stays_shut()
	await _test_continue()
	await _test_start_over()
	await _test_failures()
	_test_description()
	current_scene.free()
	folder = null
	print("menus: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_first_game() -> void:
	await _open_start_menu()
	var list := _menu()._list
	_expect(not list.has_option(StartMenu.CONTINUE), "nothing to continue without a save")
	_expect(list.has_option(MenuList.FULL_SCREEN), "full screen")
	_expect(list.has_option(StartMenu.QUIT) == OS.has_feature("pc"), "quit on desktop only")
	_expect(_focused(list) == StartMenu.NEW_GAME, "a new game is chosen")
	await _key(KEY_W)
	_expect(_focused(list) != StartMenu.NEW_GAME, "up goes around")
	await _key(KEY_S)
	await _key(KEY_ESCAPE)
	_expect(current_scene is StartMenu, "Escape has nowhere to go")
	await _key(KEY_F)
	_expect(current_scene is Main, "a new game starts at once")
	_expect(_main().save_store.path == _path, "and is saved where the menu says")
	_expect(_main().dialogue.visible, "with the opening scene")
	_expect(not FileAccess.file_exists(_path), "nothing is saved yet")
	await _key(KEY_ESCAPE)
	_expect(not _main().pause.visible, "no pause menu over a talk")


func _test_pause() -> void:
	await _open_main()
	var main := _main()
	main.world.place_player(POSITION)
	for way: Array in [
		["Escape", _key.bind(KEY_ESCAPE), _key.bind(KEY_ESCAPE)],
		["Start", _pad.bind(JOY_BUTTON_START), _pad.bind(JOY_BUTTON_START)],
		["B", _pad.bind(JOY_BUTTON_START), _pad.bind(JOY_BUTTON_B)],
		["Resume", _key.bind(KEY_ESCAPE), _key.bind(KEY_F)],
		["mouse", _key.bind(KEY_ESCAPE), _click.bind(PauseMenu.RESUME)],
		["touch", _key.bind(KEY_ESCAPE), _touch.bind(PauseMenu.RESUME)],
	]:
		await way[1].call()
		_expect(main.pause.visible and not main.world.player.input_enabled, "%s: paused" % way[0])
		await way[2].call()
		_expect(not main.pause.visible and main.world.player.input_enabled, "%s: goes on" % way[0])
		_expect(not main.dialogue.visible and not main.inventory.visible, "%s: and does nothing else" % way[0])

	await _key(KEY_ESCAPE)
	_expect(main.pause._hint.text == StoryGuide.LINES[StoryGuide.FIRST_FRIEND], "the pause menu shows the hint")
	var frame: Rect2 = main.pause._list.get_parent().get_parent().get_global_rect()
	_expect(frame.end.y <= main.pause._keys.get_global_rect().position.y, "all six rows stand above the keys: %s, %s" % [frame, main.pause._keys.get_global_rect()])
	for code: Key in [KEY_TAB, KEY_P]:
		await _key(code)
		_expect(not main.inventory.visible and not main.party_screen.visible, "no other screen over the pause menu")
	for step in 3:
		await _stick()
	_expect(_focused(main.pause._list) == MenuList.SHAKING, "the stick moves one step for each push")
	await _test_shaking(main.pause._list)
	await _stick()
	_expect(_focused(main.pause._list) == PauseMenu.REPORT, "something is wrong comes before leaving")
	await _stick()
	_expect(_focused(main.pause._list) == PauseMenu.LEAVE, "leaving comes last")
	await _pad(JOY_BUTTON_A)
	_expect(current_scene is StartMenu, "back at the start menu")
	_expect(FileAccess.file_exists(_path), "and the game is saved")


## The choice holds at once and is kept beside the save, not in it.
func _test_shaking(list: MenuList) -> void:
	var before := Settings.shaking_and_flashes
	var kept := _path.get_base_dir().path_join(Settings.FILE)
	_expect(not FileAccess.file_exists(kept), "nothing is kept before the player chooses")
	for on: bool in [not before, before, false]:
		if on != Settings.shaking_and_flashes:
			await _key(KEY_F)
		_expect(Settings.shaking_and_flashes == on, "shaking and flashes: %s" % on)
		_expect(list.option_text(MenuList.SHAKING).ends_with("On" if on else "Off"), "and it says so")
	_expect(FileAccess.file_exists(kept), "the choice is kept")
	Settings.shaking_and_flashes = true
	Settings.open(_path)
	_expect(not Settings.shaking_and_flashes, "and read again")
	await _key(KEY_F)


func _test_where_pause_stays_shut() -> void:
	await _open_main()
	var main := _main()
	await _key(KEY_TAB)
	_expect(main.inventory._status_label.text == StoryGuide.LINES[StoryGuide.FIRST_FRIEND], "the satchel opens with the hint")
	await _pad(JOY_BUTTON_START)
	_expect(main.inventory.visible and not main.pause.visible, "not over the satchel")
	await _key(KEY_ESCAPE)
	_expect(not main.inventory.visible and not main.pause.visible, "Escape only closes the satchel")
	await _key(KEY_P)
	await _pad(JOY_BUTTON_START)
	_expect(main.party_screen.visible and not main.pause.visible, "not over the party")
	await _key(KEY_ESCAPE)
	_expect(not main.party_screen.visible and not main.pause.visible, "Escape only closes the party")
	main.world.battle([CreatureInstance.new(ContentCatalog.creature(&"mossling"), 4)] as Array[CreatureInstance], BattleState.Kind.WILD)
	await _settle()
	await _pad(JOY_BUTTON_START)
	_expect(main.battle.visible and not main.pause.visible, "not in a battle")

	# A tool that plays without a save file has nothing to save or to go back to.
	var loose: Main = load("res://src/main/main.tscn").instantiate()
	loose.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(loose)
	await _settle()
	_expect(loose.world.player.input_enabled, "Main runs without the start menu")
	loose.pause.open()
	_expect(not loose.pause._list.has_option(PauseMenu.LEAVE), "no way to the start menu without a save file")
	loose.free()


func _test_continue() -> void:
	await _open_start_menu()
	var menu := _menu()
	_expect(menu._message.text == "Fernwood\nAmpust, level 5", "place and level: " + menu._message.text)
	_expect(_focused(menu._list) == StartMenu.CONTINUE, "continue comes first")
	await _pad(JOY_BUTTON_A)
	_expect(current_scene is Main and _main().world.player.position == POSITION, "continues where the player stood")
	_expect(not _main().dialogue.visible, "without the opening scene")


func _test_start_over() -> void:
	var before := FileAccess.get_file_as_string(_path)
	await _open_start_menu()
	var list := _menu()._list
	await _click(StartMenu.NEW_GAME)
	_expect(current_scene is StartMenu and _focused(list) == StartMenu.BACK, "it asks once more, the careful answer first")
	await _key(KEY_ENTER)
	_expect(_focused(list) == StartMenu.CONTINUE, "back to the first page")
	await _touch(StartMenu.NEW_GAME)
	await _key(KEY_ESCAPE)
	_expect(_focused(list) == StartMenu.CONTINUE, "Escape goes back too")
	_expect(FileAccess.get_file_as_string(_path) == before, "so far the save is untouched")
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	_expect(current_scene is Main and _main().dialogue.visible, "a new game with its opening scene")
	_expect(not FileAccess.file_exists(_path), "the old save is out of the way")
	_expect(FileAccess.get_file_as_string(_beside("backup-1")) == before, "and kept as a backup")


func _test_failures() -> void:
	# A damaged save, and no copy of it.
	if FileAccess.file_exists(_beside("previous")):
		DirAccess.remove_absolute(_beside("previous"))
	_write(_path, "{")
	await _open_start_menu()
	_expect(not _menu()._list.has_option(StartMenu.CONTINUE), "a damaged save cannot be continued")
	_expect(_menu()._message.text.contains("could not be read"), "the player is told")

	# The backup fails: no new game, nothing lost.
	await _open_main()
	_main().session.save()
	var before := FileAccess.get_file_as_string(_path)
	await _open_start_menu()
	_menu().store = UnmovableStore.new(_path)
	_menu()._on_picked(StartMenu.START_OVER)
	await _settle()
	_expect(current_scene is StartMenu and _menu()._message.text.contains("could not be kept"), "no new game without a backup")
	_expect(FileAccess.get_file_as_string(_path) == before, "the save is still there")

	# The save fails on the way out: the player hears of it before leaving.
	await _open_main()
	_main().save_store.path = _path.get_base_dir().path_join("missing/save.json")
	await _key(KEY_ESCAPE)
	await _click(PauseMenu.LEAVE)
	_expect(current_scene is Main and _main().pause._hint.text.contains("could not be saved"), "it stays and says so")
	_expect(_focused(_main().pause._list) == PauseMenu.RESUME, "resume is chosen")
	await _click(PauseMenu.LEAVE_UNSAVED)
	_expect(current_scene is StartMenu, "the player can still leave")


func _test_description() -> void:
	var save := SaveData.new()
	for level: int in [7, 4, 9]:
		save.party.append(CreatureInstance.new(ContentCatalog.creature(&"mossling"), level))
	for place: Array in [[Vector2(430, 500), "Brassleaf"], [Vector2(1300, 500), "Fernwood"], [Vector2(2700, 500), "The Hollow"], [FarmsLayout.at(Vector2(1100, 290)), "The Farms"]]:
		save.player_position = place[0]
		_expect(StartMenu.describe(save) == "%s\nParty of 3, level 4 to 9" % place[1], StartMenu.describe(save))


## Its save cannot be renamed.
class UnmovableStore:
	extends SaveStore

	func _beside(_number: int, _kind: String) -> String:
		return path.get_base_dir().path_join("missing/backup.json")


func _open_start_menu() -> void:
	var menu: StartMenu = load("res://src/ui/start/start_menu.tscn").instantiate()
	menu.store = SaveStore.new(_path)
	change_scene_to_node(menu)
	await _settle()


func _open_main() -> void:
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	change_scene_to_node(main)
	await _settle()


func _menu() -> StartMenu:
	return current_scene as StartMenu


func _main() -> Main:
	return current_scene as Main


func _focused(list: MenuList) -> StringName:
	return list._buttons.keys()[list._selected()]


func _beside(kind: String) -> String:
	return "%s.%s.json" % [_path.get_basename(), kind]


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _pad(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


## A real stick sends many events for one push.
func _stick() -> void:
	for value: float in [0.3, 0.7, 0.9, 1.0, 0.95, 0.2, 0.0]:
		var event := InputEventJoypadMotion.new()
		event.axis = JOY_AXIS_LEFT_Y
		event.axis_value = value
		Input.parse_input_event(event)
	await _settle()


func _click(id: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = _place(id)
		event.global_position = event.position
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _touch(id: StringName) -> void:
	for pressed in [true, false]:
		var event := InputEventScreenTouch.new()
		event.position = _place(id)
		event.pressed = pressed
		Input.parse_input_event(event)
	await _settle()


func _place(id: StringName) -> Vector2:
	var list := _menu()._list if current_scene is StartMenu else _main().pause._list
	return root.get_final_transform() * list._buttons[id].get_global_rect().get_center()


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
