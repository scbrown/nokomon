extends SceneTree
## Replays a bug report that the game made, see README.md beside this file:
##
##     godot --headless --fixed-fps 60 --path . --script tools/replay/replay.gd -- REPORT OUT
##
## Writes into OUT the state before, the steps, the state after the replay, a comparison
## with the report's "now", the report's picture and the errors of the engine. Ends with 0
## when the report was replayed (whether the same or not), 2 when it was refused.
##
## A report is data from outside. Only ReportFormat.check() reads it, and nothing in it is
## loaded as code, a path or a resource.

const MAIN := "res://src/main/main.tscn"
## Frames that the world goes on after the last step, so that it settles.
const SETTLE_TICKS := 30
const NUMBERS_CLOSE := 0.01
## Every file the replay writes into OUT. Only these are replaced; nothing else there is touched.
const WRITTEN: Array[String] = [
	"summary.txt", "before.json", "steps.txt", "after.json", "now.json", "compare.txt",
	"picture.png", "replay.png", "log.txt", "errors.txt",
]

var _out := ""
var _lines := PackedStringArray()
var _errors := ReportLog.new()
## The key or button that a press was sent as, for each of its actions, until it is let go.
var _sent: Dictionary[StringName, InputEvent] = {}
## The familiar's name in the report's now, and whether the replay had to use it.
var _told_name := ""
var _used_name := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var words := OS.get_cmdline_user_args()
	if words.is_empty() or words[0] in ["-h", "--help"]:
		print("Usage: tools/replay/nokomon-replay REPORT.json [OUT_FOLDER] [--window | --check-only]")
		quit(2)
		return
	var path := words[0]
	_out = words[1] if words.size() > 1 else path.get_basename() + "-replay"
	var report := _read(path)
	if report.is_empty():
		quit(2)
		return
	if words.size() == 3 and words[2] == "--check-only":
		print("Report accepted.")
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(_out)
	for old in WRITTEN:
		if FileAccess.file_exists(_out.path_join(old)):
			DirAccess.remove_absolute(_out.path_join(old))
	OS.add_logger(_errors)
	_say("Report %s, made on %s." % [report.id, report.game.system])
	_say(_commit_line(report.game.commit))
	if not report.words.is_empty():
		_say("The player wrote: " + report.words.replace("\n", " "))
	_say("Screen at the press: %s; window %dx%d, last input %s." % [
		report.place.screen, report.window.width, report.window.height, report.window.last_input,
	])
	var lost: Variant = report.start.get("steps_lost")
	if lost is bool and lost:
		_say("STEPS ARE MISSING: the game had to let go of the first steps after the start. The replay cannot be trusted to end the same.")
	_write_json("before.json", report.start)
	_write_json("now.json", report.now)
	_write_text("steps.txt", "\n".join(_step_lines(report)))
	_write_text("log.txt", "\n".join(report.log.map(tame)))
	_keep_picture(report)
	var after: Dictionary
	if report.start.get("battle") != null:
		after = _replay_battle(report)
	else:
		after = await _replay_world(report)
	_write_json("after.json", after)
	var errors := Array(_errors.lines()).filter(func(line: String) -> bool: return line.begins_with("ERROR") or line.begins_with("WARNING"))
	_write_text("errors.txt", "\n".join(errors))
	_say("Errors of the engine during the replay: %d (errors.txt)." % errors.size())
	_write_text("summary.txt", "\n".join(_lines))
	OS.remove_logger(_errors)
	quit(0)


## The checked report, or empty after saying why it was refused.
func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		printerr("The report cannot be opened: %s" % path)
		return {}
	if file.get_length() > ReportFormat.MOST_BYTES:
		printerr("The report is refused: it is larger than %d bytes." % ReportFormat.MOST_BYTES)
		return {}
	var checked := ReportFormat.check(file.get_as_text())
	if checked.has("problem"):
		printerr(checked.problem)
		return {}
	return checked.report


func _commit_line(commit: String) -> String:
	var here := BugReporter.commit()
	if commit.is_empty():
		return "The report does not say which commit made the game; this checkout is %s." % (here if not here.is_empty() else "unknown")
	if here.is_empty():
		return "The game was made from %s; which commit this checkout is, git does not say." % commit
	if commit != here:
		return "THE COMMIT DIFFERS: the game was made from %s, this checkout is %s. The replay may differ for that alone." % [commit, here]
	return "The game was made from %s, the same commit as this checkout." % commit


