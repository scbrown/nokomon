extends SceneTree
## One command replays a report: a report made in the middle of a battle, also while the
## battle takes no press, replays to the same HP, the same creature on the field and the
## same question; a game from an old save replays too; a broken, false or huge report is
## refused. The battle itself has no chance in it: the same choices give the same battle.

const SteadyClock := preload("res://tests/fixtures/steady_clock.gd")
const Replay := preload("res://tools/replay/replay.gd")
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
	await _test_new_game_replays()
	await _test_load_replays()
	_test_refused()
	_test_hostile()
	_test_reused_folder()
	_test_refusal_keeps_results()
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
		# physics_frame fires before the player moves. Release after the twentieth
		# step, so the recorded tick counts every step the player actually took.
		await _physics(20)
		await process_frame
		_send_key(code, false)
		if code == KEY_D:
			await _settle()
	# Let the clock advance as far past the last input as it does in replay.
	await _physics(Replay.SETTLE_TICKS)
	await process_frame
	var report := await _report_now("old")
	_expect(report.start.save.version == SaveData.VERSION, "the old save comes as version %d" % SaveData.VERSION)
	_main.free()
	await _settle()
	_expect_same("old")


## A new game with its opening scene, in which the familiar gets a name written with the
## keyboard. Some of its letters are keys of the game as well: P opens the party, W and D walk.
func _test_new_game_replays() -> void:
	await _start_game("new_game.json")
	_expect(BugReporter.current.start.kind == "new_game", "without a save a new game begins")
	var opening := await _report_now("opening")
	_expect(opening.place.screen == "talk", "the first report is made in the opening scene")
	var naming: NamingBox
	for press in 10:
		naming = _naming_box()
		if naming != null:
			break
		await _tap(KEY_F)
		await _physics(60)
	_expect(naming != null, "the opening scene asks for a name")
	await _physics(40)
	await _tap(KEY_BACKSPACE)
	# So quick that a key comes and goes within one step.
	for letter in "Pip Wend":
		var code := OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE
		_send_key(code, true, letter)
		_send_key(code, false)
		await _physics(5)
	await _tap(KEY_ENTER)
	_expect(_main.session.familiar.called() == "Pip Wend", "the name is written: %s" % _main.session.familiar.called())
	await _physics(30)
	await _tap(KEY_F)
	await _walk_and_talk()
	_expect(_main.session.clock.seconds > 0.0, "time goes by once the player walks")
	var named := await _report_now("named")
	_expect(named.start.kind == "new_game" and not named.start.has("steps_lost"), "it begins with the new game")
	_expect(named.place.screen == "talk", "and ends in a talk")
	_expect(not JSON.stringify(named.steps).contains("Wend"), "no step holds the name")
	await _end_game()
	for name: String in ["opening", "named"]:
		_expect_same(name)
	_expect(_replay("named").output.contains("the name in the report's now is used"), "it says where the name comes from")
	# Without its first steps it cannot end the same, and says why.
	var lost := named.duplicate(true)
	lost.start.steps_lost = true
	# A report holds steps from before its start as well, which no replay presses.
	var since: Array = lost.steps.filter(func(step: Array) -> bool: return step[0] >= lost.start.tick)
	lost.steps = since.slice(since.size() / 2)
	_write("lost", JSON.stringify(lost))
	var cut := _replay("lost")
	_expect(cut.output.contains("STEPS ARE MISSING"), "lost steps are told: %s" % cut.output)
	_expect(cut.compare.contains("DIFFERS"), "and it does not end the same: %s" % cut.compare)
	# A new game that began otherwise than this checkout's is told as well.
	var other := named.duplicate(true)
	other.start.save.party[0].level = 6
	_write("other_start", JSON.stringify(other))
	_expect(_replay("other_start").output.contains("A NEW GAME BEGINS OTHERWISE HERE"), "another beginning is told")


## The control: the same walk and talk from a save.
func _test_load_replays() -> void:
	DirAccess.copy_absolute(_folder.path_join("new_game.json"), _folder.path_join("loaded.json"))
	await _start_game("loaded.json")
	_expect(BugReporter.current.start.kind == "load", "with a save it is a load")
	await _walk_and_talk()
	var loaded := await _report_now("loaded_report")
	_expect(loaded.place.screen == "talk", "it ends in a talk")
	await _end_game()
	_expect_same("loaded_report")


func _start_game(save: String) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_folder.path_join(save))
	root.add_child(_main)
	await _physics(4)


func _end_game() -> void:
	_main.free()
	await _settle()


