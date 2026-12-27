extends SceneTree
## Plays the main scene from a won battle to an evolution, then starts it again.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")

var failures := 0
var _folder: DirAccess
var _path: String
var _main: Main


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_folder = DirAccess.create_temp("nokomon_progress_test")
	_path = _folder.get_current_dir().path_join("save.json")
	await _test_win_to_evolution()
	await _test_decline_then_accept()
	await _test_befriending()
	await _test_name_after_replacement()
	await _test_long_news()
	await _test_no_progress_without_a_win()
	_folder = null
	print("progress: %d failure(s)" % failures)
	quit(1 if failures else 0)


## Button is a Mossling at level 7, 470 EXP short of level 8, with 30 of 42 HP.
## The first wild Mossling is at level 3 and gives 3 * 170 = 510.
func _test_win_to_evolution() -> void:
	await _start()
	var button := _lead("mossling", 7, 1450)
	button.nickname = "Button"
	button.current_hp = 30
	button.wear(&"copper_goggles")
	var ampust := _main.session.party[1]
	var progress := _main.progress
	await _win("Mossling")

	# The EXP is in the save before the player has seen anything.
	_expect(progress.visible, "the summary is shown")
	_same([button.level, button.experience, button.current_hp], [8, 40, 32], "1450 + 510 - 1920, and 2 HP more")
	_same([ampust.level, ampust.experience], [5, 255], "Ampust did not fight and gets half")
	_same(_saved().party[0].level, 8, "the level is saved at once")
	_same(progress._rows.size(), 2, "a row for each")
	_same(progress._rows[0].level.text, "Lv. 7", "the bar starts at the old level")

	# The satchel stays closed and the player stands still.
	var stood: Vector2 = _main.world.player.position
	Input.action_press("move_right")
	_press(KEY_TAB)
	for frame in 4:
		await physics_frame
	_expect(not _main.inventory.visible, "no satchel over the summary")
	_same(_main.world.player.position, stood, "no walking under the summary")

	_press(KEY_F)
	_same(progress._rows[0].level.text, "Lv. 8", "the first press fills the bars")
	_same(progress._rows[0].bar.value, 40.0, "up to the present EXP")
	_same(progress._rows[0].news.text, "Level up!  +2 HP", "level-up")
	_expect(not _main.dialogue.visible, "still the summary")
	_press(KEY_F)
	await process_frame

	# Evolution: the second option.
	_expect(_main.dialogue.visible, "the evolution is offered")
	_same(_options(), ["Not yet", "Become a Mossbarrow"], "it can be declined")
	_same(button.definition.id, &"mossling", "nothing has changed yet")
	await _pick(1)
	# 32 of 44 HP; 32 / 44 * 54 = 39.27.
	_same([button.definition.id, button.current_hp, button.max_hp()], [&"mossbarrow", 39, 54], "evolved")
	_same(_saved().party[0].definition.id, &"mossbarrow", "the evolution is saved at once")
	_press(KEY_F)
	await process_frame

	# Its new move has no free place.
	_same(_options(), ["Keep the moves it has", "Replace Burr Toss", "Replace Stump Bump", "Replace Ivy Snare"], "the move choice")
	# Whoever presses on through the pages chooses nothing in passing, however long they go on.
	for press in 4:
		_press(KEY_F)
		await create_timer(HeldKeys.SETTLE_SECONDS * 0.6).timeout
	_expect(_main.dialogue.visible and _options().size() == 4, "pressing on chooses no move")
	await _pick(3)
	var moves: Array[StringName] = [&"burr_toss", &"stump_bump", &"barrow_slam", &"moss_poultice"]
	_same(button.equipped_moves, moves, "Barrow Slam replaced Ivy Snare")
	_expect(not progress.visible and not _main.dialogue.visible, "and it is over")
	stood = _main.world.player.position
	for frame in 4:
		await physics_frame
	Input.action_release("move_right")
	_expect(_main.world.player.position.x > stood.x, "the player walks again")
	_expect(_main.get_node("Interface/Hud").visible, "the HUD is back")
	_main.free()

	await _start()
	button = _main.session.party[0]
	_same(
		[button.definition.id, button.nickname, button.level, button.experience, button.current_hp],
		[&"mossbarrow", "Button", 8, 40, 39], "after a restart"
	)
	_same(button.equipped_moves, moves, "moves after a restart")
	_expect(button.known_moves.has(&"ivy_snare"), "the replaced move is still known")
	_same(button.cosmetics, {&"head": &"copper_goggles"}, "goggles after a restart")
	_same(_main.session.party[1].experience, 255, "Ampust's EXP after a restart")
	_reset()


