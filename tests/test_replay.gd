extends SceneTree
## One command replays a report: a report made in the middle of a battle, also while the
## battle takes no press, replays to the same HP, the same creature on the field and the
## same question; a game from an old save replays too; a broken, false or huge report is
## refused. The battle itself has no chance in it: the same choices give the same battle.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const REPLAY := "tools/replay/nokomon-replay"
const POSITION := Vector2(1400, 610)
## Where a search for chance in the rules of battles and of the game looks.
const WITHOUT_CHANCE: Array[String] = ["res://src/battle", "res://src/game"]
const CHANCE: Array[String] = ["randi", "randf", "RandomNumberGenerator", "randomize", "pick_random", "shuffle", "rand_from_seed"]

var failures := 0
var _main: Main
var _folder: String
var _temporary: DirAccess


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if SteadyClock.start_again(self):
		return
	_temporary = DirAccess.create_temp("nokomon_replay_test")
	# The command finds this Godot, whatever else is installed.
	OS.set_environment("GODOT", OS.get_executable_path())
	_folder = _temporary.get_current_dir()
	_test_no_chance_in_battles()
	_test_same_battle_twice()
	await _test_battle_replays()
	await _test_old_save_replays()
	_test_refused()
	_temporary = null
	print("replay: %d failure(s)" % failures)
	quit(1 if failures else 0)


func _test_no_chance_in_battles() -> void:
	for folder in WITHOUT_CHANCE:
		for path in _scripts_in(folder):
			var source := FileAccess.get_file_as_string(path)
			for word in CHANCE:
				_expect(not source.contains(word), "%s uses no chance (%s)" % [path, word])


## Twice the same battle from the same start and the same choices: the same in the end.
func _test_same_battle_twice() -> void:
	var ends := []
	for time in 2:
		var party: Array[CreatureInstance] = [_creature(&"ampust", 6), _creature(&"mossling", 5)]
		var opponents: Array[CreatureInstance] = [_creature(&"cindervole", 6), _creature(&"brackenewt", 5)]
		var state := BattleState.create(party, opponents, BattleState.Kind.RIVAL)
		var turns := 0
		while state.result().is_empty() and turns < 100:
			turns += 1
			if state.needs_replacement():
				for index in party.size():
					state.replace_fainted(index)
				continue
			var actions := state.available_actions(BattleState.PLAYER)
			state.submit(actions[turns % actions.size()])
		ends.append(state.to_dict())
	_expect(ends[0] == ends[1], "the same choices give the same battle")


## In the middle of a battle: once while it asks for a choice, once while its words go by.
func _test_battle_replays() -> void:
	Engine.time_scale = 30.0
	_main = load("res://src/main/main.tscn").instantiate()
	_main.session.world_state.set_fact(&"familiar_name", "Wick")
	root.add_child(_main)
	await _settle()
	_main.world.place_player(POSITION)
	_main.session.party.assign([_creature(&"ampust", 5, 4), _creature(&"mossling", 5), _creature(&"brackenewt", 6)])
	_main.world.start_encounter(_main.world.creature_named("Cindervole"))
	var screen := _main.battle
	await _until_menu(screen)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _until_menu(screen)
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	await _until_menu(screen)
	var asking := await _report_now("asking")
	_expect(asking.now.battle.choosing, "the first report waits for a choice")
	# Through the menus until a choice is made and its words go by.
	for press in 6:
		if screen.menu.get_child_count() == 0:
			break
		await _key(KEY_ENTER)
	# Its words go by now; nothing waits for a press.
	while screen.menu.get_child_count() > 0:
		await process_frame
	var watching := await _report_now("watching")
	_expect(not watching.now.battle.choosing, "the second report is made while no press is taken")
	_expect(watching.place.screen == "battle", "in the battle")
	_expect(watching.start.kind == "battle" and watching.start.battle != null, "it begins with the battle")
	var choices: Array = watching.steps.filter(func(step: Array) -> bool: return step[1] == "battle")
	_expect(choices.size() >= 3, "every choice is kept: %s" % [choices])
	for name: String in ["asking", "watching"]:
		var replayed := _replay(name)
		_expect(replayed.status == 0, "%s: the replay runs: %s" % [name, replayed.output])
		_expect(replayed.compare.begins_with("SAME"), "%s: the same HP, field and question: %s" % [name, replayed.compare])
		for file: String in ["before.json", "steps.txt", "after.json", "now.json", "compare.txt", "log.txt", "errors.txt", "summary.txt"]:
			_expect(FileAccess.file_exists(_out(name).path_join(file)), "%s: %s is written" % [name, file])
		_expect(replayed.output.contains("commit"), "%s: it says which commit" % name)
	# A battle that went on another way is found out.
	var other: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path("watching")))
	other.now.battle.hp[1][0] = 1
	_write("other", JSON.stringify(other))
	var differs := _replay("other")
	_expect(differs.compare.begins_with("DIFFERS first at battle.hp[1][0]"), "a different end is told: %s" % differs.compare)
	while screen.visible:
		if screen.menu.get_child_count() > 0:
			await _key(KEY_ENTER)
		await process_frame
	Engine.time_scale = 1.0
	_main.free()
	await _settle()