func _walk_and_talk() -> void:
	for code: Key in [KEY_D, KEY_A]:
		_send_key(code, true)
		await _physics(100)
		_send_key(code, false)
		await _physics(100)
	# The familiar has come after the player: turn to it.
	await _tap(KEY_D)
	await _tap(KEY_F)
	await _physics(10)


func _naming_box() -> NamingBox:
	for child in _main.dialogue.get_parent().get_children():
		if child is NamingBox and child.visible:
			return child
	return null


func _expect_same(name: String) -> void:
	var replayed := _replay(name)
	_expect(replayed.status == 0, "%s: the replay runs: %s" % [name, replayed.output])
	_expect(replayed.compare.begins_with("SAME") and not replayed.compare.contains("DIFFERS"), "%s: nothing differs: %s" % [name, replayed.compare])
	_expect(replayed.compare.contains("(save)") and replayed.compare.contains("(screen)"), "%s: the save and the screen are the same: %s" % [name, replayed.compare])


## A key as a keyboard sends it, held for a few steps.
func _tap(code: Key) -> void:
	for pressed in [true, false]:
		_send_key(code, pressed)
		await _physics(5)


func _physics(count: int) -> void:
	for step in count:
		await physics_frame


## A new game with its opening scene, in which the familiar gets a name written with the
## keyboard. Some of its letters are keys of the game as well: P opens the party, W and D walk.
func _test_new_game_replays() -> void:
	await _start_game("new_game.json")
	_expect(BugReporter.current.start.kind == "new_game", "without a save a new game begins")
	var opening := await _report_now("opening")
	_expect(opening.place.screen == "talk", "the first report is made in the opening scene")
	var naming: NamingBox
	for press in 10:
		naming = _naming_box()
		if naming != null:
			break
		await _tap(KEY_F)
		await _physics(60)
	_expect(naming != null, "the opening scene asks for a name")
	await _physics(40)
	await _tap(KEY_BACKSPACE)
	# So quick that a key comes and goes within one step.
	for letter in "Pip Wend":
		var code := OS.find_keycode_from_string(letter.to_upper()) if letter != " " else KEY_SPACE
		_send_key(code, true, letter)
		_send_key(code, false)
		await _physics(5)
	await _tap(KEY_ENTER)
	_expect(_main.session.familiar.called() == "Pip Wend", "the name is written: %s" % _main.session.familiar.called())
	await _physics(30)
	await _tap(KEY_F)
	await _walk_and_talk()
	_expect(_main.session.clock.seconds > 0.0, "time goes by once the player walks")
	var named := await _report_now("named")
	_expect(named.start.kind == "new_game" and not named.start.has("steps_lost"), "it begins with the new game")
	_expect(named.place.screen == "talk", "and ends in a talk")
	_expect(not JSON.stringify(named.steps).contains("Wend"), "no step holds the name")
	await _end_game()
	for name: String in ["opening", "named"]:
		_expect_same(name)
	_expect(_replay("named").output.contains("the name in the report's now is used"), "it says where the name comes from")
	# Without its first steps it cannot end the same, and says why.
	var lost := named.duplicate(true)
	lost.start.steps_lost = true
	# A report holds steps from before its start as well, which no replay presses.
	var since: Array = lost.steps.filter(func(step: Array) -> bool: return step[0] >= lost.start.tick)
	lost.steps = since.slice(since.size() / 2)
	_write("lost", JSON.stringify(lost))
	var cut := _replay("lost")
	_expect(cut.output.contains("STEPS ARE MISSING"), "lost steps are told: %s" % cut.output)
	_expect(cut.compare.contains("DIFFERS"), "and it does not end the same: %s" % cut.compare)
	# A new game that began otherwise than this checkout's is told as well.
	var other := named.duplicate(true)
	other.start.save.party[0].level = 6
	_write("other_start", JSON.stringify(other))
	_expect(_replay("other_start").output.contains("A NEW GAME BEGINS OTHERWISE HERE"), "another beginning is told")


## The control: the same walk and talk from a save.
func _test_load_replays() -> void:
	DirAccess.copy_absolute(_folder.path_join("new_game.json"), _folder.path_join("loaded.json"))
	await _start_game("loaded.json")
	_expect(BugReporter.current.start.kind == "load", "with a save it is a load")
	await _walk_and_talk()
	var loaded := await _report_now("loaded_report")
	_expect(loaded.place.screen == "talk", "it ends in a talk")
	await _end_game()
	_expect_same("loaded_report")