func _step_lines(report: Dictionary) -> PackedStringArray:
	var result := PackedStringArray()
	var start_tick: int = int(report.start.tick)
	for step: Array in report.steps:
		var parts := step.slice(1).map(func(part: Variant) -> String: return str(int(part)) if part is float and part == floorf(part) else str(part))
		result.append(tame("%+8.2fs  %s" % [(int(step[0]) - start_tick) / 60.0, " ".join(parts)]))
	return result


func _keep_picture(report: Dictionary) -> void:
	var picture := ReportFormat.picture_of(report)
	if picture == null:
		_say("The report has no picture.")
		return
	picture.save_png(_out.path_join("picture.png"))
	_say("The player's picture: picture.png.")


# --- A battle ---


## From what the battle began with, the player's choices one by one, as BattleScreen.fight()
## makes them.
func _replay_battle(report: Dictionary) -> Dictionary:
	var began: Dictionary = report.start.battle
	var fighters := SaveData.decode(began.creatures)
	var state := BattleState.create(fighters.party, fighters.sanctuary, int(began.kind) as BattleState.Kind)
	var chosen := 0
	for step: Array in report.steps:
		if step[1] != "battle" or int(step[0]) < int(report.start.tick) or not state.result().is_empty():
			continue
		chosen += 1
		var action := _action_of(step)
		if state.needs_replacement():
			state.replace_fainted(action.party_index)
		else:
			state.submit(action)
	_say("Replayed a battle from its begin, %d choice(s)." % chosen)
	var after := ReportFormat.battle_summary(state)
	var now: Variant = report.now.get("battle")
	if now == null:
		_say("At the press the battle was over; the replay ends %s." % (after.result if not after.result.is_empty() else "with the battle still going on"))
		_say("What came after it in the world is in steps.txt, and not replayed.")
	else:
		_compare("battle", {"hp": now.get("hp"), "active": now.get("active"), "asked": now.get("asked")}, {"hp": after.hp, "active": after.active, "asked": after.asked})
	return {"battle": after}


func _action_of(step: Array) -> BattleAction:
	match step[2]:
		"move":
			return BattleAction.use_move(StringName(step[3]))
		"switch":
			return BattleAction.switch_to(int(step[3]))
		"offer":
			return BattleAction.offer()
	return BattleAction.withdraw()


# --- The world ---


## Loads the start into the game and presses what the player pressed, tick by tick. A new game
## begins without a save, as it did for the player: only then does the opening scene come.
func _replay_world(report: Dictionary) -> Dictionary:
	BugReporter.is_replaying = true
	var folder := DirAccess.create_temp("nokomon_replay")
	var save_path := folder.get_current_dir().path_join("save.json")
	var is_new: bool = report.start.get("kind") == "new_game"
	if not is_new:
		var file := FileAccess.open(save_path, FileAccess.WRITE)
		file.store_string(JSON.stringify(report.start.save))
		file.close()
	_told_name = str(report.now.save.world.get("familiar_name", ""))
	root.size = Vector2i(int(report.window.width), int(report.window.height))
	var main: Main = load(MAIN).instantiate()
	main.save_store = SaveStore.new(save_path)
	root.add_child(main)
	var base := Engine.get_physics_frames()
	if is_new:
		var otherwise := first_difference(report.start.save, main.session.snapshot(main.world.player.position), "start.save")
		if not otherwise.is_empty():
			_say("A NEW GAME BEGINS OTHERWISE HERE than in the report: " + otherwise)
	var start_tick: int = int(report.start.tick)
	var steps: Array = report.steps.filter(func(step: Array) -> bool: return int(step[0]) >= start_tick)
	var last: int = int(steps[-1][0]) - start_tick if not steps.is_empty() else 0
	var next := 0
	while Engine.get_physics_frames() - base <= last + SETTLE_TICKS:
		var at := Engine.get_physics_frames() - base
		var due := []
		while next < steps.size() and int(steps[next][0]) - start_tick <= at:
			due.append(steps[next])
			next += 1
		_push_all(due, _naming_box(main))
		await physics_frame
	await process_frame
	_say("Replayed %d step(s) in the world, %.1f seconds of play, without a window." % [steps.size(), (last + SETTLE_TICKS) / 60.0] if DisplayServer.get_name() == "headless" else "Replayed %d step(s) in the world." % steps.size())
	if _used_name:
		_say("Letters typed for a name are never kept: the name in the report's now is used.")
	var after := {"save": main.session.snapshot(main.world.player.position), "screen": main._screen_for_report(), "battle": null}
	if main.battle.visible and main.battle.state != null:
		after.battle = ReportFormat.battle_summary(main.battle.state)
	var is_same := _compare("save", report.now.save, after.save)
	if is_same:
		_compare("screen", report.place.screen, after.screen)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_out.path_join("replay.png"))
		_say("The replay at its end: replay.png.")
	main.queue_free()
	folder = null
	return after