## A game from a save of the first version, walked a little.
func _test_old_save_replays() -> void:
	var save_path := _folder.path_join("old_save.json")
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/save_v1.json"), save_path)
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(save_path)
	root.add_child(_main)
	await _settle()
	_expect(BugReporter.current.start.kind == "load", "a load is a start point")
	for code: Key in [KEY_D, KEY_S]:
		_send_key(code, true)
		for frame in 20:
			await physics_frame
		_send_key(code, false)
		await _settle()
	var report := await _report_now("old")
	_expect(report.start.save.version == SaveData.VERSION, "the old save comes as version %d" % SaveData.VERSION)
	_main.free()
	await _settle()
	var replayed := _replay("old")
	_expect(replayed.status == 0, "a game from an old save replays: %s" % replayed.output)
	_expect(replayed.compare.begins_with("SAME") or replayed.compare.begins_with("DIFFERS"), "and is compared: %s" % replayed.compare)
	print("replay of a walk from an old save: %s" % replayed.compare.strip_edges())


func _test_refused() -> void:
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path("asking")))
	var bad := {
		"broken": "{\"format\": \"nokomon-report\", ",
		"huge": JSON.stringify(_with(good, "words", "x".repeat(ReportFormat.MOST_BYTES + 10))),
		"strange_creature": JSON.stringify(_with_save_species(good, "nonesuch")),
		"strange_action": JSON.stringify(_with(good, "steps", [[1, "press", "fly_away"]])),
		"strange_move": JSON.stringify(_with(good, "steps", [[1, "battle", "move", "res://src/main/main.gd"]])),
		"not_a_picture": JSON.stringify(_with(good, "picture", Marshalls.utf8_to_base64("<svg/>"))),
		"newer": JSON.stringify(_with(good, "version", 2)),
		"no_id": JSON.stringify(_with(good, "id", "../../etc")),
	}
	for name: String in bad:
		_write(name, bad[name])
		var replayed := _replay(name)
		_expect(replayed.status == 2 and replayed.output.contains("refused"), "%s is refused: %s" % [name, replayed.output.right(200)])
		_expect(not FileAccess.file_exists(_out(name).path_join("after.json")), "%s is not replayed" % name)


# --- Helpers ---


## Opens the report by its key, keeps what it would send, and closes it again.
func _report_now(name: String) -> Dictionary:
	_send_key(KEY_F8, true)
	await process_frame
	_send_key(KEY_F8, false)
	await process_frame
	_expect(BugReporter.is_open(), "%s: the report opens" % name)
	var text := BugReporter.current.report_text("test " + name)
	_write(name, text)
	await _key(KEY_ESCAPE)
	_expect(not BugReporter.is_open(), "%s: and closes" % name)
	return ReportFormat.check(text).get("report", {})


func _replay(name: String) -> Dictionary:
	var output := []
	var status := OS.execute("bash", [ProjectSettings.globalize_path("res://" + REPLAY), _path(name), _out(name)], output, true)
	var compare := _out(name).path_join("compare.txt")
	return {
		"status": status, "output": "".join(output),
		"compare": FileAccess.get_file_as_string(compare) if FileAccess.file_exists(compare) else "",
	}


func _path(name: String) -> String:
	return _folder.path_join(name + ".json")


func _out(name: String) -> String:
	return _folder.path_join(name + "-replay")


func _write(name: String, text: String) -> void:
	var file := FileAccess.open(_path(name), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _with(report: Dictionary, key: String, value: Variant) -> Dictionary:
	var changed := report.duplicate(true)
	changed[key] = value
	return changed


func _with_save_species(report: Dictionary, species: String) -> Dictionary:
	var changed := report.duplicate(true)
	changed.start.save.party[0].species = species
	return changed


func _scripts_in(folder: String) -> PackedStringArray:
	var result := PackedStringArray()
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			result.append(folder.path_join(file))
	for inner in DirAccess.get_directories_at(folder):
		result.append_array(_scripts_in(folder.path_join(inner)))
	return result


func _creature(id: StringName, level: int, lost := 0) -> CreatureInstance:
	var creature := CreatureInstance.new(ContentCatalog.creature(id), level)
	creature.receive_damage(lost)
	return creature


func _until_menu(screen: BattleScreen) -> void:
	while screen.visible and (screen.menu.get_child_count() == 0 or screen._settling > 0.0):
		await process_frame


func _settle() -> void:
	Input.flush_buffered_events()
	for frame in 4:
		await process_frame


func _key(code: Key) -> void:
	for pressed in [true, false]:
		_send_key(code, pressed)
		await process_frame


func _send_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
