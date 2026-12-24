extends SceneTree
## Ways to play that nobody plans for must lead on, too: no engine error, no
## player who is held, no game that opens twice.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const TREATS := InventoryItemDefinition.Category.TREATS

var failures := 0
var _path: String
var _errors := ErrorCounter.new()


class ErrorCounter:
	extends Logger
	var found: PackedStringArray = []

	func _log_error(
		_function: String, _file: String, _line: int, code: String, rationale: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]
	) -> void:
		found.append(code + rationale)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	var folder := DirAccess.create_temp("nokomon_dead_ends_test")
	_path = folder.get_current_dir().path_join("save.json")
	OS.add_logger(_errors)
	await _test_beating_the_newcomer()
	await _test_two_keys_in_a_menu()
	await _test_without_treats()
	await _test_nobody_can_battle()
	await _test_unknown_water()
	await _test_leaving_before_the_closing_scene()
	OS.remove_logger(_errors)
	if current_scene != null:
		current_scene.free()
	folder = null
	print("dead ends: %d failure(s)" % failures)
	quit(1 if failures else 0)


## The Mirewarden at the full pool belongs to no spawn.
func _test_beating_the_newcomer() -> void:
	var main := await _open_main({WaterDecision.FACT: WaterDecision.POOL})
	main.session.party[0].level = 20
	main.session.party[0].heal()
	main.world.place_player(Vector2(1512, 890))
	for tick in 4:
		await physics_frame
	_expect(main.world.try_interact() and main.battle.visible, "the newcomer can be met")
	while not main.progress.visible:
		await _press([KEY_F])
	while not main.world.player.input_enabled:
		await _press([KEY_F])
	_expect_quiet("beating the newcomer")


## Two keys can arrive in the same frame.
func _test_two_keys_in_a_menu() -> void:
	var main := await _open_main({})
	await _press([KEY_ESCAPE])
	for step in main.pause._list._buttons.keys().find(PauseMenu.LEAVE):
		await _press([KEY_DOWN])
	_expect(main.pause._list._buttons.keys()[main.pause._list._selected()] == PauseMenu.LEAVE, "about to leave")
	await _press([KEY_F, KEY_ENTER])
	_expect(current_scene is StartMenu, "back at the start menu")
	_expect_one_scene("leaving")
	await _press([KEY_F, KEY_ENTER])
	_expect(current_scene is Main, "in the game again")
	_expect_one_scene("continuing")
	_expect_quiet("two keys in a menu")


## Food may run out. The pool's Brackenewt asks for none, so there is still a
## second friend for the rival.
func _test_without_treats() -> void:
	var main := await _open_main({&"pool_snags_cleared": 2})
	for entry in main.session.inventory.entries_for_category(TREATS):
		main.session.inventory.remove_item(entry.definition.id, entry.quantity)
	main.world.creature_named("Mossling").start_encounter()
	while main.battle.menu.get_child_count() == 0:
		await process_frame
	_expect((main.battle.menu.get_node("Offer Food") as Button).disabled, "nothing to offer")
	(main.battle.menu.get_node("Withdraw") as Button).pressed.emit()
	while not main.world.player.input_enabled:
		await process_frame
	main.world.get_node("Pool")._clear_snag(2)
	while main.session.party.size() < 2 or not main.world.player.input_enabled:
		await _press([KEY_F])
	_expect(main.world.get_node("Rival")._fit_creatures() == 2, "two fit friends without any food")
	_expect_quiet("without treats")


## No way to play leads there, but a save could say so.
func _test_nobody_can_battle() -> void:
	var main := await _open_main({})
	main.session.party[0].current_hp = 0
	main.world.creature_named("Mossling").start_encounter()
	await _frames(4)
	_expect(not main.battle.visible and main.dialogue.visible, "the doctor explains")
	while not main.world.player.input_enabled:
		await _press([KEY_F])
	_expect(main.session.next_fighter() != null, "and has healed everybody")
	_expect_quiet("nobody can battle")


## One wrong letter in a save must not stop half of the world.
func _test_unknown_water() -> void:
	var main := await _open_main({WaterDecision.FACT: "tovn"})
	_expect(WaterDecision.made(main.session.world_state) == WaterDecision.UNDECIDED, "an unknown answer is none")
	_expect(main.world.player.input_enabled, "the player can walk")
	_expect_quiet("unknown water")


## The closing scene waits for the last word at the sluice. The game may be left
## before it comes.
func _test_leaving_before_the_closing_scene() -> void:
	var main := await _open_main({})
	main.dialogue.say("", ["The water goes."])
	main.world.set_player_input_enabled(false)
	main.session.world_state.set_fact(WaterDecision.FACT, WaterDecision.TOWN)
	await _frames(4)
	main.free()
	await _frames(4)
	_expect_quiet("leaving before the closing scene")


func _open_main(facts: Dictionary) -> Main:
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(_path)
	var main: Main = load("res://src/main/main.tscn").instantiate()
	main.save_store = SaveStore.new(_path)
	# The familiar is named already, so there is no opening scene.
	main.session.world_state.set_fact(&"familiar_name", "Wick")
	for fact: StringName in facts:
		main.session.world_state.set_fact(fact, facts[fact])
	change_scene_to_node(main)
	await _frames(4)
	return main


## All of them within one frame.
func _press(codes: Array[Key]) -> void:
	for code in codes:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			event.keycode = code
			event.pressed = pressed
			Input.parse_input_event(event)
	await _frames(4)


func _frames(count: int) -> void:
	for index in count:
		await process_frame


func _expect_one_scene(label: String) -> void:
	var scenes := root.get_children().filter(func(node: Node) -> bool: return node is Main or node is StartMenu)
	_expect(scenes == [current_scene], "%s opens one scene, not %d" % [label, scenes.size()])


func _expect_quiet(label: String) -> void:
	_expect(_errors.found.is_empty(), "%s: no engine error, but %s" % [label, _errors.found])
	_errors.found.clear()


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		OS.remove_logger(_errors)
		push_error("FAIL: " + label)
		OS.add_logger(_errors)