func _test_decline_then_accept() -> void:
	await _start()
	var vole := _lead("cindervole", 8, 2199)
	await _win("Mossling")
	_press(KEY_F)
	_press(KEY_F)
	await process_frame
	_same(_options(), ["Not yet", "Become a Kilnvole"], "offered at level 9")
	await _pick(0)
	_same([vole.definition.id, vole.level], [&"cindervole", 9], "declined")
	_expect(not _main.progress.visible, "and it is over")

	await _win("Mossling")
	_press(KEY_F)
	_press(KEY_F)
	await process_frame
	_expect(not _main.dialogue.visible and not _main.progress.visible, "not offered without a new level")

	# 450 + 8 * 250 = 2450 to leave level 9.
	vole.experience = 2449
	await _win("Mossling")
	_press(KEY_F)
	_press(KEY_F)
	await process_frame
	_same([vole.level, _options()], [10, ["Not yet", "Become a Kilnvole"]], "offered again at the next level")
	await _pick(1)
	_same([vole.definition.id, vole.nickname], [&"kilnvole", "Kilnvole"], "accepted")
	_press(KEY_F)
	await process_frame
	await _pick(0)
	_expect(vole.known_moves.has(&"kiln_burst") and not vole.equipped_moves.has(&"kiln_burst"), "kept the moves it had")
	_reset()


## Mossling learns an Instinct at level 7.
func _test_befriending() -> void:
	await _start()
	var moss := _lead("mossling", 6, 1669)
	_main.world.start_encounter(_main.world.creature_named("Mossling"))
	await _choose("Offer Food")
	await _main.battle.hidden
	await process_frame
	_same([moss.level, moss.experience], [7, 509], "befriending gives the same 510")
	_same(_main.session.party.size(), 3, "the friend joined")
	_same(_main.session.party[2].experience, 0, "and gets none")
	_same(_main.progress._rows.size(), 2, "nor a row")
	_press(KEY_F)
	_press(KEY_F)
	await process_frame
	_same(_options(), ["Keep the moves it has", "Replace Dew Rest"], "only an Instinct for an Instinct")
	await _pick(1)
	_same(moss.equipped_moves[3], &"moss_poultice", "the new Instinct is ready")
	_same(_saved().party[0].equipped_moves[3], &"moss_poultice", "and saved")
	_reset()


func _test_name_after_replacement() -> void:
	await _start()
	var lead := _main.session.party[0]
	lead.experience = 1619  # One point short of learning Swarm Descent.
	_main.world.start_encounter(_main.world.creature_named("Mossling"))
	await _choose("Offer Food")
	await _main.battle.hidden
	await process_frame
	_press(KEY_F)
	_press(KEY_F)
	await process_frame
	await _pick(2)
	_same(lead.equipped_moves[1], &"swarm_descent", "replaced Locust Rasp")
	_expect(_main.dialogue._entry.visible, "the recruit's name follows the move choice")
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.1).timeout
	await _name_key(KEY_F, "f")
	_expect(_main.dialogue._entry.visible, "the recruit is still being named")
	_same(_main.dialogue._entry.text, "Mossling", "continuing after a move keeps the suggested name")
	await _name_key(KEY_ENTER)
	_expect(not _main.dialogue._entry.visible, "Enter finishes naming")
	_same(_saved().party[1].nickname, "Mossling", "Enter keeps the suggestion")
	_reset()