func _start_game(save: String) -> void:
	_main = load("res://src/main/main.tscn").instantiate()
	_main.save_store = SaveStore.new(_folder.path_join(save))
	root.add_child(_main)
	await _physics(4)


func _end_game() -> void:
	_main.free()
	await _settle()


func _walk_and_talk() -> void:
	for code: Key in [KEY_D, KEY_A]:
		_send_key(code, true)
		await _physics(100)
		_send_key(code, false)
		await _physics(100)
	# The familiar has come after the player: turn to it.
	await _tap(KEY_D)
	await _tap(KEY_F)
	await _physics(10)


func _naming_box() -> NamingBox:
	for child in _main.dialogue.get_parent().get_children():
		if child is NamingBox and child.visible:
			return child
	return null


func _expect_same(name: String) -> void:
	var replayed := _replay(name)
	_expect(replayed.status == 0, "%s: the replay runs: %s" % [name, replayed.output])
	_expect(not replayed.compare.contains("DIFFERS"), "%s: nothing differs: %s" % [name, replayed.compare])
	_expect(replayed.compare.contains("(save)") and replayed.compare.contains("(screen)"), "%s: the save and the screen are the same: %s" % [name, replayed.compare])


## A key as a keyboard sends it, held for a few steps.
func _tap(code: Key) -> void:
	for pressed in [true, false]:
		_send_key(code, pressed)
		await _physics(5)


func _physics(count: int) -> void:
	for step in count:
		await physics_frame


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


## A hostile report: a picture that would be huge once unpacked, a step so far away that the
## replay would never end, words and log lines that would steer a terminal, and a folder for
## the results with other files in it.
func _test_hostile() -> void:
	var good: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path("asking")))
	var limit := _with(good, "steps", [[1, "size", 1, ReportFormat.LARGEST_WINDOW]])
	_expect(not ReportFormat.check(JSON.stringify(limit)).has("problem"), "both window size limits are allowed")
	var refused := {
		"huge_picture": _with(good, "picture", Marshalls.raw_to_base64(_png_header(60000, 60000))),
		"wide_picture": _with(good, "picture", Marshalls.raw_to_base64(_png_header(ReportFormat.LARGEST_WINDOW + 1, 1))),
		"wide_step": _with(good, "steps", [[1, "size", ReportFormat.LARGEST_WINDOW + 1, 1]]),
		"tall_step": _with(good, "steps", [[1, "size", 1, 999999999]]),
		"empty_step": _with(good, "steps", [[1, "size", 0, 1]]),
		"fractional_step": _with(good, "steps", [[1, "size", 1, 2.5]]),
		"far_tick": _with(good, "steps", [[9007199254740991, "press", "move_right"]]),
		"far_start": _with_start_tick(good, 9007199254740991),
	}
	for name: String in refused:
		var text := JSON.stringify(refused[name])
		var checked := ReportFormat.check(text)
		_expect(checked.has("problem"), "%s is refused by the check" % name)
		# Only then is it safe to run: before, the replay would never end.
		if checked.has("problem"):
			_write(name, text)
			var replayed := _replay(name)
			_expect(replayed.status == 2 and replayed.output.contains("refused"), "%s is refused: %s" % [name, replayed.output.right(200)])
	var steering := "\u001b]0;taken\u0007\u001b[2J\u009b31m\u202eworded\r"
	var loud := _with(good, "words", "Look " + steering)
	loud.log = ["ERROR: " + steering]
	_write("steering", JSON.stringify(loud))
	DirAccess.make_dir_recursive_absolute(_out("steering"))
	var other := FileAccess.open(_out("steering").path_join("mine.txt"), FileAccess.WRITE)
	other.store_string("mine")
	other.close()
	var replayed := _replay("steering")
	_expect(replayed.status == 0, "the report with strange letters replays: %s" % replayed.output.right(200))
	for name: String in ["summary.txt", "log.txt", "steps.txt", "compare.txt"]:
		var text := FileAccess.get_file_as_string(_out("steering").path_join(name))
		_expect(_is_tame(text), "%s holds no sign a terminal obeys: %s" % [name, text.c_escape().left(200)])
	_expect(_is_tame(replayed.output), "nor does what it prints: %s" % replayed.output.c_escape().right(300))
	_expect(FileAccess.get_file_as_string(_out("steering").path_join("summary.txt")).contains("\\u001b"), "the signs are written as escapes")
	_expect(FileAccess.file_exists(_out("steering").path_join("mine.txt")), "a file the replay did not write stays in its folder")