func _naming_box(main: Main) -> NamingBox:
	for child in main.dialogue.get_parent().get_children():
		if child is NamingBox and child.visible:
			return child
	return null


## The steps of one tick, in their order. The box for a name takes keys and buttons and no
## actions, which would go past it and open the satchel behind it, so there a press is sent
## as its key.
func _push_all(steps: Array, naming: NamingBox) -> void:
	var pressed: Array[StringName] = []
	for step: Array in steps:
		if naming != null and step[1] == "press":
			pressed.append(StringName(step[2]))
			continue
		_press_keys(pressed, naming)
		_tell_name(naming)
		if step[1] == "release" and _sent.has(StringName(step[2])):
			_let_go(StringName(step[2]))
		else:
			_push(step)
	_press_keys(pressed, naming)


## Presses the keys that mean these actions, and takes the actions out.
func _press_keys(actions: Array[StringName], naming: NamingBox) -> void:
	while not actions.is_empty():
		_tell_name(naming)
		var event := _event_of(actions)
		if event == null:
			_push([0, "press", String(actions.pop_front())])
			continue
		for action in _actions_of(event):
			actions.erase(action)
			_sent[action] = event
		Input.parse_input_event(event)


## Which letters were typed is not in a report. Once the player has begun to change the
## suggested name, the box holds the one that they gave in the end.
func _tell_name(naming: NamingBox) -> void:
	if naming != null and not naming._untouched and not _told_name.is_empty() and naming._name != _told_name:
		naming._name = _told_name
		_used_name = true


## The key or button that means the most of these actions and no other, or null.
func _event_of(actions: Array[StringName]) -> InputEvent:
	var best: InputEvent = null
	var most := 0
	for action in actions:
		for known in InputMap.action_get_events(action):
			if not (known is InputEventKey or known is InputEventJoypadButton):
				continue
			var event: InputEvent = known.duplicate()
			event.pressed = true
			if event is InputEventKey:
				# The input map names a key by one of the two; a keyboard sends both.
				event.keycode = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
				event.physical_keycode = event.keycode
			else:
				event.device = 0
			var means := _actions_of(event)
			if means.size() > most and means.all(func(one: StringName) -> bool: return actions.has(one)):
				best = event
				most = means.size()
	return best


## As BugReporter keeps them.
func _actions_of(event: InputEvent) -> Array[StringName]:
	return InputMap.get_actions().filter(func(action: StringName) -> bool: return action != BugReporter.ACTION and event.is_action_pressed(action, true))


func _let_go(action: StringName) -> void:
	var event: InputEvent = _sent[action].duplicate()
	for other: StringName in _sent.keys():
		if _sent[other] == _sent[action] and other != action:
			_sent.erase(other)
	_sent.erase(action)
	event.pressed = false
	Input.parse_input_event(event)