func _name_key(code: Key, letter := "") -> void:
	# Send a printable key through Input so the focused LineEdit receives text.
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
		event.pressed = pressed
		Input.parse_input_event(event)
	await process_frame
	await process_frame


## With a full party the rows stand side by side, and two new moves at once are long.
func _test_long_news() -> void:
	await _start()
	var gains: Array[ProgressGain] = []
	for index in 6:
		var gain := ProgressGain.new()
		gain.creature = CreatureInstance.new(ContentCatalog.creature(&"mossling"), 7)
		gain.steps.assign([ProgressGain.Step.new(6, 1670, 1600, 1670), ProgressGain.Step.new(7, 1920, 0, 440)])
		gain.experience = 510
		gain.hp = 16
		gain.new_moves.assign([&"ivy_snare", &"moss_poultice"])
		gains.append(gain)
	_main.progress.show()
	_main.progress._show_summary(gains, "AFTER THE BATTLE")
	_main.progress._advance()
	for frame in 4:
		await process_frame
	for row in _main.progress._rows:
		var news := row.news
		_same(news.text.replace("\u00a0", " "), "Level up!  +16 HP   Ivy Snare   Moss Poultice", "both moves")
		var needed := news.get_theme_font("font").get_multiline_string_size(
			news.text, HORIZONTAL_ALIGNMENT_LEFT, news.size.x if news.autowrap_mode != TextServer.AUTOWRAP_OFF else -1.0,
			news.get_theme_font_size("font_size")
		)
		_expect(needed.x <= news.size.x + 1 and needed.y <= news.size.y + 1, "all of it shows: %s in %s" % [needed, news.size])
	_expect(root.get_visible_rect().encloses(_main.progress._page.get_global_rect()), "the page fits: %s" % _main.progress._page.get_global_rect())
	_reset()


func _test_no_progress_without_a_win() -> void:
	await _start()
	_main.world.start_encounter(_main.world.creature_named("Gloamoth"))
	await _choose("Withdraw")
	await _main.battle.hidden
	await process_frame
	_same(_main.session.party[0].experience, 0, "no EXP for withdrawing")
	_expect(not _main.progress.visible, "and no summary")
	await process_frame
	_reset()


func _start() -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	# The familiar is named already, so there is no opening scene.
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	_main.save_store = SaveStore.new(_path)
	root.add_child(_main)
	await process_frame
	await process_frame


func _reset() -> void:
	_main.free()
	DirAccess.remove_absolute(_path)


## Put this creature first in the party, so that it battles.
func _lead(id: StringName, level: int, experience: int) -> CreatureInstance:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), level)
	creature.experience = experience
	_main.session.party.push_front(creature)
	return creature


## Press a command of the battle as soon as it is there.
func _choose(command: String) -> void:
	while _main.battle.menu.get_child_count() == 0:
		await process_frame
	(_main.battle.menu.get_node(command) as Button).pressed.emit()


func _win(opponent: String) -> void:
	_main.world.start_encounter(_main.world.creature_named(opponent))
	_main.battle.state.active(1).current_hp = 1
	while _main.battle.visible:
		if _main.battle.menu.get_child_count() > 0:
			_main.battle._chosen.emit(_main.battle.state.available_actions(0)[0])
		await process_frame


func _saved() -> SaveData:
	return SaveStore.new(_path).load_save()


func _options() -> Array:
	return _main.dialogue._options.get_children().map(func(button: Button) -> String: return button.text)


## A choice after a battle takes a key only after a pause, see HeldKeys.
func _pick(index: int) -> void:
	await create_timer(HeldKeys.SETTLE_SECONDS + 0.05).timeout
	for step in index:
		_press(KEY_S)
	_press(KEY_F)
	await process_frame


func _press(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)


func _same(actual: Variant, expected: Variant, label: String) -> void:
	_expect(actual == expected, "%s: %s, not %s" % [label, expected, actual])


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