## Another report replayed into the folder of an earlier one: a report without a picture,
## replayed without a window, leaves no picture there that looks like its own.
func _test_reused_folder() -> void:
	var first: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path("asking")))
	var second := _with(_with(first, "picture", ""), "words", "the second report")
	second.id = "0123456789abcdef0123456789abcdef"
	_write("second", JSON.stringify(second))
	var out := _out("reused")
	DirAccess.make_dir_recursive_absolute(out)
	for stale: String in ["picture.png", "replay.png"]:
		_store(out.path_join(stale), _png_header(1, 1))
	_store(out.path_join("summary.txt"), "the first report".to_utf8_buffer())
	_store(out.path_join("mine.txt"), "mine".to_utf8_buffer())
	var replayed := _replay("second", out)
	_expect(replayed.status == 0, "a second report replays into the same folder: %s" % replayed.output.right(200))
	for stale: String in ["picture.png", "replay.png"]:
		_expect(not FileAccess.file_exists(out.path_join(stale)), "the earlier %s is gone" % stale)
	var summary := FileAccess.get_file_as_string(out.path_join("summary.txt"))
	_expect(summary.contains("Report %s," % second.id), "the summary names the second report: %s" % summary)
	_expect(summary.contains("The player wrote: the second report"), "with its words: %s" % summary)
	_expect(summary.contains("The report has no picture."), "and that it has no picture: %s" % summary)
	_expect(not summary.contains("the first report"), "nothing of the earlier summary is left: %s" % summary)
	_expect(FileAccess.get_file_as_string(out.path_join("mine.txt")) == "mine", "a file the replay did not write keeps its content")


## After that a report that is refused, into the same folder: the results of the report before
## it stay as they were, and nothing of the refused one is written there.
func _test_refusal_keeps_results() -> void:
	var out := _out("reused")
	var before := _contents(out)
	_expect(before.has("summary.txt") and before.has("mine.txt"), "the folder holds results and a file of its own: %s" % [before.keys()])
	var second: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_path("second")))
	var refused := _with(_with(second, "words", "the refused report"), "steps", [[1, "press", "fly_away"]])
	refused.id = "fedcba9876543210fedcba9876543210"
	_write("refused", JSON.stringify(refused))
	var replayed := _replay("refused", out)
	_expect(replayed.status == 2 and replayed.output.contains("refused"), "the third report is refused: %s" % replayed.output.right(200))
	var after := _contents(out)
	_expect(after.keys() == before.keys(), "a refusal adds and removes no file: %s, before %s" % [after.keys(), before.keys()])
	for file: String in before:
		_expect(after.get(file) == before[file], "a refusal leaves %s as it was" % file)
	for file: String in after:
		var text: String = after[file].get_string_from_utf8()
		_expect(not text.contains(refused.id) and not text.contains(refused.words), "%s holds nothing of the refused report" % file)


## Only new lines and tabs, and no letter of the C0 and C1 controls or one that turns the text.
func _is_tame(text: String) -> bool:
	for letter in text:
		var code := letter.unicode_at(0)
		if (code < 32 and letter != "\n" and letter != "\t") or (code >= 127 and code < 160) or (code >= 0x202a and code <= 0x202e) or (code >= 0x2066 and code <= 0x2069):
			return false
	return true


## The signature and the header of a PNG of that size, and nothing else.
func _png_header(width: int, height: int) -> PackedByteArray:
	var bytes := PackedByteArray([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13])
	bytes.append_array("IHDR".to_ascii_buffer())
	for side in [width, height]:
		for shift in [24, 16, 8, 0]:
			bytes.append((side >> shift) & 0xff)
	bytes.append_array(PackedByteArray([8, 6, 0, 0, 0, 0, 0, 0, 0]))
	return bytes


func _with_start_tick(report: Dictionary, tick: int) -> Dictionary:
	var changed := report.duplicate(true)
	changed.start.tick = tick
	changed.start.battle = null
	return changed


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


## Replays the report of that name, into its own folder or into `out`.
func _replay(name: String, out := _out(name)) -> Dictionary:
	var output := []
	var status := OS.execute("bash", [ProjectSettings.globalize_path("res://" + REPLAY), _path(name), out], output, true)
	var compare := out.path_join("compare.txt")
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


func _store(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## The bytes of every file in the folder, by name.
func _contents(folder: String) -> Dictionary:
	var result := {}
	for file in DirAccess.get_files_at(folder):
		result[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return result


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


func _send_key(code: Key, pressed: bool, letter := "") -> void:
	var event := InputEventKey.new()
	event.unicode = letter.unicode_at(0) if pressed and not letter.is_empty() else 0
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error("FAIL: " + label)