func _push(step: Array) -> void:
	var kind: String = step[1]
	var event: InputEvent
	match kind:
		"press", "release":
			var action := InputEventAction.new()
			action.action = StringName(step[2])
			action.pressed = kind == "press"
			action.strength = 1.0 if action.pressed else 0.0
			event = action
		"click", "unclick":
			var click := InputEventMouseButton.new()
			click.button_index = int(step[2]) as MouseButton
			click.pressed = kind == "click"
			click.position = _on_window(step)
			click.global_position = click.position
			event = click
		"touch", "lift":
			var touch := InputEventScreenTouch.new()
			touch.index = int(step[2])
			touch.pressed = kind == "touch"
			touch.position = _on_window(step)
			event = touch
		"drag":
			var drag := InputEventScreenDrag.new()
			drag.index = int(step[2])
			drag.position = _on_window(step)
			event = drag
		"size":
			root.size = Vector2i(int(step[2]), int(step[3]))
		"pause":
			paused = step[2] != 0
		"focus":
			var what := Node.NOTIFICATION_APPLICATION_FOCUS_IN if step[2] != 0 else Node.NOTIFICATION_APPLICATION_FOCUS_OUT
			root.propagate_notification(what)
	if event != null:
		Input.parse_input_event(event)


## A report keeps places on the picture, as the game's canvas has them.
func _on_window(step: Array) -> Vector2:
	return root.get_final_transform() * Vector2(float(step[3]), float(step[4]))


# --- Comparing ---


## Says whether the report and the replay agree, and where they differ first.
func _compare(what: String, reported: Variant, replayed: Variant) -> bool:
	var difference := first_difference(reported, replayed, what)
	difference = tame(difference)
	_write_text("compare.txt", ("SAME: the replay ends as the report's now (%s)." % what) if difference.is_empty() else difference, true)
	_say("Compared with now: " + ("the same %s." % what if difference.is_empty() else difference))
	return difference.is_empty()


## Empty when `a` and `b` hold the same, else where they differ first and how.
static func first_difference(a: Variant, b: Variant, path: String) -> String:
	if (a is float or a is int) and (b is float or b is int):
		return "" if absf(float(a) - float(b)) <= NUMBERS_CLOSE else "DIFFERS first at %s: report %s, replay %s" % [path, a, b]
	if a is Dictionary and b is Dictionary:
		var keys: Array = a.keys()
		for key: Variant in b.keys():
			if not keys.has(key):
				keys.append(key)
		keys.sort()
		for key: Variant in keys:
			if not a.has(key) or not b.has(key):
				return "DIFFERS first at %s.%s: only the %s has it" % [path, key, "report" if a.has(key) else "replay"]
			var inner := first_difference(a[key], b[key], "%s.%s" % [path, key])
			if not inner.is_empty():
				return inner
		return ""
	if a is Array and b is Array:
		for index in mini(a.size(), b.size()):
			var inner := first_difference(a[index], b[index], "%s[%d]" % [path, index])
			if not inner.is_empty():
				return inner
		return "" if a.size() == b.size() else "DIFFERS first at %s: report has %d, replay %d" % [path, a.size(), b.size()]
	if (a is String or a is StringName) and (b is String or b is StringName):
		return "" if String(a) == String(b) else "DIFFERS first at %s: report %s, replay %s" % [path, a, b]
	return "" if a == b else "DIFFERS first at %s: report %s, replay %s" % [path, a, b]


## The text with every letter that steers a terminal or turns the text written as an escape,
## \u001b for ESC: words and names of a report are data from outside. Letters in `kept` stay.
static func tame(text: String, kept := "") -> String:
	var result := ""
	for letter in text:
		var code := letter.unicode_at(0)
		if kept.contains(letter):
			result += letter
		elif code < 32 or (code >= 127 and code < 160) or (code >= 0x202a and code <= 0x202e) or (code >= 0x2066 and code <= 0x2069):
			result += "\\u%04x" % code
		else:
			result += letter
	return result


## The value as JSON that is tame too, and reads back the same. JSON.stringify() leaves most of
## those letters as they are; the new lines and tabs still raw after it are only its layout.
static func tame_json(value: Variant) -> String:
	return tame(JSON.stringify(value, "\t", false), "\n\t")


func _say(line: String) -> void:
	line = tame(line)
	print(line)
	_lines.append(line)


func _write_json(name: String, value: Variant) -> void:
	_write_text(name, tame_json(value))


func _write_text(name: String, text: String, appends := false) -> void:
	var path := _out.path_join(name)
	var file := FileAccess.open(path, FileAccess.READ_WRITE if appends and FileAccess.file_exists(path) else FileAccess.WRITE)
	if file == null:
		printerr("Cannot write %s" % path)
		return
	file.seek_end()
	file.store_string(text + "\n")
	file.close()
